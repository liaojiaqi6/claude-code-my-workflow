# ============================================================
# Strict-ASIF COD ladder event-study estimation
# Author: Jiaqi Liao / project research workflow
# Purpose: Estimate broad, drop-other, and exclusive COD event ladders.
# Inputs: Authenticated strict ASIF panel and accepted I1 design manifest.
# Outputs: Six versioned models, reusable tables, exact samples, manifest.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(42)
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
helper_path <- "scripts/R/i1_latest_regression_helpers.R"

panel_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/",
  "asif_strict_2004_panel.rds"
)
gate_manifest_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/manifest.rds"
)
base_manifest_path <- "output/i1_latest_20261110/results/manifest.rds"
delivery_root <-
  "output/i1_latest_20261110/asif_cod_ladder_events_20261112"
work_root <- file.path(delivery_root, ".phase1_work")
final_root <- file.path(delivery_root, "phase1")
if (dir.exists(final_root)) stop("Final COD ladder event release exists.")
if (dir.exists(work_root)) stop("COD ladder event work directory exists.")
dir.create(file.path(work_root, "models"), recursive = TRUE)
dir.create(file.path(work_root, "tables"), recursive = TRUE)

input_paths <- c(
  panel = panel_path,
  gate_manifest = gate_manifest_path,
  base_manifest = base_manifest_path
)
expected_input_md5 <- c(
  panel = "0cb6c57cdb7b61e693501ac55d5a44a0",
  gate_manifest = "e4df01e843719c20902e1e7aaea3b71e",
  base_manifest = "76951118d3a85efa4f6fcaca285fddac"
)
observed_input_md5 <- unname(tools::md5sum(input_paths))
stopifnot(identical(observed_input_md5, unname(expected_input_md5)))

gate_manifest <- readRDS(gate_manifest_path)
base_manifest <- readRDS(base_manifest_path)
panel <- as.data.table(readRDS(panel_path))
expected_helper_md5 <- unname(
  base_manifest$code_md5[helper_path]
)
stopifnot(
  identical(gate_manifest$status, "gate_complete; no_regressions_run"),
  identical(base_manifest$status, "complete"),
  nrow(panel) == 821206L,
  uniqueN(panel$firm_id) == 118616L,
  uniqueN(panel$city) == 305L,
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)]),
  identical(sort(unique(panel$year)), 2001:2009),
  identical(sort(unique(panel$I1)), c("B", "C", "N", "S")),
  length(expected_helper_md5) == 1L,
  !is.na(expected_helper_md5),
  identical(unname(tools::md5sum(helper_path)), expected_helper_md5)
)
source(helper_path, encoding = "UTF-8")
fixed_effects <- base_manifest$fixed_effects
small_sample <- base_manifest$small_sample
stopifnot(
  identical(fixed_effects, "city^year + cic2^year + city^cic2"),
  identical(small_sample$K.adj, TRUE),
  identical(small_sample$G.adj, TRUE)
)

# 1. Exact model plan ----------------------------------------------------

specifications <- data.table(
  ladder_stage = c("broad", "drop_other", "exclusive"),
  groups = c("C+B+S+N", "C+B+N", "C+N"),
  focal_groups = c("C+B", "C+B", "C"),
  comparison = c("C+B vs S+N", "C+B vs N", "C vs N")
)
outcomes <- c("ln_real_output", "ln_real_sales")
model_plan <- specifications[rep(seq_len(.N), times = length(outcomes))]
model_plan[, outcome := rep(outcomes, each = nrow(specifications))]
model_plan[, `:=`(
  pollutant = "COD",
  dynamic = TRUE,
  reference_year = 2005L,
  model_id = paste(
    "STRICT2004_CODLADDER", outcome, ladder_stage, "event", sep = "__"
  )
)]
stopifnot(
  nrow(model_plan) == 6L,
  !anyDuplicated(model_plan$model_id),
  all(model_plan$outcome %chin% names(gate_manifest$outcome_years)),
  all(vapply(
    outcomes,
    function(outcome) identical(gate_manifest$outcome_years[[outcome]], 2001:2009),
    logical(1)
  ))
)

sample_contracts <- data.table(
  ladder_stage = c("broad", "drop_other", "exclusive"),
  candidate_rows_expected = c(821206L, 714800L, 626301L),
  focal_rows_expected = c(182940L, 182940L, 94441L),
  control_rows_expected = c(638266L, 531860L, 531860L),
  used_rows_expected = c(821202L, 714786L, 626272L),
  cities_expected = c(305L, 304L, 303L),
  firms_expected = c(118616L, 103141L, 90662L),
  industries_expected = c(30L, 26L, 23L)
)

split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]

#' Fit one pooled COD ladder event study.
#' @param data Strict analysis panel.
#' @param plan_row One-row model plan.
#' @return Compact model record.
fit_cod_ladder_event <- function(data, plan_row) {
  groups <- split_groups(plan_row$groups)
  focal <- split_groups(plan_row$focal_groups)
  required <- c(
    plan_row$outcome, "CODTarget_10pp", "I1", "year", "city", "cic2",
    "record_id", "firm_id"
  )
  stopifnot(all(required %in% names(data)))
  value <- data[I1 %chin% groups & is.finite(get(plan_row$outcome)), ..required]
  stopifnot(
    identical(sort(unique(value$year)), 2001:2009),
    setequal(unique(value$I1), groups),
    all(is.finite(value$CODTarget_10pp)),
    2005L %in% value$year
  )
  candidate_rows <- value$record_id
  years <- setdiff(2001:2009, 2005L)
  term_map <- data.table(
    path = "cod_pooled",
    pollutant = "COD",
    group = plan_row$focal_groups,
    year = years,
    term = paste0("cod_pooled_y", years)
  )
  for (index in seq_len(nrow(term_map))) {
    term_name <- term_map$term[index]
    event_year <- term_map$year[index]
    value[, (term_name) :=
      CODTarget_10pp * as.integer(I1 %chin% focal) *
        as.integer(year == event_year)]
  }
  formula <- as.formula(paste(
    plan_row$outcome, "~", paste(term_map$term, collapse = " + "),
    "|", fixed_effects
  ), env = baseenv())
  warnings <- character()
  fit <- withCallingHandlers({
    feols(
      formula,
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
    identical(names(coef(fit)), term_map$term),
    is.null(fit$collin.var),
    all(is.finite(coef(fit))),
    all(is.finite(se(fit))),
    all(se(fit) > 0)
  )
  used <- obs(fit)
  coefficient <- coef(fit)
  covariance <- vcov(fit)
  clusters <- uniqueN(value$city[used])
  table <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(table, c("term", "estimate", "std_error", "statistic", "p_value"))
  interval <- confint(fit)
  table[, `:=`(
    conf_low = interval[term, 1L],
    conf_high = interval[term, 2L]
  )]
  table <- merge(term_map, table, by = "term", sort = FALSE)
  test_sets <- list(
    pre_all = term_map[year < 2005L, term],
    pre_early_2001_2003 = term_map[year <= 2003L, term],
    pre_2004 = term_map[year == 2004L, term]
  )
  tests <- rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient, covariance, test_sets[[test_name]], clusters
    )[, `:=`(
      test = test_name,
      family_type = paste0("cod_ladder_", test_name)
    )]
  }))
  metadata <- data.table(
    model_id = plan_row$model_id,
    outcome = plan_row$outcome,
    ladder_stage = plan_row$ladder_stage,
    comparison = plan_row$comparison,
    groups = plan_row$groups,
    focal_groups = plan_row$focal_groups,
    estimator = "OLS",
    dynamic = TRUE,
    terms = nrow(term_map),
    eligible_rows = nrow(value),
    candidate_focal_rows = sum(value$I1 %chin% focal),
    candidate_control_rows = sum(!value$I1 %chin% focal),
    candidate_rows_md5 = digest(
      sort(candidate_rows), algo = "md5", serialize = TRUE
    ),
    used_rows_md5 = digest(
      sort(value$record_id[used]), algo = "md5", serialize = TRUE
    ),
    nobs = nobs(fit),
    firms = uniqueN(value$firm_id[used]),
    cities = clusters,
    industries = uniqueN(value$cic2[used]),
    first_year = min(value$year[used]),
    last_year = max(value$year[used]),
    reference_year = 2005L,
    pre_rows = sum(value$year[used] < 2006L),
    post_rows = sum(value$year[used] >= 2006L),
    fixed_effect_rows_removed = nrow(value) - nobs(fit),
    within_r2 = as.numeric(fitstat(fit, "wr2")$wr2)
  )
  group_year_support <- value[, .(
    candidate_rows = .N,
    candidate_firms = uniqueN(firm_id),
    candidate_cities = uniqueN(city),
    target_mean = mean(CODTarget_10pp)
  ), by = .(I1, year)]
  result <- list(
    metadata = metadata,
    coefficients = table,
    covariance = covariance,
    tests = tests,
    candidate_rows = candidate_rows,
    sample_rows = value$record_id[used],
    group_year_support = group_year_support,
    term_map = term_map,
    warnings = warnings
  )
  rm(fit, value)
  invisible(gc())
  result
}

# 2. Estimate ------------------------------------------------------------

records <- vector("list", nrow(model_plan))
names(records) <- model_plan$model_id
for (index in seq_len(nrow(model_plan))) {
  plan_row <- model_plan[index]
  message("Estimating ", plan_row$model_id, ".")
  record <- fit_cod_ladder_event(panel, plan_row)
  payload <- list(
    signature = list(
      input_md5 = tools::md5sum(input_paths),
      plan = plan_row,
      fixed_effects = fixed_effects,
      small_sample = small_sample,
      candidate_rows_md5 = digest(
        sort(record$candidate_rows), algo = "md5", serialize = TRUE
      ),
      used_rows_md5 = digest(
        sort(record$sample_rows), algo = "md5", serialize = TRUE
      )
    ),
    record = record
  )
  saveRDS(payload, file.path(work_root, "models", paste0(plan_row$model_id, ".rds")))
  records[[index]] <- record
}

metadata <- rbindlist(lapply(records, `[[`, "metadata"), use.names = TRUE)
coefficients <- rbindlist(lapply(seq_along(records), function(index) {
  copy(records[[index]]$coefficients)[, `:=`(
    model_id = model_plan$model_id[index],
    outcome = model_plan$outcome[index],
    ladder_stage = model_plan$ladder_stage[index],
    comparison = model_plan$comparison[index]
  )]
}), use.names = TRUE)
tests <- rbindlist(lapply(seq_along(records), function(index) {
  copy(records[[index]]$tests)[, `:=`(
    model_id = model_plan$model_id[index],
    outcome = model_plan$outcome[index],
    ladder_stage = model_plan$ladder_stage[index],
    comparison = model_plan$comparison[index]
  )]
}), use.names = TRUE)
estimation_samples <- lapply(records, `[[`, "sample_rows")
estimation_candidates <- lapply(records, `[[`, "candidate_rows")
group_year_support <- rbindlist(lapply(seq_along(records), function(index) {
  copy(records[[index]]$group_year_support)[, `:=`(
    model_id = model_plan$model_id[index],
    outcome = model_plan$outcome[index],
    ladder_stage = model_plan$ladder_stage[index]
  )]
}), use.names = TRUE)

coefficients[, `:=`(
  family_id = "cod_ladder_event_coefficients",
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
)]
tests[, `:=`(
  family_id = paste0("cod_ladder_", test),
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
), by = test]

contract_check <- merge(
  metadata,
  sample_contracts,
  by = "ladder_stage",
  all.x = TRUE,
  sort = FALSE
)
test_contract_check <- merge(
  tests,
  metadata[, .(model_id, model_cities = cities)],
  by = "model_id",
  all.x = TRUE,
  sort = FALSE
)
stage_records <- split(seq_len(nrow(model_plan)), model_plan$ladder_stage)
stopifnot(all(vapply(stage_records, function(indices) {
  length(indices) == 2L &&
    setequal(records[[indices[1L]]]$candidate_rows, records[[indices[2L]]]$candidate_rows) &&
    setequal(records[[indices[1L]]]$sample_rows, records[[indices[2L]]]$sample_rows)
}, logical(1))))
candidate_by_stage <- lapply(stage_records, function(indices) {
  records[[indices[1L]]]$candidate_rows
})
used_by_stage <- lapply(stage_records, function(indices) {
  records[[indices[1L]]]$sample_rows
})
stopifnot(
  all(candidate_by_stage$drop_other %in% candidate_by_stage$broad),
  all(candidate_by_stage$exclusive %in% candidate_by_stage$drop_other),
  all(used_by_stage$drop_other %in% used_by_stage$broad),
  all(used_by_stage$exclusive %in% used_by_stage$drop_other)
)

stopifnot(
  nrow(metadata) == 6L,
  nrow(coefficients) == 48L,
  nrow(tests) == 18L,
  all(metadata$terms == 8L),
  all(metadata$fixed_effect_rows_removed >= 0L),
  all(contract_check$eligible_rows == contract_check$candidate_rows_expected),
  all(contract_check$candidate_focal_rows == contract_check$focal_rows_expected),
  all(contract_check$candidate_control_rows == contract_check$control_rows_expected),
  all(contract_check$nobs == contract_check$used_rows_expected),
  all(contract_check$cities == contract_check$cities_expected),
  all(contract_check$firms == contract_check$firms_expected),
  all(contract_check$industries == contract_check$industries_expected),
  all(vapply(records, function(value) length(value$warnings) == 0L, logical(1))),
  all(vapply(records, function(value) {
    length(value$candidate_rows) == uniqueN(value$candidate_rows) &&
      length(value$sample_rows) == uniqueN(value$sample_rows) &&
      length(value$sample_rows) == value$metadata$nobs
  }, logical(1))),
  !anyDuplicated(coefficients[, .(model_id, term)]),
  !anyDuplicated(tests[, .(model_id, test)]),
  coefficients[, all(year != 2005L)],
  tests[test == "pre_all", all(df_num == 4L)],
  tests[test == "pre_early_2001_2003", all(df_num == 3L)],
  tests[test == "pre_2004", all(df_num == 1L)],
  test_contract_check[, all(df_denom == model_cities - 1L)],
  coefficients[, unique(family_size) == 48L],
  tests[, all(family_size == 6L)],
  coefficients[, all(is.finite(p_value) & is.finite(p_holm))],
  tests[, all(is.finite(p_value) & is.finite(p_holm))],
  group_year_support[, all(candidate_rows > 0L)],
  group_year_support[, all(is.finite(target_mean))]
)

# 3. Export and publish --------------------------------------------------

tables <- list(
  model_plan = model_plan,
  metadata = metadata,
  coefficients = coefficients,
  tests = tests,
  group_year_support = group_year_support
)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")),
    bom = TRUE)
}
saveRDS(estimation_samples, file.path(work_root, "estimation_samples.rds"))
saveRDS(estimation_candidates, file.path(work_root, "estimation_candidates.rds"))

artifact_files <- gsub("\\\\", "/", c(
  "estimation_candidates.rds",
  "estimation_samples.rds",
  file.path("models", paste0(model_plan$model_id, ".rds")),
  file.path("tables", unlist(lapply(names(tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE))
))
stopifnot(
  length(artifact_files) == 18L,
  !anyDuplicated(artifact_files),
  setequal(
    gsub("\\\\", "/", list.files(work_root, recursive = TRUE)),
    artifact_files
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
code_paths <- c(
  estimator = "scripts/R/108_asif_cod_ladder_event_estimate.R",
  regression_helper = helper_path
)
manifest <- list(
  version = "strict_asif_cod_ladder_events_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  input_md5 = tools::md5sum(input_paths),
  code_md5 = tools::md5sum(code_paths),
  artifact_md5 = artifact_md5,
  model_count = nrow(metadata),
  coefficient_count = nrow(coefficients),
  test_count = nrow(tests),
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) stop("Failed to publish phase 1 release.")

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  actual_md5 <- tools::md5sum(
    file.path(final_root, names(published$artifact_md5))
  )
  names(actual_md5) <- names(published$artifact_md5)
  stopifnot(
    identical(published$status, "complete"),
    published$model_count == 6L,
    published$coefficient_count == 48L,
    published$test_count == 18L,
    identical(actual_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(published$input_md5))),
    identical(published$code_md5, tools::md5sum(names(published$code_md5))),
    identical(
      unname(published$code_md5[helper_path]),
      expected_helper_md5
    ),
    length(list.files(final_root, recursive = TRUE)) == 19L
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Phase 1 verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published strict-ASIF COD ladder event release to ", final_root, ".")
