# Mandatory scientific-output gate for the frozen script-39 model producer.
# Author: project research workflow / Codex; date: 2026-10-26.
# Rejects nonconvergence, warnings, changed caches, and mismatched membership.
# Run after test_administrative_type_robustness.R --results, before reporting.
library(data.table)
library(fixest)
set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)

#' Reject unverified numerical convergence, including altered cached records.
#' @param record Private model record from the frozen producer.
#' @return One-row aggregate numerical diagnostics.
assert_converged <- function(record) {
  iterations <- record$fit$iterations
  limit <- record$fit$fixef.iter
  stopifnot(!isFALSE(record$fit$convStatus), length(iterations) > 0L,
    all(is.finite(iterations)), length(limit) == 1L, is.finite(limit),
    all(iterations < limit), length(record$warnings) == 0L)
  data.table(model_id = record$model$model_id,
    conv_status = if (is.null(record$fit$convStatus)) "NULL: normal fixest success state" else
      as.character(record$fit$convStatus),
    max_iterations = max(iterations), iteration_limit = limit,
    warning_count = length(record$warnings), convergence_verified = TRUE)
}

out_dir <- "output/administrative_type_robustness_20261026"
bundle_file <- file.path(out_dir, "results.rds")
guard_file <- file.path(out_dir, "guard_tests.rds")
code_files <- c("scripts/R/39_administrative_type_robustness.R",
  "scripts/R/39_administrative_type_verify.R", "scripts/R/test_administrative_type_robustness.R")
code_hashes <- tools::md5sum(code_files)
bundle <- readRDS(bundle_file)
guards <- readRDS(guard_file)
stopifnot(isTRUE(bundle$complete), nrow(guards) >= 750L, all(guards$passed),
  identical(bundle$signature$code, tools::md5sum(names(bundle$signature$code))))
tables <- bundle$tables
cache_index <- tables$model_index
bound_files <- unique(c(bundle_file, guard_file, code_files,
  names(bundle$signature$inputs), cache_index$private_file))
bound_hashes <- tools::md5sum(bound_files)
stopifnot(!anyNA(bound_hashes), identical(bundle$signature$inputs,
  tools::md5sum(names(bundle$signature$inputs))),
  identical(cache_index$md5, unname(tools::md5sum(cache_index$private_file))))
diagnostics <- membership <- list()
panels <- c(ASIF = "Data/derived/industry_2002_20261024/asif_stayer_sample.rds",
  CESD = "Data/derived/industry_2002_20261024/cesd_zero_missing_panel.rds")
excluded <- tables$excluded_jurisdictions$city
for (dataset_name in names(panels)) {
  panel <- as.data.table(readRDS(panels[[dataset_name]]))
  if (dataset_name == "CESD") for (pollutant in c("cod", "so2")) {
    generated <- panel[[paste0(pollutant, "_gen_tons")]]
    panel[, (paste0("ln_", pollutant, "_generated")) :=
      log(fifelse(is.finite(generated) & generated > 0, generated, NA_real_))]
  }
  outcome_names <- bundle$design$outcomes$outcome[bundle$design$outcomes$dataset == dataset_name]
  panel <- panel[, c("source_row", "firm_id", "city", "year", "cic2", outcome_names),
    with = FALSE]
  for (id in tables$model_samples[dataset == dataset_name, model_id]) {
    record <- readRDS(cache_index[model_id == id, private_file])
    stopifnot(identical(record$signature$run, bundle$signature))
    diagnostics[[id]] <- assert_converged(record)
    model <- record$model
    rows <- record$sample_rows
    stopifnot(!anyDuplicated(rows), all(rows %in% panel$source_row), length(rows) == model$nobs)
    actual <- panel[match(rows, source_row)]
    stopifnot(uniqueN(actual$firm_id) == model$firms, uniqueN(actual$city) == model$cities,
      all(c(1100L, 1200L, 3100L, 5000L) %in% actual$city),
      all(is.finite(actual[[model$outcome]])),
      identical(unname(coef(record$fit)), record$coefficients$estimate),
      identical(attr(se(record$fit), "vcov_type"), "Clustered (city)"),
      identical(as.numeric(se(record$fit)), record$coefficients$std_error),
      identical(vcov(record$fit), record$covariance))
    if (model$dynamic) {
      static_id <- sub("_Event$", "_Static", id)
      static <- readRDS(cache_index[model_id == static_id, private_file])
      stopifnot(identical(rows, static$sample_rows))
    }
    if (model$sample == "Restricted") {
      stopifnot(!any(actual$city %in% excluded))
      full_id <- sub("_Restricted_", "_Full_", id, fixed = TRUE)
      full <- readRDS(cache_index[model_id == full_id, private_file])
      full_cities <- panel$city[match(full$sample_rows, panel$source_row)]
      stopifnot(identical(rows, full$sample_rows[!full_cities %in% excluded]))
    }
    membership[[id]] <- data.table(model_id = id, rows = length(rows),
      firms = uniqueN(actual$firm_id), cities = uniqueN(actual$city),
      outcome_finite = TRUE, municipalities_retained = TRUE,
      exact_static_event_membership = if (model$dynamic) TRUE else NA,
      exact_restricted_membership = if (model$sample == "Restricted") TRUE else NA)
  }
  rm(panel, actual, record)
  invisible(gc())
}
diagnostics <- rbindlist(diagnostics)
membership <- rbindlist(membership)
current_protected <- unname(tools::md5sum(tables$preservation$file))
stopifnot(nrow(diagnostics) == 120L, nrow(membership) == 120L,
  !anyNA(current_protected), identical(current_protected, tables$preservation$md5_before),
  identical(bound_hashes, tools::md5sum(bound_files)),
  identical(code_hashes, tools::md5sum(code_files)))
verification <- list(status = "PASS_NUMERICS_MEMBERSHIP_PRESERVATION",
  completed = TRUE, verified_at = format(Sys.time(), tz = "UTC"),
  bound_hashes = bound_hashes, code_hashes = code_hashes,
  diagnostics = diagnostics, membership = membership, guard_tests = nrow(guards),
  protected_files = length(current_protected),
  interpretation = "Implementation verified; inherited identification/reference limits remain")
saveRDS(verification, file.path(out_dir, "verification.rds"))
fwrite(diagnostics, file.path(out_dir, "tables", "convergence_verification.csv"))
fwrite(membership, file.path(out_dir, "tables", "independent_membership_verification.csv"))
message("Verified all 120 numerical fits and memberships; historical files unchanged.")
