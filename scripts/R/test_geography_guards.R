# Regression tests for the county split and city-derived-field guards.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: corrected R sample, raw target file, geography helper.
# Output: output/geography_correction/guard_tests.rds; no sample replacement.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/geography_liuzhou_crosswalk.R", encoding = "UTF-8")
sample_path <- file.path("Data", "analysis_sample.rds")
sample_hash <- tools::md5sum(sample_path)
out_dir <- file.path("output", "geography_correction")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# 1. Fast fixtures: unknown counties and stale derived fields must fail ----------
#' Test that invalid inputs throw an error, without changing any files.
#' @param expression Unevaluated assertion to test.
#' @return Logical indicator of a rejected input.
rejects_input <- function(expression) {
  tryCatch({ force(expression); FALSE }, error = function(e) TRUE)
}
fixture_city <- c(4502L, 4513L)
fixture_factor <- factor(fixture_city, levels = c(4213L, 4502L, 4513L))
fixture_name <- c("柳州市", "来宾市")
stale_factor <- fixture_factor
stale_factor[1] <- "4213"
stale_name <- fixture_name
stale_name[1] <- "随州市"
checks <- c(
  valid_fixture = assert_city_derivatives(fixture_city, fixture_factor,
                                          fixture_name, fixture_name),
  stale_factor_rejected = rejects_input(assert_city_derivatives(
    fixture_city, stale_factor, fixture_name, fixture_name)),
  stale_name_rejected = rejects_input(assert_city_derivatives(
    fixture_city, fixture_factor, stale_name, fixture_name)),
  unknown_county_rejected = rejects_input(harmonize_liuzhou_city(4522L, "452299"))
)
crosswalk <- get_liuzhou_crosswalk()
checks["all_counties"] <- identical(
  harmonize_liuzhou_city(rep(4522L, nrow(crosswalk)), crosswalk$region_6),
  crosswalk$city_2005
)

# 2. Validate the current complete sample without modifying it ------------------
sample <- readRDS(sample_path)
targets <- as.data.table(read_dta(file.path("Data", "Target_11FYP.dta")))
index <- match(sample$city, targets$city)
stopifnot(!anyDuplicated(targets$city), !anyNA(index))
checks["full_sample_derived_fields"] <- assert_city_derivatives(
  sample$city, sample$city_f, sample$city_name.y, targets$city_name[index]
)
checks["sample_unchanged"] <- identical(sample_hash, tools::md5sum(sample_path))
stopifnot(all(checks))
saveRDS(list(checks = checks, sample_md5 = sample_hash, session_info = sessionInfo()),
        file.path(out_dir, "guard_tests.rds"))
message("All geography guard tests passed, including deliberately stale factors and names.")
