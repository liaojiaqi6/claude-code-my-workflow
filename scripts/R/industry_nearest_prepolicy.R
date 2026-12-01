# Nearest pre-policy industry imputation; pure helpers, no file writes.
# Author: project research workflow / Codex; 2026-10-26.
# Inputs: sealed conservative assignments and the verified GB2002 code register.
# Outputs: copied assignments, recipient decisions, and a complete nearest-donor ledger.

#' Impute unresolved early industries without using post-policy or imputed donors.
#' @param assignments Conservative assignments for exactly one dataset.
#' @param official Verified GB2002 register with integer code and level fields.
#' @param recipient_years Years eligible for replacement; user contract is 2001:2002.
#' @param donor_years Permitted original donor years; user contract is 2001:2005.
#' @return Named list with assignments, decisions and donors; inputs are unchanged.
impute_nearest_prepolicy <- function(assignments, official,
    recipient_years = 2001:2002, donor_years = 2001:2005) {
  required <- c("source_row", "firm_id", "year", "dataset", "cic2_2002", "cic3_2002",
    "cic4_2002", "industry_mapping_status", "industry_resolution_level", "industry_rule_id",
    "industry_evidence_ref", "industry_mapping_note", "industry_candidate_cic2",
    "industry_candidate_set_exhaustive")
  stopifnot(all(required %in% names(assignments)),
    identical(as.integer(recipient_years), 2001:2002),
    identical(as.integer(donor_years), 2001:2005),
    !anyNA(assignments$source_row), !anyDuplicated(assignments$source_row),
    !anyNA(assignments$firm_id), all(nzchar(trimws(as.character(assignments$firm_id)))),
    !anyNA(assignments$year), !anyDuplicated(assignments[, .(firm_id, year)]),
    data.table::uniqueN(assignments$dataset) == 1L,
    !anyNA(assignments$industry_mapping_status),
    !any(grepl("imput", assignments$industry_mapping_status)),
    !"industry_imputed" %in% names(assignments),
    !anyDuplicated(official[, .(level, code)]))
  result <- data.table::copy(assignments)
  # Original supported rows form a fixed donor pool; filling a row never expands it.
  pool <- assignments[year %in% donor_years & !is.na(cic2_2002)]
  stopifnot(all(pool$cic2_2002 %in% official[level == 2L, code]),
    all(is.na(pool$cic3_2002) | pool$cic3_2002 %in% official[level == 3L, code]),
    all(is.na(pool$cic4_2002) | pool$cic4_2002 %in% official[level == 4L, code]),
    all(is.na(pool$cic3_2002) | pool$cic3_2002 %/% 10L == pool$cic2_2002),
    all(is.na(pool$cic4_2002) | (!is.na(pool$cic3_2002) &
      pool$cic4_2002 %/% 10L == pool$cic3_2002)),
    !any(grepl("^unresolved", pool$industry_mapping_status)))
  recipients <- assignments[year %in% recipient_years & is.na(cic2_2002),
    .(source_row, firm_id, recipient_year = year,
      conservative_status = industry_mapping_status,
      candidate_cic2 = industry_candidate_cic2,
      candidate_set_exhaustive = industry_candidate_set_exhaustive)]
  stopifnot(all(grepl("^unresolved", recipients$conservative_status)))
  donors <- merge(recipients[, .(source_row, firm_id, recipient_year)],
    pool[, .(firm_id, donor_source_row = source_row, donor_year = year,
      donor_cic2 = cic2_2002, donor_cic3 = cic3_2002, donor_cic4 = cic4_2002,
      donor_status = industry_mapping_status)], by = "firm_id", allow.cartesian = TRUE)
  donors[, gap := as.integer(abs(donor_year - recipient_year))]
  if (nrow(donors)) donors <- donors[, .SD[gap == min(gap)], by = source_row]
  data.table::setorder(donors, source_row, donor_year, donor_source_row)
  decisions <- data.table::copy(recipients)
  decisions[, `:=`(decision = "unresolved_no_prepolicy_donor", new_cic2 = NA_integer_,
    new_cic3 = NA_integer_, new_cic4 = NA_integer_, gap = NA_integer_, nearest_n = 0L,
    donor_source_rows = "", donor_years = "", outside_listed_candidates = NA,
    conflicts_exhaustive_candidates = FALSE)]
  if (nrow(donors)) {
    nearest <- donors[, {
      same2 <- data.table::uniqueN(donor_cic2) == 1L
      same3 <- same2 && !anyNA(donor_cic3) && data.table::uniqueN(donor_cic3) == 1L
      same4 <- same3 && !anyNA(donor_cic4) && data.table::uniqueN(donor_cic4) == 1L
      list(decision = if (same2) "imputed_nearest_prepolicy" else
          "unresolved_equal_distance_industry_conflict",
        new_cic2 = if (same2) donor_cic2[1L] else NA_integer_,
        new_cic3 = if (same3) donor_cic3[1L] else NA_integer_,
        new_cic4 = if (same4) donor_cic4[1L] else NA_integer_,
        gap = gap[1L], nearest_n = .N,
        donor_source_rows = paste(donor_source_row, collapse = ";"),
        donor_years = paste(donor_year, collapse = ";"))
    }, by = source_row]
    index <- match(nearest$source_row, decisions$source_row)
    for (field in setdiff(names(nearest), "source_row")) {
      data.table::set(decisions, i = index, j = field, value = nearest[[field]])
    }
  }
  # Candidate disagreement is visible, not disguised as a verified concordance decision.
  adopted <- which(decisions$decision == "imputed_nearest_prepolicy")
  for (i in adopted) {
    candidates <- suppressWarnings(as.integer(strsplit(decisions$candidate_cic2[i],
      ";", fixed = TRUE)[[1L]]))
    listed <- candidates[!is.na(candidates)]
    outside <- if (length(listed)) !decisions$new_cic2[i] %in% listed else NA
    data.table::set(decisions, i, "outside_listed_candidates", outside)
    data.table::set(decisions, i, "conflicts_exhaustive_candidates",
      isTRUE(decisions$candidate_set_exhaustive[i]) && isTRUE(outside))
  }
  snapshot <- c("cic2_2002", "cic3_2002", "cic4_2002", "industry_mapping_status",
    "industry_resolution_level", "industry_rule_id", "industry_evidence_ref",
    "industry_mapping_note")
  for (field in snapshot) data.table::set(result,
    j = paste0("industry_conservative_", sub("^industry_", "", field)),
    value = assignments[[field]])
  result[, `:=`(industry_imputed = FALSE, industry_imputation_status = "not_requested",
    industry_donor_source_rows = "", industry_donor_years = "",
    industry_donor_gap = NA_integer_, industry_nearest_donors = 0L,
    industry_outside_listed_candidates = NA, industry_conflicts_exhaustive_candidates = FALSE)]
  index <- match(decisions$source_row, result$source_row)
  metadata <- c(industry_imputation_status = "decision",
    industry_donor_source_rows = "donor_source_rows", industry_donor_years = "donor_years",
    industry_donor_gap = "gap", industry_nearest_donors = "nearest_n",
    industry_outside_listed_candidates = "outside_listed_candidates",
    industry_conflicts_exhaustive_candidates = "conflicts_exhaustive_candidates")
  for (field in names(metadata)) data.table::set(result, i = index, j = field,
    value = decisions[[metadata[[field]]]])
  filled <- index[adopted]
  if (length(filled)) {
    for (level in 2:4) data.table::set(result, i = filled, j = paste0("cic", level, "_2002"),
      value = decisions[[paste0("new_cic", level)]][adopted])
    result[filled, `:=`(industry_imputed = TRUE,
      industry_mapping_status = "nearest_prepolicy_imputed",
      industry_resolution_level = data.table::fcase(!is.na(cic4_2002), "four_digit",
        !is.na(cic3_2002), "three_digit", default = "two_digit"),
      industry_rule_id = "same_id_nearest_original_valid_2001_2005",
      industry_evidence_ref = paste0("Conservative donor source rows: ",
        industry_donor_source_rows),
      industry_mapping_note = paste("Assumes continuity to nearest pre-policy record;",
        "not contemporaneous activity evidence; original uncertainty retained"))]
  }
  donors <- merge(donors, decisions[, .(source_row, decision)], by = "source_row",
    all.x = TRUE, sort = FALSE)
  data.table::setorder(donors, source_row, donor_year, donor_source_row)
  immutable <- setdiff(names(assignments), snapshot)
  stopifnot(all(vapply(immutable, function(field) {
    identical(result[[field]], assignments[[field]])
  }, logical(1))))
  untouched <- setdiff(seq_len(nrow(assignments)), filled)
  stopifnot(all(vapply(snapshot, function(field) {
    identical(result[[field]][untouched], assignments[[field]][untouched])
  }, logical(1))), all(result$year[filled] %in% recipient_years),
    all(is.na(assignments$cic2_2002[filled])),
    !any(donors$donor_source_row %in% recipients$source_row))
  list(assignments = result, decisions = decisions, donors = donors)
}
