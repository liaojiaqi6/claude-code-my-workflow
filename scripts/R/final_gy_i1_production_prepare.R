# Rebuild the approved ASIF production sample on the final-GY firm identities.
# Inputs: the published final DTA, accounting fields, and assignment references.
# Outputs: a sealed I1 production panel and sample-construction diagnostics.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
set.seed(20261120)
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(haven)
  library(jsonlite)
})
setDTthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/geography_2005_crosswalk.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

root <- "output/final_gy_i1_production_cesd_20261120"
final <- file.path(root, "gate")
stopifnot(!dir.exists(final))
dir.create(root, recursive = TRUE, showWarnings = FALSE)
work <- tempfile(".gate_", tmpdir = root)
dir.create(work)
files <- c(asif = "Data/ASIF_final.dta", receipt = "output/asif_card_gy_final_20261118/published.json",
  targets = "Data/Target_11FYP.dta", pollution = "Data/pollution.dta", prices = "Data/deflator_long.dta",
  transfers = "scripts/config/geography_2005_partial_transfers.csv",
  industry_pairs = "Data/reference/industry_2002/validated/gb1994_to_2002_pairs.csv",
  industry_codes = "Data/reference/industry_2002/gb2002_official_codes.csv")
scripts <- c("final_gy_i1_production_prepare.R", "i1_latest_helpers.R", "geography_2005_crosswalk.R",
  "industry_2002_harmonize.R", "final_gy_i1_hazard_helpers.R", "i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(file.path("scripts/R", scripts))
stamp <- file.info(files[["asif"]])[, c("size", "mtime")]
receipt <- read_json(files[["receipt"]], simplifyVector = TRUE)
pin <- receipt$outputs$ASIF_final
input_md5 <- tools::md5sum(unname(files[names(files) != "asif"]))
stopifnot(isTRUE(receipt$passed), isTRUE(receipt$no_KL_inputs), stamp$size == pin$bytes,
  !anyNA(c(code_md5, input_md5)))
message("Authenticating the published final-GY ASIF DTA.")
stopifnot(identical(digest(file = files[["asif"]], algo = "sha256"), pin$sha256))

field <- c(record_id = "source_record_id", firm_id = "firm_id_final", year = "year",
  preferred = "analysis_preferred", raw_year = "统计时间", ind_code = "行业门类代码",
  region_6 = "省地县码", region_12 = "行政区划代码", city_name = "地区市州盟", county_name = "县区市旗",
  cic2_code = "行业大类代码", cic3_code = "行业中类代码", cic4_code = "行业小类代码",
  cic2_name = "行业大类名称", employment_avg = "全部从业人员年平均人数人",
  employment_end = "年末从业人员合计人", employment_other = "从业人数合计",
  gross_output = "工业总产值_当年价格千元", sales_revenue = "主营业务产品销售收入千元",
  beginning_inventory = "年初存货千元", ending_inventory = "存货千元", total_assets = "资产总计千元",
  current_assets = "流动资产合计千元", fixed_assets = "固定资产合计千元",
  fixed_assets_net = "固定资产净值年平均余额千元", fixed_assets_orig = "固定资产原价合计千元",
  accum_depr = "累计折旧千元", current_depr = "其中本年折旧千元", intermediate = "工业中间投入合计千元",
  vat = "应交增值税千元", op_profit = "营业利润千元")
schema <- read_dta(files[["asif"]], n_max = 0L)
stopifnot(all(unname(field) %in% names(schema)))
message("Reading the final identities and production fields.")
p <- as.data.table(zap_labels(read_dta(files[["asif"]], col_select = tidyselect::all_of(unname(field)))))
setnames(p, unname(field), names(field))
stopifnot(nrow(p) == receipt$source_rows, uniqueN(p$firm_id) == receipt$final_firms,
  !anyNA(p$firm_id), identical(as.integer(p$record_id), seq_len(nrow(p))),
  identical(as.integer(p$year), as.integer(p$raw_year)), all(p$preferred %in% 0:1),
  sum(p$preferred) == 3977312L, !anyDuplicated(p[preferred == 1L, .(firm_id, year)]))
p[, `:=`(record_id = as.integer(record_id), firm_id = as.integer(firm_id), year = as.integer(year))]
p <- p[preferred == 1L & year %between% c(2001L, 2009L)]
numeric_fields <- names(field)[match("employment_avg", names(field)):length(field)]
for (name in numeric_fields) set(p, j = name, value = parse_numeric_text(p[[name]]))
p[, `:=`(employment = fcoalesce(employment_avg, employment_end, employment_other),
  region_primary = normalize_region_code(region_6), region_secondary = trimws(as.character(region_12)))]
p[!grepl("^[0-9]{6}([0-9]{6})?$", region_secondary), region_secondary := NA_character_]
p[, region_original := fcoalesce(substr(region_secondary, 1L, 6L), region_primary)]

message("Applying the 2005 geography and 2002 industry assignments.")
geo <- load_geography_2005_reference()
g <- resolve_geography_2005(p[, .(region_original, year,
  prov = suppressWarnings(as.integer(substr(region_original, 1L, 2L))), city_name, county_name)],
  build_geography_2005_lookup(p$region_original, geo), geo,
  fread(files[["transfers"]], colClasses = c(code = "character")))
industries <- harmonize_industry_rows(p[, .(source_row = record_id, firm_id, year,
  cic2_code, cic3_code, cic4_code, cic2_name)], "ASIF", load_industry_reference_gate2())
stopifnot(nrow(g) == nrow(p), identical(industries$source_row, p$record_id))
p[, `:=`(city = as.integer(g$city_2005), cic2 = as.integer(industries$cic2_2002))]
assignment <- p[, .(rows = .N), by = .(year, geography = g$mapping_status,
  industry = industries$industry_mapping_status)]
input_md5 <- c(input_md5, geo$hashes)
rm(g, industries, geo)

targets <- as.data.table(zap_labels(read_dta(files[["targets"]])))
pollution <- as.data.table(zap_labels(read_dta(files[["pollution"]])))
prices <- as.data.table(zap_labels(read_dta(files[["prices"]])))
targets[, city := as.integer(city)]
pollution[, cic2 := as.integer(cic2)]
prices[, `:=`(cic2 = as.integer(ind2), year = as.integer(year))]
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(pollution$cic2),
  !anyDuplicated(prices[, .(cic2, year)]), all(pollution$year == 2005L))
pollution[, I1 := fcase(SO2_output_4 == 4L & COD_output_4 == 4L, "B",
  SO2_output_4 == 4L, "S", COD_output_4 == 4L, "C",
  !is.na(SO2_output_4) & !is.na(COD_output_4), "N", default = NA_character_)]
stopifnot(identical(sort(pollution[I1 == "S", cic2]), c(25L, 31L, 32L, 33L)),
  identical(sort(pollution[I1 == "C", cic2]), c(13L, 14L, 15L, 27L)),
  identical(sort(pollution[I1 == "B", cic2]), c(22L, 26L, 28L)))
p[targets, on = "city", `:=`(SO2Target_10pp = i.SO2_Target / 10, CODTarget_10pp = i.COD_Target / 10)]
p[pollution, on = "cic2", I1 := i.I1]
p[prices, on = .(cic2, year), `:=`(pj = i.pj, ipj = i.ipj)]

#' Count the same analysis units at each sample-construction step.
sample_count <- function(data, stage) {
  data[, .(stage = stage, rows = .N, firms = uniqueN(firm_id),
    cities = uniqueN(city, na.rm = TRUE), industries = uniqueN(cic2, na.rm = TRUE))]
}
flow <- list(sample_count(p, "Preferred final-GY rows in 2001–2009"))
p <- p[ind_code == "C"]
flow[[2L]] <- sample_count(p, "Manufacturing")
p <- p[!is.na(city) & !is.na(cic2) & !is.na(I1) & is.finite(SO2Target_10pp) &
  is.finite(CODTarget_10pp) & is.finite(pj) & pj > 0 & is.finite(ipj) & ipj > 0]
flow[[3L]] <- sample_count(p, "Complete geography, industry, target and price assignments")
span <- p[, .(first = min(year), last = max(year), ncity = uniqueN(city), nindustry = uniqueN(cic2)), by = firm_id]
p <- p[span[ncity == 1L & nindustry == 1L, .(firm_id)], on = "firm_id", nomatch = 0L]
flow[[4L]] <- sample_count(p, "No observed city or industry switch")
span <- span[ncity == 1L & nindustry == 1L & first <= 2004L]
p <- p[span[, .(firm_id)], on = "firm_id", nomatch = 0L]
flow[[5L]] <- sample_count(p, "First assigned year by 2004")

inventory <- p[year == 2004L, .(record_id, reported_output = gross_output,
  completed_output = sales_revenue - beginning_inventory + ending_inventory)]
output_2004 <- inventory[, .(rows = .N, reported_finite = sum(is.finite(reported_output)),
  constructed_finite = sum(is.finite(completed_output)), constructed_positive = sum(completed_output > 0, na.rm = TRUE),
  constructed_zero = sum(completed_output == 0, na.rm = TRUE), constructed_negative = sum(completed_output < 0, na.rm = TRUE))]
stopifnot(nrow(inventory) > 0L, !anyDuplicated(inventory$record_id))
p[inventory, on = "record_id", gross_output := i.completed_output]
p[, va := gross_output - intermediate + vat]
p <- p[is.finite(total_assets) & is.finite(employment) & is.finite(sales_revenue) & is.finite(gross_output)]
flow[[6L]] <- sample_count(p, "Finite assets, employment, sales and completed output")
p <- p[employment >= 30]
flow[[7L]] <- sample_count(p, "At least 30 employees")
p <- p[!is.finite(current_assets) | current_assets <= total_assets]
flow[[8L]] <- sample_count(p, "Current assets check")
p <- p[(!is.finite(fixed_assets) | fixed_assets <= total_assets) &
  (!is.finite(fixed_assets_net) | fixed_assets_net <= total_assets)]
flow[[9L]] <- sample_count(p, "Fixed and net fixed assets checks")
p <- p[!is.finite(accum_depr) | !is.finite(current_depr) | accum_depr >= current_depr]
flow[[10L]] <- sample_count(p, "Depreciation check")
coverage <- p[, .(retained = .N, min_year = min(year), max_year = max(year)), by = firm_id]
coverage <- coverage[span[, .(firm_id, first, last)], on = "firm_id", nomatch = 0L]
p <- p[coverage[retained >= 4L & min_year == first & max_year == last &
  retained == last - first + 1L, .(firm_id)], on = "firm_id", nomatch = 0L]
setorder(p, firm_id, year)
flow[[11L]] <- sample_count(p, "At least four years and the complete assigned span")
flow <- rbindlist(flow)
print(flow)

limits <- c(0.005, 0.995)
#' Apply the approved pooled winsor bounds to one outcome input.
winsor <- function(name) {
  values <- p[[name]]
  bounds <- as.numeric(quantile(values[is.finite(values)], limits, type = 7L))
  stopifnot(length(bounds) == 2L, all(is.finite(bounds)))
  truncated <- pmax(bounds[1L], pmin(bounds[2L], values))
  set(p, j = paste0(name, "_wins"), value = fifelse(is.finite(values), truncated, values))
  data.table(variable = name, finite = sum(is.finite(values)), lower = bounds[1L], upper = bounds[2L],
    changed = sum(is.finite(values) & values != truncated, na.rm = TRUE))
}
win <- rbindlist(lapply(c("employment", "gross_output", "sales_revenue", "va", "op_profit", "fixed_assets"), winsor))
safe_log <- function(x) log(fifelse(is.finite(x) & x > 0, x, NA_real_))
p[, `:=`(Post = as.integer(year >= 2006L), real_fixed_capital = fixed_assets_wins / ipj * 100,
  ln_employment = safe_log(employment_wins), ln_real_output = safe_log(gross_output_wins / pj * 100),
  ln_real_sales = safe_log(sales_revenue_wins / pj * 100), asinh_real_profit = asinh(op_profit_wins / pj * 100),
  asinh_real_va = asinh(va_wins / pj * 100))]
p[, `:=`(lag_year = shift(year), lag_original = shift(fixed_assets_orig), lag_real_fixed = shift(real_fixed_capital)), by = firm_id]
p[, real_investment := fifelse(year - lag_year == 1L, (fixed_assets_orig - lag_original) / ipj * 100, NA_real_)]
p[, `:=`(ln_real_fixed_capital = safe_log(real_fixed_capital), asinh_real_investment = asinh(real_investment),
  investment_rate_change_raw = fifelse(is.finite(lag_real_fixed) & lag_real_fixed > 0, real_investment / lag_real_fixed, NA_real_))]
win <- rbindlist(list(win, winsor("investment_rate_change_raw")))
setnames(p, "investment_rate_change_raw_wins", "investment_rate_change_w005")

outcomes <- c("ln_employment", "ln_real_output", "ln_real_sales", "asinh_real_profit",
  "asinh_real_va", "ln_real_fixed_capital", "asinh_real_investment",
  "investment_rate_change_w005", "investment_rate_change_raw")
outcome_years <- setNames(rep(list(2001:2009), length(outcomes)), outcomes)
outcome_years[["asinh_real_va"]] <- 2001:2007
outcome_years[outcomes[7:9]] <- rep(list(2002:2007), 3L)
support <- rbindlist(lapply(outcomes, function(outcome) p[, .(outcome = outcome,
  rows = .N, finite = sum(is.finite(get(outcome))), average = mean(get(outcome)[is.finite(get(outcome))])), by = year]))
timing <- p[, .(first = min(year), last = max(year), count = .N), by = firm_id]
stopifnot(!anyDuplicated(p$record_id), !anyDuplicated(p[, .(firm_id, year)]),
  all(timing$first <= 2004L), all(timing$count >= 4L), all(timing$count == timing$last - timing$first + 1L),
  all(p$employment >= 30), setequal(p$I1, c("S", "C", "B", "N")),
  setequal(p$year, 2001:2009), all(diff(flow$rows) <= 0L),
  identical(file.info(files[["asif"]])[, c("size", "mtime")], stamp))
timing <- timing[, .(firms = .N, rows = sum(count)), by = .(last_year = last, post_observed = last >= 2006L)]
group_support <- p[, .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city)), by = .(I1, year)]
panel <- p[, c("record_id", "firm_id", "year", "city", "cic2", "I1", "Post",
  "SO2Target_10pp", "CODTarget_10pp", outcomes), with = FALSE]
saveRDS(panel, file.path(work, "asif_panel.rds"))
diagnostics <- list(asif_sample_flow = flow, asif_2004_output = output_2004, asif_winsor = win,
  asif_outcome_support = support, asif_firm_timing = timing, asif_group_support = group_support,
  asif_assignment = assignment)
for (name in names(diagnostics)) fwrite(diagnostics[[name]], file.path(work, paste0(name, ".csv")))
saveRDS(diagnostics, file.path(work, "diagnostics.rds"))
stopifnot(identical(code_md5, tools::md5sum(names(code_md5))),
  identical(input_md5, tools::md5sum(names(input_md5))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = input_md5,
  final_asif_sha256 = pin$sha256, final_asif_stamp = stamp, outcome_years = outcome_years,
  nobs = nrow(panel), firms = uniqueN(panel$firm_id), session = sessionInfo()))
