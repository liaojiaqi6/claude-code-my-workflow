# CESD COD/SO2 measurement and panel audit.
# Author: project research workflow / Codex; date: 2026-10-22.
# Purpose: inspect the raw pollution panel before selecting valid outcomes.
# Inputs: Data/CESD0110_raw.dta (read-only).
# Outputs: output/cesd_pollution_behavior/audit/ CSV and RDS summaries.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
set.seed(20261022)
setDTthreads(4)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "cesd_pollution_behavior", "audit")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
input_file <- file.path("Data", "CESD0110_raw.dta")
tables <- list()

#' Save an aggregate audit without exporting firm identifiers.
#' @param name Output stem.
#' @param value Tabular audit object.
#' @return NULL invisibly.
export_audit <- function(name, value) {
  tables[[name]] <<- as.data.table(value)
  fwrite(value, file.path(out_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Summarize values without interpreting missing values as zeros.
#' @param x Numeric measurement in its original source units.
#' @return Named summary list.
summarize_values <- function(x) {
  observed <- x[is.finite(x)]
  nonnegative <- observed[observed >= 0]
  quantiles <- if (length(observed)) quantile(observed, c(.01, .5, .99, .999)) else
    rep(NA_real_, 4)
  list(rows = length(x), missing = sum(!is.finite(x)), negative = sum(observed < 0),
       zero = sum(observed == 0), positive = sum(observed > 0),
       mean = if (length(observed)) mean(observed) else NA_real_,
       p01 = quantiles[1], median = quantiles[2], p99 = quantiles[3],
       p999 = quantiles[4], maximum = if (length(observed)) max(observed) else NA_real_,
       top_one_share = if (sum(nonnegative) > 0) max(nonnegative) /
         sum(nonnegative) else NA_real_)
}

# 1. Metadata and identity -----------------------------------------------------
message("Auditing CESD metadata, identifiers, annual coverage and COD/SO2 measurements.")
raw <- read_dta(input_file)
dictionary <- data.table(variable = names(raw),
  label = vapply(raw, function(x) {
    label <- attr(x, "label")
    if (is.null(label)) "" else label
  }, character(1)), type = vapply(raw, function(x) class(x)[1], character(1)))
export_audit("variable_dictionary", dictionary)
raw <- as.data.table(zap_labels(raw))
raw[, source_row := .I]
export_audit("coverage", raw[, .(rows = .N, firms = uniqueN(firm_CESD),
  missing_id = sum(is.na(firm_CESD) | trimws(firm_CESD) == ""),
  industries = uniqueN(cic2_code), regions = uniqueN(region6),
  invalid_region_format = sum(is.na(region6) | !grepl("^[0-9]{6}$", region6))),
  by = year][order(year)])
keys <- raw[, .N, by = .(firm_CESD, year)]
export_audit("duplicate_keys", keys[, .(keys = .N, duplicate_keys = sum(N > 1),
  rows_in_duplicate_keys = sum(N[N > 1]), excess_rows = sum(pmax(N - 1L, 0L))),
  by = year][order(year)])
export_audit("industry_coverage", raw[, .(rows = .N, firms = uniqueN(firm_CESD)),
  by = .(year, cic2_code, cic2_name, ind_code)][order(year, cic2_code)])
export_audit("identifier_lengths", raw[, .N, by = .(year, id_length = nchar(firm_CESD))])

# 2. Measurements and accounting ----------------------------------------------
variables <- c("output_CESD", "cod_emis", "cod_remov", "cod_remov_new", "cod_gen",
  "so2_emis", "so2_remov", "so2_gen", "ww_num", "ww_cap", "ww_emis",
  "water_use", "water_fresh", "water_re", "coal_use", "coal_fuel", "coal_raw",
  "oil_use", "gas_use", "exhaust_num", "desulfur_num", "desulfur_cap")
export_audit("annual_measurements", rbindlist(lapply(variables, function(variable) {
  raw[, summarize_values(get(variable)), by = year][, variable := variable]
})))
export_audit("accounting", rbindlist(lapply(c("cod", "so2"), function(pollutant) {
  raw[, {
    emitted <- get(paste0(pollutant, "_emis"))
    removed <- get(paste0(pollutant, "_remov"))
    generated <- get(paste0(pollutant, "_gen"))
    complete <- is.finite(emitted) & is.finite(removed) & is.finite(generated)
    valid <- complete & emitted >= 0 & removed >= 0 & generated >= 0
    difference <- abs(generated - emitted - removed)
    denominator <- pmax(abs(generated), abs(emitted + removed), 1)
    list(rows = .N, complete = sum(complete), nonnegative_complete = sum(valid),
      equal_absolute_1kg = sum(valid & difference <= 1, na.rm = TRUE),
      equal_relative_1pct = sum(valid & difference / denominator <= .01, na.rm = TRUE),
      removal_exceeds_generation = sum(valid & removed > generated, na.rm = TRUE),
      emissions_exceed_generation = sum(valid & emitted > generated, na.rm = TRUE),
      generation_zero_positive_parts = sum(valid & generated == 0 &
        emitted + removed > 0, na.rm = TRUE))
  }, by = year][, pollutant := pollutant]
})))
export_audit("panel_years", raw[year %in% 2001:2009 & !is.na(firm_CESD) &
  trimws(firm_CESD) != "", .(observed_years = uniqueN(year),
    has_pre = any(year < 2006), has_post = any(year >= 2006)), by = firm_CESD][,
      .(firms = .N), by = .(observed_years, has_pre, has_post)])
saveRDS(list(tables = tables, input_hash = tools::md5sum(input_file),
             analysis_window = 2001:2009), file.path(out_dir, "audit.rds"))
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
message("CESD audit saved; raw data unchanged.")
