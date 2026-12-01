# Report companion for 20_industry_ladder_joint.R; source from that entry point.
# Author: project research workflow / Codex; date: 2026-10-21.
# Purpose: render saved estimates without reestimating or changing model selection.
# Inputs: saved script-20 bundle and fitted models; script-19 benchmark fits.
# Outputs: HTML/TeX tables, comparison CSV/RDS, PNG/PDF/RDS plots and overview HTML.

# 1. Load verified results and construct transparent comparisons -----------------
bundle <- readRDS(file.path(out_dir, "results.rds"))
previous <- readRDS(bundle$previous_results_path)
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))),
          identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
tables <- bundle$tables
outcomes <- bundle$outcomes
definitions <- bundle$definitions
outcome_labels <- bundle$outcome_labels
coefficient_data <- copy(tables$coefficients)
model_data <- copy(tables$model_samples)
arm_specs <- list(
  SO2 = c("SO2_only", "SO2_drop_C", "SO2_exclusive", "SO2_exclusive_joint"),
  COD = c("COD_only", "COD_drop_S", "COD_exclusive", "COD_exclusive_joint"))
stage_labels <- c("1. Broad benchmark", "2. Remove other-only controls",
                   "3. Remove both-high treated", "4. Add other target (same pair)")
ladder <- rbindlist(lapply(names(arm_specs), function(arm) {
  term_name <- if (arm == "SO2") "d_so2" else "d_cod"
  rbindlist(lapply(seq_along(stage_labels), function(stage_number) {
    spec_name <- arm_specs[[arm]][stage_number]
    source <- if (stage_number == 1L) previous$tables$coefficients else coefficient_data
    source[specification == spec_name & term == term_name][,
      `:=`(arm = arm, stage = stage_number, stage_label = stage_labels[stage_number])]
  }))
}))
bridge <- merge(
  coefficient_data[specification %in% c("Full_SO2_three", "Full_COD_three"),
    .(definition, outcome, term, single_estimate = estimate, single_se = std_error,
      single_p = p_value)],
  coefficient_data[specification == "Full_six", .(definition, outcome, term,
    joint_estimate = estimate, joint_se = std_error, joint_p = p_value)],
  by = c("definition", "outcome", "term"))
bridge[, coefficient_change := joint_estimate - single_estimate]
export_table("ladder_comparison", ladder)
export_table("full_sample_bridge", bridge)
stopifnot(nrow(ladder) == 80L, nrow(bridge) == 60L)

# 2. Modelsummary exports preserve fitted city-clustered inference ---------------
gof_map <- data.frame(raw = c("nobs", "r2.within"),
                      clean = c("Observations", "Within R2"), fmt = c("%.0f", "%.3e"))
full_coef_map <- c(so2_S = "SO2 x Post x S (relative to N)",
  so2_C = "SO2 x Post x C (relative to N)", so2_B = "SO2 x Post x B (relative to N)",
  cod_S = "COD x Post x S (relative to N)", cod_C = "COD x Post x C (relative to N)",
  cod_B = "COD x Post x B (relative to N)")

#' Render matched HTML and TeX tables from saved fitted models.
#' @param fits Named list of fixest models.
#' @param stem Output filename stem.
#' @param title Descriptive title.
#' @param coefficient_map Named vector of labels.
#' @param notes Character notes specifying comparisons and samples.
#' @return NULL, invisibly.
export_models <- function(fits, stem, title, coefficient_map, notes) {
  # Saved fits deliberately omit source data. Export their stored inference directly
  # instead of asking optional modelsummary backends to recover deleted data objects.
  summaries <- lapply(fits, function(fit) {
    coefficient_table <- coeftable(fit)
    intervals <- confint(fit, level = 0.95)
    tidy <- data.frame(term = rownames(coefficient_table),
      estimate = coefficient_table[, 1], std.error = coefficient_table[, 2],
      statistic = coefficient_table[, 3], p.value = coefficient_table[, 4],
      conf.low = intervals[, 1], conf.high = intervals[, 2])
    glance <- data.frame(nobs = nobs(fit), r2.within = as.numeric(fitstat(fit, "wr2")$wr2))
    structure(list(tidy = tidy, glance = glance), class = "modelsummary_list")
  })
  for (extension in c("html", "tex")) {
    modelsummary(summaries, coef_map = coefficient_map, estimate = "{estimate}",
      statistic = "({std.error})", stars = FALSE, fmt = 4, gof_map = gof_map,
      title = title, notes = notes,
      output = file.path(out_dir, "tables", paste0(stem, ".", extension)))
  }
  invisible(NULL)
}

for (definition in definitions) {
  for (outcome in outcomes) {
    prefix <- paste(definition, outcome, sep = "_")
    periods <- model_data[model_id == paste0(prefix, "_Full_six"),
                          paste0(first_year, "-", last_year)]
    common_notes <- c("Targets divided by 10; signed, untrimmed; Post starts in 2006.",
      "City-year, industry-year and city-industry FE; city-clustered standard errors.",
      paste("Observed estimation period:", periods),
      "Observed non-switchers; inherited survivor selection remains; no new pretrend tests.")
    for (arm in names(arm_specs)) {
      fits <- lapply(seq_along(arm_specs[[arm]]), function(stage_number) {
        model_id <- paste(prefix, arm_specs[[arm]][stage_number], sep = "_")
        path <- if (stage_number == 1L) previous$model_paths[[model_id]] else
          bundle$model_paths[[model_id]]
        readRDS(path)
      })
      names(fits) <- c("1 Broad", "2 N controls", "3 Exclusive pair", "4 Pair, both targets")
      comparison_note <- if (arm == "SO2")
        "SO2 ladder: S+B vs C+N; S+B vs N; S vs N; S vs N plus COD x Post x S." else
        "COD ladder: C+B vs S+N; C+B vs N; C vs N; C vs N plus SO2 x Post x C."
      export_models(fits, paste0(prefix, "_", arm, "_ladder"),
        paste(definition, outcome_labels[[outcome]], arm, "comparison ladder"),
        c(d_so2 = "SO2 x Post x focal group", d_cod = "COD x Post x focal group"),
        c(comparison_note, common_notes,
          "Columns 1-3 change the sample; columns 3-4 use exactly identical rows.",
          "Restricted samples differ across I1/I3; N means neither-high, not zero exposure."))
      rm(fits)
    }
    full_specs <- c("Full_SO2_three", "Full_COD_three", "Full_six")
    fits <- lapply(full_specs, function(specification) {
      readRDS(bundle$model_paths[[paste(prefix, specification, sep = "_")]])
    })
    names(fits) <- c("SO2: three groups", "COD: three groups", "Both: six terms")
    export_models(fits, paste0(prefix, "_full_joint"),
      paste(definition, outcome_labels[[outcome]], "group-specific target models"),
      full_coef_map, c(common_notes,
        "All columns use exactly identical full-sample rows, also matching script 19.",
        "S=SO2-only high, C=COD-only high, B=both-high; N=neither-high reference.",
        "Separate additive slopes by group, not a target-product/synergy specification."))
    rm(fits)
    invisible(gc())
  }
}

# 3. Figures: separate sample changes from the full-model coefficients ------------
#' Apply the project's journal-neutral figure theme.
#' @param base_size Font size suitable for presentation.
#' @return ggplot2 theme.
theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) +
    theme(plot.title = element_text(face = "bold", color = "#2c3e50"),
      axis.title = element_text(color = "#2c3e50"),
      axis.text = element_text(color = "#2c3e50"),
      legend.position = "bottom", legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      panel.spacing.x = grid::unit(1.5, "lines"),
      strip.text = element_text(face = "bold", size = 11))
}

#' Add a consistently ordered outcome-by-target facet variable.
#' @param value Plot data containing outcome and arm columns.
#' @return data.table with panel column.
add_panels <- function(value) {
  value[, panel := factor(paste(outcome_labels[outcome], arm, sep = " | "),
    levels = as.vector(t(outer(unname(outcome_labels), c("SO2", "COD"),
                              paste, sep = " | "))))]
  value
}
ladder_plot_data <- add_panels(copy(ladder))
ladder_plot_data[, stage_axis := factor(paste0("Step ", stage),
                                       levels = paste0("Step ", 4:1))]
ladder_plot <- ggplot(ladder_plot_data,
  aes(x = estimate, y = stage_axis, color = definition)) +
  geom_vline(xintercept = 0, linetype = "dashed", color = "#95a5a6") +
  geom_errorbar(aes(xmin = conf_low, xmax = conf_high), orientation = "y",
    width = 0.16, position = position_dodge(width = 0.45)) +
  geom_point(position = position_dodge(width = 0.45), size = 2.2) +
  facet_wrap(~panel, ncol = 2, scales = "free_x") +
  scale_x_continuous(n.breaks = 4) +
  scale_color_manual(values = c(I1 = "#1a4f8a", I3 = "#c0392b")) +
  labs(title = "Industry-comparison ladder: focal target coefficient",
    subtitle = "1 Broad; 2 remove other-only controls; 3 remove both-high; 4 add other target",
    x = "Coefficient per 10 stored target units (95% confidence interval)", y = NULL,
    caption = "Steps 1-3 change samples; steps 3-4 hold rows fixed. I1/I3 restricted samples differ.") +
  theme_project()
full_plot_data <- copy(coefficient_data[specification == "Full_six"])
full_plot_data[, `:=`(arm = ifelse(startsWith(term, "so2_"), "SO2", "COD"),
  group = factor(sub("^.*_", "", term), levels = c("B", "C", "S"),
                 labels = c("Both-high", "COD-only high", "SO2-only high")))]
full_plot_data <- add_panels(full_plot_data)
full_plot <- ggplot(full_plot_data, aes(x = estimate, y = group, color = definition)) +
  geom_vline(xintercept = 0, linetype = "dashed", color = "#95a5a6") +
  geom_errorbar(aes(xmin = conf_low, xmax = conf_high), orientation = "y",
    width = 0.16, position = position_dodge(width = 0.45)) +
  geom_point(position = position_dodge(width = 0.45), size = 2.2) +
  facet_wrap(~panel, ncol = 2, scales = "free_x") +
  scale_x_continuous(n.breaks = 4) +
  scale_color_manual(values = c(I1 = "#1a4f8a", I3 = "#c0392b")) +
  labs(title = "Full six-term joint model: each target's differential response",
    subtitle = "All coefficients relative to neither-high industries; both targets included",
    x = "Coefficient per 10 stored target units (95% confidence interval)", y = NULL,
    caption = "City-clustered inference. Value added: 2001-2007; other outcomes: 2001-2009.") +
  theme_project()
plots <- list(industry_ladder = ladder_plot, full_six = full_plot)
for (name in names(plots)) {
  for (extension in c("png", "pdf")) {
    ggsave(file.path(out_dir, "figures", paste0(name, ".", extension)), plots[[name]],
      width = 15, height = 15, dpi = 160, bg = "transparent")
  }
  saveRDS(plots[[name]], file.path(out_dir, "figures", paste0(name, ".rds")))
}

# 4. Accessible overview and reproducibility closure ----------------------------
#' Escape text for HTML content.
#' @param value Character vector.
#' @return Escaped vector.
escape_html <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  gsub(">", "&gt;", value, fixed = TRUE)
}

#' Format a small aggregate table for the local report.
#' @param value Data frame to render.
#' @return HTML string.
render_table <- function(value) {
  value <- as.data.frame(value)
  count_columns <- c("nobs", "firms", "cities", "industries", "first_year", "last_year",
                     "singleton_rows_removed", "df_num", "df_denom")
  for (name in names(value)) {
    if (name %in% count_columns || is.integer(value[[name]])) {
      value[[name]] <- format(value[[name]], scientific = FALSE, digits = 15, trim = TRUE)
    } else if (is.numeric(value[[name]])) {
      value[[name]] <- format(signif(value[[name]], 5), trim = TRUE)
    }
  }
  header <- paste0("<th>", escape_html(names(value)), "</th>", collapse = "")
  rows <- apply(value, 1, function(row) {
    paste0("<tr>", paste0("<td>", escape_html(row), "</td>", collapse = ""), "</tr>")
  })
  paste0("<div class='scroll'><table><tr>", header, "</tr>",
         paste(rows, collapse = ""), "</table></div>")
}
links <- unlist(lapply(definitions, function(definition) {
  unlist(lapply(outcomes, function(outcome) {
    prefix <- paste(definition, outcome, sep = "_")
    paste0("<li>", definition, " - ", outcome_labels[[outcome]], ": ",
      "<a href='tables/", prefix, "_SO2_ladder.html'>SO2 ladder</a> | ",
      "<a href='tables/", prefix, "_COD_ladder.html'>COD ladder</a> | ",
      "<a href='tables/", prefix, "_full_joint.html'>Full group models</a></li>")
  }))
}))
industry_lists <- tables$industry_definitions[, .(
  definition = rep(definitions, each = .N),
  group = c(I1, I3), cic2 = rep(cic2, times = length(definitions)))][,
    .(industry_codes = paste(cic2, collapse = ", ")), by = .(definition, group)]
broad_tests <- tables$wald_tests[test == "broad_two_term_restrictions",
                                 .(definition, outcome, p_value)]
cross_sales <- coefficient_data[specification == "Full_six" & term == "so2_C" &
                                 outcome %in% c("lnoutput", "lnsales"),
                               .(definition, outcome, estimate, std_error, conf_low,
                                 conf_high, p_value)]
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>Industry comparisons and joint targets</title><style>",
  "body{font:16px/1.55 system-ui;max-width:1220px;margin:40px auto;padding:0 20px;color:#243444}",
  "h1,h2{color:#1a4f8a}table{border-collapse:collapse;font-size:14px}img{max-width:100%}",
  "td,th{padding:8px;border-bottom:1px solid #ddd;text-align:left}.scroll{overflow:auto}",
  "aside{border-left:4px solid #c0392b;background:#faf6f4;padding:15px}a{color:#1a4f8a}",
  "details{margin:20px 0}summary{cursor:pointer;font-weight:600}</style><body>",
  "<h1>Industry comparisons and the six-term joint model</h1>",
  "<p>21 October 2026. 90 new models; I1 and I3; five outcomes. Earlier broad benchmarks reused.</p>",
  "<aside>Preliminary relative-response estimates, not established clean causal effects.",
  "No event study or new pretrend test in this stage. Non-switcher and inherited survivor",
  "selection remain. Geography extensions and pre-policy frozen assignment remain deferred.</aside>",
  "<h2>What to inspect first</h2>",
  paste0("<p>The broad two-term model's four zero/equality restrictions are rejected at",
    " the nominal 5% level in ", sum(broad_tests$p_value < 0.05), " of ", nrow(broad_tests),
    " outcome-by-definition models. These p-values are not adjusted for multiple testing.</p>"),
  render_table(broad_tests),
  "<p>A useful cross-group diagnostic is the SO2 slope in COD-only-high industries (C),",
  "relative to N, while including both targets. Output and sales estimates are below.",
  "The C classification means lower SO2 exposure, not absence of SO2 regulation.</p>",
  render_table(cross_sales),
  "<p>These diagnostics assess conditional regression restrictions, not parallel trends,",
  "a pollutant-specific mechanism or established omitted-variable bias. Employment and",
  "value added, the other group slopes and all tests remain available below.</p>",
  "<h2>What stays fixed</h2><p>The saved 120,218-firm, 839,292-row, 305-city stayer sample",
  "is the starting universe. Raw signed targets, 10-unit scaling, Post from 2006,",
  "city-year/industry-year/city-industry FE and city-clustered inference are unchanged.",
  "No firm FE, target trimming, binning or new assignment rule.</p>",
  "<p>I1 uses 2005 intensity top quartiles; I3 uses 2005 total-emissions top quartiles.",
  "S=SO2-only high, C=COD-only high, B=both-high, N=neither-high. Neither-high is not",
  "synonymous with unpolluted, unregulated or unaffected.</p>",
  "<details><summary>Industry membership by definition</summary>",
  render_table(industry_lists), "</details>",
  "<h2>Change one comparison component at a time</h2><ol>",
  "<li>Broad SO2 comparison S+B vs C+N; broad COD comparison C+B vs S+N.</li>",
  "<li>Remove other-only controls: SO2 uses S+B vs N; COD uses C+B vs N.</li>",
  "<li>Remove both-high treated industries: SO2 uses S vs N; COD uses C vs N.</li>",
  "<li>Hold the exclusive-pair rows fixed and add the other target interacted with",
  "that same focal group: COD x Post x S or SO2 x Post x C.</li></ol>",
  "<p>Steps 1-3 change the population and FE weights; their coefficient movements are",
  "not pure omitted-variable-bias estimates. Restricted I1/I3 samples also differ.</p>",
  "<img src='figures/industry_ladder.png' alt='Four-stage industry comparison estimates'>",
  "<h2>Full-sample bridge: isolate adding the second target</h2>",
  "<p>On identical all-group rows, fit SO2 x Post x each of S,C,B; separately COD x Post",
  "x each of S,C,B; then all six terms together. All match the earlier broad models'",
  "actual outcome-specific observations. The full model does not require the response",
  "in both-high industries to equal the response in exclusive industries.</p>",
  "<p>Y = city-year FE + industry-year FE + city-industry FE +",
  "sum over g=S,C,B of [SO2 slope(g) x (SO2Target/10) x Post x group(g) +",
  "COD slope(g) x (CODTarget/10) x Post x group(g)] + error.</p>",
  "<p>N is the omitted relative-exposure group. Six additive slopes do not estimate a",
  "SO2Target x CODTarget product or demonstrate synergy. Moving from a restricted pair",
  "back to this full model also changes the sample and FE estimation.</p>",
  "<img src='figures/full_six.png' alt='All six joint slopes with confidence intervals'>",
  "<h2>Regression tables</h2><ul>", links, "</ul>",
  "<h2>Predeclared joint tests</h2><p>The broad two-term benchmark imposes four restrictions:",
  "SO2_C=0, COD_S=0, SO2_B=SO2_S and COD_B=COD_C. Tests use the full model's",
  "city-clustered covariance and an F reference with G-1 denominator degrees of freedom.",
  "P-values are unadjusted descriptive tests across multiple outcomes; no model is selected by them.</p>",
  "<details><summary>All 50 tests, including cross-exposure and pooling restrictions</summary>",
  render_table(tables$wald_tests[, .(definition, outcome, test, f_statistic,
                                    df_num, df_denom, p_value)]), "</details>",
  "<h2>Sample and numerical checks</h2><p>Exact sample equality is checked for each",
  "exclusive single/joint pair and all full-sample models. Every model retains all",
  "requested regressors; residualized design rank/conditioning are recorded.</p>",
  "<p>Value added uses 2001-2007, with post-policy years 2006-2007; other outcomes use",
  "2001-2009. Do not interpret their estimates as covering identical policy horizons.</p>",
  "<details><summary>Actual estimation samples for all 90 models</summary>",
  render_table(model_data[, .(definition, outcome, specification, nobs, firms, cities,
                              industries, first_year, last_year, singleton_rows_removed)]),
  "</details><p>Full-precision downloads: <a href='tables/coefficients.csv'>all coefficients</a> | ",
  "<a href='tables/ladder_comparison.csv'>comparison ladder</a> | ",
  "<a href='tables/full_sample_bridge.csv'>same-sample single/joint comparison</a> | ",
  "<a href='tables/wald_tests.csv'>joint tests</a> | ",
  "<a href='tables/residualized_design.csv'>design conditioning</a>.</p>",
  "<p>Targets retain researcher-confirmed official-website/information-disclosure provenance.",
  "Source hashes, fitted objects, exact row membership and session information are saved locally.</p>",
  "</body></html>")
writeLines(report, file.path(out_dir, "overview.html"), useBytes = TRUE)
bundle$tables <- tables
bundle$report_session_info <- sessionInfo()
saveRDS(bundle, file.path(out_dir, "results.rds"))
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))),
          identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
