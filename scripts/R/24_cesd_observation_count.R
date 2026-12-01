# ============================================================
# CESD observation-level zero/missing emissions attrition
# Author: Project research workflow (Codex)
# Purpose: Count retained firm-years and firms without changing analysis data
# Inputs: Raw CESD and the existing CESD regression base panel
# Outputs: Separate CSV and RDS diagnostics in output/cesd_observation_count
# ============================================================

# 0. Setup ----
library(data.table)
library(haven)
set.seed(42)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)
analysis_years <- 2001:2009
policy_year <- 2006L
raw_path <- "Data/CESD0110_raw.dta"
panel_path <- "output/cesd_pollution_behavior/cesd_stayer_panel.rds"
out_dir <- "output/cesd_observation_count"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
input_hashes <- tools::md5sum(c(raw_path, panel_path))

# 1. Flag raw readings to avoid silently treating cleaned negatives as missing ----
raw <- as.data.table(read_dta(raw_path,
  col_select = c("firm_CESD", "year", "cod_emis", "so2_emis")))
raw <- raw[year %in% analysis_years]
panel <- as.data.table(readRDS(panel_path))[, .(firm_CESD, year)]
stopifnot(!anyNA(raw$firm_CESD), all(nzchar(trimws(raw$firm_CESD))),
  !anyDuplicated(raw[, .(firm_CESD, year)]),
  !anyDuplicated(panel), all(panel$year %in% analysis_years))
raw[, keep_literal := !(is.na(cod_emis) | cod_emis == 0 |
  is.na(so2_emis) | so2_emis == 0)]
raw[, keep_positive := is.finite(cod_emis) & cod_emis > 0 &
  is.finite(so2_emis) & so2_emis > 0]
raw[, raw_match := TRUE]
existing <- merge(panel, raw, by = c("firm_CESD", "year"), all.x = TRUE, sort = FALSE)
stopifnot(nrow(existing) == nrow(panel), all(existing$raw_match %in% TRUE),
  !anyNA(raw$keep_literal), !anyNA(raw$keep_positive))

# 2. Count direct row exclusions and separately reapply pre/post support ----
#' Count retained observations and firms under a row-level restriction.
#' @param data Input population with raw-reading flags.
#' @param population Human-readable population label.
#' @param flag Name of the logical row-retention flag.
#' @param cutoff First post-policy year.
#' @return One-row data.table of direct and pre/post-supported sample counts.
count_observations <- function(data, population, flag = "keep_literal",
                               cutoff = policy_year) {
  kept <- data[get(flag) == TRUE]
  support <- kept[, .(has_pre = any(year < cutoff), has_post = any(year >= cutoff)),
    by = firm_CESD]
  supported_ids <- support[has_pre & has_post, firm_CESD]
  supported <- kept[firm_CESD %in% supported_ids]
  result <- data.table(population = population, rule = flag,
    firms_before = uniqueN(data$firm_CESD), firms_left = uniqueN(kept$firm_CESD),
    firm_years_before = nrow(data), firm_years_left = nrow(kept),
    firms_with_pre_and_post = length(supported_ids),
    firm_years_with_pre_and_post = nrow(supported),
    firms_pre_only = sum(support$has_pre & !support$has_post),
    firms_post_only = sum(!support$has_pre & support$has_post))
  result[, `:=`(firms_dropped = firms_before - firms_left,
    firm_years_dropped = firm_years_before - firm_years_left,
    percent_firms_left = 100 * firms_left / firms_before,
    percent_firm_years_left = 100 * firm_years_left / firm_years_before)]
  stopifnot(nrow(kept) == sum(data[[flag]]),
    result$firms_left == result$firms_with_pre_and_post +
      result$firms_pre_only + result$firms_post_only)
  result
}
counts <- rbindlist(lapply(c("keep_literal", "keep_positive"), function(flag) {
  rbindlist(list(
    count_observations(raw, "Raw CESD, all sectors, 2001-2009", flag),
    count_observations(existing, "Existing CESD regression base panel", flag)
  ))
}))

# Verify literal selection independently using complete-case and nonzero vectors.
independent <- complete.cases(existing[, .(cod_emis, so2_emis)]) &
  !existing$cod_emis %in% 0 & !existing$so2_emis %in% 0
stopifnot(identical(as.logical(independent), existing$keep_literal),
  all(raw$keep_literal[raw$keep_positive]),
  identical(input_hashes, tools::md5sum(c(raw_path, panel_path))))

# 3. Save count diagnostics without replacing any existing sample or model ----
fwrite(counts, file.path(out_dir, "counts.csv"))
saveRDS(list(counts = counts, analysis_years = analysis_years,
  policy_year = policy_year, input_hashes = input_hashes,
  existing_sample_flags = existing[, .(firm_CESD, year, keep_literal, keep_positive)],
  verified = TRUE, session_info = sessionInfo()), file.path(out_dir, "counts.rds"))
