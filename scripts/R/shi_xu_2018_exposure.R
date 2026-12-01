# Build the Shi–Xu policy and pre-policy industry exposure inputs from verified local sources.
# Run from the project root. Optional argument selects a new exposure directory.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
})
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
dest <- if (length(args)) args[1L] else "output/shi_xu_2018_table2_20261129/exposure"
stopifnot(!file.exists(dest))
base <- "output/liao_zhang_author_20261127/source/Data"
paths <- c(
  policy = file.path(base, "emission.dta"),
  so2_annual = file.path(base, "industry0110.dta"),
  so2_mean = file.path(base, "so2_cic2.dta"),
  cod_annual = "output/liao_zhang_2024_employment_run/exposure/published_industry_inputs.csv",
  policy_schedule = "output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv",
  crosswalk = "Data/reference/industry_2002/validated/gb1994_to_2002_pairs.csv")
hashes <- unname(tools::sha256sum(paths))
policy <- as.data.table(read_dta(paths["policy"]))[
  , .(province = as.integer(prov), so2_target, cod_target)]
setorder(policy, province)
official <- fread(paths["policy_schedule"], encoding = "UTF-8")[,
  .(province = province_code, so2_official = so2_reduction_pp, cod_official = cod_reduction_pp)]
# In both national schedules Tibet and Xinjiang, omitted from the 29-province
# employment study, have zero reductions. The remaining 29 rows were verified
# against both official schedules at the time of the original compilation.
official <- rbind(official, data.table(province = c(54L, 65L), so2_official = 0, cod_official = 0))
check <- merge(policy, official, by = "province")
stopifnot(nrow(check) == 31L, uniqueN(check$province) == 31L, !anyNA(check),
          max(abs(check$so2_target - check$so2_official)) < 1e-5,
          max(abs(check$cod_target - check$cod_official)) < 1e-5,
          identical(policy[so2_target == 0, province], c(46L, 54L, 62L, 63L, 65L)),
          identical(policy[cod_target == 0, province], c(46L, 54L, 63L, 65L)))

# Paper Section 3 states that firms were placed on the 1994 classification.
# The 30 names in Appendix Table 2 instead match the newer national industrial
# emissions categories, including recycling. Connect them by principal activity.
industry <- data.table(
  appendix_row = seq_len(30),
  industry = c(13:37, 40:43, 62L),
  exposure_cic2 = c(13:37, 39:43))
annual <- as.data.table(read_dta(paths["so2_annual"]))
so2_unit <- attr(annual$so2_ind, "label")
stopifnot(grepl("万吨", so2_unit, fixed = TRUE))
annual <- annual[year %in% 2003:2005, .(exposure_cic2 = as.integer(cic2), year, so2_ind)]
stopifnot(nrow(annual) == 90L, !anyDuplicated(annual, by = c("exposure_cic2", "year")),
          nrow(annual[is.na(so2_ind)]) == 2L, all(annual[is.na(so2_ind), exposure_cic2] == 43L),
          setequal(annual[is.na(so2_ind), year], c(2003, 2005)))
# Stata's collapse (mean) uses available observations within each division.
so2 <- annual[, .(so2_emissions = mean(so2_ind, na.rm = TRUE),
                  so2_years_observed = sum(!is.na(so2_ind))), by = exposure_cic2]
saved <- as.data.table(read_dta(paths["so2_mean"]))[, .(exposure_cic2 = as.integer(cic2), so2_ind)]
ind_check <- merge(so2, saved, by = "exposure_cic2")
stopifnot(nrow(ind_check) == 30L, max(abs(ind_check$so2_emissions - ind_check$so2_ind)) < 1e-6)
cod <- fread(paths["cod_annual"], encoding = "UTF-8")
cod[, cod_emissions := (cod_2003_t + cod_2004_t + cod_2005_t) / 3]
industry <- merge(industry, so2, by = "exposure_cic2")
industry <- merge(industry, cod[, .(exposure_cic2 = ind2, industry_zh, cod_emissions)], by = "exposure_cic2")
setorder(industry, appendix_row)
stopifnot(nrow(industry) == 30L, !anyDuplicated(industry$industry), !anyDuplicated(industry$exposure_cic2),
          !anyNA(industry), all(industry$so2_emissions > 0), all(industry$cod_emissions > 0))
industry[, mapping := "Corresponding division name / principal activity"]
industry[industry == 62L, mapping := "Observed recycling only; 2002 leaves 4310/4320; old wholesale prefix alone insufficient"]

cw <- fread(paths["crosswalk"], colClasses = "character", encoding = "UTF-8")
cw[, old2 := as.integer(substr(old_code, 1, 2))]
cw[, new2 := as.integer(new_cic2)]
covered <- cw[new2 %in% industry$exposure_cic2]
reverse <- covered[, .(old_division_count = uniqueN(old2),
                       old_divisions = paste(sort(unique(old2)), collapse = "/")), by = new_code]
stopifnot(nrow(reverse) == 482L, sum(reverse$old_division_count > 1L) == 7L)
pairs <- unique(cw[, .(old2, new2)])
stopifnot(nrow(merge(industry, pairs, by.x = c("industry", "exposure_cic2"), by.y = c("old2", "new2"))) == 30L,
          setequal(cw[new2 == 43L, new_code], c("4310", "4320")), identical(unique(cw[new2 == 43L, old_code]), "6290"),
          identical(cw[old2 == 39L, new_code], "3663"))
stats <- data.table(
  variable = c("Province SO2 target in percentage points", "Industry SO2, annual average in deposited units"),
  n = c(nrow(policy), nrow(industry)), mean = c(mean(policy$so2_target), mean(industry$so2_emissions)),
  sample_sd = c(sd(policy$so2_target), sd(industry$so2_emissions)),
  published_mean = c(9.645, 22.353), published_sd = c(6.808, 40.686))
stopifnot(all(abs(stats$mean - stats$published_mean) < .0005),
          all(abs(stats$sample_sd - stats$published_sd) < .0005),
          identical(hashes, unname(tools::sha256sum(paths))))
receipt <- list(
  paper = "https://doi.org/10.1016/j.jeem.2018.03.003",
  online_appendix = "https://ars.els-cdn.com/content/image/1-s2.0-S0095069617303522-mmc1.docx",
  appendix_sha256 = "8184f4b2b35ad34f05203d67cc114cc8184ce8763ca5b3e93cc9ce357bd70d82",
  appendix_observed = "Table 2 lists thirty industry names in order. It has no codes or emissions values. Table 1 includes the zero target provinces.",
  official_policy = "https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml",
  policy_unit = "Reduction target expressed in percentage points; separately listed city subrows excluded.",
  so2_emissions_unit = "10,000 tonnes per year, per the source DTA variable label (万吨). Numbers reproduce the Shi-Xu Table 1 moments, whose printed unit is 1,000 tonnes.",
  so2_coverage = "All 2003–2005 SO2 observations are available for 29 industries. Recycling has only 2004 in the source; the available-year mean of 0.1 matches the deposited sector lookup. Missing years are not coded as zero.",
  common_unit_invariance = "With a logged industry exposure, a common unit conversion adds a province-by-year term absorbed by the fixed effects.",
  cod_sources = c(
    "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2003/202303/t20230302_1923064.html",
    "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2004/202303/t20230302_1922966.html",
    "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922846.html"),
  cod_emissions_unit = "Tonnes per year of COD discharged in industrial wastewater, equal-weight mean over 2003–2005",
  correspondence = "Historical division key in industry.csv is paired to appendix/activity and GB2002 exposure name. Cross-boundary leaves mean that the source totals do not constitute an independent GB1994 emissions inventory. Row allocation is audited separately. No separate appendix sector exists for GB1994 weapons (39).",
  input_hashes = data.table(path = unname(paths), sha256 = hashes))
dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
stage <- tempfile(".exposure-", tmpdir = dirname(dest))
stopifnot(dir.create(stage))
fwrite(policy, file.path(stage, "provinces.csv"))
fwrite(industry, file.path(stage, "industry.csv"))
fwrite(reverse[old_division_count > 1L][order(new_code)], file.path(stage, "reverse_ambiguities.csv"))
fwrite(stats, file.path(stage, "published_moments.csv"))
write_json(receipt, file.path(stage, "receipt.json"), auto_unbox = TRUE, pretty = TRUE)
stopifnot(!file.exists(dest), file.rename(stage, dest))
print(stats)
