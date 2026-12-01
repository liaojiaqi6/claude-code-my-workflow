# ============================================================
# Latest-ASIF I1 regression release: read-only verifier
# Inputs: output/i1_latest_20261110/results/
# Outputs: Console pass/fail only.
# ============================================================

suppressPackageStartupMessages(library(data.table))
root <- "output/i1_latest_20261110/results"
stopifnot(dir.exists(root))
manifest <- readRDS(file.path(root, "manifest.rds"))
current_runtime <- list(
  r = R.version.string,
  platform = R.version$platform,
  data_table = as.character(packageVersion("data.table")),
  digest = as.character(packageVersion("digest")),
  fixest = as.character(packageVersion("fixest"))
)
plan <- readRDS(file.path(root, "tables", "model_plan.rds"))
metadata <- readRDS(file.path(root, "tables", "metadata.rds"))
coefficients <- readRDS(file.path(root, "tables", "coefficients.rds"))
tests <- readRDS(file.path(root, "tables", "tests.rds"))
samples <- readRDS(file.path(root, "estimation_samples.rds"))

expected_models <- paste0(metadata$model_id, ".rds")
disk_models <- list.files(
  file.path(root, "models"), pattern = "[.]rds$", full.names = FALSE
)
expected_tables <- c(
  "model_plan.rds", "metadata.rds", "coefficients.rds", "tests.rds",
  "transformations.rds"
)
disk_tables <- list.files(
  file.path(root, "tables"), pattern = "[.]rds$", full.names = FALSE
)
model_paths <- file.path(root, "models", names(manifest$model_md5))
model_md5 <- tools::md5sum(model_paths)
names(model_md5) <- basename(model_paths)
table_paths <- file.path(root, "tables", names(manifest$table_md5))
table_md5 <- tools::md5sum(table_paths)
names(table_md5) <- basename(table_paths)
stopifnot(
  identical(manifest$status, "complete"),
  identical(manifest$runtime, current_runtime),
  manifest$model_count == 114L,
  nrow(plan) == 114L,
  nrow(metadata) == 114L,
  !anyDuplicated(plan$model_id),
  !anyDuplicated(metadata$model_id),
  setequal(plan$model_id, metadata$model_id),
  length(manifest$model_md5) == 114L,
  identical(sort(names(manifest$model_md5)), sort(expected_models)),
  identical(sort(disk_models), sort(expected_models)),
  length(manifest$table_md5) == length(expected_tables),
  identical(sort(names(manifest$table_md5)), sort(expected_tables)),
  identical(sort(disk_tables), sort(expected_tables)),
  length(samples) == 114L,
  !anyDuplicated(names(samples)),
  setequal(names(samples), metadata$model_id),
  identical(model_md5, manifest$model_md5),
  identical(table_md5, manifest$table_md5),
  identical(manifest$code_md5, tools::md5sum(names(manifest$code_md5))),
  identical(manifest$input_md5, tools::md5sum(names(manifest$input_md5))),
  all(metadata[dataset == "EXIT", outcome_unit == "percentage_points"]),
  all(coefficients$family_size > 0L),
  all(tests[!is.na(p_value), family_size > 0L])
)

exit_plan <- plan[dataset == "EXIT"]
for (outcome_name in unique(exit_plan$outcome)) {
  for (dynamic_value in c(FALSE, TRUE)) {
    ids <- exit_plan[
      outcome == outcome_name & dynamic == dynamic_value,
      model_id
    ]
    stopifnot(length(ids) == 2L, identical(samples[[ids[1L]]], samples[[ids[2L]]]))
  }
}

for (path in model_paths) {
  payload <- readRDS(path)
  stopifnot(
    identical(payload$signature$source_signature$code_md5, manifest$code_md5),
    identical(payload$signature$source_signature$input_md5, manifest$input_md5),
    identical(payload$signature$source_signature$runtime, manifest$runtime),
    payload$record$metadata$model_id %in% metadata$model_id,
    identical(
      payload$record$sample_rows,
      samples[[payload$record$metadata$model_id]]
    )
  )
}

message("Regression release verification passed: 114 models.")
