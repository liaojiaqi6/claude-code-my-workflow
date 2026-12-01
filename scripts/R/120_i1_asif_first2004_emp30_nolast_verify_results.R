# ============================================================
# Independent verifier: ASIF first2004/emp30/no-last I1 results
# Author: Jiaqi Liao / project research workflow
# Purpose: Verify exact 90-model release, tables, samples, and hashes.
# Inputs: Published first2004/emp30/no-last ASIF results and verified gate.
# Outputs: Console verification only.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(20261112)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
})

same_table <- function(left, right, keys) {
  left <- copy(as.data.table(left))
  right <- copy(as.data.table(right))
  setorderv(left, keys)
  setorderv(right, keys)
  identical(as.data.frame(left), as.data.frame(right))
}

split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]

root <- "output/i1_latest_20261110/asif_first2004_emp30_nolast/results"
data_root <- "Data/derived/i1_latest_asif_20261110/first2004_emp30_nolast"
panel_path <- file.path(data_root, "asif_first2004_emp30_nolast_panel.rds")
gate_manifest_path <- file.path(data_root, "manifest.rds")
base_manifest_path <- "output/i1_latest_20261110/results/manifest.rds"

# 1. Independently reconstruct the scientific contract -------------------

expected_outcomes <- c(
  "ln_employment", "ln_real_output", "ln_real_sales", "asinh_real_profit",
  "asinh_real_va", "ln_real_fixed_capital", "asinh_real_investment",
  "investment_rate_change_w005", "investment_rate_change_raw"
)
expected_outcome_years <- setNames(lapply(expected_outcomes, function(outcome) {
  if (outcome %chin% c(
    "asinh_real_investment", "investment_rate_change_w005",
    "investment_rate_change_raw"
  )) {
    2002:2007
  } else if (outcome == "asinh_real_va") {
    2001:2007
  } else {
    2001:2009
  }
}), expected_outcomes)
expected_paths_six <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L),
  group = rep(c("S", "C", "B"), 2L)
)
expected_paths_four <- expected_paths_six[
  path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")
]
expected_binary_specs <- data.table(
  ladder_stage = rep(c("broad", "drop_other", "exclusive"), each = 2L),
  pollutant = rep(c("SO2", "COD"), 3L),
  groups = c("S+B+C+N", "C+B+S+N", "S+B+N", "C+B+N", "S+N", "C+N"),
  focal_groups = c("S+B", "C+B", "S+B", "C+B", "S", "C")
)
expected_joint_plan <- CJ(
  outcome = expected_outcomes,
  path_model = c("Six", "Four"),
  dynamic = c(FALSE, TRUE),
  sorted = FALSE
)
expected_joint_plan[, `:=`(
  model_type = "Joint",
  ladder_stage = "joint",
  pollutant = "joint",
  groups = "S+C+B+N",
  focal_groups = NA_character_
)]
expected_ladder_plan <- expected_binary_specs[
  rep(seq_len(.N), times = length(expected_outcomes))
]
expected_ladder_plan[, `:=`(
  outcome = rep(expected_outcomes, each = nrow(expected_binary_specs)),
  path_model = NA_character_,
  dynamic = FALSE,
  model_type = "Ladder"
)]
expected_plan <- rbindlist(
  list(expected_joint_plan, expected_ladder_plan), fill = TRUE
)
expected_plan[, model_id := paste(
  "FIRST2004_EMP30_NOLAST", outcome, model_type,
  fifelse(model_type == "Joint", path_model, ladder_stage), pollutant,
  fifelse(dynamic, "event", "static"), sep = "__"
)]
stopifnot(nrow(expected_plan) == 90L, !anyDuplicated(expected_plan$model_id))

expected_coefficient_keys <- rbindlist(lapply(
  seq_len(nrow(expected_plan)),
  function(index) {
    row <- expected_plan[index]
    if (row$model_type == "Ladder") {
      return(data.table(
        model_id = row$model_id,
        term = "ladder_effect",
        path = paste0(tolower(row$pollutant), "_pooled"),
        pollutant = row$pollutant,
        group = row$focal_groups,
        year = NA_integer_
      ))
    }
    paths <- if (row$path_model == "Six") {
      copy(expected_paths_six)
    } else {
      copy(expected_paths_four)
    }
    if (row$dynamic) {
      years <- setdiff(expected_outcome_years[[row$outcome]], 2005L)
      paths <- paths[rep(seq_len(.N), each = length(years))]
      paths[, year := rep(years, times = uniqueN(path))]
      paths[, term := paste0(path, "_y", year)]
    } else {
      paths[, `:=`(year = NA_integer_, term = path)]
    }
    paths[, model_id := row$model_id]
    paths[, .(model_id, term, path, pollutant, group, year)]
  }
))
stopifnot(
  nrow(expected_coefficient_keys) == 754L,
  !anyDuplicated(expected_coefficient_keys, by = c("model_id", "term"))
)

expected_test_keys <- rbindlist(lapply(
  seq_len(nrow(expected_plan[model_type == "Joint"])),
  function(index) {
    row <- expected_plan[model_type == "Joint"][index]
    paths <- if (row$path_model == "Six") {
      expected_paths_six$path
    } else {
      expected_paths_four$path
    }
    test_names <- c(
      "pre_all", "pre_SO2", "pre_COD", "cross_paths_zero",
      if (row$dynamic) paste0("pre_path_", paths) else character()
    )
    data.table(
      model_id = row$model_id,
      test = test_names,
      family_type = fcase(
        test_names == "pre_all", "all_leads",
        test_names %chin% c("pre_SO2", "pre_COD"), "pollutant_leads",
        startsWith(test_names, "pre_path_"), "path_leads",
        default = "cross_paths"
      ),
      outcome = row$outcome,
      path_model = row$path_model,
      dynamic = row$dynamic
    )
  }
))
stopifnot(
  nrow(expected_test_keys) == 234L,
  !anyDuplicated(expected_test_keys, by = c("model_id", "test"))
)

# 2. Load the release and authenticate every byte -------------------------

manifest <- readRDS(file.path(root, "manifest.rds"))
gate_manifest <- readRDS(gate_manifest_path)
base_manifest <- readRDS(base_manifest_path)
expected_input_md5 <- c(
  panel = "a198e9c55a01a26dcd7bd6f764c564bb",
  gate_manifest = "65df64dd8c6a05934858325028cd72bc",
  base_manifest = "76951118d3a85efa4f6fcaca285fddac"
)
plan <- as.data.table(readRDS(file.path(root, "tables", "model_plan.rds")))
metadata <- as.data.table(readRDS(file.path(root, "tables", "metadata.rds")))
coefficients <- as.data.table(readRDS(file.path(root, "tables", "coefficients.rds")))
tests <- as.data.table(readRDS(file.path(root, "tables", "tests.rds")))
contracts <- as.data.table(readRDS(file.path(root, "tables", "sample_contracts.rds")))
comparisons <- as.data.table(readRDS(file.path(root, "tables", "joint_comparisons.rds")))
samples <- readRDS(file.path(root, "estimation_samples.rds"))

stopifnot(
  identical(manifest$status, "complete"),
  identical(
    unname(tools::md5sum(c(panel_path, gate_manifest_path, base_manifest_path))),
    unname(expected_input_md5)
  ),
  identical(gate_manifest$outcomes, expected_outcomes),
  identical(gate_manifest$outcome_years, expected_outcome_years),
  identical(base_manifest$fixed_effects, "city^year + cic2^year + city^cic2"),
  identical(base_manifest$small_sample, manifest$small_sample),
  same_table(plan, expected_plan, "model_id"),
  manifest$model_count == 90L,
  manifest$coefficient_count == 754L,
  manifest$test_count == 234L,
  manifest$sample_contract_count == 18L,
  manifest$comparison_count == 280L,
  nrow(metadata) == 90L,
  nrow(coefficients) == 754L,
  nrow(tests) == 234L,
  nrow(contracts) == 18L,
  nrow(comparisons) == 280L,
  length(samples) == 90L,
  identical(sort(names(samples)), sort(expected_plan$model_id))
)

expected_files <- gsub("\\\\", "/", c(
  "manifest.rds",
  "estimation_samples.rds",
  file.path("models", paste0(expected_plan$model_id, ".rds")),
  file.path("tables", unlist(lapply(
    c("model_plan", "metadata", "coefficients", "tests",
      "sample_contracts", "joint_comparisons"),
    function(name) paste0(name, c(".rds", ".csv"))
  ), use.names = FALSE))
))
actual_files <- gsub("\\\\", "/", list.files(
  root, recursive = TRUE, all.files = TRUE, no.. = TRUE
))
expected_hashed <- setdiff(expected_files, "manifest.rds")
stopifnot(
  length(expected_files) == 104L,
  length(actual_files) == 104L,
  setequal(actual_files, expected_files),
  length(manifest$artifact_md5) == 103L,
  setequal(names(manifest$artifact_md5), expected_hashed),
  !anyNA(manifest$artifact_md5)
)
published_md5 <- tools::md5sum(file.path(root, names(manifest$artifact_md5)))
names(published_md5) <- names(manifest$artifact_md5)
stopifnot(identical(published_md5, manifest$artifact_md5))
stopifnot(
  identical(
    manifest$source_signature$input_md5,
    tools::md5sum(names(manifest$source_signature$input_md5))
  ),
  identical(
    manifest$source_signature$code_md5,
    tools::md5sum(names(manifest$source_signature$code_md5))
  )
)

# 3. Rebuild all cache signatures, tables, samples, and families -----------

panel <- as.data.table(readRDS(panel_path))
stopifnot(
  nrow(panel) == 889731L,
  uniqueN(panel$firm_id) == 132894L,
  uniqueN(panel$city) == 305L,
  uniqueN(panel$cic2) == 30L,
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)])
)
analysis_columns <- unique(c(
  expected_outcomes,
  "SO2Target_10pp", "CODTarget_10pp", "I1", "year", "Post",
  "city", "cic2", "record_id", "firm_id"
))
stopifnot(length(analysis_columns) == 18L, all(analysis_columns %in% names(panel)))
panel[, (setdiff(names(panel), analysis_columns)) := NULL]
invisible(gc(full = TRUE))

rebuilt_records <- vector("list", nrow(expected_plan))
names(rebuilt_records) <- expected_plan$model_id
for (index in seq_len(nrow(expected_plan))) {
  row <- expected_plan[index]
  id <- row$model_id
  years <- expected_outcome_years[[row$outcome]]
  eligible <- panel[year %in% years & is.finite(get(row$outcome))]
  candidate_rows <- if (row$model_type == "Ladder") {
    eligible[I1 %chin% split_groups(row$groups), record_id]
  } else {
    eligible$record_id
  }
  payload <- readRDS(file.path(root, "models", paste0(id, ".rds")))
  record <- payload$record
  expected_signature <- list(
    source_signature = manifest$source_signature,
    plan = as.data.frame(row),
    candidate_rows = length(candidate_rows),
    candidate_rows_md5 = digest(candidate_rows, algo = "md5"),
    years = years,
    fixed_effects = base_manifest$fixed_effects
  )
  expected_terms <- expected_coefficient_keys[model_id == id]
  expected_model_tests <- expected_test_keys[model_id == id]
  observed_terms <- record$coefficients[
    , .(model_id, term, path, pollutant, group, year)
  ]
  observed_tests <- if (nrow(record$tests)) {
    record$tests[, .(model_id, test, family_type)]
  } else {
    data.table(model_id = character(), test = character(), family_type = character())
  }
  stopifnot(
    identical(payload$signature, expected_signature),
    identical(record$sample_rows, samples[[id]]),
    length(record$warnings) == 0L,
    record$metadata$nobs == length(record$sample_rows),
    record$metadata$eligible_rows == length(candidate_rows),
    !anyDuplicated(record$sample_rows),
    all(record$sample_rows %in% candidate_rows),
    all(is.finite(record$coefficients$estimate)),
    all(is.finite(record$coefficients$std_error)),
    all(record$coefficients$std_error > 0),
    same_table(observed_terms, expected_terms, c("model_id", "term")),
    same_table(
      observed_tests,
      expected_model_tests[, .(model_id, test, family_type)],
      c("model_id", "test")
    )
  )
  rebuilt_records[[id]] <- record
  rm(eligible, candidate_rows, payload, record)
}
rm(panel)
invisible(gc(full = TRUE))

rebuilt_metadata <- rbindlist(lapply(rebuilt_records, `[[`, "metadata"), fill = TRUE)
rebuilt_coefficients <- rbindlist(
  lapply(rebuilt_records, `[[`, "coefficients"), fill = TRUE
)
rebuilt_tests <- rbindlist(lapply(rebuilt_records, `[[`, "tests"), fill = TRUE)
rebuilt_metadata[, sample := "first2004_emp30_nolast"]
rebuilt_coefficients <- merge(
  rebuilt_coefficients,
  expected_plan[, .(model_id, outcome, model_type, path_model, ladder_stage,
    pollutant_arm = pollutant, dynamic)],
  by = "model_id", all.x = TRUE, sort = FALSE
)
rebuilt_coefficients[, `:=`(
  family_type = fifelse(dynamic, "event_coefficients", "static_coefficients"),
  family_axis = fifelse(model_type == "Joint", path_model, "Ladder")
)]
rebuilt_coefficients[, family_id := paste(
  "coefficient", "ASIF", "first2004_emp30_nolast", "OLS", family_axis,
  fifelse(dynamic, "event", "static"), sep = "__"
)]
rebuilt_coefficients[, `:=`(
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
), by = family_id]
rebuilt_tests <- merge(
  rebuilt_tests,
  expected_plan[, .(model_id, outcome, path_model, dynamic)],
  by = "model_id", all.x = TRUE, sort = FALSE
)
rebuilt_tests[, family_id := paste(
  "test", "ASIF", "first2004_emp30_nolast", "OLS", path_model,
  fifelse(dynamic, "event", "static"), family_type, sep = "__"
)]
rebuilt_tests[, `:=`(
  family_size = sum(!is.na(p_value)),
  p_holm = p.adjust(p_value, method = "holm")
), by = family_id]

stopifnot(
  same_table(rebuilt_metadata, metadata, "model_id"),
  same_table(rebuilt_coefficients, coefficients, c("model_id", "term")),
  same_table(rebuilt_tests, tests, c("model_id", "test")),
  same_table(
    coefficients[, .(model_id, term, path, pollutant, group, year)],
    expected_coefficient_keys,
    c("model_id", "term")
  ),
  same_table(
    tests[, .(model_id, test, family_type, outcome, path_model, dynamic)],
    expected_test_keys,
    c("model_id", "test")
  )
)

expected_coefficient_family_sizes <- data.table(
  family_id = paste(
    "coefficient", "ASIF", "first2004_emp30_nolast", "OLS",
    c("Six", "Six", "Four", "Four", "Ladder"),
    c("static", "event", "static", "event", "static"), sep = "__"
  ),
  rows = c(54L, 366L, 36L, 244L, 54L)
)
observed_coefficient_family_sizes <- coefficients[, .(rows = .N), by = family_id]
stopifnot(same_table(
  observed_coefficient_family_sizes,
  expected_coefficient_family_sizes,
  "family_id"
))
expected_test_family_sizes <- expected_test_keys[, .(
  rows = .N,
  finite_p = if (unique(family_type) == "cross_paths") {
    if (unique(path_model) == "Six") .N else 0L
  } else if (unique(dynamic)) {
    .N
  } else {
    0L
  }
), by = .(path_model, dynamic, family_type)]
expected_test_family_sizes[, family_id := paste(
  "test", "ASIF", "first2004_emp30_nolast", "OLS", path_model,
  fifelse(dynamic, "event", "static"), family_type, sep = "__"
)]
observed_test_family_sizes <- tests[, .(
  rows = .N,
  finite_p = sum(!is.na(p_value)),
  declared_size = unique(family_size)
), by = family_id]
expected_test_family_sizes[, declared_size := finite_p]
stopifnot(same_table(
  observed_test_family_sizes,
  expected_test_family_sizes[, .(family_id, rows, finite_p, declared_size)],
  "family_id"
))

# 4. Independently rebuild sample and Six/Four comparison contracts --------

rebuilt_contracts <- rbindlist(lapply(expected_outcomes, function(outcome) {
  rbindlist(lapply(c(FALSE, TRUE), function(dynamic) {
    outcome_value <- outcome
    dynamic_value <- dynamic
    ids <- expected_plan[
      model_type == "Joint" &
        get("outcome") == outcome_value &
        get("dynamic") == dynamic_value,
      .(path_model, model_id)
    ]
    six <- samples[[ids[path_model == "Six", model_id]]]
    four <- samples[[ids[path_model == "Four", model_id]]]
    data.table(
      outcome = outcome,
      dynamic = dynamic,
      six_rows = length(six),
      four_rows = length(four),
      same_rows = identical(six, four),
      rows_md5 = digest(six, algo = "md5")
    )
  }))
}))
retained_paths <- c("so2_S", "so2_B", "cod_C", "cod_B")
rebuilt_comparisons <- merge(
  coefficients[
    model_type == "Joint" & path_model == "Six" & path %chin% retained_paths,
    .(outcome, dynamic, path, year, six_estimate = estimate,
      six_std_error = std_error, six_p_value = p_value)
  ],
  coefficients[
    model_type == "Joint" & path_model == "Four",
    .(outcome, dynamic, path, year, four_estimate = estimate,
      four_std_error = std_error, four_p_value = p_value)
  ],
  by = c("outcome", "dynamic", "path", "year"), all = FALSE, sort = FALSE
)
rebuilt_comparisons[, estimate_change := four_estimate - six_estimate]
stopifnot(
  nrow(rebuilt_contracts) == 18L,
  all(rebuilt_contracts$same_rows),
  same_table(rebuilt_contracts, contracts, c("outcome", "dynamic")),
  nrow(rebuilt_comparisons) == 280L,
  !anyDuplicated(rebuilt_comparisons, by = c("outcome", "dynamic", "path", "year")),
  same_table(
    rebuilt_comparisons, comparisons,
    c("outcome", "dynamic", "path", "year")
  )
)

message("First2004/emp30/no-last ASIF result verification passed: 90 models / 754 coefficients / 234 tests.")

