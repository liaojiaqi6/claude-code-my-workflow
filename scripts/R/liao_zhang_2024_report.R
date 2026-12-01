# Liao and Zhang employment reconstruction • self-contained HTML and event-study figure.
# Run from the project root after the exposure, sample, model and historical-count scripts.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(ggplot2)
library(htmltools)

out <- "output/liao_zhang_2024_employment_run"
read_table <- function(folder, name) fread(file.path(out, folder, paste0(name, ".csv")))
est <- read_table("models", "static")
ev <- read_table("models", "event")
tests <- read_table("models", "tests")
changes <- read_table("models", "change")
contrasts <- read_table("models", "contrasts")
support <- read_table("models", "support")
ids <- read_table("models", "sample_identity")
flow <- read_table("sample", "sample_flow")
summary <- read_table("sample", "sample_summary")
annual <- read_table("sample", "annual_sample")
historic <- read_table("historical", "historical_counts")
classification <- read_table("exposure", "industry_exposure")
stopifnot(uniqueN(ids$row_sha256) == 1L, nrow(ids) == 10L, nrow(tests) == 6L,
          nrow(est) == 26L, nrow(contrasts) == 8L, nrow(classification) == 30L,
          all(annual$year == 2001:2009), all(ids$source_rows == summary$rows))

model_names <- c(so2_only = "SO₂ only", additive = "SO₂ and COD, additive",
                 restricted4 = "Restricted four-term", full6 = "Full six-term")
term_names <- c(so2_high = "SO₂ × high SO₂", cod_high = "COD × high COD",
                so2_S = "SO₂ × S", so2_C = "SO₂ × C", so2_B = "SO₂ × B",
                cod_C = "COD × C", cod_S = "COD × S", cod_B = "COD × B")
test_names <- c(pre_2001_2004 = "Four pre-policy SO₂ coefficients are jointly zero",
                equal_own_slopes = "Own-target slopes in single-high and both-high groups are equal",
                zero_cross_slopes = "SO₂ × C and COD × S are jointly zero")
num <- function(x, k = 5L) ifelse(is.na(x), "—", formatC(x, digits = k, format = "f"))
count <- function(x) ifelse(is.na(x), "—", formatC(x, format = "d", big.mark = ","))
prob <- function(x) ifelse(is.na(x), "—", ifelse(x < .0001, "<0.0001", num(x, 4)))
ci <- function(l, u, k = 5L) paste0("[", num(l, k), ", ", num(u, k), "]")
table_html <- function(d) {
  cells <- lapply(seq_len(nrow(d)), function(i) {
    tags$tr(lapply(d, function(x) tags$td(as.character(x[i]))))
  })
  tags$div(class = "scroll", tags$table(
    tags$thead(tags$tr(lapply(names(d), function(n) tags$th(scope = "col", n)))),
    tags$tbody(cells)))
}
fold <- function(label, ...) tags$details(tags$summary(label), ...)
published <- c(-.0002, .0006, .0008, .0002, 0, -.0017, -.0021, -.0044, -.0042)
ev[, author := published[match(year, 2001:2009)]]
plot_data <- ev[, .(year, cutoff, estimate, lower, upper, reference)]
plot_data[, panel := paste("Top", cutoff, "divisions per pollutant")]
plot_data[, series := "Final-GY reconstruction"]
author_points <- unique(ev[, .(year, cutoff, estimate = author)])
author_points[, `:=`(panel = paste("Top", cutoff, "divisions per pollutant"),
                     series = "Published", reference = year == 2005)]
all_points <- rbindlist(list(plot_data, author_points), fill = TRUE)
pal <- c("Published" = "#8b4728", "Final-GY reconstruction" = "#1a4f8a")
p <- ggplot(all_points, aes(year, estimate, colour = series, group = series)) +
  geom_hline(yintercept = 0, colour = "#9099a0", linewidth = .35) +
  geom_vline(xintercept = 2005.5, linetype = "dotted", colour = "#666666") +
  geom_errorbar(data = plot_data[reference == FALSE], aes(ymin = lower, ymax = upper),
                width = .12, linewidth = .45) +
  geom_line(aes(linetype = series), linewidth = .65) +
  geom_point(aes(shape = series), size = 2.1) +
  facet_wrap(~panel, nrow = 1) +
  scale_colour_manual(values = pal) +
  scale_x_continuous(breaks = 2001:2009, labels = function(x) sprintf("’%02d", x %% 100)) +
  labs(x = "Survey year", y = expression("Log employment per 1-point " * plain(SO)[2] * " target increase"),
       colour = NULL, linetype = NULL, shape = NULL) +
  theme_minimal(base_size = 11) +
  theme(legend.position = "bottom", panel.grid.minor = element_blank(),
        panel.grid.major.x = element_blank(), panel.spacing = grid::unit(1, "lines"),
        strip.text = element_text(face = "bold"))
fig <- file.path(out, "event_study.png")
ggsave(fig, p, width = 10.5, height = 4.4, dpi = 175, bg = "white", type = "cairo")
ggsave(file.path(out, "event_study.pdf"), p, width = 10.5, height = 4.4,
       device = cairo_pdf, bg = "white")

static_main <- est[term == "so2_high", .(model, cutoff, estimate, se, r2, firm_years)]
static_main[, published_est := ifelse(model == "so2_only", -.0031, -.0034)]
bench <- static_main[, .(
  Model = unname(model_names[model]), `High divisions` = cutoff,
  `Published b (SE)` = paste0(num(published_est, 4), " (0.001)"),
  `Final-GY b (SE)` = paste0(num(estimate), " (", num(se), ")"),
  `Published R²` = "0.809", `Final-GY R²` = num(r2, 3),
  `b matches at 4 decimals` = ifelse(round(estimate, 4) == published_est, "Yes", "No"),
  `SE matches at 3 decimals` = ifelse(round(se, 3) == .001, "Yes", "No"))]

stat_table <- function(rule) {
  a <- est[cutoff == rule]
  table_html(a[, .(Model = unname(model_names[model]), Interaction = unname(term_names[term]),
                   Estimate = num(estimate), SE = num(se), `95% CI` = ci(lower, upper),
                   p = prob(p_value), `R²` = num(r2, 4))])
}
ext_table <- contrasts[, .(`High divisions` = cutoff, Model = unname(model_names[model]),
  `Employment change (%)` = num(percent, 2),
  `95% CI (%)` = ci(percent_lower, percent_upper, 2), p = prob(p_value))]
event_tab <- merge(
  ev[cutoff == 7, .(year, author, estimate7 = estimate, se7 = se, p7 = p_value)],
  ev[cutoff == 8, .(year, estimate8 = estimate, se8 = se, p8 = p_value)], by = "year")
event_tab <- event_tab[, .(Year = year, `Published b` = num(author, 4),
  `Published SE` = ifelse(year == 2005, "—", "0.001"),
  `Top 7 b (SE)` = paste0(num(estimate7), " (", num(se7), ")"), `Top 7 p` = prob(p7),
  `Top 8 b (SE)` = paste0(num(estimate8), " (", num(se8), ")"), `Top 8 p` = prob(p8))]
test_table <- function(z) table_html(z[, .(`High divisions` = cutoff, Hypothesis = unname(test_names[test]),
  F = num(statistic, 3), `Numerator df` = df_num, `Denominator df` = df_den, p = prob(p_value))])
ann <- merge(annual, historic[input == "Historical cleaned" &
  stage == "Published provinces and divisions" & !is.na(year), .(year, old = firm_years)], by = "year")
ann <- merge(ann, historic[input == "Historical raw" &
  stage == "Contiguous employment records spanning 2004–2007" & !is.na(year),
  .(year, raw = firm_years)], by = "year")
N <- ids$firm_years[1]
Firms <- ids$firms[1]
P <- tags$p
city <- tags$a(href = "https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml",
               "State Council provincial schedules")
article <- tags$a(href = "https://doi.org/10.1016/j.chieco.2024.102226", "Liao and Zhang (2024)")
source_nbs <- c("https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2003/202303/t20230302_1923064.html",
                "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2004/202303/t20230302_1922966.html",
                "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922846.html")
pol <- fread("output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv")
sources <- tagList(article, " · ", city, " · NBS COD discharged ",
                   tags$a(href = source_nbs[1], "2003"), ", ",
                   tags$a(href = source_nbs[2], "2004"), ", ", tags$a(href = source_nbs[3], "2005"))
common <- ids[1L]
b <- est[cutoff == 7 & term == "so2_high"]
d <- changes[cutoff == 7]
css <- "body{max-width:1050px;margin:0 auto;padding:36px 22px 60px;color:#202c37;background:#fff;font:16px/1.55 system-ui,sans-serif}h1,h2{line-height:1.18;color:#163c56}h1{font-size:2.4rem;max-width:870px}h2{margin-top:2.25rem}p{max-width:940px}a{color:#18547d}summary{cursor:pointer;color:#164565;font-weight:600;padding:.45rem 0}details{margin:.6rem 0}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:.9rem;font-variant-numeric:tabular-nums}td,th{text-align:right;padding:.42rem .55rem;border-bottom:1px solid #dbe3e8;vertical-align:top}td:first-child,th:first-child{text-align:left}th{background:#eef3f6;color:#20384c}figure{margin:1rem 0}img{display:block;width:100%;height:auto}figcaption,.caption{font-size:.9rem;color:#415563}.lead{font-size:1.13rem;border-left:3px solid #376b91;padding-left:1rem}footer{margin-top:2.5rem;padding-top:.8rem;border-top:1px solid #dbe3e8;font-size:.88rem}@media(max-width:650px){body{padding:16px 12px}h1{font-size:1.7rem}td,th{min-width:5em}}@media print{body{max-width:none;padding:0}details>*{display:block}figure,tr{break-inside:avoid}}"
doc <- tags$html(lang = "en", tags$head(tags$meta(charset = "utf-8"),
  tags$meta(name = "viewport", content = "width=device-width,initial-scale=1"),
  tags$title("Provincial pollution targets and manufacturing employment"),
  tags$style(HTML(paste(css, "footer code{overflow-wrap:anywhere}")))), tags$body(
  tags$h1("Provincial pollution targets and manufacturing employment"),
  P("Liao and Zhang (2024) · Final-GY ASIF reconstruction · 2001–2009"),
  P(class = "lead", sprintf(paste("On the primary top-seven definition, the SO₂ coefficient is %s",
    "with SO₂ alone and %s after adding COD. The estimated change is %s, 95%% CI %s.",
    "Both models use the same %s firm-years."), num(b[model == "so2_only", estimate]),
    num(b[model == "additive", estimate]), num(d$estimate), ci(d$lower, d$upper), count(N))),
  tags$h2("Published benchmark and independent reconstruction"),
  P(sprintf(paste("The paper reports 859,267 firm-years from 115,154 firms. Our estimation sample",
    "contains %s firm-years from %s firms. The authors linked firms using the Brandt et al.",
    "procedure and could not release their estimation file. We observe the final-GY identities,",
    "so we can verify published statistics and compare models within our sample."), count(N), count(Firms))),
  table_html(bench),
  P("b is the difference in log employment response per percentage point of the provincial SO₂ target after 2005. The published SO₂ coefficient moves by −0.0003 when COD enters. The authors report the SO₂ slope only in Table 4(4)."),
  P(sprintf("In our primary reconstruction, adding COD makes the SO₂ slope less negative by %s (p = %s). The direction of that change differs from the published point estimates. Our confidence interval includes changes in either direction.",
    num(d$estimate), prob(d$p_value))),
  tags$h2("Where the firm-years come from"),
  table_html(flow[, .(Stage = stage, `Firm-years` = count(rows), Firms = count(firms))]),
  P(sprintf(paste("Fixed-effect estimation removes %s singleton row(s), leaving %s firm-years,",
    "%s province–industry clusters, %d provinces and %d manufacturing divisions."),
    count(common$singletons), count(N), count(common$clusters), summary$province_count, summary$industry_count)),
  P(sprintf("Mean employment in the constructed sample is %s (SD %s). The paper reports 285.61 (SD 466.93).",
    num(summary$mean_employment, 2), num(summary$sd_employment, 2))),
  fold("Annual counts and the historical ASIF comparison",
    P("Historical raw counts use original GY identifiers, the reported manufacturing sector, the 29 provinces, nonnegative employment, and continuous presence spanning 2004–2007. Historical cleaned counts use the October project file with the paper's provinces and divisions. These series have different linkage and cleaning. Published 2008 rows are inferred from Table 4(3), which omits 2008."),
    table_html(ann[, .(Year = year, `Historical raw, span` = count(raw),
      `October cleaned` = count(old), `Final-GY before FE` = count(rows),
      `Published` = ifelse(year == 2008, "91,837", "—"))]),
    table_html(historic[is.na(year), .(Source = input, Stage = stage, `Firm-years` = count(firm_years),
      Firms = count(firms))])),
  fold("Outcome, exposure and fixed effects",
    P(sprintf(paste("We take average employment when available, then year-end employment, then",
    "the remaining employment count. In these data, the total-employed field supplies 2003",
    "and the annual-average field supplies the other eight years. Continuity is assessed",
    "at the survey-presence stage. Removing zero-employment observations subsequently leaves",
    "%s firms with an internal gap in their outcome records.",
      "Pooled 1st and 99th percentiles are %s and %s employees. Original zeros are excluded for",
      "logarithms. The 2005 survey supplies employment, nominal gross output and age from the",
      "establishment year. Each variable gets its own deciles among firms with all three controls.",
      "Ties at a cutpoint enter the lower bin."), count(summary$gaps_after_outcome_cleaning),
      num(summary$lower_winsor, 0), num(summary$upper_winsor, 0))),
    P("All models absorb province × year, industry × year and province × industry fixed effects, plus each baseline decile × year. Standard errors are clustered by province × industry. The post period is 2006–2009."),
    P("Both official provincial targets are percentage-point reductions. The 29 SO₂ assignments match Appendix Table 1. Across provinces the unweighted correlation between targets is 0.741. Industry ranks use 2003–2005 average total discharges across the paper’s 30 manufacturing divisions. The primary empirical-quantile rule puts seven divisions in each high group. Interpolation puts eight there. Division 13 moves from C to B and division 14 from N to C. The authors’ published description is consistent with either cutoff.")),
  tags$h2("Employment before and after 2005"),
  tags$figure(tags$img(src = base64enc::dataURI(file = fig, mime = "image/png"),
    alt = "Published and reconstructed SO₂ event-study coefficients for 2001–2009, with separate panels for the top-seven and top-eight industry cutoffs."),
    tags$figcaption("Annual SO₂ coefficients relative to 2005. Vertical intervals are 95% cluster-robust intervals for the reconstruction. Published points come from Appendix Table 4. Its standard errors are rounded to three decimals. The vertical dotted line marks the policy start.")),
  test_table(tests[test == "pre_2001_2004"]),
  P(sprintf(paste("The SO₂-only event study shows little evidence of differential pre-policy trends.",
    "In the top-seven reconstruction, all four post-policy coefficients are negative and individually",
    "significant at 1%%. The 2008 and 2009 estimates are %s and %s, compared with −0.0044 and −0.0042 in the publication.",
    "These lead tests apply to the SO₂-only event study."), num(ev[cutoff == 7 & year == 2008, estimate]),
    num(ev[cutoff == 7 & year == 2009, estimate]))),
  fold("Annual coefficients and standard errors", table_html(event_tab)),
  tags$h2("What changes when COD enters?"),
  P("The table compares the SO₂ coefficient from the additive joint model with the SO₂-only coefficient on identical rows. Its interval accounts for the covariance between the two estimates, conditional on the observed regressors."),
  table_html(changes[, .(`High divisions` = cutoff, `Joint minus SO₂ only` = num(estimate),
    `95% CI` = ci(lower, upper), p = prob(p_value))]),
  P("S denotes high SO₂ only, C high COD only, B high on both, and N high on neither. The four-term model gives a separate slope to each pollutant in its own-only and both-high groups. The six-term model also estimates SO₂ in C and COD in S. All group slopes are relative to N."),
  P("For a comparison in employment units, the table uses a 10-percentage-point higher SO₂ target. It averages the S and B log slopes with their 2005 shares among high-SO₂ firm-years. Percentages equal 100 × (exp(weighted log change) − 1). Joint models hold COD fixed. The SO₂-only estimate uses its pooled high-versus-low slope, which also gives its model-implied high-versus-N contrast."),
  table_html(ext_table),
  P(sprintf("The S/B weights are %.1f%% / %.1f%% for seven divisions and %.1f%% / %.1f%% for eight.",
    100 * contrasts[cutoff == 7, weight_S][1], 100 * contrasts[cutoff == 7, weight_B][1],
    100 * contrasts[cutoff == 8, weight_S][1], 100 * contrasts[cutoff == 8, weight_B][1])),
  tags$h2("Industry-group coefficients"),
  P("Every term includes the post indicator. Estimates are in log points per 1 percentage point of the specified provincial target."),
  stat_table(7L), fold("Sensitivity with eight high divisions per pollutant", stat_table(8L)),
  tags$h2("Tests of pooling and cross-target effects"),
  P("The first test jointly compares SO₂ × S with SO₂ × B and COD × C with COD × B inside the four-term model. The second tests whether the two additional coefficients in the six-term model can be set to zero. The tests evaluate restrictions on differential employment responses."),
  test_table(tests[test != "pre_2001_2004"]),
  P(sprintf(paste("Allowing both cross-target slopes changes the primary weighted SO₂ employment contrast",
    "from %s%% in the restricted model to %s%% in the full model. The full-model 95%% interval is %s%%.",
    "The joint test of the cross-target terms gives p = %s under the seven-division rule and p = %s under",
    "the eight-division rule. Both the magnitude and the precision of pollutant-specific attribution depend",
    "on which restrictions the model imposes."),
    num(contrasts[cutoff == 7 & model == "restricted4", percent], 2),
    num(contrasts[cutoff == 7 & model == "full6", percent], 2),
    ci(contrasts[cutoff == 7 & model == "full6", percent_lower],
       contrasts[cutoff == 7 & model == "full6", percent_upper], 2),
    prob(tests[cutoff == 7 & test == "zero_cross_slopes", p_value]),
    prob(tests[cutoff == 8 & test == "zero_cross_slopes", p_value]))),
  fold("Firm-years and target variation by industry group",
    table_html(support[order(cutoff, group), .(`High divisions` = cutoff, Group = group,
      Divisions = industries, Provinces = provinces, `Firm-years` = count(firm_years),
      `2005 firm-years` = count(base2005_rows), `Distinct SO₂ targets` = distinct_so2_targets,
      `Distinct COD targets` = distinct_cod_targets)])),
  fold("Industry classifications and data sources",
    table_html(classification[, .(CIC = ind2, Industry = industry_zh,
      `SO₂ (10,000 tonnes)` = num(so2_2003_2005_mean_10k_t, 2),
      `COD (tonnes)` = num(cod_2003_2005_mean_t, 1), `Top 7` = group7, `Top 8` = group8)]),
    table_html(pol[, .(Province = province_name, Code = province_code,
      `SO₂ target (pp)` = num(so2_reduction_pp, 1), `COD target (pp)` = num(cod_reduction_pp, 1))])),
  tags$footer(P(sources), P("The common firm-year key SHA-256 is ", tags$code(ids$row_sha256[1]), "."))))
writeLines(enc2utf8(c("<!doctype html>", as.character(doRenderTags(doc)))),
           file.path(out, "report.html"), useBytes = TRUE)
