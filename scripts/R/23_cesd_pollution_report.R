# CESD pollution-behavior report companion; source from script 23.
# Author: project research workflow / Codex; date: 2026-10-22.
# Purpose: render cached estimates and audits without rerunning regressions.
# Inputs: results.rds and audit/audit.rds; outputs: HTML/TeX tables, PNG/PDF/RDS figures.

# 1. Load reproducible results -------------------------------------------------
bundle <- readRDS(file.path(out_dir, "results.rds"))
audit <- readRDS(file.path(out_dir, "audit", "audit.rds"))
stopifnot(identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))))
tables <- bundle$tables
coefficients <- copy(tables$coefficients)
static <- coefficients[dynamic == FALSE]
static[, family := fifelse(outcome %in% c("cod_tons", "so2_tons"),
  "Primary emissions: 24 coefficients", "Secondary outcomes: 120 coefficients")]
static[, p_holm := p.adjust(p_value, "holm"), by = family]
export_table("static_coefficients", static)
colors <- c(I1 = "#1a4f8a", I3 = "#c0392b")
group_labels <- c(so2_S = "SO2 target x S", so2_C = "SO2 target x C",
  so2_B = "SO2 target x B", cod_S = "COD target x S", cod_C = "COD target x C",
  cod_B = "COD target x B")

#' Use the project's journal-neutral figure style.
#' @param base_size Minimum presentation-readable font size.
#' @return ggplot theme.
theme_custom <- function(base_size = 14) {
  theme_minimal(base_size = base_size) + theme(
    plot.title = element_text(face = "bold", color = "#2c3e50"),
    axis.title = element_text(color = "#2c3e50"), axis.text = element_text(color = "#2c3e50"),
    legend.position = "bottom", legend.title = element_blank(),
    panel.grid.minor = element_blank(), strip.text = element_text(face = "bold"))
}

#' Save plot and underlying data for later paper/slide use.
#' @param plot ggplot object.
#' @param data Plotted data frame.
#' @param stem Filename stem.
#' @param width Figure width in inches.
#' @param height Figure height in inches.
#' @return NULL invisibly.
save_figure <- function(plot, data, stem, width = 12, height = 7) {
  saveRDS(list(plot = plot, data = data), file.path(out_dir, "figures", paste0(stem, ".rds")))
  for (extension in c("png", "pdf")) ggsave(file.path(out_dir, "figures",
    paste0(stem, ".", extension)), plot = plot, width = width, height = height,
    dpi = 180, bg = "transparent")
  invisible(NULL)
}

# 2. Descriptive trends and unrestricted target-response plots -----------------
report_panel <- as.data.table(readRDS(file.path(out_dir, "cesd_stayer_panel.rds")))
export_table("industry_metadata_consistency", report_panel[, .(rows = .N,
  sector_label_not_C = sum(ind_code != "C", na.rm = TRUE),
  sector_label_missing = sum(is.na(ind_code)),
  three_digit_prefix_mismatch = sum(cic3_code %/% 10 != cic2, na.rm = TRUE),
  four_digit_prefix_mismatch = sum(cic4_code %/% 100 != cic2, na.rm = TRUE)), by = year][order(year)])
balanced <- report_panel[observed_years == length(bundle$analysis_years)]
aggregate_removal <- rbindlist(lapply(c("cod", "so2"), function(pollutant_name) {
  balanced[, {
    emitted <- get(paste0(pollutant_name, "_emis"))
    removed <- get(paste0(pollutant_name, "_remov"))
    generated <- get(paste0(pollutant_name, "_gen"))
    valid <- is.finite(emitted) & is.finite(removed) & is.finite(generated) &
      abs(generated - emitted - removed) <= .01 * pmax(generated, emitted + removed, 1)
    list(complete_rows = sum(valid), total_emitted_tonnes = sum(emitted[valid]) / 1000,
      total_generated_tonnes = sum(generated[valid]) / 1000,
      aggregate_removal_share = sum(removed[valid]) / sum(generated[valid]))
  }, by = year][, pollutant := pollutant_name]
}))
export_table("balanced_aggregate_removal", aggregate_removal)
change_data <- tables$annual_descriptives[sample == "Balanced nine-year subset" &
  year %in% c(bundle$reference_year, max(bundle$analysis_years))]
changes <- merge(change_data[year == bundle$reference_year,
  .(variable, observed_2005 = observed, mean_2005 = mean, median_2005 = median)],
  change_data[year == max(bundle$analysis_years),
    .(variable, observed_2009 = observed, mean_2009 = mean, median_2009 = median)],
  by = "variable")
changes[, `:=`(mean_percent_change = 100 * (mean_2009 / mean_2005 - 1),
  mean_difference = mean_2009 - mean_2005)]
export_table("balanced_2005_2009_changes", changes)
diagnostic_panel <- report_panel[year == bundle$reference_year, .(cod_tons, so2_tons)]
rm(report_panel, balanced)
distribution <- melt(diagnostic_panel, measure.vars = c("cod_tons", "so2_tons"),
  variable.name = "pollutant", value.name = "emitted_tonnes")
distribution <- distribution[is.finite(emitted_tonnes)]
distribution[, transformed := log1p(emitted_tonnes)]
distribution[, pollutant := fifelse(pollutant == "cod_tons", "COD", "SO2")]
plot <- ggplot(distribution, aes(transformed, fill = pollutant)) +
  geom_histogram(bins = 45, show.legend = FALSE) + facet_wrap(~pollutant) +
  scale_fill_manual(values = c(COD = "#1a4f8a", SO2 = "#c0392b")) +
  labs(title = "Pre-policy reported emission distributions (2005)",
    x = "Log(1 + emitted tonnes); descriptive transformation only", y = "Firm observations",
    caption = "CESD retained manufacturing panel. Zero emissions retained; no winsorization.") +
  theme_custom()
save_figure(plot, distribution, "emission_distributions", height = 6)
joint <- diagnostic_panel[is.finite(cod_tons) & is.finite(so2_tons)]
joint[, `:=`(log1p_cod_tonnes = log1p(cod_tons), log1p_so2_tonnes = log1p(so2_tons))]
export_table("pollutant_correlation_2005", data.table(year = bundle$reference_year,
  complete_pairs = nrow(joint), spearman = cor(joint$cod_tons, joint$so2_tons,
    method = "spearman"), pearson_log1p_tonnes = cor(joint$log1p_cod_tonnes,
      joint$log1p_so2_tonnes)))
plot <- ggplot(joint, aes(log1p_cod_tonnes, log1p_so2_tonnes)) +
  geom_bin_2d(bins = 40) + scale_fill_gradient(low = "#d6e4f7", high = "#1a4f8a",
    transform = "log10", name = "Firm count") +
  guides(fill = guide_colourbar(barwidth = grid::unit(8, "cm"))) +
  labs(title = "COD and SO2 are jointly reported by many firms (2005)",
    x = "Log(1 + COD emitted tonnes)", y = "Log(1 + SO2 emitted tonnes)",
    caption = "CESD retained manufacturing panel; complete pairs including zeros. Descriptive bins.") +
  theme_custom() + theme(legend.title = element_text())
save_figure(plot, joint, "joint_pollution_distribution", height = 7)
rm(diagnostic_panel, distribution, joint)
trends <- copy(tables$annual_descriptives[variable %in% c("cod_tons", "so2_tons")])
trends[, index := 100 * mean / mean[year == bundle$reference_year], by = .(variable, sample)]
trends[, pollutant := fifelse(variable == "cod_tons", "COD emitted", "SO2 emitted")]
plot <- ggplot(trends, aes(year, index, color = sample)) +
  geom_vline(xintercept = 2005.5, linetype = "dashed", color = "#95a5a6") +
  geom_line(linewidth = .8) + geom_point(size = 2) +
  facet_wrap(~pollutant, scales = "free_y") +
  scale_color_manual(values = c("Available stayer panel" = "#1a4f8a",
    "Balanced nine-year subset" = "#c0392b")) +
  scale_x_continuous(breaks = 2001:2009) +
  labs(title = "Reported emissions within CESD manufacturing stayers",
    x = "Year", y = "Mean emissions index (tonnes; 2005 = 100)",
    caption = "CESD 2001-2009. Different sample compositions; descriptive, not target effects.") +
  theme_custom()
save_figure(plot, trends, "emission_trends", height = 6)

forest <- static[outcome %in% c("cod_tons", "so2_tons")]
forest[, path_label := factor(group_labels[term], levels = rev(unname(group_labels)))]
forest[, outcome_label := fifelse(outcome == "cod_tons", "COD emissions", "SO2 emissions")]
position <- position_dodge(width = .5)
plot <- ggplot(forest, aes(x = pct_change, y = path_label, color = definition)) +
  geom_vline(xintercept = 0, color = "#95a5a6") +
  geom_errorbar(aes(xmin = pct_low, xmax = pct_high), orientation = "y",
    width = .2, position = position) + geom_point(position = position, size = 2.2) +
  facet_wrap(~outcome_label, scales = "free_x") + scale_color_manual(values = colors) +
  labs(title = "Six-term joint model: reported emissions",
    x = "Relative conditional-mean change per 10 target units (%)", y = NULL,
    caption = "PPML; city-clustered pointwise 95% intervals. Relative to N. Exploratory associations.") +
  theme_custom()
save_figure(plot, forest, "joint_emission_coefficients")

for (selected_outcome in c("cod_tons", "so2_tons")) {
  event <- copy(coefficients[dynamic == TRUE & outcome == selected_outcome])
  event[, path := sub("_y[0-9]+$", "", term)]
  references <- unique(event[, .(definition, path)])
  references[, `:=`(year = bundle$reference_year, estimate = 0, conf_low = 0,
    conf_high = 0, normalization = TRUE)]
  event[, normalization := FALSE]
  event <- rbindlist(list(event, references), fill = TRUE)
  event[, path_label := factor(group_labels[path], levels = unname(group_labels))]
  plot <- ggplot(event, aes(year, estimate, color = definition, group = definition)) +
    geom_hline(yintercept = 0, color = "#95a5a6") +
    geom_vline(xintercept = 2005.5, linetype = "dashed", color = "#95a5a6") +
    geom_line(linewidth = .5) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = .15,
      position = position_dodge(width = .2)) +
    geom_point(position = position_dodge(width = .2), size = 1.5) +
    facet_wrap(~path_label, ncol = 3, scales = "free_y") +
    scale_color_manual(values = colors) + scale_x_continuous(breaks = c(2001, 2003, 2005, 2007, 2009)) +
    labs(title = paste(if (selected_outcome == "cod_tons") "COD" else "SO2",
      "emissions: six jointly estimated dynamic paths"), x = "Year (2005 normalized to zero)",
      y = "Log conditional-mean contrast per 10 target units",
      caption = "PPML; city-clustered pointwise 95% intervals. All paths relative to N.") +
    theme_custom()
  save_figure(plot, event, paste0(selected_outcome, "_event"), width = 13, height = 8)
}

# 3. Tables --------------------------------------------------------------------
for (selected_outcome in bundle$outcomes$outcome) {
  ids <- paste(bundle$definitions, selected_outcome, "static", sep = "_")
  selected <- setNames(bundle$model_summaries[ids], bundle$definitions)
  for (extension in c("html", "tex")) modelsummary(selected, coef_map = group_labels,
    estimate = "{estimate}", statistic = "({std.error})", fmt = 4, stars = FALSE,
    gof_map = data.frame(raw = "nobs", clean = "Observations", fmt = "%.0f"),
    title = bundle$outcomes$label[match(selected_outcome, bundle$outcomes$outcome)],
    notes = c("Continuous targets /10 x Post x industry group; N reference; city-clustered SE.",
      "City-year, industry-year and city-industry fixed effects. No trimming or winsorization.",
      "PPML entries are log-mean coefficients, not percentage changes. OLS shares are fractions.",
      "Exploratory associations; consult primary pretrend tests and measurement limitations."),
    output = file.path(out_dir, "tables", paste0(selected_outcome, ".", extension)))
}

#' Escape text safely for a self-contained HTML report.
#' @param x Character vector.
#' @return Escaped character vector.
escape_html <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

#' Render a compact table without rounding integer audit counts.
#' @param x Data frame or data.table.
#' @return HTML string.
render_table <- function(x) {
  x <- as.data.frame(x)
  for (name in names(x)) if (is.numeric(x[[name]])) {
    if (is.integer(x[[name]]) || name %in% c("rows", "firms", "cities", "nobs", "year",
      "observed", "zero", "missing", "negative", "first_year", "last_year",
      "eligible_rows", "fe_removed_rows", "restrictions", "df_denom")) {
      x[[name]] <- format(x[[name]], scientific = FALSE, digits = 15, trim = TRUE)
    } else x[[name]] <- format(signif(x[[name]], 4), trim = TRUE)
  }
  rows <- apply(x, 1, function(row) paste0("<tr>",
    paste0("<td>", escape_html(row), "</td>", collapse = ""), "</tr>"))
  paste0("<div class='scroll'><table><thead><tr>",
    paste0("<th>", escape_html(names(x)), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
}

primary <- static[outcome %in% c("cod_tons", "so2_tons"),
  .(definition, outcome, term, pct_change, pct_low, pct_high, p_value, p_holm)]
emission_changes <- changes[variable %in% c("cod_tons", "so2_tons"),
  .(pollutant = fifelse(variable == "cod_tons", "COD", "SO2"),
    mean_tonnes_2005 = mean_2005, mean_tonnes_2009 = mean_2009,
    percent_change = mean_percent_change)]
secondary_links <- paste0("<li><a href='tables/", bundle$outcomes$outcome, ".html'>",
  escape_html(bundle$outcomes$label), "</a></li>", collapse = "")
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>CESD: COD and SO2 pollution behavior</title><style>",
  "body{font:16px/1.55 system-ui;max-width:1200px;margin:40px auto;padding:0 22px;color:#243444}",
  "h1,h2{color:#1a4f8a}table{border-collapse:collapse;font-size:14px}img{width:100%;height:auto}",
  "td,th{padding:8px;border-bottom:1px solid #ddd;text-align:left}.scroll{overflow:auto}",
  "aside{border-left:4px solid #c0392b;background:#faf6f4;padding:15px}",
  "details{margin:20px 0}summary{cursor:pointer;font-weight:600}a{color:#1a4f8a}</style><body>",
  "<h1>CESD: COD and SO2 pollution behavior</h1><p>22 October 2026 | First exploratory pass</p>",
  "<aside>These are reported emissions among observed CESD manufacturing stayers, not",
  "national emission totals or validated causal policy effects. Both city targets enter jointly.",
  "Reporting coverage, post-policy stayer selection and the pretrend diagnostics limit interpretation.</aside>",
  "<h2>What this first pass shows</h2>",
  "<p>In the balanced nine-year subset, mean reported emissions decline between 2005 and 2009:",
  "this is a within-fixed-membership descriptive comparison, not an estimated policy effect.</p>",
  render_table(emission_changes),
  paste0("<p>Across all 24 primary target-by-group emission coefficients, ",
    sum(primary$p_value < .05), " is significant at an unadjusted 5% level and ",
    sum(primary$p_holm < .05), " survive Holm adjustment. This is not evidence that all true",
    " effects are zero. ", sum(tables$primary_pretrends$p_holm < .05),
    " of four primary pretrend tests reject after Holm adjustment.</p>"),
  "<h2>Data and measurement</h2><p>The raw CESD file spans 2001-2010; regressions use 2001-2009",
  "to match the current project window. COD/SO2 emitted, generated and removed are labeled kilograms.",
  "Level models convert kilograms to tonnes. Output is current-price 10,000 yuan; intensity is",
  "kg per 10,000 yuan and does not remove firm-specific price changes.</p>",
  "<p>COD/SO2 generation equals emissions plus removal for all complete nonnegative raw records",
  "within 1 kg. This accounting identity does not establish independently measured generation",
  "or validate reporting accuracy. Removal shares require positive generation and consistent components.</p>",
  "<p>Desulfurization-facility count and capacity are missing in every year after 2003:",
  "no policy regression is possible for those variables. General exhaust-treatment facilities",
  "are reported separately and are NOT a desulfurization proxy. COD removal from new facilities",
  "is completely missing in 2009 and is audited but not included in the main models.</p>",
  "<details><summary>Early industry-code versus text-label discrepancy</summary>",
  render_table(tables$industry_metadata_consistency),
  "<p>The sample and stayer definition use numeric industry codes. Their two-, three- and",
  "four-digit prefixes agree in retained rows, but 391 observations in 2001-2002 have a",
  "nonmanufacturing legacy sector text label. The CESD preprocessing provenance is not available",
  "here, so this pass does not decide whether the numeric codes were harmonized or the labels",
  "are stale. No text-based reclassification is imposed; industry assignment remains provisional.</p></details>",
  "<h2>Sample construction</h2>", render_table(tables$sample_flow),
  "<p>Firm identifiers are CESD-specific; no unverified linkage to ASIF is made. Whole histories",
  "are excluded for observed changes in two-digit industry or harmonized prefecture, or any",
  "unresolved assignment, before target/outcome filters. Firms must be observed on both sides of 2006.",
  "This does not impose ASIF's inherited survivor/balanced-panel rules. Historical geography uses",
  "the existing project map including the verified Liuzhou split; broader boundary work remains deferred.</p>",
  "<details><summary>Raw annual coverage: note the 2007 expansion</summary>",
  render_table(tables$raw_annual_coverage), "</details>",
  "<h2>Observed pollution behavior over time</h2>",
  "<img src='figures/emission_trends.png' alt='Mean reported emission indices for two CESD samples'>",
  "<p>The balanced comparison fixes firm membership across nine years, not the set of nonmissing",
  "measurements. It is descriptive only and may select survivors. Missing values are never filled with zero.</p>",
  "<details><summary>Balanced-panel changes from 2005 to 2009</summary>",
  render_table(changes),
  "<p>Emission/generation units are tonnes; intensity is kg per current-price 10,000 yuan.",
  "Shares and facility indicators are fractions: multiply mean_difference by 100 for percentage points.",
  "Arithmetic intensity means are strongly affected by extreme ratios; compare medians and",
  "positive-log results, not just means. Outcome denominators can change despite fixed firm membership.</p>",
  render_table(aggregate_removal[year %in% c(2005, 2009)]),
  "<p>Aggregate removal share = total removed / total generated, not the average firm's share.",
  "Accounting-consistent observations only. These quantities do not establish a causal mechanism.</p></details>",
  "<details><summary>Annual retained panel counts</summary>",
  render_table(tables$annual_panel_support), "</details>",
  "<details><summary>Pre-policy pollution within each industry group</summary>",
  render_table(tables$group_baseline_behavior),
  "<p>S/C/B/N are high-exposure classifications, not zero-emission categories.</p></details>",
  "<details><summary>Pre-policy emission distributions and joint reporting</summary>",
  "<img src='figures/emission_distributions.png' alt='COD and SO2 emission distributions in 2005'>",
  "<img src='figures/joint_pollution_distribution.png' alt='Joint COD and SO2 reporting in 2005'>",
  render_table(tables$pollutant_correlation_2005), "</details>",
  "<h2>Joint target associations with emissions</h2><p>Conditional mean = exp(city-year FE +",
  "industry-year FE + city-industry FE + Post x [SO2/10 x S,C,B + COD/10 x S,C,B]).",
  "I1 uses 2005 intensity quartiles; I3 uses 2005 total-emission quartiles. Targets retain signed",
  "raw values. There is no target trimming, outcome winsorization, firm FE, or added trend.</p>",
  "<p>PPML retains nonnegative emissions including zero, subject to removed all-zero/singleton FE",
  "cells. The chart reports 100 x (exp(beta)-1): changes in relative conditional means versus N,",
  "not total city effects. City-clustered intervals are pointwise. Raw and Holm-adjusted p-values",
  "are both shown; the primary adjustment covers all 24 emission coefficients.</p>",
  "<img src='figures/joint_emission_coefficients.png' alt='All six target paths for COD and SO2 emissions'>",
  render_table(primary),
  "<h2>Pre-policy diagnostics for the primary emission models</h2>",
  "<p>All six paths are allowed to vary by year, with 2005 omitted. The joint Wald F test",
  "covers all 24 pre-policy coefficients (2001-2004), using G-1 denominator degrees of freedom.",
  "Holm adjustment covers the four primary tests. These PPML diagnostics concern multiplicative",
  "conditional-mean trends, not the same additive-trend restriction as the earlier ASIF OLS models.</p>",
  render_table(tables$primary_pretrends),
  "<img src='figures/cod_tons_event.png' alt='COD emissions joint event study'>",
  "<img src='figures/so2_tons_event.png' alt='SO2 emissions joint event study'>",
  "<p>Non-rejection is not proof of parallel trends. Dynamic PPML can remove different all-zero",
  "fixed-effect observations; actual static/dynamic sample equality is explicitly recorded above.</p>",
  "<h2>Generation, intensity and treatment margins</h2><p>The complete set of secondary",
  "results are linked below. Positive-emission logs/intensities exclude zeros, so they cannot",
  "capture the zero-emission margin. Removal-share regressions exclude undefined shares.",
  "Facility outcomes measure reported presence, not investment spending or installation timing.</p>",
  "<p>Secondary models are exploratory and do not receive separate event studies in this pass.",
  "Their 120 coefficients have a separate Holm adjustment in the full CSV; displayed intervals use unadjusted inference.</p>",
  paste0("<ul>", secondary_links, "</ul>"),
  "<details><summary>Every model's actual sample and support</summary>",
  render_table(tables$model_samples), "</details>",
  "<details><summary>Recorded estimation warnings</summary>",
  if (nrow(tables$model_warnings)) render_table(tables$model_warnings) else
    "<p>No model warnings were recorded.</p>", "</details>",
  "<h2>Reproducible outputs</h2><p><a href='tables/static_coefficients.csv'>All static coefficients",
  "and multiplicity adjustments</a> | <a href='tables/coefficients.csv'>Static and event coefficients</a> |",
  "<a href='tables/annual_descriptives.csv'>Annual descriptive statistics</a> |",
  "<a href='audit/variable_dictionary.csv'>Original CESD variable dictionary</a> |",
  "<a href='audit/annual_measurements.csv'>Raw annual missingness and extremes</a> |",
  "<a href='tables/unresolved_geography.csv'>Unresolved geography counts</a> |",
  "<a href='tables/unmatched_targets.csv'>Unmatched-target counts</a>.</p></body></html>")
writeLines(report, file.path(out_dir, "overview.html"), useBytes = TRUE)
bundle$tables <- tables
saveRDS(bundle, file.path(out_dir, "results.rds"))
message("CESD pollution results and diagnostics exported to ", out_dir)
