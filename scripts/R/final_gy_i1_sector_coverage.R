# Data preparation and industry coverage only. No models are fitted here.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(digest)
  library(jsonlite)
})
setDTthreads(4L)
code <- file.path("scripts/R", c("final_gy_i1_sector_coverage.R", "i1_latest_helpers.R",
  "geography_2005_crosswalk.R", "industry_2002_harmonize.R",
  "geography_2005_cesd_measures.R", "final_gy_i1_hazard_helpers.R",
  "i1_latest_regression_helpers.R"))
for (path in code[2:6]) source(path, encoding = "UTF-8")
code_md5 <- tools::md5sum(code)

root <- "output/final_gy_i1_industrial_20261123"
final <- file.path(root, "gate")
stopifnot(!dir.exists(final))
work <- tempfile(".coverage_", tmpdir = root)
dir.create(work)
reference_files <- c(
  receipt = "output/asif_card_gy_final_20261118/published.json",
  historical_intensity = "Data/industry.dta", pollution = "Data/pollution.dta",
  targets = "Data/Target_11FYP.dta", prices = "Data/deflator_long.dta",
  divisions = "Data/reference/industry_2002/gb2002_official_codes.csv",
  industry_pairs = "Data/reference/industry_2002/validated/gb1994_to_2002_pairs.csv",
  appendix_pairs = "Data/reference/industry_2002/candidate_crosswalk_mirror.csv",
  appendix_53 = "Data/reference/industry_2002/ocr/page_058.png",
  appendix_54 = "Data/reference/industry_2002/ocr/page_059.png",
  transfers = "scripts/config/geography_2005_partial_transfers.csv",
  cesd_raw = "Data/CESD0110_raw.dta",
  cesd_geography = "Data/derived/geography_2005_audit/cesd_row_crosswalk.rds",
  cesd_industry = "Data/derived/industry_2002_20261024/cesd_industry_assignments.rds",
  cesd_prior = "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds",
  cesd_manifest = "Data/derived/industry_2002_20261024/manifest.rds",
  asif_prior = "output/final_gy_i1_production_cesd_20261120/gate/asif_panel.rds",
  asif_manifest = "output/final_gy_i1_production_cesd_20261120/gate/manifest.rds",
  exit_prior = file.path(archived_root, "gate", "transitions.rds"),
  exit_manifest = file.path(archived_root, "gate", "manifest.rds"),
  so2_page = file.path(root, "sources/so2.html"),
  cod_page = file.path(root, "sources/cod.html"),
  output_page = file.path(root, "sources/output.html"))
input_md5 <- tools::md5sum(unname(reference_files))
stopifnot(!anyNA(c(input_md5, code_md5)))
verified_sha <- c(
  so2_page = "544ecabc4ad1f904139fb7e7565acd1442fa8d396b79a6a43a1e8c56bc1c2237",
  cod_page = "4af9fe7b89ddf1ad6477c66a7c77d00f188773ea32955c96fc2107b7acbe0941",
  output_page = "26d9ff90ca44aa5b61a2187f7418161f69ee0838aee964decedf3f2132b7ab88",
  appendix_pairs = "7a3a08b7f83147175fe00ea4c501480820ce6ffb79ffe7fc4d6cb1ce9f30e597",
  appendix_53 = "9d37190d84effb35bcfa6c36b283146de89fd93ed97ce10a7e957af74a48b227",
  appendix_54 = "cd78b279ebf1bac9e30efc5838ea0e2dfd09b23df2134e7c45ccd313de9c1b87")
verified_inputs <- vapply(reference_files[names(verified_sha)], digest, "",
  algo = "sha256", file = TRUE)
stopifnot(identical(verified_inputs, verified_sha))
source_urls <- c(
  so2_page = "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922837.html",
  cod_page = "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922846.html",
  output_page = "https://www.stats.gov.cn/sj/ndsj/2006/html/N1404C.HTM")

mining <- 6:11
manufacturing <- c(13:37, 39:43)
utilities <- 44:46
divisions <- fread(reference_files[["divisions"]], colClasses = c(code = "integer"))
divisions <- divisions[level == 2L & code %in% c(mining, manufacturing, utilities),
  .(cic2 = code, division = name)][order(cic2)]
divisions[, sector := fcase(cic2 %in% mining, "B", cic2 %in% utilities, "D", default = "C")]
industry_reference <- load_industry_reference_gate2()

# Mining pairs were checked against Appendix B, printed pp. 53–54. Utility
# pairs have prior visual verification. Each certified pair stays in its division.
mining_source <- fread(reference_files[["appendix_pairs"]], colClasses = "integer")
mining_pairs <- mining_source[GB94 %/% 100L %in% mining & GB02 %/% 100L %in% mining,
  .(old_code = GB94, new_code = GB02)]
utility_pairs <- industry_reference$pairs[old_code %/% 100L %in% utilities &
  new_code %/% 100L %in% utilities, .(old_code, new_code)]
bd_pairs <- rbindlist(list(mining_pairs, utility_pairs))
bd_current <- industry_reference$official[level == 4L & code %/% 100L %in% c(mining, utilities), code]
stopifnot(nrow(mining_pairs) == 54L, nrow(utility_pairs) == 11L,
  uniqueN(mining_pairs$old_code) == 51L, uniqueN(mining_pairs$new_code) == 33L,
  !anyDuplicated(bd_pairs), all(bd_pairs$old_code %/% 100L == bd_pairs$new_code %/% 100L),
  setequal(setdiff(bd_current, 4620L), bd_pairs$new_code),
  nrow(industry_reference$pairs[old_code == 7550L & new_code == 4620L]) == 1L)

# Resolve formerly unresolved B/D records only at the analysis division level,
# using their own valid hierarchy and the edition rules for each source.
early_industry <- function(rows, current, dataset) {
  eligible <- which(rows$year %in% 2001:2002 & rows$raw_sector %chin% c("B", "D") & is.na(current))
  e <- rows[eligible, .(code2 = normalize_industry_code(cic2_code),
    code3 = normalize_industry_code(cic3_code), code4 = normalize_industry_code(cic4_code),
    label = cic2_name, raw_sector)]
  e[, conflict := (!is.na(code4) & !is.na(code3) & code4 %/% 10L != code3) |
    (!is.na(code4) & !is.na(code2) & code4 %/% 100L != code2) |
    (!is.na(code3) & !is.na(code2) & code3 %/% 10L != code2)]
  e[, source_code := fcoalesce(code4, code3, code2)]
  e[, divisor := fcase(!is.na(code4), 100L, !is.na(code3), 10L, default = 1L)]
  e[, division := source_code %/% divisor]
  codes <- if (dataset == "ASIF") bd_pairs$old_code else unique(c(bd_pairs$old_code, bd_current))
  e[, valid := source_code %in% (codes %/% (100L %/% divisor[1L])), by = divisor]
  official2 <- industry_reference$official[level == 2L]
  normalize_label <- function(s) gsub("[[:space:]]+", "", as.character(s))
  observed_label <- official2$code[match(normalize_label(e$label), normalize_label(official2$name))]
  wrong_label <- !is.na(observed_label) & observed_label != e$division
  adopt <- which(!e$conflict & e$valid & !wrong_label &
    ((e$raw_sector == "B" & e$division %in% mining) | (e$raw_sector == "D" & e$division %in% utilities)))
  current[eligible[adopt]] <- e$division[adopt]
  list(cic2 = current, supplemented = eligible[adopt])
}

# Extract 2-digit divisions from a specific national total and skip subindustry rows.
read_nbs_column <- function(file, encoding, total, column) {
  page <- xml2::read_html(file, encoding = encoding)
  cell_rows <- lapply(xml2::xml_find_all(page, "//tr"), function(row) {
    trimws(xml2::xml_text(xml2::xml_find_all(row, "./td | ./th"), trim = TRUE))
  })
  anchor <- which(vapply(cell_rows, function(row) {
    length(row) >= column && identical(row[column], total)
  }, logical(1)))
  stopifnot(length(anchor) > 0L)
  after <- cell_rows[seq.int(anchor[1L] + 1L, length(cell_rows))]
  valid <- vapply(after, function(row) {
    length(row) >= column && nzchar(row[1L]) && !startsWith(row[1L], "#") &&
      grepl("^[0-9]+([.][0-9]+)?$", row[column])
  }, logical(1))
  values <- head(after[valid], nrow(divisions))
  clean_label <- function(x) gsub("[[:space:][:punct:]、（）]", "", x)
  name_seen <- clean_label(vapply(values, "[", "", 1L))
  name_expected <- clean_label(divisions$division)
  stopifnot(length(values) == 39L, all(startsWith(name_expected, name_seen)))
  as.numeric(vapply(values, "[", "", column))
}
divisions[, SO2 := read_nbs_column(reference_files[["so2_page"]], "UTF-8", "1980.47", 3L)]
divisions[, COD := read_nbs_column(reference_files[["cod_page"]], "UTF-8", "4931701.3", 5L) / 10000]
divisions[, output := read_nbs_column(reference_files[["output_page"]], "GB18030", "251619.50", 3L)]
history <- as.data.table(zap_labels(read_dta(reference_files[["historical_intensity"]])))
published <- as.data.table(zap_labels(read_dta(reference_files[["pollution"]])))
setorder(history, cic2_code)
setorder(published, cic2)
mfg <- divisions[sector == "C"]
stopifnot(identical(as.integer(history$cic2_code), mfg$cic2),
  identical(as.integer(published$cic2), mfg$cic2),
  all(history$year == 2005L), all(published$year == 2005L),
  all(abs(history$SO2 - mfg$SO2) < 2e-5),
  all(abs(history$COD - mfg$COD) < 2e-5),
  all(abs(history$output - mfg$output) < 0.002),
  all(is.finite(divisions$output) & divisions$output > 0))
cutoff <- c(SO2 = unname(quantile(published$SO2_output, .75, type = 2)),
  COD = unname(quantile(published$COD_output, .75, type = 2)))
stopifnot(identical(published$SO2_output > cutoff[["SO2"]], published$SO2_output_4 == 4),
  identical(published$COD_output > cutoff[["COD"]], published$COD_output_4 == 4))
divisions[, high_so2 := SO2 / output > cutoff[["SO2"]]]
divisions[, high_cod := COD / output > cutoff[["COD"]]]
divisions[published, on = "cic2",
  `:=`(high_so2 = i.SO2_output_4 == 4, high_cod = i.COD_output_4 == 4)]
divisions[, I1 := fcase(high_so2 & high_cod, "B", high_so2, "S", high_cod, "C", default = "N")]

targets <- as.data.table(zap_labels(read_dta(reference_files[["targets"]])))
prices <- as.data.table(zap_labels(read_dta(reference_files[["prices"]])))
targets[, city := as.integer(city)]
prices[, `:=`(cic2 = as.integer(ind2), year = as.integer(year))]
prices <- prices[year %in% 2001:2009 & is.finite(pj) & pj > 0 & is.finite(ipj) & ipj > 0,
  .(cic2, year, pj, ipj)]
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(prices[, .(cic2, year)]))
divisions[prices[, .(price_years = .N), by = cic2], on = "cic2", price_years := i.price_years]
divisions[is.na(price_years), price_years := 0L]
stopifnot(all(divisions[cic2 != 11L, price_years] == 9L), divisions[cic2 == 11L, price_years] == 0L)
fwrite(divisions, file.path(work, "industry_reference.csv"), bom = TRUE)
message("All 30 published manufacturing inputs and I1 assignments reproduced.")
print(divisions[sector != "C", .(cic2, SO2, COD, output, I1, price_years)])

# Aggregate counts keep reported sectors distinct from resolved analysis sectors.
stages <- list()
industry_year <- list()
record_stage <- function(data, dataset, stage, sector_col = "sector") {
  key <- paste(dataset, stage)
  count <- data[, .(rows = .N, firms = uniqueN(firm_id),
    cities = uniqueN(city, na.rm = TRUE), known_divisions = uniqueN(cic2, na.rm = TRUE)),
    by = .(sector = get(sector_col))]
  count[, `:=`(dataset = dataset, stage = stage)]
  stages[[key]] <<- count
  count_year <- data[, .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city, na.rm = TRUE)),
    by = .(sector = get(sector_col), cic2, year)]
  count_year[, `:=`(dataset = dataset, stage = stage)]
  industry_year[[key]] <<- count_year
}
join_design <- function(p) {
  p[divisions, on = "cic2", `:=`(I1 = i.I1, sector = i.sector)]
  p[targets, on = "city", `:=`(SO2Target = i.SO2_Target, CODTarget = i.COD_Target)]
  p[, complete_targets := is.finite(SO2Target) & is.finite(CODTarget)]
  invisible(p)
}
firm_support <- function(p) {
  p[, .(first = min(year), last = max(year), cities = uniqueN(city), industries = uniqueN(cic2)), by = firm_id]
}

paired <- "Data/ASIF_CARD_final.dta"
stamp <- file.info(paired)[, c("size", "mtime")]
receipt <- read_json(reference_files[["receipt"]], simplifyVector = TRUE)
pin <- receipt$outputs$ASIF_CARD_final
stopifnot(isTRUE(receipt$passed), isTRUE(receipt$all_source_rows_preserved),
  isTRUE(receipt$no_KL_inputs), stamp$size == pin$bytes)
message("Authenticating the paired final-GY files and reading the common ASIF fields.")
stopifnot(identical(digest(file = paired, algo = "sha256"), pin$sha256))
fields <- c(record_id = "source_record_id", firm_id = "firm_id_final", year = "year",
  preferred = "analysis_preferred", raw_year = "统计时间", raw_sector = "行业门类代码",
  region_6 = "省地县码", region_12 = "行政区划代码", city_name = "地区市州盟", county_name = "县区市旗",
  cic2_code = "行业大类代码", cic3_code = "行业中类代码", cic4_code = "行业小类代码",
  cic2_name = "行业大类名称", usable = "card_link_usable", card_group = "card_reg_group_id",
  status_raw = "card_status_raw", approval = "card_approval_date", establishment = "card_estab_date")
accounts <- c(employment_avg = "全部从业人员年平均人数人", employment_end = "年末从业人员合计人",
  employment_other = "从业人数合计", gross_output = "工业总产值_当年价格千元",
  sales_revenue = "主营业务产品销售收入千元", beginning_inventory = "年初存货千元",
  ending_inventory = "存货千元", total_assets = "资产总计千元", current_assets = "流动资产合计千元",
  fixed_assets = "固定资产合计千元", fixed_assets_net = "固定资产净值年平均余额千元",
  fixed_assets_orig = "固定资产原价合计千元", accum_depr = "累计折旧千元",
  current_depr = "其中本年折旧千元", intermediate = "工业中间投入合计千元",
  vat = "应交增值税千元", op_profit = "营业利润千元")
fields <- c(fields, accounts)
all_rows <- as.data.table(zap_labels(read_dta(paired, col_select = tidyselect::all_of(unname(fields)))))
setnames(all_rows, unname(fields), names(fields))
for (name in c("record_id", "firm_id", "year", "raw_year", "usable", "card_group")) {
  set(all_rows, j = name, value = as.integer(all_rows[[name]]))
}
stopifnot(nrow(all_rows) == receipt$source_rows, uniqueN(all_rows$firm_id) == receipt$final_firms,
  identical(all_rows$record_id, seq_len(nrow(all_rows))), identical(all_rows$year, all_rows$raw_year),
  !anyNA(all_rows$firm_id), all(all_rows$preferred %in% 0:1), sum(all_rows$preferred) == 3977312L,
  !anyDuplicated(all_rows[preferred == 1L, .(firm_id, year)]),
  all(all_rows$usable %in% 0:1), sum(all_rows$usable) == receipt$matched_rows)

presence <- all_rows[, .(firm_last_year = max(year),
  incumbent = any(preferred == 1L & year %between% c(2001L, 2005L))), by = firm_id]
group_presence <- all_rows[usable == 1L, .(group_last_year = max(year)), by = card_group]
asif <- all_rows[preferred == 1L & year %in% 2001:2009]
rm(all_rows)
invisible(gc())
for (name in names(accounts)) set(asif, j = name, value = parse_numeric_text(asif[[name]]))
asif[, `:=`(employment = fcoalesce(employment_avg, employment_end, employment_other),
  region_primary = normalize_region_code(region_6), region_secondary = trimws(as.character(region_12)))]
asif[!grepl("^[0-9]{6}([0-9]{6})?$", region_secondary), region_secondary := NA_character_]
asif[, region_original := fcoalesce(substr(region_secondary, 1L, 6L), region_primary)]

message("Resolving final-GY geography and industry before accounting or endpoint restrictions.")
geo <- load_geography_2005_reference()
input_md5 <- c(input_md5, geo$hashes)
geo_result <- resolve_geography_2005(asif[, .(region_original, year,
  prov = suppressWarnings(as.integer(substr(region_original, 1L, 2L))), city_name, county_name)],
  build_geography_2005_lookup(asif$region_original, geo), geo,
  fread(reference_files[["transfers"]], colClasses = c(code = "character")))
aligned <- harmonize_industry_rows(asif[, .(source_row = record_id, firm_id, year,
  cic2_code, cic3_code, cic4_code, cic2_name)], "ASIF", industry_reference)
stopifnot(nrow(geo_result) == nrow(asif), identical(aligned$source_row, asif$record_id))
asif_bd <- early_industry(asif, as.integer(aligned$cic2_2002), "ASIF")
asif[, `:=`(city = as.integer(geo_result$city_2005), cic2 = asif_bd$cic2)]
rm(geo, geo_result, aligned)
join_design(asif)
asif[prices, on = .(cic2, year), `:=`(pj = i.pj, ipj = i.ipj)]
asif[presence, on = "firm_id", `:=`(firm_last_year = i.firm_last_year, incumbent = i.incumbent)]
asif[group_presence, on = "card_group", group_last_year := i.group_last_year]
asif_scope <- asif[raw_sector %chin% c("B", "C", "D") & raw_sector == sector]
record_stage(asif, "ASIF", "01 Source firm-years", "raw_sector")
record_stage(asif[asif_bd$supplemented], "ASIF", "01a Early Appendix B resolutions", "raw_sector")
record_stage(asif_scope, "ASIF", "02 Resolved industry in the reported sector")
mismatch <- asif[, .(rows = .N, firms = uniqueN(firm_id)), by = .(raw_sector, sector)]
fwrite(mismatch, file.path(work, "asif_reported_resolved_sector.csv"))
scope <- asif_scope[complete_targets & !is.na(I1)]
record_stage(scope, "ASIF", "03 Both city targets and I1")
rm(asif_scope)

# The timing and accounting restrictions are the same for each sector.
production_rows <- function(p) {
  span <- firm_support(p)[cities == 1L & industries == 1L & first <= 2004L]
  p <- p[span[, .(firm_id)], on = "firm_id", nomatch = 0L]
  p[year == 2004L, gross_output := sales_revenue - beginning_inventory + ending_inventory]
  p <- p[is.finite(total_assets) & is.finite(employment) & is.finite(sales_revenue) &
    is.finite(gross_output) & employment >= 30]
  p <- p[(!is.finite(current_assets) | current_assets <= total_assets) &
    (!is.finite(fixed_assets) | fixed_assets <= total_assets) &
    (!is.finite(fixed_assets_net) | fixed_assets_net <= total_assets) &
    (!is.finite(accum_depr) | !is.finite(current_depr) | accum_depr >= current_depr)]
  counts <- p[, .(retained = .N, min_year = min(year), max_year = max(year)), by = firm_id]
  counts <- counts[span[, .(firm_id, first, last)], on = "firm_id", nomatch = 0L]
  p <- p[counts[retained >= 4L & min_year == first & max_year == last &
    retained == last - first + 1L, .(firm_id)], on = "firm_id", nomatch = 0L]
  setorder(p, firm_id, year)
  p
}
priced <- scope[is.finite(pj) & is.finite(ipj)]
asif_prior_manifest <- readRDS(reference_files[["asif_manifest"]])
prior_asif <- readRDS(reference_files[["asif_prior"]])
stopifnot(identical(asif_prior_manifest$artifacts[["asif_panel.rds"]],
    unname(input_md5[reference_files[["asif_prior"]]])),
  identical(production_rows(priced[sector == "C"])$record_id, prior_asif$record_id))
record_stage(priced, "ASIF", "04 Valid production and capital prices")
price_free <- production_rows(scope)
record_stage(price_free, "ASIF", "05 Accounting and panel rules without price screen")
prod <- production_rows(priced)
record_stage(prod, "ASIF", "06 Production and investment panel")

prod[, va := gross_output - intermediate + vat]
winsor <- function(x) {
  bounds <- unname(quantile(x[is.finite(x)], c(.005, .995), type = 7L))
  fifelse(is.finite(x), pmax(bounds[1L], pmin(bounds[2L], x)), x)
}
for (name in c("employment", "gross_output", "sales_revenue", "va", "op_profit", "fixed_assets")) {
  set(prod, j = paste0(name, "_wins"), value = winsor(prod[[name]]))
}
safe_log <- function(x) log(fifelse(is.finite(x) & x > 0, x, NA_real_))
prod[, `:=`(Post = as.integer(year >= 2006L), real_fixed_capital = fixed_assets_wins / ipj * 100,
  ln_employment = safe_log(employment_wins), ln_real_output = safe_log(gross_output_wins / pj * 100),
  ln_real_sales = safe_log(sales_revenue_wins / pj * 100), asinh_real_profit = asinh(op_profit_wins / pj * 100),
  asinh_real_va = asinh(va_wins / pj * 100))]
prod[, `:=`(lag_year = shift(year), lag_original = shift(fixed_assets_orig),
  lag_real_fixed = shift(real_fixed_capital)), by = firm_id]
prod[, real_investment := fifelse(year - lag_year == 1L, (fixed_assets_orig - lag_original) / ipj * 100, NA_real_)]
prod[, `:=`(ln_real_fixed_capital = safe_log(real_fixed_capital),
  asinh_real_investment = asinh(real_investment),
  investment_rate_change_raw = fifelse(is.finite(lag_real_fixed) & lag_real_fixed > 0,
    real_investment / lag_real_fixed, NA_real_))]
prod[, `:=`(investment_rate_change_w005 = winsor(investment_rate_change_raw),
  SO2Target_10pp = SO2Target / 10, CODTarget_10pp = CODTarget / 10)]
outcomes <- names(asif_prior_manifest$outcome_years)
saveRDS(prod[, c("record_id", "firm_id", "year", "city", "cic2", "I1", "Post",
  "SO2Target_10pp", "CODTarget_10pp", outcomes), with = FALSE], file.path(work, "asif_panel.rds"))
rm(price_free, prod, prior_asif, priced)
invisible(gc())

# Rebuild both exit endpoints against full final-firm and CARD-group histories.
record_stage(asif[incumbent & year < 2009L], "ASIF–CARD", "01 Source transition origins", "raw_sector")
record_stage(asif[incumbent & year < 2009L & usable == 1L], "ASIF–CARD", "02 Usable CARD links", "raw_sector")
make_transitions <- function(p) {
  p <- p[incumbent == TRUE]
  p <- p[firm_support(p)[cities == 1L & industries == 1L, .(firm_id)], on = "firm_id", nomatch = 0L]
  p <- p[year < 2009L, .(firm_id, origin_record_id = record_id, origin_year = year, year,
    city, cic2, I1, sector, usable, status_raw, approval, establishment, firm_last_year, group_last_year,
    SO2 = SO2Target / 10, COD = CODTarget / 10)]
  p[, `:=`(Post = as.integer(origin_year >= 2005L),
    last_presence = pmax(firm_last_year, group_last_year, na.rm = TRUE),
    status = normalize_registry_status(status_raw),
    approval_year = as.integer(format(approval, "%Y")))]
  p[, `:=`(registry_known = usable == 1L & !is.na(status) &
      !status %chin% c("暂无", "未公开", "暂未公开", "未知") &
      (is.na(approval) | is.na(establishment) | approval >= establishment),
    asif_disappearance = as.integer(origin_year == last_presence))]
  for (prefix in c("admin", "cancel", "revoke")) {
    category <- switch(prefix, admin = c("注销", "吊销"), cancel = "注销", revoke = "吊销")
    is_status <- p$status %chin% category
    known <- p$registry_known & (!is_status | !is.na(p$approval_year))
    for (window in 1:5) {
      event <- p$asif_disappearance == 1L & is_status & !is.na(p$approval_year) &
        p$approval_year >= p$origin_year + 1L & p$approval_year <= p$origin_year + window
      set(p, j = paste0(prefix, "_exit_w", window), value = fifelse(known, as.integer(event), NA_integer_))
    }
  }
  setorder(p, firm_id, year)
  p
}
exit_prior_manifest <- readRDS(reference_files[["exit_manifest"]])
stopifnot(identical(unname(exit_prior_manifest$artifacts[reference_files[["exit_prior"]]]),
  unname(input_md5[reference_files[["exit_prior"]]])))
exit_prior <- readRDS(reference_files[["exit_prior"]])
exit_fields <- c("origin_record_id", "firm_id", "origin_year", "city", "cic2", "I1",
  "SO2", "COD", exit_prior_manifest$outcomes)
old_exit <- make_transitions(scope[sector == "C"])
stopifnot(isTRUE(all.equal(old_exit[, ..exit_fields], exit_prior[, ..exit_fields],
  check.attributes = FALSE)))
exit <- make_transitions(scope)
record_stage(exit, "ASIF–CARD", "03 Eligible origins, terminal disappearance")
record_stage(exit[!is.na(admin_exit_w5)], "ASIF–CARD", "04 Known administrative endpoint")
exit[, `:=`(year = year + 1L, transition_id = .I)]
stopifnot(!anyDuplicated(exit[, .(firm_id, year)]),
  all(exit$admin_exit_w5 <= exit$asif_disappearance, na.rm = TRUE))
saveRDS(exit[, c("transition_id", "year", "Post", "last_presence", exit_fields), with = FALSE],
  file.path(work, "transitions.rds"))
rm(asif, scope, presence, group_presence, exit, exit_prior, old_exit)
invisible(gc())

message("Auditing CESD before and after the existing whole-firm restrictions.")
cesd_manifest <- readRDS(reference_files[["cesd_manifest"]])
stopifnot(identical(unname(cesd_manifest$inputs[reference_files[c("cesd_raw", "cesd_geography")]]),
  unname(input_md5[reference_files[c("cesd_raw", "cesd_geography")]])),
  identical(unname(cesd_manifest$panels[reference_files[c("cesd_industry", "cesd_prior")]]),
    unname(input_md5[reference_files[c("cesd_industry", "cesd_prior")]])))
cesd <- as.data.table(zap_labels(read_dta(reference_files[["cesd_raw"]])))
cesd[, `:=`(source_row = .I, firm_id = firm_CESD, year = as.integer(year), raw_sector = ind_code)]
cesd <- cesd[year %in% 2001:2009]
cg <- readRDS(reference_files[["cesd_geography"]])
ci <- readRDS(reference_files[["cesd_industry"]])
g <- match(cesd$source_row, cg$source_row)
i <- match(cesd$source_row, ci$source_row)
stopifnot(!anyNA(c(g, i)), !anyDuplicated(cesd[, .(firm_id, year)]),
  identical(as.character(cesd$firm_id), as.character(cg$firm_id[g])),
  identical(cesd$year, as.integer(cg$year[g])),
  identical(as.character(cesd$region6), cg$region_original[g]),
  identical(as.character(cesd$firm_id), as.character(ci$firm_id[i])),
  identical(cesd$year, as.integer(ci$year[i])))
cesd[, `:=`(city = as.integer(cg$city_2005[g]), prov = as.integer(cg$province_2005[g]),
  cic2 = as.integer(ci$cic2_2002[i]))]
cesd_bd <- early_industry(cesd, cesd$cic2, "CESD")
cesd[, cic2 := cesd_bd$cic2]
join_design(cesd)
record_stage(cesd, "CESD", "01 Source firm-years", "raw_sector")
record_stage(cesd[cesd_bd$supplemented], "CESD", "01a Early Appendix B resolutions", "raw_sector")
record_stage(cesd[!is.na(I1)], "CESD", "02 Resolved industrial divisions")
firm_checks <- cesd[, .(ok = !any(is.na(city) | is.na(prov) | is.na(cic2) |
    fcoalesce(city %/% 100L != prov, TRUE)) & uniqueN(city) == 1L & uniqueN(cic2) == 1L),
  by = firm_id]
cesd <- cesd[firm_checks[ok == TRUE, .(firm_id)], on = "firm_id", nomatch = 0L]
record_stage(cesd[!is.na(I1)], "CESD", "03 Whole-history assignment and stayer rules")
cesd <- cesd[!is.na(I1) & complete_targets]
record_stage(cesd, "CESD", "04 Both city targets and I1")
cesd[, `:=`(has_pre = any(year < 2006L), has_post = any(year >= 2006L)), by = firm_id]
cesd <- cesd[has_pre & has_post]
cesd[, Post := as.integer(year >= 2006L)]
setorder(cesd, source_row)
prior_cesd <- readRDS(reference_files[["cesd_prior"]])
stopifnot(identical(cesd[sector == "C", source_row], prior_cesd$source_row))
record_stage(cesd, "CESD", "05 Pollution behavior panel")
measured <- cesd_measure_base(cesd)
measure_columns <- c("source_row", "firm_id", "year", "city", "cic2", "I1", "Post", "has_pre", "has_post",
  "SO2Target", "CODTarget", "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "cod_gen_tons", "so2_gen_tons", "cod_removal_share", "so2_removal_share",
  "ww_facility", "exhaust_facility", "cod_tons", "so2_tons")
stopifnot(isTRUE(all.equal(measured[sector == "C", ..measure_columns], prior_cesd[, ..measure_columns],
  check.attributes = FALSE)))
saveRDS(measured[, ..measure_columns], file.path(work, "cesd_stayer_panel.rds"))
measured <- cesd_measure_zero_missing(measured)
saveRDS(measured[, ..measure_columns], file.path(work, "cesd_zero_missing_panel.rds"))

flow <- rbindlist(stages)[order(dataset, stage, sector)]
annual <- rbindlist(industry_year)[order(dataset, stage, sector, cic2, year)]
fwrite(flow, file.path(work, "sector_flow.csv"), bom = TRUE)
fwrite(annual, file.path(work, "coverage_by_division_year.csv"), bom = TRUE)
print(flow[sector %chin% c("B", "C", "D")])
stopifnot(identical(file.info(paired)[, c("size", "mtime")], stamp),
  identical(input_md5, tools::md5sum(names(input_md5))),
  identical(code_md5, tools::md5sum(names(code_md5))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = input_md5,
  paired_sha256 = pin$sha256, paired_stamp = stamp, intensity_cutoffs = cutoff,
  public_sources = source_urls, authenticated_sha256 = verified_inputs,
  outcome_years = asif_prior_manifest$outcome_years, exit_outcomes = exit_prior_manifest$outcomes,
  session = sessionInfo()))
message("Coverage gate sealed. No regression has been run.")
