# ============================================================
# ASIF I1 estimation: first year <= 2004 and employment >= 30
# Author: Jiaqi Liao / project research workflow
# Purpose: Estimate the approved revised 90-model ASIF-only schedule.
# Inputs: Independently verified first2004/emp30/no-last gate.
# Outputs: Atomic model release with reusable tables and exact samples.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(20261112)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
})
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

arguments <- commandArgs(trailingOnly = TRUE)
resume <- "--resume" %in% arguments
data_root <- "Data/derived/i1_latest_asif_20261110/first2004_emp30_nolast"
panel_path <- file.path(data_root, "asif_first2004_emp30_nolast_panel.rds")
gate_manifest_path <- file.path(data_root, "manifest.rds")
base_manifest_path <- "output/i1_latest_20261110/results/manifest.rds"
output_root <- "output/i1_latest_20261110/asif_first2004_emp30_nolast"
work_root <- file.path(output_root, ".results_work")
final_root <- file.path(output_root, "results")
if (dir.exists(final_root)) stop("Final first2004/emp30/no-last ASIF results already exist.")
if (dir.exists(work_root) && !resume) {
  stop("First2004/emp30/no-last results work directory exists; use --resume or archive it.")
}
dir.create(file.path(work_root, "models"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(work_root, "tables"), recursive = TRUE, showWarnings = FALSE)

# 1. Verified inputs and exact model plan --------------------------------

verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/118_i1_asif_first2004_emp30_nolast_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)
invisible(gc(full = TRUE))

gate_manifest <- readRDS(gate_manifest_path)
base_manifest <- readRDS(base_manifest_path)
fixed_effects <- base_manifest$fixed_effects
small_sample <- base_manifest$small_sample
outcomes <- gate_manifest$outcomes
outcome_years <- gate_manifest$outcome_years
panel <- as.data.table(readRDS(panel_path))
expected_input_md5 <- c(
  panel = "a198e9c55a01a26dcd7bd6f764c564bb",
  gate_manifest = "65df64dd8c6a05934858325028cd72bc",
  base_manifest = "76951118d3a85efa4f6fcaca285fddac"
)
stopifnot(
  identical(
    unname(tools::md5sum(c(panel_path, gate_manifest_path, base_manifest_path))),
    unname(expected_input_md5)
  ),
  nrow(panel) == 889731L,
  uniqueN(panel$firm_id) == 132894L,
  uniqueN(panel$city) == 305L,
  uniqueN(panel$cic2) == 30L,
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)]),
  identical(gate_manifest$tables$strict_sample_flow[.N, rows], 889731L),
  identical(gate_manifest$tables$strict_sample_flow[.N, firms], 132894L)
)
analysis_columns <- unique(c(
  outcomes,
  "SO2Target_10pp", "CODTarget_10pp", "I1", "year", "Post",
  "city", "cic2", "record_id", "firm_id"
))
stopifnot(
  length(analysis_columns) == 18L,
  all(analysis_columns %in% names(panel))
)
panel[, (setdiff(names(panel), analysis_columns)) := NULL]
invisible(gc(full = TRUE))

paths_six <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L),
  group = rep(c("S", "C", "B"), 2L)
)
paths_four <- paths_six[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]
binary_specs <- data.table(
  ladder_stage = rep(c("broad", "drop_other", "exclusive"), each = 2L),
  pollutant = rep(c("SO2", "COD"), 3L),
  groups = c("S+B+C+N", "C+B+S+N", "S+B+N", "C+B+N", "S+N", "C+N"),
  focal_groups = c("S+B", "C+B", "S+B", "C+B", "S", "C")
)

joint_plan <- CJ(
  outcome = outcomes,
  path_model = c("Six", "Four"),
  dynamic = c(FALSE, TRUE),
  sorted = FALSE
)
joint_plan[, `:=`(
  model_type = "Joint",
  ladder_stage = "joint",
  pollutant = "joint",
  groups = "S+C+B+N",
  focal_groups = NA_character_
)]
ladder_plan <- binary_specs[rep(seq_len(.N), times = length(outcomes))]
ladder_plan[, `:=`(
  outcome = rep(outcomes, each = nrow(binary_specs)),
  path_model = NA_character_,
  dynamic = FALSE,
  model_type = "Ladder"
)]
model_plan <- rbindlist(list(joint_plan, ladder_plan), fill = TRUE)
model_plan[, model_id := paste(
  "FIRST2004_EMP30_NOLAST", outcome, model_type,
  fifelse(model_type == "Joint", path_model, ladder_stage),
  pollutant, fifelse(dynamic, "event", "static"), sep = "__"
)]
stopifnot(nrow(model_plan) == 90L, !anyDuplicated(model_plan$model_id))
stopifnot(
  model_plan[model_type == "Joint" & path_model == "Six" & !dynamic, .N] == 9L,
  model_plan[model_type == "Joint" & path_model == "Six" & dynamic, .N] == 9L,
  model_plan[model_type == "Joint" & path_model == "Four" & !dynamic, .N] == 9L,
  model_plan[model_type == "Joint" & path_model == "Four" & dynamic, .N] == 9L,
  model_plan[model_type == "Ladder", .N] == 54L
)

code_paths <- c(
  "scripts/R/119_i1_asif_first2004_emp30_nolast_estimate.R",
  "scripts/R/120_i1_asif_first2004_emp30_nolast_verify_results.R",
  "scripts/R/i1_latest_helpers.R",
  "scripts/R/i1_latest_regression_helpers.R"
)
input_paths <- c(panel_path, gate_manifest_path, base_manifest_path)
source_signature <- list(
  code_md5 = tools::md5sum(code_paths),
  input_md5 = tools::md5sum(input_paths),
  runtime = list(
    r = R.version.string,
    platform = R.version$platform,
    data_table = as.character(packageVersion("data.table")),
    digest = as.character(packageVersion("digest")),
    fixest = as.character(packageVersion("fixest"))
  )
)

# 2. Estimation functions -------------------------------------------------

#' Split a plus-delimited group declaration.
#' @param value Character scalar.
#' @return Character vector.
split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]

#' Fit one static pooled industry-ladder model.
#' @param data Outcome-complete analysis panel.
#' @param plan_row One-row plan.
#' @return Compact auditable record.
fit_ladder <- function(data, plan_row) {
  groups <- split_groups(plan_row$groups)
  focal <- split_groups(plan_row$focal_groups)
  required_columns <- unique(c(
    plan_row$outcome, "SO2Target_10pp", "CODTarget_10pp", "I1", "year",
    "Post", "city", "cic2", "record_id", "firm_id"
  ))
  value <- data[I1 %chin% groups, ..required_columns]
  target <- paste0(plan_row$pollutant, "Target_10pp")
  value[, ladder_effect :=
    get(target) * Post * as.integer(I1 %chin% focal)]
  warnings <- character()
  fit <- withCallingHandlers({
    feols(
      as.formula(paste(plan_row$outcome, "~ ladder_effect |", fixed_effects)),
      data = value,
      vcov = ~city,
      ssc = small_sample,
      fixef.rm = "singletons",
      fixef.tol = 1e-8,
      fixef.iter = 10000,
      notes = FALSE,
      data.save = FALSE,
      mem.clean = TRUE
    )
  }, warning = function(condition) {
    warnings <<- c(warnings, conditionMessage(condition))
    invokeRestart("muffleWarning")
  })
  stopifnot(
    identical(names(coef(fit)), "ladder_effect"),
    is.null(fit$collin.var),
    all(is.finite(coef(fit))),
    all(is.finite(se(fit))),
    all(se(fit) > 0)
  )
  used <- obs(fit)
  table <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(table, c("term", "estimate", "std_error", "statistic", "p_value"))
  interval <- confint(fit)
  table[, `:=`(
    conf_low = interval[, 1L],
    conf_high = interval[, 2L],
    path = paste0(tolower(plan_row$pollutant), "_pooled"),
    pollutant = plan_row$pollutant,
    group = plan_row$focal_groups,
    year = NA_integer_
  )]
  list(
    metadata = data.table(
      model_id = plan_row$model_id,
      outcome = plan_row$outcome,
      model_type = "Ladder",
      path_model = NA_character_,
      ladder_stage = plan_row$ladder_stage,
      pollutant_arm = plan_row$pollutant,
      dynamic = FALSE,
      eligible_rows = nrow(value),
      nobs = nobs(fit),
      firms = uniqueN(value$firm_id[used]),
      cities = uniqueN(value$city[used]),
      industries = uniqueN(value$cic2[used]),
      first_year = min(value$year[used]),
      last_year = max(value$year[used]),
      fixed_effect_rows_removed = nrow(value) - nobs(fit)
    ),
    coefficients = table,
    tests = data.table(),
    sample_rows = value$record_id[used],
    covariance = vcov(fit),
    warnings = warnings
  )
}

#' Estimate one scheduled model and publish an atomic cache.
#' @param plan_row One-row model plan.
#' @return Compact model record.
run_model <- function(plan_row) {
  years <- outcome_years[[plan_row$outcome]]
  eligible <- panel[
    year %in% years & is.finite(get(plan_row$outcome))
  ]
  candidate_rows <- if (plan_row$model_type == "Ladder") {
    eligible[I1 %chin% split_groups(plan_row$groups), record_id]
  } else {
    eligible$record_id
  }
  signature <- list(
    source_signature = source_signature,
    plan = as.data.frame(plan_row),
    candidate_rows = length(candidate_rows),
    candidate_rows_md5 = digest(candidate_rows, algo = "md5"),
    years = years,
    fixed_effects = fixed_effects
  )
  file <- file.path(work_root, "models", paste0(plan_row$model_id, ".rds"))
  if (resume && file.exists(file)) {
    payload <- readRDS(file)
    stopifnot(identical(payload$signature, signature))
    return(payload$record)
  }
  record <- if (plan_row$model_type == "Ladder") {
    fit_ladder(eligible, plan_row)
  } else {
    paths <- if (plan_row$path_model == "Six") paths_six else paths_four
    value <- fit_i1_model(
      data = eligible,
      outcome = plan_row$outcome,
      paths = paths,
      dynamic = plan_row$dynamic,
      model_id = plan_row$model_id,
      row_id = "record_id",
      firm_id = "firm_id",
      estimator = "OLS",
      fixed_effects = fixed_effects,
      small_sample = small_sample
    )
    value$metadata[, `:=`(
      model_type = "Joint",
      path_model = plan_row$path_model,
      ladder_stage = "joint",
      pollutant_arm = "joint"
    )]
    value
  }
  record$coefficients[, model_id := plan_row$model_id]
  if (nrow(record$tests)) record$tests[, model_id := plan_row$model_id]
  payload <- list(signature = signature, record = record)
  temporary <- tempfile(".model_", tmpdir = dirname(file), fileext = ".rds")
  saveRDS(payload, temporary)
  stopifnot(identical(readRDS(temporary)$signature, signature))
  if (!file.rename(temporary, file)) stop("Failed to publish model: ", plan_row$model_id)
  record
}

# 3. Run and aggregate the exact schedule ---------------------------------

records <- vector("list", nrow(model_plan))
message("Estimating the approved 90-model first2004/emp30/no-last ASIF schedule.")
for (index in seq_len(nrow(model_plan))) {
  records[[index]] <- run_model(model_plan[index])
}
message("Completed the approved 90-model first2004/emp30/no-last ASIF schedule.")
names(records) <- model_plan$model_id

metadata <- rbindlist(lapply(records, `[[`, "metadata"), fill = TRUE)
coefficients <- rbindlist(lapply(records, `[[`, "coefficients"), fill = TRUE)
tests <- rbindlist(lapply(records, `[[`, "tests"), fill = TRUE)
samples <- lapply(records, `[[`, "sample_rows")
warnings <- unlist(lapply(records, `[[`, "warnings"), use.names = FALSE)
stopifnot(
  nrow(metadata) == 90L,
  nrow(coefficients) == 754L,
  length(samples) == 90L,
  length(warnings) == 0L,
  all(is.finite(coefficients$estimate)),
  all(is.finite(coefficients$std_error)),
  all(coefficients$std_error > 0)
)

metadata[, sample := "first2004_emp30_nolast"]
coefficients <- merge(
  coefficients,
  model_plan[, .(model_id, outcome, model_type, path_model, ladder_stage,
    pollutant_arm = pollutant, dynamic)],
  by = "model_id",
  all.x = TRUE,
  sort = FALSE
)
coefficients[, `:=`(
  family_type = fifelse(dynamic, "event_coefficients", "static_coefficients"),
  family_axis = fifelse(model_type == "Joint", path_model, "Ladder")
)]
coefficients[, family_id := paste(
  "coefficient", "ASIF", "first2004_emp30_nolast", "OLS", family_axis,
  fifelse(dynamic, "event", "static"), sep = "__"
)]
coefficients[, `:=`(
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
), by = family_id]
if (nrow(tests)) {
  tests <- merge(
    tests,
    model_plan[, .(model_id, outcome, path_model, dynamic)],
    by = "model_id",
    all.x = TRUE,
    sort = FALSE
  )
  tests[, family_id := paste(
    "test", "ASIF", "first2004_emp30_nolast", "OLS", path_model,
    fifelse(dynamic, "event", "static"), family_type, sep = "__"
  )]
  tests[, `:=`(
    family_size = sum(!is.na(p_value)),
    p_holm = p.adjust(p_value, method = "holm")
  ), by = family_id]
}
expected_coefficient_families <- data.table(
  family_id = paste(
    "coefficient", "ASIF", "first2004_emp30_nolast", "OLS",
    c("Six", "Six", "Four", "Four", "Ladder"),
    c("static", "event", "static", "event", "static"), sep = "__"
  ),
  expected_size = c(54L, 366L, 36L, 244L, 54L)
)
observed_coefficient_families <- coefficients[, .N, by = family_id]
setnames(observed_coefficient_families, "N", "expected_size")
stopifnot(identical(
  as.data.frame(observed_coefficient_families[order(family_id)]),
  as.data.frame(expected_coefficient_families[order(family_id)])
))
stopifnot(nrow(tests) == 234L)

# Exact full-six/four row equality for every outcome and static/event pair.
sample_contracts <- rbindlist(lapply(outcomes, function(outcome) {
  rbindlist(lapply(c(FALSE, TRUE), function(dynamic) {
    outcome_value <- outcome
    dynamic_value <- dynamic
    ids <- model_plan[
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
stopifnot(nrow(sample_contracts) == 18L, all(sample_contracts$same_rows))

retained_paths <- c("so2_S", "so2_B", "cod_C", "cod_B")
joint_comparisons <- merge(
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
  by = c("outcome", "dynamic", "path", "year"),
  all = FALSE,
  sort = FALSE
)
joint_comparisons[, estimate_change := four_estimate - six_estimate]
stopifnot(nrow(joint_comparisons) == 280L)

# 4. Export, seal, and transactionally publish ----------------------------

table_objects <- list(
  model_plan = model_plan,
  metadata = metadata,
  coefficients = coefficients,
  tests = tests,
  sample_contracts = sample_contracts,
  joint_comparisons = joint_comparisons
)
for (name in names(table_objects)) {
  saveRDS(table_objects[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(table_objects[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(samples, file.path(work_root, "estimation_samples.rds"))

model_files <- file.path(work_root, "models", paste0(model_plan$model_id, ".rds"))
artifact_files <- c(
  file.path("models", basename(model_files)),
  "estimation_samples.rds",
  file.path("tables", unlist(lapply(names(table_objects), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE))
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- gsub("\\\\", "/", artifact_files)
manifest <- list(
  version = "i1_asif_first2004_emp30_nolast_results_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  source_signature = source_signature,
  fixed_effects = fixed_effects,
  small_sample = small_sample,
  model_count = 90L,
  coefficient_count = nrow(coefficients),
  test_count = nrow(tests),
  sample_contract_count = nrow(sample_contracts),
  comparison_count = nrow(joint_comparisons),
  artifact_md5 = artifact_md5,
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
rm(panel, records)
invisible(gc(full = TRUE))

if (!file.rename(work_root, final_root)) stop("Failed to publish first2004/emp30/no-last results.")
verification_error <- tryCatch({
  environment <- new.env(parent = globalenv())
  sys.source(
    "scripts/R/120_i1_asif_first2004_emp30_nolast_verify_results.R",
    envir = environment,
    keep.source = FALSE
  )
  rm(environment)
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  stopifnot(file.rename(final_root, work_root))
  stop(
    "First2004/emp30/no-last results verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published and verified 90 first2004/emp30/no-last ASIF models to ", final_root, ".")

