# ============================================================
# Verify prefecture SO2/COD preflight and provisional estimates
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Recheck hashes, table structure, model serialization, and key
#          cross-output identities after the prefecture analysis runs.
# Inputs: output/prefecture_so2_cod/{preflight,estimates}
# Outputs: output/prefecture_so2_cod/verification/*
# ============================================================

suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})

set.seed(42)
output_dir <- file.path("output", "prefecture_so2_cod", "verification")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

preflight_dir <- file.path("output", "prefecture_so2_cod", "preflight")
estimate_dir <- file.path("output", "prefecture_so2_cod", "estimates")

required_paths <- c(
  file.path(preflight_dir, "analysis_panel.rds"),
  file.path(preflight_dir, "preflight_bundle.rds"),
  file.path(preflight_dir, "tables", "input_manifest.csv"),
  file.path(preflight_dir, "tables", "preflight_decision.csv"),
  file.path(preflight_dir, "tables", "support_summary.csv"),
  file.path(estimate_dir, "models", "all_models.rds"),
  file.path(estimate_dir, "tables", "static_coefficients.csv"),
  file.path(estimate_dir, "tables", "event_coefficients.csv"),
  file.path(estimate_dir, "tables", "pretrend_tests.csv"),
  file.path(estimate_dir, "tables", "robustness_coefficients.csv"),
  file.path(estimate_dir, "figures", "joint_event_studies.png"),
  file.path(estimate_dir, "figures", "joint_event_studies_boundary_clean.png"),
  file.path(estimate_dir, "figures", "joint_event_studies_no_top_leverage.png"),
  file.path(estimate_dir, "figures", "joint_static_coefficients.png")
)

checks <- list()
add_check <- function(check, passed, detail) {
  checks[[check]] <<- data.table(
    check,
    passed = isTRUE(passed),
    detail = as.character(detail)
  )
}

add_check(
  "required_outputs_exist",
  all(file.exists(required_paths)) && all(file.info(required_paths)$size > 0),
  paste(sum(file.exists(required_paths)), "of", length(required_paths), "present")
)

manifest <- fread(file.path(preflight_dir, "tables", "input_manifest.csv"))
manifest[, current_md5 := unname(tools::md5sum(path))]
add_check(
  "inputs_unchanged_since_preflight",
  all(manifest$md5 == manifest$current_md5),
  paste(sum(manifest$md5 == manifest$current_md5), "of", nrow(manifest), "hashes match")
)

decision <- fread(file.path(preflight_dir, "tables", "preflight_decision.csv"))
add_check(
  "preflight_authorizes_only_provisional_estimation",
  nrow(decision) == 1L && decision$decision == "CONDITIONAL" &&
    decision$support_gate == "PASS" &&
    decision$provisional_estimation_authorized == TRUE,
  paste(decision$decision, decision$support_gate, sep = "/")
)

support <- fread(file.path(preflight_dir, "tables", "support_summary.csv"))
real_support <- support[sample == "real_gdp_balanced"]
add_check(
  "real_gdp_two_target_support",
  nrow(real_support) == 1L && real_support$residualized_rank == 2L &&
    real_support$standardized_condition_number < 10 &&
    min(unlist(real_support[, .(
      low_so2_low_cod, low_so2_high_cod,
      high_so2_low_cod, high_so2_high_cod
    )])) >= 20L,
  paste(
    "cities", real_support$cities,
    "rank", real_support$residualized_rank,
    "condition", round(real_support$standardized_condition_number, 3)
  )
)

analysis_panel <- as.data.table(readRDS(file.path(preflight_dir, "analysis_panel.rds")))
add_check(
  "analysis_panel_key",
  nrow(analysis_panel) == 2870L &&
    !anyDuplicated(analysis_panel[, .(city_code_2005, year)]) &&
    identical(sort(unique(analysis_panel$year)), 2001:2010),
  paste(nrow(analysis_panel), "rows and", uniqueN(analysis_panel$city_code_2005), "cities")
)

models <- readRDS(file.path(estimate_dir, "models", "all_models.rds"))
model_dir <- file.path(estimate_dir, "models")
add_check(
  "model_bundle",
  length(models) == 60L && all(vapply(models, inherits, logical(1), what = "fixest")),
  paste(length(models), "serialized fixest models")
)
expected_model_files <- c(paste0(names(models), ".rds"), "all_models.rds")
actual_model_files <- list.files(
  model_dir,
  pattern = "[.]rds$",
  full.names = FALSE
)
add_check(
  "exact_model_directory_inventory",
  setequal(actual_model_files, expected_model_files),
  paste(
    length(actual_model_files), "files on disk and",
    length(expected_model_files), "expected"
  )
)

static <- fread(file.path(estimate_dir, "tables", "static_coefficients.csv"))
main_static <- static[specification == "joint" & inference == "cluster_city"]
add_check(
  "main_static_table",
  nrow(main_static) == 12L &&
    all(is.finite(main_static$estimate)) &&
    all(main_static$conf_low <= main_static$estimate) &&
    all(main_static$estimate <= main_static$conf_high),
  paste(nrow(main_static), "joint target-outcome coefficients")
)

events <- fread(file.path(estimate_dir, "tables", "event_coefficients.csv"))
reference <- events[year == 2005L]
primary_events <- events[
  sample == "full_provisional" & inference == "cluster_city"
]
event_year_check <- primary_events[, .(
  years_ok = if (outcome[1] == "gdp_growth") {
    identical(sort(unique(year)), 2002:2010)
  } else {
    identical(sort(unique(year)), 2001:2010)
  }
), by = .(outcome, target)]
add_check(
  "event_table",
  nrow(events) == 708L &&
    uniqueN(events$outcome) == 6L &&
    uniqueN(events$target) == 2L &&
    uniqueN(events$sample) == 3L &&
    uniqueN(events$inference) == 2L &&
    all(event_year_check$years_ok) &&
    nrow(reference) == 72L && all(reference$estimate == 0),
  paste(nrow(events), "rows with", nrow(reference), "explicit reference rows")
)

pretrends <- fread(file.path(estimate_dir, "tables", "pretrend_tests.csv"))
pretrends[, expected_restrictions := fifelse(
  outcome == "gdp_growth",
  fifelse(target == "SO2+COD", 6L, 3L),
  fifelse(target == "SO2+COD", 8L, 4L)
)]
add_check(
  "pretrend_test_structure",
  nrow(pretrends) == 108L &&
    uniqueN(pretrends$sample) == 3L &&
    uniqueN(pretrends$inference) == 2L &&
    all(pretrends$restrictions == pretrends$expected_restrictions) &&
    all(pretrends$p_value >= 0 & pretrends$p_value <= 1),
  paste(nrow(pretrends), "target-specific/joint tests")
)

robustness <- fread(file.path(estimate_dir, "tables", "robustness_coefficients.csv"))
robustness_full <- robustness[
  sample == "full_provisional" & inference == "cluster_city",
  .(outcome, target, robustness_estimate = estimate)
]
static_full <- main_static[, .(outcome, target, static_estimate = estimate)]
identity_check <- merge(static_full, robustness_full,
  by = c("outcome", "target"), all = TRUE
)
add_check(
  "static_robustness_identity",
  nrow(identity_check) == 12L &&
    max(abs(identity_check$static_estimate - identity_check$robustness_estimate)) < 1e-12,
  "full-provisional estimates exactly match across exports"
)

verification <- rbindlist(checks, use.names = TRUE)
fwrite(verification, file.path(output_dir, "verification_checks.csv"), bom = TRUE)
saveRDS(list(
  checks = verification,
  input_manifest = manifest,
  model_names = names(models)
), file.path(output_dir, "verification_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

if (any(!verification$passed)) {
  stop("Verification failed: ", paste(verification[passed == FALSE, check], collapse = ", "))
}
message("PASS: all ", nrow(verification), " prefecture-analysis verification checks passed.")
