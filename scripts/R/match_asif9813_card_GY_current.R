# Title: ASIF–CARD matching with consistency required only within GY histories
# Author: Jiaqi Liao / Codex, 2026-11-14
# Inputs: Verified name/code candidates and approved positive registration proof.
# Outputs: Separate firm/row linkage, within-GY conflicts and coverage comparison.
# User permits shared CARD entities across all GY histories and overlapping years.

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(stringi)
})
set.seed(20261114)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
code_paths <- c("scripts/R/match_asif9813_card_GY_current.R",
  "scripts/R/asif9813_card_gy_helpers.R", "scripts/R/prematched_expanded_status.R",
  "config/asif9813_card_GY_current_20261114.json")
code_md5 <- tools::md5sum(code_paths)
source("scripts/asif_card/common/paths.R", encoding = "UTF-8")
config <- read_matching_config()
load_matching_helpers()
source("scripts/R/prematched_expanded_status.R", encoding = "UTF-8")
source("scripts/R/asif9813_card_gy_helpers.R", encoding = "UTF-8")
stopifnot(exists("classify_expanded_status", mode = "function"))
policy_path <- "config/asif9813_card_GY_current_20261114.json"
policy <- read_json(policy_path, simplifyVector = TRUE)
output <- policy$output
base <- "output/asif9813_card_GY_current_20261114"
stopifnot(!file.exists(file.path(output, "matching_verified.rds")))
prepared <- readRDS(file.path(output, "candidates_verified.rds"))
stopifnot(prepared$passed,
  identical(prepared$artifact_md5, tools::md5sum(names(prepared$artifact_md5))),
  identical(prepared$code_md5, tools::md5sum(names(prepared$code_md5))),
  identical(prepared$input_md5, tools::md5sum(names(prepared$input_md5))))
for (name in c("registry_entities", "registry_org_aliases", "registry_full_name_aliases")) {
  original <- paste0("output/asif_card_missing_establishment_20261108/", name, ".rds")
  expected <- config$scientific_inputs_md5[[original]]
  path <- resolve_matching_path(original, config)
  actual <- unname(tools::md5sum(path))
  stopifnot(length(expected) == 1L, !is.na(expected),
    length(actual) == 1L, !is.na(actual), identical(actual, unname(expected)))
}

# 1. Candidate evidence is unrestricted by any other GY history ----
candidates <- readRDS(file.path(output, "candidate_stages.rds"))
history <- readRDS(file.path(output, "firm_history.rds"))
source_path <- file.path(base, "source_identity.rds")
observations <- readRDS(source_path)
entity_path <- resolve_matching_path(
  "output/asif_card_missing_establishment_20261108/registry_entities.rds", config)
entities <- readRDS(entity_path)
proof_path <- file.path(base, "registration_screen", "proof.rds")
proof_receipt <- readRDS(file.path(base, "registration_screen", "screen_verified.rds"))
stopifnot(proof_receipt$passed,
  unname(tools::md5sum(proof_path)) == unname(proof_receipt$artifact_md5[proof_path]))
registration <- readRDS(proof_path)
stopifnot(all(registration$name_support | registration$date_place_support))
# Keep approved positive proof; obsolete cross-GY/code-reservation exclusions
# are not used. The four checked CARD fields decide consistency within GY.
registration_pairs <- unique(registration[, .(firm_id, entity_id)])[
  , candidate_stage := "registration_supported"]
candidates <- unique(rbindlist(list(candidates, registration_pairs), use.names = TRUE))
pairs <- unique(candidates[, .(firm_id, entity_id)])
message("Checking four CARD fields within each GY; no cross-GY guard is applied.")
resolved <- resolve_gy_payloads(pairs, entities, policy$conflict_fields)
message("Four-field profile resolution complete; preparing row and comparison ledgers.")

# 2. Attach one coherent registry profile per authoritative GY ----
links <- merge(history, resolved$selected, by = "firm_id", all.x = TRUE)
links <- merge(links, resolved$decisions, by = "firm_id", all.x = TRUE)
links[is.na(candidate_entities), candidate_entities := 0L]
links[is.na(conflict_fields), conflict_fields := ""]
links[is.na(payload_filled), payload_filled := FALSE]
links[, status := fcase(candidate_entities == 0L, "unmatched",
  consistent == TRUE, "matched", default = "ambiguous")]
links[, usable_link := status == "matched"]
links[, final_reason := fcase(status == "unmatched",
  "no_name_code_or_supported_registration_candidate", status == "ambiguous",
  "within_GY_CARD_information_conflict", candidate_entities > 1L,
  "matched_multiple_consistent_CARD_records", default = "matched_single_CARD_record")]
routes <- candidates[, .(match_stage = paste(sort(unique(candidate_stage)), collapse = " | ")),
  by = firm_id]
links[routes, on = "firm_id", match_stage := i.match_stage]
latest_order <- order(observations$firm_id, -observations$year, observations$record_id)
latest_order <- latest_order[!duplicated(observations$firm_id[latest_order])]
latest <- observations[latest_order,
  .(firm_id, asif_name_raw_latest = name_raw, asif_org_raw_latest = org_raw)]
links <- merge(links, latest, by = "firm_id", all.x = TRUE)
shared <- links[usable_link == TRUE, .(registry_histories = .N), by = entity_id]
links[, ':='(registry_histories = 0L, registry_shared = FALSE)]
links[shared, on = "entity_id",
  ':='(registry_histories = i.registry_histories, registry_shared = i.registry_histories > 1L)]
setorder(links, firm_id)
stopifnot(nrow(links) == nrow(history), !anyDuplicated(links$firm_id),
  sum(links$retained_rows) == nrow(observations),
  all(is.na(links[usable_link == FALSE, selected_newgcid])),
  all(is.na(links[usable_link == FALSE, reg_status_raw])),
  all(links[usable_link == TRUE, conflict_fields == ""]))
rows <- merge(observations[, .(record_id, year, firm_id, gy_id, sz_id)],
  links[, .(firm_id, status, usable_link, entity_id, selected_newgcid,
    match_stage, final_reason)], by = "firm_id")
setorder(rows, record_id)
stopifnot(identical(rows$record_id, seq_len(nrow(observations))))
presence <- merge(unique(observations[, .(firm_id, year)]),
  links[usable_link == TRUE, .(firm_id, entity_id)], by = "firm_id")
stopifnot(!anyDuplicated(presence[, .(firm_id, year)]))
shared_years <- presence[, .(GY_histories = .N), by = .(entity_id, year)][GY_histories > 1L]

# 3. Keep every conflicting candidate and compare against the previous release ----
candidate_routes <- candidates[, .(evidence = paste(sort(unique(candidate_stage)), collapse = " | ")),
  by = .(firm_id, entity_id)]
review <- merge(candidate_routes, entities, by = "entity_id")
review <- merge(review, links[, .(firm_id, gy_id, status, conflict_fields,
  final_reason, asif_name_raw_latest)], by = "firm_id")
review[, ':='(manual_registry_id = "", review_notes = "")]
previous <- readRDS(file.path(base, "final", "firm_registry_links.rds"))
stopifnot(identical(links$gy_id, previous$gy_id[match(links$firm_id, previous$firm_id)]))
comparison <- merge(links[, .(firm_id, gy_id, retained_rows, new_status = status,
  new_entity = entity_id, new_reason = final_reason)], previous[, .(firm_id,
  previous_status = status, previous_entity = entity_id, previous_reason = final_reason)],
  by = "firm_id")
transitions <- comparison[, .(firms = .N, observations = sum(retained_rows)),
  by = .(previous_status, new_status)]
recoveries <- comparison[previous_status == "ambiguous",
  .(firms = .N, observations = sum(retained_rows)), by = .(previous_reason, new_status)]
summary <- list(total_firms = nrow(links), total_observations = nrow(rows),
  authoritative_id = "工业企业标识码",
  matched_firms = links[status == "matched", .N],
  matched_observations = links[status == "matched", sum(retained_rows)],
  ambiguous_firms = links[status == "ambiguous", .N],
  ambiguous_observations = links[status == "ambiguous", sum(retained_rows)],
  unmatched_firms = links[status == "unmatched", .N],
  unmatched_observations = links[status == "unmatched", sum(retained_rows)],
  matched_multiple_consistent_entities = links[usable_link & candidate_entities > 1L, .N],
  filled_GY_histories = uniqueN(resolved$fill_provenance$firm_id),
  shared_selected_entities = shared[registry_histories > 1L, .N],
  shared_entity_years_allowed = nrow(shared_years),
  all_source_rows_preserved = TRUE, cross_GY_sharing_allowed = TRUE)
objects <- list(firm_registry_links = links, source_row_links = rows,
  effective_candidate_stages = candidates, effective_candidate_pairs = pairs,
  GY_decisions = resolved$decisions, comparison_evidence = resolved$comparison_evidence,
  field_counts = resolved$field_counts, field_conflicts = resolved$conflicts,
  fill_provenance = resolved$fill_provenance,
  matched_firms = links[status == "matched"],
  ambiguous_firms = links[status == "ambiguous"], unmatched_firms = links[status == "unmatched"],
  ambiguous_candidates = review[status == "ambiguous"],
  registry_source_years = presence, shared_registry_years = shared_years,
  comparison = comparison, status_transitions = transitions,
  recoveries_by_previous_reason = recoveries,
  reason_counts = links[, .(firms = .N, observations = sum(retained_rows)),
    by = .(status, final_reason, conflict_fields)], summary = summary)
message("Decisions complete: ", summary$matched_firms, " matched / ",
  summary$ambiguous_firms, " conflicting / ", summary$unmatched_firms, " unmatched. Saving ledgers.")
for (name in names(objects)) {
  saveRDS(objects[[name]], file.path(output, paste0(name, ".rds")), compress = FALSE)
}
write_json(summary, file.path(output, "summary.json"), pretty = TRUE, auto_unbox = TRUE)
write_json(transitions, file.path(output, "status_transitions.json"),
  pretty = TRUE, dataframe = "rows")
stopifnot(identical(code_md5, tools::md5sum(code_paths)))
saveRDS(list(passed = TRUE, source_sha256 = prepared$source_sha256,
  conflict_fields = policy$conflict_fields, cross_GY_sharing_allowed = TRUE,
  code_md5 = code_md5,
  input_md5 = tools::md5sum(c(source_path, entity_path, proof_path,
    file.path(output, "candidates_verified.rds"), file.path(output, "candidate_stages.rds"),
    file.path(base, "final", "firm_registry_links.rds"))),
  artifact_md5 = tools::md5sum(file.path(output, paste0(names(objects), ".rds")))),
  file.path(output, "matching_verified.rds"))
message("GY-consistent matching complete: ", summary$matched_firms, " matched / ",
  summary$ambiguous_firms, " conflicting / ", summary$unmatched_firms, " unmatched.")
