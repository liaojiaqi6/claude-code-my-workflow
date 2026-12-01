# Publish one verified HTML report for final-GY ASIF and CESD under I1.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(jsonlite)
})
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")
root <- "output/final_gy_i1_production_cesd_20261120"
gate_dir <- file.path(root, "gate")
est_dir <- file.path(root, "estimates")
final <- file.path(root, "report")
stopifnot(!dir.exists(final))
gate <- verify_hazard_stage(gate_dir)
est <- verify_hazard_stage(est_dir)
stopifnot(identical(est$inputs, tools::md5sum(names(est$inputs))), est$model_count == 244L)
tab <- readRDS(file.path(est_dir, "tables.rds"))
diag <- readRDS(file.path(gate_dir, "diagnostics.rds"))
code_md5 <- tools::md5sum(c("scripts/R/final_gy_i1_production_cesd_report.R", names(est$code_md5)))
work <- tempfile(".report_", tmpdir = root)
dir.create(file.path(work, "figures"), recursive = TRUE)

outcomes <- data.table(
  id = c(names(gate$outcome_years), "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
    "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share", "so2_removal_share",
    "ww_facility", "exhaust_facility", "cod_tons", "so2_tons"),
  title = c("Employment", "Real gross output", "Real sales", "Real operating profit", "Real value added",
    "Real fixed capital", "Real investment", "Investment rate (winsorized)", "Investment rate (raw)",
    "COD emissions", "SO2 emissions", "COD emissions intensity", "SO2 emissions intensity",
    "COD generated", "SO2 generated", "COD removal share", "SO2 removal share", "Wastewater facility",
    "Exhaust-gas facility", "COD emissions", "SO2 emissions"),
  unit = c(rep("Log points", 3), "IHS units", "IHS units", "Log points", "IHS units", "Fraction", "Fraction",
    rep("Log points", 4), "IHS units", "IHS units", "Fraction", "Fraction", "Probability", "Probability",
    "Log conditional mean (PPML)", "Log conditional mean (PPML)")
)
stopifnot(!anyDuplicated(outcomes$id), setequal(outcomes$id, tab$model_plan$outcome))
cross <- intToUtf8(215)
model_names <- c(Broad = "1. Broad", `Drop other-only` = "2. Drop other-only controls",
  Exclusive = "3. Drop both-high industries", Six = "4a. Full six-term joint", Four = "4b. Restricted four-term joint")
sample_names <- c(final_gy = "Final-GY production", base = "CESD stayer panel",
  zero_to_missing = "CESD zero-to-missing variant")
joint_paths <- setNames(paste(hazard_paths$pollutant, hazard_paths$group, sep = cross), hazard_paths$path)
base_ols <- tab$coefficients[estimator == "OLS" & sample %chin% c("final_gy", "base")]
base_outcomes <- unique(base_ols[, .(dataset, outcome)])
stopifnot(nrow(base_outcomes) == 19L, all(base_ols$path %chin% c(names(joint_paths), "so2_pooled", "cod_pooled")))

#' Plot the verified year coefficients and insert the omitted year for reference.
event_plot <- function(values, outcome_id) {
  stopifnot(nrow(values) > 0L, all(values$dynamic), !any(values$year == 2005L))
  v <- copy(values)
  ref <- unique(v[, .(model, path, comparison)])[, `:=`(year = 2005L, estimate = 0, conf_low = 0, conf_high = 0)]
  v <- rbindlist(list(v, ref), use.names = TRUE, fill = TRUE)
  v[, panel := factor(path, levels = names(joint_paths), labels = joint_paths)]
  v[, series := factor(model, levels = c("Six", "Four"), labels = c("Full six-term", "Restricted four-term"))]
  stopifnot(!anyNA(v$panel), !anyNA(v$series))
  offset <- position_dodge(width = 0.28)
  title <- outcomes[id == outcome_id, title]
  unit <- outcomes[id == outcome_id, unit]
  figure <- ggplot(v, aes(year, estimate, colour = series, shape = series, group = series)) +
    geom_hline(yintercept = 0, linewidth = 0.40, colour = "#95a5a6") +
    geom_vline(xintercept = 2005.5, linetype = "dashed", linewidth = 0.40, colour = "#95a5a6") +
    geom_line(position = offset, linewidth = 0.48) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), position = offset, width = 0.11, linewidth = 0.45) +
    geom_point(position = offset, size = 1.8) +
    scale_color_manual(values = c("#1a4f8a", "#c0392b")) +
    scale_x_continuous(breaks = seq.int(min(v$year), max(v$year))) +
    facet_wrap(vars(panel), ncol = 3L) +
    labs(x = "Calendar year", y = paste(unit, "per 10 target points"), colour = NULL, shape = NULL) +
    theme_minimal(base_size = 12) + theme(legend.position = "bottom",
      panel.grid.minor = element_blank(), strip.text = element_text(face = "bold", colour = "#2c3e50"),
      axis.text.x = element_text(size = 8))
  stem <- paste0("joint_", outcome_id)
  paths <- file.path("figures", paste0(stem, c(".png", ".pdf")))
  for (i in seq_along(paths)) {
    device <- if (i == 1L) "png" else grDevices::cairo_pdf
    ggsave(file.path(work, paths[i]), figure, device = device, width = 11,
      height = 6, dpi = 180, bg = "transparent")
  }
  png <- file.path(work, paths[1L])
  embedded <- base64_enc(readBin(png, "raw", n = file.info(png)$size))
  sprintf(paste0("<figure><img src='data:image/png;base64,%s' alt='%s event-study estimates with city-clustered 95%% intervals' loading='lazy'>",
    "<figcaption>%s. The dashed line marks the start of the policy period. ",
    "<a href='%s'>Figure PDF</a></figcaption></figure>"), embedded, title, title, paths[2L])
}

fmt_n <- function(value) format(value, big.mark = ",", scientific = FALSE, trim = TRUE)
fmt <- function(value) ifelse(is.na(value), "&mdash;", formatC(value, digits = 3L, format = "f"))
fmt_p <- function(value) ifelse(!is.na(value) & value < 0.001, formatC(value, digits = 2L, format = "e"), fmt(value))
range95 <- function(low, high) paste0("[", fmt(low), ", ", fmt(high), "]")
html_table <- function(value, caption) {
  heads <- paste0("<th scope='col'>", names(value), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(value)), function(i) paste0("<tr><th scope='row'>", value[[1L]][i],
    "</th>", paste0("<td>", unlist(value[i, -1L, with = FALSE]), "</td>", collapse = ""), "</tr>"), character(1L))
  paste0("<div class='table'><table><caption>", caption, "</caption><thead><tr>", heads,
    "</tr></thead><tbody>", paste(rows, collapse = "\n"), "</tbody></table></div>")
}

samples <- tab$model_samples[, .(model_id, nobs, firms, cities, first_year, last_year)]

#' Format one outcome's static ladder, with full joint and restricted joint last.
static_table <- function(values, unit) {
  v <- samples[values, on = "model_id"]
  v[, `:=`(step = match(model, names(model_names)), arm_order = match(arm, c("SO2", "COD", "Joint")),
    path_order = match(path, c("so2_pooled", "cod_pooled", names(joint_paths))))]
  setorder(v, step, arm_order, path_order)
  v[, contrast := fifelse(arm == "Joint", joint_paths[path], paste0(pollutant, cross, group))]
  html_table(v[, .(Specification = model_names[model], Term = contrast,
    Groups = fifelse(arm == "Joint", "N reference", comparison), Estimate = fmt(estimate),
    `95% CI` = range95(conf_low, conf_high), `Raw p` = fmt_p(p_value), `Holm p` = fmt_p(p_holm),
    `Firm-years` = fmt_n(nobs), Cities = fmt_n(cities))],
    paste(unit, "per 10-percentage-point higher city target"))
}

pages <- vector("list", nrow(base_outcomes))
for (i in seq_len(nrow(base_outcomes))) {
  sector_name <- base_outcomes$dataset[i]
  outcome_id <- base_outcomes$outcome[i]
  label <- outcomes[id == outcome_id, title]
  unit <- outcomes[id == outcome_id, unit]
  rows <- base_ols[dataset == sector_name & outcome == outcome_id]
  event <- rows[dynamic == TRUE & model %chin% c("Six", "Four")]
  joint <- samples[event[model == "Six", .(model_id = unique(model_id))], on = "model_id"]
  stopifnot(nrow(joint) == 1L, nrow(rows[dynamic == FALSE]) == 16L)
  body <- c(static_table(rows[dynamic == FALSE], unit), event_plot(event, outcome_id))
  pages[[i]] <- list(dataset = sector_name, html = c(sprintf(paste0("<details class='outcome'%s id='%s'><summary>",
    "<span>%s</span><small>%s firm-years in the joint event study &middot; %s to %s</small></summary>"),
    if (outcome_id %chin% c("ln_real_output", "ln_cod")) " open" else "", outcome_id, label,
    fmt_n(joint$nobs), joint$first_year, joint$last_year), body, "</details>"))
}

panel_display <- tab$panel_sizes[, .(Dataset = dataset, Sample = sample_names[sample],
  `Firm-years` = fmt_n(rows), Firms = fmt_n(firms), Cities = fmt_n(cities), Industries = fmt_n(industries))]
flow <- diag$asif_sample_flow[, .(Stage = stage, `Firm-years` = fmt_n(rows), Firms = fmt_n(firms),
  Cities = fmt_n(cities), Industries = fmt_n(industries))]
pre_only <- diag$asif_firm_timing[post_observed == FALSE, sum(firms)]
coverage <- diag$asif_2004_output
omnibus <- tab$tests[test == "pre_all" & dynamic == TRUE & model %chin% c("Six", "Four")]
omnibus <- omnibus[order(match(dataset, c("ASIF", "CESD")), match(outcome, outcomes$id), match(model, c("Six", "Four")))]
omnibus_display <- omnibus[, .(Outcome = outcomes$title[match(outcome, outcomes$id)],
  Model = model_names[model], `Raw p` = fmt_p(p_value), `Holm p` = fmt_p(p_holm), `Leads` = df_num)]
dataset_for_omnibus <- omnibus$dataset
output_leads <- omnibus[outcome == "ln_real_output", fmt_p(p_value)]
emission_leads <- omnibus[model == "Six" & outcome %chin% c("ln_cod", "ln_so2"), fmt_p(p_holm)]
rejections <- omnibus[model == "Six", .(reject = sum(p_holm < .05), outcomes = .N), by = dataset]
stopifnot(length(output_leads) == 2L, length(emission_leads) == 2L,
  all(omnibus[model == "Six" & outcome %chin% c("ln_cod", "ln_so2"), p_holm < .05]))
robust_ids <- unique(tab$coefficients[sample == "zero_to_missing" | estimator == "PPML", .(sample, estimator, outcome)])
robust <- unlist(lapply(seq_len(nrow(robust_ids)), function(i) {
  checks <- robust_ids[i]
  vals <- tab$coefficients[checks, on = .(sample, estimator, outcome), nomatch = 0L]
  label <- outcomes[id == checks$outcome, title]
  c(sprintf("<h3>%s &middot; %s</h3>", label,
    if (checks$estimator == "PPML") "PPML in tons" else "Zero-to-missing variant"),
    static_table(vals, outcomes[id == checks$outcome, unit]))
}), use.names = FALSE)
dataset_html <- function(name) unlist(lapply(Filter(function(x) x$dataset == name, pages), `[[`, "html"), use.names = FALSE)

html <- c(
  "<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'>",
  "<title>Final-GY ASIF production and CESD pollution | I1</title>",
  paste0("<style>body{margin:0;background:#fff;color:#172937;font:16px/1.58 system-ui,sans-serif}main{max-width:1120px;margin:auto;padding:3rem 1.35rem 4rem}",
    "h1{font-size:clamp(2rem,5vw,3.15rem);line-height:1.08;letter-spacing:-.04em;margin:.45rem 0 1rem}",
    "h2{font-size:1.55rem;color:#173c5d;margin:2.4rem 0 .6rem}h3{font-size:1.1rem;margin:1.45rem 0 .4rem}",
    "p{max-width:82ch}header{border-bottom:3px solid #1a4f8a;padding-bottom:1rem}",
    "a{color:#1a4f8a;text-underline-offset:.2em}nav{display:flex;gap:.65rem 1.35rem;flex-wrap:wrap;margin:.9rem 0 .15rem}",
    ".small,figcaption,caption,small{color:#435463;font-size:.88rem}.table{overflow-x:auto;margin:.75rem 0 1.2rem}",
    "table{width:100%;border-collapse:collapse;font-size:.86rem;font-variant-numeric:tabular-nums}",
    "td,th{padding:.48rem .58rem;border-bottom:1px solid #dbe2e7;text-align:right;white-space:nowrap}",
    "th:first-child{text-align:left}thead{background:#eff4f8}tbody th{font-weight:600}caption{text-align:left;margin-bottom:.45rem}",
    "details{border-bottom:1px solid #dbe2e7;margin:.3rem 0}summary{display:list-item;color:#173c5d;cursor:pointer;font-weight:650;padding:.7rem 0}",
    "summary small{font-weight:400;margin-left:.8rem}summary:focus-visible{outline:2px solid #1a4f8a;outline-offset:3px}",
    "figure{margin:1rem 0 1.2rem}img{display:block;width:100%;height:auto}",
    "figcaption{padding-top:.35rem}li{margin:.38rem 0}@media(max-width:580px){main{padding:1.8rem 1rem 3rem}summary small{display:block;margin:.2rem 0 0 1rem}}",
    "</style></head><body><main>"),
  "<header><p class='small'>11th Five-Year Plan &middot; 20 November 2026</p><h1>Final-GY ASIF production and CESD pollution</h1>",
  "<p>I1 emission intensity &middot; Static industry comparisons and event studies, 2001 to 2009</p>",
  "<nav aria-label='Report sections'><a href='#samples'>Samples and methods</a><a href='#asif'>ASIF production</a><a href='#cesd'>CESD pollution</a><a href='#downloads'>Downloads</a></nav></header>",
  "<section id='samples'><h2>Samples and methods</h2>",
  html_table(panel_display, "Analysis panels before each outcome's availability and fixed-effect exclusions"),
  "<details><summary>ASIF sample construction and outcome definitions</summary>",
  paste0("<p>The sample uses manufacturing firms with consistent assigned city and two-digit industry and complete targets and deflators. ",
    "The first assigned year must be 2004 or earlier. Employment must be at least 30. Accounting checks require finite assets, sales, output, ",
    "and employment, admissible asset components and depreciation, and four or more years spanning every original assigned year.</p>"),
  sprintf(paste0("<p>For comparability with the approved production specification, all 2004 rows use main-business product sales ",
    "minus beginning inventory plus ending inventory as gross output. The formula yields finite output for %s of %s rows ",
    "at that step. The source gross-output field is finite on %s of those rows. The analysis allows early last years, ",
    "and %s retained firms have pre-policy observations only.</p>"), fmt_n(coverage$constructed_finite), fmt_n(coverage$rows),
    fmt_n(coverage$reported_finite), fmt_n(pre_only)),
  html_table(flow, "ASIF sample flow"),
  paste0("<p>We winsorize employment, output, sales, generated value added, operating profit, and fixed assets at the pooled 0.5th and 99.5th percentiles ",
    "on the retained panel. Value added is completed gross output less intermediate inputs plus VAT. Real investment is the consecutive-year change ",
    "in fixed assets at original cost, deflated by the current investment price index. The rate divides that change by positive lagged real fixed capital. ",
    "Value added ends in 2007, and the investment outcomes use 2002 through 2007.</p></details>"),
  "<details><summary>CESD sample and outcome definitions</summary>",
  paste0("<p>CESD uses its verified stayer panel with source CESD firm IDs. Firms have observations before and after 2006 and a stable city and industry. ",
    "The log outcomes use emissions in kilograms and intensity divides those kilograms by reported CESD output. ",
    "Generation enters as the inverse hyperbolic sine of tons. Removal shares divide removed by generated pollution after the accounting check. ",
    "Facility outcomes indicate a positive reported facility count.</p>"),
  paste0("<p>The zero-to-missing variant checks that recoding recorded zeros leaves the four log outcomes intact, since both panels require positive emissions. ",
    "The PPML check uses emissions in tons and includes recorded zeros on its estimable sample.</p></details>"),
  "<details><summary>I1 industry groups, models, and inference</summary>",
  paste0("<p>S and C are high-intensity industries for only SO2 and only COD, respectively. B is high for both and N high for neither. ",
    "Each static ladder step interacts one target with its indicated focal group and Post. In the full joint model, ",
    "each target is interacted with S, C, and B and with Post. The restricted joint model keeps SO2&times;S, SO2&times;B, COD&times;C, and COD&times;B. ",
    "Both joint models use N as the reference. Each target is signed and divided by 10.</p>"),
  paste0("<p>The models include city by year, industry by year, and city by industry fixed effects and cluster by city. Post starts in 2006. ",
    "Event studies replace Post with separate year indicators and omit 2005. The raw lead tests use a city-clustered Wald F statistic. ",
    "Holm families are defined by dataset, panel, estimator, joint or ladder specification, model form, and test type across outcomes. ",
    "The CSV gives the exact family for each estimate and test.</p>"),
  paste0("<p>For logged outcomes, multiplying the coefficient by 100 gives an approximate percentage change per 10 target points. ",
    "For fractions and probabilities, multiplying by 100 gives percentage points. IHS coefficients use transformed units. ",
    "PPML coefficients are on the log conditional mean scale.</p></details></section>"),
  "<section id='asif'><h2>ASIF production and investment</h2>",
  sprintf(paste0("<p>For log real gross output, the raw omnibus pre-trend p-values are %s in the full six-term model ",
    "and %s in the restricted four-term model. Across ASIF outcomes, the full model rejects the joint pre-trend test ",
    "for %s of %s outcomes after Holm adjustment.</p>"), output_leads[1L], output_leads[2L],
    rejections[dataset == "ASIF", reject], rejections[dataset == "ASIF", outcomes]),
  "<details><summary>Omnibus pre-trend tests by ASIF outcome</summary>",
  html_table(omnibus_display[dataset_for_omnibus == "ASIF"], "Pre-policy leads in the full and restricted joint models"), "</details>",
  dataset_html("ASIF"), "</section>",
  "<section id='cesd'><h2>CESD pollution behavior</h2>",
  sprintf(paste0("<p>The full six-term models reject the joint pre-trend test for both log COD and log SO2 emissions. ",
    "The Holm-adjusted p-values are %s for COD and %s for SO2. Across CESD outcomes, %s of %s full models reject ",
    "after adjustment. These pre-policy differences limit a causal reading of the static emissions estimates.</p>"),
    emission_leads[1L], emission_leads[2L], rejections[dataset == "CESD", reject], rejections[dataset == "CESD", outcomes]),
  "<details><summary>Omnibus pre-trend tests by CESD outcome</summary>",
  html_table(omnibus_display[dataset_for_omnibus == "CESD"], "Pre-policy leads in the full and restricted joint models"), "</details>",
  dataset_html("CESD"), "<details><summary>CESD zero-coding and PPML checks</summary>", robust, "</details></section>",
  "<section id='downloads'><h2>Downloads</h2><ul>",
  "<li><a href='../estimates/coefficients.csv'>Static and event-study coefficients</a> &middot; <a href='../estimates/tests.csv'>Wald and pre-trend tests</a></li>",
  "<li><a href='../estimates/model_samples.csv'>Exact model sample counts</a> &middot; <a href='../estimates/model_plan.csv'>Model schedule</a> &middot; <a href='../estimates/fit_warnings.csv'>Fit warnings</a></li>",
  "<li><a href='../gate/asif_sample_flow.csv'>ASIF sample flow</a> &middot; <a href='../gate/asif_2004_output.csv'>2004 gross-output construction</a> &middot; <a href='../gate/asif_winsor.csv'>ASIF winsor bounds</a></li>",
  "<li><a href='../estimates/panel_sizes.csv'>Panel counts</a> &middot; <a href='../estimates/outcome_support.csv'>Outcome coverage</a> &middot; <a href='../estimates/group_year_support.csv'>I1 group and year support</a></li>",
  "</ul></section></main></body></html>"
)
writeLines(enc2utf8(html), file.path(work, "results.html"), useBytes = TRUE)
figures <- list.files(file.path(work, "figures"))
stopifnot(length(figures) == 2L * nrow(base_outcomes),
  sum(grepl("\\.png$", figures)) == nrow(base_outcomes), sum(grepl("\\.pdf$", figures)) == nrow(base_outcomes),
  identical(code_md5, tools::md5sum(names(code_md5))),
  identical(gate, verify_hazard_stage(gate_dir)), identical(est, verify_hazard_stage(est_dir)))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5,
  estimate_manifest = tools::md5sum(file.path(est_dir, "manifest.rds")), session = sessionInfo()))
invisible(verify_hazard_stage(final))
message("Published final-GY ASIF and CESD I1 HTML report.")
