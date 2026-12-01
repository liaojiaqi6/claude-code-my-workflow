# ============================================================
# ASIF gate: first year <= 2004 and employment >= 30
# Author: Jiaqi Liao / project research workflow
# Purpose: Build the approved revised ASIF panel before estimation.
# Inputs: Verified preferred ASIF panel and accepted November 10 ASIF source.
# Outputs: Versioned strict panel, diagnostics, and provenance manifests.
# ============================================================

set.seed(20261111)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(haven)
  library(openssl)
})
setDTthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")

data_parent <- "Data/derived/i1_latest_asif_20261110"
preferred_path <- file.path(data_parent, "asif_preferred_panel.rds")
base_manifest_path <- file.path(data_parent, "manifest.rds")
raw_path <- "Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta"
old_strict_panel_path <- file.path(
  data_parent, "strict_2004_output", "asif_strict_2004_panel.rds"
)
old_strict_manifest_path <- file.path(
  data_parent, "strict_2004_output", "manifest.rds"
)
data_work <- file.path(data_parent, ".first2004_emp30_nolast_work")
data_final <- file.path(data_parent, "first2004_emp30_nolast")
output_root <- "output/i1_latest_20261110/asif_first2004_emp30_nolast"
gate_work <- file.path(output_root, ".gate_work")
gate_final <- file.path(output_root, "gate")

stopifnot(
  file.exists(preferred_path),
  file.exists(base_manifest_path),
  file.exists(raw_path),
  file.exists(old_strict_panel_path),
  file.exists(old_strict_manifest_path),
  !dir.exists(data_work),
  !dir.exists(data_final),
  !dir.exists(gate_work),
  !dir.exists(gate_final)
)
dir.create(data_work, recursive = TRUE, showWarnings = FALSE)
dir.create(gate_work, recursive = TRUE, showWarnings = FALSE)

tables <- list()

#' Hash a large file through a streaming binary connection.
#' @param path Existing file path.
#' @return Lowercase SHA-256 digest.
hash_sha256_stream <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  unname(unclass(as.character(openssl::sha256(connection))))
}

#' Save one diagnostic table in both reusable and accessible formats.
#' @param name Artifact stem.
#' @param value Tabular diagnostic.
#' @return NULL invisibly.
save_gate_table <- function(name, value) {
  stopifnot(is.data.frame(value))
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  saveRDS(value, file.path(gate_work, paste0(name, ".rds")))
  fwrite(value, file.path(gate_work, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Count rows and analysis units at one sample-construction stage.
#' @param value Panel at the stage.
#' @param stage Human-readable label.
#' @return One-row data.table.
count_stage <- function(value, stage) {
  data.table(
    stage = stage,
    rows = nrow(value),
    firms = uniqueN(value$firm_id),
    cities = uniqueN(value$city),
    industries = uniqueN(value$cic2)
  )
}

#' Winsorize one finite vector and return its diagnostics.
#' @param value Numeric vector.
#' @param variable Variable label.
#' @param probabilities Lower and upper quantiles.
#' @return List with transformed vector and one-row diagnostic.
winsorize_with_diagnostic <- function(
    value,
    variable,
    probabilities = c(0.005, 0.995)) {
  finite <- is.finite(value)
  stopifnot(any(finite))
  bounds <- quantile(value[finite], probabilities, names = FALSE, type = 7L)
  transformed <- value
  transformed[finite] <- pmax(bounds[1L], pmin(bounds[2L], value[finite]))
  list(
    value = transformed,
    diagnostic = data.table(
      variable = variable,
      probability_low = probabilities[1L],
      probability_high = probabilities[2L],
      lower_bound = bounds[1L],
      upper_bound = bounds[2L],
      finite_rows = sum(finite),
      below_bound = sum(finite & value < bounds[1L]),
      above_bound = sum(finite & value > bounds[2L]),
      changed_rows = sum(finite & transformed != value)
    )
  )
}

# 1. Authenticate the sealed preferred panel ---------------------------------
base_manifest <- readRDS(base_manifest_path)
expected_preferred_md5 <- unname(
  base_manifest$panels_md5[["asif_preferred_panel.rds"]]
)
accepted_asif_sha256 <-
  "37d83c26962c24f73894ca1d6fee099f47e47f8fa36fe596e4cd10a44a7142a7"
expected_old_strict_md5 <- "0cb6c57cdb7b61e693501ac55d5a44a0"
expected_old_manifest_md5 <- "e4df01e843719c20902e1e7aaea3b71e"
actual_asif_sha256 <- hash_sha256_stream(raw_path)
stopifnot(
  identical(base_manifest$status,
    "gate2_data_and_diagnostics_complete; no_regressions_run"),
  identical(
    base_manifest$accepted_dataset_sha256[[raw_path]],
    accepted_asif_sha256
  ),
  identical(actual_asif_sha256, accepted_asif_sha256),
  identical(unname(tools::md5sum(preferred_path)), expected_preferred_md5),
  identical(unname(tools::md5sum(old_strict_panel_path)), expected_old_strict_md5),
  identical(unname(tools::md5sum(old_strict_manifest_path)), expected_old_manifest_md5)
)
preferred <- as.data.table(readRDS(preferred_path))
stopifnot(
  nrow(preferred) == 1941850L,
  uniqueN(preferred$firm_id) == 533632L,
  all(preferred$duplicate_review == 0L),
  !anyDuplicated(preferred$record_id),
  !anyDuplicated(preferred[, .(firm_id, year)]),
  all(preferred$year %in% 2001:2009),
  all(preferred$ind_code == "C"),
  all(preferred$preferred_eligible),
  identical(sort(unique(preferred$I1)), c("B", "C", "N", "S"))
)

# 2. Extract the exact accepted 2004 accounting inputs -----------------------
source_fields <- c(
  "record_id", "year", "duplicate_review", "工业总产值_当年价格千元",
  "主营业务产品销售收入千元", "年初存货千元", "存货千元"
)
inventory <- as.data.table(zap_labels(read_dta(
  raw_path,
  col_select = tidyselect::all_of(source_fields)
)))
setnames(
  inventory,
  source_fields,
  c(
    "record_id", "year", "duplicate_review", "gross_output_reported_raw",
    "sales_revenue_raw", "beginning_inventory", "ending_inventory"
  )
)
inventory <- inventory[year == 2004L]
numeric_fields <- c(
  "gross_output_reported_raw", "sales_revenue_raw",
  "beginning_inventory", "ending_inventory"
)
for (field in numeric_fields) {
  set(inventory, j = field, value = parse_numeric_text(inventory[[field]]))
}
inventory[, gross_output_formula :=
  sales_revenue_raw - beginning_inventory + ending_inventory]
stopifnot(
  nrow(inventory) == 278984L,
  all(inventory$duplicate_review == 0L),
  !anyDuplicated(inventory$record_id),
  all(is.finite(inventory$sales_revenue_raw)),
  all(is.finite(inventory$beginning_inventory)),
  all(is.finite(inventory$ending_inventory)),
  sum(is.finite(inventory$gross_output_reported_raw)) == 0L,
  sum(inventory$gross_output_formula > 0) == 272727L,
  sum(inventory$gross_output_formula == 0) == 5006L,
  sum(inventory$gross_output_formula < 0) == 1251L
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
save_gate_table("formula_2004_diagnostic", formula_diagnostic)
saveRDS(inventory, file.path(data_work, "accepted_2004_inventory_inputs.rds"))
rm(inventory)
invisible(gc())

# 3. Complete output in the preferred panel without overwriting source values -
inventory <- readRDS(file.path(data_work, "accepted_2004_inventory_inputs.rds"))
setkey(inventory, record_id)
preferred[inventory, on = "record_id", `:=`(
  beginning_inventory = i.beginning_inventory,
  ending_inventory = i.ending_inventory,
  gross_output_formula_2004 = i.gross_output_formula
)]
stopifnot(
  preferred[year == 2004L, all(is.finite(gross_output_formula_2004))],
  preferred[year != 2004L, all(is.na(gross_output_formula_2004))]
)
preferred[, `:=`(
  gross_output_reported = gross_output,
  gross_output_completed = fifelse(
    year == 2004L,
    gross_output_formula_2004,
    gross_output
  ),
  gross_output_source = fifelse(
    year == 2004L,
    "constructed_sales_minus_beginning_plus_ending_inventory",
    "reported_current_price_gross_output"
  )
)]
preferred[, va_generated_completed :=
  gross_output_completed - intermediate + vat]

coverage_by_year <- preferred[, .(
  rows = .N,
  completed_finite = sum(is.finite(gross_output_completed)),
  completed_positive = sum(gross_output_completed > 0, na.rm = TRUE),
  completed_zero = sum(gross_output_completed == 0, na.rm = TRUE),
  completed_negative = sum(gross_output_completed < 0, na.rm = TRUE),
  reported_finite = sum(is.finite(gross_output_reported)),
  formula_finite = sum(is.finite(gross_output_formula_2004))
), by = year][order(year)]
save_gate_table("completed_output_coverage_by_year", coverage_by_year)

# 4. Apply the approved strict restrictions in the declared order -------------
sample_flow <- list(count_stage(
  preferred,
  "Complete assigned nonmover firm-years"
))
span <- preferred[, .(
  first_year_strict = min(year),
  last_year_strict = max(year),
  observed_years_strict = uniqueN(year)
), by = firm_id]
eligible_span_ids <- span[
  first_year_strict <= 2004L,
  firm_id
]
strict_span <- preferred[firm_id %chin% eligible_span_ids]
sample_flow[[2L]] <- count_stage(
  strict_span,
  "First year <= 2004; no last-year restriction"
)
rm(preferred, inventory, coverage_by_year, eligible_span_ids)
invisible(gc(full = TRUE))

strict_complete <- strict_span[
  is.finite(total_assets) &
    is.finite(employment) &
    is.finite(gross_output_completed) &
    is.finite(sales_revenue)
]
sample_flow[[3L]] <- count_stage(
  strict_complete,
  "Finite assets, employment, sales, and completed output"
)
employment_threshold_diagnostic <- strict_complete[, .(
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
save_gate_table("employment_threshold_diagnostic", employment_threshold_diagnostic)
rm(strict_span)
strict_employment <- strict_complete[employment >= 30]
sample_flow[[4L]] <- count_stage(
  strict_employment,
  "Employment at least 30"
)
rm(strict_complete)
strict_current_assets <- strict_employment[
  !is.finite(current_assets) | total_assets - current_assets >= 0
]
sample_flow[[5L]] <- count_stage(
  strict_current_assets,
  "Current assets do not exceed total assets when observed"
)
rm(strict_employment)
strict_fixed_assets <- strict_current_assets[
  (!is.finite(fixed_assets) | total_assets - fixed_assets >= 0) &
    (!is.finite(fixed_assets_net) | total_assets - fixed_assets_net >= 0)
]
sample_flow[[6L]] <- count_stage(
  strict_fixed_assets,
  "Fixed and net fixed assets do not exceed total assets when observed"
)
rm(strict_current_assets)
strict_depreciation <- strict_fixed_assets[
  !is.finite(accum_depr) | !is.finite(current_depr) |
    accum_depr - current_depr >= 0
]
sample_flow[[7L]] <- count_stage(
  strict_depreciation,
  "Accumulated less current depreciation is nonnegative when observed"
)
rm(strict_fixed_assets)
invisible(gc(full = TRUE))

remaining <- strict_depreciation[, .(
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
strict <- strict_depreciation[
  firm_id %chin% remaining[
    remaining_years >= 4L & continuous_after_cleaning,
    firm_id
  ]
]
setorder(strict, firm_id, year)
sample_flow[[8L]] <- count_stage(
  strict,
  "At least four years and no within-span gaps after cleaning"
)
sample_flow <- rbindlist(sample_flow)
rm(strict_depreciation, remaining)
invisible(gc(full = TRUE))
save_gate_table("strict_sample_flow", sample_flow)

firm_timing <- strict[, .(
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
  sum(firm_timing_support$firms) == uniqueN(strict$firm_id),
  sum(firm_timing_support$firm_years) == nrow(strict),
  setequal(firm_timing_support$support_class, c("Pre only", "Pre and post")),
  any(last_year_distribution$last_retained_year < 2007L),
  sum(last_year_distribution$firms) == uniqueN(strict$firm_id),
  sum(last_year_distribution$firm_years) == nrow(strict)
)
save_gate_table("firm_timing_support", firm_timing_support)
save_gate_table("last_year_distribution", last_year_distribution)
rm(firm_timing)

stopifnot(
  nrow(strict) > 0L,
  !anyDuplicated(strict$record_id),
  !anyDuplicated(strict[, .(firm_id, year)]),
  all(strict[, uniqueN(city) == 1L, by = firm_id]$V1),
  all(strict[, uniqueN(cic2) == 1L, by = firm_id]$V1),
  all(is.finite(strict$total_assets)),
  all(is.finite(strict$employment)),
  all(strict$employment >= 30),
  all(is.finite(strict$gross_output_completed)),
  all(is.finite(strict$sales_revenue)),
  all(is.finite(strict$pj) & strict$pj > 0),
  all(is.finite(strict$ipj) & strict$ipj > 0),
  all(is.finite(strict$SO2Target_10pp)),
  all(is.finite(strict$CODTarget_10pp))
)

# 5. Freeze the requested pooled winsorization -------------------------------
winsor_map <- c(
  employment = "employment",
  gross_output_completed = "gross_output_completed",
  sales_revenue = "sales_revenue",
  va_generated_completed = "va_generated_completed",
  op_profit = "op_profit",
  fixed_assets = "fixed_assets"
)
winsor_diagnostics <- vector("list", length(winsor_map))
for (index in seq_along(winsor_map)) {
  source_name <- unname(winsor_map[index])
  target_name <- paste0(source_name, "_wins")
  result <- winsorize_with_diagnostic(strict[[source_name]], source_name)
  set(strict, j = target_name, value = result$value)
  winsor_diagnostics[[index]] <- result$diagnostic
}
winsor_diagnostics <- rbindlist(winsor_diagnostics)
save_gate_table("winsorization_diagnostics", winsor_diagnostics)

# 6. Recompute real outcomes and investment on the final cleaned panel --------
strict[, `:=`(
  employment_strict = employment_wins,
  routput_strict = gross_output_completed_wins / pj * 100,
  rsales_strict = sales_revenue_wins / pj * 100,
  rva_strict = va_generated_completed_wins / pj * 100,
  rprofit_strict = op_profit_wins / pj * 100,
  rfixed_strict = fixed_assets_wins / ipj * 100
)]
strict[, `:=`(
  lag_year_strict = shift(year),
  lag_fixed_assets_orig_strict = shift(fixed_assets_orig),
  lag_rfixed_strict = shift(rfixed_strict)
), by = firm_id]
strict[, consecutive_year_strict := year - lag_year_strict == 1L]
strict[, real_fixed_asset_change_strict := fifelse(
  consecutive_year_strict,
  (fixed_assets_orig - lag_fixed_assets_orig_strict) / ipj * 100,
  NA_real_
)]
strict[, valid_rate_denominator_strict :=
  consecutive_year_strict &
    is.finite(lag_rfixed_strict) & lag_rfixed_strict > 0]
strict[, investment_rate_change_strict := fifelse(
  valid_rate_denominator_strict,
  real_fixed_asset_change_strict / lag_rfixed_strict,
  NA_real_
)]
rate_result <- winsorize_with_diagnostic(
  strict$investment_rate_change_strict,
  "investment_rate_change_strict"
)
strict[, investment_rate_change_w005 := rate_result$value]
rate_result$diagnostic[, variable := "investment_rate_change_w005"]
save_gate_table("investment_rate_winsorization", rate_result$diagnostic)

strict[, `:=`(
  Post = as.integer(year >= 2006L),
  ln_employment = fifelse(
    employment_strict > 0,
    log(employment_strict),
    NA_real_
  ),
  ln_real_output = fifelse(
    routput_strict > 0,
    log(routput_strict),
    NA_real_
  ),
  ln_real_sales = fifelse(
    rsales_strict > 0,
    log(rsales_strict),
    NA_real_
  ),
  asinh_real_profit = asinh(rprofit_strict),
  asinh_real_va = asinh(rva_strict),
  ln_real_fixed_capital = fifelse(
    rfixed_strict > 0,
    log(rfixed_strict),
    NA_real_
  ),
  asinh_real_investment = asinh(real_fixed_asset_change_strict),
  investment_rate_change_raw = investment_rate_change_strict
)]

outcomes <- c(
  "ln_employment", "ln_real_output", "ln_real_sales",
  "asinh_real_profit", "asinh_real_va", "ln_real_fixed_capital",
  "asinh_real_investment", "investment_rate_change_w005",
  "investment_rate_change_raw"
)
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
outcome_support <- rbindlist(lapply(outcomes, function(outcome) {
  strict[, .(
    outcome = outcome,
    rows = .N,
    finite_rows = sum(is.finite(get(outcome))),
    firms = uniqueN(firm_id[is.finite(get(outcome))]),
    positive_rows = sum(get(outcome) > 0, na.rm = TRUE),
    zero_rows = sum(get(outcome) == 0, na.rm = TRUE),
    negative_rows = sum(get(outcome) < 0, na.rm = TRUE)
  ), by = year]
}))
save_gate_table("outcome_support_by_year", outcome_support[order(outcome, year)])

model_support <- rbindlist(lapply(outcomes, function(outcome) {
  supported_years <- outcome_years[[outcome]]
  value <- strict[
    year %in% supported_years & is.finite(get(outcome)),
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
)
if (anyNA(model_support)) {
  print(model_support[
    !complete.cases(model_support),
    .(outcome, year, I1, rows, firms, cities, so2_target_sd, cod_target_sd)
  ])
  stop("Outcome-specific model support contains missing cells or statistics.")
}
stopifnot(
  all(model_support$rows > 0L),
  all(model_support$cities > 1L),
  all(model_support$so2_target_sd > 0),
  all(model_support$cod_target_sd > 0),
  all(outcomes %in% model_support[year == 2005L, unique(outcome)])
)
save_gate_table(
  "model_support_by_outcome_year_group",
  model_support[order(outcome, year, I1)]
)

group_support <- strict[, .(
  rows = .N,
  firms = uniqueN(firm_id),
  cities = uniqueN(city),
  so2_target_sd = sd(SO2Target_10pp),
  cod_target_sd = sd(CODTarget_10pp)
), by = .(I1, year)][order(I1, year)]
stopifnot(
  all(group_support$rows > 0L),
  all(group_support$cities > 1L),
  all(group_support$so2_target_sd > 0),
  all(group_support$cod_target_sd > 0)
)
save_gate_table("group_year_support", group_support)

investment_diagnostic <- strict[, .(
  rows = .N,
  consecutive_rows = sum(consecutive_year_strict, na.rm = TRUE),
  finite_investment = sum(is.finite(real_fixed_asset_change_strict)),
  valid_rate_rows = sum(valid_rate_denominator_strict, na.rm = TRUE),
  finite_rate_rows = sum(is.finite(investment_rate_change_strict))
), by = year][order(year)]
save_gate_table("investment_diagnostics", investment_diagnostic)

# 7. Publish the derived panel and gate atomically ----------------------------
saveRDS(strict, file.path(data_work, "asif_first2004_emp30_nolast_panel.rds"))
code_paths <- c(
  "scripts/R/117_i1_asif_first2004_emp30_nolast_gate.R",
  "scripts/R/118_i1_asif_first2004_emp30_nolast_verify.R",
  "scripts/R/i1_latest_helpers.R"
)
input_md5 <- tools::md5sum(c(
  preferred_path, base_manifest_path,
  old_strict_panel_path, old_strict_manifest_path
))
input_inventory <- data.table(
  path = c(
    preferred_path, base_manifest_path,
    old_strict_panel_path, old_strict_manifest_path, raw_path
  ),
  algorithm = c("md5", "md5", "md5", "md5", "sha256"),
  digest = c(unname(input_md5), actual_asif_sha256)
)
artifact_paths <- c(
  file.path(data_work, "accepted_2004_inventory_inputs.rds"),
  file.path(data_work, "asif_first2004_emp30_nolast_panel.rds")
)
artifact_md5 <- tools::md5sum(artifact_paths)
names(artifact_md5) <- basename(artifact_paths)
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
stopifnot(setequal(names(tables), table_stems))
gate_artifacts <- unlist(lapply(table_stems, function(stem) {
  file.path(gate_work, paste0(stem, c(".rds", ".csv")))
}), use.names = FALSE)
gate_artifact_md5 <- tools::md5sum(gate_artifacts)
names(gate_artifact_md5) <- basename(gate_artifacts)
manifest <- list(
  version = "i1_asif_first2004_emp30_nolast_20261112",
  status = "gate_complete; no_regressions_run",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  accepted_asif_sha256 = actual_asif_sha256,
  input_md5 = input_md5,
  input_inventory = input_inventory,
  code_md5 = tools::md5sum(code_paths),
  artifact_md5 = artifact_md5,
  gate_artifact_md5 = gate_artifact_md5,
  formula = list(
    year = 2004L,
    expression = "主营业务产品销售收入千元 - 年初存货千元 + 存货千元",
    source_unit = "thousand RMB",
    label = "constructed, not reported gross output"
  ),
  restriction_order = sample_flow$stage,
  winsor_probabilities = c(0.005, 0.995),
  outcomes = outcomes,
  outcome_years = outcome_years,
  model_count_planned = 90L,
  tables = tables,
  session = sessionInfo()
)
saveRDS(manifest, file.path(data_work, "manifest.rds"))
saveRDS(manifest, file.path(gate_work, "manifest.rds"))

final_rows <- nrow(strict)
final_firms <- uniqueN(strict$firm_id)
rm(
  strict, span, base_manifest, manifest, tables, outcome_support,
  model_support, expected_support, group_support, investment_diagnostic,
  winsor_diagnostics, rate_result
)
invisible(gc(full = TRUE))

published_data <- FALSE
if (!file.rename(data_work, data_final)) {
  stop("Failed to publish strict derived data.")
}
published_data <- TRUE
if (!file.rename(gate_work, gate_final)) {
  rolled_back <- file.rename(data_final, data_work)
  stopifnot(published_data, rolled_back)
  stop("Failed to publish strict Gate; derived data rolled back.")
}
verification_error <- tryCatch({
  verification_environment <- new.env(parent = globalenv())
  sys.source(
    "scripts/R/118_i1_asif_first2004_emp30_nolast_verify.R",
    envir = verification_environment,
    keep.source = FALSE
  )
  rm(verification_environment)
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  gate_rolled_back <- file.rename(gate_final, gate_work)
  data_rolled_back <- file.rename(data_final, data_work)
  stopifnot(gate_rolled_back, data_rolled_back)
  stop(
    "Strict Gate final-path verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message(
  "Published strict 2004-output gate: ", final_rows, " rows / ",
  final_firms, " firms. No regression was run."
)

