# ============================================================
# Verify prefecture land-contract audit
# Author: Jiaqi Liao / Codex research workflow
# Last modified: 2026-11-21
# Purpose: Verify source metadata, aggregated counts, merge coverage, figures,
#          and scientific gates for the land-contract audit.
# Inputs: LAND_DATA_DIR/land1.dta-land3.dta
#         output/prefecture_land_listing/audit/*
# Outputs: output/prefecture_land_listing/audit/verification/*
# ============================================================

suppressPackageStartupMessages({
  library(data.table)
})
if (!requireNamespace("digest", quietly = TRUE)) {
  stop("Package 'digest' is required for SHA-256 provenance checks.")
}
if (!requireNamespace("openssl", quietly = TRUE)) {
  stop("Package 'openssl' is required for SHA-256 file provenance checks.")
}

set.seed(42)
options(stringsAsFactors = FALSE)

land_data_dir <- Sys.getenv("LAND_DATA_DIR", unset = "")
if (!nzchar(land_data_dir)) {
  stop("Set LAND_DATA_DIR to the directory containing land1.dta-land3.dta.")
}

audit_dir <- file.path("output", "prefecture_land_listing", "audit")
table_dir <- file.path(audit_dir, "tables")
figure_dir <- file.path(audit_dir, "figures")
verification_dir <- file.path(audit_dir, "verification")
dir.create(verification_dir, recursive = TRUE, showWarnings = FALSE)

target_panel_path <- file.path(
  "output", "prefecture_so2_cod", "preflight", "analysis_panel.rds"
)
audit_script_path <- file.path("scripts", "R", "prefecture_land_contract_audit.R")
sha256_file <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  as.character(openssl::sha256(connection))
}

required_files <- c(
  file.path(audit_dir, "city_year_land_contracts.rds"),
  file.path(audit_dir, "target_city_year_2001_2010.rds"),
  file.path(audit_dir, "land_audit_bundle.rds"),
  file.path(table_dir, "input_manifest.csv"),
  file.path(table_dir, "schema.csv"),
  file.path(table_dir, "malformed_rows.csv"),
  file.path(table_dir, "city_code_name_ambiguities.csv"),
  file.path(table_dir, "missingness.csv"),
  file.path(table_dir, "encoding_audit.csv"),
  file.path(table_dir, "duplicate_keys.csv"),
  file.path(table_dir, "category_counts.csv"),
  file.path(table_dir, "annual_summary.csv"),
  file.path(table_dir, "target_merge_summary.csv"),
  file.path(table_dir, "target_city_year_coverage.csv"),
  file.path(table_dir, "audit_decision.csv"),
  file.path(figure_dir, "annual_activity.png"),
  file.path(figure_dir, "annual_activity.pdf"),
  file.path(figure_dir, "supply_method_shares.png"),
  file.path(figure_dir, "supply_method_shares.pdf"),
  file.path(figure_dir, "target_city_coverage.png"),
  file.path(figure_dir, "target_city_coverage.pdf")
)

manifest <- fread(file.path(table_dir, "input_manifest.csv"))
encoding <- fread(file.path(table_dir, "encoding_audit.csv"))
duplicates <- fread(file.path(table_dir, "duplicate_keys.csv"))
annual <- fread(file.path(table_dir, "annual_summary.csv"))
merge_summary <- fread(file.path(table_dir, "target_merge_summary.csv"))
coverage <- fread(file.path(table_dir, "target_city_year_coverage.csv"))
decision <- fread(file.path(table_dir, "audit_decision.csv"))
malformed <- fread(file.path(table_dir, "malformed_rows.csv"))
city_year <- as.data.table(readRDS(file.path(
  audit_dir, "city_year_land_contracts.rds"
)))
target_panel <- as.data.table(readRDS(file.path(
  audit_dir, "target_city_year_2001_2010.rds"
)))

source_files <- file.path(land_data_dir, manifest$file)
source_info <- file.info(source_files)
source_hashes <- vapply(source_files, sha256_file, character(1))
target_panel_hash <- sha256_file(target_panel_path)
audit_script_hash <- sha256_file(audit_script_path)

lookup_value <- function(label) {
  merge_summary[statistic == label, as.numeric(value)]
}

checks <- data.table(
  check = c(
    "required outputs exist and are nonempty",
    "source files match recorded sizes, times, and SHA-256 hashes",
    "target panel and audit script match recorded SHA-256 hashes",
    "three partitions contain 2,326,047 rows",
    "eight malformed delimited payload rows are quarantined",
    "parsed city-year contracts reconcile to parsed source dates",
    "supervise number is unique across observed records",
    "repaired category strings contain no replacement characters",
    "target study panel is unique by city-year",
    "281 validated target cities appear during 2001-2010",
    "target geography remains open pending code/name reconciliation",
    "pre-2006 target-city coverage is explicitly incomplete",
    "2007-2010 target-city coverage is near complete",
    "listing interpretation gate fails",
    "unit validation remains open",
    "causal estimation is not authorized"
  ),
  passed = c(
    all(file.exists(required_files)) && all(file.info(required_files)$size > 0),
    all(file.exists(source_files)) &&
      identical(as.numeric(source_info$size), as.numeric(manifest$bytes)) &&
      identical(
        as.numeric(source_info$mtime),
        as.numeric(manifest$modified)
      ) && identical(unname(source_hashes), manifest$source_sha256),
    all(manifest$target_panel_sha256 == target_panel_hash) &&
      all(manifest$audit_script_sha256 == audit_script_hash) &&
      uniqueN(manifest$transformation_spec_sha256) == 1L,
    sum(manifest$rows) == 2326047,
    nrow(malformed) == 8L &&
      sum(manifest$malformed_payload_rows) == 8L &&
      decision[gate == "malformed_rows", status] == "OPEN",
    sum(as.numeric(city_year$contracts)) == sum(manifest$contract_date_observed),
    duplicates[key_name == "supervise_number", duplicate_rows_beyond_first] == 0,
    sum(encoding$replacement_character_rows) == 0,
    !anyDuplicated(target_panel[, .(city_code4, year)]),
    uniqueN(target_panel$city_code4) == 281L,
    decision[gate == "target_geography", status] == "OPEN",
    all(coverage[year <= 2005L, coverage_share] < 0.5),
    all(coverage[year >= 2007L, coverage_share] > 0.99),
    decision[gate == "listing_interpretation", status] == "FAIL",
    decision[gate == "unit_validation", status] == "OPEN",
    decision[gate == "causal_estimation_authorized", status] == "NO"
  )
)

verification_summary <- data.table(
  dimension = c("mechanical_completeness", "causal_estimation_authorization"),
  status = c(if (all(checks$passed)) "PASS" else "FAIL", "NO"),
  interpretation = c(
    paste(
      "Source hashes, quarantined malformed rows, aggregations, merge summaries,",
      "and declared gates reconcile."
    ),
    paste(
      "Pre-policy coverage is severely incomplete; source records are completed",
      "contracts rather than the universe of listings; price/area units remain open."
    )
  )
)

fwrite(
  checks,
  file.path(verification_dir, "verification_checks.csv"),
  bom = TRUE
)
fwrite(
  verification_summary,
  file.path(verification_dir, "verification_summary.csv"),
  bom = TRUE
)
saveRDS(list(
  checks = checks,
  verification_summary = verification_summary,
  source_files = data.table(
    file = source_files,
    bytes = source_info$size,
      modified = source_info$mtime,
      source_sha256 = unname(source_hashes)
  )
), file.path(verification_dir, "verification_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(verification_dir, "session_info.txt"))

if (!all(checks$passed)) {
  print(checks[passed == FALSE])
  stop("Land-contract audit verification failed.")
}

message(
  "Land-contract audit verification passed: ", nrow(checks), "/",
  nrow(checks), "; causal estimation authorization: NO."
)
