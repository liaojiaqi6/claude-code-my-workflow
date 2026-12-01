# Cached-result report for the CESD pollutant-specific zeros-as-missing steps 1–3.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: script-26 results, exact samples and prior CESD full-joint estimates.
# Outputs: HTML overview, modelsummary HTML/TeX tables, PNG/PDF/RDS figures.

# 1. Load verified estimates and prepare labelled comparisons ------------------
bundle <- readRDS(file.path(out_dir, "results.rds"))
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))))
tables <- bundle$tables
coefficients <- tables$coefficients
full <- tables$full_joint_coefficients
primary <- full[outcome %in% c("cod_tons", "so2_tons")]
colors <- c(I1 = "#1a4f8a", I3 = "#c0392b")
term_labels <- c(so2_broad = "SO2 target x (S+B)", cod_broad = "COD target x (C+B)",
  so2_S = "SO2 target x S", so2_C = "SO2 target x C", so2_B = "SO2 target x B",
  cod_S = "COD target x S", cod_C = "COD target x C", cod_B = "COD target x B")
prior <- readRDS("output/cesd_pollution_behavior/results.rds")$tables$coefficients
comparison <- merge(primary[, .(definition, outcome, term, new_estimate = estimate,
  new_p_value = p_value, new_pct_change = pct_change)],
  prior[dynamic == FALSE & outcome %in% c("cod_tons", "so2_tons"),
    .(definition, outcome, term, old_estimate = estimate, old_p_value = p_value,
      old_pct_change = pct_change)], by = c("definition", "outcome", "term"))
export_table("prior_full_joint_comparison", comparison)
restricted_prior <- readRDS("output/cesd_restricted_steps/results.rds")$tables$full_joint_coefficients
restricted_comparison <- merge(primary[, .(definition, outcome, term,
  new_estimate = estimate, new_p_value = p_value, new_pct_change = pct_change)],
  restricted_prior[outcome %in% c("cod_tons", "so2_tons"), .(definition, outcome, term,
    restricted_estimate = estimate, restricted_p_value = p_value,
    restricted_pct_change = pct_change)], by = c("definition", "outcome", "term"))
export_table("restricted_full_joint_comparison", restricted_comparison)
exclusive_cross <- coefficients[outcome %in% c("cod_tons", "so2_tons") &
  ((specification == "SO2_exclusive_joint" & term == "cod_S") |
    (specification == "COD_exclusive_joint" & term == "so2_C"))]
export_table("exclusive_cross_target", exclusive_cross)
availability_panel <- as.data.table(readRDS(file.path(out_dir, "analysis_panel.rds")))
export_table("annual_reading_availability", availability_panel[, .(base_rows = .N,
  cod_zero_recoded = sum(cod_zero_recoded), so2_zero_recoded = sum(so2_zero_recoded),
  cod_available = sum(is.finite(cod_tons)), so2_available = sum(is.finite(so2_tons)),
  both_available = sum(is.finite(cod_tons) & is.finite(so2_tons))), by = year][order(year)])
rm(availability_panel)

#' Apply the project scientific-figure style.
#' @param base_size Base text size.
#' @return A ggplot theme.
theme_custom <- function(base_size = 14) {
  theme_minimal(base_size = base_size) + theme(
    plot.title = element_text(face = "bold", color = "#2c3e50"),
    axis.title = element_text(color = "#2c3e50"), axis.text = element_text(color = "#2c3e50"),
    legend.position = "bottom", legend.title = element_blank(),
    panel.grid.minor = element_blank(), strip.text = element_text(face = "bold"))
}

#' Save a figure and its exact plotted data.
#' @param plot ggplot object.
#' @param data Plotted observations.
#' @param stem Filename stem.
#' @param width Width in inches.
#' @param height Height in inches.
#' @return NULL invisibly.
save_figure <- function(plot, data, stem, width = 13, height = 8) {
  saveRDS(list(plot = plot, data = data), file.path(out_dir, "figures", paste0(stem, ".rds")))
  for (extension in c("png", "pdf")) ggsave(file.path(out_dir, "figures",
    paste0(stem, ".", extension)), plot, width = width, height = height,
    dpi = 160, bg = "transparent")
  invisible(NULL)
}

# 2. Figures: sample-comparison ladder, full joint coefficients and dynamics ----
ladder_map <- data.table(
  specification = c("SO2_broad", "SO2_drop_C", "SO2_exclusive", "SO2_exclusive_joint",
    "COD_broad", "COD_drop_S", "COD_exclusive", "COD_exclusive_joint"),
  term = c("so2_broad", "so2_broad", "so2_S", "so2_S",
    "cod_broad", "cod_broad", "cod_C", "cod_C"),
  arm = rep(c("SO2 target", "COD target"), each = 4),
  comparison = rep(c("1 Broad", "2 Remove other-only controls",
    "3 Exclusive + N", "4 Exclusive + other target"), 2))
ladder <- merge(coefficients[outcome %in% c("cod_tons", "so2_tons") & dynamic == FALSE],
  ladder_map, by = c("specification", "term"))
ladder[, outcome_label := fifelse(outcome == "cod_tons", "COD emissions", "SO2 emissions")]
ladder[, comparison := factor(comparison, levels = rev(unique(ladder_map$comparison)))]
plot <- ggplot(ladder, aes(pct_change, comparison, color = definition)) +
  geom_vline(xintercept = 0, color = "#95a5a6", linetype = 2) +
  geom_errorbar(aes(xmin = pct_low, xmax = pct_high), orientation = "y",
    width = .16, position = position_dodge(width = .45)) +
  geom_point(position = position_dodge(width = .45), size = 2.4) +
  facet_grid(outcome_label ~ arm, scales = "free_x") + scale_color_manual(values = colors) +
  labs(title = "Steps 1–2: own-target estimates across industry comparisons",
    subtitle = "Zero emissions set missing separately for each pollutant; no joint deletion",
    x = "Conditional-mean differential (%) per 10 stored target units", y = NULL,
    caption = "PPML; city-clustered 95% pointwise intervals. Sample changes are not bias estimates.") +
  theme_custom()
save_figure(plot, ladder, "industry_ladder", width = 15, height = 9)
plot_data <- copy(primary)
plot_data[, term_label := factor(term_labels[term], levels = rev(term_labels[paths$term]))]
plot_data[, outcome_label := fifelse(outcome == "cod_tons", "COD emissions", "SO2 emissions")]
plot <- ggplot(plot_data, aes(pct_change, term_label, color = definition)) +
  geom_vline(xintercept = 0, color = "#95a5a6", linetype = 2) +
  geom_errorbar(aes(xmin = pct_low, xmax = pct_high), orientation = "y",
    width = .16, position = position_dodge(width = .45)) +
  geom_point(position = position_dodge(width = .45), size = 2.5) +
  facet_wrap(~outcome_label, scales = "free_x") + scale_color_manual(values = colors) +
  labs(title = "Step 3: full six-term joint target model",
    subtitle = "Zero emissions set missing separately for each pollutant; no joint deletion",
    x = "Conditional-mean differential (%) per 10 stored target units", y = NULL,
    caption = "Relative to N industries; PPML; city-clustered 95% pointwise intervals.") +
  theme_custom()
save_figure(plot, plot_data, "full_joint_emissions")
for (outcome_name in c("cod_tons", "so2_tons")) {
  event <- copy(coefficients[dynamic == TRUE & outcome == outcome_name])
  event[, path := sub("_y[0-9]+$", "", term)]
  reference <- unique(event[, .(definition, outcome, path)])
  reference[, `:=`(year = reference_year, estimate = 0, conf_low = 0, conf_high = 0)]
  event <- rbindlist(list(event, reference), fill = TRUE)
  event[, path_label := factor(term_labels[path], levels = term_labels[paths$term])]
  plot <- ggplot(event, aes(year, estimate, color = definition, group = definition)) +
    geom_hline(yintercept = 0, color = "#95a5a6", linetype = 2) +
    geom_vline(xintercept = policy_year - .5, color = "#95a5a6", linetype = 3) +
    geom_line() + geom_point(size = 1.8) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = .12,
      position = position_dodge(width = .12)) +
    facet_wrap(~path_label, ncol = 3, scales = "free_y") +
    scale_x_continuous(breaks = analysis_years) + scale_color_manual(values = colors) +
    labs(title = paste(if (outcome_name == "cod_tons") "COD" else "SO2",
      "emissions: full-joint event study"), x = "Calendar year (2005 reference)",
      subtitle = "Own-pollutant positive readings; no additional pre/post support restriction",
      y = "PPML log-mean differential per 10 target units",
      caption = "City-clustered 95% pointwise intervals. 2005 is normalized to zero, not estimated.") +
    theme_custom() + theme(axis.text.x = element_text(angle = 45, hjust = 1))
  save_figure(plot, event, paste0(outcome_name, "_event"), width = 15, height = 9)
}

# 3. Publication tables from cached coefficient summaries ----------------------
#' Convert saved coefficients into modelsummary's documented summary-list format.
#' @param id Exact model identifier.
#' @return A modelsummary_list containing tidy coefficients and sample size.
make_model_summary <- function(id) {
  b <- coefficients[model_id == id]
  n <- tables$model_samples[model_id == id, nobs]
  stopifnot(nrow(b) > 0L, length(n) == 1L)
  structure(list(tidy = data.frame(term = b$term, estimate = b$estimate,
    std.error = b$std_error, statistic = b$statistic, p.value = b$p_value,
    conf.low = b$conf_low, conf.high = b$conf_high), glance = data.frame(nobs = n)),
    class = "modelsummary_list")
}
table_links <- character()
model_notes <- c("Targets /10 x industry group x Post; policy starts in 2006.",
  "City-year, industry-year and city-industry fixed effects; city-clustered standard errors.",
  "Zero emissions missing separately by pollutant; generation, removal and facilities unchanged.",
  "I1: 2005 intensity quartile; I3: 2005 total-emission quartile. Raw slopes; no significance stars.")
table_sets <- list(Step1 = c("SO2_broad", "COD_broad", "Both_broad"),
  Step2_SO2 = c("SO2_broad", "SO2_drop_C", "SO2_exclusive", "SO2_exclusive_joint"),
  Step2_COD = c("COD_broad", "COD_drop_S", "COD_exclusive", "COD_exclusive_joint"),
  Step3 = c("NoB_four", "Full_SO2_three", "Full_COD_three", "Full_six"))
for (outcome_name in outcomes$outcome) {
  selected <- setNames(lapply(definitions, function(definition) {
    make_model_summary(paste(definition, outcome_name, "Full_six", sep = "_"))
  }), definitions)
  stem <- paste0("joint_", outcome_name)
  for (extension in c("html", "tex")) modelsummary(selected, coef_map = term_labels,
    estimate = "{estimate}", statistic = "({std.error})", stars = FALSE, fmt = 4,
    gof_map = data.frame(raw = "nobs", clean = "Observations", fmt = "%.0f"),
    notes = model_notes,
    output = file.path(out_dir, "tables", paste0(stem, ".", extension)))
  table_links <- c(table_links, paste0("<li><a href='tables/", stem, ".html'>",
    outcome_name, ": full joint model</a></li>"))
  if (outcome_name %in% c("cod_tons", "so2_tons")) {
    for (definition in definitions) for (table_name in names(table_sets)) {
      selected_specs <- table_sets[[table_name]]
      selected <- setNames(lapply(selected_specs, function(specification) {
        make_model_summary(paste(definition, outcome_name, specification, sep = "_"))
      }), selected_specs)
      stem <- paste(definition, outcome_name, table_name, sep = "_")
      for (extension in c("html", "tex")) modelsummary(selected, coef_map = term_labels,
        estimate = "{estimate}", statistic = "({std.error})", stars = FALSE, fmt = 4,
        gof_map = data.frame(raw = "nobs", clean = "Observations", fmt = "%.0f"),
        notes = model_notes,
        output = file.path(out_dir, "tables", paste0(stem, ".", extension)))
      table_links <- c(table_links, paste0("<li><a href='tables/", stem, ".html'>",
        definition, " / ", outcome_name, " / ", table_name, "</a></li>"))
    }
  }
}

# 4. Self-contained overview with explicit scope and limitations ---------------
#' Escape text for an HTML table cell.
#' @param x Character vector.
#' @return Escaped character vector.
escape_html <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

#' Render a small aggregate table without exposing firm identifiers.
#' @param data Aggregate data frame.
#' @return HTML table string.
html_table <- function(data) {
  display <- as.data.frame(data)
  for (column in names(display)) {
    x <- display[[column]]
    display[[column]] <- if (is.numeric(x)) {
      if (all(is.na(x) | x == floor(x))) format(x, big.mark = ",", trim = TRUE) else
        formatC(x, digits = 4, format = "g")
    } else as.character(x)
    display[[column]] <- escape_html(display[[column]])
  }
  paste0("<div class='scroll'><table><thead><tr><th>",
    paste(escape_html(names(display)), collapse = "</th><th>"),
    "</th></tr></thead><tbody>", paste(apply(display, 1, function(row)
      paste0("<tr><td>", paste(row, collapse = "</td><td>"), "</td></tr>")), collapse = ""),
    "</tbody></table></div>")
}
pretrends <- tables$primary_pretrends
cross <- tables$wald_tests[test == "cross_exposure_zero" &
  outcome %in% c("cod_tons", "so2_tons")]
metadata <- tables$metadata_caveat
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>CESD: pollutant-specific zeros as missing, steps 1–3</title>",
  "<style>body{max-width:1180px;margin:36px auto;padding:0 24px;font:16px/1.55 Arial;",
  "color:#243746;background:white}h1,h2{color:#1a4f8a}h2{margin-top:36px}",
  "table{border-collapse:collapse;font-size:14px;width:100%}th,td{padding:8px;",
  "border-bottom:1px solid #ddd;text-align:right}th:first-child,td:first-child{text-align:left}",
  ".scroll{overflow-x:auto}img{width:100%;height:auto}.note{background:#f3f5f7;padding:16px}",
  "a{color:#1a4f8a}</style><h1>CESD pollution behavior: steps 1–3</h1>",
  "<p>Pollutant-specific zero-to-missing recoding; 2001–2009; policy begins in 2006.</p>",
  paste0("<div class='note'><strong>Base panel: ",
    format(tables$sample_flow$rows[1], big.mark = ","), " firm-years, ",
    format(tables$sample_flow$firms[1], big.mark = ","), " firms, ",
    tables$sample_flow$cities[1], " cities. No base-panel rows deleted.</strong>"),
  " A COD zero makes only COD emissions missing; an SO2 zero makes only SO2 emissions missing.",
  " Valid readings of the other pollutant remain eligible. This is not the previous joint complete-case sample.",
  " Actual regression samples differ with industry restrictions, outcome availability and FE exclusions.</div>",
  "<h2>Design and interpretation</h2><p>Fixed 2005 industry definitions: I1 = top-quartile emission",
  " intensity; I3 = top-quartile total emissions. S = SO2-high only, C = COD-high only,",
  " B = high on both, N = neither high. These labels do not imply zero pollution.</p>",
  "<p>Both continuous signed city targets are scaled by 10 stored units, with no trimming or",
  " winsorization. Fixed effects: city-year, industry-year and city-industry; city-clustered",
  " uncertainty. No firm fixed effects or province trends are added.</p>",
  "<p>Step 1 is a harmonized literature-style benchmark, not an exact replication of a specific",
  " paper. Step 2 changes industry comparisons one component at a time. Step 3 first excludes B",
  " and estimates four group slopes, then restores B for the full six-term model. The no-B model",
  " is not the earlier proposed four-term model that imposes zero cross-effects in the full sample.</p>",
  "<p>Every static regressor is target/10 × industry-group indicator × Post.",
  " The broad SO2 group is S+B; the broad COD group is C+B.",
  " Industry definitions are inherited from the 2005 project pollution crosswalk,",
  " not reestimated from the CESD outcome sample.</p>",
  "<details><summary>All 13 specifications</summary>",
  html_table(tables$specification_manifest), "</details>",
  "<p>Four emission/generation outcomes use PPML; eight remaining outcomes use OLS. PPML estimates",
  " concern multiplicative conditional-mean differentials. Effect displays are 100[exp(beta)-1];",
  " intensity denominators are current-price output, not physical output.</p>",
  "<h2>Sample and support</h2>", html_table(tables$sample_flow),
  html_table(tables$zero_recode_audit),
  html_table(tables$pollutant_availability),
  "<h3>Reading availability by year</h3>", html_table(tables$annual_reading_availability),
  "<p>The original base-panel firms have at least one observation before and after the policy.",
  " No additional outcome-specific pre/post restriction is imposed: some firms have usable",
  " readings only before or only after recoding. Availability below is before FE exclusions;</p>",
  html_table(tables$outcome_availability),
  "<p>The following are actual full-joint emission samples after all estimator exclusions.</p>",
  html_table(tables$model_samples[specification == "Full_six" &
    outcome %in% c("cod_tons", "so2_tons"), .(definition, outcome, nobs, firms, cities,
      firms_with_both_periods, fe_removed_rows)]),
  html_table(tables$group_support),
  paste0("<p>Emission levels, logs and intensities propagate the pollutant-specific missing values.",
    " Generation, prevalidated removed/generated shares and facility measures are unchanged.",
    " Removal-share accounting validation is retained from the original recorded data; it is not",
    " reconstructed using the recoded emissions. Genuine zero removal shares and facility indicators",
    " remain valid. Early industry-label conflicts remain for ",
    metadata$early_sector_label_conflicts, " rows; numeric industry assignments are unchanged.</p>"),
  "<h2>Steps 1–2: industry comparisons</h2>",
  "<img src='figures/industry_ladder.png' alt='Own-target comparison ladder for COD and SO2 emissions'>",
  "<p>Coefficient changes across sample restrictions combine population and weighting changes",
  " with model differences; they are not estimates of contamination bias. Nested model changes",
  " within a fixed outcome/population have verified identical actual estimation rows.</p>",
  "<h3>Other-target slopes within exclusive-industry comparisons</h3>",
  "<p>S+N jointly includes SO2×S and COD×S; C+N jointly includes SO2×C and COD×C.",
  " The other-target slopes below use exploratory raw p-values and pointwise intervals.",
  " They are not, by themselves, causal spillover estimates.</p>",
  html_table(exclusive_cross[, .(definition, outcome, specification, term, pct_change,
    pct_low, pct_high, p_value)]),
  "<h2>Step 3: full joint model</h2>",
  paste0("<p>Primary emission slopes: ", primary[p_value < .05, .N], " of 24 have raw p&lt;0.05; ",
    primary[p_holm < .05, .N], " of 24 remain below 0.05 after Holm correction.</p>"),
  "<img src='figures/full_joint_emissions.png' alt='Six joint target slopes for COD and SO2 emissions'>",
  html_table(primary[, .(definition, outcome, term, pct_change, pct_low, pct_high,
    p_value, p_holm)]),
  "<h2>Joint pre-trend checks</h2>",
  "<p>Each test jointly sets 24 pre-policy coefficients (six paths × 2001–2004) to zero;",
  " 2005 is omitted. F inference uses the full city-clustered covariance. Holm adjustment",
  " is across the four overall tests. Non-rejection does not establish parallel trends.</p>",
  html_table(pretrends[, .(definition, outcome, f_statistic, df_num, df_denom, p_value, p_holm)]),
  "<img src='figures/cod_tons_event.png' alt='COD full-joint event study'>",
  "<img src='figures/so2_tons_event.png' alt='SO2 full-joint event study'>",
  "<h2>Cross-target restrictions</h2><p>Joint null: SO2×C = COD×S = 0. These restrictions",
  " are tested, not imposed. The adjusted column uses the 24-test family across all outcomes",
  " and both industry definitions for this restriction.</p>",
  html_table(cross[, .(definition, outcome, f_statistic, df_num, df_denom, p_value, p_holm)]),
  "<h2>Limits of zeros-as-missing</h2><p>Each emission regression now uses positive readings of",
  " its own pollutant; COD and SO2 regressions need not contain the same firms or years.",
  " Generation and facility models still retain their originally valid zero outcomes.",
  " Selection depends on reported pollution, including post-policy outcomes. A zero reading",
  " can be genuine abatement. Excluding it from an emission regression changes the estimand",
  " and may introduce selection bias; it does not itself clean identification.",
  " These PPML regressions on positive readings are not zero-truncated structural models.</p>",
  "<p>Missing desulfurization-facility data after 2003 cannot support a policy regression.",
  " General exhaust facilities are not SO2-specific. Generated = emitted + removed may be",
  " mechanically constructed, not an independent measurement check. Reporting coverage also changes.</p>",
  "<h2>Saved tables and replication outputs</h2><p>All 312 static models and four event models",
  " are saved with exact row membership and provenance. Primary full-joint coefficients use a",
  " 24-test Holm family; 120 secondary full-joint coefficients form a separate family.",
  " Ladder estimates are exploratory. No specification was selected for significance.</p><ul>",
  table_links, "</ul><ul>",
  "<li><a href='tables/model_samples.csv'>Actual sample sizes for every model</a></li>",
  "<li><a href='tables/coefficients.csv'>All coefficients and pointwise intervals</a></li>",
  "<li><a href='tables/full_joint_coefficients.csv'>Joint coefficients with multiplicity adjustment</a></li>",
  "<li><a href='tables/wald_tests.csv'>All full-joint restriction tests</a></li>",
  "<li><a href='tables/prior_full_joint_comparison.csv'>Comparison with original CESD models retaining zeros</a></li>",
  "<li><a href='tables/restricted_full_joint_comparison.csv'>Comparison with the prior 153,580-row joint restriction</a></li>",
  "<li><a href='tables/zero_recode_audit.csv'>Independent pollutant recoding audit</a></li>",
  "<li><a href='tables/outcome_availability.csv'>Outcome-specific availability and pre/post support</a></li>",
  "<li><a href='tables/annual_reading_availability.csv'>Annual reading availability</a></li>",
  "</ul></html>")
writeLines(report, file.path(out_dir, "overview.html"), useBytes = TRUE)
saveRDS(list(tables = tables, report = report), file.path(out_dir, "report_data.rds"))
