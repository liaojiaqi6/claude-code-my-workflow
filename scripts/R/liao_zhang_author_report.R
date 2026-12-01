# Employment replication from the Liao and Zhang author package. Run after the R and Stata fits.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(htmltools)
library(ggplot2)

run <- "output/liao_zhang_author_20261127"
load_csv <- function(path) fread(file.path(run, path), encoding = "UTF-8")
bas <- load_csv("models/baseline.csv")
st <- load_csv("models/static.csv")
ev <- load_csv("models/event.csv")
ct <- load_csv("models/contrasts.csv")
chg <- load_csv("models/change.csv")
tests <- load_csv("models/tests.csv")
keys <- load_csv("models/sample_identity.csv")
ann <- load_csv("audit/annual_counts.csv")
groups <- load_csv("audit/group_counts.csv")
flags <- load_csv("audit/industry_flags.csv")
refs <- load_csv("benchmarks/reported_employment.csv")
native <- load_csv("stata/native_benchmarks.csv")

# Identify table entries by equation, regressor and column or year. Table numbers
# differ between the two versions. Retain each source's displayed precision.
refs <- refs[status == "reported"]
refs[, `:=`(scale = ifelse(source == "journal", "published_level", "package_log"),
             b_digits = ifelse(source == "journal", 4L, 3L))]
ref_key <- function(model, column, term, year) {
  ifelse(model == "baseline", paste0("column", column),
         ifelse(model == "event", paste0("year", year), paste0("joint_", term)))
}
refs[, cell := ref_key(model, column, term, year)]
setnames(refs, c("estimate", "se", "r2"), c("printed_b", "printed_se", "printed_r2"))
native[, cell := ref_key(model, column, tolower(pollutant), year)]
calc <- rbindlist(list(
  bas[, .(scale, cell = paste0("column", column), estimate, se, r2, p_value, firm_years)],
  st[model == "additive", .(scale, cell = paste0("joint_", sub("_high$", "", term)),
                             estimate, se, r2, p_value, firm_years)],
  ev[reference == FALSE, .(scale, cell = paste0("year", year), estimate, se, r2, p_value, firm_years)]))
both <- merge(calc, native[, .(scale, cell, stata_b = estimate, stata_se = se, stata_r2 = r2,
                               stata_n = n, stata_p = p_value)], by = c("scale", "cell"))
stopifnot(nrow(both) == 28L, !anyDuplicated(both, by = c("scale", "cell")),
          all(both$firm_years == both$stata_n), all(both$firm_years == keys$firm_years))
# Package float-generated outcomes and regressors follow Stata gen defaults.
stopifnot(max(abs(both$estimate - both$stata_b)) < 1e-6,
          max(abs(both$se - both$stata_se)) < 1e-5,
          max(abs(both$r2 - both$stata_r2)) < 1e-6)
ver <- merge(refs, both, by = c("scale", "cell"))
stopifnot(nrow(ver) == 27L)
ver[, `:=`(b_match = abs(stata_b - printed_b) < .5 * 10^(-b_digits) + 1e-12,
           se_match = abs(stata_se - printed_se) < .0005 + 1e-12,
           r2_match = abs(stata_r2 - printed_r2) < .0005 + 1e-12, n_match = stata_n == observations,
           stars_match = stars == (stata_p < .1) + (stata_p < .05) + (stata_p < .01))]
ver[, all_match := b_match & se_match & r2_match & n_match & stars_match]
setorder(ver, source, model, column, year, term)
fwrite(ver, file.path(run, "verification.csv"))

num <- function(x, digits = 4) ifelse(is.na(x), "—", sprintf(paste0("%.", digits, "f"), x))
cnt <- function(x) formatC(x, format = "d", big.mark = ",", width = 1)
pv <- function(x) ifelse(is.na(x), "—", ifelse(x < .0001, "<0.0001", num(x)))
ci <- function(l, u, digits = 2) paste0("[", num(l, digits), ", ", num(u, digits), "]")
name_model <- c(so2_only = "SO₂ only", additive = "SO₂ and COD, additive",
                restricted4 = "Restricted four-term", full6 = "Full six-term")
name_term <- c(so2_high = "SO₂ × high SO₂", cod_high = "COD × high COD",
               so2_S = "SO₂ × S", so2_C = "SO₂ × C", so2_B = "SO₂ × B",
               cod_S = "COD × S", cod_C = "COD × C", cod_B = "COD × B")
name_test <- c(pre_2001_2004 = "Four pre-2005 SO₂ coefficients are zero",
               equal_own_slopes = "Own-only and both-high slopes are equal (four-term model)",
               zero_cross_slopes = "SO₂ × C and COD × S are zero (six-term model)")
name_scale <- c(published_level = "Percentage-point targets", package_log = "Logged targets")
display <- function(d) {
  rows <- lapply(seq_len(nrow(d)), function(i) tags$tr(lapply(d, function(x) tags$td(as.character(x[i])))))
  tags$div(class = "scroll", tags$table(tags$thead(tags$tr(lapply(names(d),
    function(x) tags$th(scope = "col", x)))), tags$tbody(rows)))
}
details <- function(title, ...) tags$details(tags$summary(title), ...)
comparison <- function(which_scale) {
  x <- ver[scale == which_scale]
  setorder(x, model, column, year, term)
  display(x[order(match(model, c("baseline", "additive", "event")), column, year, -xtfrm(term)), .(
    Entry = ifelse(model == "baseline", paste("Baseline", column),
                   ifelse(model == "event", paste("Event study", year), paste("Joint", toupper(term)))),
    `Source b (SE)` = paste0(num(printed_b, if (which_scale == "published_level") 4L else 3L),
                             " (", num(printed_se, 3), ")"),
    `Estimated b (SE)` = paste0(num(stata_b, 5), " (", num(stata_se, 5), ")"),
    `Printed R²` = num(printed_r2, 3), `Estimated R²` = num(stata_r2, 4),
    p = pv(stata_p), `All checks match` = ifelse(all_match, "Yes", "See discrepancy"))])
}
static_table <- function(scale_name) {
  display(st[scale == scale_name, .(Model = unname(name_model[model]),
    Interaction = unname(name_term[term]), Estimate = num(estimate, 5), SE = num(se, 5),
    `95% CI` = ci(lower, upper, 5), p = pv(p_value))])
}
contrast_table <- function(scale_name) {
  display(ct[scale == scale_name, .(Model = unname(name_model[model]),
    `Employment change (%)` = num(percent, 2), `95% CI (%)` = ci(percent_lower, percent_upper),
    p = pv(p_value))])
}
e <- copy(ev)
e[, step := ifelse(scale == "published_level", 10, log(2))]
e[, `:=`(y = 100*expm1(estimate*step), lo = 100*expm1(lower*step), hi = 100*expm1(upper*step),
         panel = factor(scale, c("published_level", "package_log"), unname(name_scale)))]
q <- ggplot(e, aes(year, y)) +
  geom_hline(yintercept = 0, colour = "#8a969e", linewidth = .35) +
  geom_vline(xintercept = 2005.5, linetype = "dashed", colour = "#788892") +
  geom_errorbar(data = e[reference == FALSE], aes(ymin = lo, ymax = hi), width = .13,
                colour = "#1a4f8a", linewidth = .55) +
  geom_line(colour = "#1a4f8a", linewidth = .7) + geom_point(colour = "#1a4f8a", size = 2.2) +
  facet_wrap(~panel, nrow = 1) +
  scale_x_continuous(breaks = 2001:2009, labels = function(x) sprintf("%02d", x %% 100)) +
  labs(x = "ASIF survey year (2001–2009)", y = "Relative employment change (%)") +
  theme_minimal(base_size = 11) +
  theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(),
        strip.text = element_text(face = "bold"))
fig <- file.path(run, "event_study.png")
ggsave(fig, q, width = 9.5, height = 3.8, dpi = 175, bg = "white", type = "cairo")
ggsave(file.path(run, "event_study.pdf"), q, width = 9.5, height = 3.8, device = cairo_pdf, bg = "white")

getv <- function(data, m, field, sc = "published_level") data[scale == sc & model == m][[field]][1]
a <- st[scale == "published_level" & model == "additive"]
ds <- chg[scale == "published_level"]
cs <- ct[scale == "published_level" & model == "full6"]
pre <- tests[scale == "published_level" & test == "pre_2001_2004"]
cross <- tests[scale == "published_level" & test == "zero_cross_slopes"]
pass <- ver[, .(reported = .N, matched = sum(all_match)), by = source]
ref_fail <- ver[all_match == FALSE, paste(source, cell,
  vapply(seq_len(.N), function(i) paste(c("b", "SE", "R²", "N", "stars")[
    !c(b_match[i], se_match[i], r2_match[i], n_match[i], stars_match[i])], collapse = "/"), character(1)))]
P <- tags$p
css <- "body{max-width:1020px;margin:0 auto;padding:32px 22px 64px;color:#202c37;background:#fff;font:16px/1.55 system-ui,sans-serif}h1,h2{color:#163c56;line-height:1.2}h1{font-size:2.4rem;margin-bottom:.4rem}h2{margin-top:2.2rem}p{max-width:930px}a{color:#18547d}.lead{font-size:1.08rem;border-left:3px solid #376b91;padding-left:1rem}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:.91rem;font-variant-numeric:tabular-nums}td,th{padding:.44rem .55rem;border-bottom:1px solid #dbe3e8;text-align:right}td:first-child,th:first-child{text-align:left}th{background:#eef3f6}details{margin:.65rem 0}summary{cursor:pointer;font-weight:600;color:#184863}figure{margin:1rem 0}img{max-width:100%;height:auto}figcaption,footer{font-size:.9rem;color:#455865}footer{margin-top:2rem}code{overflow-wrap:anywhere}@media(max-width:640px){body{padding:16px 12px}h1{font-size:1.8rem}}"
doc <- tags$html(lang="en", tags$head(tags$meta(charset="utf-8"),
  tags$meta(name="viewport", content="width=device-width,initial-scale=1"),
  tags$title("Manufacturing employment on Liao and Zhang’s firm-years"), tags$style(HTML(css))),
  tags$body(tags$h1("Manufacturing employment on Liao and Zhang’s firm-years"),
  P("Provincial SO₂ and COD targets under the 11th Five-Year Plan · ASIF 2001–2009"),
  P(class="lead", sprintf(paste("All models use %s firm-years from %s firms. With targets in percentage",
    "points, increasing the SO₂ target from 10%% to 20%% gives an estimated %s%% employment change",
    "in high-SO₂ industries with SO₂ alone and %s%% after adding COD."),
    cnt(keys$firm_years), cnt(keys$firms), num(getv(ct, "so2_only", "percent"),2),
    num(getv(ct, "additive", "percent"),2))),
  tags$h2("What the author package verifies"),
  P("The dated scripts take the natural log of positive reduction targets and code a zero target as zero on the transformed scale. The journal expresses target changes in percentage points. Both specifications below use the supplied target values, industry flags, controls and firm-years. The original annual ASIF inputs are absent from the package."),
  display(pass[order(source), .(Source = ifelse(source=="journal","Journal article","Supplied result tables"),
    `Displayed coefficients checked` = reported, `Matching b, SE, N, R² and stars` = matched)]),
  if (length(ref_fail)) P("Differences at the reported precision occur for ", paste(ref_fail, collapse=", "), ".") else
    P("All displayed benchmark cells match at the precision reported by their source. Stata/reghdfe and R/fixest independently agree on the estimates. The journal omits the COD slope in Table 4(4)."),
  details("Journal Table 3, Table 4(4) and Appendix Table 4", comparison("published_level")),
  details("Archived Table 2, Table 3(3) and Appendix A4", comparison("package_log")),
  tags$h2("Single-target and joint estimates"),
  P("The comparison is a 10% to 20% SO₂ target increase, a rise of 10 percentage points. Joint models hold COD fixed. Effects compare high-SO₂ industries with the model-implied response in the neither-high group. Estimates in the group models average the log slopes for S and B with their shares of high-SO₂ firm-years in 2005, then convert to percent."),
  contrast_table("published_level"),
  P(sprintf("Adding the single COD term changes the SO₂ coefficient by %s log points per one-point increase in the SO₂ target (95%% CI %s, p = %s). The corresponding joint COD coefficient is %s (SE %s, p = %s).",
    num(ds$estimate,5), ci(ds$lower, ds$upper,5), pv(ds$p_value), num(a[term=="cod_high", estimate],5),
    num(a[term=="cod_high", se],5), pv(a[term=="cod_high", p_value]))),
  P(sprintf("In the full six-term model the weighted SO₂ contrast is %s%% (95%% CI %s%%). The joint test of whether SO₂ × C and COD × S are both zero gives p = %s.",
    num(cs$percent,2), ci(cs$percent_lower,cs$percent_upper), pv(cross$p_value))),
  details("Same target change under the archived log specification",
    P("A doubling from 10% to 20% is a log change of ln(2). For a different positive starting target, a ten-point increase implies a different log change."), contrast_table("package_log")),
  tags$h2("Employment event study"),
  tags$figure(tags$img(src=base64enc::dataURI(file=fig,mime="image/png"),
    alt="Annual employment response to increasing the SO₂ target from 10% to 20%, relative to 2005, under both target scales."),
    tags$figcaption("SO₂-only specification. Bars are 95% province–industry clustered intervals. The reference is 2005. The dashed line marks the start of the 2006 policy period. The graph expresses the annual coefficients as percent changes for the same target increase. The tables above report the original coefficient units.")),
  P(sprintf("The four 2001–2004 coefficients have joint p = %s in the percentage-point specification and p = %s in the archived log specification. These lead tests apply to the SO₂-only models.",
    pv(pre$p_value), pv(getv(tests[test=="pre_2001_2004"],"event","p_value","package_log")))),
  tags$h2("Which industries respond to which target?"),
  P("S contains high-SO₂-only divisions, C high-COD-only divisions, B both-high divisions, and N neither-high divisions. The four-term model lets each target have separate own-only and both-high slopes. The six-term model adds SO₂ × C and COD × S. Each slope below interacts with the post-2005 indicator. N is the reference."),
  static_table("published_level"), details("All archived log-target coefficients", static_table("package_log")),
  display(tests[test!="pre_2001_2004", .(Specification = unname(name_scale[scale]),
    Hypothesis = unname(name_test[test]), F = num(statistic,2), df = paste(df_num,df_den,sep=", "), p = pv(p_value))]),
  tags$h2("Author sample and reconstruction choices"),
  P(sprintf(paste("The prepared panel has one row per firm-year, %d provinces, %d manufacturing divisions and %d province–industry clusters.",
    "Mean employment is %.2f (SD %.2f). All firms have continuous histories spanning 2004–2007, and the three 2005 decile controls were independently recovered.",
    "Both published target interactions and the four- and six-term extensions use the same rows."),
    keys$provinces,keys$industries,keys$clusters,keys$mean_employment,keys$sd_employment)),
  P("The preferred regression absorbs province × year, two-digit industry × year, province × industry, and year interacted separately with the 2005 employment, output and age deciles. The provincial targets enter in the post period beginning in 2006. Standard errors are clustered by province × industry."),
  details("Industry flags and weights", P("The authors’ SO₂ flag selects divisions 17, 22, 25, 26, 31, 32 and 33. Their COD flag selects 13, 15, 17, 22, 26, 27 and 32. The archived COD ranks come from CESD. All 30 group assignments agree with our earlier seven-industry reconstruction."),
   display(groups[order(group),.(Group=group,Divisions=divisions,`Firm-years`=cnt(firm_years),
     `Firms in 2005`=cnt(firms_2005))]),
   P(sprintf("The weight on S is %.2f%% and the weight on B is %.2f%%.",100*cs$weight_S,100*cs$weight_B))),
  details("Why the final-GY panel differs",
    P("The earlier final-GY estimation sample had 1,233,448 firm-years. The author package winsorizes employment before the continuity screen, uses the minimum reported establishment year to construct age, and assigns each firm its last observed industry. The supplied 2004 cleaning block imports 56 files and appends the first 37. The original chunks and a crosswalk from the anonymized author IDs to final-GY IDs are unavailable. The contribution of each difference to the 374,181-row estimation gap remains unknown."),
    display(ann[,.(Year=year,`Author firm-years`=cnt(author_rows),`Final-GY before FE`=cnt(final_gy_before_fe))])),
  tags$footer("Sources include the authors’ supplied Data and Code package and ",
    tags$a(href="https://doi.org/10.1016/j.chieco.2024.102226","Liao and Zhang, China Economic Review (2024)"),
    ". Sample and regression results can be viewed offline in this file.")))
writeLines(enc2utf8(c("<!doctype html>", as.character(doRenderTags(doc)))),
           file.path(run, "report.html"), useBytes=TRUE)
