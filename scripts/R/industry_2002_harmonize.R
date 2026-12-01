# Evidence-bound industry harmonization helpers; no files written here.
# Author: project research workflow / Codex; 2026-10-24.
# Inputs: original contemporaneous codes, validated Appendix B, GB2002 register.
# Outputs: time-varying assignments; unresolved codes never default to N.
# 1. Code normalization and reviewed reference ---------------------------------

#' Normalize an integer code without truncating malformed noninteger values.
#' @param x Numeric or character vector.
#' @return Integer vector, with malformed or nonpositive values missing.
normalize_industry_code <- function(x) {
  value <- suppressWarnings(as.numeric(as.character(x)))
  value[!is.finite(value) | value != floor(value) | value <= 0 |
    value > .Machine$integer.max] <- NA_real_
  as.integer(value)
}

#' Read the validated manufacturing crosswalk and official code register.
#' @param reference_dir Directory containing immutable reference artifacts.
#' @return Named list of reference tables.
load_industry_reference <- function(reference_dir = "Data/reference/industry_2002") {
  reference_paths <- c(pairs = file.path(reference_dir,
    "validated/gb1994_to_2002_pairs.csv"),
    official = file.path(reference_dir, "gb2002_official_codes.csv"))
  expected_sha256 <- c(
    pairs = "bebc657ee069445fdf7c22bd4509cc87e1a8cea64028addea2c440ebd4a32f97",
    official = "3c874d1bd20865e44e5b254d4b3bb91dc72652ccee31aacee3ac254891e533f5")
  actual_sha256 <- vapply(reference_paths, function(path) {
    digest::digest(path, algo = "sha256", file = TRUE)
  }, character(1))
  stopifnot(identical(actual_sha256, expected_sha256))
  pairs <- data.table::fread(file.path(reference_dir,
    "validated/gb1994_to_2002_pairs.csv"))
  official <- data.table::fread(file.path(reference_dir, "gb2002_official_codes.csv"))
  official[, code := as.integer(code)]
  stopifnot(!anyDuplicated(pairs[, .(old_code, new_code)]),
    !anyDuplicated(official[, .(level, code)]),
    all(pairs$new_code %in% official[level == 4L, code]),
    data.table::uniqueN(pairs[old_code >= 1300 & old_code < 4400, old_code]) == 544L,
    data.table::uniqueN(pairs[new_code >= 1300 & new_code < 4400, new_code]) == 482L)
  list(pairs = pairs, official = official, semantic_codes = c(3420L, 3563L, 6290L))
}

#' Resolve one code tuple; does not infer activity or borrow another year's code.
#' @param code2,code3,code4 Supplied numeric hierarchy (may be missing).
#' @param vintage old, new, or unknown (CESD before 2003).
#' @param reference Output of load_industry_reference().
#' @return One-row assignment with candidates and explicit uncertainty.
resolve_industry_tuple <- function(code2, code3, code4, vintage, reference) {
  pairs <- reference$pairs
  official <- reference$official
  valid2 <- official[level == 2L, code]
  valid3 <- official[level == 3L, code]
  valid4 <- official[level == 4L, code]
  result <- data.table::data.table(cic2_2002 = NA_integer_, cic3_2002 = NA_integer_,
    cic4_2002 = NA_integer_, industry_source_vintage = vintage,
    industry_mapping_status = "unresolved", industry_resolution_level = "none",
    industry_candidate_codes = "", industry_candidate_cic2 = "",
    industry_candidate_set_exhaustive = TRUE,
    industry_rule_id = "", industry_evidence_ref = "",
    industry_mapping_note = "")
  hierarchy_conflict <- (!is.na(code4) & !is.na(code3) & code4 %/% 10L != code3) |
    (!is.na(code4) & !is.na(code2) & code4 %/% 100L != code2) |
    (!is.na(code3) & !is.na(code2) & code3 %/% 10L != code2)
  if (hierarchy_conflict) {
    result[, industry_mapping_status := "unresolved_source_hierarchy_conflict"]
    return(result)
  }
  source_code <- if (!is.na(code4)) code4 else if (!is.na(code3)) code3 else code2
  level <- if (!is.na(code4)) 4L else if (!is.na(code3)) 3L else 2L
  if (is.na(source_code)) {
    result[, industry_mapping_status := "unresolved_missing_source_code"]
    return(result)
  }
  divisor <- 10L^(4L - level)
  old_matches <- pairs[old_code %/% divisor == source_code]
  old_candidates <- sort(unique(old_matches$new_code))
  new_valid <- switch(as.character(level), `2` = source_code %in% valid2,
    `3` = source_code %in% valid3, `4` = source_code %in% valid4)
  new_candidates <- if (new_valid) {
    valid4[valid4 %/% divisor == source_code]
  } else integer()
  # The source review certifies complete old manufacturing code membership,
  # not every sector of the economy. Missing old mappings outside it are unknown.
  source_sector <- source_code %/% 10L^(level - 2L)
  old_scope_complete <- source_sector %in% 13:43 ||
    (level == 4L && nrow(old_matches) > 0L)
  semantic <- any(old_matches$old_code %in% reference$semantic_codes)
  candidates <- switch(vintage, old = old_candidates, new = new_candidates,
    unknown = sort(unique(c(old_candidates, new_candidates))))
  result[, `:=`(industry_candidate_codes = paste(sprintf("%04d", candidates), collapse = ";"),
    industry_candidate_cic2 = paste(sort(unique(candidates %/% 100L)), collapse = ";"),
    industry_rule_id = paste0(vintage, "_level", level, "_", source_code),
    industry_evidence_ref = if (vintage == "new") "gb2002_official_codes.csv" else
      paste0("AppendixB:PDF", paste(unique(old_matches$pdf_pages), collapse = ";")))]
  if (vintage != "new" && semantic) {
    result[, `:=`(industry_mapping_status = "unresolved_partial_definition",
      industry_candidate_set_exhaustive = FALSE,
      industry_mapping_note = "Printed pair does not exhaust semantic branches; activity required")]
    if (level == 4L && source_code == 3420L) {
      result[, industry_candidate_cic2 := "32;35"]
    }
    if (level == 4L && source_code == 3563L) {
      result[, industry_candidate_cic2 := "29;30;31;35;other_material_dependent"]
    }
    return(result)
  }
  if (vintage != "new" && !old_scope_complete) {
    result[, `:=`(industry_mapping_status = "unresolved_vintage_outside_validated_scope",
      industry_candidate_set_exhaustive = FALSE)]
    return(result)
  }
  if (!length(candidates)) {
    result[, industry_mapping_status := "unresolved_invalid_or_unmapped_code"]
    return(result)
  }
  sectors <- unique(candidates %/% 100L)
  if (length(sectors) != 1L) {
    result[, industry_mapping_status := if (vintage == "unknown")
      "unresolved_vintage_or_cross_sector_split" else "unresolved_cross_sector_split"]
    return(result)
  }
  result[, `:=`(cic2_2002 = sectors, industry_resolution_level = "two_digit",
    industry_mapping_status = if (vintage == "new") "gb2002_supplied_code" else
      if (vintage == "old") "validated_gb1994_conversion" else
        "two_edition_invariant_assignment")]
  if (length(unique(candidates %/% 10L)) == 1L) {
    result[, `:=`(cic3_2002 = candidates[1L] %/% 10L,
      industry_resolution_level = "three_digit")]
  }
  if (length(candidates) == 1L) {
    result[, `:=`(cic4_2002 = candidates, industry_resolution_level = "four_digit")]
  }
  if (vintage == "unknown") {
    result[, industry_mapping_note := paste("Conditional on supplied codes representing",
      "one of the two editions; possible upstream backfilling cannot be undone")]
  }
  result
}

#' Harmonize each original row, keeping time variation and row identity intact.
#' @param panel Original rows, source_row/firm_id/year and cic2/3/4_code required.
#' @param dataset ASIF or CESD.
#' @param reference Validated reference list.
#' @return One assignment record per supplied original row; no sample filtering.
harmonize_industry_rows <- function(panel, dataset, reference) {
  check_industry_keys(panel)
  stopifnot(dataset %in% c("ASIF", "CESD"))
  keys <- panel[, .(source_row, firm_id, year,
    code2 = normalize_industry_code(cic2_code), code3 = normalize_industry_code(cic3_code),
    code4 = normalize_industry_code(cic4_code))]
  keys[, vintage := data.table::fifelse(year >= 2003L, "new",
    if (dataset == "ASIF") "old" else "unknown")]
  if (!nrow(keys)) {
    schema <- resolve_industry_tuple(NA_integer_, NA_integer_, NA_integer_, "new", reference)[0]
    return(cbind(keys, schema, data.table::data.table(dataset = character(),
      industry_source_name_cic2 = integer(), industry_source_label_conflict = logical())))
  }
  tuples <- unique(keys[, .(code2, code3, code4, vintage)])
  decisions <- data.table::rbindlist(lapply(seq_len(nrow(tuples)), function(i) {
    r <- tuples[i]
    cbind(r, resolve_industry_tuple(r$code2, r$code3, r$code4, r$vintage, reference))
  }))
  result <- merge(keys, decisions, by = c("code2", "code3", "code4", "vintage"),
    all.x = TRUE, sort = FALSE)
  result <- result[match(panel$source_row, source_row)]
  stopifnot(nrow(result) == nrow(panel), identical(result$source_row, panel$source_row),
    !anyNA(result$industry_mapping_status))
  result[, dataset := dataset]
  result[, `:=`(industry_source_name_cic2 = NA_integer_,
    industry_source_label_conflict = FALSE)]
  if ("cic2_name" %in% names(panel)) {
    normalize_name <- function(x) gsub("[[:space:]]+", "", as.character(x))
    named_divisions <- reference$official[level == 2L]
    name_index <- match(normalize_name(panel$cic2_name),
      normalize_name(named_divisions$name))
    name_sector <- named_divisions$code[name_index]
    conflict <- !is.na(name_sector) & !is.na(result$cic2_2002) &
      name_sector != result$cic2_2002
    result[, `:=`(industry_source_name_cic2 = name_sector,
      industry_source_label_conflict = conflict)]
    rejected <- which(dataset == "CESD" & panel$year <= 2002 & conflict)
    result[rejected, `:=`(cic2_2002 = NA_integer_, cic3_2002 = NA_integer_,
      cic4_2002 = NA_integer_, industry_resolution_level = "none",
      industry_mapping_status = "unresolved_source_label_conflict",
      industry_candidate_set_exhaustive = FALSE,
      industry_mapping_note = paste("Exact supplied division label conflicts with numeric",
        "singleton; neither field overrides the other"))]
  }
  result
}

#' Apply separately reviewed same-year principal-activity decisions only.
#' @param assignments Complete ASIF assignment table.
#' @param decisions Proposed decisions with source identities and evidence.
#' @param reference Validated crosswalk.
#' @return Copy of assignments with evidence-resolved splits, or error on conflict.
apply_industry_activity <- function(assignments, decisions, reference) {
  result <- data.table::copy(assignments)
  stopifnot(!anyDuplicated(decisions$source_row))
  index <- match(decisions$source_row, result$source_row)
  stopifnot(!anyNA(index), all(result$dataset[index] == "ASIF"),
    all(result$year[index] <= 2002L),
    identical(as.character(result$firm_id[index]), as.character(decisions$firm_id)),
    all(result$year[index] == decisions$year),
    all(result$code4[index] == decisions$source_code))
  for (i in which(!is.na(decisions$proposed_cic2))) {
    j <- index[i]
    d <- decisions[i]
    possible <- reference$pairs[old_code == d$source_code, new_code]
    required_evidence <- c("evidence_text", "rule_id", "evidence_file", "review_status")
    stopifnot(all(required_evidence %in% names(d)),
      all(vapply(d[, ..required_evidence], function(x) {
        !is.na(x) && nzchar(trimws(x))
      }, logical(1))),
      d$review_status == "approved_main_activity_review",
      isTRUE(d$evidence_year == d$year),
      isTRUE(d$secondary_evidence_available),
      isTRUE(d$annual_primary_corroborated),
      identical(d$any_secondary_source_conflict, FALSE),
      identical(d$competing_secondary_evidence, FALSE),
      identical(d$unclassified_secondary_evidence, FALSE))
    stopifnot(d$proposed_cic2 %in% (possible %/% 100L),
      is.na(d$proposed_cic4) || d$proposed_cic4 %in% possible,
      is.na(d$proposed_cic4) || d$proposed_cic4 %/% 100L == d$proposed_cic2,
      nzchar(d$evidence_text), nzchar(d$rule_id), nzchar(d$evidence_file),
      result$industry_mapping_status[j] %in% c("unresolved_cross_sector_split",
        "unresolved_partial_definition"))
    result[j, `:=`(cic2_2002 = as.integer(d$proposed_cic2),
      cic3_2002 = if (is.na(d$proposed_cic4)) NA_integer_ else d$proposed_cic4 %/% 10L,
      cic4_2002 = as.integer(d$proposed_cic4),
      industry_resolution_level = if (is.na(d$proposed_cic4)) "two_digit" else "four_digit",
      industry_mapping_status = "contemporaneous_activity_resolved",
      industry_rule_id = d$rule_id, industry_evidence_ref = d$evidence_file,
      industry_mapping_note = d$evidence_text)]
  }
  result
}

#' Attach an assignment table with strict one-to-one row and firm/year checks.
#' @param panel Original data.table.
#' @param assignments Complete decisions for the same dataset.
#' @return Copy with canonical cic2 and harmonization provenance.
attach_industry_assignments <- function(panel, assignments) {
  check_industry_keys(panel)
  check_industry_keys(assignments)
  stopifnot(nrow(assignments) == nrow(panel),
    setequal(assignments$source_row, panel$source_row))
  index <- match(panel$source_row, assignments$source_row)
  stopifnot(!anyNA(index),
    identical(as.character(panel$firm_id), as.character(assignments$firm_id[index])),
    all(panel$year == assignments$year[index]))
  result <- data.table::copy(panel)
  fields <- names(assignments)[grepl("^cic[234]_2002$|^industry_", names(assignments))]
  for (field in fields) data.table::set(result, j = field, value = assignments[[field]][index])
  result[, cic2 := cic2_2002]
  result
}

#' Require complete, unique original row and firm/year identities.
#' @param panel Data.table with source_row, firm_id, year.
#' @return TRUE or error; empty but correctly typed inputs are permitted.
check_industry_keys <- function(panel) {
  stopifnot(is.data.frame(panel), all(c("source_row", "firm_id", "year") %in% names(panel)),
    !anyNA(panel$source_row), !anyDuplicated(panel$source_row),
    !anyNA(panel$firm_id), all(nzchar(trimws(as.character(panel$firm_id)))),
    !anyNA(panel$year), !anyDuplicated(panel[, .(firm_id, year)]))
  TRUE
}
