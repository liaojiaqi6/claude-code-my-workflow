# Shi and Xu (2018) Table 2: report from the saved cell-level reconstructions.
# Run after the panel, exposure and model scripts and the Stata verification master.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(htmltools)
library(ggplot2)

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1)
root <- if (length(args)) args[1] else "output/shi_xu_2018_table2_20261129"
read_table <- function(file) fread(file.path(root, file), encoding = "UTF-8")
est <- read_table("models/estimates.csv")
delta <- read_table("models/changes.csv")
bench <- read_table("models/benchmark.csv")
moments <- read_table("models/moments.csv")
id <- read_table("models/sample_identity.csv")
diagnostics <- read_table("models/diagnostic_estimates.csv")
diag_mom <- read_table("models/diagnostic_moments.csv")
diag_change <- read_table("models/diagnostic_changes.csv")
log_order <- read_table("log_order_models/estimates.csv")
log_change <- read_table("log_order_models/change.csv")
geo_cells <- read_table("export_log_order/values.csv")
df_audit <- read_table("log_order_models/df_corrections.csv")
native <- read_table("stata/native.csv")
flow <- read_table("panel/sample_flow.csv")
panel_summary <- read_table("panel/summary.csv")
overlap <- read_table("panel/eligibility_overlap.csv")
# Independent implementations must use identical cells, clusters and weights.
key <- c("outcome", "zero_rule", "model", "term")
cmp <- merge(est, native, by = key, suffixes = c("_r", "_stata"))
stopifnot(nrow(cmp) == 18L, !anyDuplicated(cmp, by = key),
          all(cmp$n_cells_r == cmp$n_cells_stata), all(cmp$n_clusters_r == cmp$n_clusters_stata),
          all(cmp$weight_total_r == cmp$weight_total_stata),
          all(id$single_joint_identical))
cmp[, `:=`(b_diff = estimate_r - estimate_stata, se_diff = se_r - se_stata, r2_diff = r2_r - r2_stata)]
stopifnot(max(abs(cmp$b_diff)) < 1e-7, max(abs(cmp$r2_diff)) < 1e-7,
          max(abs(cmp$se_diff / cmp$se_r)) < .01)
fwrite(cmp, file.path(root, "engine_check.csv"))
outcome_labels <- c(exporter_share = "Exporter share", ln_mean_exports = "Log mean exports among exporters")
rule_labels <- c(log_zero = "Log positives, zero coded 0", log1p = "Log of 1 + target", positive_only = "Both targets positive")
model_labels <- c(so2_only = "SO₂ only", joint = "SO₂ and COD")
money <- function(x) formatC(x, format = "f", digits = 1, big.mark = ",", width = 1)
num <- function(x, digits = 4) formatC(x, format = "f", digits = digits, width = 1)
cnt <- function(x) formatC(as.integer(x), format = "d", big.mark = ",", width = 1)
pval <- function(x) ifelse(x < .0001, "<0.0001", num(x))
interval <- function(lo, hi, digits = 4) paste0("[", num(lo, digits), ", ", num(hi, digits), "]")
bs <- function(b, se, digits = 4) paste0(num(b, digits), " (", num(se, digits), ")")
diagnostic_names <- c(named_2002 = "Appendix industries in 2002 classification", all_firm_mean = "All-firm export denominator")
table_html <- function(d) {
  rows <- lapply(seq_len(nrow(d)), function(i) tags$tr(lapply(d, function(x) tags$td(as.character(x[i])))))
  tags$div(class = "scroll", tags$table(tags$thead(tags$tr(lapply(names(d), function(n)
    tags$th(scope = "col", n)))), tags$tbody(rows)))
}
fold <- function(label, ...) tags$details(tags$summary(label), ...)
P <- tags$p
get_cond <- function(data, response, field) data[outcome == response][[field]][1]
main <- est[zero_rule == "log_zero"]
main_change <- delta[zero_rule == "log_zero"]
main_ids <- id[zero_rule == "log_zero"]
stopifnot(nrow(log_order)==3L, nrow(log_change)==1L,
          identical(log_change$weighted_key_sha256, main_ids[outcome=="ln_mean_exports",weighted_key_sha256]),
          all(log_order$n_cells==main_ids[outcome=="ln_mean_exports",n_cells]))
primary_summary <- merge(main_change,
  main[model == "joint" & term == "cod", .(outcome, cod = estimate, cod_se = se, cod_p = p)],
  by = "outcome")
bench_table <- bench[, .(Outcome = unname(outcome_labels[outcome]), `Paper b (SE)` = bs(published_b,published_se,3),
  `Our b (SE)` = bs(estimate,se), `Paper cells` = cnt(published_n), `Our cells` = cnt(n_cells),
  `Paper R²` = num(published_r2,3), `Our R²` = num(r2,3))]
matrix_table <- function(data) {
  x <- data[outcome %in% names(outcome_labels)]
  table_html(x[, .(Outcome = unname(outcome_labels[outcome]), Model = unname(model_labels[model]),
    Target = ifelse(term == "so2","SO₂","COD"), Estimate = num(estimate,5), `Clustered SE` = num(se,5),
    `95% CI` = interval(ci_low,ci_high,5), p = pval(p), Cells = cnt(n_cells))])
}
changes_table <- function(data) {
  table_html(data[, .(Outcome = unname(outcome_labels[outcome]), Rule = unname(rule_labels[zero_rule]),
    `SO₂ only` = num(single_so2,5), `SO₂ in joint` = num(joint_so2,5),
    Difference = num(delta,5), `95% CI for difference` = interval(ci_low,ci_high,5), p = pval(p))])
}
# Show a DDD contrast in familiar units on the common positive-target range.
prof <- copy(est[term == "so2"])
prof[, factor_ddd := log(2) * ifelse(zero_rule == "log1p", log(11/6), log(2))]
for (v in c("estimate","ci_low","ci_high")) {
  a <- prof[[v]] * prof$factor_ddd
  set(prof,j=paste0(v,"_effect"),value=ifelse(prof$outcome=="exporter_share",100*a,100*expm1(a)))
}
prof[, rule := factor(zero_rule, rev(names(rule_labels)), rev(unname(rule_labels)))]
prof[, series := factor(model, names(model_labels), unname(model_labels))]
prof[, panel := factor(outcome, names(outcome_labels),
       c("Exporter share (percentage points)", "Mean exports among exporters (%)"))]
# Use a native horizontal scale so each effect measure has its own numerical axis.
fig <- ggplot(prof, aes(y = rule, x = estimate_effect, xmin = ci_low_effect, xmax = ci_high_effect,
                        colour = series, shape = series)) +
  geom_vline(xintercept = 0, colour = "#82919b", linewidth = .35) +
  geom_pointrange(position = position_dodge(width=.4,orientation="y"), orientation="y", linewidth = .5) +
  facet_wrap(~panel,scales="free_x",nrow=2) +
  scale_colour_manual(values = c("#874c30","#1a4f8a"), labels=c("Single target","Joint targets")) +
  scale_shape_discrete(labels=c("Single target","Joint targets")) +
  labs(y=NULL,x="Estimated differential change in outcome",colour=NULL,shape=NULL) +
  theme_minimal(base_size=10.5) + theme(legend.position="bottom",strip.text=element_text(face="bold"),
    panel.grid.minor=element_blank(),panel.grid.major.y=element_blank())
img <- tempfile(fileext = ".png")
ggsave(img, fig, width = 9, height = 4.6, dpi = 160, type = "cairo", bg = "white")
css <- "body{max-width:1020px;margin:0 auto;padding:30px 20px 60px;color:#20313a;font:16px/1.55 system-ui,sans-serif;background:white}h1,h2{line-height:1.18;color:#153f58}h1{font-size:2.4rem}h2{margin-top:2.1rem}p{max-width:925px}table{border-collapse:collapse;width:100%;font-size:.91rem;font-variant-numeric:tabular-nums}th,td{text-align:right;border-bottom:1px solid #d9e3e6;padding:.43rem .55rem}th{background:#edf2f4}th:first-child,td:first-child{text-align:left}.scroll{overflow-x:auto}summary{cursor:pointer;color:#154d69;font-weight:600}details{margin:1rem 0}figure{margin:1.4rem 0}img{width:100%;height:auto}figcaption,.caption,footer{font-size:.90rem;color:#435763}a{color:#125d82}.lead{padding-left:1rem;border-left:3px solid #427594;font-size:1.09rem}code{overflow-wrap:anywhere}footer{padding-top:1rem;margin-top:2rem;border-top:1px solid #cedce1}@media(max-width:640px){body{padding:15px 12px}h1{font-size:1.7rem}}"
fmt_rule <- function(x) unname(rule_labels[x])
doc <- tags$html(lang = "en", tags$head(tags$meta(charset = "utf-8"),
  tags$meta(name="viewport",content="width=device-width,initial-scale=1"),
  tags$title("Shi and Xu’s export regressions with SO₂ and COD"),tags$style(HTML(css))),
  tags$body(tags$h1("Shi and Xu’s export regressions with SO₂ and COD"),
  P("Table 2 reconstruction · Provincial targets and continuous manufacturing industry emissions · 2002–2009"),
  P(class = "lead", sprintf(paste("The final-GY ASIF reconstruction does not reproduce either negative SO₂ result in the published Table 2 at its reported significance level.",
    "Adding COD changes the SO₂ coefficient on exporter share from %s to %s",
    "and on log exports among exporters from %s to %s. Each comparison uses identical province–industry–year",
    "cells and firm-count weights within that outcome."),
    num(get_cond(primary_summary,"exporter_share","single_so2"),5),num(get_cond(primary_summary,"exporter_share","joint_so2"),5),
    num(get_cond(primary_summary,"ln_mean_exports","single_so2"),5),num(get_cond(primary_summary,"ln_mean_exports","joint_so2"),5))),
  tags$h2("Reconstruction of Table 2"),
  table_html(bench_table),
  P(sprintf(paste("The published panel has 2,109,196 firm-years. The reconstructed exporter-share sample contains %s",
    "firm-years. Its weighted exporter share is %s, compared with 0.263 in the paper. Among positive-export cells,",
    "the weighted mean of the cell averages among exporters is %s thousand 1998 yuan, compared with 17,640.213 in Table 1."),
    cnt(get_cond(main_ids,"exporter_share","weight_total")),num(get_cond(moments,"exporter_share","aweighted_mean"),4),
    money(get_cond(moments,"ln_mean_exports","aweighted_mean")))),
  P(if (all(bench$all_match)) "Both displayed columns match N, b, clustered SE and R² at printed precision. The exact source firm-year identities remain unverified." else
    "Neither published SO₂ coefficient is reproduced. The participation estimate changes sign. The export-value estimate is closer to zero. Although the exporter-share mean and standard deviation round to the published 0.263 and 0.186, the firm counts, cell counts and average export value differ. The authors’ exact firm-year selection, concordance and zero-target code remain unavailable."),
  tags$h2("Single-target versus joint models"),
  P("The SO₂ and COD regressors are each the transformed provincial target multiplied by the post-2005 indicator and log national industry discharges averaged over 2003–2005. The joint model includes both regressors. All models have province × year, industry × year and province × industry fixed effects. Each cell is weighted by its total eligible firm count, including in the positive-export value sample. Standard errors are clustered by province × industry."),
  fold("Regression equation",P("Yₚⱼₜ = βS Xˢₚⱼₜ + βC Xᶜₚⱼₜ + αₚₜ + γⱼₜ + δₚⱼ + εₚⱼₜ."),
    P("For each pollutant, X is the product of the transformed provincial reduction target, the 2006–2009 indicator and log baseline national industry emissions. The SO₂-only model sets βC to zero. Province p, manufacturing division j and year t index the observations.")),
  P("These weighted OLS estimates describe how export outcomes changed after 2005 across provinces with different reduction targets and industries with different baseline emissions. Shi and Xu use an instrumental variable in Table 3 to address the possibility that export conditions influenced target assignment."),
  matrix_table(main),
  P("The difference below is the joint SO₂ slope minus the SO₂-only slope. Its interval accounts for covariance between the fits on the same weighted cells, conditional on the observed design. With one added regressor, this difference equals the joint COD coefficient times a fixed factor determined by the correlation between the two exposures after removing fixed effects. The corresponding p-value and the joint COD p-value therefore test the same restriction here."),
  changes_table(main_change),
  P("Adding COD raises the SO₂ participation coefficient slightly (p = 0.311 for the change). For export value it moves the SO₂ coefficient down by 0.0170 (p = 0.064). The 95% confidence interval includes zero in both cases. The positive COD coefficient in the value equation is a conditional association among each year's exporters. Both their sales and the mix of firms exporting can change."),
  P(sprintf("The export-value finding depends on giving large exporters their full contribution to the cell mean. When each exporter’s value is logged before averaging, the SO₂ change is %s (p = %s) on exactly the same cells. The final disclosure gives both specifications.",num(log_change$delta,4),pval(log_change$p))),
  tags$h2("How zero provincial targets enter"),
  P("The main specification takes natural logs of positive reduction targets measured in percentage points (10 for a 10% target) and assigns a transformed value of zero to zero targets. Thus zero receives the same transformed value as a 1% target. The authors give no explicit transformation for zeros. Five zero-SO₂ provinces could account for at most five sets of 30 × 8 cells. Dropping all five would leave at most 6,240, below the published 7,137."),
  P("Hainan, Tibet, Gansu, Qinghai and Xinjiang have zero SO₂ targets. All except Gansu also have zero COD targets. The first sensitivity uses log(1 + target) for every province and keeps all eligible cells. The second keeps only provinces with both targets positive and uses ordinary logs. SO₂-only and joint models have matched cells within both sensitivities."),
  tags$figure(tags$img(src=base64enc::dataURI(file=img,mime="image/png"),alt="SO₂-only and joint estimates of changes in exporter participation and value under three zero-target conventions."),
    tags$figcaption("For a provincial SO₂ target of 10% versus 5%, compare the post-policy response of an industry with twice another industry's baseline SO₂ discharges. The joint contrast holds COD exposure fixed. Intervals use province–industry clustering. The positive-target-only row uses a smaller sample.")),
  P("Under the main convention, the plotted comparison corresponds to +0.05 percentage points in exporter share with SO₂ alone and +0.09 points with both targets. For mean exports among exporters the corresponding estimates are −0.13% and −0.94%. Across all three zero conventions, adding COD lowers the SO₂ export-value coefficient by 0.0170 to 0.0185. Its p-value ranges from 0.064 to 0.083."),
  fold("Coefficients, changes and sample sizes for the two sensitivities",
    changes_table(delta[zero_rule!="log_zero"]),
    table_html(est[zero_rule!="log_zero",.(Outcome=unname(outcome_labels[outcome]),Rule=fmt_rule(zero_rule),
       Model=unname(model_labels[model]),Target=ifelse(term=="so2","SO₂","COD"),Estimate=num(estimate,5),SE=num(se,5),
       p=pval(p),Cells=cnt(n_cells))])),
  tags$h2("Construction of the two outcomes"),
  P("Start with one preferred final-GY ASIF record per firm-year in manufacturing. A recorded zero export value counts as a nonexporter. Missing or negative export records are excluded from the denominator. Divide the number of exporters by the number of eligible firms in each cell. For export value, take the arithmetic mean of real export delivery values among positive exporters, then its logarithm. Zero-export cells contribute to participation only."),
  fold("Cell counts and weights used by each model pair",
    table_html(id[,.(Outcome=unname(outcome_labels[outcome]),Rule=fmt_rule(zero_rule),Cells=cnt(n_cells),
      Provinces=provinces,Industries=industries,Clusters=cnt(n_clusters),
      `Sum of firm counts`=cnt(weight_total),`Zero SO₂ cells`=cnt(zero_so2_cells),
      `Zero COD cells`=cnt(zero_cod_cells))])),
  fold("Firm-year selection and accounting checks",
    P("The paper cites earlier ASIF cleaning procedures. We adapted the available-field checks described by Yu (2015). Firms need observed assets, sales and output, and at least eight employees. We require net fixed assets in 2002–2007. This field is missing throughout 2008–2009. An observed value of current assets, fixed assets or net fixed assets above total assets excludes the record. Recorded opening years and months must be valid. We use recorded 2004 output wherever available and substitute sales minus beginning inventory plus ending inventory for missing output where all three inputs are observed."),
    P("Export delivery values are deflated using the industry output-price index (1998 = 100). Each price index is common to all firms in an industry and year, so it changes the export level reported in the summary statistics. The industry × year fixed effects absorb the deflator when the outcome is log mean exports."),
    table_html(flow[,.(Stage=stage,`Firm-years`=cnt(rows),Firms=cnt(firms),`With 1994 assignment`=cnt(has_old),`With 2002 assignment`=cnt(has_named))]),
    table_html(panel_summary[,.(Classification=classification,Screens=screening,`Firm-years`=cnt(firm_years),`All cells`=cnt(participation_cells),`Positive-export cells`=cnt(value_cells))]),
    tags$a(href="https://mjyu.lnu.edu.cn/docs/15.pdf","Yu (2015), data cleaning, p. 950")),
  fold("Industry mapping and export-value denominator checks",
    P("The paper describes mapping survey firms to the 1994 classification. The supplement names 30 industries. We keep each assignment that identifies a single historical division, and link those divisions to the 30 named emissions categories by activity. For recycling, we use historical code 62 only when the later code explicitly identifies recycling. The supplement lists no separate munitions industry. SO₂ industry totals cover 2003–2005 for 29 industries. For recycling, the source has a value only for 2004, which we use. COD covers all three years for all 30 industries."),
    P("The reconstructed provincial SO₂ targets and industry SO₂ values match all four published means and standard deviations at printed precision. The industry source labels its SO₂ unit as 10,000 tonnes and Table 1 prints 1,000 tonnes. A common change of units adds a constant to log industry emissions. Its contribution is absorbed by the province × year effects and leaves both slopes unchanged."),
    P(sprintf("The 2002 classification check uses the same firm screens. %s firm-years qualify for both assignments, %s only for the historical classification and %s only for the 2002 classification. The second check holds every positive-export cell and its weight fixed and divides cell exports by all eligible firms. The primary outcome uses the exporter denominator specified in Section 4.",cnt(sum(overlap$both)),cnt(sum(overlap$primary_only)),cnt(sum(overlap$named_only)))),
    P("Under the 2002 classification, adding COD lowers the export-value SO₂ coefficient by 0.0190 (p = 0.036). Its direction agrees with the main estimate, while the inference at 5% depends on the classification. With all firms in the export-value denominator, the weighted mean falls to 22,787 thousand yuan and the SO₂-only slope is −0.0065. The published mean is 17,640 and the slope is −0.042. This check cannot establish which denominator the authors implemented."),
    table_html(diag_change[,.(Check=unname(diagnostic_names[case]),Outcome=unname(outcome_labels[outcome]),`SO₂ only`=num(single_so2,5),
      `SO₂ in joint`=num(joint_so2,5),Difference=num(delta,5),`95% CI`=interval(ci_low,ci_high,5))]),
    table_html(diag_mom[,.(Check=unname(diagnostic_names[case]),Outcome=unname(outcome_labels[outcome]),Cells=cnt(cells),
      `Weighted mean before logs`=ifelse(outcome=="exporter_share",num(aweighted_mean,4),money(aweighted_mean)))])),
  fold("Column 2 wording and the order of averaging and logging",
    P("Section 4 describes taking the log of mean export value among exporters, which defines the main estimate. The Table 2 heading reads “Average Ln(export)”. As a check, we first take the natural log of each positive export value and then average those logs across exporters in the cell. This gives less influence to very large exporters within a cell. The province–industry–year cells, firm-count weights and zero-target rule are identical to the primary value model."),
    table_html(log_order[,.(Model=unname(model_labels[model]),Target=ifelse(term=="so2","SO₂","COD"),
      Estimate=num(estimate,5),`Clustered SE`=num(se,5),`95% CI`=interval(ci_low,ci_high,5),p=pval(p),Cells=cnt(n_cells))]),
    P(sprintf("With this alternative averaging order the SO₂-only estimate is %s, compared with the published −0.042. Adding COD changes it by %s (95%% CI %s, p = %s).",
      num(log_order[model=="so2_only",estimate],4),num(log_change$delta,4),
      interval(log_change$ci_low,log_change$ci_high),pval(log_change$p))),
    P(sprintf("In levels, the firm-count-weighted average of the cell geometric means is %s thousand 1998 yuan. It is closer to the Table 1 level of 17,640.213, but the SO₂ slope still differs from Table 2. The evidence does not establish the authors’ order of operations.",money(weighted.mean(geo_cells$geo_mean_real_exports,geo_cells$weight))))),
  tags$footer(P(sprintf("R and Stata/reghdfe independently fitted the primary comparisons and zero-target sensitivities. The two programs agree on coefficients, cell identities, weights and cluster counts. Their default finite-sample corrections for fixed effects differ by %d parameters, giving a maximum relative difference of %.2f%% in clustered standard errors. Both equations retain singleton fixed-effect cells, which supply no within-group identifying variation.",unique(df_audit$k_default - df_audit$k_implied_stata),100*max(abs(cmp$se_diff/cmp$se_r)))),
    tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=8","Shi and Xu (2018), Table 2"),
    " · ",tags$a(href="https://ars.els-cdn.com/content/image/1-s2.0-S0095069617303522-mmc1.docx","Publisher’s appendix"))))
writeLines(enc2utf8(c("<!doctype html>",as.character(doRenderTags(doc)))),file.path(root,"report.html"),useBytes=TRUE)
