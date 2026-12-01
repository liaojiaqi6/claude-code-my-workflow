# ============================================================
# CESD firm-level zero/missing emissions attrition
# Author: Project research workflow (Codex)
# Purpose: Count survivors without altering samples or rerunning models
# Inputs: Raw CESD and the existing CESD regression base panel
# Outputs: Separate diagnostic counts and firm flags, CSV and RDS
# ============================================================

# 0. Setup ----
library(data.table)
library(haven)
set.seed(42)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)
analysis_years <- 2001:2009
raw_path <- "Data/CESD0110_raw.dta"
panel_path <- "output/cesd_pollution_behavior/cesd_stayer_panel.rds"
out_dir <- "output/cesd_reading_count"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
input_hashes <- tools::md5sum(c(raw_path, panel_path))

# 1. Load full observed histories before any outcome restriction ----
raw <- as.data.table(read_dta(raw_path,
  col_select = c("firm_CESD", "year", "cod_emis", "so2_emis")))
raw <- raw[year %in% analysis_years]
panel <- as.data.table(readRDS(panel_path))
stopifnot(!anyNA(raw$firm_CESD), all(nzchar(trimws(raw$firm_CESD))),
  !anyDuplicated(raw[, .(firm_CESD, year)]),
  !anyDuplicated(panel[, .(firm_CESD, year)]),
  all(panel$year %in% analysis_years),
  all(panel$firm_CESD %in% raw$firm_CESD))

# Keep the literal zero/missing rule distinct from the stronger positivity rule.
flags <- raw[, .(
  cod_zero_missing = any(is.na(cod_emis) | cod_emis == 0),
  so2_zero_missing = any(is.na(so2_emis) | so2_emis == 0),
  other_invalid = any((!is.na(cod_emis) & (!is.finite(cod_emis) | cod_emis < 0)) |
    (!is.na(so2_emis) & (!is.finite(so2_emis) | so2_emis < 0))),
  observed_years = .N
), by = firm_CESD]
flags[, drop_firm := cod_zero_missing | so2_zero_missing]
retained_ids <- flags[drop_firm == FALSE, firm_CESD]
positive_ids <- flags[!drop_firm & !other_invalid, firm_CESD]

# 2. Independent verification of whole-firm filtering ----
bad_rows <- with(raw, is.na(cod_emis) | cod_emis == 0 |
  is.na(so2_emis) | so2_emis == 0)
independent_ids <- setdiff(unique(raw$firm_CESD), unique(raw$firm_CESD[bad_rows]))
stopifnot(setequal(retained_ids, independent_ids),
  !any(bad_rows[raw$firm_CESD %in% retained_ids]))

#' Count whole-firm attrition within an explicitly named input population.
#' @param data Firm-year observations in the starting population.
#' @param population Human-readable name for that population.
#' @param keep_ids Firm identifiers passing the full raw-history restriction.
#' @return A one-row data.table with before/after counts.
count_sample <- function(data, population, keep_ids = retained_ids) {
  kept <- data[firm_CESD %in% keep_ids]
  before <- uniqueN(data$firm_CESD)
  after <- uniqueN(kept$firm_CESD)
  data.table(population = population, firms_before = before, firms_left = after,
    firms_dropped = before - after, percent_left = 100 * after / before,
    firm_years_before = nrow(data), firm_years_left = nrow(kept))
}
counts <- rbindlist(list(
  count_sample(raw, "Raw CESD, all sectors, 2001-2009"),
  count_sample(panel, "Existing CESD regression base panel")
))
positive_counts <- rbindlist(list(
  count_sample(raw, "Raw CESD, all sectors, 2001-2009", positive_ids),
  count_sample(panel, "Existing CESD regression base panel", positive_ids)
))
stopifnot(all(counts$firms_before == counts$firms_left + counts$firms_dropped),
  all(positive_counts$firms_left <= counts$firms_left),
  identical(input_hashes, tools::md5sum(c(raw_path, panel_path))))

# 3. Save diagnostics only; never overwrite the existing panel ----
fwrite(counts, file.path(out_dir, "counts.csv"))
fwrite(positive_counts, file.path(out_dir, "strict_positive_counts.csv"))
saveRDS(list(counts = counts, strict_positive_counts = positive_counts,
  firm_flags = flags, analysis_years = analysis_years, input_hashes = input_hashes,
  rule = "Drop whole firm if either emission is zero or missing in any observed year",
  verified = TRUE, session_info = sessionInfo()), file.path(out_dir, "counts.rds"))
