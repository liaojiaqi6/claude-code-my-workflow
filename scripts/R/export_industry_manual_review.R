# ============================================================
# Export unresolved industry rows for manual checking
# Author: Project research workflow / Codex
# Inputs: Verified 2026-10-24 assignments and their bound original sources
# Outputs: Private Stata/RDS extracts and JSON for the Excel review workbook
# Run: Rscript --vanilla scripts/R/export_industry_manual_review.R
# Does not apply decisions, alter panels, or rerun models.
# ============================================================
library(data.table)
library(haven)
library(jsonlite)
set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)

candidate_dir <- "Data/derived/industry_2002_20261024"
out_dir <- "Data/derived/industry_manual_review_20261026"
manifest_path <- file.path(candidate_dir, "manifest.rds")
verification_path <- "output/industry_harmonization/verification/verification.rds"
activity_path <- paste0("Data/derived/industry_harmonization_work/",
  "asif_activity_approved_decisions.rds")
expected_manifest <- "e1916f57f77e386e665a71bca51aafa5"
stopifnot(!dir.exists(out_dir), file.exists(manifest_path), file.exists(verification_path))
manifest <- readRDS(manifest_path)
verification <- readRDS(verification_path)
stopifnot(unname(tools::md5sum(manifest_path)) == expected_manifest,
  verification$manifest_md5 == expected_manifest, verification$all_checks_completed,
  verification$status == "PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES",
  all(verification$tests$passed))
bound <- c(manifest$inputs, manifest$panels)
stopifnot(!anyNA(bound), identical(bound, tools::md5sum(names(bound))))
protected <- tools::md5sum(c(names(bound), manifest_path, verification_path,
  "scripts/R/export_industry_manual_review.R"))
activity <- as.data.table(readRDS(activity_path))
stopifnot(!anyDuplicated(activity$source_row))
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

#' Return a source column as text without inventing unavailable fields.
#' @param x Data frame.
#' @param field Field name.
#' @return Character vector with missing values for absent fields.
source_text <- function(x, field) {
  if (field %in% names(x)) as.character(x[[field]]) else rep(NA_character_, nrow(x))
}

#' Compare serialized source values without relying on storage-type equality.
#' @param x,y Vectors from the source and reopened export.
#' @return TRUE if values, missing positions and literal text are identical.
same_values <- function(x, y) {
  if (!identical(is.na(x), is.na(y)) || length(x) != length(y)) return(FALSE)
  k <- which(!is.na(x))
  if (is.numeric(x)) return(all(as.numeric(x[k]) == as.numeric(y[k])))
  identical(as.character(x[k]), as.character(y[k]))
}

reason_labels <- c(
  unresolved_cross_sector_split = "Old code splits across two-digit industries",
  unresolved_partial_definition = "Correspondence does not cover every activity",
  unresolved_vintage_or_cross_sector_split = "Old/new vintage gives different industries",
  unresolved_vintage_outside_validated_scope = "Outside validated correspondence coverage",
  unresolved_source_label_conflict = "Supplied industry name conflicts with numeric mapping"
)
exports <- list()
summary_rows <- list()
verification_rows <- list()

for (dataset in c("ASIF", "CESD")) {
  message("Exporting ", dataset, " unresolved source rows.")
  assignment_path <- file.path(candidate_dir,
    paste0(tolower(dataset), "_industry_assignments.rds"))
  assignments <- as.data.table(readRDS(assignment_path))
  stopifnot(!anyDuplicated(assignments$source_row),
    all(is.na(assignments$cic2_2002) ==
      startsWith(assignments$industry_mapping_status, "unresolved")))
  selected <- assignments[is.na(cic2_2002)]
  if (dataset == "CESD") selected <- selected[year %in% c(2001L, 2002L)]
  setorder(selected, source_row)
  expected_rows <- if (dataset == "ASIF") 998L else 25472L
  expected_firms <- if (dataset == "ASIF") 600L else 16592L
  stopifnot(nrow(selected) == expected_rows, uniqueN(selected$firm_id) == expected_firms,
    !anyDuplicated(selected[, .(firm_id, year)]), !anyNA(selected$source_row))
  source_path <- if (dataset == "ASIF") "Data/ASIF0109.dta" else "Data/CESD0110_raw.dta"
  original <- read_dta(source_path)
  stopifnot(all(selected$source_row >= 1L & selected$source_row <= nrow(original)))
  raw_rows <- original[selected$source_row, , drop = FALSE]
  source_id <- if (dataset == "ASIF") "firm_id" else "firm_CESD"
  stopifnot(identical(as.character(raw_rows[[source_id]]), as.character(selected$firm_id)),
    identical(as.numeric(raw_rows$year), as.numeric(selected$year)))
  for (level in 2:4) {
    stopifnot(same_values(raw_rows[[paste0("cic", level, "_code")]],
      selected[[paste0("code", level)]]))
  }
  rm(original)
  invisible(gc())

  # Keep every original column and its labels. New review metadata uses names
  # short enough for Stata, leaving the raw source names untouched.
  extract <- raw_rows
  metadata <- data.frame(
    review_id = paste0(dataset, ":", selected$source_row),
    source_row = selected$source_row,
    map_status = selected$industry_mapping_status,
    code_vintage = selected$industry_source_vintage,
    cand_cic2 = selected$industry_candidate_cic2,
    cand_cic4 = selected$industry_candidate_codes,
    cand_complete = as.integer(selected$industry_candidate_set_exhaustive),
    label_conflict = as.integer(selected$industry_source_label_conflict),
    map_note = selected$industry_mapping_note,
    reviewer_decision = rep("", expected_rows),
    reviewer_cic2 = rep(NA_integer_, expected_rows),
    reviewer_cic4 = rep(NA_integer_, expected_rows),
    reviewer_evidence = rep("", expected_rows),
    reviewer_notes = rep("", expected_rows), stringsAsFactors = FALSE)
  stopifnot(!any(names(metadata) %in% names(raw_rows)),
    !anyNA(reason_labels[selected$industry_mapping_status]))
  for (field in names(metadata)) extract[[field]] <- metadata[[field]]

  if (dataset == "ASIF") {
    idx <- match(selected$source_row, activity$source_row)
    matched <- which(!is.na(idx))
    stopifnot(identical(as.character(selected$firm_id[matched]),
      as.character(activity$firm_id[idx[matched]])),
      identical(as.numeric(selected$year[matched]), as.numeric(activity$year[idx[matched]])))
    evidence <- activity[idx]
  } else {
    evidence <- data.table(evidence_unavailable = rep(TRUE, expected_rows))
  }

  review <- data.table(
    review_id = metadata$review_id,
    firm_id = as.character(selected$firm_id), year = as.integer(selected$year),
    source_cic4 = source_text(raw_rows, "cic4_code"),
    issue = unname(reason_labels[selected$industry_mapping_status]),
    product1 = source_text(raw_rows, "product1"),
    candidate_cic2 = selected$industry_candidate_cic2,
    reviewer_decision = "", reviewer_cic2 = NA_integer_, reviewer_cic4 = NA_integer_,
    reviewer_evidence = "", reviewer_notes = "",
    source_row = selected$source_row,
    firm_name = source_text(raw_rows, "firm_name"),
    source_cic2 = source_text(raw_rows, "cic2_code"),
    source_cic2_name = source_text(raw_rows, "cic2_name"),
    source_cic3 = source_text(raw_rows, "cic3_code"),
    source_cic3_name = source_text(raw_rows, "cic3_name"),
    source_cic4_name = source_text(raw_rows, "cic4_name"),
    source_ind_code = source_text(raw_rows, "ind_code"),
    source_ind_name = source_text(raw_rows, "ind_name"),
    source_province = source_text(raw_rows, "prov_name"),
    source_city = source_text(raw_rows, "city_name"),
    source_county_code = source_text(raw_rows, if (dataset == "ASIF") "region_6" else "region6"),
    code_vintage = selected$industry_source_vintage,
    candidate_cic4 = selected$industry_candidate_codes,
    candidates_complete = selected$industry_candidate_set_exhaustive,
    source_label_conflict = selected$industry_source_label_conflict,
    mapping_note = selected$industry_mapping_note,
    mapping_status = selected$industry_mapping_status,
    rule_id = selected$industry_rule_id, evidence_reference = selected$industry_evidence_ref)
  if (dataset == "ASIF") {
    review[, `:=`(
      product2_evidence = evidence$secondary_product2,
      product3_evidence = evidence$secondary_product3,
      activity_review_reason = evidence$unresolved_reason,
      prior_activity_review_status = evidence$review_status,
      secondary_evidence_available = evidence$secondary_evidence_available,
      annual_primary_corroborated = evidence$annual_primary_corroborated,
      secondary_evidence_file = evidence$secondary_evidence_file)]
  }
  # Row-level RDS is the lossless review package; Excel is a focused view and
  # Stata includes all original variables plus the short-name review metadata.
  stem <- paste0(dataset, "_unresolved_", expected_rows)
  rds_path <- file.path(out_dir, paste0(stem, ".rds"))
  dta_path <- file.path(out_dir, paste0(stem, ".dta"))
  saveRDS(list(raw_source_rows = raw_rows, assignments = selected,
    activity_evidence = evidence, review = review, source_file = source_path,
    source_md5 = bound[[source_path]], candidate_manifest_md5 = expected_manifest), rds_path)
  write_dta(extract, dta_path, version = 15)
  reopened <- read_dta(dta_path)
  stopifnot(identical(names(reopened), names(extract)), nrow(reopened) == expected_rows)
  for (field in names(extract)) {
    stopifnot(same_values(extract[[field]], reopened[[field]]))
  }
  saved <- readRDS(rds_path)
  stopifnot(identical(saved$raw_source_rows, raw_rows),
    identical(as.data.frame(saved$review), as.data.frame(review)),
    identical(as.data.frame(saved$assignments), as.data.frame(selected)))
  write_json(list(columns = names(review), rows = unname(as.matrix(review)),
    dataset = dataset, row_count = expected_rows, firm_count = expected_firms),
    file.path(out_dir, paste0(dataset, "_review.json")), na = "null", auto_unbox = TRUE)
  summary_rows[[dataset]] <- data.table(dataset = dataset, rows = expected_rows,
    firms = expected_firms, first_year = min(selected$year), last_year = max(selected$year))
  verification_rows[[dataset]] <- data.table(dataset = dataset,
    source_columns_preserved = ncol(raw_rows), exact_rows = TRUE,
    stata_roundtrip = TRUE, rds_roundtrip = TRUE)
  exports[[dataset]] <- review
  rm(raw_rows, assignments, selected, extract, reopened, saved, evidence)
  invisible(gc())
}
summary <- rbindlist(summary_rows)
checks <- rbindlist(verification_rows)
stopifnot(identical(protected, tools::md5sum(names(protected))))
output_paths <- list.files(out_dir, full.names = TRUE)
saveRDS(list(candidate_manifest_md5 = expected_manifest, source_hashes = protected,
  outputs = tools::md5sum(output_paths), summary = summary, checks = checks,
  manual_decisions_applied = FALSE, session = sessionInfo()),
  file.path(out_dir, "export_manifest.rds"))
print(summary)
print(checks)
message("Export verified; source files and candidate unchanged. ", out_dir)
