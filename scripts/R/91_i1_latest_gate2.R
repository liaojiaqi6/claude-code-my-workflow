# ============================================================
# I1 latest-data Gate 2 preparation (no regressions)
# Author: Jiaqi Liao / project research workflow
# Purpose: Build current ASIF I1 panels and pre-estimation diagnostics.
# Inputs: Accepted ASIF/CARD pair, targets, pollution, price and audit references.
# Outputs: Versioned RDS panels, manifest and aggregate CSV/RDS diagnostics.
# ============================================================

# 0. Setup --------------------------------------------------------------------
library(data.table)
library(digest)
library(haven)
library(jsonlite)
library(stringi)

setDTthreads(4L)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}

source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")

version <- "i1_latest_asif_20261110"
final_data_dir <- file.path("Data", "derived", version)
public_root <- file.path("output", "i1_latest_20261110")
final_audit_dir <- file.path(public_root, "gate2")

if (dir.exists(final_data_dir) || dir.exists(final_audit_dir)) {
  stop("Versioned Gate 2 output already exists; refusing to overwrite it.")
}

dir.create("Data/derived", recursive = TRUE, showWarnings = FALSE)
dir.create(public_root, recursive = TRUE, showWarnings = FALSE)
data_stage <- tempfile(paste0(".", version, "_"), tmpdir = "Data/derived")
audit_stage <- tempfile(".gate2_", tmpdir = public_root)
dir.create(data_stage, recursive = TRUE, showWarnings = FALSE)
dir.create(audit_stage, recursive = TRUE, showWarnings = FALSE)

input_paths <- c(
  asif_analysis = "Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta",
  asif_full = "Data/ASIF1998_2013_KL_panel_fullname_20261110.dta",
  card_links = "output/asif_card_fullname_20261110/firm_registry_links.dta",
  targets = "Data/Target_11FYP.dta",
  pollution = "Data/pollution.dta",
  deflators = "Data/deflator_long.dta",
  geography_partial_transfers =
    "scripts/config/geography_2005_partial_transfers.csv",
  cesd_panel = "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds",
  cesd_zero_missing =
    "Data/derived/industry_2002_20261024/cesd_zero_missing_panel.rds",
  reference_manifest = "config/asif_card_reference.json",
  accepted_validation =
    "quality_reports/asif_card_cleanup_20261110/postarchive_verified.json"
)
stopifnot(all(file.exists(input_paths)))

accepted <- jsonlite::read_json(input_paths[["reference_manifest"]], simplifyVector = TRUE)
validation <- jsonlite::read_json(input_paths[["accepted_validation"]], simplifyVector = TRUE)
stopifnot(
  identical(accepted$final_analysis, input_paths[["asif_analysis"]]),
  identical(accepted$final_full, input_paths[["asif_full"]]),
  accepted$expected$analysis_rows == 3954113,
  accepted$expected$analysis_histories == 876197,
  isTRUE(validation$passed),
  identical(validation$phase, "after"),
  !isTRUE(validation$full_matching_executed),
  isTRUE(validation$raw_inputs_unchanged)
)

validation_data <- as.data.table(validation$accepted_data)
stopifnot(
  setequal(validation_data$path, input_paths[c("asif_analysis", "asif_full")]),
  identical(
    validation_data[path == input_paths[["asif_analysis"]], sha256],
    unname(accepted$dataset_sha256[[input_paths[["asif_analysis"]]]])
  ),
  identical(
    validation_data[path == input_paths[["asif_full"]], sha256],
    unname(accepted$dataset_sha256[[input_paths[["asif_full"]]]])
  ),
  identical(
    as.numeric(file.info(validation_data$path)$size),
    as.numeric(validation_data$stamp.size)
  ),
  all(abs(
    as.numeric(file.info(validation_data$path)$mtime) * 1e9 -
      as.numeric(validation_data$stamp.mtime_ns)
  ) < 1e6)
)

small_inputs <- input_paths[!names(input_paths) %in% c("asif_analysis", "asif_full")]
small_input_md5 <- tools::md5sum(small_inputs)
code_paths <- c(
  "scripts/R/90_i1_latest_master.R",
  "scripts/R/91_i1_latest_gate2.R",
  "scripts/R/92_i1_latest_gate2_verify.R",
  "scripts/R/i1_latest_helpers.R",
  "scripts/R/geography_2005_crosswalk.R",
  "scripts/R/industry_2002_harmonize.R"
)
code_md5 <- tools::md5sum(code_paths)
stopifnot(!anyNA(small_input_md5), !anyNA(code_md5))

tables <- list()

#' Save one aggregate diagnostic as CSV and RDS.
#' @param name Basename.
#' @param value Aggregate data.table.
#' @return NULL invisibly.
export_gate2 <- function(name, value) {
  stopifnot(is.data.frame(value))
  tables[[name]] <<- copy(as.data.table(value))
  fwrite(value, file.path(audit_stage, paste0(name, ".csv")), bom = TRUE)
  saveRDS(value, file.path(audit_stage, paste0(name, ".rds")))
  invisible(NULL)
}

# 1. Schema and source-variable contract --------------------------------------
schema <- read_dta(input_paths[["asif_analysis"]], n_max = 0)
source_map <- c(
  record_id = "record_id",
  kl_firm_id = "kl_firm_id",
  duplicate_review = "duplicate_review",
  year = "year",
  region_6 = "省地县码",
  region_12 = "行政区划代码",
  prov_name = "省自治区直辖市",
  city_name = "地区市州盟",
  county_name = "县区市旗",
  ind_code = "行业门类代码",
  cic2_code = "行业大类代码",
  cic2_name = "行业大类名称",
  cic3_code = "行业中类代码",
  cic4_code = "行业小类代码",
  product1 = "主要业务活动或主要产品1",
  employment_avg = "全部从业人员年平均人数人",
  employment_end = "年末从业人员合计人",
  employment_other = "从业人数合计",
  gross_output = "工业总产值_当年价格千元",
  sales_output = "工业销售产值_当年价格千元",
  value_added_reported = "工业增加值千元",
  total_assets = "资产总计千元",
  fixed_assets = "固定资产合计千元",
  fixed_assets_orig = "固定资产原价合计千元",
  fixed_assets_prod = "其中生产经营用千元",
  accum_depr = "累计折旧千元",
  current_depr = "其中本年折旧千元",
  fixed_assets_net = "固定资产净值年平均余额千元",
  current_assets = "流动资产合计千元",
  long_invest = "长期投资千元",
  vat = "应交增值税千元",
  sales_revenue = "主营业务产品销售收入千元",
  intermediate = "工业中间投入合计千元",
  op_profit = "营业利润千元",
  total_profit = "利润总额千元",
  investment_cash_net = "投资活动产生的现金流星净额千元",
  investment_cash_in = "投资活动产生的现金流入千元",
  investment_cash_out = "投资活动产生的现金流出千元",
  establishment_year = "开业成立时间年",
  registration_type = "登记注册类型",
  ownership = "控股情况"
)
missing_source <- setdiff(unname(source_map), names(schema))
stopifnot(length(missing_source) == 0L)

variable_dictionary <- data.table(
  standardized = names(source_map),
  source = unname(source_map),
  stata_label = vapply(unname(source_map), function(field) {
    label <- attr(schema[[field]], "label")
    if (is.null(label)) "" else as.character(label)
  }, character(1)),
  source_type = vapply(unname(source_map), function(field) {
    class(schema[[field]])[1L]
  }, character(1))
)
export_gate2("variable_dictionary", variable_dictionary)

# 2. Load current ASIF business fields ----------------------------------------
message("Reading selected columns from the accepted ASIF analysis panel.")
panel <- as.data.table(zap_labels(read_dta(
  input_paths[["asif_analysis"]],
  col_select = tidyselect::all_of(unname(source_map))
)))
setnames(panel, old = unname(source_map), new = names(source_map))
panel[, `:=`(
  record_id = as.integer(record_id),
  firm_id = as.character(as.integer(kl_firm_id)),
  year = as.integer(year),
  duplicate_review = as.integer(duplicate_review)
)]
stopifnot(
  nrow(panel) == accepted$expected$analysis_rows,
  all(panel$duplicate_review == 0L),
  !anyDuplicated(panel$record_id),
  !anyDuplicated(panel[, .(firm_id, year)]),
  uniqueN(panel$firm_id) == accepted$expected$analysis_histories
)

export_gate2("asif_year_coverage", panel[, .(
  rows = .N,
  firms = uniqueN(firm_id)
), by = year][order(year)])

panel <- panel[year %in% 2001:2009]
flow_all <- list(count_i1_stage(panel, "Accepted ASIF, 2001-2009"))

numeric_fields <- c(
  "employment_avg", "employment_end", "employment_other", "gross_output",
  "sales_output", "value_added_reported", "total_assets", "fixed_assets",
  "fixed_assets_orig", "fixed_assets_prod", "accum_depr", "current_depr",
  "fixed_assets_net", "current_assets", "long_invest", "vat",
  "sales_revenue", "intermediate", "op_profit", "total_profit",
  "investment_cash_net", "investment_cash_in", "investment_cash_out",
  "establishment_year"
)
for (field in numeric_fields) set(panel, j = field, value = parse_numeric_text(panel[[field]]))

panel[, employment := fcoalesce(employment_avg, employment_end, employment_other)]
panel[, region_primary := normalize_region_code(region_6)]
panel[, region_secondary_raw := trimws(as.character(region_12))]
panel[region_secondary_raw == "", region_secondary_raw := NA_character_]
panel[, region_secondary := fcase(
  grepl("^[0-9]{12}$", region_secondary_raw), substr(region_secondary_raw, 1L, 6L),
  grepl("^[0-9]{6}$", region_secondary_raw), region_secondary_raw,
  default = NA_character_
)]
panel[, `:=`(
  region_original = fcoalesce(region_secondary, region_primary),
  region_source = fcase(
    !is.na(region_secondary), "administrative_code_first6",
    !is.na(region_primary), "province_county_code",
    default = "missing"
  ),
  region_source_conflict = !is.na(region_primary) & !is.na(region_secondary) &
    region_primary != region_secondary,
  source_row = record_id
)]
panel[, prov_raw := suppressWarnings(as.integer(substr(region_original, 1L, 2L)))]
export_gate2("asif_region_source", panel[, .(
  rows = .N,
  firms = uniqueN(firm_id)
), by = .(year, region_source, region_source_conflict)][order(year, region_source)])

# 3. Resolve end-2005 geography on current records ----------------------------
message("Resolving end-2005 geography on current record IDs.")
geo_reference <- load_geography_2005_reference()
geo_lookup <- build_geography_2005_lookup(panel$region_original, geo_reference)
partial_transfers <- fread(
  input_paths[["geography_partial_transfers"]],
  colClasses = c(code = "character")
)
geo_input <- panel[, .(
  region_original,
  year,
  prov = prov_raw,
  city_name = as.character(city_name),
  county_name = as.character(county_name)
)]
geography <- resolve_geography_2005(
  geo_input,
  geo_lookup,
  geo_reference,
  partial_transfers
)
stopifnot(nrow(geography) == nrow(panel))
panel[, `:=`(
  city = as.integer(geography$city_2005),
  prov = as.integer(geography$province_2005),
  geography_status = geography$mapping_status,
  geography_resolved = geography$city_resolved
)]
export_gate2("asif_geography_status", panel[, .(
  rows = .N,
  firms = uniqueN(firm_id)
), by = .(geography_status, geography_resolved)][order(-rows)])

# 4. Harmonize industry without borrowing old row-level decisions -------------
message("Harmonizing industry codes on current record IDs.")
industry_reference <- load_industry_reference_gate2()
industry_input <- panel[, .(
  source_row,
  firm_id,
  year,
  cic2_code,
  cic3_code,
  cic4_code,
  cic2_name
)]
industry_assignments <- harmonize_industry_rows(
  industry_input,
  "ASIF",
  industry_reference
)
stopifnot(nrow(industry_assignments) == nrow(panel))
panel[, `:=`(
  cic2 = industry_assignments$cic2_2002,
  industry_status = industry_assignments$industry_mapping_status,
  industry_resolved = !is.na(industry_assignments$cic2_2002)
)]
export_gate2("asif_industry_status", panel[, .(
  rows = .N,
  firms = uniqueN(firm_id)
), by = .(industry_status, industry_resolved)][order(-rows)])
saveRDS(industry_assignments, file.path(data_stage, "industry_assignments.rds"))

# 5. Attach targets, I1 groups and deflators without dropping rows -------------
targets <- as.data.table(zap_labels(read_dta(input_paths[["targets"]])))
pollution <- as.data.table(zap_labels(read_dta(input_paths[["pollution"]])))
prices <- as.data.table(zap_labels(read_dta(input_paths[["deflators"]])))
targets[, city := as.integer(city)]
pollution[, cic2 := as.integer(cic2)]
prices[, `:=`(cic2 = as.integer(ind2), year = as.integer(year))]
stopifnot(
  !anyDuplicated(targets$city),
  !anyDuplicated(pollution$cic2),
  !anyDuplicated(prices[, .(cic2, year)]),
  all(pollution$year == 2005)
)

target_index <- match(panel$city, targets$city)
pollution_index <- match(panel$cic2, pollution$cic2)
price_index <- match(paste(panel$cic2, panel$year), paste(prices$cic2, prices$year))
panel[, `:=`(
  SO2Target_raw = targets$SO2_Target[target_index],
  CODTarget_raw = targets$COD_Target[target_index],
  I1_so2 = as.integer(pollution$SO2_output_4[pollution_index] == 4L),
  I1_cod = as.integer(pollution$COD_output_4[pollution_index] == 4L),
  pj = prices$pj[price_index],
  ipj = prices$ipj[price_index]
)]
panel[, `:=`(
  SO2Target_10pp = SO2Target_raw / 10,
  CODTarget_10pp = CODTarget_raw / 10
)]
panel[, I1 := fcase(
  I1_so2 == 1L & I1_cod == 1L, "B",
  I1_so2 == 1L, "S",
  I1_cod == 1L, "C",
  !is.na(I1_so2) & !is.na(I1_cod), "N",
  default = NA_character_
)]
panel[, va_generated := gross_output - intermediate + vat]
panel[, `:=`(
  routput = gross_output / pj * 100,
  rsales = sales_revenue / pj * 100,
  rva = va_generated / pj * 100,
  rprofit = op_profit / pj * 100,
  rfixed = fixed_assets / ipj * 100
)]

# The accepted ASIF file has a source-wide structural gap in both gross-output
# fields in 2004. Preserve that missingness rather than silently substituting
# sales or the old constant-price field, which would change the outcome concept.
core_coverage_fields <- c(
  "employment", "gross_output", "sales_output", "sales_revenue", "op_profit",
  "fixed_assets", "fixed_assets_orig", "fixed_assets_net"
)
core_coverage <- rbindlist(lapply(core_coverage_fields, function(variable) {
  panel[, .(
    variable = variable,
    rows = .N,
    finite_rows = sum(is.finite(get(variable))),
    missing_rows = sum(!is.finite(get(variable)))
  ), by = year]
}))
export_gate2("asif_core_outcome_coverage_by_year", core_coverage[order(variable, year)])
stopifnot(
  panel[year == 2004L, sum(is.finite(gross_output))] == 0L,
  panel[year != 2004L, sum(is.finite(gross_output))] > 0L
)

i1_groups <- unique(pollution[, .(
  cic2,
  I1_so2 = as.integer(SO2_output_4 == 4L),
  I1_cod = as.integer(COD_output_4 == 4L)
)])
i1_groups[, I1 := fcase(
  I1_so2 == 1L & I1_cod == 1L, "B",
  I1_so2 == 1L, "S",
  I1_cod == 1L, "C",
  default = "N"
)]
export_gate2("i1_industry_groups", i1_groups[order(I1, cic2)])
stopifnot(
  identical(sort(i1_groups[I1 == "C", cic2]), c(13L, 14L, 15L, 27L)),
  identical(sort(i1_groups[I1 == "S", cic2]), c(25L, 31L, 32L, 33L)),
  identical(sort(i1_groups[I1 == "B", cic2]), c(22L, 26L, 28L))
)

assignment_valid <- !is.na(panel$ind_code) & panel$ind_code == "C" &
  fcoalesce(panel$geography_resolved, FALSE) &
  fcoalesce(panel$industry_resolved, FALSE) &
  is.finite(panel$SO2Target_raw) &
  is.finite(panel$CODTarget_raw) & !is.na(panel$I1) &
  is.finite(panel$pj) & panel$pj > 0 & is.finite(panel$ipj) & panel$ipj > 0
stopifnot(!anyNA(assignment_valid))

target_city <- unique(panel[assignment_valid, .(
  city,
  SO2Target_raw,
  CODTarget_raw,
  SO2Target_10pp,
  CODTarget_10pp
)])
stopifnot(
  nrow(target_city) == 305L,
  target_city[, uniqueN(SO2Target_raw), by = city][, max(V1)] == 1L,
  target_city[, uniqueN(CODTarget_raw), by = city][, max(V1)] == 1L
)
target_support <- rbindlist(list(
  summarize_policy_target(target_city$SO2Target_raw, "SO2Target_raw"),
  summarize_policy_target(target_city$CODTarget_raw, "CODTarget_raw"),
  summarize_policy_target(target_city$SO2Target_10pp, "SO2Target_10pp"),
  summarize_policy_target(target_city$CODTarget_10pp, "CODTarget_10pp")
))
export_gate2("target_support", target_support)

flow_all[[2L]] <- count_i1_stage(panel[ind_code == "C"], "Manufacturing rows")
flow_all[[3L]] <- count_i1_stage(
  panel[ind_code == "C" & geography_resolved],
  "Manufacturing with resolved geography"
)
flow_all[[4L]] <- count_i1_stage(
  panel[ind_code == "C" & geography_resolved & industry_resolved],
  "Manufacturing with resolved geography and industry"
)
flow_all[[5L]] <- count_i1_stage(panel[assignment_valid], "Complete I1/target/price assignment")
export_gate2("asif_assignment_flow", rbindlist(flow_all, fill = TRUE))

# 6. Preferred observed-firm sample -------------------------------------------
assigned <- panel[assignment_valid]
saveRDS(assigned, file.path(data_stage, "asif_assigned_panel.rds"))
preferred <- copy(assigned)
switches <- preferred[, .(
  observed_years = uniqueN(year),
  first_year = min(year),
  last_year = max(year),
  n_cities = uniqueN(city),
  n_industries = uniqueN(cic2),
  has_pre = any(year < 2006L),
  has_post = any(year >= 2006L)
), by = firm_id]
switches[, `:=`(
  city_switch = n_cities > 1L,
  industry_switch = n_industries > 1L,
  preferred_eligible = n_cities == 1L & n_industries == 1L
)]
export_gate2("preferred_firm_eligibility", switches[, .(
  firms = .N
), by = .(city_switch, industry_switch, has_pre, has_post, preferred_eligible)])
preferred <- preferred[switches[preferred_eligible == TRUE], on = "firm_id", nomatch = 0L]
setorder(preferred, firm_id, year)

# Consecutive-year investment diagnostics; no primary definition is frozen here.
preferred[, `:=`(
  lag_year = shift(year),
  lag_fixed_assets_orig = shift(fixed_assets_orig),
  lag_fixed_assets_net = shift(fixed_assets_net)
), by = firm_id]
preferred[, consecutive_year := year - lag_year == 1L]
preferred[, `:=`(
  real_fixed_asset_change = fifelse(
    consecutive_year,
    (fixed_assets_orig - lag_fixed_assets_orig) / ipj * 100,
    NA_real_
  ),
  real_net_investment_legacy = fifelse(
    consecutive_year,
    (fixed_assets_orig - lag_fixed_assets_orig - current_depr) / ipj * 100,
    NA_real_
  ),
  real_gross_investment_netbook = fifelse(
    consecutive_year,
    (fixed_assets_net - lag_fixed_assets_net + current_depr) / ipj * 100,
    NA_real_
  ),
  real_net_asset_change = fifelse(
    consecutive_year,
    (fixed_assets_net - lag_fixed_assets_net) / ipj * 100,
    NA_real_
  )
)]
preferred[, lag_rfixed := shift(rfixed), by = firm_id]
preferred[, valid_rate_denominator :=
  consecutive_year & is.finite(lag_rfixed) & lag_rfixed > 0]
preferred[, `:=`(
  investment_rate_change = fifelse(
    valid_rate_denominator,
    real_fixed_asset_change / lag_rfixed,
    NA_real_
  ),
  investment_rate_net_legacy = fifelse(
    valid_rate_denominator,
    real_net_investment_legacy / lag_rfixed,
    NA_real_
  ),
  investment_rate_gross_netbook = fifelse(
    valid_rate_denominator,
    real_gross_investment_netbook / lag_rfixed,
    NA_real_
  )
)]
stopifnot(
  all(is.finite(preferred[valid_rate_denominator == TRUE, lag_rfixed])),
  !any(preferred[valid_rate_denominator == TRUE, lag_rfixed <= 0]),
  !any(is.infinite(preferred$investment_rate_change)),
  !any(is.infinite(preferred$investment_rate_net_legacy)),
  !any(is.infinite(preferred$investment_rate_gross_netbook))
)

investment_variables <- c(
  "real_fixed_asset_change",
  "real_net_investment_legacy",
  "real_gross_investment_netbook",
  "real_net_asset_change",
  "investment_rate_change",
  "investment_rate_net_legacy",
  "investment_rate_gross_netbook",
  "long_invest",
  "investment_cash_net",
  "investment_cash_in",
  "investment_cash_out"
)
investment_diagnostics <- rbindlist(lapply(investment_variables, function(variable) {
  preferred[, summarize_i1_outcome(.SD, variable, "preferred"), by = year]
}))
export_gate2("investment_measurement_diagnostics", investment_diagnostics)

preferred_outcomes <- c(
  "employment", "routput", "rsales", "rprofit", "rva", "rfixed",
  investment_variables
)
outcome_diagnostics <- rbindlist(lapply(preferred_outcomes, function(variable) {
  summarize_i1_outcome(preferred, variable, "preferred")
}))
export_gate2("preferred_outcome_diagnostics", outcome_diagnostics)
export_gate2("preferred_sample_flow", rbindlist(list(
  count_i1_stage(assigned, "Complete assigned firm-years"),
  count_i1_stage(
    assigned[switches[n_cities == 1L & n_industries == 1L],
      on = "firm_id", nomatch = 0L],
    "Exclude observed city/industry movers"
  ),
  count_i1_stage(
    preferred,
    "Retain unbalanced observed firms; no pre/post survival screen"
  )
)))
saveRDS(preferred, file.path(data_stage, "asif_preferred_panel.rds"))
saveRDS(switches, file.path(data_stage, "asif_preferred_firm_flags.rds"))

# 7. Historical-cleaning replication sample ----------------------------------
# Adapt one legacy complete-case condition to the accepted source: nominal
# gross output is structurally absent for every 2004 observation. Keep the 2004
# firm-year for panel-continuity screening and let gross-output regressions use
# their own outcome-specific complete cases. No proxy value is imputed.
replication <- copy(preferred)
replication_flow <- list(count_i1_stage(
  replication,
  "Complete assigned nonmover firm-years with pre/post support"
))
span <- replication[, .(
  first_year = min(year),
  last_year = max(year),
  observed_years = uniqueN(year)
), by = firm_id]
replication <- replication[span[
  first_year <= 2004L & last_year >= 2007L
], on = "firm_id", nomatch = 0L]
replication_flow[[2L]] <- count_i1_stage(replication, "Old entry/survival-window rules")
replication <- replication[
  is.finite(total_assets) & is.finite(employment) &
    (year == 2004L | is.finite(gross_output)) &
    is.finite(sales_revenue) & employment >= 30 &
    (!is.finite(current_assets) | total_assets - current_assets >= 0) &
    (!is.finite(fixed_assets) | total_assets - fixed_assets >= 0) &
    (!is.finite(fixed_assets_net) | total_assets - fixed_assets_net >= 0) &
    (!is.finite(accum_depr) | !is.finite(current_depr) |
      accum_depr - current_depr >= 0)
]
replication_flow[[3L]] <- count_i1_stage(
  replication,
  "Old financial rules; allow structural 2004 gross-output gap"
)
remaining_span <- replication[, .(remaining_years = uniqueN(year)), by = firm_id]
remaining_span <- merge(
  remaining_span,
  span[, .(firm_id, first_year, last_year)],
  by = "firm_id",
  all.x = TRUE,
  sort = FALSE
)
remaining_span[, continuous_after_cleaning :=
  remaining_years == last_year - first_year + 1L]
replication <- replication[remaining_span[
  remaining_years >= 4L & continuous_after_cleaning
], on = "firm_id", nomatch = 0L]
replication_flow[[4L]] <- count_i1_stage(
  replication,
  "Old four-year and no-within-span-gap rules"
)

winsor_fields <- c(
  employment = "employment",
  va_generated = "va_generated",
  op_profit = "op_profit",
  fixed_assets = "fixed_assets",
  gross_output = "gross_output",
  sales_revenue = "sales_revenue"
)
for (new_name in paste0(names(winsor_fields), "_wins")) {
  source_name <- winsor_fields[[sub("_wins$", "", new_name)]]
  replication[, (new_name) := winsorize_finite(get(source_name))]
}
replication[, `:=`(
  routput = gross_output_wins / pj * 100,
  rsales = sales_revenue_wins / pj * 100,
  rva = va_generated_wins / pj * 100,
  rprofit = op_profit_wins / pj * 100,
  rfixed = fixed_assets_wins / ipj * 100,
  employment = employment_wins
)]
stopifnot(all(replication[, uniqueN(city) == 1L, by = firm_id]$V1))
stopifnot(all(replication[, uniqueN(cic2) == 1L, by = firm_id]$V1))
replication_flow[[5L]] <- count_i1_stage(
  replication,
  "Confirmed observed city/industry nonmovers"
)
setorder(replication, firm_id, year)
export_gate2("replication_sample_flow", rbindlist(replication_flow))
saveRDS(replication, file.path(data_stage, "asif_replication_panel.rds"))

# 8. CESD Gate 2 reference summary --------------------------------------------
cesd_panels <- list(
  base = as.data.table(readRDS(input_paths[["cesd_panel"]])),
  zero_to_missing = as.data.table(readRDS(input_paths[["cesd_zero_missing"]]))
)
cesd_support <- rbindlist(lapply(names(cesd_panels), function(variant) {
  cesd <- cesd_panels[[variant]]
  stopifnot(
    all(c("I1", "city", "firm_id", "year", "cic2", "SO2Target", "CODTarget") %in%
      names(cesd)),
    !anyDuplicated(cesd[, .(firm_id, year)]),
    setequal(cesd$year, 2001:2009),
    identical(sort(unique(cesd$I1)), c("B", "C", "N", "S")),
    identical(sort(unique(cesd[I1 == "C", cic2])), c(13L, 14L, 15L, 27L)),
    identical(sort(unique(cesd[I1 == "S", cic2])), c(25L, 31L, 32L, 33L)),
    identical(sort(unique(cesd[I1 == "B", cic2])), c(22L, 26L, 28L)),
    all(cesd[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1),
    all(cesd$has_pre),
    all(cesd$has_post),
    all(cesd$Post == as.integer(cesd$year >= 2006L))
  )
  target_check <- unique(cesd[, .(city, SO2Target, CODTarget)])
  target_check <- merge(
    target_check,
    target_city[, .(city, SO2Target_raw, CODTarget_raw)],
    by = "city",
    all.x = TRUE
  )
  stopifnot(
    !anyNA(target_check[, .(SO2Target_raw, CODTarget_raw)]),
    all(target_check$SO2Target == target_check$SO2Target_raw),
    all(target_check$CODTarget == target_check$CODTarget_raw)
  )
  cesd[, .(
    rows = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    industries = uniqueN(cic2)
  ), by = .(I1, year)][, variant := variant]
}))
export_gate2("cesd_i1_support", cesd_support[order(variant, I1, year)])
rm(cesd_panels)
invisible(gc())

# 9. CARD status dictionary for the revised exit endpoint ---------------------
message("Auditing current CARD statuses for the revised exit endpoint.")
card_columns <- c(
  "kl_firm_id", "incumbent", "usable_link", "status", "reg_status_raw",
  "reg_approval_date", "reg_establishment_date", "entity_id",
  "registry_histories", "source_last_year"
)
card <- as.data.table(zap_labels(read_dta(
  input_paths[["card_links"]],
  col_select = tidyselect::all_of(card_columns)
)))
card[, `:=`(
  firm_id = as.character(as.integer(kl_firm_id)),
  status_normalized = normalize_registry_status(reg_status_raw),
  exact_cancelled = normalize_registry_status(reg_status_raw) == "注销",
  exact_revoked = normalize_registry_status(reg_status_raw) == "吊销"
)]
placeholder_status <- c("暂无", "未公开", "暂未公开", "未知")
card[, `:=`(
  administrative_exit_exact = fcoalesce(exact_cancelled, FALSE) |
    fcoalesce(exact_revoked, FALSE),
  invalid_registry_chronology = !is.na(reg_approval_date) &
    !is.na(reg_establishment_date) &
    reg_approval_date < reg_establishment_date
)]
card[, registry_status_observed := usable_link == 1L &
  !is.na(status_normalized) &
  !status_normalized %chin% placeholder_status &
  !invalid_registry_chronology]
card[, `:=`(
  administrative_exit = fifelse(
    registry_status_observed,
    administrative_exit_exact,
    NA
  ),
  cancelled_exit = fifelse(registry_status_observed, exact_cancelled, NA),
  revoked_exit = fifelse(registry_status_observed, exact_revoked, NA)
)]
stopifnot(
  !anyDuplicated(card$firm_id),
  all(is.na(card[usable_link != 1L, administrative_exit])),
  all(is.na(card[usable_link != 1L, cancelled_exit])),
  all(is.na(card[usable_link != 1L, revoked_exit])),
  all(is.na(card[
    status_normalized %chin% placeholder_status | invalid_registry_chronology,
    administrative_exit
  ])),
  all(is.na(card[
    status_normalized %chin% placeholder_status | invalid_registry_chronology,
    cancelled_exit
  ])),
  all(is.na(card[
    status_normalized %chin% placeholder_status | invalid_registry_chronology,
    revoked_exit
  ]))
)

status_exclusions <- card[, .(
  histories = .N,
  incumbents = sum(incumbent == 1L),
  exact_administrative_status = sum(administrative_exit_exact),
  dated = sum(!is.na(reg_approval_date))
), by = .(
  unusable_link = usable_link != 1L,
  missing_status = is.na(status_normalized),
  placeholder_status = status_normalized %chin% placeholder_status,
  invalid_registry_chronology
)]
export_gate2("card_status_observability_exclusions", status_exclusions)

status_dictionary <- card[, .(
  histories = .N,
  incumbents = sum(incumbent == 1, na.rm = TRUE),
  usable_links = sum(usable_link == 1, na.rm = TRUE),
  dated = sum(!is.na(reg_approval_date)),
  administrative_exit = sum(administrative_exit_exact, na.rm = TRUE),
  cancelled = sum(exact_cancelled, na.rm = TRUE),
  revoked = sum(exact_revoked, na.rm = TRUE)
), by = .(reg_status_raw, status_normalized)][order(-histories)]
export_gate2("card_status_dictionary", status_dictionary)
export_gate2("card_exit_status_summary", card[, .(
  histories = .N,
  incumbents = sum(incumbent == 1, na.rm = TRUE),
  usable_links = sum(usable_link == 1, na.rm = TRUE),
  dated = sum(!is.na(reg_approval_date))
), by = .(
  registry_status_observed,
  administrative_exit,
  cancelled_exit,
  revoked_exit
)])
saveRDS(card[, .(
  firm_id,
  entity_id,
  incumbent,
  usable_link,
  status,
  reg_status_raw,
  status_normalized,
  reg_approval_date,
  reg_establishment_date,
  registry_histories,
  source_last_year,
  invalid_registry_chronology,
  registry_status_observed,
  administrative_exit,
  cancelled_exit,
  revoked_exit,
  administrative_exit_exact,
  exact_cancelled,
  exact_revoked
)], file.path(data_stage, "card_exit_statuses.rds"))

# 10. Exit risk panel ----------------------------------------------------------
# Source-last-year values already cover full-source rows excluded by the
# duplicate review. The shared-entity maximum protects against apparent exits
# created when one registry entity spans multiple accepted ASIF histories.
card[, approval_year := as.integer(format(as.Date(reg_approval_date), "%Y"))]
entity_presence <- card[
  usable_link == 1L & !is.na(entity_id),
  .(shared_entity_last_year = max(source_last_year, na.rm = TRUE)),
  by = entity_id
]
card <- merge(card, entity_presence, by = "entity_id", all.x = TRUE, sort = FALSE)
card[, full_presence_last_year := pmax(
  source_last_year,
  shared_entity_last_year,
  na.rm = TRUE
)]
stopifnot(
  all(is.finite(card$source_last_year)),
  all(card$full_presence_last_year >= card$source_last_year)
)

stable_firms <- switches[preferred_eligible == TRUE, firm_id]
incumbent_firms <- card[incumbent == 1L, firm_id]
exit_origins <- assigned[
  firm_id %in% stable_firms & firm_id %in% incumbent_firms & year %in% 2001:2008
]
exit_flow <- list(
  count_i1_stage(
    assigned[firm_id %in% incumbent_firms],
    "Assigned observations for 2001-2005 incumbents"
  ),
  count_i1_stage(
    assigned[firm_id %in% stable_firms & firm_id %in% incumbent_firms],
    "Exclude observed city/industry movers"
  ),
  count_i1_stage(exit_origins, "Observed 2001-2008 risk origins")
)

endpoint_columns <- c(
  "firm_id", "entity_id", "usable_link", "registry_status_observed",
  "status_normalized", "reg_approval_date", "reg_establishment_date",
  "invalid_registry_chronology", "approval_year",
  "administrative_exit", "cancelled_exit", "revoked_exit",
  "source_last_year", "shared_entity_last_year", "full_presence_last_year"
)
exit_risk <- merge(
  exit_origins[, .(
    firm_id,
    origin_record_id = record_id,
    origin_year = year,
    city,
    prov,
    cic2,
    I1,
    SO2Target_raw,
    CODTarget_raw,
    SO2Target_10pp,
    CODTarget_10pp
  )],
  card[, ..endpoint_columns],
  by = "firm_id",
  all.x = TRUE,
  sort = FALSE
)
exit_risk[, `:=`(
  year = origin_year + 1L,
  Post = as.integer(origin_year + 1L >= 2006L),
  asif_disappearance = as.integer(origin_year == full_presence_last_year)
)]

#' Construct a dated registry outcome for one exact-status component.
#' @param observed Logical indicator that the registry outcome is observed.
#' @param status_flag Logical exact-status indicator.
#' @param horizon Maximum years after the terminal ASIF observation.
#' @return Integer outcome with unknown registry cases retained as missing.
make_registry_window <- function(observed, status_flag, horizon) {
  date_required_but_missing <- observed & status_flag & is.na(exit_risk$approval_year)
  known <- observed & !date_required_but_missing
  result <- rep(NA_integer_, nrow(exit_risk))
  result[known] <- as.integer(
    exit_risk$asif_disappearance[known] == 1L &
      status_flag[known] &
      exit_risk$approval_year[known] >=
        exit_risk$full_presence_last_year[known] + 1L &
      exit_risk$approval_year[known] <=
        exit_risk$full_presence_last_year[known] + horizon
  )
  result
}

for (horizon in 1:5) {
  exit_risk[, (paste0("admin_exit_w", horizon)) := make_registry_window(
    !is.na(administrative_exit),
    fcoalesce(administrative_exit, FALSE),
    horizon
  )]
  exit_risk[, (paste0("cancel_exit_w", horizon)) := make_registry_window(
    !is.na(cancelled_exit),
    fcoalesce(cancelled_exit, FALSE),
    horizon
  )]
  exit_risk[, (paste0("revoke_exit_w", horizon)) := make_registry_window(
    !is.na(revoked_exit),
    fcoalesce(revoked_exit, FALSE),
    horizon
  )]
}
setorder(exit_risk, firm_id, year)
exit_risk[, transition_id := .I]

window_columns <- c(
  "asif_disappearance",
  paste0("admin_exit_w", 1:5),
  paste0("cancel_exit_w", 1:5),
  paste0("revoke_exit_w", 1:5)
)
stopifnot(
  !anyDuplicated(exit_risk[, .(firm_id, year)]),
  setequal(exit_risk$year, 2002:2009),
  all(exit_risk$Post == as.integer(exit_risk$year >= 2006L)),
  !any(exit_risk[full_presence_last_year > origin_year, asif_disappearance] == 1L),
  all(exit_risk[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1)
)
for (prefix in c("admin", "cancel", "revoke")) {
  outcomes <- paste0(prefix, "_exit_w", 1:5)
  for (horizon in 2:5) {
    earlier <- exit_risk[[outcomes[horizon - 1L]]]
    later <- exit_risk[[outcomes[horizon]]]
    stopifnot(all(earlier[!is.na(earlier) & !is.na(later)] <=
      later[!is.na(earlier) & !is.na(later)]))
  }
}

exit_support <- rbindlist(lapply(window_columns, function(outcome) {
  observed <- is.finite(exit_risk[[outcome]])
  exit_risk[observed, .(
    outcome = outcome,
    transitions = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    events = sum(get(outcome)),
    pre_transitions = sum(year < 2006L),
    post_transitions = sum(year >= 2006L)
  )]
}))
exit_group_year_support <- rbindlist(lapply(window_columns, function(outcome) {
  exit_risk[is.finite(get(outcome)), .(
    outcome = outcome,
    transitions = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    events = sum(get(outcome)),
    so2_target_sd = sd(SO2Target_10pp),
    cod_target_sd = sd(CODTarget_10pp)
  ), by = .(year, I1)]
}))
exit_design_support <- rbindlist(lapply(window_columns, function(outcome) {
  value <- exit_risk[is.finite(get(outcome)), .(
    transitions = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    so2_target_sd = sd(SO2Target_10pp),
    cod_target_sd = sd(CODTarget_10pp)
  ), by = I1]
  value[, outcome := outcome]
  setcolorder(value, c("outcome", "I1"))
  value
}))
stopifnot(
  all(exit_design_support[, uniqueN(I1) == 4L, by = outcome]$V1),
  nrow(exit_group_year_support) == length(window_columns) * 8L * 4L,
  all(exit_group_year_support[
    , uniqueN(I1) == 4L & setequal(year, 2002:2009),
    by = outcome
  ]$V1),
  all(exit_design_support[
    I1 %chin% c("S", "C", "B"),
    so2_target_sd > 0 & cod_target_sd > 0
  ]),
  all(exit_group_year_support[
    I1 %chin% c("S", "C", "B"),
    so2_target_sd > 0 & cod_target_sd > 0
  ])
)
exit_estimation_rows <- setNames(lapply(window_columns, function(outcome) {
  exit_risk[is.finite(get(outcome)), transition_id]
}), window_columns)
stopifnot(all(vapply(exit_estimation_rows, function(rows) {
  length(rows) > 0L && !anyDuplicated(rows)
}, logical(1))))
component_support <- rbindlist(lapply(
  c("administrative_exit", "cancelled_exit", "revoked_exit"),
  function(component) {
    value <- card[firm_id %in% incumbent_firms]
    data.table(
      component = component,
      histories = nrow(value),
      usable_links = sum(value$usable_link == 1L),
      observed_status = sum(value$registry_status_observed),
      exact_status = sum(fcoalesce(value[[component]], FALSE)),
      dated_exact_status = sum(
        fcoalesce(value[[component]], FALSE) & !is.na(value$approval_year)
      )
    )
  }
))
export_gate2("exit_sample_flow", rbindlist(exit_flow))
export_gate2("exit_window_support", exit_support)
export_gate2("exit_group_year_support", exit_group_year_support)
export_gate2("exit_design_support", exit_design_support)
export_gate2("exit_status_component_support", component_support)
saveRDS(exit_risk, file.path(data_stage, "exit_risk_panel.rds"))
saveRDS(
  exit_estimation_rows,
  file.path(data_stage, "exit_estimation_rows.rds")
)
saveRDS(
  card[, ..endpoint_columns],
  file.path(data_stage, "exit_firm_endpoints.rds")
)

# 11. Seal and publish Gate 2 artifacts ---------------------------------------
stopifnot(
  identical(small_input_md5, tools::md5sum(small_inputs)),
  nrow(preferred) > 0L,
  nrow(replication) > 0L,
  nrow(exit_risk) > 0L,
  identical(sort(unique(preferred$I1)), c("B", "C", "N", "S")),
  all(preferred$firm_id %in% panel$firm_id)
)

panel_paths <- file.path(data_stage, c(
  "industry_assignments.rds",
  "asif_assigned_panel.rds",
  "asif_preferred_panel.rds",
  "asif_preferred_firm_flags.rds",
  "asif_replication_panel.rds",
  "card_exit_statuses.rds",
  "exit_risk_panel.rds",
  "exit_estimation_rows.rds",
  "exit_firm_endpoints.rds"
))
panel_md5 <- tools::md5sum(panel_paths)
names(panel_md5) <- basename(panel_paths)
manifest <- list(
  version = version,
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  status = "gate2_data_and_diagnostics_complete; no_regressions_run",
  accepted_dataset_sha256 = accepted$dataset_sha256,
  accepted_counts = accepted$expected,
  small_inputs_md5 = small_input_md5,
  code_md5 = code_md5,
  panels_md5 = panel_md5,
  tables = tables,
  i1_rule = list(
    cod_only = c(13L, 14L, 15L, 27L),
    so2_only = c(25L, 31L, 32L, 33L),
    both = c(22L, 26L, 28L)
  ),
  exit_status_rule = list(
    primary = c("注销", "吊销"),
    components = c("注销", "吊销"),
    matching = "NFKC-normalized exact equality; no unrestricted substring match"
  ),
  target_scale = list(
    raw_unit = "percentage points",
    regression_unit = "10 percentage points",
    divisor = 10
  ),
  gross_output_2004 = list(
    structural_missing = TRUE,
    imputed = FALSE,
    regression_handling = "outcome-specific complete cases"
  ),
  regression_status = "Not run; Gate 2 review required",
  session = sessionInfo()
)
saveRDS(manifest, file.path(data_stage, "manifest.rds"))
write_json(
  list(
    version = version,
    status = manifest$status,
    regression_status = manifest$regression_status,
    exit_status_rule = manifest$exit_status_rule,
    target_scale = manifest$target_scale,
    gross_output_2004 = manifest$gross_output_2004,
    accepted_counts = manifest$accepted_counts
  ),
  file.path(audit_stage, "gate2_summary.json"),
  pretty = TRUE,
  auto_unbox = TRUE
)

data_parent <- normalizePath("Data/derived", winslash = "/", mustWork = TRUE)
audit_parent <- normalizePath(public_root, winslash = "/", mustWork = TRUE)
data_stage_abs <- normalizePath(data_stage, winslash = "/", mustWork = TRUE)
audit_stage_abs <- normalizePath(audit_stage, winslash = "/", mustWork = TRUE)
stopifnot(
  identical(dirname(data_stage_abs), data_parent),
  identical(dirname(audit_stage_abs), audit_parent),
  !dir.exists(final_data_dir),
  !dir.exists(final_audit_dir)
)
final_data_abs <- file.path(data_parent, version)
final_audit_abs <- file.path(audit_parent, "gate2")
moved_data <- file.rename(data_stage_abs, final_data_abs)
if (!moved_data) stop("Failed to publish the Gate 2 data directory.")
moved_audit <- file.rename(audit_stage_abs, final_audit_abs)
if (!moved_audit) {
  rolled_back <- file.rename(final_data_abs, data_stage_abs)
  stopifnot(rolled_back)
  stop("Failed to publish the Gate 2 audit directory; data publication rolled back.")
}

message("Gate 2 data construction complete. No regression was run.")
