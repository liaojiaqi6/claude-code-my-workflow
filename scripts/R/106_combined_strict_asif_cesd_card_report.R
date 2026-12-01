# ============================================================
# Combined strict-ASIF, CESD, and CARD-linked exit report
# Author: Jiaqi Liao / project research workflow
# Purpose: Consolidate verified I1 results without refitting models.
# Inputs: Sealed strict-ASIF and ladder/event/window releases.
# Outputs: Transactional HTML, figures, CSV/RDS tables, manifest.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(42)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(ggplot2)
  library(scales)
})

strict_report_root <-
  "output/i1_latest_20261110/asif_strict_2004_output/report"
extension_report_root <-
  "output/i1_latest_20261110/ladder_events_windows/report"
base_result_root <- "output/i1_latest_20261110/results"
output_root <-
  "output/i1_latest_20261110/combined_strict_asif_cesd_card"
work_root <- file.path(output_root, ".report_work")
final_root <- file.path(output_root, "report")

if (dir.exists(final_root)) stop("Final combined report already exists.")
if (dir.exists(work_root)) stop("Combined report work directory already exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

# 1. Verify and load sealed inputs ---------------------------------------

source_manifest_paths <- c(
  strict = file.path(strict_report_root, "manifest.rds"),
  extension = file.path(extension_report_root, "manifest.rds"),
  base = file.path(base_result_root, "manifest.rds")
)
expected_manifest_md5 <- c(
  strict = "383a7b5c86aca44666140381d0d1fcac",
  extension = "e8451decfa4167b9746d3fe895e3c57d",
  base = "76951118d3a85efa4f6fcaca285fddac"
)
observed_manifest_md5 <- unname(tools::md5sum(source_manifest_paths))
stopifnot(identical(observed_manifest_md5, unname(expected_manifest_md5)))
source_manifests <- lapply(source_manifest_paths, readRDS)
stopifnot(all(vapply(
  source_manifests, function(manifest) identical(manifest$status, "complete"),
  logical(1)
)))

verify_report_artifact <- function(root, relative_path) {
  manifest <- readRDS(file.path(root, "manifest.rds"))
  manifest_key <- gsub("\\\\", "/", relative_path)
  expected <- unname(manifest$artifact_md5[[manifest_key]])
  if (is.null(expected) || length(expected) != 1L || is.na(expected)) {
    stop("Artifact is absent from source manifest: ", relative_path)
  }
  actual <- unname(tools::md5sum(file.path(root, relative_path)))
  if (!identical(actual, expected)) {
    stop("Source artifact hash mismatch: ", relative_path)
  }
  invisible(TRUE)
}

strict_table_names <- c(
  "sample_flow", "formula_2004_diagnostic", "winsorization_diagnostics",
  "static_ladder", "event_coefficients", "pretrend_tests",
  "key_static_holm10", "sample_contracts"
)
extension_table_names <- c(
  "static_ladder", "joint_event_coefficients", "four_pretrend_tests",
  "sample_contracts", "exit_window_coefficients", "exit_window_counts",
  "exit_window_pretrends"
)
for (name in strict_table_names) {
  verify_report_artifact(
    strict_report_root, file.path("tables", paste0(name, ".rds"))
  )
}
for (name in extension_table_names) {
  verify_report_artifact(
    extension_report_root, file.path("tables", paste0(name, ".rds"))
  )
}

base_manifest <- source_manifests$base
base_tests_path <- file.path(base_result_root, "tables", "tests.rds")
stopifnot(
  identical(
    unname(tools::md5sum(base_tests_path)),
    unname(base_manifest$table_md5[["tests.rds"]])
  )
)

read_report_table <- function(root, name) {
  as.data.table(readRDS(file.path(root, "tables", paste0(name, ".rds"))))
}

sample_flow <- read_report_table(strict_report_root, "sample_flow")
formula_2004 <- read_report_table(
  strict_report_root, "formula_2004_diagnostic"
)
winsorization <- read_report_table(
  strict_report_root, "winsorization_diagnostics"
)
asif_ladder_source <- read_report_table(strict_report_root, "static_ladder")
asif_events <- read_report_table(strict_report_root, "event_coefficients")
asif_pretrends <- read_report_table(strict_report_root, "pretrend_tests")
asif_key_static <- read_report_table(
  strict_report_root, "key_static_holm10"
)
asif_contracts <- read_report_table(strict_report_root, "sample_contracts")

extension_ladder <- read_report_table(extension_report_root, "static_ladder")
extension_events <- read_report_table(
  extension_report_root, "joint_event_coefficients"
)
four_pretrends <- read_report_table(
  extension_report_root, "four_pretrend_tests"
)
extension_contracts <- read_report_table(
  extension_report_root, "sample_contracts"
)
card_coefficients <- read_report_table(
  extension_report_root, "exit_window_coefficients"
)
card_counts <- read_report_table(extension_report_root, "exit_window_counts")
card_pretrends <- read_report_table(
  extension_report_root, "exit_window_pretrends"
)
base_tests <- as.data.table(readRDS(base_tests_path))

source_input_paths <- c(
  strict_manifest = file.path(strict_report_root, "manifest.rds"),
  extension_manifest = file.path(extension_report_root, "manifest.rds"),
  base_manifest = file.path(base_result_root, "manifest.rds"),
  base_tests = base_tests_path,
  unlist(lapply(strict_table_names, function(name) {
    file.path(strict_report_root, "tables", paste0(name, ".rds"))
  }), use.names = FALSE),
  unlist(lapply(extension_table_names, function(name) {
    file.path(extension_report_root, "tables", paste0(name, ".rds"))
  }), use.names = FALSE)
)
source_input_md5 <- tools::md5sum(source_input_paths)

# 2. Presentation dictionaries and helpers ------------------------------

outcome_labels <- c(
  ln_employment = "Employment (log)",
  ln_real_output = "Real output (log)",
  ln_real_sales = "Real sales (log)",
  asinh_real_profit = "Real profit (asinh)",
  asinh_real_va = "Real value added (asinh)",
  ln_real_fixed_capital = "Real fixed capital (log)",
  asinh_real_investment = "Real investment (asinh)",
  investment_rate_change_w005 = "Investment-rate change (winsorized)",
  investment_rate_change_raw = "Investment-rate change (raw)",
  ln_cod = "COD emissions (log)",
  ln_so2 = "SO2 emissions (log)",
  ln_cod_intensity = "COD intensity (log)",
  ln_so2_intensity = "SO2 intensity (log)",
  asinh_cod_generation = "COD generation (asinh)",
  asinh_so2_generation = "SO2 generation (asinh)",
  cod_removal_share = "COD removal share",
  so2_removal_share = "SO2 removal share",
  ww_facility = "Wastewater facility",
  exhaust_facility = "Exhaust-gas facility",
  cod_tons = "COD emissions (PPML)",
  so2_tons = "SO2 emissions (PPML)"
)
path_labels <- c(
  so2_S = "SO2*S", so2_C = "SO2*C", so2_B = "SO2*B",
  cod_S = "COD*S", cod_C = "COD*C", cod_B = "COD*B"
)
stage_labels <- c(
  broad = "1 Broad comparison",
  drop_other = "2 Remove other-only",
  exclusive = "3 Remove both-high",
  Six = "4 Full six-term",
  Four = "4 Restricted four-term"
)
stage_colors <- c(
  "1 Broad comparison" = "#8795a1",
  "2 Remove other-only" = "#d17b0f",
  "3 Remove both-high" = "#20866b",
  "4 Full six-term" = "#2468a2",
  "4 Restricted four-term" = "#b5483a"
)
model_labels <- c(
  Six = "Full six-term",
  Four = "Restricted four-term"
)
model_colors <- c(
  "Full six-term" = "#2468a2",
  "Restricted four-term" = "#b5483a"
)
component_labels <- c(
  admin = "Administrative exit: 注销 or 吊销",
  cancel = "注销",
  revoke = "吊销"
)
component_plot_labels <- c(
  admin = "Administrative exit: cancellation or revocation",
  cancel = "Cancellation",
  revoke = "Revocation"
)

label_outcome <- function(value) {
  labelled <- unname(outcome_labels[value])
  labelled[is.na(labelled)] <- value[is.na(labelled)]
  labelled
}

fmt_number <- function(value, digits = 4L) {
  ifelse(
    is.na(value), "",
    formatC(value, digits = digits, format = "f", big.mark = ",")
  )
}

fmt_p <- function(value) {
  ifelse(
    is.na(value), "",
    ifelse(value < 0.001, "<0.001", formatC(value, 3L, format = "f"))
  )
}

html_escape <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  value <- gsub(">", "&gt;", value, fixed = TRUE)
  gsub('"', "&quot;", value, fixed = TRUE)
}

html_table <- function(data, columns, headers) {
  body <- apply(data[, ..columns], 1L, function(row) {
    paste0("<tr>", paste0("<td>", html_escape(row), "</td>", collapse = ""),
      "</tr>")
  })
  paste0(
    '<div class="table-wrap"><table><thead><tr>',
    paste0("<th>", html_escape(headers), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste0(body, collapse = "\n"),
    "</tbody></table></div>"
  )
}

theme_project <- function(base_size = 10) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", color = "#263746"),
      plot.subtitle = element_text(color = "#52616b"),
      axis.title = element_text(color = "#263746"),
      axis.text = element_text(color = "#52616b"),
      legend.position = "bottom",
      legend.title = element_blank(),
      strip.text = element_text(face = "bold"),
      panel.grid.minor = element_blank()
    )
}

save_figure <- function(figure, stem, width, height) {
  paths <- file.path(work_root, "figures", paste0(stem, c(".png", ".pdf")))
  ggsave(paths[1L], figure, width = width, height = height, dpi = 180,
    bg = "white")
  ggsave(paths[2L], figure, width = width, height = height, bg = "white")
  paths
}

# 3. Standardize ladder tables and ordering -----------------------------

prepare_ladder <- function(value) {
  value <- copy(value)
  value[, stage_key := fifelse(
    model_type == "Ladder", as.character(ladder_stage),
    as.character(path_model)
  )]
  value[, stage_label := unname(stage_labels[stage_key])]
  value[, compact_path := fcase(
    stage_key %chin% c("broad", "drop_other") & pollutant == "SO2",
    "SO2*(S+B)",
    stage_key %chin% c("broad", "drop_other") & pollutant == "COD",
    "COD*(C+B)",
    stage_key == "exclusive" & pollutant == "SO2", "SO2*S",
    stage_key == "exclusive" & pollutant == "COD", "COD*C",
    default = unname(path_labels[path])
  )]
  value[, stage_order := match(
    stage_key, c("broad", "drop_other", "exclusive", "Six", "Four")
  )]
  value[, path_order := fcase(
    model_type == "Ladder", 1L,
    path %chin% c("so2_S", "cod_C"), 1L,
    path %chin% c("so2_B", "cod_B"), 2L,
    path %chin% c("so2_C", "cod_S"), 3L,
    default = 9L
  )]
  value[, `:=`(
    display_order = stage_order * 10L + path_order,
    display_label = paste(stage_label, compact_path, sep = ": "),
    outcome_label = label_outcome(outcome)
  )]
  value
}

asif_ladder_source[, `:=`(
  dataset = "ASIF", sample = "strict", estimator = "OLS"
)]
asif_ladder <- prepare_ladder(asif_ladder_source)
cesd_ladder_all <- prepare_ladder(extension_ladder[dataset == "CESD"])
cesd_ladder_main <- cesd_ladder_all[sample == "base" & estimator == "OLS"]

assert_ladder <- function(value, expected_outcomes) {
  coverage <- value[, .(
    rows = .N,
    stages = uniqueN(stage_key),
    display_labels = uniqueN(display_label)
  ), by = .(pollutant, outcome)]
  stopifnot(
    nrow(coverage) == expected_outcomes * 2L,
    all(coverage$rows == 8L),
    all(coverage$stages == 5L),
    all(coverage$display_labels == 8L)
  )
}
assert_ladder(asif_ladder, 9L)
assert_ladder(cesd_ladder_main, 10L)
stopifnot(
  nrow(asif_ladder) == 144L,
  nrow(cesd_ladder_main) == 160L,
  nrow(cesd_ladder_all) == 256L,
  !any(grepl("target.*only", c(
    asif_ladder$compact_path, cesd_ladder_all$compact_path
  ), ignore.case = TRUE))
)

make_ladder_plot <- function(value, dataset_name, pollutant_name) {
  plot_value <- copy(value[pollutant == pollutant_name])
  top_to_bottom <- unique(
    plot_value[order(display_order), as.character(display_label)]
  )
  plot_value[, display_label := factor(
    display_label, levels = rev(top_to_bottom)
  )]
  ggplot(plot_value, aes(estimate, display_label, color = stage_label)) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "#8795a1") +
    geom_errorbar(
      aes(xmin = conf_low, xmax = conf_high), orientation = "y",
      width = 0, linewidth = 0.42
    ) +
    geom_point(size = 1.5) +
    facet_wrap(~outcome_label, scales = "free_x", ncol = 2) +
    scale_color_manual(values = stage_colors, breaks = names(stage_colors)) +
    labs(
      title = paste(dataset_name, pollutant_name, "industry ladder"),
      subtitle = paste(
        "Ordered 1 broad through 4 restricted;",
        "coefficients per 10pp higher city target"
      ),
      x = "Coefficient with city-clustered 95% CI",
      y = NULL,
      caption = paste(
        "Stages 1–3 change industry populations; stage 4 separates paths.",
        "Coefficient shifts are not bias estimates."
      )
    ) +
    theme_project(9)
}

# 4. Standardize event studies and diagnostics --------------------------

prepare_events <- function(value, dataset_name, sample_name) {
  value <- copy(value)
  value[, `:=`(
    dataset = dataset_name,
    sample = sample_name,
    estimator = "OLS",
    outcome_label = label_outcome(outcome),
    compact_path = unname(path_labels[path]),
    model_label = unname(model_labels[path_model])
  )]
  value
}

asif_event_data <- prepare_events(asif_events, "ASIF", "strict")
cesd_event_data <- copy(extension_events[
  dataset == "CESD" & sample == "base" & estimator == "OLS"
])
cesd_event_data[, `:=`(
  outcome_label = label_outcome(outcome),
  compact_path = unname(path_labels[path]),
  model_label = unname(model_labels[path_model])
)]
stopifnot(
  uniqueN(asif_event_data$outcome) == 9L,
  uniqueN(cesd_event_data$outcome) == 10L,
  all(c("Six", "Four") %chin% asif_event_data$path_model),
  all(c("Six", "Four") %chin% cesd_event_data$path_model),
  nrow(asif_event_data) == 610L,
  nrow(cesd_event_data) == 800L,
  !anyDuplicated(asif_event_data[, .(outcome, path_model, path, year)]),
  !anyDuplicated(cesd_event_data[, .(outcome, path_model, path, year)]),
  !any(asif_event_data$year == 2005L),
  !any(cesd_event_data$year == 2005L),
  uniqueN(asif_event_data[, .(outcome, path_model, path)]) == 90L,
  uniqueN(cesd_event_data[, .(outcome, path_model, path)]) == 100L
)

event_path_order <- c(
  "SO2*S", "SO2*B", "SO2*C", "COD*C", "COD*B", "COD*S"
)

make_event_plot <- function(value, title) {
  plot_value <- copy(value)
  stopifnot(
    uniqueN(plot_value$outcome) == 1L,
    uniqueN(plot_value[, .(path_model, path)]) == 10L,
    !anyDuplicated(plot_value[, .(path_model, path, year)]),
    !any(plot_value$year == 2005L)
  )
  reference <- unique(plot_value[, .(
    dataset, sample, outcome, estimator, path_model, path, pollutant, group,
    outcome_label, compact_path, model_label
  )])
  reference[, `:=`(
    year = 2005L, estimate = 0, std_error = NA_real_,
    conf_low = 0, conf_high = 0, p_value = NA_real_, p_holm = NA_real_
  )]
  common_columns <- intersect(names(plot_value), names(reference))
  plot_value <- rbindlist(list(
    plot_value[, ..common_columns], reference[, ..common_columns]
  ), fill = TRUE)
  plot_value[, compact_path := factor(compact_path, levels = event_path_order)]
  plot_value[, model_label := factor(
    model_label, levels = c("Full six-term", "Restricted four-term")
  )]
  setorder(plot_value, compact_path, model_label, year)
  ggplot(
    plot_value,
    aes(year, estimate, color = model_label, fill = model_label,
      group = model_label)
  ) +
    geom_hline(yintercept = 0, color = "#8795a1") +
    geom_vline(xintercept = 2005, linetype = "dashed", color = "#8795a1") +
    geom_ribbon(aes(ymin = conf_low, ymax = conf_high), alpha = 0.12,
      color = NA) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.35) +
    facet_wrap(~compact_path, scales = "free_y", ncol = 3, drop = TRUE) +
    scale_color_manual(values = model_colors, drop = FALSE) +
    scale_fill_manual(values = model_colors, drop = FALSE) +
    scale_x_continuous(breaks = sort(unique(plot_value$year))) +
    labs(
      title = title,
      subtitle = paste(
        "Full six-term and restricted four-term models;",
        "omitted 2005 normalized to zero"
      ),
      x = "Year",
      y = "Coefficient per 10pp target",
      caption = paste(
        "Shaded bands are city-clustered 95% confidence intervals.",
        "Restricted four-term omits SO2*C and COD*S."
      )
    ) +
    theme_project(9) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1))
}

asif_pretrend_main <- copy(asif_pretrends[test == "pre_all"])
asif_pretrend_main[, `:=`(
  outcome_label = label_outcome(outcome),
  model_label = unname(model_labels[path_model]),
  holm_result = fifelse(p_holm >= 0.05, "Pass", "Reject")
)]
cesd_six_pretrends <- base_tests[
  dataset == "CESD" & sample == "base" & estimator == "OLS" &
    dynamic & path_model == "Six" & test == "pre_all"
]
cesd_four_pretrends <- four_pretrends[
  dataset == "CESD" & sample == "base" & estimator == "OLS" &
    path_model == "Four" & test == "pre_all"
]
cesd_pretrend_main <- rbindlist(
  list(cesd_six_pretrends, cesd_four_pretrends), fill = TRUE
)
cesd_pretrend_main[, `:=`(
  outcome_label = label_outcome(outcome),
  model_label = unname(model_labels[path_model]),
  holm_result = fifelse(p_holm >= 0.05, "Pass", "Reject")
)]
stopifnot(
  nrow(asif_pretrend_main) == 18L,
  nrow(cesd_pretrend_main) == 20L,
  uniqueN(asif_pretrend_main$outcome) == 9L,
  uniqueN(cesd_pretrend_main$outcome) == 10L,
  nrow(asif_key_static) == 2L,
  all(asif_key_static$p_holm < 0.10),
  setequal(
    asif_key_static$outcome,
    c("ln_real_fixed_capital", "asinh_real_investment")
  ),
  all(asif_key_static$path == "cod_S"),
  asif_pretrend_main[
    path_model == "Six" & outcome %chin% asif_key_static$outcome,
    all(p_holm < 0.05)
  ],
  asif_pretrend_main[path_model == "Six", sum(p_holm < 0.05)] == 8L,
  asif_pretrend_main[path_model == "Four", sum(p_holm < 0.05)] == 6L,
  cesd_pretrend_main[path_model == "Six", sum(p_holm < 0.05)] == 8L,
  cesd_pretrend_main[path_model == "Four", sum(p_holm < 0.05)] == 5L
)

# 5. Figures -------------------------------------------------------------

figure_files <- character()
for (pollutant_name in c("SO2", "COD")) {
  figure_files <- c(
    figure_files,
    save_figure(
      make_ladder_plot(asif_ladder, "Strict ASIF", pollutant_name),
      paste0("ladder_asif_", tolower(pollutant_name)), 13, 15
    ),
    save_figure(
      make_ladder_plot(cesd_ladder_main, "CESD", pollutant_name),
      paste0("ladder_cesd_", tolower(pollutant_name)), 13, 15.5
    )
  )
}

event_links <- list()
event_sources <- list(ASIF = asif_event_data, CESD = cesd_event_data)
for (dataset_name in names(event_sources)) {
  source <- event_sources[[dataset_name]]
  for (outcome_name in unique(source$outcome)) {
    value <- source[outcome == outcome_name]
    stem <- paste0("event_", tolower(dataset_name), "_", outcome_name)
    figure <- make_event_plot(
      value,
      paste(dataset_name, label_outcome(outcome_name), "event study")
    )
    figure_files <- c(figure_files, save_figure(figure, stem, 12, 7.5))
    event_links[[stem]] <- data.table(
      dataset = dataset_name,
      outcome = outcome_name,
      outcome_label = label_outcome(outcome_name),
      stem = stem
    )
  }
}
event_figure_index <- rbindlist(event_links)
stopifnot(
  event_figure_index[dataset == "ASIF", .N] == 9L,
  event_figure_index[dataset == "CESD", .N] == 10L
)

card_coefficient_coverage <- card_coefficients[, .N,
  by = .(component, window, path_model)
]
stopifnot(
  nrow(card_coefficients) == 150L,
  nrow(card_counts) == 15L,
  nrow(card_pretrends) == 30L,
  setequal(card_coefficients$component, c("admin", "cancel", "revoke")),
  setequal(card_coefficients$window, 1:5),
  setequal(card_coefficients$path_model, c("Six", "Four")),
  !anyDuplicated(card_coefficients[, .(
    component, window, path_model, path
  )]),
  !anyDuplicated(card_counts[, .(component, window)]),
  !anyDuplicated(card_pretrends[, .(component, window, path_model)]),
  card_coefficient_coverage[path_model == "Six", all(N == 6L)],
  card_coefficient_coverage[path_model == "Four", all(N == 4L)],
  all(card_counts[, uniqueN(transitions) == 1L, by = component]$V1),
  all(card_counts[, uniqueN(firms) == 1L, by = component]$V1),
  all(card_counts[, uniqueN(cities) == 1L, by = component]$V1),
  all(card_counts[order(window), all(diff(events) >= 0), by = component]$V1)
)

card_coefficients[, `:=`(
  compact_path = unname(path_labels[path]),
  model_label = unname(model_labels[path_model]),
  component_label = unname(component_labels[component]),
  component_plot_label = unname(component_plot_labels[component])
)]
card_counts[, `:=`(
  component_label = unname(component_labels[component]),
  component_plot_label = unname(component_plot_labels[component])
)]
card_pretrends[, `:=`(
  model_label = unname(model_labels[path_model]),
  component_label = unname(component_labels[component]),
  component_plot_label = unname(component_plot_labels[component])
)]

for (component_name in c("admin", "cancel", "revoke")) {
  value <- card_coefficients[component == component_name]
  value[, compact_path := factor(compact_path, levels = event_path_order)]
  value[, model_label := factor(
    model_label, levels = c("Full six-term", "Restricted four-term")
  )]
  figure <- ggplot(
    value,
    aes(window, estimate, color = compact_path, linetype = model_label)
  ) +
    geom_hline(yintercept = 0, color = "#8795a1") +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = 0.08) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.5) +
    facet_wrap(~model_label, scales = "free_y", ncol = 1) +
    scale_x_continuous(breaks = 1:5) +
    labs(
      title = paste(
        component_plot_labels[[component_name]], "by confirmation window"
      ),
      subtitle = "Static I1 estimates on identical rows across W1–W5",
      x = "Maximum confirmation delay (years)",
      y = "Exit-probability coefficient per 10pp target",
      caption = paste(
        "Vertical bars are city-clustered 95% confidence intervals.",
        "Separate-model significance is not a cross-window equality test."
      )
    ) +
    theme_project(10)
  figure_files <- c(
    figure_files,
    save_figure(figure, paste0("card_windows_", component_name), 11, 8)
  )
}

count_figure <- ggplot(
  card_counts,
  aes(window, events, color = component_plot_label)
) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 2) +
  scale_x_continuous(breaks = 1:5) +
  scale_y_continuous(labels = comma) +
  labs(
    title = "CARD-linked exits captured by confirmation window",
    x = "Maximum confirmation delay (years)",
    y = "Confirmed exit events",
    caption = "Outcomes are nested within status component; W5 is longest."
  ) +
  theme_project()
figure_files <- c(
  figure_files,
  save_figure(count_figure, "card_window_counts", 10, 5.5)
)

pretrend_figure <- ggplot(
  card_pretrends,
  aes(window, p_value, color = model_label, group = model_label)
) +
  geom_hline(yintercept = 0.05, linetype = "dashed", color = "#b5483a") +
  geom_line(linewidth = 0.7) +
  geom_point(size = 1.8) +
  facet_wrap(~component_plot_label, ncol = 1) +
  scale_x_continuous(breaks = 1:5) +
  scale_y_continuous(limits = c(0, 1)) +
  scale_color_manual(values = model_colors) +
  labs(
    title = "CARD-linked exit pretrend tests across confirmation windows",
    x = "Maximum confirmation delay (years)",
    y = "Raw joint all-lead p-value",
    caption = "Dashed line marks 5%; Holm-adjusted values are downloadable."
  ) +
  theme_project()
figure_files <- c(
  figure_files,
  save_figure(pretrend_figure, "card_window_pretrends", 10, 8)
)

expected_figure_stems <- c(
  "ladder_asif_so2", "ladder_cesd_so2",
  "ladder_asif_cod", "ladder_cesd_cod",
  event_figure_index$stem,
  "card_windows_admin", "card_windows_cancel", "card_windows_revoke",
  "card_window_counts", "card_window_pretrends"
)
stopifnot(
  length(expected_figure_stems) == 28L,
  !anyDuplicated(expected_figure_stems),
  length(figure_files) == 56L,
  setequal(
    tools::file_path_sans_ext(basename(figure_files)),
    expected_figure_stems
  )
)

# 6. Export tables -------------------------------------------------------

asif_key_static[, `:=`(
  outcome_label = label_outcome(outcome),
  compact_path = unname(path_labels[path]),
  model_label = unname(model_labels[path_model])
)]
asif_event_data[, path_label := compact_path]
cesd_event_data[, path_label := compact_path]
cesd_contracts <- extension_contracts[
  grepl("^LADDER__CESD__", model_id)
]
cesd_contracts[, dataset := "CESD"]
stopifnot(
  nrow(cesd_contracts) == 26L,
  all(cesd_contracts$identical_order),
  all(cesd_contracts$same_set),
  all(cesd_contracts$full_rows == cesd_contracts$four_rows),
  all(cesd_contracts$perfect_fit_row_difference == 0L)
)

outcome_dictionary <- data.table(
  dataset = c(rep("ASIF", 9L), rep("CESD", 12L)),
  outcome = c(
    names(outcome_labels)[1:9],
    c(
      "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
      "asinh_cod_generation", "asinh_so2_generation",
      "cod_removal_share", "so2_removal_share",
      "ww_facility", "exhaust_facility", "cod_tons", "so2_tons"
    )
  )
)
outcome_dictionary[, outcome_label := label_outcome(outcome)]
outcome_dictionary[, role := fifelse(
  dataset == "CESD" & outcome %chin% c("cod_tons", "so2_tons"),
  "Supplementary PPML static ladder", "Main OLS outcome"
)]

summary_metrics <- data.table(
  metric = c(
    "strict_asif_rows", "strict_asif_firms", "asif_outcomes",
    "cesd_main_outcomes", "card_components", "card_windows",
    "asif_event_figures", "cesd_event_figures"
  ),
  value = c(
    821206L, 118616L, 9L, 10L, 3L, 5L,
    event_figure_index[dataset == "ASIF", .N],
    event_figure_index[dataset == "CESD", .N]
  )
)

report_tables <- list(
  strict_sample_flow = sample_flow,
  strict_formula_2004_diagnostic = formula_2004,
  strict_winsorization_diagnostics = winsorization,
  asif_static_ladder = asif_ladder,
  asif_key_static_holm10 = asif_key_static,
  asif_event_coefficients = asif_event_data,
  asif_pretrend_tests = asif_pretrends,
  asif_sample_contracts = asif_contracts,
  cesd_static_ladder_main = cesd_ladder_main,
  cesd_static_ladder_all = cesd_ladder_all,
  cesd_event_coefficients = cesd_event_data,
  cesd_pretrend_tests = cesd_pretrend_main,
  cesd_sample_contracts = cesd_contracts,
  card_exit_window_coefficients = card_coefficients,
  card_exit_window_counts = card_counts,
  card_exit_window_pretrends = card_pretrends,
  event_figure_index = event_figure_index,
  outcome_dictionary = outcome_dictionary,
  summary_metrics = summary_metrics
)
stopifnot(length(report_tables) == 19L)
for (name in names(report_tables)) {
  saveRDS(
    report_tables[[name]],
    file.path(work_root, "tables", paste0(name, ".rds"))
  )
  fwrite(
    report_tables[[name]],
    file.path(work_root, "tables", paste0(name, ".csv")),
    bom = TRUE
  )
}
saveRDS(report_tables, file.path(work_root, "report_bundle.rds"))

# 7. HTML ---------------------------------------------------------------

flow_display <- copy(sample_flow)
for (name in intersect(c("rows", "firms"), names(flow_display))) {
  flow_display[, (name) := format(
    get(name), big.mark = ",", scientific = FALSE
  )]
}
flow_table <- html_table(
  flow_display, names(flow_display),
  gsub("_", " ", tools::toTitleCase(names(flow_display)))
)

static_display <- asif_key_static[, .(
  outcome = outcome_label,
  model = model_label,
  coefficient = compact_path,
  estimate = fmt_number(estimate),
  standard_error = fmt_number(std_error),
  raw_p = fmt_p(p_value),
  holm_p = fmt_p(p_holm)
)]
static_table <- html_table(
  static_display, names(static_display),
  c("Outcome", "Model", "Coefficient", "Estimate", "SE", "Raw p", "Holm p")
)

pretrend_display <- function(value) {
  value[, .(
    outcome = outcome_label,
    model = model_label,
    raw_p = fmt_p(p_value),
    holm_p = fmt_p(p_holm),
    holm_5pct = holm_result
  )]
}
asif_pretrend_table <- html_table(
  pretrend_display(asif_pretrend_main),
  c("outcome", "model", "raw_p", "holm_p", "holm_5pct"),
  c("Outcome", "Model", "Raw p", "Holm p", "Holm 5%")
)
cesd_pretrend_table <- html_table(
  pretrend_display(cesd_pretrend_main),
  c("outcome", "model", "raw_p", "holm_p", "holm_5pct"),
  c("Outcome", "Model", "Raw p", "Holm p", "Holm 5%")
)

card_count_display <- card_counts[, .(
  endpoint = component_label,
  window = paste0("W", window),
  events = format(events, big.mark = ",", scientific = FALSE),
  event_rate = paste0(fmt_number(100 * event_rate, 3L), "%"),
  capture_vs_w5 = paste0(fmt_number(100 * capture_vs_w5, 1L), "%")
)]
card_count_table <- html_table(
  card_count_display, names(card_count_display),
  c("Endpoint", "Window", "Events", "Event rate", "Share of W5")
)

dictionary_table <- html_table(
  outcome_dictionary,
  c("dataset", "outcome", "outcome_label", "role"),
  c("Dataset", "Machine name", "Display label", "Role")
)

event_details <- function(dataset_name) {
  index <- event_figure_index[dataset == dataset_name]
  paste(vapply(seq_len(nrow(index)), function(i) {
    row <- index[i]
    paste0(
      "<details><summary>", html_escape(row$outcome_label), "</summary>",
      "<img src='figures/", row$stem, ".png' alt='", dataset_name,
      " event study for ", html_escape(row$outcome_label), "'>",
      "<p><a href='figures/", row$stem, ".pdf'>Download PDF</a></p>",
      "</details>"
    )
  }, character(1)), collapse = "\n")
}

download_links <- paste0(
  "<li><a href='tables/", names(report_tables), ".csv'>",
  names(report_tables), "</a></li>", collapse = ""
)

asif_reject_six <- asif_pretrend_main[
  path_model == "Six", sum(p_holm < 0.05)
]
asif_reject_four <- asif_pretrend_main[
  path_model == "Four", sum(p_holm < 0.05)
]
cesd_reject_six <- cesd_pretrend_main[
  path_model == "Six", sum(p_holm < 0.05)
]
cesd_reject_four <- cesd_pretrend_main[
  path_model == "Four", sum(p_holm < 0.05)
]

css <- paste(
  "body{font-family:Arial,sans-serif;color:#263746;margin:0;background:#f4f6f8;line-height:1.5}",
  ".page{max-width:1200px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#1e3850}h2{font-size:23px;margin-top:42px;color:#1e3850}",
  "h3{font-size:18px;margin-top:28px;color:#294861}.lede{font-size:17px;color:#52616b;max-width:980px}",
  ".meta{font-size:13px;color:#6b7b86;margin-bottom:28px}.metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:22px 0}",
  ".metric{border:1px solid #d7dee3;padding:14px}.metric strong{display:block;font-size:24px;color:#1e3850}.metric span{font-size:12px;color:#6b7b86}",
  ".callout{background:#edf4f8;border-left:5px solid #2468a2;padding:16px 20px;margin:22px 0}.warning{background:#f8efec;border-left-color:#b5483a}",
  ".table-wrap{overflow-x:auto;margin:14px 0 24px}table{border-collapse:collapse;width:100%;font-size:12px}th{background:#e9eef2;text-align:left;padding:8px;border:1px solid #d7dee3}",
  "td{padding:7px 8px;border:1px solid #e1e6ea;vertical-align:top}img{width:100%;height:auto;border:1px solid #d7dee3;margin:12px 0}",
  "code{background:#eef1f4;padding:2px 4px}a{color:#2468a2}details{margin:16px 0}summary{font-weight:bold;cursor:pointer}",
  ".foot{font-size:12px;color:#6b7b86;margin-top:40px;border-top:1px solid #d7dee3;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}.metrics{grid-template-columns:repeat(2,1fr)}}",
  sep = ""
)

html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>I1 strict ASIF, CESD and CARD results</title><style>", css,
  "</style></head><body><main class='page'>",
  "<h1>I1 results: strict ASIF, CESD, and CARD-linked exit</h1>",
  "<p class='lede'>One versioned report for production and investment, pollution behavior, and administrative exit. All estimates are read from verified releases; no regression is refit here.</p>",
  "<p class='meta'>Generated 2026-11-12 · I1 only · coefficients per 10pp target · city-clustered inference · prior releases preserved</p>",
  "<div class='metrics'><div class='metric'><strong>821,206</strong><span>strict ASIF firm-years</span></div>",
  "<div class='metric'><strong>10</strong><span>main CESD outcomes</span></div>",
  "<div class='metric'><strong>5</strong><span>CARD confirmation windows</span></div>",
  "<div class='metric'><strong>19</strong><span>ASIF/CESD event studies</span></div></div>",
  "<div class='callout'><strong>Ladder order and notation.</strong> Every ladder reads from top to bottom: <strong>1 Broad comparison</strong>, <strong>2 Remove other-only</strong>, <strong>3 Remove both-high</strong>, <strong>4 Full six-term</strong>, and <strong>4 Restricted four-term</strong>. Compact labels are used throughout: for example, <code>COD*C</code>, <code>COD*B</code>, <code>SO2*S</code>, and <code>SO2*B</code>.</div>",
  "<h2>1. Strict ASIF production and investment</h2>",
  "<p>The strict sample requires entry by 2004, presence through at least 2007, nonmissing core inputs, employment of at least 30, accounting-consistency checks, at least four retained observations, and no gaps within the retained history. The listed outcomes are winsorized at pooled 0.5th and 99.5th percentiles. For 2004, gross output is constructed as <code>主营业务产品销售收入千元 - 年初存货千元 + 存货千元</code>.</p>",
  "<h3>Sample flow</h3>", flow_table,
  "<div class='callout warning'><strong>Interpretation warning.</strong> Only two static coefficients survive Holm correction at 10%, but their outcome-level event studies reject the joint pretrend test. Across all nine outcomes, the Holm-adjusted joint all-lead test rejects for ",
  asif_reject_six, " full-six and ", asif_reject_four,
  " restricted-four models. The static estimates are descriptive where pretrends fail.</div>",
  "<h3>Static coefficients surviving Holm correction at 10%</h3>",
  static_table,
  "<h3>SO2 ladder</h3><img src='figures/ladder_asif_so2.png' alt='Strict ASIF SO2 ladder'>",
  "<p><a href='figures/ladder_asif_so2.pdf'>Download ASIF SO2 ladder PDF</a></p>",
  "<h3>COD ladder</h3><img src='figures/ladder_asif_cod.png' alt='Strict ASIF COD ladder'>",
  "<p><a href='figures/ladder_asif_cod.pdf'>Download ASIF COD ladder PDF</a></p>",
  "<h3>Joint all-lead pretrend tests</h3>", asif_pretrend_table,
  "<h3>Full-six and restricted-four event studies</h3>",
  event_details("ASIF"),
  "<h2>2. CESD pollution behavior</h2>",
  "<p>The main CESD presentation uses the verified base-sample OLS models for ten pollution-behavior outcomes. Supplementary zero-to-missing OLS ladders and PPML emissions ladders remain in <code>cesd_static_ladder_all</code>. Event studies are the verified base-sample OLS comparisons.</p>",
  "<div class='callout warning'><strong>Pretrend diagnostic.</strong> Across ten CESD outcomes, the Holm-adjusted joint all-lead test rejects for ",
  cesd_reject_six, " full-six and ", cesd_reject_four,
  " restricted-four models. Use the outcome-specific table below rather than treating the section as a single pass/fail result.</div>",
  "<h3>SO2 ladder</h3><img src='figures/ladder_cesd_so2.png' alt='CESD SO2 ladder'>",
  "<p><a href='figures/ladder_cesd_so2.pdf'>Download CESD SO2 ladder PDF</a></p>",
  "<h3>COD ladder</h3><img src='figures/ladder_cesd_cod.png' alt='CESD COD ladder'>",
  "<p><a href='figures/ladder_cesd_cod.pdf'>Download CESD COD ladder PDF</a></p>",
  "<h3>Joint all-lead pretrend tests</h3>", cesd_pretrend_table,
  "<h3>Full-six and restricted-four event studies</h3>",
  event_details("CESD"),
  "<h2>3. CARD-linked firm exit</h2>",
  "<p>The combined administrative endpoint includes exact normalized status <code>注销</code> or <code>吊销</code>. Cancellation and revocation are also reported separately. W1–W5 vary the maximum allowed confirmation delay while retaining identical firms and transitions within each component/model.</p>",
  card_count_table,
  "<img src='figures/card_window_counts.png' alt='CARD exit events by confirmation window'>",
  "<img src='figures/card_windows_admin.png' alt='CARD administrative exit coefficients by window'>",
  "<img src='figures/card_windows_cancel.png' alt='CARD cancellation coefficients by window'>",
  "<img src='figures/card_windows_revoke.png' alt='CARD revocation coefficients by window'>",
  "<img src='figures/card_window_pretrends.png' alt='CARD exit pretrend tests by window'>",
  "<div class='callout warning'><strong>Window-comparison limit.</strong> Shorter windows recode later registry confirmations to zero; they do not establish survival. Changes in point estimates or separate-model significance are descriptive and are not formal cross-window coefficient-equality tests.</div>",
  "<h2>Outcome inventory</h2>", dictionary_table,
  "<h2>Downloadable tables</h2><ul>", download_links,
  "</ul><p><a href='report_bundle.rds'>Download complete RDS report bundle</a></p>",
  "<p class='foot'>Sources: verified strict-ASIF 2004-output release; verified I1 ladder/event/window extension; verified base I1 pretrend tests. Fixed effects, scaling, clustering, multiplicity families and sample contracts are inherited unchanged from those releases. This report changes presentation only.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

# 8. Seal, publish, and read back ---------------------------------------

artifact_files <- gsub("\\\\", "/", c(
  "results.html", "report_bundle.rds",
  file.path("tables", unlist(lapply(names(report_tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE)),
  file.path("figures", basename(figure_files))
))
stopifnot(
  length(artifact_files) == 96L,
  !anyDuplicated(artifact_files),
  setequal(
    gsub("\\\\", "/", list.files(
      work_root, recursive = TRUE, all.files = TRUE, no.. = TRUE
    )),
    artifact_files
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
report_manifest <- list(
  version = "combined_strict_asif_cesd_card_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  source_input_md5 = source_input_md5,
  report_code_md5 = tools::md5sum(
    "scripts/R/106_combined_strict_asif_cesd_card_report.R"
  ),
  artifact_md5 = artifact_md5,
  table_count = length(report_tables),
  figure_stem_count = length(expected_figure_stems),
  session = sessionInfo()
)
saveRDS(report_manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) {
  stop("Failed to publish combined report.")
}

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  actual_files <- gsub("\\\\", "/", list.files(
    final_root, recursive = TRUE, all.files = TRUE, no.. = TRUE
  ))
  actual_md5 <- tools::md5sum(
    file.path(final_root, names(published$artifact_md5))
  )
  names(actual_md5) <- names(published$artifact_md5)
  published_html <- paste(
    readLines(file.path(final_root, "results.html"), encoding = "UTF-8"),
    collapse = "\n"
  )
  link_tokens <- regmatches(
    published_html,
    gregexpr("(?:src|href)='[^']+'", published_html, perl = TRUE)
  )[[1L]]
  local_links <- sub("^(?:src|href)='", "", link_tokens, perl = TRUE)
  local_links <- sub("'$", "", local_links)
  stage_positions <- vapply(names(stage_colors), function(label) {
    regexpr(label, published_html, fixed = TRUE)[1L]
  }, integer(1))
  stopifnot(
    identical(published$status, "complete"),
    published$table_count == 19L,
    published$figure_stem_count == 28L,
    length(published$artifact_md5) == 96L,
    setequal(actual_files, c("manifest.rds", artifact_files)),
    identical(actual_md5, published$artifact_md5),
    identical(
      published$source_input_md5,
      tools::md5sum(names(published$source_input_md5))
    ),
    identical(
      published$report_code_md5,
      tools::md5sum(names(published$report_code_md5))
    ),
    all(file.exists(file.path(final_root, local_links))),
    all(stage_positions > 0L),
    all(diff(stage_positions) > 0L),
    grepl("COD*C", published_html, fixed = TRUE),
    !grepl("COD target × COD-only", published_html, fixed = TRUE),
    grepl("注销", published_html, fixed = TRUE),
    grepl("吊销", published_html, fixed = TRUE)
  )
  NULL
}, error = function(condition) condition)

if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Combined report verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}

message("Published verified combined report to ", final_root, ".")
