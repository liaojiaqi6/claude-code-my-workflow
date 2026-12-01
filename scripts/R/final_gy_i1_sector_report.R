# Render the pre-regression coverage audit or the complete self-contained report.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

root <- "output/final_gy_i1_industrial_20261123"
gate_dir <- file.path(root, "gate")
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, args %chin% c("coverage", "complete"))
coverage_only <- args == "coverage"
gate <- verify_hazard_stage(gate_dir)
final <- file.path(root, "report")
stopifnot(if (coverage_only) !file.exists(file.path(root, "coverage.html")) else !dir.exists(final))

escape <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  x <- gsub('"', "&quot;", x, fixed = TRUE)
  gsub("'", "&#39;", x, fixed = TRUE)
}
fmt_n <- function(x) ifelse(is.na(x), "—", format(x, big.mark = ",", scientific = FALSE, trim = TRUE))
fmt <- function(x, digits = 3L) ifelse(is.na(x), "—", formatC(x, digits = digits, format = "f"))
fmt_p <- function(x) ifelse(!is.na(x) & x < .001, formatC(x, digits = 2L, format = "e"), fmt(x))
interval <- function(a, b) paste0("[", fmt(a), ", ", fmt(b), "]")
html_table <- function(x, caption) {
  stopifnot(nrow(x) > 0L, ncol(x) > 1L)
  header <- paste0("<th scope='col'>", escape(names(x)), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(x)), function(i) {
    cells <- escape(unlist(x[i], use.names = FALSE))
    paste0("<tr><th scope='row'>", cells[1L], "</th>",
      paste0("<td>", cells[-1L], "</td>", collapse = ""), "</tr>")
  }, character(1L))
  paste0("<div class='scroller' tabindex='0'><table><caption>", escape(caption),
    "</caption><thead><tr>", header, "</tr></thead><tbody>", paste(rows, collapse = "\n"),
    "</tbody></table></div>")
}
details <- function(summary, body) paste0("<details><summary>", escape(summary), "</summary>",
  "<div class='details-body'>", paste(body, collapse = "\n"), "</div></details>")
data_link <- function(file, name, title) {
  stopifnot(file.exists(file))
  paste0("<li><a download='", escape(name), "' href='data:text/csv;base64,",
    base64enc::base64encode(file), "'>", escape(title), "</a></li>")
}
write_page <- function(path, title, body, sections) {
  css <- paste0(
    ":root{color-scheme:light;--ink:#16283a;--muted:#44576b;--accent:#126463;--rule:#d0dce4;--wash:#eef4f6}",
    "*{box-sizing:border-box}body{margin:0;background:#fefefe;color:var(--ink);font:16px/1.62 'Segoe UI',Arial,sans-serif}",
    "header{background:#17344b;color:#fff;padding:2.6rem max(1.1rem,calc((100vw - 1120px)/2)) 1.7rem}",
    "h1,h2,h3{line-height:1.18}h1{font-size:clamp(2rem,4.5vw,3.2rem);margin:0 0 .7rem;font-weight:650}",
    "h2{font-size:1.72rem;margin:.4rem 0 1rem}h3{font-size:1.24rem;margin:1.65rem 0 .65rem}",
    "header p{max-width:72ch;margin:0;color:#e0edf3}main{max-width:1156px;margin:auto;padding:0 18px 4rem}",
    "nav{display:flex;flex-wrap:wrap;gap:.5rem 1.2rem;border-bottom:1px solid var(--rule);",
    "padding:1rem 0;font-weight:600}section{padding-top:1.85rem;scroll-margin:1rem}",
    "p{max-width:100ch}a{color:#0c5b74;text-underline-offset:.17em}a:focus,summary:focus,.scroller:focus{",
    "outline:2px solid #2b8a8e;outline-offset:2px}ul{margin-top:.35rem;padding-left:1.4rem}",
    ".note{border-left:4px solid var(--accent);padding:.7rem 1rem;background:var(--wash);margin:1rem 0}",
    ".scroller{overflow:auto;margin:1rem 0 1.35rem;max-width:100%;border:1px solid var(--rule);border-radius:5px}",
    "table{border-collapse:collapse;width:100%;font-size:.88rem;font-variant-numeric:tabular-nums}",
    "caption{text-align:left;padding:.64rem .76rem;background:#fff;font-weight:650;color:var(--ink)}",
    "th,td{padding:.46rem .69rem;border-bottom:1px solid var(--rule);text-align:right;white-space:nowrap}",
    "th:first-child,td:first-child{text-align:left}thead{background:var(--wash)}tbody tr:nth-child(even){background:#f8fafb}",
    "tbody tr:last-child>*{border-bottom:0}details{border:1px solid var(--rule);border-radius:6px;margin:.7rem 0}",
    "summary{cursor:pointer;font-weight:650;padding:.62rem .8rem;color:#244758}",
    ".details-body{padding:0 .8rem .7rem}figure{margin:1rem 0}img{max-width:100%;height:auto;display:block}",
    "figcaption,.muted{font-size:.9rem;color:var(--muted)}code{font-size:.9em}",
    "@media(max-width:700px){header{padding-top:1.7rem}main{padding:0 12px 3rem}h2{font-size:1.5rem}",
    "th,td{padding:.42rem .55rem}}@media print{nav{display:none}header{color:#000;background:#fff}",
    "header p{color:#222}figure{break-inside:avoid}}"
  )
  nav <- paste0("<a href='#", names(sections), "'>", escape(sections), "</a>", collapse = "")
  html <- c("<!doctype html><html lang='en'><head><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width,initial-scale=1'>",
    paste0("<title>", escape(title), "</title><style>", css, "</style></head><body>"),
    paste0("<header><h1>", escape(title), "</h1><p>11th Five-Year Plan · I1 emission intensity · Final-GY ASIF, CESD and ASIF–CARD</p></header>"),
    paste0("<main><nav aria-label='Report sections'>", nav, "</nav>"), body, "</main></body></html>")
  writeLines(enc2utf8(html), path, useBytes = TRUE)
  stopifnot(file.info(path)$size > 512L)
}

flow <- fread(file.path(gate_dir, "sector_flow.csv"))
by_year <- fread(file.path(gate_dir, "coverage_by_division_year.csv"))
reference <- fread(file.path(gate_dir, "industry_reference.csv"))
sectors <- c(B = "Mining", C = "Manufacturing", D = "Electricity, gas and water")
flow <- flow[sector %chin% names(sectors)]
flow[, sector_name := sectors[sector]]
focal_stages <- c(ASIF = "06 Production and investment panel", CESD = "05 Pollution behavior panel",
  "ASIF–CARD" = "04 Known administrative endpoint")
final_coverage <- flow[stage == focal_stages[dataset] |
  (dataset == "ASIF–CARD" & startsWith(stage, "03"))]
coverage_table <- final_coverage[, .(Dataset = dataset, Sample = substr(stage, 4L, 300L),
  Sector = sector_name, Rows = fmt_n(rows), Firms = fmt_n(firms), Cities = fmt_n(cities),
  Divisions = fmt_n(known_divisions))]
by_final <- by_year[stage == focal_stages[dataset] |
  (dataset == "ASIF–CARD" & startsWith(stage, "03"))]
by_final[, sample := fcase(dataset == "ASIF", "ASIF production", dataset == "CESD", "CESD pollution",
  startsWith(stage, "03"), "Terminal disappearance", default = "Administrative exit")]
wide <- dcast(by_final[!is.na(cic2), .(rows = sum(rows)), by = .(cic2, sample)],
  cic2 ~ sample, value.var = "rows", fill = 0L)
crosswalk <- merge(reference, wide, by = "cic2", all.x = TRUE)
count_columns <- c("ASIF production", "CESD pollution", "Administrative exit", "Terminal disappearance")
for (column in count_columns) set(crosswalk, i = which(is.na(crosswalk[[column]])), j = column, value = 0L)
ref_display <- crosswalk[, .(`2002 code` = sprintf("%02d", cic2), Division = division, I1,
  `Price years` = price_years, `ASIF firm-years` = fmt_n(`ASIF production`),
  `CESD firm-years` = fmt_n(`CESD pollution`), `Administrative origins` = fmt_n(`Administrative exit`),
  `Disappearance origins` = fmt_n(`Terminal disappearance`))]
coverage <- c(
  "<section id='coverage'><h2>Industry coverage</h2>",
  "<p>The industrial universe covers 39 two-digit divisions under GB/T 4754-2002. The December 2024 I1 file covered the 30 manufacturing divisions. We recovered the 2005 SO₂ and COD emissions and gross output used in that file and reproduced all 30 classifications.</p>",
  "<p>Mining and utility records from 2001–2002 enter where the source codes support a two-digit assignment under the GB/T 4754-2002 Appendix B concordance. The source-to-panel counts below show which early records the supplemental concordance resolves.</p>",
  sprintf(paste0("<p>The manufacturing cutoffs are %.9f for SO₂ and %.9f for COD, in 10,000 tonnes per 100 million yuan of gross output. ",
    "The same cutoffs classify mining and utilities. S means SO₂-high only, C means COD-high only, B means high on both, and N means below or at both cutoffs.</p>"),
    gate$intensity_cutoffs[["SO2"]], gate$intensity_cutoffs[["COD"]]),
  paste0("<p>Official National Bureau of Statistics tables. ",
    "<a href='https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922837.html'>SO₂ emissions</a> · ",
    "<a href='https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922846.html'>COD emissions</a> · ",
    "<a href='https://www.stats.gov.cn/sj/ndsj/2006/html/N1404C.HTM'>Industrial gross output</a></p>"),
  html_table(coverage_table, "Panel coverage before outcome-specific estimation exclusions"),
  "<p>ASIF and CESD count firm-years from 2001–2009. Source rows are grouped by reported sector. Later stages use the harmonized two-digit division, so a sector count can rise after reassignment.</p>",
  "<p>ASIF–CARD takes industry from the ASIF origin and tabulates transitions one year before the 2002–2009 outcome date. A usable CARD link is a row-level registry link. A known administrative endpoint also requires an interpretable status and valid date information where needed.</p>",
  "<p class='note'>Other mining (11) has an I1 classification. Its production and capital deflators are unavailable, so the common priced ASIF panel omits it. CESD and exit can include this division because their outcomes use no ASIF price deflators.</p>",
  html_table(ref_display[crosswalk$sector != "C"], "Mining and utility divisions in the prepared panels"),
  details("All 39 industrial divisions", html_table(ref_display, "Coverage by two-digit division")),
  details("Source-to-panel counts by dataset and sector", html_table(
    flow[, .(Dataset = dataset, Stage = substr(stage, 4L, 300L), Sector = sector_name,
      Rows = fmt_n(rows), Firms = fmt_n(firms), Cities = fmt_n(cities), Divisions = fmt_n(known_divisions))],
    "Source records, assignment and eligibility")),
  "</section>"
)
downloads <- c(data_link(file.path(gate_dir, "sector_flow.csv"), "industry_sector_flow.csv", "Sector coverage and sample flow"),
  data_link(file.path(gate_dir, "coverage_by_division_year.csv"), "industry_year_coverage.csv", "Coverage by division and year"),
  data_link(file.path(gate_dir, "industry_reference.csv"), "I1_industry_reference.csv", "2005 I1 industry reference"),
  data_link(file.path(gate_dir, "asif_reported_resolved_sector.csv"), "ASIF_sector_reconciliation.csv",
    "ASIF reported and resolved sector reconciliation"))
downloads_section <- function(links) paste0("<section id='downloads'><h2>Data downloads</h2><ul>", paste(links, collapse = "\n"), "</ul></section>")

if (coverage_only) {
  write_page(file.path(root, "coverage.html"), "I1 industry coverage",
    c(coverage, downloads_section(downloads)), c(coverage = "Industry coverage", downloads = "Data downloads"))
  message("Industry coverage report written. This step ran no regressions.")
} else {
  stages <- c("asif", "cesd", "exit_linear", "exit_cloglog", "exit_cox")
  manifests <- setNames(lapply(file.path(root, stages), verify_hazard_stage), stages)
  stopifnot(identical(vapply(manifests, function(x) x$models, integer(1L)), setNames(c(96L, 148L, 64L, 20L, 10L), stages)))
  tables <- setNames(lapply(file.path(root, stages, "tables.rds"), readRDS), stages)
  work <- tempfile(".report_", tmpdir = root)
  dir.create(work)
  path_titles <- setNames(paste(c("SO₂", "COD")[(hazard_paths$pollutant == "COD") + 1L],
    hazard_paths$group, sep = "×"), hazard_paths$path)
  model_titles <- c(Broad = "1. Broad", `Drop other-only` = "2. Remove other-only controls",
    Exclusive = "3. Remove both-high treated industries", Six = "4a. Full six-term joint",
    Four = "4b. Restricted four-term joint")
  outcome_titles <- setNames(c("Employment", "Real gross output", "Real sales", "Real operating profit",
    "Real value added", "Real fixed capital", "Real investment", "Investment rate, winsorized",
    "Investment rate, raw", "COD emissions", "SO₂ emissions", "COD emissions intensity",
    "SO₂ emissions intensity", "COD generated", "SO₂ generated", "COD removal share", "SO₂ removal share",
    "Wastewater treatment facility", "Exhaust-gas treatment facility", "COD emissions", "SO₂ emissions"),
    c(names(gate$outcome_years), "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
      "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share", "so2_removal_share",
      "ww_facility", "exhaust_facility", "cod_tons", "so2_tons"))
  units <- setNames(c("Log points", "Log points", "Log points", "IHS units", "IHS units",
    "Log points", "IHS units", "Fraction", "Fraction", rep("Log points", 4L), "IHS units", "IHS units",
    "Fraction", "Fraction", "Probability", "Probability", "Log conditional mean", "Log conditional mean"),
    names(outcome_titles))
  stopifnot(setequal(names(outcome_titles), unique(c(tables$asif$model_plan$outcome, tables$cesd$model_plan$outcome))))
  method_titles <- c(admin = "Five-year administrative exit", admin_exclude_separating = "Administrative exit, separating cities excluded",
    common_admin = "Administrative exit, common rows", common_disappearance = "ASIF disappearance, common rows",
    wider_disappearance = "ASIF disappearance, wider panel")
  methods <- c("Complementary log-log", "City-stratified Cox", "OLS (hazard rows)")
  palettes <- c("Full six-term" = "#176b83", "Restricted four-term" = "#a04335", "Complementary log-log" = "#176b83",
    "City-stratified Cox" = "#a04335", "OLS (hazard rows)" = "#44535e", "OLS (full outcome rows)" = "#655a9b")
  figure_count <- 0L
  figure_files <- character()
  event_figure <- function(value, title, axis, center, scale_ratio = FALSE) {
    v <- copy(value)
    stopifnot(nrow(v) > 0L, !any(v$year == 2005L), !anyNA(path_titles[v$path]),
      all(is.finite(v$estimate) & is.finite(v$conf_low) & is.finite(v$conf_high)))
    benchmark <- unique(v[, .(path, series)])[,
      `:=`(year = 2005L, estimate = center, conf_low = center, conf_high = center)]
    v <- rbindlist(list(v, benchmark), fill = TRUE)
    v[, panel := factor(path, levels = names(path_titles), labels = path_titles)]
    v[, series := factor(series, levels = names(palettes))]
    figure <- ggplot(v, aes(year, estimate, color = series, group = series, shape = series)) +
      geom_hline(yintercept = center, color = "#8c9fae", linewidth = .36) +
      geom_vline(xintercept = 2005.5, color = "#8c9fae", linetype = "dashed", linewidth = .36) +
      geom_line(linewidth = .46) +
      geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = .12, linewidth = .36) +
      geom_point(size = 1.45) +
      facet_wrap(vars(panel), ncol = 3L, scales = "free_y") +
      scale_x_continuous(breaks = seq.int(min(v$year), max(v$year))) +
      scale_color_manual(values = palettes) + labs(x = "Year", y = axis, color = NULL, shape = NULL) +
      theme_minimal(base_size = 10.5) + theme(legend.position = "bottom", panel.grid.minor = element_blank(),
        strip.text = element_text(face = "bold", color = "#223b50"), axis.text.x = element_text(size = 7.6))
    if (scale_ratio) {
      stopifnot(all(v$conf_low > 0))
      figure <- figure + scale_y_log10()
    }
    figure_count <<- figure_count + 1L
    path <- tempfile(paste0("figure_", figure_count, "_"), tmpdir = work, fileext = ".png")
    ggsave(path, figure, width = 10.2, height = 4.7, units = "in", dpi = 134, bg = "white")
    figure_files <<- c(figure_files, path)
    paste0("<figure><img loading='lazy' alt='", escape(paste(title, "with 95% confidence intervals")),
      "' src='data:image/png;base64,", base64enc::base64encode(path), "'><figcaption>", escape(title),
      ". The vertical dashed line marks the start of the policy period.</figcaption></figure>")
  }
  display_behavior <- function(tab, outcome_id, sample_name, estimator_name) {
    c <- copy(tab$coefficients[outcome == outcome_id & sample == sample_name & estimator == estimator_name & !dynamic])
    c[, `:=`(model_order = match(model, names(model_titles)), path_order = match(path, c("so2_pooled", "cod_pooled", names(path_titles))))]
    setorder(c, model_order, path_order)
    d <- tab$model_samples[, .(model_id, nobs, firms, cities, industries)]
    c <- d[c, on = "model_id"]
    comparison <- c("SO2:Broad" = "S+B vs C+N", "COD:Broad" = "C+B vs S+N",
      "SO2:Drop other-only" = "S+B vs N", "COD:Drop other-only" = "C+B vs N",
      "SO2:Exclusive" = "S vs N", "COD:Exclusive" = "C vs N")
    c[, contrast := fcoalesce(unname(path_titles[path]), unname(comparison[paste(arm, model, sep = ":")]))]
    c[, `:=`(target = fifelse(pollutant == "SO2", "SO₂", "COD"), model_label = model_titles[model])]
    html_table(c[, .(Specification = model_label, Target = target, Contrast = contrast,
      Estimate = fmt(estimate), `95% interval` = interval(conf_low, conf_high), `p-value` = fmt_p(p_value),
      `Holm p-value` = fmt_p(p_holm), `Firm-years` = fmt_n(nobs), Divisions = fmt_n(industries))],
      paste(outcome_titles[[outcome_id]], units[[outcome_id]], "per 10 target percentage points"))
  }
  behavior_section <- function(section) {
    tab <- tables[[section]]
    is_asif <- section == "asif"
    base <- if (is_asif) "final_gy" else "base"
    title <- if (is_asif) "ASIF production and investment" else "CESD pollution behavior"
    intro <- if (is_asif) paste0("<p>Estimates use preferred final-GY firm-years with stable city and industry, ",
      "first eligible year by 2004, employment of at least 30, and at least four retained years covering the complete assigned span. ",
      "The 2004 output proxy is product sales revenue minus beginning inventories plus ending inventories. ",
      "Pooled winsor bounds are recomputed on the expanded sample.</p>") else paste0(
      "<p>CESD retains firms with stable city and industry, valid whole-history assignments, and at least one year before and after 2006. ",
      "The report includes OLS for emissions, intensity and abatement outcomes, a zero-to-missing sensitivity, and PPML on tonnes.</p>")
    outcome_blocks <- lapply(unique(tab$model_plan[sample == base & estimator == "OLS", outcome]), function(outcome_id) {
      ev <- tab$coefficients[outcome == outcome_id & sample == base & model %chin% c("Six", "Four") & dynamic,
        .(path, year, estimate, conf_low, conf_high, series = fifelse(model == "Six", "Full six-term", "Restricted four-term"))]
      image <- event_figure(ev, paste(outcome_titles[[outcome_id]], "event study"),
        paste(units[[outcome_id]], "per 10 target points"), 0)
      secondary <- if (outcome_id %chin% tab$model_plan[sample == "zero_to_missing", outcome]) {
        details("Zero-emission values treated as missing", display_behavior(tab, outcome_id, "zero_to_missing", "OLS"))
      }
      details(outcome_titles[[outcome_id]], c(display_behavior(tab, outcome_id, base, "OLS"), image, secondary))
    })
    ppml <- if (!is_asif) details("Poisson estimates for emissions in tonnes",
      lapply(c("cod_tons", "so2_tons"), function(outcome) display_behavior(tab, outcome, "base", "PPML")))
    c(paste0("<section id='", section, "'><h2>", title, "</h2>"), intro,
      "<p>All estimates include city-by-year, industry-by-year and city-by-industry fixed effects. Intervals and tests cluster by city. Event studies use 2005 as the reference year.</p>",
      unlist(outcome_blocks), ppml, "</section>")
  }
  behavior <- c(behavior_section("asif"), behavior_section("cesd"))

  linear <- tables$exit_linear
  hz <- list(model_samples = rbindlist(list(tables$exit_cloglog$model_samples, tables$exit_cox$model_samples)),
    coefficients = rbindlist(list(tables$exit_cloglog$coefficients, tables$exit_cox$coefficients), fill = TRUE),
    tests = rbindlist(list(tables$exit_cloglog$tests, tables$exit_cox$tests), fill = TRUE))
  summary_hz <- hz$model_samples[form == "static"]
  summary_hz[, `:=`(study_order = match(study, names(method_titles)), method_order = match(estimator, methods))]
  setorder(summary_hz, study_order, method_order)
  hz_coverage <- html_table(summary_hz[, .(Sample = method_titles[study], Estimator = estimator,
    Transitions = fmt_n(transitions), Firms = fmt_n(firms), Cities = fmt_n(cities), Events = fmt_n(events))],
    "Actual risk-set membership by endpoint and estimator")
  linear_display <- function(endpoint_id, caption) {
    x <- copy(linear$coefficients[endpoint == endpoint_id & !dynamic])
    x[, `:=`(model_order = match(model, c("Six", "Four")), path_order = match(path, names(path_titles)))]
    setorder(x, model_order, path_order)
    x <- linear$model_samples[, .(model_id, nobs, events)][x, on = "model_id"]
    html_table(x[, .(Model = model_titles[model], Path = path_titles[path],
      `Percentage points` = fmt(estimate), `95% interval` = interval(conf_low, conf_high),
      `p-value` = fmt_p(p_value), `Holm p-value` = fmt_p(p_holm), Transitions = fmt_n(nobs),
      Events = fmt_n(events))], caption)
  }
  h_static <- function(study_id) {
    v <- copy(hz$coefficients[study == study_id & !dynamic])
    v[, `:=`(path_order = match(path, names(path_titles)), method_order = match(estimator, methods))]
    setorder(v, path_order, method_order)
    html_table(v[, .(Path = path_titles[path], Estimator = estimator,
      Scale = fifelse(estimator == "OLS (hazard rows)", "Percentage points", "Hazard ratio"),
      Estimate = fmt(fcoalesce(hazard_ratio, estimate)),
      `95% interval` = interval(fcoalesce(hr_low, conf_low), fcoalesce(hr_high, conf_high)),
      `p-value` = fmt_p(p_value))], paste(method_titles[[study_id]], "static estimates"))
  }
  h_leads <- function(study_id) {
    v <- hz$tests[study == study_id]
    v[, test_label := fcase(test == "pre_all", "All 18 leads", test == "pre_SO2", "SO₂ leads",
      test == "pre_COD", "COD leads", startsWith(test, "pre_path_"),
      unname(path_titles[sub("pre_path_", "", test, fixed = TRUE)]))]
    html_table(v[, .(Estimator = estimator, Test = test_label, Restrictions = df_num,
      `p-value` = fmt_p(p_value), `Holm p-value` = fmt_p(p_holm))],
      paste(method_titles[[study_id]], "pre-trend tests"))
  }
  case_blocks <- lapply(names(method_titles), function(study_id) {
    haz <- hz$coefficients[study == study_id & dynamic & estimator != "OLS (hazard rows)",
      .(path, year, estimate = hazard_ratio, conf_low = hr_low, conf_high = hr_high, series = estimator)]
    lin <- hz$coefficients[study == study_id & dynamic & estimator == "OLS (hazard rows)",
      .(path, year, estimate, conf_low, conf_high, series = estimator)]
    details(method_titles[[study_id]], c(h_static(study_id),
      event_figure(haz, paste(method_titles[[study_id]], "hazard event study"), "Hazard ratio", 1, TRUE),
      event_figure(lin, paste(method_titles[[study_id]], "linear event study"), "Percentage points", 0),
      h_leads(study_id)))
  })
  confirmation <- linear$model_samples[endpoint %chin% paste0("admin_exit_w", 1:5) & !dynamic & model == "Six"]
  confirmation[, window := as.integer(sub("admin_exit_w", "", endpoint, fixed = TRUE))]
  setorder(confirmation, window)
  confirmation_table <- html_table(confirmation[, .(Years = window, Transitions = fmt_n(nobs),
    Firms = fmt_n(firms), Cities = fmt_n(cities), Events = fmt_n(events))], "Administrative exit across confirmation windows")
  window_details <- lapply(1:5, function(window) {
    details(paste(window, if (window == 1L) "year" else "years"),
      linear_display(paste0("admin_exit_w", window), paste(window, "year confirmation window")))
  })
  lpm_pretrend <- linear$tests[endpoint %chin% c("admin_exit_w5", "asif_disappearance") & test == "pre_all"]
  lpm_events <- lapply(c(admin_exit_w5 = "Five-year administrative exit", asif_disappearance = "Terminal ASIF disappearance"),
    function(label) {
      endpoint_id <- if (label == "Five-year administrative exit") "admin_exit_w5" else "asif_disappearance"
      z <- linear$coefficients[endpoint == endpoint_id & dynamic,
        .(path, year, estimate, conf_low, conf_high, series = fifelse(model == "Six", "Full six-term", "Restricted four-term"))]
      event_figure(z, paste(label, "linear event study"), "Percentage points", 0)
    })
  exit_section <- c("<section id='exit'><h2>Firm exit</h2>",
    "<p>Each transition begins at a firm-year in ASIF and is dated in the following year. Administrative exit requires terminal absence and a CARD cancellation (注销) or revocation (吊销) within the confirmation window. Terminal ASIF disappearance uses the full final-firm and linked CARD-group presence histories to detect later returns.</p>",
    details("Models and coefficient interpretation", c(
      "<p>Let X contain each city target, scaled by 10 percentage points, interacted with S, C, and B and a post-2005 indicator. The four-term linear model sets SO₂×C and COD×S to zero. The event study replaces the post indicator with year indicators and sets 2005 as the reference.</p>",
      "<ul><li>Linear DDD fits 100p = Xβ + α<sub>ct</sub> + λ<sub>jt</sub> + μ<sub>cj</sub>. A coefficient gives the change in annual exit probability in percentage points per 10 target points.</li>",
      "<li>Complementary log–log fits log[−log(1−p)] = Xβ + α<sub>ct</sub> + λ<sub>jt</sub> + μ<sub>cj</sub>. The exponentiated coefficient multiplies the implied cumulative hazard over the year.</li>",
      "<li>City-stratified Cox fits h(t) = h<sub>0c</sub>(t) exp(Xβ + λ<sub>jt</sub> + μ<sub>cj</sub>). The exponentiated coefficient is a hazard ratio. The baseline is specific to each city, and Efron’s method handles annual ties.</li></ul>",
      "<p>Here p is the annual exit probability, c denotes city, j denotes industry, t denotes year, and α, λ, and μ denote fixed effects.</p>",
      "<p>The full linear sample uses eligible rows with the endpoint observed. Matched linear and complementary log–log models share the binomial-support rows. In the Cox limit fit, cells with local separation get zero risk-set weight. The city-exclusion comparison places the three estimators on shared finite support.</p>")),
    details("Transition counts by fitted model and endpoint", hz_coverage),
    "<h3>Linear DDD on the full endpoint samples</h3>",
    linear_display("admin_exit_w5", "Five-year administrative exit"),
    linear_display("asif_disappearance", "Terminal ASIF disappearance"),
    details("Linear DDD event studies and pre-trends", c(unlist(lpm_events),
      html_table(lpm_pretrend[, .(Endpoint = fifelse(endpoint == "admin_exit_w5", "Five-year administrative exit",
        "Terminal ASIF disappearance"), Model = model_titles[model], Restrictions = df_num,
        `p-value` = fmt_p(p_value))], "Joint test of all pre-policy coefficients"))),
    "<h3>Hazard models and matched linear comparisons</h3>",
    "<p>The wider disappearance Cox fit uses the likelihood limit for two non-event transitions in other mining (11) in 2002. The combined city-by-industry and industry-by-year effects send those two risk weights to zero. The fit retains every event and identifies all six policy interactions.</p>",
    unlist(case_blocks),
    "<h3>Confirmation-window comparisons</h3>", confirmation_table, unlist(window_details), "</section>")

  for (stage in stages) {
    if (stage %chin% c("asif", "cesd", "exit_linear")) {
      for (table in c("model_samples", "coefficients", "tests")) {
        title <- paste(switch(stage, asif = "ASIF", cesd = "CESD", exit_linear = "Linear exit"),
          switch(table, model_samples = "model sample sizes", coefficients = "coefficients and intervals", tests = "tests"))
        downloads <- c(downloads, data_link(file.path(root, stage, paste0(table, ".csv")),
          paste0(stage, "_", table, ".csv"), title))
      }
    } else {
      for (table in c("model_samples", "coefficients", "tests")) {
        downloads <- c(downloads, data_link(file.path(root, stage, paste0(table, ".csv")),
          paste0(stage, "_", table, ".csv"), paste(if (stage == "exit_cox") "Cox" else "Cloglog and matched linear", table)))
      }
    }
  }
  for (stage in c("asif", "cesd")) {
    downloads <- c(downloads, data_link(file.path(root, stage, "model_sectors.csv"),
      paste0(stage, "_model_sector_support.csv"), paste(toupper(stage), "sector membership by fit")))
  }
  separation_file <- file.path(root, "exit_cloglog", "separating_cities.csv")
  if (file.exists(separation_file)) {
    downloads <- c(downloads, data_link(separation_file, "exit_separating_cities.csv", "Exit cities with local separation"))
  }
  downloads <- c(downloads,
    data_link(file.path(root, "exit_cox", "zero_weight_cells_wider_disappearance.csv"),
      "cox_wider_zero_weight_cells.csv", "Wider disappearance Cox cells with zero risk weight"),
    data_link(file.path(root, "exit_cox", "wider_limit_validation.csv"),
      "cox_wider_limit_validation.csv", "Wider disappearance Cox likelihood-limit validation"))
  write_page(file.path(work, "index.html"), "Mining and utilities in the I1 sample",
    c(coverage, behavior, exit_section, downloads_section(downloads)),
    c(coverage = "Industry coverage", asif = "ASIF production", cesd = "CESD pollution",
      exit = "Firm exit", downloads = "Data downloads"))
  stopifnot(figure_count == 31L, all(file.info(figure_files)$size > 0))
  unlink(figure_files)
  render_md5 <- tools::md5sum(c("scripts/R/final_gy_i1_sector_report.R", "scripts/R/final_gy_i1_hazard_helpers.R",
    "scripts/R/i1_latest_regression_helpers.R"))
  seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = render_md5,
    input_md5 = tools::md5sum(file.path(root, c("gate", stages), "manifest.rds")),
    models = sum(vapply(manifests, function(x) x$models, integer(1L))), embedded_figures = figure_count))
  message("Complete self-contained I1 report published with ", figure_count, " embedded figures.")
}
