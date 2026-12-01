# ============================================================
# Latest-ASIF I1 ladder/event/window extension report
# Author: Jiaqi Liao / project research workflow
# Purpose: Present ladders, six/four events and EXIT windows.
# Inputs: Verified 194-model extension and sealed 114-model release.
# Outputs: Versioned HTML, CSV/RDS tables, PNG/PDF figures.
# ============================================================

set.seed(20261111)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(ggplot2)
})

root <- "output/i1_latest_20261110/ladder_events_windows"
base_root <- "output/i1_latest_20261110/results"
gate_root <- "output/i1_latest_20261110/gate2"
work_root <- file.path(root, ".report_work")
final_root <- file.path(root, "report")
if (dir.exists(final_root)) stop("Final extension report already exists.")
if (dir.exists(work_root)) stop("Extension report work directory already exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/98_i1_latest_ladder_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)

manifest <- readRDS(file.path(root, "manifest.rds"))
plan <- readRDS(file.path(root, "tables", "model_plan.rds"))
metadata <- readRDS(file.path(root, "tables", "metadata.rds"))
coefficients <- readRDS(file.path(root, "tables", "coefficients.rds"))
tests <- readRDS(file.path(root, "tables", "tests.rds"))
contracts <- readRDS(file.path(root, "tables", "sample_contracts.rds"))
comparisons <- readRDS(file.path(root, "tables", "retained_comparisons.rds"))
restrictions <- readRDS(file.path(root, "tables", "restriction_tests.rds"))
base_plan <- readRDS(file.path(base_root, "tables", "model_plan.rds"))
base_coefficients <- readRDS(file.path(base_root, "tables", "coefficients.rds"))
base_tests <- readRDS(file.path(base_root, "tables", "tests.rds"))
exit_support <- readRDS(file.path(gate_root, "exit_window_support.rds"))
report_input_paths <- c(
  extension_manifest = file.path(root, "manifest.rds"),
  extension_plan = file.path(root, "tables", "model_plan.rds"),
  extension_metadata = file.path(root, "tables", "metadata.rds"),
  extension_coefficients = file.path(root, "tables", "coefficients.rds"),
  extension_tests = file.path(root, "tables", "tests.rds"),
  extension_contracts = file.path(root, "tables", "sample_contracts.rds"),
  extension_comparisons = file.path(root, "tables", "retained_comparisons.rds"),
  extension_restrictions = file.path(root, "tables", "restriction_tests.rds"),
  base_plan = file.path(base_root, "tables", "model_plan.rds"),
  base_coefficients = file.path(base_root, "tables", "coefficients.rds"),
  base_tests = file.path(base_root, "tables", "tests.rds"),
  exit_support = file.path(gate_root, "exit_window_support.rds")
)
report_input_md5 <- tools::md5sum(report_input_paths)

primary_blue <- "#1a4f8a"
secondary_red <- "#c0392b"
accent_green <- "#27ae60"
accent_orange <- "#e67e22"
neutral_gray <- "#95a5a6"
dark_gray <- "#2c3e50"
ci_fill <- "#d6e4f7"

#' Apply the project journal-neutral plotting theme.
#' @param base_size Base font size in points.
#' @return A ggplot2 theme object.
theme_custom <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", color = dark_gray),
      plot.subtitle = element_text(color = dark_gray),
      axis.title = element_text(color = dark_gray),
      axis.text = element_text(color = dark_gray),
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      strip.text = element_text(face = "bold", color = dark_gray)
    )
}

outcome_labels <- c(
  ln_employment = "Employment (log)",
  ln_real_output = "Real output (log)",
  ln_real_sales = "Real sales (log)",
  asinh_real_profit = "Real profit (asinh)",
  asinh_real_va = "Real value added (asinh)",
  ln_real_fixed_capital = "Real fixed capital (log)",
  asinh_real_investment = "Real investment (asinh)",
  investment_rate_change_w005 = "Investment rate (winsorized)",
  investment_rate_change_raw = "Investment rate (raw)",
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
  so2_tons = "SO2 emissions (PPML)",
  asif_disappearance = "ASIF disappearance"
)
path_labels <- c(
  so2_S = "SO2 × S", so2_C = "SO2 × C", so2_B = "SO2 × B",
  cod_S = "COD × S", cod_C = "COD × C", cod_B = "COD × B",
  so2_pooled = "SO2 pooled", cod_pooled = "COD pooled"
)

label_outcome <- function(value) {
  labelled <- unname(outcome_labels[value])
  labelled[is.na(labelled)] <- value[is.na(labelled)]
  labelled
}

#' Save one figure as transparent PNG and PDF.
#' @param figure ggplot object.
#' @param stem Output filename stem.
#' @param width Width in inches.
#' @param height Height in inches.
#' @return Two written file paths.
save_figure <- function(figure, stem, width, height) {
  png_path <- file.path(work_root, "figures", paste0(stem, ".png"))
  pdf_path <- file.path(work_root, "figures", paste0(stem, ".pdf"))
  ggsave(png_path, figure, width = width, height = height, dpi = 180, bg = "transparent")
  ggsave(pdf_path, figure, width = width, height = height, bg = "transparent")
  c(png_path, pdf_path)
}

#' Escape values for safe HTML table display.
#' @param value Values coercible to character.
#' @return Escaped character vector.
html_escape <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  value <- gsub(">", "&gt;", value, fixed = TRUE)
  value <- gsub('"', "&quot;", value, fixed = TRUE)
  value
}

#' Render a compact accessible HTML table.
#' @param data Source data.table.
#' @param columns Columns to display.
#' @param headers Human-readable column headers.
#' @return One HTML string.
html_table <- function(data, columns, headers) {
  body <- apply(data[, ..columns], 1L, function(row) {
    paste0("<tr>", paste0("<td>", html_escape(row), "</td>", collapse = ""), "</tr>")
  })
  paste0(
    '<div class="table-wrap"><table><thead><tr>',
    paste0("<th>", html_escape(headers), "</th>", collapse = ""),
    "</tr></thead><tbody>", paste0(body, collapse = "\n"),
    "</tbody></table></div>"
  )
}

#' Format a numeric vector for the HTML report.
#' @param value Numeric values.
#' @param digits Decimal places.
#' @return Character vector.
fmt_number <- function(value, digits = 3L) {
  ifelse(
    is.na(value), "",
    formatC(value, digits = digits, format = "f", big.mark = ",")
  )
}

#' Format p-values for the HTML report.
#' @param value Numeric p-values.
#' @return Character vector.
fmt_p <- function(value) {
  ifelse(
    is.na(value), "",
    ifelse(value < 0.001, "<0.001", formatC(value, digits = 3L, format = "f"))
  )
}

# Build the static ladder presentation data.
binary_ladder <- coefficients[model_type == "Ladder"]
binary_ladder[, `:=`(
  specification = factor(
    ladder_stage,
    levels = c("broad", "drop_other", "exclusive"),
    labels = c("1 Broad pooled", "2 Remove other-only", "3 Exclusive vs N")
  ),
  displayed_path = path
)]

base_full_static <- base_coefficients[
  !dynamic & path_model == "Six" &
    ((dataset == "ASIF" & sample == "preferred") |
      (dataset == "CESD" & sample %chin% c("base", "zero_to_missing")))
]
base_full_static[, `:=`(
  model_type = "Joint",
  path_model = "Six",
  specification = factor("4 Full six", levels = c(
    "1 Broad pooled", "2 Remove other-only", "3 Exclusive vs N",
    "4 Full six", "4 Restricted four"
  )),
  displayed_path = path
)]
four_static <- coefficients[model_type == "Joint" & !dynamic]
four_static[, `:=`(
  specification = factor("4 Restricted four", levels = c(
    "1 Broad pooled", "2 Remove other-only", "3 Exclusive vs N",
    "4 Full six", "4 Restricted four"
  )),
  displayed_path = path
)]
static_ladder <- rbindlist(
  list(binary_ladder, base_full_static, four_static),
  fill = TRUE,
  use.names = TRUE
)
static_ladder[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[displayed_path])
)]

#' Plot pooled ladder stages and separated joint-model paths.
#' @param dataset_name Dataset label.
#' @param pollutant_name SO2 or COD.
#' @param outcomes Outcome names.
#' @param sample_name Sample label.
#' @param estimator_name Estimator label.
#' @return A faceted ggplot object.
make_ladder_plot <- function(dataset_name, pollutant_name, outcomes, sample_name, estimator_name) {
  prefix <- tolower(pollutant_name)
  value <- static_ladder[
    dataset == dataset_name & sample == sample_name & estimator == estimator_name &
      outcome %chin% outcomes & startsWith(displayed_path, prefix)
  ]
  value[, display := fifelse(
    model_type == "Ladder",
    as.character(specification),
    paste(as.character(specification), path_label, sep = ": ")
  )]
  value[, display := factor(display, levels = rev(unique(display)))]
  ggplot(value, aes(estimate, display, color = as.character(specification))) +
    geom_vline(xintercept = 0, linetype = "dashed", color = neutral_gray) +
    geom_errorbar(
      aes(xmin = conf_low, xmax = conf_high),
      orientation = "y",
      width = 0,
      linewidth = 0.45
    ) +
    geom_point(size = 1.7) +
    facet_wrap(~outcome_label, scales = "free_x", ncol = 2) +
    scale_color_manual(values = c(
      "1 Broad pooled" = neutral_gray,
      "2 Remove other-only" = accent_orange,
      "3 Exclusive vs N" = accent_green,
      "4 Full six" = primary_blue,
      "4 Restricted four" = secondary_red
    )) +
    labs(
      title = paste(dataset_name, pollutant_name, "industry-comparison ladder"),
      subtitle = "Coefficients per 10-percentage-point higher city target",
      x = "Coefficient with city-clustered 95% CI",
      y = NULL,
      caption = paste(
        "Stages 1–3 change industry populations; stage 4 reports separate paths.",
        "Coefficient shifts are not bias estimates."
      )
    ) +
    theme_custom(10)
}

asif_outcomes <- unique(plan[dataset == "ASIF", outcome])
cesd_outcomes <- unique(plan[
  dataset == "CESD" & sample == "base" & estimator == "OLS" & dynamic,
  outcome
])
figure_files <- character()
for (pollutant in c("SO2", "COD")) {
  asif_figure <- make_ladder_plot(
    "ASIF", pollutant, asif_outcomes, "preferred", "OLS"
  )
  figure_files <- c(
    figure_files,
    save_figure(
      asif_figure,
      paste0("ladder_asif_", tolower(pollutant)),
      13,
      15.5
    )
  )
  cesd_figure <- make_ladder_plot(
    "CESD", pollutant, cesd_outcomes, "base", "OLS"
  )
  figure_files <- c(
    figure_files,
    save_figure(
      cesd_figure,
      paste0("ladder_cesd_", tolower(pollutant)),
      13,
      15.5
    )
  )
}

# Full-six/four event-study data for all three datasets.
base_joint_events <- base_coefficients[
  dynamic & path_model %chin% c("Six", "Four")
]
extension_four_events <- coefficients[model_type == "Joint" & dynamic]
event_data <- rbindlist(list(
  base_joint_events[, .(
    dataset, sample, outcome, estimator, path_model, path, pollutant, group,
    year, estimate, std_error, conf_low, conf_high, p_value, p_holm
  )],
  extension_four_events[, .(
    dataset, sample, outcome, estimator, path_model, path, pollutant, group,
    year, estimate, std_error, conf_low, conf_high, p_value, p_holm
  )]
), fill = TRUE)
event_data[, `:=`(
  outcome_label = label_outcome(outcome),
  path_label = unname(path_labels[path])
)]

#' Plot full-six and restricted-four event paths.
#' @param value Event coefficient table for one dataset/outcome.
#' @param title Figure title.
#' @return A faceted ggplot object.
make_event_plot <- function(value, title) {
  ggplot(
    value,
    aes(year, estimate, color = path_model, fill = path_model, group = path_model)
  ) +
    geom_hline(yintercept = 0, color = neutral_gray) +
    geom_vline(xintercept = 2005, linetype = "dashed", color = neutral_gray) +
    geom_ribbon(aes(ymin = conf_low, ymax = conf_high), alpha = 0.12, color = NA) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.4) +
    facet_wrap(~path_label, scales = "free_y", ncol = 3) +
    scale_color_manual(values = c(Six = primary_blue, Four = secondary_red)) +
    scale_fill_manual(values = c(Six = primary_blue, Four = secondary_red)) +
    scale_x_continuous(breaks = sort(unique(value$year))) +
    labs(
      title = title,
      subtitle = "2005 omitted; shaded bands are city-clustered 95% confidence intervals",
      x = "Year",
      y = "Coefficient per 10pp target",
      caption = paste(
        "Full six includes all paths; restricted four omits SO2×C and COD×S.",
        "Models use identical OLS rows within outcome."
      )
    ) +
    theme_custom(10) +
    theme(axis.text.x = element_text(angle = 45, hjust = 1))
}

event_index <- unique(event_data[, .(dataset, sample, outcome, estimator)])
stopifnot(nrow(event_index) == 35L, !anyDuplicated(event_index))
event_links <- list()
for (index in seq_len(nrow(event_index))) {
  key <- event_index[index]
  value <- event_data[
    dataset == key$dataset & sample == key$sample & outcome == key$outcome &
      estimator == key$estimator
  ]
  if (!all(c("Six", "Four") %chin% value$path_model)) {
    stop("Missing Six/Four event pair for ", paste(unlist(key), collapse = " / "))
  }
  stem <- paste(
    "event",
    tolower(key$dataset),
    key$sample,
    key$outcome,
    tolower(key$estimator),
    sep = "_"
  )
  title <- paste(key$dataset, label_outcome(key$outcome), "full-six vs four-term")
  figure <- make_event_plot(value, title)
  figure_files <- c(figure_files, save_figure(figure, stem, 12, 7.5))
  event_links[[stem]] <- data.table(
    dataset = key$dataset,
    outcome = key$outcome,
    outcome_label = label_outcome(key$outcome),
    stem = stem
  )
}
event_link_table <- rbindlist(event_links)
stopifnot(
  nrow(event_link_table) == 35L,
  !anyDuplicated(event_link_table$stem)
)

# EXIT confirmation-window comparisons from the sealed release.
exit_static <- base_coefficients[
  dataset == "EXIT" & !dynamic &
    grepl("^(admin|cancel|revoke)_exit_w[1-5]$", outcome)
]
exit_static[, `:=`(
  component = sub("_exit_w[1-5]$", "", outcome),
  window = as.integer(sub("^.*_w", "", outcome)),
  path_label = unname(path_labels[path])
)]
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
exit_static[, component_label := unname(component_labels[component])]
exit_static[, component_plot_label := unname(component_plot_labels[component])]
exit_static[, estimate_change_from_w5 :=
  estimate - estimate[window == 5L],
by = .(component, path_model, path)]

for (component_name in names(component_labels)) {
  value <- exit_static[component == component_name]
  figure <- ggplot(
    value,
    aes(window, estimate, color = path_label, linetype = path_model)
  ) +
    geom_hline(yintercept = 0, color = neutral_gray) +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = 0.08) +
    geom_line(linewidth = 0.6) +
    geom_point(size = 1.5) +
    facet_wrap(~path_model, scales = "free_y", ncol = 1) +
    scale_x_continuous(breaks = 1:5) +
    labs(
      title = paste(component_plot_labels[[component_name]], "by confirmation window"),
      subtitle = "Static I1 estimates; identical rows across W1–W5 within component/model",
      x = "Maximum confirmation delay (years)",
      y = "Percentage points per 10pp target",
      caption = paste(
        "Vertical bars are city-clustered 95% confidence intervals.",
        "Different significance does not test cross-window coefficient equality."
      )
    ) +
    theme_custom(10)
  stem <- paste0("exit_windows_", component_name)
  figure_files <- c(figure_files, save_figure(figure, stem, 11, 8))
}

exit_counts <- exit_support[
  grepl("^(admin|cancel|revoke)_exit_w[1-5]$", outcome)
]
exit_counts[, `:=`(
  component = sub("_exit_w[1-5]$", "", outcome),
  window = as.integer(sub("^.*_w", "", outcome))
)]
exit_counts[, component_label := unname(component_labels[component])]
exit_counts[, component_plot_label := unname(component_plot_labels[component])]
exit_counts[, capture_vs_w5 := events / events[window == 5L], by = component]
exit_counts[, event_rate := events / transitions]
count_figure <- ggplot(exit_counts, aes(window, events, color = component_plot_label)) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 2) +
  scale_x_continuous(breaks = 1:5) +
  scale_y_continuous(labels = scales::comma) +
  labs(
    title = "Registry exit events captured by confirmation window",
    x = "Maximum confirmation delay (years)",
    y = "Confirmed exit events",
    caption = "Outcomes are nested within component; W5 is the longest horizon."
  ) +
  theme_custom()
figure_files <- c(figure_files, save_figure(count_figure, "exit_window_counts", 10, 5.5))

exit_window_all_pretrends <- base_tests[
  dataset == "EXIT" & dynamic &
    (test %chin% c("pre_all", "pre_SO2", "pre_COD") |
      startsWith(test, "pre_path_")) &
    grepl("^(admin|cancel|revoke)_exit_w[1-5]$", outcome)
]
exit_window_all_pretrends[, `:=`(
  component = sub("_exit_w[1-5]$", "", outcome),
  window = as.integer(sub("^.*_w", "", outcome)),
  component_label = unname(component_labels[
    sub("_exit_w[1-5]$", "", outcome)
  ]),
  component_plot_label = unname(component_plot_labels[
    sub("_exit_w[1-5]$", "", outcome)
  ])
)]
exit_pretrends <- exit_window_all_pretrends[
  test == "pre_all"
]
four_pretrend_tests <- tests[
  dynamic &
    (test %chin% c("pre_all", "pre_SO2", "pre_COD") |
      startsWith(test, "pre_path_"))
]
stopifnot(
  nrow(four_pretrend_tests) > 0L,
  nrow(exit_window_all_pretrends) > nrow(exit_pretrends)
)
pretrend_figure <- ggplot(
  exit_pretrends,
  aes(window, p_value, color = path_model, group = path_model)
) +
  geom_hline(yintercept = 0.05, linetype = "dashed", color = secondary_red) +
  geom_line(linewidth = 0.7) +
  geom_point(size = 1.8) +
  facet_wrap(~component_plot_label, ncol = 1) +
  scale_x_continuous(breaks = 1:5) +
  scale_y_continuous(limits = c(0, 1)) +
  scale_color_manual(values = c(Six = primary_blue, Four = secondary_red)) +
  labs(
    title = "EXIT joint pre-trend tests across confirmation windows",
    x = "Maximum confirmation delay (years)",
    y = "Raw joint all-lead p-value",
    caption = "Dashed line marks 5%; Holm-adjusted p-values are in the downloadable table."
  ) +
  theme_custom()
figure_files <- c(
  figure_files,
  save_figure(pretrend_figure, "exit_window_pretrends", 10, 8)
)

# Export machine-readable report tables and RDS bundle.
report_tables <- list(
  static_ladder = static_ladder,
  joint_static_comparisons = comparisons[dynamic == FALSE],
  joint_event_comparisons = comparisons[dynamic == TRUE],
  joint_event_coefficients = event_data,
  restriction_tests = restrictions,
  four_pretrend_tests = four_pretrend_tests,
  sample_contracts = contracts,
  exit_window_coefficients = exit_static,
  exit_window_counts = exit_counts,
  exit_window_pretrends = exit_pretrends,
  exit_window_all_pretrends = exit_window_all_pretrends,
  event_figure_index = event_link_table
)
expected_figure_stems <- c(
  "ladder_asif_so2", "ladder_asif_cod", "ladder_cesd_so2", "ladder_cesd_cod",
  event_link_table$stem,
  "exit_windows_admin", "exit_windows_cancel", "exit_windows_revoke",
  "exit_window_counts", "exit_window_pretrends"
)
stopifnot(
  length(report_tables) == 12L,
  length(expected_figure_stems) == 44L,
  !anyDuplicated(expected_figure_stems),
  length(figure_files) == 88L,
  !anyDuplicated(basename(figure_files)),
  setequal(
    tools::file_path_sans_ext(basename(figure_files)),
    expected_figure_stems
  )
)
for (name in names(report_tables)) {
  saveRDS(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(report_tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(report_tables, file.path(work_root, "report_bundle.rds"))

model_summary <- metadata[, .(
  models = .N,
  observations_min = min(nobs),
  observations_max = max(nobs),
  cities_min = min(cities),
  cities_max = max(cities)
), by = .(dataset, sample, estimator, model_type)]
model_summary[, `:=`(
  observations = paste0(
    format(observations_min, big.mark = ","), "–",
    format(observations_max, big.mark = ",")
  ),
  cities = paste0(cities_min, "–", cities_max)
)]
model_summary_table <- html_table(
  model_summary,
  c("dataset", "sample", "estimator", "model_type", "models", "observations", "cities"),
  c("Dataset", "Sample", "Estimator", "Model type", "Models", "N range", "Cities")
)
ppml_contracts <- contracts[estimator == "PPML"]
stopifnot(nrow(ppml_contracts) == 2L)

event_details <- paste(vapply(seq_len(nrow(event_link_table)), function(index) {
  row <- event_link_table[index]
  paste0(
    "<details><summary>", html_escape(row$dataset), " · ",
    html_escape(row$outcome_label), "</summary>",
    "<img src='figures/", row$stem, ".png' alt='Full-six and four-term event study'>",
    "<p><a href='figures/", row$stem, ".pdf'>Download PDF</a></p></details>"
  )
}, character(1)), collapse = "\n")

css <- paste(
  "body{font-family:Arial,sans-serif;color:#1f2933;margin:0;background:#f5f7fa;line-height:1.5}",
  ".page{max-width:1200px;margin:auto;background:#fff;padding:42px 58px 70px}",
  "h1{font-size:30px;margin:0 0 8px;color:#17324d}h2{font-size:22px;margin-top:38px;color:#17324d}",
  "h3{font-size:17px;margin-top:28px;color:#294861}.lede{font-size:17px;color:#465867;max-width:940px}",
  ".meta{font-size:13px;color:#667784;margin-bottom:28px}.callout{background:#eef5fa;border-left:5px solid #1a4f8a;padding:16px 20px;margin:22px 0}",
  ".warning{background:#fbf3ed;border-left-color:#c0392b}.metrics{display:grid;grid-template-columns:repeat(4,1fr);gap:12px;margin:22px 0}",
  ".metric{border:1px solid #d8e0e7;padding:14px}.metric strong{display:block;font-size:24px;color:#17324d}.metric span{font-size:12px;color:#667784}",
  ".table-wrap{overflow-x:auto;margin:14px 0 24px}table{border-collapse:collapse;width:100%;font-size:12px}th{background:#e9eff4;text-align:left;padding:8px;border:1px solid #d4dde5}td{padding:7px 8px;border:1px solid #e0e6eb;vertical-align:top}",
  "img{width:100%;height:auto;border:1px solid #d8e0e7;margin:12px 0}.caption{font-size:12px;color:#667784;margin-top:-6px}",
  "code{background:#eef1f4;padding:2px 4px}a{color:#1a4f8a}details{margin:16px 0}summary{font-weight:bold;cursor:pointer}.foot{font-size:12px;color:#667784;margin-top:40px;border-top:1px solid #d8e0e7;padding-top:18px}",
  "@media(max-width:800px){.page{padding:24px}.metrics{grid-template-columns:repeat(2,1fr)}}",
  sep = ""
)

html <- paste0(
  "<!doctype html><html><head><meta charset='utf-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>I1 industry ladders, events and exit windows</title><style>", css,
  "</style></head><body><main class='page'>",
  "<h1>I1 industry ladders, event studies, and EXIT confirmation windows</h1>",
  "<p class='lede'>Versioned extension of the verified latest-ASIF release, comparing industry populations and full-six/restricted-four joint-target models for ASIF, CESD and EXIT.</p>",
  "<p class='meta'>Generated 2026-11-11 · I1 only · 10pp target scale · city-clustered inference · original release preserved</p>",
  "<div class='metrics'><div class='metric'><strong>194</strong><span>new verified fits</span></div>",
  "<div class='metric'><strong>", nrow(event_link_table), "</strong><span>full-six/four event figures</span></div>",
  "<div class='metric'><strong>5</strong><span>EXIT confirmation windows</span></div>",
  "<div class='metric'><strong>", sum(contracts[estimator == "OLS", same_set]), "/", contracts[estimator == "OLS", .N], "</strong><span>OLS six/four sample contracts</span></div></div>",
  "<div class='callout'><strong>How to read the ladders.</strong> Stages 1–3 successively change which industries identify a pooled pollutant-specific coefficient. Stage 4 returns to all four I1 groups and separates slopes in the full-six and restricted-four joint models. Coefficient movement across stages is a change in estimand and weighting, not an omitted-variable-bias estimate.</div>",
  "<h2>Model inventory</h2>", model_summary_table,
  "<p>PPML perfect-fit diagnostics are reported explicitly in the sample-contract table. ",
  sum(ppml_contracts$same_set), " of ", nrow(ppml_contracts),
  " PPML full-six/four comparisons use the same final row set; row-removal differences remain descriptive diagnostics rather than an imposed equality condition.</p>",
  "<h2>ASIF production and investment ladders</h2>",
  "<img src='figures/ladder_asif_so2.png' alt='ASIF SO2 industry ladder'>",
  "<p><a href='figures/ladder_asif_so2.pdf'>Download SO2 ladder PDF</a></p>",
  "<img src='figures/ladder_asif_cod.png' alt='ASIF COD industry ladder'>",
  "<p><a href='figures/ladder_asif_cod.pdf'>Download COD ladder PDF</a></p>",
  "<h2>CESD pollution-behavior ladders</h2>",
  "<img src='figures/ladder_cesd_so2.png' alt='CESD SO2 industry ladder'>",
  "<p><a href='figures/ladder_cesd_so2.pdf'>Download SO2 ladder PDF</a></p>",
  "<img src='figures/ladder_cesd_cod.png' alt='CESD COD industry ladder'>",
  "<p><a href='figures/ladder_cesd_cod.pdf'>Download COD ladder PDF</a></p>",
  "<h2>Full-six versus restricted-four event studies</h2>",
  "<p>Every retained OLS path is estimated on exactly the same rows in the two models. Full-six-only cross paths remain visible in their own facets. Joint omitted-path, slope-equality and pretrend tests are in the downloadable tables.</p>",
  event_details,
  "<h2>EXIT confirmation-window comparisons</h2>",
  "<p>The combined administrative endpoint includes exact normalized status <code>注销</code> or <code>吊销</code>; cancellation and revocation components are reported separately.</p>",
  "<img src='figures/exit_window_counts.png' alt='Exit events by confirmation window'>",
  "<img src='figures/exit_windows_admin.png' alt='Combined exit coefficients by window'>",
  "<img src='figures/exit_windows_cancel.png' alt='Cancellation coefficients by window'>",
  "<img src='figures/exit_windows_revoke.png' alt='Revocation coefficients by window'>",
  "<img src='figures/exit_window_pretrends.png' alt='Exit pretrend tests by window'>",
  "<div class='callout warning'><strong>Window comparison limit.</strong> The same firms and transitions are retained across W1–W5 within each status component. Shorter windows recode later confirmations to zero; they do not prove survival. Point-estimate and confidence-interval changes are descriptive because separate-model significance is not a formal test of cross-window differences.</div>",
  "<h2>Downloadable tables</h2><ul>",
  paste0("<li><a href='tables/", names(report_tables), ".csv'>", names(report_tables), "</a></li>", collapse = ""),
  "</ul><p><a href='report_bundle.rds'>Download complete report RDS bundle</a></p>",
  "<p class='foot'>Source: verified November 10 I1 Gate 2 and 114-model release plus the 194-model November 11 extension. Original accepted data and results are read-only dependencies.</p>",
  "</main></body></html>"
)
writeLines(enc2utf8(html), file.path(work_root, "results.html"), useBytes = TRUE)

artifact_files <- c(
  "results.html",
  "report_bundle.rds",
  file.path("tables", unlist(lapply(names(report_tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }))),
  file.path("figures", basename(figure_files))
)
artifact_files <- gsub("\\\\", "/", unique(artifact_files))
stopifnot(length(artifact_files) == 114L)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
report_manifest <- list(
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  source_manifest_md5 = tools::md5sum(file.path(root, "manifest.rds")),
  input_md5 = report_input_md5,
  report_code_md5 = tools::md5sum("scripts/R/99_i1_latest_ladder_report.R"),
  artifact_md5 = artifact_md5,
  new_model_count = manifest$model_count,
  event_figure_count = nrow(event_link_table),
  session = sessionInfo()
)
saveRDS(report_manifest, file.path(work_root, "manifest.rds"))
stopifnot(!dir.exists(final_root))
if (!file.rename(work_root, final_root)) stop("Failed to publish extension report.")

# Independent final-path readback; rollback on any missing/changed artifact.
published_manifest <- readRDS(file.path(final_root, "manifest.rds"))
published_files <- list.files(final_root, recursive = TRUE, full.names = FALSE)
published_files <- gsub("\\\\", "/", published_files)
published_files <- setdiff(published_files, "manifest.rds")
published_md5 <- tools::md5sum(
  file.path(final_root, names(published_manifest$artifact_md5))
)
names(published_md5) <- names(published_manifest$artifact_md5)
published_html <- paste(
  readLines(file.path(final_root, "results.html"), encoding = "UTF-8"),
  collapse = "\n"
)
verification_error <- tryCatch({
  stopifnot(
    identical(published_manifest$status, "complete"),
    published_manifest$new_model_count == 194L,
    published_manifest$event_figure_count == 35L,
    length(published_manifest$artifact_md5) == 114L,
    identical(sort(published_files), sort(names(published_manifest$artifact_md5))),
    identical(published_md5, published_manifest$artifact_md5),
    identical(
      published_manifest$source_manifest_md5,
      tools::md5sum(file.path(root, "manifest.rds"))
    ),
    identical(published_manifest$input_md5, tools::md5sum(names(report_input_md5))),
    identical(
      published_manifest$report_code_md5,
      tools::md5sum(names(published_manifest$report_code_md5))
    ),
    grepl("industry ladders", published_html, fixed = TRUE),
    grepl("restricted-four", published_html, fixed = TRUE),
    grepl("注销", published_html, fixed = TRUE),
    grepl("吊销", published_html, fixed = TRUE)
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Extension report verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published verified I1 ladder/event/window report to ", final_root, ".")
