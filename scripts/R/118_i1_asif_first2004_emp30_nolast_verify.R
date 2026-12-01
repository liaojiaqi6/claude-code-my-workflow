# ============================================================
# Independent verifier: ASIF first year <= 2004 and employment >= 30 gate
# Author: Jiaqi Liao / project research workflow
# Purpose: Reconstruct and verify the pre-estimation revised ASIF release.
# Inputs: Published strict panel, source extract, diagnostics, and manifests.
# Outputs: Console verification only; no project files are modified.
# ============================================================

set.seed(20261111)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(openssl)
})
setDTthreads(4L)

#' Independently hash a large file through a streaming binary connection.
#' @param path Existing file path.
#' @return Lowercase SHA-256 digest.
hash_sha256_stream <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  unname(unclass(as.character(openssl::sha256(connection))))
}

#' Compare tabular values exactly while ignoring data.table's process pointer.
#' @param left First table.
#' @param right Second table.
#' @return TRUE only for identical data-frame values, types, names, and order.
same_table <- function(left, right) {
  identical(as.data.frame(left), as.data.frame(right))
}

data_parent <- "Data/derived/i1_latest_asif_20261110"
data_root <- file.path(data_parent, "first2004_emp30_nolast")
gate_root <- "output/i1_latest_20261110/asif_first2004_emp30_nolast/gate"
preferred_path <- file.path(data_parent, "asif_preferred_panel.rds")
base_manifest_path <- file.path(data_parent, "manifest.rds")
raw_path <- "Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta"
panel_path <- file.path(data_root, "asif_first2004_emp30_nolast_panel.rds")
inventory_path <- file.path(data_root, "accepted_2004_inventory_inputs.rds")
manifest_path <- file.path(data_root, "manifest.rds")
old_strict_root <- file.path(data_parent, "strict_2004_output")
old_strict_panel_path <- file.path(old_strict_root, "asif_strict_2004_panel.rds")
old_strict_manifest_path <- file.path(old_strict_root, "manifest.rds")
expected_old_strict_md5 <- "0cb6c57cdb7b61e693501ac55d5a44a0"
expected_old_manifest_md5 <- "e4df01e843719c20902e1e7aaea3b71e"

required <- c(
  data_root, gate_root, preferred_path, base_manifest_path, panel_path,
  inventory_path, manifest_path, file.path(gate_root, "manifest.rds"),
  old_strict_panel_path, old_strict_manifest_path
)
stopifnot(all(file.exists(required) | dir.exists(required)))

manifest <- readRDS(manifest_path)
gate_manifest <- readRDS(file.path(gate_root, "manifest.rds"))
base_manifest <- readRDS(base_manifest_path)
panel <- as.data.table(readRDS(panel_path))
inventory <- as.data.table(readRDS(inventory_path))
preferred <- as.data.table(readRDS(preferred_path))
old_strict_manifest <- readRDS(old_strict_manifest_path)
stopifnot(
  identical(unname(tools::md5sum(old_strict_panel_path)), expected_old_strict_md5),
  identical(unname(tools::md5sum(old_strict_manifest_path)), expected_old_manifest_md5),
  identical(
    unname(tools::md5sum(old_strict_panel_path)),
    unname(old_strict_manifest$artifact_md5["asif_strict_2004_panel.rds"])
  )
)

stopifnot(
  identical(manifest, gate_manifest),
  identical(manifest$status, "gate_complete; no_regressions_run"),
  manifest$model_count_planned == 90L,
  identical(manifest$winsor_probabilities, c(0.005, 0.995)),
  identical(
    manifest$accepted_asif_sha256,
    base_manifest$accepted_dataset_sha256[[
      "Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta"
    ]]
  ),
  identical(
    hash_sha256_stream(raw_path),
    manifest$accepted_asif_sha256
  ),
  identical(
    manifest$input_md5,
    tools::md5sum(c(
      preferred_path, base_manifest_path,
      old_strict_panel_path, old_strict_manifest_path
    ))
  ),
  identical(manifest$code_md5, tools::md5sum(names(manifest$code_md5))),
  isTRUE(all.equal(
    as.data.frame(manifest$input_inventory),
    as.data.frame(data.table(
      path = c(
        preferred_path, base_manifest_path,
        old_strict_panel_path, old_strict_manifest_path, raw_path
      ),
      algorithm = c("md5", "md5", "md5", "md5", "sha256"),
      digest = c(
        unname(tools::md5sum(c(
          preferred_path, base_manifest_path,
          old_strict_panel_path, old_strict_manifest_path
        ))),
        manifest$accepted_asif_sha256
      )
    )),
    check.attributes = FALSE
  ))
)
expected_data_files <- c(
  "accepted_2004_inventory_inputs.rds",
  "asif_first2004_emp30_nolast_panel.rds",
  "manifest.rds"
)
stopifnot(setequal(list.files(data_root), expected_data_files))
published_artifacts <- file.path(data_root, names(manifest$artifact_md5))
published_md5 <- tools::md5sum(published_artifacts)
names(published_md5) <- names(manifest$artifact_md5)
stopifnot(identical(published_md5, manifest$artifact_md5))

table_stems <- c(
  "formula_2004_diagnostic",
  "completed_output_coverage_by_year",
  "strict_sample_flow",
  "employment_threshold_diagnostic",
  "firm_timing_support",
  "last_year_distribution",
  "winsorization_diagnostics",
  "investment_rate_winsorization",
  "outcome_support_by_year",
  "model_support_by_outcome_year_group",
  "group_year_support",
  "investment_diagnostics"
)
expected_gate_files <- c(
  "manifest.rds",
  unlist(lapply(table_stems, function(stem) {
    paste0(stem, c(".rds", ".csv"))
  }), use.names = FALSE)
)
stopifnot(setequal(list.files(gate_root), expected_gate_files))
gate_paths <- file.path(gate_root, names(manifest$gate_artifact_md5))
gate_md5 <- tools::md5sum(gate_paths)
names(gate_md5) <- names(manifest$gate_artifact_md5)
stopifnot(identical(gate_md5, manifest$gate_artifact_md5))
for (stem in table_stems) {
  published_table <- readRDS(file.path(gate_root, paste0(stem, ".rds")))
  stopifnot(isTRUE(all.equal(
    as.data.frame(published_table),
    as.data.frame(manifest$tables[[stem]]),
    check.attributes = FALSE
  )))
}

# Exact 2004 formula and source-profile reconstruction.
stopifnot(
  nrow(inventory) == 278984L,
  !anyDuplicated(inventory$record_id),
  all(inventory$duplicate_review == 0L),
  all(inventory$year == 2004L),
  all(inventory$gross_output_formula ==
    inventory$sales_revenue_raw -
      inventory$beginning_inventory + inventory$ending_inventory),
  sum(inventory$gross_output_formula > 0) == 272727L,
  sum(inventory$gross_output_formula == 0) == 5006L,
  sum(inventory$gross_output_formula < 0) == 1251L,
  sum(is.finite(inventory$gross_output_reported_raw)) == 0L
)
formula_diagnostic <- inventory[, .(
  accepted_2004_rows = .N,
  finite_formula_inputs = sum(
    is.finite(sales_revenue_raw) &
      is.finite(beginning_inventory) &
      is.finite(ending_inventory)
  ),
  reported_gross_output_finite = sum(is.finite(gross_output_reported_raw)),
  formula_positive = sum(gross_output_formula > 0),
  formula_zero = sum(gross_output_formula == 0),
  formula_negative = sum(gross_output_formula < 0),
  formula_min = min(gross_output_formula),
  formula_p01 = as.numeric(quantile(gross_output_formula, 0.01)),
  formula_median = median(gross_output_formula),
  formula_p99 = as.numeric(quantile(gross_output_formula, 0.99)),
  formula_max = max(gross_output_formula)
)]
stopifnot(same_table(
  formula_diagnostic,
  readRDS(file.path(gate_root, "formula_2004_diagnostic.rds"))
))
panel_2004 <- panel[year == 2004L]
stopifnot(
  nrow(panel_2004) > 0L,
  all(panel_2004$gross_output_source ==
    "constructed_sales_minus_beginning_plus_ending_inventory"),
  all(panel_2004$gross_output_completed ==
    panel_2004$sales_revenue -
      panel_2004$beginning_inventory + panel_2004$ending_inventory),
  panel[year != 2004L, all(gross_output_completed == gross_output_reported)]
)

# Independently rebuild every declared restriction and exact final record set.
rebuild <- copy(preferred)
rm(preferred)
invisible(gc(full = TRUE))
rebuild[inventory, on = "record_id", `:=`(
  beginning_inventory = i.beginning_inventory,
  ending_inventory = i.ending_inventory,
  gross_output_formula_2004 = i.gross_output_formula
)]
rebuild[, `:=`(
  gross_output_reported = gross_output,
  gross_output_completed = fifelse(
    year == 2004L,
    gross_output_formula_2004,
    gross_output
  )
)]
rebuild[, va_generated_completed :=
  gross_output_completed - intermediate + vat]
coverage_by_year <- rebuild[, .(
  rows = .N,
  completed_finite = sum(is.finite(gross_output_completed)),
  completed_positive = sum(gross_output_completed > 0, na.rm = TRUE),
  completed_zero = sum(gross_output_completed == 0, na.rm = TRUE),
  completed_negative = sum(gross_output_completed < 0, na.rm = TRUE),
  reported_finite = sum(is.finite(gross_output_reported)),
  formula_finite = sum(is.finite(gross_output_formula_2004))
), by = year][order(year)]
stopifnot(same_table(
  coverage_by_year,
  readRDS(file.path(gate_root, "completed_output_coverage_by_year.rds"))
))

count_stage <- function(value, stage) {
  data.table(
    stage = stage,
    rows = nrow(value),
    firms = uniqueN(value$firm_id),
    cities = uniqueN(value$city),
    industries = uniqueN(value$cic2)
  )
}
rebuilt_flow <- list(count_stage(
  rebuild,
  "Complete assigned nonmover firm-years"
))
span <- rebuild[, .(
  first_year_strict = min(year),
  last_year_strict = max(year),
  observed_years_strict = uniqueN(year)
), by = firm_id]
value <- rebuild[firm_id %chin% span[
  first_year_strict <= 2004L,
  firm_id
]]
rm(rebuild)
invisible(gc(full = TRUE))
rebuilt_flow[[2L]] <- count_stage(
  value,
  "First year <= 2004; no last-year restriction"
)
value <- value[
  is.finite(total_assets) & is.finite(employment) &
    is.finite(gross_output_completed) & is.finite(sales_revenue)
]
rebuilt_flow[[3L]] <- count_stage(
  value,
  "Finite assets, employment, sales, and completed output"
)
employment_threshold_diagnostic <- value[, .(
  rows = .N,
  firms_with_rows_in_band = uniqueN(firm_id)
), by = .(row_band = fcase(
  employment < 8, "Below 8 (excluded by emp30)",
  employment < 30, "8 to 29 (excluded by emp30)",
  default = "30 or more (retained)"
))][order(factor(
  row_band,
  levels = c("Below 8 (excluded by emp30)", "8 to 29 (excluded by emp30)", "30 or more (retained)")
))]
stopifnot(same_table(
  employment_threshold_diagnostic,
  readRDS(file.path(gate_root, "employment_threshold_diagnostic.rds"))
))
value <- value[employment >= 30]
rebuilt_flow[[4L]] <- count_stage(value, "Employment at least 30")
value <- value[
  !is.finite(current_assets) | total_assets - current_assets >= 0
]
rebuilt_flow[[5L]] <- count_stage(
  value,
  "Current assets do not exceed total assets when observed"
)
value <- value[
  (!is.finite(fixed_assets) | total_assets - fixed_assets >= 0) &
    (!is.finite(fixed_assets_net) | total_assets - fixed_assets_net >= 0)
]
rebuilt_flow[[6L]] <- count_stage(
  value,
  "Fixed and net fixed assets do not exceed total assets when observed"
)
value <- value[
  !is.finite(accum_depr) | !is.finite(current_depr) |
    accum_depr - current_depr >= 0
]
rebuilt_flow[[7L]] <- count_stage(
  value,
  "Accumulated less current depreciation is nonnegative when observed"
)
remaining <- value[, .(
  remaining_years = uniqueN(year),
  remaining_first_year = min(year),
  remaining_last_year = max(year)
), by = firm_id]
remaining <- merge(
  remaining,
  span[, .(firm_id, first_year_strict, last_year_strict)],
  by = "firm_id",
  all.x = TRUE,
  sort = FALSE
)
remaining[, continuous_after_cleaning :=
  remaining_years == last_year_strict - first_year_strict + 1L &
    remaining_first_year == first_year_strict &
    remaining_last_year == last_year_strict]
rebuilt <- value[firm_id %chin% remaining[
  remaining_years >= 4L & continuous_after_cleaning,
  firm_id
]]
setorder(rebuilt, firm_id, year)
rebuilt_flow[[8L]] <- count_stage(
  rebuilt,
  "At least four years and no within-span gaps after cleaning"
)
rebuilt_flow <- rbindlist(rebuilt_flow)
published_flow <- as.data.table(readRDS(
  file.path(gate_root, "strict_sample_flow.rds")
))
stopifnot(
  same_table(rebuilt_flow, published_flow),
  same_table(rebuilt_flow, manifest$tables$strict_sample_flow),
  identical(rebuilt$record_id, panel$record_id)
)
firm_timing <- rebuilt[, .(
  first_retained_year = min(year),
  last_retained_year = max(year),
  retained_years = uniqueN(year),
  has_pre = any(year <= 2005L),
  has_post = any(year >= 2006L)
), by = firm_id]
firm_timing[, support_class := fcase(
  has_pre & has_post, "Pre and post",
  has_pre & !has_post, "Pre only",
  !has_pre & has_post, "Post only",
  default = "Neither"
)]
firm_timing_support <- firm_timing[, .(
  firms = .N,
  firm_years = sum(retained_years),
  first_year_min = min(first_retained_year),
  first_year_max = max(first_retained_year),
  last_year_min = min(last_retained_year),
  last_year_max = max(last_retained_year)
), by = support_class][order(support_class)]
last_year_distribution <- firm_timing[, .(
  firms = .N,
  firm_years = sum(retained_years)
), by = .(last_retained_year)][order(last_retained_year)]
stopifnot(
  sum(firm_timing_support$firms) == uniqueN(rebuilt$firm_id),
  sum(firm_timing_support$firm_years) == nrow(rebuilt),
  setequal(firm_timing_support$support_class, c("Pre only", "Pre and post")),
  any(last_year_distribution$last_retained_year < 2007L),
  sum(last_year_distribution$firms) == uniqueN(rebuilt$firm_id),
  sum(last_year_distribution$firm_years) == nrow(rebuilt),
  same_table(
    firm_timing_support,
    readRDS(file.path(gate_root, "firm_timing_support.rds"))
  ),
  same_table(
    last_year_distribution,
    readRDS(file.path(gate_root, "last_year_distribution.rds"))
  )
)
rm(
  rebuilt, rebuilt_flow, published_flow, value, span, remaining,
  inventory, panel_2004, coverage_by_year, firm_timing,
  firm_timing_support, last_year_distribution,
  employment_threshold_diagnostic
)
invisible(gc(full = TRUE))

# Exact final restriction checks.
stopifnot(
  nrow(panel) > 0L,
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)]),
  all(panel$duplicate_review == 0L),
  all(panel$ind_code == "C"),
  all(panel$preferred_eligible),
  all(is.finite(panel$total_assets)),
  all(is.finite(panel$employment)),
  all(panel$employment >= 30),
  all(is.finite(panel$gross_output_completed)),
  all(is.finite(panel$sales_revenue)),
  all(is.finite(panel$pj) & panel$pj > 0),
  all(is.finite(panel$ipj) & panel$ipj > 0),
  all(is.finite(panel$SO2Target_10pp)),
  all(is.finite(panel$CODTarget_10pp)),
  all(!is.finite(panel$current_assets) |
    panel$total_assets - panel$current_assets >= 0),
  all(!is.finite(panel$fixed_assets) |
    panel$total_assets - panel$fixed_assets >= 0),
  all(!is.finite(panel$fixed_assets_net) |
    panel$total_assets - panel$fixed_assets_net >= 0),
  all(!is.finite(panel$accum_depr) | !is.finite(panel$current_depr) |
    panel$accum_depr - panel$current_depr >= 0),
  all(panel[, uniqueN(city) == 1L, by = firm_id]$V1),
  all(panel[, uniqueN(cic2) == 1L, by = firm_id]$V1),
  identical(sort(unique(panel$I1)), c("B", "C", "N", "S"))
)
continuity <- panel[, .(
  years = uniqueN(year),
  first_year = min(year),
  last_year = max(year),
  gap_free = uniqueN(year) == max(year) - min(year) + 1L
), by = firm_id]
stopifnot(
  all(continuity$first_year <= 2004L),
  all(continuity$years >= 4L),
  all(continuity$gap_free)
)
old_strict_panel <- as.data.table(readRDS(old_strict_panel_path))
old_match <- match(old_strict_panel$record_id, panel$record_id)
stopifnot(
  nrow(old_strict_panel) == 821206L,
  all(!is.na(old_match)),
  identical(old_strict_panel$firm_id, panel$firm_id[old_match]),
  identical(old_strict_panel$year, panel$year[old_match]),
  uniqueN(old_strict_panel$record_id) == nrow(old_strict_panel)
)
rm(old_strict_panel, old_strict_manifest, old_match)
invisible(gc(full = TRUE))

# Recompute every winsor bound and transformed field.
winsor_map <- c(
  employment = "employment",
  gross_output_completed = "gross_output_completed",
  sales_revenue = "sales_revenue",
  va_generated_completed = "va_generated_completed",
  op_profit = "op_profit",
  fixed_assets = "fixed_assets"
)
winsor_table <- as.data.table(readRDS(
  file.path(gate_root, "winsorization_diagnostics.rds")
))
for (source_name in unname(winsor_map)) {
  target_name <- paste0(source_name, "_wins")
  finite <- is.finite(panel[[source_name]])
  bounds <- quantile(
    panel[[source_name]][finite],
    c(0.005, 0.995),
    names = FALSE,
    type = 7L
  )
  expected <- panel[[source_name]]
  expected[finite] <- pmax(bounds[1L], pmin(bounds[2L], expected[finite]))
  saved <- winsor_table[variable == source_name]
  expected_diagnostic <- data.table(
    variable = source_name,
    probability_low = 0.005,
    probability_high = 0.995,
    lower_bound = bounds[1L],
    upper_bound = bounds[2L],
    finite_rows = sum(finite),
    below_bound = sum(finite & panel[[source_name]] < bounds[1L]),
    above_bound = sum(finite & panel[[source_name]] > bounds[2L]),
    changed_rows = sum(finite & expected != panel[[source_name]])
  )
  stopifnot(
    same_table(saved, expected_diagnostic),
    isTRUE(all.equal(panel[[target_name]], expected))
  )
}

# Recompute every real outcome, lag, investment, and transformed outcome.
check <- copy(panel)
setorder(check, firm_id, year)
check[, `:=`(
  expected_va = gross_output_completed - intermediate + vat,
  expected_employment = employment_wins,
  expected_routput = gross_output_completed_wins / pj * 100,
  expected_rsales = sales_revenue_wins / pj * 100,
  expected_rva = va_generated_completed_wins / pj * 100,
  expected_rprofit = op_profit_wins / pj * 100,
  expected_rfixed = fixed_assets_wins / ipj * 100
)]
check[, `:=`(
  expected_lag_year = shift(year),
  expected_lag_orig = shift(fixed_assets_orig),
  expected_lag_rfixed = shift(expected_rfixed)
), by = firm_id]
check[, expected_consecutive := year - expected_lag_year == 1L]
check[, expected_investment := fifelse(
  expected_consecutive,
  (fixed_assets_orig - expected_lag_orig) / ipj * 100,
  NA_real_
)]
check[, expected_valid_rate :=
  expected_consecutive &
    is.finite(expected_lag_rfixed) & expected_lag_rfixed > 0]
check[, expected_rate := fifelse(
  expected_valid_rate,
  expected_investment / expected_lag_rfixed,
  NA_real_
)]
rate_finite <- is.finite(check$expected_rate)
rate_bounds <- quantile(
  check$expected_rate[rate_finite],
  c(0.005, 0.995),
  names = FALSE,
  type = 7L
)
expected_rate_wins <- check$expected_rate
expected_rate_wins[rate_finite] <- pmax(
  rate_bounds[1L],
  pmin(rate_bounds[2L], expected_rate_wins[rate_finite])
)
rate_table <- as.data.table(readRDS(
  file.path(gate_root, "investment_rate_winsorization.rds")
))

identity_pairs <- list(
  va_generated_completed = check$expected_va,
  employment_strict = check$expected_employment,
  routput_strict = check$expected_routput,
  rsales_strict = check$expected_rsales,
  rva_strict = check$expected_rva,
  rprofit_strict = check$expected_rprofit,
  rfixed_strict = check$expected_rfixed,
  lag_year_strict = check$expected_lag_year,
  lag_fixed_assets_orig_strict = check$expected_lag_orig,
  lag_rfixed_strict = check$expected_lag_rfixed,
  consecutive_year_strict = check$expected_consecutive,
  real_fixed_asset_change_strict = check$expected_investment,
  valid_rate_denominator_strict = check$expected_valid_rate,
  investment_rate_change_strict = check$expected_rate,
  investment_rate_change_w005 = expected_rate_wins
)
for (field in names(identity_pairs)) {
  stopifnot(isTRUE(all.equal(check[[field]], identity_pairs[[field]])))
}
stopifnot(
  same_table(
    rate_table,
    data.table(
      variable = "investment_rate_change_w005",
      probability_low = 0.005,
      probability_high = 0.995,
      lower_bound = rate_bounds[1L],
      upper_bound = rate_bounds[2L],
      finite_rows = sum(rate_finite),
      below_bound = sum(
        rate_finite & check$expected_rate < rate_bounds[1L]
      ),
      above_bound = sum(
        rate_finite & check$expected_rate > rate_bounds[2L]
      ),
      changed_rows = sum(
        rate_finite & expected_rate_wins != check$expected_rate
      )
    )
  ),
  all(check$Post == as.integer(check$year >= 2006L)),
  !any(is.infinite(check$investment_rate_change_strict))
)

expected_outcomes <- list(
  ln_employment = fifelse(
    check$expected_employment > 0,
    log(check$expected_employment),
    NA_real_
  ),
  ln_real_output = fifelse(
    check$expected_routput > 0,
    log(check$expected_routput),
    NA_real_
  ),
  ln_real_sales = fifelse(
    check$expected_rsales > 0,
    log(check$expected_rsales),
    NA_real_
  ),
  asinh_real_profit = asinh(check$expected_rprofit),
  asinh_real_va = asinh(check$expected_rva),
  ln_real_fixed_capital = fifelse(
    check$expected_rfixed > 0,
    log(check$expected_rfixed),
    NA_real_
  ),
  asinh_real_investment = asinh(check$expected_investment),
  investment_rate_change_w005 = expected_rate_wins,
  investment_rate_change_raw = check$expected_rate
)
outcomes <- manifest$outcomes
stopifnot(identical(outcomes, names(expected_outcomes)))
outcome_years <- setNames(lapply(outcomes, function(outcome) {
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
}), outcomes)
stopifnot(identical(manifest$outcome_years, outcome_years))
for (outcome in outcomes) {
  stopifnot(isTRUE(all.equal(check[[outcome]], expected_outcomes[[outcome]])))
}

# Reconstruct exact outcome and model-support tables.
outcome_support <- rbindlist(lapply(outcomes, function(outcome) {
  check[, .(
    outcome = outcome,
    rows = .N,
    finite_rows = sum(is.finite(get(outcome))),
    firms = uniqueN(firm_id[is.finite(get(outcome))]),
    positive_rows = sum(get(outcome) > 0, na.rm = TRUE),
    zero_rows = sum(get(outcome) == 0, na.rm = TRUE),
    negative_rows = sum(get(outcome) < 0, na.rm = TRUE)
  ), by = year]
}))[order(outcome, year)]
published_outcome_support <- readRDS(
  file.path(gate_root, "outcome_support_by_year.rds")
)
stopifnot(same_table(outcome_support, published_outcome_support))

model_support <- rbindlist(lapply(outcomes, function(outcome) {
  years <- outcome_years[[outcome]]
  value <- check[
    year %in% years & is.finite(get(outcome)),
    .(
      rows = .N,
      firms = uniqueN(firm_id),
      cities = uniqueN(city),
      so2_target_sd = sd(SO2Target_10pp),
      cod_target_sd = sd(CODTarget_10pp)
    ),
    by = .(year, I1)
  ]
  value[, outcome := outcome]
  setcolorder(value, c("outcome", "year", "I1"))
  value
}))
expected_support <- rbindlist(lapply(outcomes, function(outcome) {
  CJ(
    outcome = outcome,
    year = outcome_years[[outcome]],
    I1 = c("B", "C", "N", "S")
  )
}))
model_support <- merge(
  expected_support,
  model_support,
  by = c("outcome", "year", "I1"),
  all.x = TRUE,
  sort = FALSE
)[order(outcome, year, I1)]
published_model_support <- readRDS(
  file.path(gate_root, "model_support_by_outcome_year_group.rds")
)
stopifnot(
  same_table(model_support, published_model_support),
  !anyNA(model_support),
  all(model_support$rows > 0L),
  all(model_support$cities > 1L),
  all(model_support$so2_target_sd > 0),
  all(model_support$cod_target_sd > 0),
  all(outcomes %in% model_support[year == 2005L, unique(outcome)])
)

group_support <- check[, .(
  rows = .N,
  firms = uniqueN(firm_id),
  cities = uniqueN(city),
  so2_target_sd = sd(SO2Target_10pp),
  cod_target_sd = sd(CODTarget_10pp)
), by = .(I1, year)][order(I1, year)]
stopifnot(same_table(
  group_support,
  readRDS(file.path(gate_root, "group_year_support.rds"))
))
investment_diagnostic <- check[, .(
  rows = .N,
  consecutive_rows = sum(consecutive_year_strict, na.rm = TRUE),
  finite_investment = sum(is.finite(real_fixed_asset_change_strict)),
  valid_rate_rows = sum(valid_rate_denominator_strict, na.rm = TRUE),
  finite_rate_rows = sum(is.finite(investment_rate_change_strict))
), by = year][order(year)]
stopifnot(same_table(
  investment_diagnostic,
  readRDS(file.path(gate_root, "investment_diagnostics.rds"))
))
message(
  "Strict 2004-output gate verification passed: ", nrow(panel),
  " rows / ", uniqueN(panel$firm_id), " firms. No regression was run."
)

