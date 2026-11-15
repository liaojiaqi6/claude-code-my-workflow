# Title: Exact name–province matching helpers
# Author: Jiaqi Liao / Codex, 2026-11-06
# Inputs: normalized name/province keys and registry-entity candidate tables
# Outputs: complete candidates and deterministic decisions; no file writes

#' Standardize outer whitespace only, preserving literal province labels.
#' @param x Province strings tied to each historical/current/former name alias.
#' @return Character keys with no inferred geography or suffix changes.
province_name_key <- function(x) {
  gsub('^[\\s\\p{Z}]+|[\\s\\p{Z}]+$', '', x, perl = TRUE)
}

#' Join every name/province candidate without truncating ambiguous keys.
#' @param left,right Unique ASIF/registry key tables.
#' @param max_rows Maximum complete join size before a memory-budget abort.
#' @return Complete evidence table; repeated entities are later deduplicated.
join_name_province <- function(left, right, max_rows = 1e7) {
  keys <- c('name_key', 'province_key')
  sizes <- merge(left[, .(n_left = .N), by = keys],
    right[, .(n_right = .N), by = keys], by = keys)
  expected <- sum(as.double(sizes$n_left) * sizes$n_right)
  if (!is.finite(expected) || expected > max_rows) {
    stop('Name/province candidate join exceeds its complete-join budget.')
  }
  result <- merge(left, right, by = keys, allow.cartesian = TRUE)
  stopifnot(nrow(result) == expected)
  result
}

#' Resolve fallback candidates while retaining all outside-scope competing claims.
#' @param target_ids Target firm IDs; candidate_pairs unique firm/entity pairs.
#' @param outside_claims Supported claims for every non-target KL history.
#' @param entities Registry entities with payload_ambiguous flags.
#' @return Decisions, full claims and shared-entity counts.
resolve_name_province <- function(target_ids, candidate_pairs, outside_claims, entities) {
  stopifnot(!anyDuplicated(target_ids),
    all(candidate_pairs$firm_id %in% target_ids),
    !any(outside_claims$firm_id %in% target_ids))
  pairs <- unique(candidate_pairs[, .(firm_id, entity_id)])
  claims <- unique(data.table::rbindlist(list(outside_claims[, .(firm_id, entity_id)], pairs)))
  entity_claims <- claims[, .(claiming_firms = .N), by = entity_id]
  counts <- pairs[, .(np_candidates = .N), by = firm_id]
  d <- merge(data.table::data.table(firm_id = target_ids), counts, by = 'firm_id', all.x = TRUE)
  d[is.na(np_candidates), np_candidates := 0L]
  d[, entity_id := NA_integer_]
  one <- pairs[firm_id %in% d[np_candidates == 1L, firm_id]]
  d[one, entity_id := i.entity_id, on = 'firm_id']
  d <- merge(d, entities[, .(entity_id, payload_ambiguous)], by = 'entity_id', all.x = TRUE)
  d <- merge(d, entity_claims, by = 'entity_id', all.x = TRUE)
  stopifnot(all(d[np_candidates == 1L, !is.na(payload_ambiguous) & !is.na(claiming_firms)]))
  d[, np_result := data.table::fcase(
    np_candidates == 0L, 'no_name_province_candidate',
    np_candidates > 1L, 'multiple_name_province_entities',
    payload_ambiguous == TRUE, 'ambiguous_registry_payload',
    claiming_firms > 1L, 'registry_claimed_by_other_kl',
    default = 'matched_name_province')]
  data.table::setorder(d, firm_id)
  list(decisions = d, claims = claims, entity_claims = entity_claims)
}
