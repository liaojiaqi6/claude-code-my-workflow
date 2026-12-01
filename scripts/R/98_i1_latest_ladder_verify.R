# ============================================================
# Latest-ASIF I1 ladder/event extension: read-only verifier
# Inputs: output/i1_latest_20261110/ladder_events_windows/
# Outputs: Console pass/fail only.
# ============================================================

suppressPackageStartupMessages(library(data.table))
root <- "output/i1_latest_20261110/ladder_events_windows"
stopifnot(dir.exists(root))
manifest <- readRDS(file.path(root, "manifest.rds"))
plan <- readRDS(file.path(root, "tables", "model_plan.rds"))
metadata <- readRDS(file.path(root, "tables", "metadata.rds"))
coefficients <- readRDS(file.path(root, "tables", "coefficients.rds"))
tests <- readRDS(file.path(root, "tables", "tests.rds"))
design <- readRDS(file.path(root, "tables", "design_diagnostics.rds"))
contracts <- readRDS(file.path(root, "tables", "sample_contracts.rds"))
comparisons <- readRDS(file.path(root, "tables", "retained_comparisons.rds"))
restrictions <- readRDS(file.path(root, "tables", "restriction_tests.rds"))
transformations <- readRDS(file.path(root, "tables", "transformations.rds"))
samples <- readRDS(file.path(root, "estimation_samples.rds"))

expected_models <- paste0(plan$model_id, ".rds")
disk_models <- list.files(
  file.path(root, "models"),
  pattern = "[.]rds$",
  full.names = FALSE
)
expected_tables <- paste0(c(
  "model_plan", "metadata", "coefficients", "tests", "design_diagnostics",
  "sample_contracts", "retained_comparisons", "restriction_tests",
  "transformations"
), ".rds")
disk_tables <- list.files(
  file.path(root, "tables"),
  pattern = "[.]rds$",
  full.names = FALSE
)
expected_csv <- sub("[.]rds$", ".csv", expected_tables)
disk_csv <- list.files(
  file.path(root, "tables"),
  pattern = "[.]csv$",
  full.names = FALSE
)
model_paths <- file.path(root, "models", names(manifest$model_md5))
model_md5 <- tools::md5sum(model_paths)
names(model_md5) <- basename(model_paths)
table_paths <- file.path(root, "tables", names(manifest$table_md5))
table_md5 <- tools::md5sum(table_paths)
names(table_md5) <- basename(table_paths)
table_csv_paths <- file.path(root, "tables", names(manifest$table_csv_md5))
table_csv_md5 <- tools::md5sum(table_csv_paths)
names(table_csv_md5) <- basename(table_csv_paths)
base_model_paths <- file.path(
  "output/i1_latest_20261110/results/models",
  names(manifest$full_reference_md5)
)
full_reference_md5 <- tools::md5sum(base_model_paths)
names(full_reference_md5) <- basename(base_model_paths)

stopifnot(
  identical(manifest$status, "complete"),
  manifest$model_count == 194L,
  nrow(plan) == 194L,
  nrow(metadata) == 194L,
  nrow(coefficients) == 806L,
  nrow(tests) == 252L,
  nrow(design) == 194L,
  nrow(contracts) == 44L,
  nrow(comparisons) == 656L,
  nrow(restrictions) == 132L,
  uniqueN(plan[model_type == "Joint", full_reference_id]) == 44L,
  !anyDuplicated(plan$model_id),
  !anyDuplicated(metadata$model_id),
  setequal(plan$model_id, metadata$model_id),
  length(manifest$model_md5) == 194L,
  identical(sort(names(manifest$model_md5)), sort(expected_models)),
  identical(sort(disk_models), sort(expected_models)),
  length(samples) == 194L,
  !anyDuplicated(names(samples)),
  setequal(names(samples), metadata$model_id),
  identical(sort(names(manifest$table_md5)), sort(expected_tables)),
  identical(sort(disk_tables), sort(expected_tables)),
  identical(sort(names(manifest$table_csv_md5)), sort(expected_csv)),
  identical(sort(disk_csv), sort(expected_csv)),
  identical(model_md5, manifest$model_md5),
  identical(table_md5, manifest$table_md5),
  identical(table_csv_md5, manifest$table_csv_md5),
  identical(full_reference_md5, manifest$full_reference_md5),
  identical(
    sort(names(manifest$full_reference_md5)),
    sort(paste0(unique(plan[model_type == "Joint", full_reference_id]), ".rds"))
  ),
  identical(manifest$code_md5, tools::md5sum(names(manifest$code_md5))),
  identical(manifest$input_md5, tools::md5sum(names(manifest$input_md5))),
  all(c(
    "Data/derived/i1_latest_asif_20261110/exit_risk_panel.rds",
    "Data/derived/i1_latest_asif_20261110/exit_estimation_rows.rds",
    "output/i1_latest_20261110/gate2/exit_window_support.rds"
  ) %chin% names(manifest$input_md5)),
  all(metadata$groups_expected == metadata$groups_observed),
  uniqueN(design$model_id) == 194L,
  setequal(design$model_id, plan$model_id),
  all(design$design_rank == design$design_columns),
  all(is.finite(design$smallest_singular_value)),
  all(design$smallest_singular_value > 0),
  all(is.finite(design$condition_number)),
  uniqueN(contracts$model_id) == 44L,
  setequal(contracts$model_id, plan[model_type == "Joint", model_id]),
  all(contracts[estimator == "OLS", identical_order & same_set]),
  uniqueN(comparisons$model_id) == 44L,
  setequal(comparisons$model_id, plan[model_type == "Joint", model_id]),
  !anyDuplicated(comparisons[, .(model_id, term)]),
  uniqueN(restrictions$model_id) == 44L,
  setequal(restrictions$model_id, plan[model_type == "Joint", model_id]),
  !anyDuplicated(restrictions[, .(model_id, test)]),
  identical(
    sort(unique(restrictions$test)),
    sort(c(
      "omitted_cross_paths_zero", "both_equals_exclusive", "retained_paths_zero"
    ))
  ),
  all(coefficients$family_size > 0L),
  !anyDuplicated(coefficients[, .(model_id, term)]),
  all(coefficients$p_holm >= coefficients$p_value),
  all(tests[!is.na(p_value), family_size > 0L]),
  !anyDuplicated(tests[, .(model_id, test)]),
  all(tests[!is.na(p_value), p_holm >= p_value]),
  all(restrictions$restrictions > 0L),
  all(restrictions$p_holm >= restrictions$p_value),
  all(is.finite(comparisons$full_estimate)),
  all(is.finite(comparisons$four_estimate)),
  nrow(transformations) == 2L
)

for (path in model_paths) {
  payload <- readRDS(path)
  model_id <- payload$record$metadata$model_id
  stopifnot(
    identical(payload$signature$source_signature$code_md5, manifest$code_md5),
    identical(payload$signature$source_signature$input_md5, manifest$input_md5),
    identical(payload$signature$source_signature$runtime, manifest$runtime),
    model_id %in% metadata$model_id,
    identical(payload$record$sample_rows, samples[[model_id]]),
    length(payload$record$sample_rows) == payload$record$metadata$nobs,
    !anyDuplicated(payload$record$sample_rows)
  )
}

# Existing EXIT W1-W5 outcomes must remain nested and use identical rows.
base_root <- "output/i1_latest_20261110/results"
base_plan <- readRDS(file.path(base_root, "tables", "model_plan.rds"))
base_samples <- readRDS(file.path(base_root, "estimation_samples.rds"))
exit_rows <- readRDS("Data/derived/i1_latest_asif_20261110/exit_estimation_rows.rds")
exit_risk <- as.data.table(readRDS(
  "Data/derived/i1_latest_asif_20261110/exit_risk_panel.rds"
))
exit_support <- readRDS(
  "output/i1_latest_20261110/gate2/exit_window_support.rds"
)
for (prefix in c("admin", "cancel", "revoke")) {
  outcomes <- paste0(prefix, "_exit_w", 1:5)
  stopifnot(all(vapply(outcomes[-1L], function(outcome) {
    identical(exit_rows[[outcome]], exit_rows[[outcomes[1L]]])
  }, logical(1))))
  component_rows <- exit_rows[[outcomes[1L]]]
  values <- exit_risk[match(component_rows, transition_id), ..outcomes]
  stopifnot(
    nrow(values) == length(component_rows),
    !anyNA(values),
    all(as.matrix(values) %in% c(0, 1)),
    all(values[[outcomes[1L]]] <= values[[outcomes[2L]]]),
    all(values[[outcomes[2L]]] <= values[[outcomes[3L]]]),
    all(values[[outcomes[3L]]] <= values[[outcomes[4L]]]),
    all(values[[outcomes[4L]]] <= values[[outcomes[5L]]])
  )
  support_rows <- exit_support[outcome %chin% outcomes][match(outcomes, outcome)]
  stopifnot(
    identical(support_rows$outcome, outcomes),
    identical(as.integer(colSums(values)), support_rows$events)
  )
  for (path_model_name in c("Six", "Four")) {
    for (dynamic_value in c(FALSE, TRUE)) {
      ids <- base_plan[
        dataset == "EXIT" & outcome %chin% outcomes &
          path_model == path_model_name & dynamic == dynamic_value,
        model_id
      ]
      stopifnot(length(ids) == 5L)
      reference_rows <- base_samples[[ids[1L]]]
      stopifnot(all(vapply(ids[-1L], function(model_id) {
        identical(reference_rows, base_samples[[model_id]])
      }, logical(1))))
    }
  }
}

message("I1 ladder/event extension verification passed: 194 models.")
