# Pure helpers for CARD information consistency within authoritative GY histories.
# No owner reservation, competing-history, geography or temporal veto is applied.

#' Normalize observed registry text for comparison without inventing missing data.
#' @param x Raw character values.
#' @param identifier Whether to fold identifier case, spaces and display hyphens.
#' @return Character keys, with missing/sentinel values represented by empty text.
gy_text_key <- function(x, identifier = FALSE) {
  value <- stringi::stri_trans_nfkc(as.character(x))
  value <- trimws(value, whitespace = "[\\s\\p{Z}]")
  missing <- c("", ".", "-", "--", "***", "NA", "N/A", "NULL", "NONE",
    "无", "暂无", "未公开", "暂未公开", "未知", "不详", "未提供")
  value[is.na(value) | toupper(value) %in% missing] <- ""
  if (identifier) {
    value <- toupper(gsub("[\\s\\p{Z}]+", "", value, perl = TRUE))
    value <- clean_registry_org(value)
    value <- sub("^([0-9]+)\\.0$", "\\1", value)
  }
  value
}

#' Build row-aligned comparison keys for the selected CARD conflict fields.
#' @param records Registry payload rows; repeated representative IDs are allowed.
#' @param fields Names of retained CARD fields to check.
#' @return Data table with entity_id and one character key per checked field.
gy_payload_keys <- function(records, fields) {
  stopifnot(all(fields %in% names(records)))
  result <- records[, .(entity_id)]
  for (field in fields) {
    value <- if (field == "reg_status_raw") {
      status <- gy_text_key(records[[field]])
      distinct_status <- unique(status)
      distinct_key <- registry_status_key(distinct_status)
      distinct_key[distinct_status == "" | is.na(distinct_key)] <- ""
      key <- distinct_key[match(status, distinct_status)]
      key
    } else if (inherits(records[[field]], "Date")) {
      key <- as.character(records[[field]])
      key[is.na(key)] <- ""
      key
    } else {
      gy_text_key(records[[field]],
        identifier = field %in% c("reg_registration", "reg_uscc", "reg_org_raw"))
    }
    data.table::set(result, j = field, value = value)
  }
  result
}

#' Accept candidate groups only when their checked known CARD values agree.
#' @param pairs All trusted GY/entity candidate pairs; duplicate evidence is allowed.
#' @param entities Frozen canonical payloads and information scores.
#' @param fields Checked CARD fields; name/code aliases may be outside this set.
#' @return Named list of decisions, chosen payloads, key evidence and fill donors.
resolve_gy_payloads <- function(pairs, entities, fields) {
  pairs <- unique(pairs[, .(firm_id, entity_id)])
  stopifnot(!anyDuplicated(pairs), !anyNA(pairs$firm_id),
    !anyDuplicated(entities$entity_id),
    all(pairs$entity_id %in% entities$entity_id))
  keys <- gy_payload_keys(entities, fields)
  evidence <- merge(pairs, keys, by = "entity_id")
  long <- data.table::melt(evidence, id.vars = c("firm_id", "entity_id"),
    measure.vars = fields, variable.name = "field", value.name = "value",
    variable.factor = FALSE)
  observed <- long[value != ""]
  field_counts <- observed[, .(known_values = data.table::uniqueN(value)),
    by = .(firm_id, field)]
  conflicts <- field_counts[known_values > 1L]
  decisions <- pairs[, .(candidate_entities = .N), by = firm_id]
  decisions[, conflict_fields := ""]
  decisions[conflicts[, .(conflict_fields = paste(sort(field), collapse = " | ")),
    by = firm_id], on = "firm_id", conflict_fields := i.conflict_fields]
  decisions[, consistent := conflict_fields == ""]

  ranked <- merge(pairs[firm_id %in% decisions[consistent == TRUE, firm_id]],
    entities, by = "entity_id")
  key_rows <- keys[match(ranked$entity_id, keys$entity_id)]
  known_count <- rowSums(as.data.frame(key_rows[, fields, with = FALSE]) != "")
  ranked[, core_fields_known := known_count]
  data.table::setorderv(ranked,
    c("firm_id", "core_fields_known", "information_score", "reg_approval_date", "entity_id"),
    c(1L, -1L, -1L, -1L, 1L), na.last = TRUE)
  selected <- ranked[!duplicated(firm_id)]
  fills <- list()
  for (field in fields) {
    selected_key <- gy_payload_keys(selected, field)[[field]]
    need <- selected$firm_id[selected_key == ""]
    donors <- ranked[firm_id %in% need &
      keys[[field]][match(entity_id, keys$entity_id)] != ""]
    donors <- donors[!duplicated(firm_id)]
    if (nrow(donors)) {
      index <- match(donors$firm_id, selected$firm_id)
      data.table::set(selected, i = index, j = field, value = donors[[field]])
      fills[[field]] <- donors[, .(firm_id, field = field,
        source_entity_id = entity_id)]
    }
  }
  fill_table <- if (length(fills)) data.table::rbindlist(fills) else
    data.table::data.table(firm_id = integer(), field = character(),
      source_entity_id = integer())
  selected[, payload_filled := firm_id %in% fill_table$firm_id]
  decisions[, chosen_entity_id := selected$entity_id[match(firm_id, selected$firm_id)]]
  list(decisions = decisions, selected = selected,
    comparison_evidence = evidence, field_counts = field_counts,
    conflicts = conflicts, fill_provenance = fill_table)
}
