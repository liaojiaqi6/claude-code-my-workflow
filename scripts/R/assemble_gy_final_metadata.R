# ============================================================
# Assemble the approved GY-only identity and observation-level CARD layers
# Author: Jiaqi Liao / Codex, 2026-11-18
# Inputs: config/asif_card_gy_final.json and authenticated approved checkpoints
# Outputs: Compact metadata/crosswalk/catalogue files in the fresh C: staging root
# No matching, KL identity input, manual review or original-row deletion.
# ============================================================

# 0. Setup and authenticate inputs ---------------------------------------------
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(haven)
  library(digest)
})
set.seed(20261118L)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
config_path <- Sys.getenv("GY_FINAL_CONFIG", "config/asif_card_gy_final.json")
cfg <- read_json(config_path, simplifyVector = TRUE)
run <- cfg$run
stage <- cfg$staging
expected <- cfg$expected
seal <- read_json(file.path(run, "inputs_authenticated.json"), simplifyVector = TRUE)
stopifnot(isTRUE(seal$passed), isTRUE(read_json(
  file.path(run, "storage_location_established.json"))$passed))
for (path in names(seal$input_sha256)) {
  stopifnot(digest(file = path, algo = "sha256") == seal$input_sha256[[path]])
}
stopifnot(!file.exists(file.path(stage, "metadata_objects.rds")))

#' Read an authenticated, named GY input without evaluating legacy code.
#' @param name Configuration input name.
#' @return Original data.table checkpoint.
read_input <- function(name) {
  path <- cfg$inputs[[name]]
  stopifnot(!grepl("kl_", tolower(path), fixed = TRUE))
  as.data.table(readRDS(path))
}

#' Compare literal profile values with equivalent missing character tokens.
#' @param a Actual values. @param b Approved values.
#' @return One logical; dates/numbers compare exactly, characters are not trimmed.
same_values <- function(a, b) {
  if (is.character(a) || is.character(b)) {
    a <- enc2utf8(as.character(a)); b <- enc2utf8(as.character(b))
    a[is.na(a)] <- ""; b[is.na(b)] <- ""
    identical(a, b)
  } else {
    identical(is.na(a), is.na(b)) && all(as.numeric(a[!is.na(a)]) ==
      as.numeric(b[!is.na(b)]))
  }
}

#' Save exact R objects and the existing documented Stata transport.
#' @param x Data table. @param name New artifact basename.
#' @return Export sizes/hashes and conversion counts; refuses overwrite.
write_checked <- function(x, name) {
  rds <- file.path(stage, paste0(name, ".rds"))
  dta <- file.path(stage, paste0(name, ".dta"))
  stopifnot(!file.exists(rds), !file.exists(dta))
  saveRDS(x, rds, compress = FALSE)
  y <- copy(x)
  trims <- 0L
  for (field in names(y)) {
    if (is.logical(y[[field]])) set(y, j = field, value = as.integer(y[[field]]))
    if (is.character(y[[field]])) {
      value <- y[[field]]; value[is.na(value)] <- ""
      clean <- sub(" +$", "", value)
      trims <- trims + sum(clean != value)
      set(y, j = field, value = clean)
    }
  }
  write_dta(y, dta, version = 14, strl_threshold = 128)
  check <- as.data.table(read_dta(dta))
  stopifnot(nrow(check) == nrow(y), identical(names(check), names(y)))
  for (field in names(y)) stopifnot(same_values(check[[field]], y[[field]]))
  list(name = name, rows = nrow(y), variables = ncol(y),
    dta_sha256 = digest(file = dta, algo = "sha256"),
    rds_sha256 = digest(file = rds, algo = "sha256"),
    trailing_space_cells = trims, full_cell_readback = TRUE)
}

base <- read_input("baseline_links")
source_rows <- read_input("baseline_rows")
base_seal <- readRDS(cfg$inputs$baseline_seal)
for (path in unlist(cfg$inputs[c("baseline_links", "baseline_rows")])) {
  stopifnot(unname(tools::md5sum(path)) == unname(base_seal$artifact_md5[path]))
}
stopifnot(nrow(source_rows) == expected$rows,
  identical(as.integer(source_rows$record_id), seq_len(expected$rows)))
setorder(base, firm_id)
stopifnot(identical(as.integer(base$firm_id), seq_len(expected$original_GYs)),
  identical(source_rows$gy_id, base$gy_id[source_rows$firm_id]))
assignments <- read_input("stage1")
cohort <- read_input("cohort")
stopifnot(nrow(assignments) == 254105L, nrow(cohort) == nrow(assignments))
stopifnot(!anyDuplicated(assignments$record_id), !anyDuplicated(cohort$record_id))
ix <- match(cohort$record_id, assignments$record_id)
for (field in c("gy_id", "stage1_firm_id", "split_approved", "year")) {
  stopifnot(same_values(cohort[[field]], assignments[[field]][ix]))
}
stopifnot(uniqueN(assignments[split_approved == TRUE, gy_id]) == expected$split_GYs)

# 1. Replay identity decisions; CARD groups cannot create a union ---------------
unit <- source_rows$gy_id
unit[assignments$record_id] <- assignments$stage1_firm_id
units <- sort(unique(unit), method = "radix")
stopifnot(length(units) == expected$stage1_histories)
approved <- as.data.table(read_dta(cfg$inputs$accepted))
no_links <- as.data.table(read_dta(cfg$inputs$no_links))
stopifnot(nrow(approved) == expected$accepted_pairs,
  nrow(no_links) == expected$no_link_pairs,
  all(grepl("~POST$", approved$focal_id)))
parent <- seq_along(units)
#' Find one union root; only approved edges update the parent array.
#' @param i Existing unit index. @return Root index.
find_root <- function(i) {
  while (parent[i] != i) i <- parent[i]
  i
}
left <- match(approved$focal_id, units); right <- match(approved$outside_id, units)
stopifnot(!anyNA(left), !anyNA(right))
for (i in seq_along(left)) {
  a <- find_root(left[i]); b <- find_root(right[i])
  if (a != b) parent[max(a, b)] <- min(a, b)
}
while (any(parent != parent[parent])) parent <- parent[parent]
nl <- match(no_links$focal_id, units); nr <- match(no_links$outside_id, units)
stopifnot(!anyNA(nl), !anyNA(nr), all(parent[nl] != parent[nr]))
keys <- sort(unique(units[parent]), method = "radix")
stopifnot(length(keys) == expected$final_firms)
unit_dictionary <- data.table(gy_unit_id = units, final_firm_key = units[parent],
  firm_id_final = match(units[parent], keys),
  cross_gy_merged = as.integer(tabulate(parent, nbins = length(units))[parent] > 1L))
ui <- match(unit, units)
crosswalk <- data.table(source_record_id = source_rows$record_id,
  source_gy_id = source_rows$gy_id, year = as.integer(source_rows$year),
  gy_unit_id = unit, final_firm_key = unit_dictionary$final_firm_key[ui],
  firm_id_final = as.integer(unit_dictionary$firm_id_final[ui]),
  gy_split_approved = integer(expected$rows),
  cross_gy_merged = unit_dictionary$cross_gy_merged[ui],
  manual_excluded = integer(expected$rows), overlap_preferred = rep(1L, expected$rows))
crosswalk[assignments$record_id, gy_split_approved := as.integer(assignments$split_approved)]
exclusions <- as.data.table(read_dta(cfg$inputs$exclusions))
preferences <- as.data.table(read_dta(cfg$inputs$overlap_preferences))
excluded_ids <- exclusions$record_id
alternative_ids <- preferences[preferred_record == 0L, record_id]
stopifnot(length(excluded_ids) == expected$excluded_rows,
  length(alternative_ids) == expected$nonpreferred_overlap_rows,
  !length(intersect(excluded_ids, alternative_ids)),
  !anyDuplicated(excluded_ids), !anyDuplicated(alternative_ids),
  all(c(excluded_ids, alternative_ids) %in% source_rows$record_id))
crosswalk[excluded_ids, manual_excluded := 1L]
crosswalk[alternative_ids, overlap_preferred := 0L]
crosswalk[, analysis_preferred := as.integer(manual_excluded == 0L & overlap_preferred == 1L)]
crosswalk[, firm_year_rows := .N, by = .(firm_id_final, year)]
crosswalk[, final_firm_year_duplicate := as.integer(firm_year_rows > 1L)]
stopifnot(sum(crosswalk$analysis_preferred) == expected$preferred_rows,
  !anyDuplicated(crosswalk[analysis_preferred == 1L, .(firm_id_final, year)]))
message("Phase 2: approved identities and row preferences passed; 921,430 final IDs.")

# 2. Validate approved registry endpoints, including explicit legacy fills ------
records <- read_input("registry_records")
entities <- read_input("registry_entities")
groups <- read_input("registry_groups")
fills <- read_input("fill_provenance")
stopifnot(!anyDuplicated(records$newgcid), !anyDuplicated(entities$entity_id),
  !anyDuplicated(groups$entity_id), nrow(fills) == 5L)
registry_seal <- readRDS(cfg$inputs$registry_seal)
stopifnot(unname(tools::md5sum(cfg$inputs$registry_groups)) ==
  unname(registry_seal$artifact_md5[cfg$inputs$registry_groups]))
stopifnot(unname(tools::md5sum(cfg$inputs$registry_records)) ==
  "ef876771dcf85351eb25ea99a9d7a6c4",
  unname(tools::md5sum(cfg$inputs$registry_entities)) ==
  "82e8639b9d44725c0371f57ff59600af")
payload <- c("reg_name_raw", "reg_org_raw", "reg_former_names", "reg_status_raw",
  "reg_approval_date", "reg_establishment_date", "reg_province", "reg_city", "reg_county",
  "reg_uscc", "reg_registration")
matched_base <- base[usable_link == TRUE]
entity_pos <- match(matched_base$entity_id, entities$entity_id)
stopifnot(!anyNA(entity_pos))
reference <- copy(entities[entity_pos])
for (i in seq_len(nrow(fills))) {
  j <- match(fills$firm_id[i], matched_base$firm_id)
  donor <- match(fills$source_entity_id[i], entities$entity_id)
  stopifnot(!is.na(j), !is.na(donor), fills$field[i] %in% payload)
  set(reference, i = j, j = fills$field[i], value = entities[[fills$field[i]]][donor])
}
stopifnot(same_values(matched_base$selected_newgcid, reference$selected_newgcid))
for (field in payload) stopifnot(same_values(matched_base[[field]], reference[[field]]))
base_raw <- match(matched_base$selected_newgcid, records$newgcid)
stopifnot(!anyNA(base_raw), all(records$entity_id[base_raw] == matched_base$entity_id))
scope_matched <- cohort[card_link_usable == TRUE]
scope_raw <- match(scope_matched$selected_newgcid, records$newgcid)
stopifnot(!anyNA(scope_raw), all(records$entity_id[scope_raw] == scope_matched$entity_id))
for (field in payload) stopifnot(same_values(scope_matched[[field]], records[[field]][scope_raw]))
manual <- read_input("manual_card")
manual_ok <- manual[usable_link == TRUE]
stopifnot(all(cohort$selected_newgcid[match(manual_ok$record_id, cohort$record_id)] ==
  manual_ok$selected_newgcid))
message("All approved canonical/manual CARD source endpoints passed.")

# 3. Assemble row payloads; merging ASIF identities never propagates CARD -------
bi <- source_rows$firm_id
card <- data.table(card_link_status = base$status[bi],
  card_link_usable = as.integer(base$usable_link[bi]),
  card_link_method = base$match_stage[bi], card_link_reason = base$final_reason[bi],
  card_entity_id = as.double(base$entity_id[bi]),
  card_newgcid = as.character(base$selected_newgcid[bi]))
names_map <- c(reg_name_raw = "card_reg_name", reg_org_raw = "card_org_code",
  reg_former_names = "card_former_names", reg_status_raw = "card_status_raw",
  reg_approval_date = "card_approval_date", reg_establishment_date = "card_estab_date",
  reg_province = "card_province", reg_city = "card_city", reg_county = "card_county",
  reg_uscc = "card_uscc", reg_registration = "card_reg_no")
for (field in names(names_map)) set(card, j = names_map[[field]], value = base[[field]][bi])
card[, ':='(card_candidate_count = as.integer(base$candidate_entities[bi]),
  card_payload_filled = as.integer(base$payload_filled[bi] %in% TRUE),
  card_row_relaxation = 0L, card_name_priority = 0L,
  card_manual_review = 0L, card_manual_override = 0L,
  card_match_unit = "GY_history", card_profile_policy = "legacy_consistent_record")]
card[card_payload_filled == 1L, card_profile_policy := "legacy_consistent_fill"]
ci <- cohort$record_id
for (pair in list(c("card_link_status", "card_match_status"),
  c("card_link_usable", "card_link_usable"), c("card_link_method", "card_match_stage"),
  c("card_link_reason", "card_match_reason"), c("card_entity_id", "entity_id"),
  c("card_newgcid", "selected_newgcid"), c("card_candidate_count", "candidate_groups"),
  c("card_match_unit", "matching_unit"))) {
  value <- cohort[[pair[2L]]]
  if (is.logical(value)) value <- as.integer(value)
  set(card, i = ci, j = pair[1L], value = value)
}
for (field in names(names_map)) set(card, i = ci, j = names_map[[field]], value = cohort[[field]])
for (pair in list(c("card_row_relaxation", "row_relaxation_scope"),
  c("card_name_priority", "name_priority_applied"),
  c("card_manual_review", "manual_review_applied"),
  c("card_manual_override", "manual_profile_override"))) {
  set(card, i = ci, j = pair[1L], value = as.integer(cohort[[pair[2L]]]))
}
set(card, i = ci, j = "card_payload_filled", value = 0L)
set(card, i = ci, j = "card_profile_policy", value = "latest_whole_record")
card[card_manual_review == 1L & card_link_usable == 1L,
  card_profile_policy := "manual_exact_record"]
card[card_link_usable == 0L, card_profile_policy := "no_usable_profile"]
card[, card_reg_group_id := as.integer(groups$reg_group_id[match(card_entity_id, groups$entity_id)])]
card[card_link_usable == 0L, card_reg_group_id := NA_integer_]
scope_usable <- cohort$card_link_usable == TRUE
stopifnot(all(card$card_reg_group_id[ci][scope_usable] ==
  cohort$reg_group_id[scope_usable]),
  sum(card$card_link_usable) == expected$matched_rows,
  all((card$card_link_status == "matched") == (card$card_link_usable == 1L)),
  sum(card$card_link_status == "unmatched") == expected$unmatched_rows,
  !any(card$card_link_status == "ambiguous"),
  sum(card$card_manual_override) == expected$manual_profile_overrides)
card[, card_date_available := as.integer(card_link_usable == 1L & !is.na(card_approval_date))]
card[, card_profile_auto_ok := as.integer(card_link_usable == 1L & card_manual_override == 0L)]
mixed <- data.table(firm_id_final = crosswalk$firm_id_final, group = card$card_reg_group_id,
  profile = card$card_newgcid, usable = card$card_link_usable, status = card$card_status_raw)
firm_card_summary <- mixed[, .(source_rows = .N, matched_rows = sum(usable)),
  by = firm_id_final]
# Count distinct pairs once; avoid millions of per-firm R uniqueN calls.
count_fields <- c(group = "distinct_CARD_groups", profile = "distinct_CARD_records",
  status = "distinct_status_strings")
for (field in names(count_fields)) {
  pairs <- unique(mixed[usable == 1L, c("firm_id_final", field), with = FALSE])
  if (field == "status") pairs <- pairs[!is.na(status) & status != ""]
  counts <- pairs[, .(n = .N), by = firm_id_final]
  column <- count_fields[[field]]
  set(firm_card_summary, j = column, value = 0L)
  set(firm_card_summary, i = match(counts$firm_id_final, firm_card_summary$firm_id_final),
    j = column, value = counts$n)
}
card[, card_firm_profile_mixed := as.integer(firm_card_summary$distinct_CARD_records[
  match(crosswalk$firm_id_final, firm_card_summary$firm_id_final)] > 1L)]
message("Phase 3: all approved CARD endpoints and 3,673,398 row matches passed.")

# 4. Export metadata only after storage location and endpoint checks passed -----
asif_fields <- setdiff(names(crosswalk), c("source_gy_id", "firm_year_rows"))
asif_meta <- crosswalk[, asif_fields, with = FALSE]
card_meta <- cbind(copy(asif_meta), card)
registry_history <- copy(records[, c("newgcid", "entity_id", "registry_source_row", payload), with = FALSE])
registry_history[, card_reg_group_id := groups$reg_group_id[match(entity_id, groups$entity_id)]]
filled_provenance <- merge(fills, base[, .(firm_id, source_gy_id = gy_id)], by = "firm_id")
saveRDS(list(unit_dictionary = unit_dictionary, firm_card_summary = firm_card_summary,
  input_hashes = seal$input_sha256), file.path(stage, "metadata_objects.rds"), compress = FALSE)
exports <- lapply(list(asif_metadata = asif_meta, asif_card_metadata = card_meta,
  row_crosswalk = crosswalk, unit_dictionary = unit_dictionary,
  firm_card_summary = firm_card_summary, CARD_registration_history = registry_history,
  legacy_fill_provenance = filled_provenance), function(x) x)
names_exports <- names(exports)
receipts <- lapply(seq_along(exports), function(i) write_checked(exports[[i]], names_exports[i]))
for (path in names(seal$input_sha256)) stopifnot(
  digest(file = path, algo = "sha256") == seal$input_sha256[[path]])
write_json(list(passed = TRUE, rows = nrow(crosswalk), original_GYs = nrow(base),
  stage1_histories = length(units), final_firms = length(keys),
  accepted_links = nrow(approved), no_links = nrow(no_links),
  preferred_rows = sum(crosswalk$analysis_preferred),
  matched_rows = sum(card$card_link_usable), unmatched_rows = sum(card$card_link_usable == 0L),
  matched_without_date = sum(card$card_link_usable == 1L & card$card_date_available == 0L),
  manual_profile_overrides = sum(card$card_manual_override),
  registration_history_rows = nrow(registry_history),
  original_rows_dropped = 0L, no_KL_identity_inputs = TRUE, exports = receipts,
  code_sha256 = digest(file = "scripts/R/assemble_gy_final_metadata.R", algo = "sha256")),
  file.path(run, "metadata_verified_by_producer.json"), pretty = TRUE, auto_unbox = TRUE)
message("Metadata exports completed; large final binary exports still require independent verification.")
