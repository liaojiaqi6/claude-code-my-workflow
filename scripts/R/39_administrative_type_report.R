# Aggregate-only report for the administrative-type robustness run.
# Author: project research workflow / Codex; date: 2026-10-26.
# Input: completed script-39 results.rds; never loads row-level firm records.
# Outputs: HTML/TeX regression tables, paired event figures and HTML overview.
# Run separately so formatting changes do not invalidate fitted model caches.

# 0. Load the completed, bound results ------------------------------------------
library(data.table)
library(ggplot2)
library(modelsummary)
set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- "output/administrative_type_robustness_20261026"
bundle_file <- file.path(out_dir, "results.rds")
bundle_hash <- tools::md5sum(bundle_file)
bundle <- readRDS(bundle_file)
verification <- readRDS(file.path(out_dir, "verification.rds"))
stopifnot(isTRUE(verification$completed),
  verification$status == "PASS_NUMERICS_MEMBERSHIP_PRESERVATION",
  identical(verification$bound_hashes, tools::md5sum(names(verification$bound_hashes))))
stopifnot(isTRUE(bundle$complete), identical(bundle$signature$inputs,
  tools::md5sum(names(bundle$signature$inputs))))
dir.create(file.path(out_dir, "figures"), recursive = TRUE, showWarnings = FALSE)
tables <- bundle$tables
outcomes <- as.data.table(bundle$design$outcomes)
coefficients <- copy(tables$static_coefficients)
samples <- copy(tables$model_samples)
tests <- copy(tables$pretrend_tests)
overall <- tests[test == "all_leads"]
comparison <- dcast(coefficients, dataset + definition + outcome + term ~ sample,
  value.var = c("estimate", "std_error", "p_value", "p_holm", "conf_low", "conf_high"))
comparison[, change := estimate_Restricted - estimate_Full]
comparison[, same_sign := sign(estimate_Restricted) == sign(estimate_Full)]
pretrend_comparison <- dcast(overall, dataset + definition + outcome ~ sample,
  value.var = c("p_value", "p_holm", "f_statistic", "df_num", "df_denom"))
rejections <- overall[, .(tests = .N, reject_raw_5pct = sum(p_value < .05),
  reject_holm_5pct = sum(p_holm < .05)), by = .(dataset, sample, definition)]
coefficient_rejections <- coefficients[, .(coefficients = .N,
  reject_raw_5pct = sum(p_value < .05), reject_holm_5pct = sum(p_holm < .05)),
  by = .(dataset, sample, definition)]
coefficient_stability <- comparison[, .(slopes = .N, same_sign = sum(same_sign),
  median_abs_change_in_full_SE = median(abs(change) / std_error_Full),
  max_abs_change_in_full_SE = max(abs(change) / std_error_Full)), by = dataset]
for (name in c("comparison", "pretrend_comparison", "rejections", "coefficient_rejections",
    "coefficient_stability")) {
  fwrite(get(name), file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
}

# 1. Static regression tables, all established outcomes ------------------------
coefficient_map <- c(so2_S = "SO2 x Post x S", so2_C = "SO2 x Post x C",
  so2_B = "SO2 x Post x B", cod_S = "COD x Post x S", cod_C = "COD x Post x C",
  cod_B = "COD x Post x B")
gof_map <- data.frame(raw = c("nobs", "firms", "cities", "r2.within"),
  clean = c("Observations", "Firms", "City clusters", "Within R2"),
  fmt = c("%.0f", "%.0f", "%.0f", "%.4f"))
blocks <- list(ASIF = list(Firm_behavior = outcomes[dataset == "ASIF", outcome]),
  CESD = list(Emissions_intensity = outcomes[dataset == "CESD", outcome][1:4],
    Generation_removal = outcomes[dataset == "CESD", outcome][5:8],
    Facilities = outcomes[dataset == "CESD", outcome][9:10]))
table_index <- list()
for (dataset_name in names(blocks)) for (definition_name in bundle$design$definitions) {
  for (sample_name in c("Full", "Restricted")) for (block_name in names(blocks[[dataset_name]])) {
    selected_outcomes <- blocks[[dataset_name]][[block_name]]
    summaries <- lapply(selected_outcomes, function(outcome_name) {
      co <- coefficients[dataset == dataset_name & definition == definition_name &
        sample == sample_name & outcome == outcome_name]
      metadata <- outcomes[dataset == dataset_name & outcome == outcome_name]
      scale <- metadata$display_scale
      model <- samples[model_id == co$model_id[1]]
      stopifnot(nrow(co) == 6L, nrow(model) == 1L)
      tidy <- co[, .(term, estimate = estimate * scale, std.error = std_error * scale,
        statistic, p.value = p_value, conf.low = conf_low * scale,
        conf.high = conf_high * scale)]
      glance <- model[, .(nobs, firms, cities, r2.within = within_r2)]
      structure(list(tidy = as.data.frame(tidy), glance = as.data.frame(glance)),
        class = "modelsummary_list")
    })
    names(summaries) <- outcomes[match(selected_outcomes, outcome), label]
    stem <- paste(dataset_name, definition_name, sample_name, block_name, sep = "_")
    notes <- c("Six additive target-by-group slopes; N (neither-high) is the reference.",
      "Continuous, signed, untrimmed targets: coefficients per 10 percentage points.",
      "City-year, industry-year and city-industry FE; city-clustered standard errors.",
      "* p < 0.10; ** p < 0.05; *** p < 0.01 (raw, not Holm-adjusted p-values).",
      "CESD removal shares and facility indicators displayed in percentage points.",
      "ASIF profit/value added remain in real source monetary units, not logs or percentages.",
      "Outcome-specific finite observations; ASIF value added is unavailable in 2008-2009.")
    for (extension in c("html", "tex")) modelsummary(summaries,
      coef_map = coefficient_map, estimate = "{estimate}{stars}", statistic = "({std.error})",
      stars = c("*" = .10, "**" = .05, "***" = .01), fmt = 4, gof_map = gof_map,
      title = paste(dataset_name, definition_name, sample_name, gsub("_", " ", block_name)),
      notes = notes, output = file.path(out_dir, "tables", paste0(stem, ".", extension)))
    table_index[[stem]] <- data.table(dataset = dataset_name, definition = definition_name,
      sample = sample_name, block = block_name, stem = stem)
  }
}
table_index <- rbindlist(table_index)

# 2. Paired event plots: every outcome, all six paths ---------------------------
events <- copy(tables$event_coefficients)
events[, is_reference := FALSE]
reference <- unique(events[, .(dataset, sample, definition, outcome, path, model_id)])
reference[, `:=`(year = bundle$design$reference_year, estimate = 0, conf_low = 0,
  conf_high = 0, is_reference = TRUE)]
plot_data <- rbindlist(list(events, reference), use.names = TRUE, fill = TRUE)
plot_data <- merge(plot_data, outcomes, by = c("dataset", "outcome"), all.x = TRUE)
plot_data[, `:=`(estimate_display = estimate * display_scale,
  low_display = conf_low * display_scale, high_display = conf_high * display_scale,
  plot_year = year + fifelse(sample == "Full", -.07, .07),
  panel = factor(path, levels = c("so2_S", "cod_S", "so2_C", "cod_C", "so2_B", "cod_B"),
    labels = c("SO2 target | S", "COD target | S", "SO2 target | C", "COD target | C",
      "SO2 target | B", "COD target | B")))]
setorder(plot_data, dataset, definition, outcome, path, sample, year)
stopifnot(nrow(reference) == 360L, all(reference$estimate == 0))

#' Journal-neutral academic theme for outcome-specific event plots.
#' @param base_size Base font size.
#' @return ggplot2 theme.
theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) + theme(
    plot.title = element_text(face = "bold", color = "#2c3e50"),
    axis.title = element_text(color = "#2c3e50"), axis.text = element_text(color = "#2c3e50"),
    legend.position = "bottom", legend.title = element_blank(), panel.grid.minor = element_blank(),
    strip.text = element_text(face = "bold"), plot.caption = element_text(hjust = 0))
}
figure_index <- list()
for (dataset_name in unique(outcomes$dataset)) for (definition_name in bundle$design$definitions) {
  for (outcome_name in outcomes[dataset == dataset_name, outcome]) {
    data <- plot_data[dataset == dataset_name & definition == definition_name &
      outcome == outcome_name]
    stem <- paste(dataset_name, definition_name, outcome_name, "event", sep = "_")
    plot <- ggplot(data, aes(plot_year, estimate_display, color = sample, group = sample)) +
      geom_hline(yintercept = 0, linetype = "dashed", color = "#95a5a6") +
      geom_vline(xintercept = 2005.5, linetype = "dotted", color = "#2c3e50") +
      geom_errorbar(data = data[is_reference == FALSE],
        aes(ymin = low_display, ymax = high_display), width = .08, linewidth = .4) +
      geom_line(linewidth = .45) + geom_point(aes(shape = is_reference), size = 1.7) +
      scale_shape_manual(values = c("FALSE" = 16, "TRUE" = 1), guide = "none") +
      scale_color_manual(values = c(Full = "#1a4f8a", Restricted = "#c0392b"),
        labels = c(Full = "Audited full sample",
          Restricted = "2005 prefecture cities + 4 municipalities")) +
      scale_x_continuous(breaks = sort(unique(data$year))) +
      facet_wrap(~panel, ncol = 2, scales = "free_y") +
      labs(title = paste(dataset_name, definition_name, unique(data$label)),
        subtitle = paste("Six paths estimated jointly; same specification,",
          "different administrative coverage"),
        x = "Year (policy starts 2006)",
        y = paste0("Coefficient per 10 percentage-point target change\n(",
          unique(data$unit), ")"),
        caption = paste("Source: audited 2001-2009 firm panels; observed outcome years shown.",
          "\nPointwise 95% city-clustered intervals; 2005 normalized to zero. Facet scales differ.",
          "\nS = SO2-only high; C = COD-only high; B = both-high; N reference.")) + theme_project()
    for (extension in c("png", "pdf")) ggsave(
      file.path(out_dir, "figures", paste0(stem, ".", extension)), plot,
      width = 13, height = 10, dpi = 160, bg = "transparent")
    saveRDS(plot, file.path(out_dir, "figures", paste0(stem, ".rds")))
    figure_index[[stem]] <- data.table(dataset = dataset_name, definition = definition_name,
      outcome = outcome_name, label = unique(data$label), stem = stem)
  }
}
figure_index <- rbindlist(figure_index)

# 3. Navigable aggregate overview ---------------------------------------------
#' Escape report text.
#' @param x Text vector.
#' @return HTML-safe text.
escape_html <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

#' Render a compact aggregate data table.
#' @param data Rectangular aggregate table.
#' @return HTML table string.
html_table <- function(data) {
  header <- paste0("<th>", escape_html(names(data)), "</th>", collapse = "")
  rows <- vapply(seq_len(nrow(data)), function(i) paste0("<tr><td>",
    paste(escape_html(unlist(data[i], use.names = FALSE)), collapse = "</td><td>"),
    "</td></tr>"), character(1))
  paste0("<div class='scroll'><table><thead><tr>", header,
    "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
}

#' Format p-values without concealing small values.
#' @param x Numeric p-values.
#' @return Character labels.
format_p <- function(x) ifelse(x < .0001, formatC(x, format = "e", digits = 2),
  formatC(x, format = "f", digits = 4))

html <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>2005 administrative-type robustness</title><style>",
  "body{font:16px/1.6 system-ui;color:#243444;max-width:1250px;margin:36px auto;padding:0 24px}",
  "h1,h2,h3,a{color:#1a4f8a}table{border-collapse:collapse;font-size:14px;width:100%}",
  "td,th{padding:7px 10px;border-bottom:1px solid #ddd;text-align:right}",
  "td:first-child,th:first-child{text-align:left}",
  "th{background:#f1f5f8}img{max-width:100%;height:auto}.scroll{overflow-x:auto}",
  "aside{border-left:4px solid #c0392b;padding:12px 18px;background:#faf6f4}",
  "details{margin:16px 0}summary{cursor:pointer;font-weight:600}nav a{margin-right:18px}",
  "</style><h1>Joint SO2/COD regulation: 2005 administrative-type robustness</h1>",
  "<p>Fresh full-sample and restricted estimates on the same audited candidate.",
  "Historical results and slides are unchanged.</p>",
  "<nav><a href='#design'>Design and sample</a><a href='#I1'>I1 results</a>",
  "<a href='#I3'>I3 results</a><a href='#files'>Files and reproduction</a></nav>",
  "<h2 id='design'>Design and sample</h2>",
  "<p>Exclude autonomous prefectures (自治州), leagues (盟), and prefectures (地区)",
  "according to the official 2005-12-31 reference. Retain Beijing, Tianjin, Shanghai",
  "and Chongqing. This excludes 23 complete-target jurisdictions: 16, 3 and 4 respectively.</p>",
  html_table(tables$sample_flow),
  "<p>Counts above precede outcome filters and singleton removal. Current mover exclusions",
  "and pollution-group definitions are unchanged. Negative targets remain signed;",
  "there is no target trimming or new industry freezing.</p>",
  "<p><strong>Static equation:</strong> Y<sub>ict</sub> = sum<sub>g=S,C,B</sub>",
  "[beta<sub>SO2,g</sub>(SO2<sub>c</sub>/10) Post<sub>t</sub> 1(G=g)",
  "+ beta<sub>COD,g</sub>(COD<sub>c</sub>/10) Post<sub>t</sub> 1(G=g)]",
  "+ city-year FE + industry-year FE + city-industry FE + error.</p>",
  "<p>Event studies replace Post with separate year indicators, omitting 2005.",
  "Pretrend tests jointly test all 24 coefficients for 2001-2004. All models use OLS",
  "and city-clustered inference; CESD logs are plain logs of positive values,",
  "while removal shares/facility indicators enter in levels.</p>",
  "<aside>Parallel trends remain an identifying assumption. A nonsignificant test",
  "is not proof of validity. Full/restricted coefficient differences are descriptive",
  "comparisons of overlapping samples, not formal tests of those differences.",
  "Geography/industry harmonization remains conditional on the documented reference",
  "and unresolved-history limitations.</aside>",
  "<p>Holm correction pools I1 and I3 separately within each dataset and sample:",
  "10 ASIF or 20 CESD overall tests; 20/40 pollutant tests; 60/120 path tests.",
  "Static slope families contain 60 ASIF or 120 CESD coefficients.",
  "Plot intervals and regression-table stars are unadjusted.</p>",
  "<h2>Does the exclusion change the pretrend diagnosis?</h2>",
  "<p>Counts of outcome-level joint tests rejecting at 5%; fewer rejections",
  "do not establish that the identifying assumption holds.</p>", html_table(rejections),
  "<h3>Static coefficient sensitivity</h3>", html_table(coefficient_stability),
  "<p>Absolute coefficient changes divided by the full-sample standard error are",
  "descriptive scale comparisons, not t-statistics for the difference.</p>",
  html_table(coefficient_rejections),
  "<p>Failure of individual slopes to survive the stated Holm correction",
  "is not evidence that the underlying effects are exactly zero.</p>")
for (definition_name in bundle$design$definitions) {
  html <- c(html, paste0("<h2 id='", definition_name, "'>", definition_name,
    if (definition_name == "I1") ": 2005 emission-intensity definition</h2>" else
      ": 2005 total-emissions definition</h2>"))
  for (dataset_name in unique(outcomes$dataset)) {
    summary <- pretrend_comparison[dataset == dataset_name & definition == definition_name]
    summary <- merge(outcomes[dataset == dataset_name, .(outcome, label)], summary,
      by = "outcome", sort = FALSE)
    summary <- summary[, .(Outcome = label, `Full raw p` = format_p(p_value_Full),
      `Restricted raw p` = format_p(p_value_Restricted),
      `Full Holm p` = format_p(p_holm_Full), `Restricted Holm p` = format_p(p_holm_Restricted))]
    html <- c(html, paste0("<h3>", dataset_name, ": joint pretrend tests</h3>"),
      html_table(summary),
      "<p>Null: all 24 pre-policy coefficients are zero. p &lt; 0.05 rejects at the 5% level.</p>")
    selected_tables <- table_index[dataset == dataset_name & definition == definition_name]
    html <- c(html, "<h3>Six-term coefficient tables</h3><ul>", vapply(
      seq_len(nrow(selected_tables)), function(i) paste0("<li>", selected_tables$sample[i],
        " — ", gsub("_", " ", selected_tables$block[i]), ": <a href='tables/",
        selected_tables$stem[i], ".html'>View table</a> · <a href='tables/",
        selected_tables$stem[i], ".tex'>TeX source</a></li>"), character(1)), "</ul>")
    selected_figures <- figure_index[dataset == dataset_name & definition == definition_name]
    for (i in seq_len(nrow(selected_figures))) html <- c(html,
      paste0("<details><summary>", selected_figures$label[i], " — six event-study paths</summary>",
        "<img loading='lazy' alt='", selected_figures$label[i],
        " full versus restricted event study' src='figures/",
        selected_figures$stem[i], ".png'><p><a href='figures/", selected_figures$stem[i],
        ".pdf'>Vector PDF</a></p></details>"))
  }
}
html <- c(html, "<h2 id='files'>Files and reproduction</h2><ul>",
  "<li><a href='tables/comparison.csv'>All static coefficients: full versus restricted</a></li>",
  "<li><a href='tables/pretrend_comparison.csv'>All overall pretrend comparisons</a></li>",
  "<li><a href='tables/pretrend_tests.csv'>Overall, pollutant and path pretrend tests</a></li>",
  "<li><a href='tables/static_tests.csv'>Static target and cross-exposure tests</a></li>",
  "<li><a href='tables/excluded_jurisdictions.csv'>Excluded jurisdictions (2005 names)</a></li>",
  "<li><a href='tables/model_samples.csv'>Exact outcome-specific estimation counts</a></li>",
  "<li><a href='tables/preservation.csv'>Historical-output preservation checksums</a></li></ul>",
  "<p>Estimation: scripts/R/39_administrative_type_robustness.R --resume.",
  "Before reporting, run test_administrative_type_robustness.R --results and",
  "scripts/R/39_administrative_type_verify.R.",
  "Missing, failed or stale verification blocks rendering.",
  "Rendering only: scripts/R/39_administrative_type_report.R.",
  "Exact model membership and cached fits are kept privately under",
  "Data/derived/administrative_type_robustness_20261026;",
  "this report contains aggregate results only.</p>",
  "</html>")
writeLines(html, file.path(out_dir, "report.html"), useBytes = TRUE)
saveRDS(list(comparison = comparison, pretrend_comparison = pretrend_comparison,
  rejections = rejections, coefficient_rejections = coefficient_rejections,
  coefficient_stability = coefficient_stability,
  table_index = table_index, figure_index = figure_index, plot_data = plot_data,
  source_hash = bundle_hash,
  code_hash = tools::md5sum("scripts/R/39_administrative_type_report.R")),
  file.path(out_dir, "report_data.rds"))
stopifnot(nrow(figure_index) == 30L, nrow(table_index) == 16L,
  identical(bundle_hash, tools::md5sum(bundle_file)))
print(rejections)
message("Report complete: 16 coefficient tables and 30 paired, six-path event figures.")
