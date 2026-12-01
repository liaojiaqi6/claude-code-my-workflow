# County-geography correction: rebuild, compare, and publish the validated R sample.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: Data/{ASIF0109.dta,Target_11FYP.dta,pollution.dta,analysis_sample.rds}.
# Outputs: corrected sample; Data/backups/; output/geography_correction/ audit and backups.
# Run from repository root. Raw inputs and outcome-regression outputs are not modified.
# Optional single argument: an existing staged RDS to revalidate without rebuilding.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/geography_liuzhou_crosswalk.R", encoding = "UTF-8")
arguments <- commandArgs(trailingOnly = TRUE)
stopifnot(length(arguments) <= 1L)
staged_input <- if (length(arguments)) normalizePath(arguments[1], mustWork = TRUE) else NULL
run_id <- format(Sys.time(), "%Y%m%dT%H%M%S")
out_dir <- file.path("output", "geography_correction", run_id)
backup_dir <- file.path("Data", "backups", paste0("geography_", run_id))
stopifnot(!dir.exists(out_dir), !dir.exists(backup_dir))
dir.create(out_dir, recursive = TRUE)
dir.create(backup_dir, recursive = TRUE)
sample_path <- file.path("Data", "analysis_sample.rds")
backup_path <- file.path(backup_dir, "analysis_sample.rds")
candidate_path <- file.path(out_dir, "analysis_sample.corrected.rds")
raw_paths <- file.path("Data", c("ASIF0109.dta", "Target_11FYP.dta", "pollution.dta"))
raw_hashes <- tools::md5sum(raw_paths)
original_hash <- tools::md5sum(sample_path)
stopifnot(file.copy(sample_path, backup_path, overwrite = FALSE),
          unname(tools::md5sum(backup_path)) == unname(original_hash))

# 1. Crosswalk checks, including failures that must not silently default ---------
crosswalk <- as.data.table(get_liuzhou_crosswalk())
stopifnot(!anyDuplicated(crosswalk$region_6),
          all(as.integer(crosswalk$county_2005) %/% 100L == crosswalk$city_2005),
          all(crosswalk$city_2005 %/% 100L == 45L),
          identical(harmonize_liuzhou_city(rep(4522L, nrow(crosswalk)),
                                         crosswalk$region_6), crosswalk$city_2005),
          identical(harmonize_liuzhou_city(c(4213L, 4502L), c("421302", "450202")),
                    c(4213L, 4502L)))
unknown_test <- tryCatch({
  harmonize_liuzhou_city(4522L, "452299")
  FALSE
}, error = function(e) grepl("Unresolved", conditionMessage(e), fixed = TRUE))
stopifnot(unknown_test)

# 2. Rebuild into staging; the live sample is not replaced until checks pass -----
if (is.null(staged_input)) {
  message("Rebuilding the R sample into staging, with an intact original backup.")
  build_env <- new.env(parent = globalenv())
  build_env$data <- "Data"
  build_env$sample_output_path <- candidate_path
  sys.source("scripts/R/01_sample_prep.R", envir = build_env)
  rm(build_env)
} else {
  message("Revalidating an existing staged RDS; all row, field and target checks still apply.")
  stopifnot(file.copy(staged_input, candidate_path, overwrite = FALSE))
}
invisible(gc())
old <- as.data.table(readRDS(backup_path))
new <- as.data.table(readRDS(candidate_path))
stopifnot(identical(names(old), names(new)), nrow(old) == nrow(new),
          !anyDuplicated(old[, .(firm_id, year)]),
          !anyDuplicated(new[, .(firm_id, year)]))
setorder(old, firm_id, year)
setorder(new, firm_id, year)
stopifnot(identical(old$firm_id, new$firm_id), identical(old$year, new$year))
affected <- which(substr(old$region_6, 1L, 4L) == "4522")
stopifnot(length(affected) == 29L, all(old$year[affected] == 2001),
          all(new$city == harmonize_liuzhou_city(old$city, old$region_6)),
          all(new$prov == new$city %/% 100L),
          identical(is.finite(old$SO2Target), is.finite(new$SO2Target)),
          identical(is.finite(old$CODTarget), is.finite(new$CODTarget)))

# Compare all fields, including outcomes, original geography and group indicators.
# Factor labels (rather than internal integer indices) define the stored values.
allowed <- c("city", "city_f", "city_name.y", "SO2_Target", "COD_Target",
             "SO2Target", "CODTarget", "COD_bothpre5", "SO2_bothpre5",
             "COD_onlypre5", "SO2_onlypre5")
field_audit <- rbindlist(lapply(names(old), function(field) {
  left <- old[[field]]
  right <- new[[field]]
  if (is.factor(left)) left <- as.character(left)
  if (is.factor(right)) right <- as.character(right)
  same <- (is.na(left) & is.na(right)) |
    (!is.na(left) & !is.na(right) & left == right)
  stopifnot(!anyNA(same), all(which(!same) %in% affected))
  if (!field %in% allowed) stopifnot(all(same))
  data.table(field = field, changed_rows = sum(!same))
}))
targets <- as.data.table(zap_labels(read_dta(raw_paths[2])))
stopifnot(!anyDuplicated(targets$city))
target_index <- match(new$city, targets$city)
stopifnot(!anyNA(target_index))
assert_city_derivatives(new$city, new$city_f, new$city_name.y, targets$city_name[target_index])
stopifnot(!anyNA(target_index),
          # Subsetting a haven vector drops its Stata label/format attributes.
          # Compare numeric target values exactly, not those incidental attributes.
          identical(as.numeric(new$SO2Target), as.numeric(targets$SO2_Target[target_index])),
          identical(as.numeric(new$CODTarget), as.numeric(targets$COD_Target[target_index])),
          identical(new$SO2Target, new$SO2_Target),
          identical(new$CODTarget, new$COD_Target))
for (pollutant in c("SO2", "COD")) {
  for (group in c("both", "only")) {
    group_field <- if (group == "both") "both" else paste0(pollutant, "_only")
    field <- paste0(pollutant, "_", group, "pre5")
    expected <- new[[paste0(pollutant, "Target")]] * new$x1 * new[[group_field]]
    stopifnot(identical(new[[field]], expected))
  }
}
stopifnot(identical(raw_hashes, tools::md5sum(raw_paths)))

# 3. Local row-level audit (gitignored; no raw firm records in project reports) ---
before <- old[affected, .(firm_id, firm_name, year, region_6, prov,
                         original_city_name = city_name.x, original_county_name = county_name,
                         old_city = city, old_target_city = city_name.y,
                         old_so2 = SO2Target, old_cod = CODTarget)]
after <- new[affected, .(firm_id, year, new_city = city, new_target_city = city_name.y,
                        new_so2 = SO2Target, new_cod = CODTarget)]
row_audit <- merge(before, after, by = c("firm_id", "year"), sort = FALSE)
row_audit <- merge(row_audit, crosswalk, by = "region_6", sort = FALSE)
setorder(row_audit, region_6, firm_id)
stopifnot(nrow(row_audit) == length(affected),
          all(row_audit$new_city == row_audit$city_2005))
county_audit <- row_audit[, .(firm_years = .N),
  by = .(region_6, county_original, county_2005, new_city, new_target_city,
         old_so2, old_cod, new_so2, new_cod)]
fwrite(row_audit, file.path(out_dir, "corrected_observations.csv"), bom = TRUE)
fwrite(county_audit, file.path(out_dir, "county_summary.csv"), bom = TRUE)
fwrite(field_audit, file.path(out_dir, "field_comparison.csv"), bom = TRUE)

# Preserve the previous descriptive report before its downstream regeneration.
diagnostic_dir <- file.path("output", "joint_design")
if (dir.exists(diagnostic_dir)) {
  existing <- list.files(diagnostic_dir, recursive = TRUE, all.files = TRUE)
  for (relative in existing) {
    destination <- file.path(out_dir, "joint_design_before", relative)
    dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
    stopifnot(file.copy(file.path(diagnostic_dir, relative), destination, overwrite = FALSE))
  }
}
validation <- list(
  run_id = run_id, staged_input = staged_input,
  raw_hashes = raw_hashes, original_hash = original_hash,
  corrected_hash = tools::md5sum(candidate_path), backup_path = backup_path,
  crosswalk = crosswalk, county_audit = county_audit, row_audit = row_audit,
  field_audit = field_audit, firm_years = nrow(new), firms = uniqueN(new$firm_id),
  original_conflicts = old[prov != city %/% 100L, .N],
  corrected_conflicts = new[prov != city %/% 100L, .N],
  verified_firm_years = length(affected),
  corrected_firm_years = sum(old$city != new$city),
  missing_target_rows = new[!is.finite(SO2Target) | !is.finite(CODTarget), .N],
  eligible_rows = new[is.finite(SO2Target) & is.finite(CODTarget), .N],
  unknown_code_test_passed = unknown_test,
  stata_sample_refreshed = FALSE, outcome_regressions_refreshed = FALSE
)
saveRDS(validation, file.path(out_dir, "validation.rds"))

# 4. Publish the checked sample; its original bytes remain in Data/backups -------
stopifnot(unname(tools::md5sum(sample_path)) == unname(original_hash),
          file.copy(candidate_path, sample_path, overwrite = TRUE),
          unname(tools::md5sum(sample_path)) == unname(validation$corrected_hash))
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
message("Validated 29 county assignments and published the corrected R sample. Audit: ", out_dir)
