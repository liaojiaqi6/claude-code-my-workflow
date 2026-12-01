# Four-versus-six-term comparison report from cached verified inputs.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: both script-27 dataset bundles. Outputs: HTML/TeX, PNG/PDF and RDS.

# 1. Combine summaries without pooling firms or estimation samples --------------
bundles <- setNames(lapply(c("CESD", "ASIF"), function(dataset) {
  bundle <- readRDS(file.path(root_dir, dataset, "results.rds"))
  completion <- readRDS(file.path(root_dir, dataset, "completion.rds"))
  stopifnot(identical(bundle$provenance$inputs,
    tools::md5sum(names(bundle$provenance$inputs))),
    identical(bundle$provenance$source_hashes,
      tools::md5sum(names(bundle$provenance$source_hashes))),
    identical(bundle$provenance$code, tools::md5sum(names(bundle$provenance$code))),
    identical(completion$provenance, bundle$provenance),
    identical(completion$outputs, tools::md5sum(names(completion$outputs))),
    nrow(bundle$tables$warnings) == 0L)
  bundle
}), c("CESD", "ASIF"))
tables <- list()
for (name in c("coefficients", "static_coefficients", "model_samples", "restriction",
  "pretrends", "warnings")) tables[[name]] <- rbindlist(lapply(bundles,
    function(bundle) bundle$tables[[name]]), fill = TRUE)
outcomes <- rbindlist(lapply(names(bundles), function(dataset_name) {
  copy(bundles[[dataset_name]]$outcomes)[, dataset := dataset_name]
}))
static <- tables$static_coefficients
comparison <- merge(static[model_type == "Four", .(dataset, definition, outcome, term,
  four_estimate = estimate, four_se = std_error, four_p = p_value, four_holm = p_holm)],
  static[model_type == "Six", .(dataset, definition, outcome, term,
    six_estimate = estimate, six_se = std_error, six_p = p_value, six_holm = p_holm)],
  by = c("dataset", "definition", "outcome", "term"))
comparison[, coefficient_change := four_estimate - six_estimate]
tables$retained_coefficient_comparison <- comparison
for (name in names(tables)) fwrite(tables[[name]],
  file.path(root_dir, "tables", paste0(name, ".csv")), bom = TRUE)
labels <- c(so2_S = "SO2 target x S", so2_C = "SO2 target x C", so2_B = "SO2 target x B",
  cod_S = "COD target x S", cod_C = "COD target x C", cod_B = "COD target x B")
colors <- c(Four = "#1a4f8a", Six = "#95a5a6")

#' Project scientific-figure style.
#' @param base_size Text size.
#' @return ggplot theme.
theme_custom <- function(base_size = 14) {
  theme_minimal(base_size = base_size) + theme(
    plot.title = element_text(face = "bold", color = "#2c3e50"),
    axis.title = element_text(color = "#2c3e50"), axis.text = element_text(color = "#2c3e50"),
    legend.position = "bottom", legend.title = element_blank(), panel.grid.minor = element_blank(),
    strip.text = element_text(face = "bold"))
}

#' Save a plot and its exact aggregate data in the established artifact formats.
#' @param plot ggplot object.
#' @param data Plotted values.
#' @param stem Output filename stem.
#' @param width Width in inches.
#' @param height Height in inches.
#' @return NULL invisibly.
save_figure <- function(plot, data, stem, width = 14, height = 9) {
  saveRDS(list(plot = plot, data = data), file.path(root_dir, "figures", paste0(stem, ".rds")))
  for (extension in c("png", "pdf")) ggsave(file.path(root_dir, "figures",
    paste0(stem, ".", extension)), plot, width = width, height = height, dpi = 160,
    bg = "transparent")
  invisible(NULL)
}

# 2. Retained slopes and restricted event-study figures ------------------------
figure_links <- character()
for (dataset_name in c("CESD", "ASIF")) {
  selected_outcomes <- if (dataset_name == "CESD") c("cod_tons", "so2_tons") else
    bundles$ASIF$outcomes$outcome
  plotted <- copy(static[dataset == dataset_name & outcome %in% selected_outcomes &
    term %in% four_terms])
  plotted[, outcome_label := outcomes$label[match(paste(dataset, outcome),
    paste(outcomes$dataset, outcomes$outcome))]]
  if (dataset_name == "CESD") plotted[, outcome_label :=
    fifelse(outcome == "cod_tons", "COD emissions", "SO2 emissions")]
  plotted[, term_label := factor(labels[term], levels = rev(labels[four_terms]))]
  plotted[, `:=`(display = if (dataset_name == "CESD") 100 * expm1(estimate) else estimate,
    low = if (dataset_name == "CESD") 100 * expm1(conf_low) else conf_low,
    high = if (dataset_name == "CESD") 100 * expm1(conf_high) else conf_high)]
  plot <- ggplot(plotted, aes(display, term_label, color = model_type)) +
    geom_vline(xintercept = 0, color = "#95a5a6", linetype = 2) +
    geom_errorbar(aes(xmin = low, xmax = high), orientation = "y", width = .15,
      position = position_dodge(width = .5)) +
    geom_point(position = position_dodge(width = .5), size = 2.3) +
    facet_grid(definition ~ outcome_label, scales = "free_x") +
    scale_color_manual(values = colors, labels = c(Four = "Four-term restriction", Six = "Six-term benchmark")) +
    labs(title = paste(dataset_name, "retained slopes: four versus six terms"),
      subtitle = "Identical estimation rows within each outcome and definition; cross terms set to zero in Four",
      x = if (dataset_name == "CESD") "PPML mean differential (%) per 10 stored target units" else
        "Raw coefficient per 10 stored target units (log or monetary outcome units)", y = NULL,
      caption = "City-clustered 95% pointwise intervals; I1 intensity / I3 total emissions. Not causal validation.") +
    theme_custom() + theme(panel.spacing.x = grid::unit(1.2, "lines"))
  stem <- paste0(tolower(dataset_name), "_static_comparison")
  save_figure(plot, plotted, stem, width = if (dataset_name == "CESD") 14 else 20, height = 8)
  figure_links <- c(figure_links, paste0("<img src='figures/", stem,
    ".png' alt='", dataset_name, " four-versus-six static coefficient comparison'>"))
}
event <- tables$coefficients[dynamic == TRUE & model_type == "Four"]
event_links <- character()
for (dataset_name in c("CESD", "ASIF")) for (outcome_name in unique(event[dataset == dataset_name, outcome])) {
  plotted <- copy(event[dataset == dataset_name & outcome == outcome_name])
  reference <- unique(plotted[, .(dataset, definition, outcome, path)])
  reference[, `:=`(year = reference_year, estimate = 0, conf_low = 0, conf_high = 0)]
  plotted <- rbindlist(list(plotted, reference), fill = TRUE)
  plotted[, path_label := factor(labels[path], levels = labels[four_terms])]
  outcome_label <- outcomes[dataset == dataset_name & outcome == outcome_name, label]
  if (dataset_name == "CESD") outcome_label <-
    if (outcome_name == "cod_tons") "COD emissions" else "SO2 emissions"
  plot <- ggplot(plotted, aes(year, estimate, color = definition, group = definition)) +
    geom_hline(yintercept = 0, color = "#95a5a6", linetype = 2) +
    geom_vline(xintercept = policy_year - .5, color = "#95a5a6", linetype = 3) +
    geom_line() + geom_point(size = 1.8) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = .12,
      position = position_dodge(width = .12)) +
    facet_wrap(~path_label, ncol = 2, scales = "free_y") +
    scale_color_manual(values = c(I1 = "#1a4f8a", I3 = "#c0392b")) +
    scale_x_continuous(breaks = sort(unique(plotted$year))) +
    labs(title = paste(dataset_name, outcome_label, "— restricted event study"),
      subtitle = "SO2 x C and COD x S are imposed zero in every year, not estimated",
      x = "Year (2005 reference)", y = if (dataset_name == "CESD")
        "PPML log-mean differential per 10 target units" else
          "Outcome-unit coefficient per 10 target units",
      caption = "City-clustered pointwise 95% intervals; 2005 zeros are normalization, not estimates.") +
    theme_custom() + theme(axis.text.x = element_text(angle = 45, hjust = 1))
  stem <- paste(tolower(dataset_name), outcome_name, "four_event", sep = "_")
  save_figure(plot, plotted, stem)
  event_links <- c(event_links, paste0("<img src='figures/", stem,
    ".png' alt='", dataset_name, " ", outcome_name, " four-term event study'>"))
}

# 3. Side-by-side modelsummary tables retain the omitted cross-term rows --------
#' Convert cached coefficient/sample summaries for a single table column.
#' @param dataset_name CESD or ASIF.
#' @param outcome_name Dependent variable.
#' @param definition_name I1 or I3.
#' @param model_name Four or Six.
#' @return A modelsummary_list.
make_summary <- function(dataset_name, outcome_name, definition_name, model_name) {
  b <- static[dataset == dataset_name & outcome == outcome_name &
    definition == definition_name & model_type == model_name]
  n <- tables$model_samples[dataset == dataset_name & outcome == outcome_name &
    definition == definition_name & dynamic == FALSE, nobs]
  stopifnot(nrow(b) %in% c(4L, 6L), length(n) == 1L)
  structure(list(tidy = data.frame(term = b$term, estimate = b$estimate,
    std.error = b$std_error, statistic = b$statistic, p.value = b$p_value,
    conf.low = b$conf_low, conf.high = b$conf_high), glance = data.frame(nobs = n)),
    class = "modelsummary_list")
}
table_links <- character()
for (index in seq_len(nrow(outcomes))) {
  dataset_name <- outcomes$dataset[index]
  outcome_name <- outcomes$outcome[index]
  selected <- list()
  for (definition_name in definitions) for (model_name in c("Four", "Six"))
    selected[[paste(definition_name, model_name)]] <- make_summary(dataset_name,
      outcome_name, definition_name, model_name)
  stem <- paste(tolower(dataset_name), outcome_name, sep = "_")
  notes <- c("Four imposes SO2 x C = COD x S = 0; all industry groups remain. Blank cross-term cells are imposed zeros.",
    "Targets /10 x group x Post; city-year, industry-year, city-industry FE; city-clustered standard errors.",
    "Identical rows within outcome/definition. I1 intensity / I3 total-emissions classifications.",
    paste("Outcome:", outcomes$label[index], "; estimator:", outcomes$estimator[index]),
    "Raw coefficients and pointwise standard errors. See overview for multiplicity-adjusted inference.")
  for (extension in c("html", "tex")) modelsummary(selected, coef_map = labels,
    estimate = "{estimate}", statistic = "({std.error})", stars = FALSE, fmt = 4,
    gof_map = data.frame(raw = "nobs", clean = "Observations", fmt = "%.0f"), notes = notes,
    output = file.path(root_dir, "tables", paste0(stem, ".", extension)))
  table_links <- c(table_links, paste0("<li><a href='tables/", stem, ".html'>",
    dataset_name, " / ", outcomes$label[index], "</a></li>"))
}

# 4. Overview: restrictions and pretrends, not a preferred-model selection -------
#' Escape HTML text.
#' @param x Character vector.
#' @return Escaped vector.
escape_html <- function(x) {
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}
#' Render a small aggregate table, preserving exact integer counts.
#' @param data Aggregate data frame.
#' @return HTML string.
html_table <- function(data) {
  display <- as.data.frame(data)
  for (name in names(display)) {
    x <- display[[name]]
    display[[name]] <- escape_html(if (is.numeric(x)) {
      if (all(is.na(x) | x == floor(x))) format(x, trim = TRUE, big.mark = ",") else
        formatC(x, digits = 4, format = "g")
    } else as.character(x))
  }
  paste0("<div class='scroll'><table><tr><th>", paste(names(display), collapse = "</th><th>"),
    "</th></tr>", paste(apply(display, 1, function(row) paste0("<tr><td>",
      paste(row, collapse = "</td><td>"), "</td></tr>")), collapse = ""), "</table></div>")
}
significance <- static[model_type == "Four", .(coefficients = .N,
  nominal_p_below_05 = sum(p_value < .05), holm_p_below_05 = sum(p_holm < .05)),
  by = .(dataset, family)]
pretrend_display <- dcast(tables$pretrends, dataset + definition + outcome ~ test,
  value.var = c("p_value", "p_holm"))
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>Four-term restrictions: CESD and ASIF</title>",
  "<style>body{max-width:1250px;margin:36px auto;padding:0 24px;font:16px/1.55 Arial;color:#243746}",
  "h1,h2{color:#1a4f8a}h2{margin-top:36px}table{border-collapse:collapse;font-size:14px;width:100%}",
  "th,td{padding:8px;border-bottom:1px solid #ddd;text-align:right}th:first-child,td:first-child{text-align:left}",
  ".scroll{overflow-x:auto}img{width:100%;height:auto}.note{background:#f3f5f7;padding:16px}a{color:#1a4f8a}</style>",
  "<h1>Four-term restricted comparison: CESD and ASIF</h1>",
  "<div class='note'>Keep SO2×S, SO2×B, COD×C and COD×B, each ×Post. Impose SO2×C = COD×S = 0.",
  " All S/C/B/N industries remain; this is not the earlier no-B four-term specification.",
  " These are imposed restrictions for comparison, not a replacement for the unrestricted model.</div>",
  "<p>Continuous signed city targets /10; post begins 2006. Fixed effects: city-year, industry-year,",
  " city-industry; city-clustered uncertainty. I1 uses 2005 intensity quartiles; I3 uses total-emissions",
  " quartiles. S/C/B/N mean SO2-high only/COD-high only/both-high/neither-high; N is not unregulated.</p>",
  "<h2>Samples and outcome scope</h2><p>CESD uses the latest original-base, pollutant-specific",
  " zero-to-missing recoding. Valid opposite-pollutant readings remain eligible; no extra pre/post",
  " outcome-support filter. Generation, prevalidated removal shares and facilities remain unchanged.</p>",
  "<p>ASIF uses the existing observed-industry/location-stayer sample. Value added covers 2001–2007;",
  " other outcomes 2001–2009. CESD and ASIF are different firm panels, not a matched common-firm sample.</p>",
  "<p>Every four-term fit uses identical actual rows to its six-term benchmark within dataset, outcome",
  " and definition. There are 34 new static and 14 new event-study fits. No target trimming, new trends",
  " or firm fixed effects were added. Coefficient changes are not estimates of contamination bias.</p>",
  html_table(tables$model_samples[dynamic == FALSE, .(dataset, definition, outcome, nobs, firms,
    cities, first_year, last_year)]),
  "<h2>Static restrictions: are omitted cross coefficients jointly zero?</h2>",
  "<p>Wald F tests use the unrestricted six-term covariance and actual city clusters. The two null",
  " restrictions are SO2×C = 0 and COD×S = 0. Holm families: 24 CESD tests and ten ASIF tests.</p>",
  html_table(tables$restriction[test == "Static_cross_zero", .(dataset, definition, outcome,
    f_statistic, df_num, df_denom, p_value, p_holm)]),
  "<h2>Four-term coefficient inference</h2><p>Holm correction is separate for 16 CESD primary",
  " emission slopes, 80 CESD secondary slopes, and 40 ASIF slopes. Corresponding six-term comparisons",
  " use their full 24/120/60-slope families. These exploratory families do not cover all historical",
  " specification searches. Non-rejection is not evidence that an omitted effect is exactly zero.</p>",
  html_table(significance), figure_links,
  "<h2>Pretrends and the stronger dynamic restriction</h2>",
  "<p>The restricted event study omits both cross paths in every non-reference year, not merely their",
  " average post-policy effects. This is stronger than the static restriction. Dynamic-cross Wald tests",
  " below test all omitted year-specific coefficients in the unrestricted event study.</p>",
  "<p>Four_all_16 tests all 16 retained-path leads in the restricted fit; Six_all_24 tests all 24 leads",
  " in the unrestricted fit; Six_retained_16 tests the same retained 16 leads within the unrestricted fit.",
  " Each test version has its own CESD-four / ASIF-ten Holm family. 2005 is the reference.</p>",
  "<p>A larger restricted-model pretrend p-value may reflect imposed zeros and a changed null,",
  " not improved identification. Do not select a model by which pretrend test fails to reject.</p>",
  html_table(pretrend_display),
  html_table(tables$restriction[test == "Dynamic_cross_zero", .(dataset, definition, outcome,
    df_num, p_value, p_holm)]), event_links,
  "<h2>Limits and saved outputs</h2><p>Original pretrend concerns, full-period stayer/survivor selection",
  " and deferred geography issues remain. CESD zeros can represent genuine abatement; treating them",
  " as missing selects on reported outcomes. General exhaust facilities are not SO2-specific.",
  " Retained removal shares use validation from original recorded readings. None of these fits",
  " establishes clean causal effects or validates the imposed cross-effect restrictions.</p><ul>",
  table_links, "</ul><ul>",
  "<li><a href='tables/static_coefficients.csv'>All static slopes, raw and Holm p-values</a></li>",
  "<li><a href='tables/retained_coefficient_comparison.csv'>Retained coefficient changes</a></li>",
  "<li><a href='tables/pretrends.csv'>All joint pretrend comparisons</a></li>",
  "<li><a href='tables/restriction.csv'>Static and dynamic cross-effect restriction tests</a></li>",
  "<li><a href='tables/coefficients.csv'>All static and event coefficients</a></li>",
  "<li><a href='tables/model_samples.csv'>Exact sample counts for every model</a></li>",
  "</ul></html>")
writeLines(report, file.path(root_dir, "overview.html"), useBytes = TRUE)
saveRDS(list(tables = tables, outcomes = outcomes, report = report,
  comparison = comparison, significance = significance,
  source_hashes = tools::md5sum(file.path(root_dir, c("CESD", "ASIF"), "results.rds")),
  report_code = tools::md5sum("scripts/R/27_four_term_report.R")),
  file.path(root_dir, "report_data.rds"))
