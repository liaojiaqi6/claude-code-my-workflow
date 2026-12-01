# Read-only release guard for the saved CESD OLS presentation results.
# Supplements the independent review without changing or refitting model caches.
results <- readRDS("output/cesd_ols_presentation/results.rds")
prior <- readRDS("output/cesd_zero_missing_steps/results.rds")
prep <- readRDS("output/cesd_zero_missing_steps/preparation.rds")
stopifnot(identical(prior$provenance$panel, prep$panel_hash),
  identical(prior$provenance$inputs, prep$input_hashes),
  identical(results$provenance$inputs, tools::md5sum(names(results$provenance$inputs))),
  identical(results$provenance$code, tools::md5sum(names(results$provenance$code))),
  nrow(results$tables$warnings) == 0L)
reused <- 0L
for (path in results$model_paths) {
  record <- readRDS(path)
  stopifnot(length(record$warnings) == 0L,
    identical(attr(record$covariance, "vcov_type"), "Clustered (city)"),
    identical(attr(record$covariance, "ssc"), results$small_sample))
  if (record$model$reused_static) {
    legacy <- readRDS(file.path("output/cesd_zero_missing_steps/models", basename(path)))
    stopifnot(identical(legacy$signature$provenance, prior$provenance),
      identical(legacy$signature$policy_year, results$policy_year),
      identical(legacy$signature$reference_year, results$reference_year),
      identical(legacy$covariance, record$covariance),
      identical(legacy$sample_rows, record$sample_rows))
    reused <- reused + 1L
  }
}
stopifnot(reused == 160L, length(results$model_paths) == 260L)
message("Release guard passed: provenance, 160 reused samples/covariances, city clustering, ",
  "and zero estimation warnings across all 260 records.")
