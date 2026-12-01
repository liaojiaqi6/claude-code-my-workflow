# Post-estimation guards for script 20; no estimation, source edits or data exports.
# Author: project research workflow / Codex; date: 2026-10-21.
# Input: script-19 and script-20 saved sample membership and aggregate results.
# Output: output/industry_ladder_joint/validation.rds and validation.csv.
library(data.table)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "industry_ladder_joint")
bundle <- readRDS(file.path(out_dir, "results.rds"))
sample_rows <- readRDS(file.path(out_dir, "estimation_samples.rds"))$sample_rows
previous_dir <- file.path("output", "stable_firm_benchmarks")
previous_samples <- readRDS(file.path(previous_dir, "estimation_samples.rds"))$sample_rows
panel <- as.data.table(readRDS(file.path(previous_dir, "stayer_sample.rds")))
checks <- list()

#' Stop on a failed named guard and record a successful check.
#' @param label Test description.
#' @param passed Logical assertions, all required to be true.
#' @return NULL, invisibly.
check_guard <- function(label, passed) {
  if (!isTRUE(all(passed))) stop("Validation failed: ", label)
  checks[[length(checks) + 1L]] <<- data.table(check = label, passed = TRUE)
  invisible(NULL)
}

# 1. Counts, hashes and complete membership ------------------------------------
check_guard("90 model/sample objects and 200 coefficient records",
  length(sample_rows) == 90L && length(bundle$model_paths) == 90L &&
    nrow(bundle$tables$coefficients) == 200L)
check_guard("Earlier sample and result files unchanged",
  identical(bundle$input_hashes, tools::md5sum(names(bundle$input_hashes))))
check_guard("Canonical source files unchanged",
  identical(bundle$source_hashes, tools::md5sum(names(bundle$source_hashes))))
check_guard("All requested regressors have full numerical rank",
  bundle$tables$residualized_design$rank == bundle$tables$residualized_design$terms)
for (test_model_id in names(sample_rows)) {
  used_ids <- sample_rows[[test_model_id]]
  actual <- panel[match(used_ids, source_row)]
  saved <- bundle$tables$model_samples[model_id == test_model_id]
  definition <- saved$definition
  specification <- saved$specification
  groups <- bundle$specifications[[specification]]$groups
  check_guard(paste(test_model_id, "exact row membership and group restriction"),
    !anyNA(actual$source_row) && !anyDuplicated(used_ids) &&
      nrow(actual) == saved$nobs && uniqueN(actual$city) == saved$cities &&
      uniqueN(actual$firm_id) == saved$firms &&
      setequal(unique(actual[[definition]]), groups) &&
      all(is.finite(actual[[saved$outcome]])))
}

# 2. The ladder is nested, but definitions are not artificially equated ----------
for (definition in bundle$definitions) {
  for (outcome in bundle$outcomes) {
    prefix <- paste(definition, outcome, sep = "_")
    full_ids <- previous_samples[[paste0(prefix, "_Both_targets")]]
    for (arm in c("SO2", "COD")) {
      drop_spec <- if (arm == "SO2") "SO2_drop_C" else "COD_drop_S"
      second <- sample_rows[[paste(prefix, drop_spec, sep = "_")]]
      third <- sample_rows[[paste(prefix, paste0(arm, "_exclusive"), sep = "_")]]
      fourth <- sample_rows[[paste(prefix, paste0(arm, "_exclusive_joint"), sep = "_")]]
      check_guard(paste(prefix, arm, "nested rows 1-3 and identical rows 3-4"),
        all(second %in% full_ids) && all(third %in% second) && identical(third, fourth))
    }
    for (spec in c("Full_SO2_three", "Full_COD_three", "Full_six")) {
      check_guard(paste(prefix, spec, "equals earlier full-sample rows"),
        identical(sample_rows[[paste(prefix, spec, sep = "_")]], full_ids))
    }
  }
}

# 3. Aggregate accounting and predeclared restrictions --------------------------
totals <- bundle$tables$estimated_group_support[, .(rows = sum(firm_years)), by = model_id]
check_guard("Group accounting sums to actual model sizes", all(totals$rows ==
  bundle$tables$model_samples$nobs[match(totals$model_id, bundle$tables$model_samples$model_id)]))
check_guard("Broad benchmark has four independent restrictions",
  qr(bundle$restriction_matrices$broad_two_term_restrictions)$rank == 4L)
check_guard("All 50 Wald tests have valid F inference", with(bundle$tables$wald_tests,
  nrow(bundle$tables$wald_tests) == 50L && all(is.finite(f_statistic)) &&
    all(df_denom == 304L) && all(p_value >= 0 & p_value <= 1)))
validation <- rbindlist(checks)
fwrite(validation, file.path(out_dir, "validation.csv"), bom = TRUE)
saveRDS(list(checks = validation, input_hashes = bundle$input_hashes,
             session_info = sessionInfo()), file.path(out_dir, "validation.rds"))
message("Passed ", nrow(validation), " post-estimation guards; no models reestimated.")
