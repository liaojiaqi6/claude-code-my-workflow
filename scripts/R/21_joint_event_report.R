# Reporting companion for 21_joint_event_pretrends.R; not an estimation entry point.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: compact joint event-study results bundle.
# Outputs: HTML/TeX coefficient tables; plots; pretrend report and aggregate exports.

# 1. Load estimates without requesting original model data -----------------------
bundle <- readRDS(file.path(out_dir, "results.rds"))
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))),
          identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
tables <- bundle$tables
coefficients <- copy(tables$event_coefficients)
tests <- copy(tables$pretrend_tests)
outcomes <- bundle$outcomes
definitions <- bundle$definitions
outcome_labels <- bundle$outcome_labels
overall <- tests[test == "overall", .(definition, outcome, f_statistic,
  df_num, df_denom, p_value, p_holm)]
export_table("overall_pretrends", overall)
path_tests <- dcast(tests[family == "path_60"], outcome + test ~ definition,
                    value.var = c("p_value", "p_holm"))
export_table("path_pretrends", path_tests)
gof_map <- data.frame(raw = c("nobs", "r2.within"),
  clean = c("Observations", "Within R2"), fmt = c("%.0f", "%.3e"))
for (outcome in outcomes) {
  models <- setNames(lapply(definitions, function(definition) {
    bundle$model_summaries[[paste(definition, outcome, sep = "_")]]
  }), definitions)
  term_map <- bundle$term_maps[[paste(definitions[1], outcome, sep = "_")]]
  coefficient_map <- setNames(paste(term_map$pollutant, "x", term_map$group,
                                     "x", term_map$year), term_map$term)
  # Explicit outcome name avoids data.table column/local name ambiguity.
  selected_outcome <- outcome
  years <- tables$model_samples[outcome == selected_outcome]
  notes <- c("All six target-by-group paths enter jointly; 2005 omitted for each path.",
    "Year-specific target interactions replace Post interactions; no added trends or trimming.",
    "Targets scaled by 10; N (neither-high) is the reference group.",
    "City-year, industry-year and city-industry FE; city-clustered standard errors.",
    paste0("Exact static-model rows preserved. Observed years: ", min(years$first_year),
           "-", max(years$last_year), "."),
    "Pretrend tests use 2001-2004 jointly. Non-rejection does not establish parallel trends.")
  for (extension in c("html", "tex")) {
    modelsummary(models, coef_map = coefficient_map, estimate = "{estimate}",
      statistic = "({std.error})", stars = FALSE, fmt = 4, gof_map = gof_map,
      title = paste(outcome_labels[[outcome]], "- joint event study"), notes = notes,
      output = file.path(out_dir, "tables", paste0(outcome, "_event_study.", extension)))
  }
}

# 2. Plot all lead/lag paths, with an explicit normalized reference ---------------
coefficients[, is_reference := FALSE]
reference <- unique(coefficients[, .(model_id, definition, outcome, path_id, pollutant, group)])
reference[, `:=`(year = bundle$reference_year, estimate = 0, conf_low = 0, conf_high = 0,
                 std_error = NA_real_, p_value = NA_real_, statistic = NA_real_,
                 is_reference = TRUE)]
reference[, term := paste0(path_id, "_y", year)]
plot_data <- rbindlist(list(coefficients, reference), use.names = TRUE, fill = TRUE)
setorder(plot_data, outcome, path_id, definition, year)
stopifnot(nrow(reference) == 60L, nrow(plot_data) == 516L,
          all(reference$estimate == 0), all(is.na(reference$std_error)))
export_table("event_plot_data", plot_data)
path_order <- c("so2_S", "cod_S", "so2_C", "cod_C", "so2_B", "cod_B")
path_labels <- c("SO2 target | SO2-only high", "COD target | SO2-only high",
  "SO2 target | COD-only high", "COD target | COD-only high",
  "SO2 target | Both-high", "COD target | Both-high")
plot_data[, panel := factor(path_id, levels = path_order, labels = path_labels)]
plot_data[, plot_year := year + fifelse(definition == "I1", -0.07, 0.07)]

#' Journal-neutral event-study plot theme.
#' @param base_size Font size appropriate to standalone figures.
#' @return ggplot2 theme.
theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) +
    theme(plot.title = element_text(face = "bold", color = "#2c3e50"),
      axis.title = element_text(color = "#2c3e50"), axis.text = element_text(color = "#2c3e50"),
      legend.position = "bottom", legend.title = element_blank(),
      panel.grid.minor = element_blank(), panel.spacing.x = grid::unit(1.5, "lines"),
      strip.text = element_text(face = "bold", size = 12),
      plot.caption = element_text(size = 11))
}
for (selected_outcome in outcomes) {
  data <- plot_data[outcome == selected_outcome]
  plot <- ggplot(data, aes(x = plot_year, y = estimate, color = definition,
                          group = definition)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#95a5a6") +
    geom_vline(xintercept = bundle$policy_year - 0.5, linetype = "dotted", color = "#2c3e50") +
    geom_errorbar(data = data[is_reference == FALSE], aes(ymin = conf_low, ymax = conf_high),
                   width = 0.10, linewidth = 0.45) +
    geom_line(linewidth = 0.5) +
    geom_point(aes(shape = is_reference), size = 2) +
    scale_shape_manual(values = c("FALSE" = 16, "TRUE" = 1), guide = "none") +
    scale_color_manual(values = c(I1 = "#1a4f8a", I3 = "#c0392b")) +
    scale_x_continuous(breaks = seq(min(data$year), max(data$year), by = 2L)) +
    facet_wrap(~panel, ncol = 2, scales = "free_y") +
    labs(title = paste("Joint event study:", outcome_labels[[selected_outcome]]),
      subtitle = "Six paths estimated together; neither-high industries as reference",
      x = "Year (policy begins 2006)",
      y = "Differential coefficient per 10 stored target units, relative to 2005",
      caption = paste("Pointwise 95% city-clustered intervals; hollow 2005 points are normalized.",
                      "\nI1: intensity quartile; I3: total-emissions quartile. Facet scales differ.")) +
    theme_project()
  for (extension in c("png", "pdf")) {
    ggsave(file.path(out_dir, "figures", paste0(selected_outcome, "_joint_event.", extension)),
      plot, width = 14, height = 11, dpi = 160, bg = "transparent")
  }
  saveRDS(plot, file.path(out_dir, "figures", paste0(selected_outcome, "_joint_event.rds")))
}

# 3. Report the complete diagnostic families, not selected passes ----------------
#' Escape plain text for HTML cells.
#' @param value Character vector.
#' @return Escaped vector.
escape_html <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  gsub(">", "&gt;", value, fixed = TRUE)
}

#' Render an audit table, preserving counts and very small p-values.
#' @param value Aggregate data frame.
#' @return HTML string.
render_table <- function(value) {
  value <- as.data.frame(value)
  count_columns <- c("nobs", "firms", "cities", "industries", "first_year", "last_year",
    "df_num", "df_denom", "terms", "pre_rows", "post_rows", "singleton_rows_removed")
  for (name in names(value)) {
    if (name %in% count_columns || is.integer(value[[name]])) {
      value[[name]] <- format(value[[name]], scientific = FALSE, digits = 15, trim = TRUE)
    } else if (startsWith(name, "p_") && is.numeric(value[[name]])) {
      value[[name]] <- format.pval(value[[name]], digits = 4, eps = .Machine$double.eps)
    } else if (is.numeric(value[[name]])) {
      value[[name]] <- format(signif(value[[name]], 5), trim = TRUE)
    }
  }
  header <- paste0("<th>", escape_html(names(value)), "</th>", collapse = "")
  rows <- apply(value, 1, function(row) {
    paste0("<tr>", paste0("<td>", escape_html(row), "</td>", collapse = ""), "</tr>")
  })
  paste0("<div class='scroll'><table><tr>", header, "</tr>", paste(rows, collapse = ""),
         "</table></div>")
}
sections <- unlist(lapply(outcomes, function(selected_outcome) {
  c(paste0("<h2>", outcome_labels[[selected_outcome]], "</h2>"),
    paste0("<img src='figures/", selected_outcome,
           "_joint_event.png' alt='Joint event study: ", outcome_labels[[selected_outcome]], "'>"),
    "<p>Each path test jointly tests its four 2001-2004 coefficients. Holm adjustment",
    "uses the complete 60-test path family, not just the six tests for this outcome.</p>",
    render_table(path_tests[outcome == selected_outcome, !"outcome"]),
    paste0("<p><a href='tables/", selected_outcome,
      "_event_study.html'>All event coefficients and standard errors</a></p>"))
}))
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>Joint model: pretrend tests</title><style>",
  "body{font:16px/1.55 system-ui;max-width:1220px;margin:40px auto;padding:0 20px;color:#243444}",
  "h1,h2{color:#1a4f8a}table{border-collapse:collapse;font-size:14px}img{max-width:100%}",
  "td,th{padding:8px;border-bottom:1px solid #ddd;text-align:left}.scroll{overflow:auto}",
  "aside{border-left:4px solid #c0392b;background:#faf6f4;padding:15px}a{color:#1a4f8a}",
  "details{margin:20px 0}summary{cursor:pointer;font-weight:600}</style><body>",
  "<h1>Pretrend tests for the joint target model</h1>",
  "<p>21 October 2026. I1 and I3, five outcomes, ten joint event-study regressions.</p>",
  "<aside>These tests diagnose the current specification; they are not a search for a",
  "specification that passes. Rejection warns against the current parallel-trends model.",
  "Non-rejection does not establish parallel trends, adequate power or causal validity.</aside>",
  "<h2>Primary result: all six paths before policy</h2>",
  paste0("<p>At the nominal 5% level, ", sum(overall$p_value < 0.05), " of ", nrow(overall),
    " overall tests reject. After Holm adjustment across these ten primary tests, ",
    sum(overall$p_holm < 0.05), " reject.</p>"),
  "<p>Null: all 24 coefficients for 2001-2004 (six paths x four years) are zero,",
  "relative to the omitted year 2005. City-clustered Wald F tests; denominator df=G-1.</p>",
  render_table(overall),
  "<h2>What was held fixed</h2><p>The observed-stayer sample, I1/I3 industry definitions,",
  "signed untrimmed targets divided by 10, city-year/industry-year/city-industry FE,",
  "city clustering and finite-sample corrections are unchanged. Actual rows match each",
  "script-20 Full_six fit exactly. No added trends, firm FE, trimming or new exclusions.</p>",
  "<p>Y = three pairwise FE + sum over targets SO2/COD, groups S/C/B and years other",
  "than 2005 of beta(target,group,year) x (target/10) x group indicator x year indicator.</p>",
  "<p>Both targets' paths are jointly dynamic. S=SO2-only high, C=COD-only high,",
  "B=both-high; N=neither-high is the omitted relative-exposure group, not assumed",
  "unregulated. Year indicators replace Post interactions, allowing pre-policy slopes.</p>",
  "<p>Each plot shows pointwise 95% t intervals, not simultaneous confidence bands.",
  "The 2005 zeros are normalization, not estimated observations or tests.</p>",
  "<h2>Target-level diagnostics</h2>",
  "<p>Each target test covers all three groups and four pre years (12 restrictions).",
  "Its Holm adjustment uses the separate family of 20 target-level tests.</p>",
  render_table(tests[family == "pollutant_20",
    .(definition, outcome, test, df_num, p_value, p_holm)]),
  sections,
  "<details><summary>All 90 tests and declared multiple-testing families</summary>",
  render_table(tests[, .(definition, outcome, test, family, f_statistic,
                        df_num, df_denom, p_value, p_holm)]), "</details>",
  "<details><summary>Pre-period magnitudes and uncertainty for all 60 paths</summary>",
  "<p>The largest-absolute lead is a descriptive summary, not a new selected test.",
  "Its interval is pointwise; all four pre-period coefficients appear in the plots/tables.</p>",
  render_table(tables$preperiod_magnitudes), "</details>",
  "<details><summary>Actual estimation samples</summary>",
  render_table(tables$model_samples[, .(definition, outcome, nobs, firms, cities,
    terms, first_year, last_year, singleton_rows_removed, identical_static_rows)]), "</details>",
  "<h2>Interpretation limits</h2><p>Only the full six-path joint specification is tested",
  "here, not every restricted comparison from the industry ladder. Full-period",
  "non-switcher selection and inherited survivor selection remain. No firm assignment",
  "was newly frozen and the wider geography audit remains deferred.</p>",
  "<p>Value added ends in 2007: it uses 36 event coefficients and post years 2006-2007.",
  "Other outcomes end in 2009 and use 48 event coefficients. All use the same four",
  "pre years and 2005 reference. Tests do not identify whether deviations reflect",
  "confounding, anticipation, composition changes or measurement problems.</p>",
  "<p>Full-precision exports: <a href='tables/overall_pretrends.csv'>primary tests</a> | ",
  "<a href='tables/pretrend_tests.csv'>all tests</a> | ",
  "<a href='tables/event_coefficients.csv'>estimated coefficients</a> | ",
  "<a href='tables/model_samples.csv'>samples</a> | ",
  "<a href='tables/group_year_support.csv'>annual group support</a> | ",
  "<a href='tables/residualized_design.csv'>rank diagnostics</a>.</p></body></html>")
writeLines(report, file.path(out_dir, "overview.html"), useBytes = TRUE)
bundle$tables <- tables
bundle$report_session_info <- sessionInfo()
saveRDS(bundle, file.path(out_dir, "results.rds"))
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))),
          identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
