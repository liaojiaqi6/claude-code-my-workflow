# ============================================================
# Verify prefecture government tradeoff analysis
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Recheck output completeness, panel uniqueness, model counts, and
#          labeling safeguards for the current-data tradeoff package.
# Inputs: output/prefecture_so2_cod/tradeoff_current_v2/*
# Outputs: output/prefecture_so2_cod/tradeoff_current_v2/verification/*
# ============================================================

suppressPackageStartupMessages({
  library(data.table)
})

set.seed(42)
options(stringsAsFactors = FALSE)

analysis_dir <- file.path("output", "prefecture_so2_cod", "tradeoff_current_v2")
model_dir <- file.path(analysis_dir, "models")
table_dir <- file.path(analysis_dir, "tables")
figure_dir <- file.path(analysis_dir, "figures")
verification_dir <- file.path(analysis_dir, "verification")
dir.create(verification_dir, recursive = TRUE, showWarnings = FALSE)

required_files <- c(
  file.path(analysis_dir, "tradeoff_analysis_panel.rds"),
  file.path(analysis_dir, "tradeoff_estimate_bundle.rds"),
  file.path(model_dir, "all_models.rds"),
  file.path(table_dir, "coverage_by_year.csv"),
  file.path(table_dir, "estimation_samples.csv"),
  file.path(table_dir, "static_coefficients.csv"),
  file.path(table_dir, "event_coefficients.csv"),
  file.path(table_dir, "pretrend_tests.csv"),
  file.path(table_dir, "heterogeneity_coefficients.csv"),
  file.path(table_dir, "heterogeneity_event_coefficients.csv"),
  file.path(table_dir, "heterogeneity_pretrend_tests.csv"),
  file.path(table_dir, "wastewater_sensitivity_coefficients.csv"),
  file.path(table_dir, "city_outcome_support.csv"),
  file.path(table_dir, "scientific_gates.csv"),
  file.path(table_dir, "run_manifest.csv"),
  file.path(table_dir, "model_inventory.csv"),
  file.path(table_dir, "main_joint_static.html"),
  file.path(table_dir, "main_joint_static.tex"),
  file.path(figure_dir, "current_response_vector.png"),
  file.path(figure_dir, "current_response_vector.pdf"),
  file.path(figure_dir, "current_response_vector.rds"),
  file.path(figure_dir, "current_outcome_event_studies.png"),
  file.path(figure_dir, "current_outcome_event_studies.pdf"),
  file.path(figure_dir, "current_outcome_event_studies.rds")
)

panel <- readRDS(file.path(analysis_dir, "tradeoff_analysis_panel.rds"))
models <- readRDS(file.path(model_dir, "all_models.rds"))
outcomes <- fread(file.path(table_dir, "outcome_dictionary.csv"))
samples <- fread(file.path(table_dir, "estimation_samples.csv"))
static <- fread(file.path(table_dir, "static_coefficients.csv"))
events <- fread(file.path(table_dir, "event_coefficients.csv"))
pretrends <- fread(file.path(table_dir, "pretrend_tests.csv"))
heterogeneity <- fread(file.path(table_dir, "heterogeneity_coefficients.csv"))
heterogeneity_events <- fread(file.path(
  table_dir, "heterogeneity_event_coefficients.csv"
))
heterogeneity_pretrends <- fread(file.path(
  table_dir, "heterogeneity_pretrend_tests.csv"
))
wastewater_sensitivities <- fread(file.path(
  table_dir, "wastewater_sensitivity_coefficients.csv"
))
support <- fread(file.path(table_dir, "city_outcome_support.csv"))
model_inventory <- fread(file.path(table_dir, "model_inventory.csv"))
scientific_gates <- fread(file.path(table_dir, "scientific_gates.csv"))
warnings <- fread(file.path(table_dir, "measurement_warnings.csv"))

actual_model_files <- sort(basename(list.files(
  model_dir, pattern = "\\.rds$", full.names = TRUE
)))
expected_model_files <- sort(c(model_inventory$file, "all_models.rds"))

checks <- data.table(
  check = c(
    "required files exist and are nonempty",
    "analysis panel has 2,870 unique city-years",
    "four outcome definitions are present",
    "all outcomes have pre and post observations",
    "83 named model objects are serialized",
    "model directory exactly matches serialized inventory",
    "primary samples enforce two pre and two post observations",
    "main static coefficient grid is complete",
    "event coefficients contain 2005 references",
    "lead-test grid is complete",
    "heterogeneity coefficient grid is complete",
    "heterogeneity event references are complete",
    "heterogeneity lead-test grid is complete",
    "wastewater sensitivity grid is complete",
    "scientific gates explicitly deny causal publication use",
    "all reported coefficient values are finite",
    "industrial tax proxies are not labeled retained revenue",
    "open measurement and causal warnings are preserved"
  ),
  passed = c(
    all(file.exists(required_files)) && all(file.info(required_files)$size > 0),
    nrow(panel) == 2870L &&
      !anyDuplicated(panel[, c("city_code_2005", "year")]),
    nrow(outcomes) == 4L && uniqueN(outcomes$outcome) == 4L,
    nrow(samples) == 4L &&
      all(samples$pre_observations > 0) && all(samples$post_observations > 0),
    length(models) == 83L && !anyDuplicated(names(models)),
    identical(actual_model_files, expected_model_files) &&
      identical(sort(names(models)), sort(model_inventory$model)),
    support[balanced_support == TRUE, all(n_pre >= 2L & n_post >= 2L)] &&
      all(samples$cities == samples$cities_with_two_pre_two_post),
    nrow(static[
      sample == "balanced_support_provisional" & inference == "cluster_city"
    ]) == 8L,
    events[
      sample == "balanced_support_provisional" &
        inference == "cluster_city" & year == 2005L,
      .N
    ] == 8L,
    nrow(pretrends[
      sample == "balanced_support_provisional" & inference == "cluster_city"
    ]) == 12L,
    nrow(heterogeneity[
      sample == "balanced_support_provisional" & inference == "cluster_city"
    ]) == 16L,
    nrow(heterogeneity_events[
      sample == "balanced_support_provisional" &
        inference == "cluster_city" & year == 2005L
    ]) == 16L,
    nrow(heterogeneity_pretrends[
      sample == "balanced_support_provisional" & inference == "cluster_city"
    ]) == 24L,
    nrow(wastewater_sensitivities[inference == "cluster_city"]) == 6L,
    nrow(scientific_gates) == 5L &&
      scientific_gates[
        gate == "causal_publication_authorized", passed
      ] == all(scientific_gates[
        gate != "causal_publication_authorized", passed
      ]) &&
      scientific_gates[gate == "causal_publication_authorized", status] == "NO",
    all(is.finite(static$estimate)) &&
      all(is.finite(static$std_error)) &&
      all(is.finite(heterogeneity$estimate)) &&
      all(is.finite(heterogeneity$std_error)),
    all(grepl("not retained fiscal revenue", outcomes$status[outcomes$family == "Economic/tax base"])),
    all(c("OPEN", "CONDITIONAL") %in% warnings$status)
  )
)

fwrite(
  checks,
  file.path(verification_dir, "verification_checks.csv"),
  bom = TRUE
)
verification_summary <- data.table(
  dimension = c("mechanical_completeness", "scientific_approval"),
  status = c(
    if (all(checks$passed)) "PASS" else "FAIL",
    if (scientific_gates[
      gate == "causal_publication_authorized", passed
    ]) "PASS" else "FAIL"
  ),
  interpretation = c(
    "Files, models, tables, figures, provenance, and declared checks are complete.",
    "Causal/publication use requires every scientific gate to pass."
  )
)
fwrite(
  verification_summary,
  file.path(verification_dir, "verification_summary.csv"),
  bom = TRUE
)
saveRDS(list(
  checks = checks,
  files = data.table(
    path = required_files,
    exists = file.exists(required_files),
    size = file.info(required_files)$size
  )
), file.path(verification_dir, "verification_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(verification_dir, "session_info.txt"))

if (!all(checks$passed)) {
  print(checks[passed == FALSE])
  stop("Tradeoff analysis verification failed.")
}

message(
  "Mechanical verification passed: ", nrow(checks), "/", nrow(checks),
  "; scientific approval: ",
  verification_summary[dimension == "scientific_approval", status], "."
)
