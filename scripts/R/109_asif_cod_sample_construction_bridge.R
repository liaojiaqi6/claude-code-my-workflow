# ============================================================
# ASIF COD event-study sample-construction bridge
# Author: Jiaqi Liao / project research workflow
# Purpose: Isolate nested sample-construction effects on COD pretrends.
# Inputs: Authenticated current-identity ASIF base and sealed strict releases.
# Outputs: Forty bridge models, sample/composition tables, exact samples, manifest.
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
preferred_path <-
  "Data/derived/i1_latest_asif_20261110/asif_preferred_panel.rds"
inventory_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/",
  "accepted_2004_inventory_inputs.rds"
)
strict_panel_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/",
  "asif_strict_2004_panel.rds"
)
gate_manifest_path <- paste0(
  "Data/derived/i1_latest_asif_20261110/strict_2004_output/manifest.rds"
)
base_results_manifest_path <- "output/i1_latest_20261110/results/manifest.rds"
phase1_root <-
  "output/i1_latest_20261110/asif_cod_ladder_events_20261112/phase1"
phase1_manifest_path <- file.path(phase1_root, "manifest.rds")
phase1_tests_path <- file.path(phase1_root, "tables", "tests.csv")
phase1_metadata_path <- file.path(phase1_root, "tables", "metadata.csv")
strict_results_root <-
  "output/i1_latest_20261110/asif_strict_2004_output/results"
strict_results_manifest_path <- file.path(strict_results_root, "manifest.rds")
strict_four_output_path <- file.path(
  strict_results_root, "models",
  "STRICT2004__ln_real_output__Joint__Four__joint__event.rds"
)
strict_four_sales_path <- file.path(
  strict_results_root, "models",
  "STRICT2004__ln_real_sales__Joint__Four__joint__event.rds"
)
delivery_root <-
  "output/i1_latest_20261110/asif_cod_ladder_events_20261112"
work_root <- file.path(delivery_root, ".phase2_work")
final_root <- file.path(delivery_root, "phase2_sample_bridge")
if (dir.exists(final_root)) stop("Final sample bridge release exists.")
if (dir.exists(work_root)) stop("Sample bridge work directory exists.")
dir.create(file.path(work_root, "models"), recursive = TRUE)
dir.create(file.path(work_root, "tables"), recursive = TRUE)

input_paths <- c(
  preferred = preferred_path,
  inventory = inventory_path,
  strict_panel = strict_panel_path,
  gate_manifest = gate_manifest_path,
  base_results_manifest = base_results_manifest_path,
  phase1_manifest = phase1_manifest_path,
  phase1_tests = phase1_tests_path,
  phase1_metadata = phase1_metadata_path,
  strict_results_manifest = strict_results_manifest_path,
  strict_four_output = strict_four_output_path,
  strict_four_sales = strict_four_sales_path
)
expected_input_md5 <- c(
  preferred = "ba356ed1ead813b397c9ef445d78237f",
  inventory = "4b263de2d29c5dbf0b57e2ea9bbd5e7d",
  strict_panel = "0cb6c57cdb7b61e693501ac55d5a44a0",
  gate_manifest = "e4df01e843719c20902e1e7aaea3b71e",
  base_results_manifest = "76951118d3a85efa4f6fcaca285fddac",
  phase1_manifest = "5d60316c4da37c44ad2486435e2cc2fb",
  phase1_tests = "f496c4e8e31b43533a13836e4e0aa38c",
  phase1_metadata = "3b9144ecfe41d77991f32eab2d9bbc2e",
  strict_results_manifest = "aeb0201a8e5b00cd16356965c9599a93",
  strict_four_output = "3f73169577f151eda06f1cc72dcf8586",
  strict_four_sales = "bb1880bf211e9765da9e37ce06049bca"
)
stopifnot(identical(
  unname(tools::md5sum(input_paths)),
  unname(expected_input_md5)
))
base_results_manifest <- readRDS(base_results_manifest_path)
expected_helper_md5 <- unname(base_results_manifest$code_md5[helper_path])
stopifnot(
  length(expected_helper_md5) == 1L,
  !is.na(expected_helper_md5),
  identical(unname(tools::md5sum(helper_path)), expected_helper_md5)
)
source(helper_path, encoding = "UTF-8")
fixed_effects <- base_results_manifest$fixed_effects
small_sample <- base_results_manifest$small_sample
phase1_manifest <- readRDS(phase1_manifest_path)
strict_results_manifest <- readRDS(strict_results_manifest_path)
stopifnot(
  identical(fixed_effects, "city^year + cic2^year + city^cic2"),
  identical(small_sample$K.adj, TRUE),
  identical(small_sample$G.adj, TRUE),
  identical(phase1_manifest$status, "complete"),
  identical(strict_results_manifest$status, "complete"),
  identical(
    unname(phase1_manifest$artifact_md5["tables/tests.csv"]),
    unname(tools::md5sum(phase1_tests_path))
  ),
  identical(
    unname(phase1_manifest$artifact_md5["tables/metadata.csv"]),
    unname(tools::md5sum(phase1_metadata_path))
  ),
  identical(
    unname(strict_results_manifest$artifact_md5[
      "models/STRICT2004__ln_real_output__Joint__Four__joint__event.rds"
    ]),
    unname(tools::md5sum(strict_four_output_path))
  ),
  identical(
    unname(strict_results_manifest$artifact_md5[
      "models/STRICT2004__ln_real_sales__Joint__Four__joint__event.rds"
    ]),
    unname(tools::md5sum(strict_four_sales_path))
  )
)

# 1. Reconstruct common outcomes on the fixed identity base --------------

panel <- as.data.table(readRDS(preferred_path))
inventory <- as.data.table(readRDS(inventory_path))
strict_panel <- as.data.table(readRDS(strict_panel_path))
stopifnot(
  nrow(panel) == 1941850L,
  uniqueN(panel$firm_id) == 533632L,
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)]),
  all(panel$duplicate_review == 0L),
  identical(sort(unique(panel$year)), 2001:2009),
  identical(sort(unique(panel$I1)), c("B", "C", "N", "S")),
  nrow(inventory) == 278984L,
  !anyDuplicated(inventory$record_id),
  nrow(strict_panel) == 821206L,
  !anyDuplicated(strict_panel$record_id)
)
strict_record_ids <- strict_panel$record_id
rm(strict_panel)
invisible(gc(full = TRUE))
panel[inventory, on = "record_id", gross_output_formula_2004 :=
  i.gross_output_formula]
panel[, gross_output_completed := fifelse(
  year == 2004L,
  gross_output_formula_2004,
  gross_output
)]
panel[, Post := as.integer(year >= 2006L)]
stopifnot(
  panel[year == 2004L, all(is.finite(gross_output_formula_2004))],
  panel[year != 2004L, all(is.na(gross_output_formula_2004))],
  all(is.finite(panel$SO2Target_10pp)),
  all(is.finite(panel$CODTarget_10pp))
)
rm(inventory)
invisible(gc())

span <- panel[, .(
  first_year = min(year),
  last_year = max(year),
  observed_years = uniqueN(year)
), by = firm_id]
panel[span, on = "firm_id", `:=`(
  first_year = i.first_year,
  last_year = i.last_year,
  observed_years = i.observed_years
)]
panel[, stage1_current_identity := TRUE]
panel[, stage2_span := first_year <= 2004L & last_year >= 2007L]
panel[, stage3_core :=
  stage2_span &
    is.finite(total_assets) &
    is.finite(employment) &
    is.finite(gross_output_completed) &
    is.finite(sales_revenue) &
    employment >= 30]
panel[, stage4_accounting :=
  stage3_core &
    (!is.finite(current_assets) | total_assets - current_assets >= 0) &
    (!is.finite(fixed_assets) | total_assets - fixed_assets >= 0) &
    (!is.finite(fixed_assets_net) | total_assets - fixed_assets_net >= 0) &
    (!is.finite(accum_depr) | !is.finite(current_depr) |
      accum_depr - current_depr >= 0)]

remaining <- panel[stage4_accounting == TRUE, .(
  remaining_years = uniqueN(year),
  remaining_first = min(year),
  remaining_last = max(year)
), by = .(firm_id, first_year, last_year)]
remaining[, stage5_firm :=
  remaining_years >= 4L &
    remaining_years == last_year - first_year + 1L &
    remaining_first == first_year &
    remaining_last == last_year]
panel[remaining, on = "firm_id", stage5_strict := i.stage5_firm]
panel[is.na(stage5_strict), stage5_strict := FALSE]

stage_dictionary <- data.table(
  stage_order = 1:5,
  stage = c(
    "current_identity",
    "add_span",
    "add_core_employment",
    "add_accounting",
    "strict_final"
  ),
  flag = c(
    "stage1_current_identity",
    "stage2_span",
    "stage3_core",
    "stage4_accounting",
    "stage5_strict"
  ),
  rule = c(
    "Current full-name identity base; assigned nonmovers and known I1",
    "Add first observed year <=2004 and last observed year >=2007",
    "Add finite assets/employment/sales/completed output and employment >=30",
    "Add current/fixed/net-fixed asset and depreciation consistency",
    "Add >=4 retained years and no gaps within the original firm span"
  ),
  expected_rows = c(1941850L, 1060286L, 987648L, 987085L, 821206L),
  expected_firms = c(533632L, 160466L, 156139L, 156136L, 118616L)
)
stage_flow <- rbindlist(lapply(seq_len(nrow(stage_dictionary)), function(index) {
  row <- stage_dictionary[index]
  value <- panel[get(row$flag) == TRUE]
  data.table(
    stage_order = row$stage_order,
    stage = row$stage,
    rule = row$rule,
    rows = nrow(value),
    firms = uniqueN(value$firm_id),
    cities = uniqueN(value$city),
    industries = uniqueN(value$cic2)
  )
}))
stopifnot(
  identical(stage_flow$rows, stage_dictionary$expected_rows),
  identical(stage_flow$firms, stage_dictionary$expected_firms),
  all(stage_flow$cities == 305L),
  all(stage_flow$industries == 30L),
  all(panel$stage5_strict <= panel$stage4_accounting),
  all(panel$stage4_accounting <= panel$stage3_core),
  all(panel$stage3_core <= panel$stage2_span),
  setequal(panel[stage5_strict == TRUE, record_id], strict_record_ids)
)

broad_common_index <- which(
  panel$stage1_current_identity == TRUE &
    is.finite(panel$gross_output_completed) &
    is.finite(panel$sales_revenue) &
    is.finite(panel$pj) & panel$pj > 0
)
winsor_bounds <- rbindlist(lapply(c(
  "gross_output_completed", "sales_revenue"
), function(variable) {
  bounds <- quantile(
    panel[[variable]][broad_common_index],
    c(0.005, 0.995),
    names = FALSE,
    type = 7L
  )
  data.table(
    variable = variable,
    probability_low = 0.005,
    probability_high = 0.995,
    lower_bound = bounds[1L],
    upper_bound = bounds[2L],
    finite_rows = length(broad_common_index)
  )
}))
stopifnot(
  length(broad_common_index) == 1941508L,
  all(winsor_bounds$lower_bound == 0),
  all(winsor_bounds$upper_bound > winsor_bounds$lower_bound)
)
output_bounds <- winsor_bounds[variable == "gross_output_completed"]
sales_bounds <- winsor_bounds[variable == "sales_revenue"]
panel[, gross_output_bridge := pmax(
  output_bounds$lower_bound,
  pmin(output_bounds$upper_bound, gross_output_completed)
)]
panel[, sales_bridge := pmax(
  sales_bounds$lower_bound,
  pmin(sales_bounds$upper_bound, sales_revenue)
)]
panel[, `:=`(
  ln_real_output_bridge = fifelse(
    is.finite(gross_output_bridge) & gross_output_bridge > 0 &
      is.finite(pj) & pj > 0,
    log(gross_output_bridge / pj * 100),
    NA_real_
  ),
  ln_real_sales_bridge = fifelse(
    is.finite(sales_bridge) & sales_bridge > 0 &
      is.finite(pj) & pj > 0,
    log(sales_bridge / pj * 100),
    NA_real_
  )
)]
panel[, bridge_common :=
  is.finite(ln_real_output_bridge) & is.finite(ln_real_sales_bridge)]
stopifnot(sum(panel$bridge_common) == 1918786L)
rm(broad_common_index, strict_record_ids, span, remaining)
invisible(gc(full = TRUE))

stage_composition <- rbindlist(lapply(seq_len(nrow(stage_dictionary)), function(index) {
  row <- stage_dictionary[index]
  panel[get(row$flag) == TRUE, .(
    rows = .N,
    firms = uniqueN(firm_id),
    bridge_common_rows = sum(bridge_common),
    target_mean = mean(CODTarget_10pp),
    target_sd = sd(CODTarget_10pp)
  ), by = .(I1, year)][, `:=`(
    stage_order = row$stage_order,
    stage = row$stage
  )]
}))
stage_membership <- setNames(lapply(
  stage_dictionary$flag,
  function(flag) panel[get(flag) == TRUE, record_id]
), stage_dictionary$stage)

# 2. Prespecified model dictionary and fitters ---------------------------

paths_four <- data.table(
  path = c("so2_S", "so2_B", "cod_C", "cod_B"),
  pollutant = c("SO2", "SO2", "COD", "COD"),
  group = c("S", "B", "C", "B")
)
spec_dictionary <- data.table(
  spec_order = 1:4,
  specification = c("broad", "drop_other", "exclusive", "restricted_four"),
  comparison = c(
    "C+B vs S+N", "C+B vs N", "C vs N",
    "SO2*S + SO2*B + COD*C + COD*B"
  ),
  groups = c("C+B+S+N", "C+B+N", "C+N", "C+B+S+N"),
  focal_groups = c("C+B", "C+B", "C", NA_character_),
  model_kind = c("ladder", "ladder", "ladder", "four")
)
outcome_dictionary <- data.table(
  outcome_order = 1:2,
  outcome = c("ln_real_output_bridge", "ln_real_sales_bridge"),
  outcome_label = c("Log real output", "Log real sales")
)
split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]

fit_ladder <- function(data, plan_row) {
  groups <- split_groups(plan_row$groups)
  focal <- split_groups(plan_row$focal_groups)
  value <- data[I1 %chin% groups]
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
  fit <- withCallingHandlers(feols(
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
  ), warning = function(condition) {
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
  coefficient_table <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(
    coefficient_table,
    c("term", "estimate", "std_error", "statistic", "p_value")
  )
  interval <- confint(fit)
  coefficient_table[, `:=`(
    conf_low = interval[term, 1L],
    conf_high = interval[term, 2L]
  )]
  coefficient_table <- merge(
    term_map, coefficient_table, by = "term", sort = FALSE
  )
  test_sets <- list(
    pre_all = term_map[year < 2005L, term],
    pre_early_2001_2003 = term_map[year <= 2003L, term],
    pre_2004 = term_map[year == 2004L, term]
  )
  tests <- rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient, covariance, test_sets[[test_name]], clusters
    )[, test := test_name]
  }))
  metadata <- data.table(
    candidate_rows = nrow(value),
    nobs = nobs(fit),
    firms = uniqueN(value$firm_id[used]),
    cities = clusters,
    industries = uniqueN(value$cic2[used]),
    terms = nrow(term_map),
    candidate_rows_md5 = digest(
      sort(candidate_rows), algo = "md5", serialize = TRUE
    ),
    used_rows_md5 = digest(
      sort(value$record_id[used]), algo = "md5", serialize = TRUE
    ),
    fixed_effect_rows_removed = nrow(value) - nobs(fit),
    within_r2 = as.numeric(fitstat(fit, "wr2")$wr2)
  )
  result <- list(
    metadata = metadata,
    coefficients = coefficient_table,
    covariance = covariance,
    tests = tests,
    candidate_rows = candidate_rows,
    sample_rows = value$record_id[used],
    term_map = term_map,
    warnings = warnings
  )
  rm(fit, value)
  invisible(gc())
  result
}

fit_four <- function(data, plan_row) {
  candidate_rows <- data$record_id
  record <- fit_i1_model(
    data = data,
    outcome = plan_row$outcome,
    paths = paths_four,
    dynamic = TRUE,
    model_id = plan_row$model_id,
    row_id = "record_id",
    firm_id = "firm_id",
    estimator = "OLS",
    fixed_effects = fixed_effects,
    small_sample = small_sample
  )
  test_sets <- list(
    pre_all = record$term_map[year < 2005L, term],
    pre_early_2001_2003 = record$term_map[year <= 2003L, term],
    pre_2004 = record$term_map[year == 2004L, term]
  )
  clusters <- record$metadata$cities
  coefficient <- setNames(record$coefficients$estimate, record$coefficients$term)
  record$tests <- rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient,
      record$covariance,
      test_sets[[test_name]],
      clusters
    )[, test := test_name]
  }))
  record$metadata[, `:=`(
    candidate_rows = length(candidate_rows),
    candidate_rows_md5 = digest(
      sort(candidate_rows), algo = "md5", serialize = TRUE
    ),
    used_rows_md5 = digest(
      sort(record$sample_rows), algo = "md5", serialize = TRUE
    )
  )]
  record$candidate_rows <- candidate_rows
  record
}

# 3. Estimate the nested bridge -----------------------------------------

model_plan <- CJ(
  stage_order = stage_dictionary$stage_order,
  outcome_order = outcome_dictionary$outcome_order,
  spec_order = spec_dictionary$spec_order
)
model_plan <- merge(model_plan, stage_dictionary, by = "stage_order")
model_plan <- merge(model_plan, outcome_dictionary, by = "outcome_order")
model_plan <- merge(model_plan, spec_dictionary, by = "spec_order")
setorder(model_plan, stage_order, outcome_order, spec_order)
model_plan[, model_id := paste(
  "CODBRIDGE", stage, outcome, specification, "event", sep = "__"
)]
stopifnot(nrow(model_plan) == 40L, !anyDuplicated(model_plan$model_id))

metadata_list <- vector("list", nrow(model_plan))
coefficient_list <- vector("list", nrow(model_plan))
test_list <- vector("list", nrow(model_plan))
for (index in seq_len(nrow(model_plan))) {
  plan_row <- model_plan[index]
  message("Estimating ", plan_row$model_id, ".")
  stage_data <- panel[
    get(plan_row$flag) == TRUE & bridge_common == TRUE,
    .(
      record_id, firm_id, year, Post, city, cic2, I1,
      SO2Target_10pp, CODTarget_10pp,
      ln_real_output_bridge, ln_real_sales_bridge
    )
  ]
  stopifnot(
    identical(sort(unique(stage_data$year)), 2001:2009),
    identical(sort(unique(stage_data$I1)), c("B", "C", "N", "S")),
    all(is.finite(stage_data[[plan_row$outcome]]))
  )
  record <- if (plan_row$model_kind == "ladder") {
    fit_ladder(stage_data, plan_row)
  } else {
    fit_four(stage_data, plan_row)
  }
  stopifnot(
    length(record$warnings) == 0L,
    length(record$candidate_rows) == uniqueN(record$candidate_rows),
    length(record$sample_rows) == uniqueN(record$sample_rows),
    length(record$sample_rows) == record$metadata$nobs,
    all(is.finite(record$tests$p_value))
  )
  plan_fields <- c(
    "model_id", "stage_order", "stage", "outcome_order", "outcome",
    "outcome_label", "spec_order", "specification", "comparison"
  )
  for (field in plan_fields) {
    record$metadata[, (field) := plan_row[[field]]]
  }
  record$coefficients[, `:=`(
    model_id = plan_row$model_id,
    stage_order = plan_row$stage_order,
    stage = plan_row$stage,
    outcome_order = plan_row$outcome_order,
    outcome = plan_row$outcome,
    spec_order = plan_row$spec_order,
    specification = plan_row$specification,
    comparison = plan_row$comparison
  )]
  record$tests[, `:=`(
    model_id = plan_row$model_id,
    stage_order = plan_row$stage_order,
    stage = plan_row$stage,
    outcome_order = plan_row$outcome_order,
    outcome = plan_row$outcome,
    spec_order = plan_row$spec_order,
    specification = plan_row$specification,
    comparison = plan_row$comparison
  )]
  payload <- list(
    signature = list(
      input_md5 = tools::md5sum(input_paths),
      plan = plan_row,
      fixed_effects = fixed_effects,
      small_sample = small_sample,
      candidate_rows_md5 = record$metadata$candidate_rows_md5,
      used_rows_md5 = record$metadata$used_rows_md5
    ),
    record = record
  )
  saveRDS(payload, file.path(
    work_root, "models", paste0(plan_row$model_id, ".rds")
  ))
  metadata_list[[index]] <- record$metadata
  coefficient_list[[index]] <- record$coefficients
  test_list[[index]] <- record$tests
  rm(record, payload, stage_data)
  invisible(gc())
}

# Read every exact sample back and verify the claimed nested bridge.
sample_readback_list <- list()
sample_nesting_list <- list()
readback_index <- 0L
nesting_index <- 0L
for (outcome_value in outcome_dictionary$outcome) {
  for (spec_value in spec_dictionary$specification) {
    bridge_plan <- model_plan[
      outcome == outcome_value & specification == spec_value
    ][order(stage_order)]
    previous_candidate <- NULL
    previous_used <- NULL
    for (stage_index in seq_len(nrow(bridge_plan))) {
      plan_row <- bridge_plan[stage_index]
      payload <- readRDS(file.path(
        work_root, "models", paste0(plan_row$model_id, ".rds")
      ))
      record <- payload$record
      candidate_hash <- digest(
        sort(record$candidate_rows), algo = "md5", serialize = TRUE
      )
      used_hash <- digest(
        sort(record$sample_rows), algo = "md5", serialize = TRUE
      )
      stopifnot(
        identical(payload$signature$input_md5, tools::md5sum(input_paths)),
        identical(payload$signature$plan$model_id, plan_row$model_id),
        identical(candidate_hash, record$metadata$candidate_rows_md5),
        identical(used_hash, record$metadata$used_rows_md5),
        length(record$candidate_rows) == record$metadata$candidate_rows,
        length(record$sample_rows) == record$metadata$nobs,
        !anyDuplicated(record$candidate_rows),
        !anyDuplicated(record$sample_rows)
      )
      readback_index <- readback_index + 1L
      sample_readback_list[[readback_index]] <- data.table(
        model_id = plan_row$model_id,
        stage_order = plan_row$stage_order,
        stage = plan_row$stage,
        outcome = outcome_value,
        specification = spec_value,
        candidate_rows = length(record$candidate_rows),
        used_rows = length(record$sample_rows),
        candidate_rows_md5 = candidate_hash,
        used_rows_md5 = used_hash
      )
      nesting_index <- nesting_index + 1L
      sample_nesting_list[[nesting_index]] <- data.table(
        outcome = outcome_value,
        specification = spec_value,
        stage_order = plan_row$stage_order,
        stage = plan_row$stage,
        candidate_nested_in_previous = if (stage_index == 1L) {
          NA
        } else {
          all(record$candidate_rows %in% previous_candidate)
        },
        used_nested_in_previous = if (stage_index == 1L) {
          NA
        } else {
          all(record$sample_rows %in% previous_used)
        }
      )
      previous_candidate <- record$candidate_rows
      previous_used <- record$sample_rows
      rm(payload, record)
      invisible(gc())
    }
  }
}
sample_readback <- rbindlist(sample_readback_list)
sample_nesting <- rbindlist(sample_nesting_list)
stopifnot(
  nrow(sample_readback) == 40L,
  nrow(sample_nesting) == 40L,
  sample_nesting[stage_order > 1L, all(candidate_nested_in_previous)],
  sample_nesting[stage_order > 1L, all(used_nested_in_previous)]
)

metadata <- rbindlist(metadata_list, fill = TRUE)
coefficients <- rbindlist(coefficient_list, fill = TRUE)
tests <- rbindlist(test_list, fill = TRUE)
setorder(metadata, stage_order, outcome_order, spec_order)
setorder(coefficients, stage_order, outcome_order, spec_order, year)
setorder(tests, stage_order, outcome_order, spec_order, test)
coefficients[, `:=`(
  family_id = "sample_bridge_event_coefficients",
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
)]
tests[, `:=`(
  family_id = paste0("sample_bridge_", test),
  family_size = .N,
  p_holm = p.adjust(p_value, method = "holm")
), by = test]

sample_equality <- dcast(
  metadata,
  stage_order + stage + spec_order + specification ~ outcome,
  value.var = c("candidate_rows_md5", "used_rows_md5")
)
stopifnot(
  nrow(metadata) == 40L,
  nrow(tests) == 120L,
  nrow(coefficients) == 560L,
  all(metadata$terms == ifelse(metadata$specification == "restricted_four", 32L, 8L)),
  all(metadata$cities > 250L),
  all(metadata$fixed_effect_rows_removed >= 0L),
  all(tests[test == "pre_all", df_num == ifelse(
    specification == "restricted_four", 16L, 4L
  )]),
  all(tests[test == "pre_early_2001_2003", df_num == ifelse(
    specification == "restricted_four", 12L, 3L
  )]),
  all(tests[test == "pre_2004", df_num == ifelse(
    specification == "restricted_four", 4L, 1L
  )]),
  all(tests$df_denom == metadata[match(tests$model_id, model_id), cities] - 1L),
  all(is.finite(coefficients$p_value)),
  all(is.finite(coefficients$p_holm)),
  all(is.finite(tests$p_value)),
  all(is.finite(tests$p_holm)),
  !anyDuplicated(coefficients[, .(model_id, term)]),
  !anyDuplicated(tests[, .(model_id, test)]),
  coefficients[, unique(family_size) == 560L],
  tests[, all(family_size == 40L)],
  all(sample_equality$candidate_rows_md5_ln_real_output_bridge ==
    sample_equality$candidate_rows_md5_ln_real_sales_bridge),
  all(sample_equality$used_rows_md5_ln_real_output_bridge ==
    sample_equality$used_rows_md5_ln_real_sales_bridge)
)

# 4. Append the sealed strict endpoint for transformation comparison -----

endpoint_ladder <- fread(phase1_tests_path)
endpoint_ladder <- endpoint_ladder[, .(
  outcome,
  specification = ladder_stage,
  comparison,
  test,
  f_statistic,
  df_num,
  df_denom,
  p_value,
  p_holm
)]
endpoint_ladder[, outcome := fcase(
  outcome == "ln_real_output", "ln_real_output_bridge",
  outcome == "ln_real_sales", "ln_real_sales_bridge"
)]

strict_four_models <- c(
  ln_real_output_bridge = strict_four_output_path,
  ln_real_sales_bridge = strict_four_sales_path
)
endpoint_four <- rbindlist(lapply(names(strict_four_models), function(outcome) {
  record <- readRDS(strict_four_models[[outcome]])$record
  coefficient <- setNames(
    record$coefficients$estimate,
    record$coefficients$term
  )
  test_sets <- list(
    pre_all = record$term_map[year < 2005L, term],
    pre_early_2001_2003 = record$term_map[year <= 2003L, term],
    pre_2004 = record$term_map[year == 2004L, term]
  )
  rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient,
      record$covariance,
      test_sets[[test_name]],
      record$metadata$cities
    )[, `:=`(
      outcome = outcome,
      specification = "restricted_four",
      comparison = "SO2*S + SO2*B + COD*C + COD*B",
      test = test_name,
      p_holm = NA_real_
    )]
  }))
}))
strict_endpoint_tests <- rbindlist(
  list(endpoint_ladder, endpoint_four),
  use.names = TRUE,
  fill = TRUE
)
strict_endpoint_tests[, `:=`(
  stage_order = 6L,
  stage = "sealed_strict_transformations"
)]
strict_endpoint_tests[, p_holm_endpoint := p.adjust(p_value, "holm"), by = test]
stopifnot(
  nrow(strict_endpoint_tests) == 24L,
  all(is.finite(strict_endpoint_tests$p_value)),
  all(is.finite(strict_endpoint_tests$p_holm_endpoint))
)

sealed_ladder_samples <- fread(phase1_metadata_path)[, .(
  outcome = fcase(
    outcome == "ln_real_output", "ln_real_output_bridge",
    outcome == "ln_real_sales", "ln_real_sales_bridge"
  ),
  specification = ladder_stage,
  sealed_candidate_rows = eligible_rows,
  sealed_used_rows = nobs,
  sealed_candidate_rows_md5 = candidate_rows_md5,
  sealed_used_rows_md5 = used_rows_md5
)]
sealed_four_samples <- rbindlist(lapply(
  names(strict_four_models),
  function(outcome_value) {
  record <- readRDS(strict_four_models[[outcome_value]])$record
  sealed_candidate_hash <- sealed_ladder_samples[
    outcome == outcome_value & specification == "broad",
    sealed_candidate_rows_md5
  ]
  stopifnot(length(sealed_candidate_hash) == 1L)
  data.table(
    outcome = outcome_value,
    specification = "restricted_four",
    sealed_candidate_rows = record$metadata$eligible_rows,
    sealed_used_rows = record$metadata$nobs,
    sealed_candidate_rows_md5 = sealed_candidate_hash,
    sealed_used_rows_md5 = digest(
      sort(record$sample_rows), algo = "md5", serialize = TRUE
    )
  )
}))
sealed_samples <- rbindlist(list(sealed_ladder_samples, sealed_four_samples))
bridge_endpoint_samples <- metadata[stage == "strict_final", .(
  outcome,
  specification,
  bridge_candidate_rows = candidate_rows,
  bridge_used_rows = nobs,
  bridge_candidate_rows_md5 = candidate_rows_md5,
  bridge_used_rows_md5 = used_rows_md5
)]
endpoint_sample_metadata <- merge(
  bridge_endpoint_samples,
  sealed_samples,
  by = c("outcome", "specification"),
  all = TRUE,
  sort = FALSE
)
endpoint_sample_metadata[, `:=`(
  candidate_row_difference = sealed_candidate_rows - bridge_candidate_rows,
  used_row_difference = sealed_used_rows - bridge_used_rows,
  same_candidate_rows = bridge_candidate_rows_md5 == sealed_candidate_rows_md5,
  same_used_rows = bridge_used_rows_md5 == sealed_used_rows_md5,
  comparison_scope = paste0(
    "Transformation-induced sample change: fixed broad-sample zero bounds ",
    "leave nonpositive bridge logs missing; sealed strict endpoint uses ",
    "final-sample transformations. This is not a same-row comparison."
  )
)]
endpoint_sample_metadata[, expected_bridge_candidates := fcase(
  specification %chin% c("broad", "restricted_four"), 820379L,
  specification == "drop_other", 714091L,
  specification == "exclusive", 625694L
)]
endpoint_sample_metadata[, expected_sealed_candidates := fcase(
  specification %chin% c("broad", "restricted_four"), 821206L,
  specification == "drop_other", 714800L,
  specification == "exclusive", 626301L
)]
stopifnot(
  nrow(endpoint_sample_metadata) == 8L,
  all(endpoint_sample_metadata$bridge_candidate_rows ==
    endpoint_sample_metadata$expected_bridge_candidates),
  all(endpoint_sample_metadata$sealed_candidate_rows ==
    endpoint_sample_metadata$expected_sealed_candidates),
  all(endpoint_sample_metadata$candidate_row_difference == fcase(
    endpoint_sample_metadata$specification %chin% c("broad", "restricted_four"),
    827L,
    endpoint_sample_metadata$specification == "drop_other", 709L,
    endpoint_sample_metadata$specification == "exclusive", 607L
  )),
  !any(endpoint_sample_metadata$same_candidate_rows),
  !any(endpoint_sample_metadata$same_used_rows)
)

# 5. Export, seal, and read back ----------------------------------------

tables <- list(
  stage_dictionary = stage_dictionary,
  stage_flow = stage_flow,
  stage_composition = stage_composition,
  winsor_bounds = winsor_bounds,
  spec_dictionary = spec_dictionary,
  model_plan = model_plan,
  metadata = metadata,
  coefficients = coefficients,
  tests = tests,
  sample_readback = sample_readback,
  sample_nesting = sample_nesting,
  sample_equality = sample_equality,
  strict_endpoint_tests = strict_endpoint_tests,
  endpoint_sample_metadata = endpoint_sample_metadata
)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")),
    bom = TRUE)
}
saveRDS(stage_membership, file.path(work_root, "stage_membership.rds"))
rm(
  panel, metadata_list, coefficient_list, test_list,
  sample_readback_list, sample_nesting_list
)
invisible(gc(full = TRUE))

artifact_files <- gsub("\\\\", "/", c(
  "stage_membership.rds",
  file.path("models", paste0(model_plan$model_id, ".rds")),
  file.path("tables", unlist(lapply(names(tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE))
))
stopifnot(
  length(artifact_files) == 69L,
  !anyDuplicated(artifact_files),
  setequal(
    gsub("\\\\", "/", list.files(work_root, recursive = TRUE)),
    artifact_files
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
code_paths <- c(
  "scripts/R/109_asif_cod_sample_construction_bridge.R",
  helper_path
)
manifest <- list(
  version = "asif_cod_sample_construction_bridge_20261112",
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
if (!file.rename(work_root, final_root)) stop("Failed to publish sample bridge.")

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  actual_md5 <- tools::md5sum(file.path(
    final_root, names(published$artifact_md5)
  ))
  names(actual_md5) <- names(published$artifact_md5)
  stopifnot(
    identical(published$status, "complete"),
    published$model_count == 40L,
    published$coefficient_count == 560L,
    published$test_count == 120L,
    identical(actual_md5, published$artifact_md5),
    identical(published$input_md5, tools::md5sum(names(published$input_md5))),
    identical(published$code_md5, tools::md5sum(names(published$code_md5))),
    identical(
      unname(published$code_md5[helper_path]),
      expected_helper_md5
    ),
    length(list.files(final_root, recursive = TRUE)) == 70L
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Sample bridge verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published ASIF COD sample bridge to ", final_root, ".")
