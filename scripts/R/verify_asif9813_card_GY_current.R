# Title: Independent verification of within-GY CARD consistency and unrestricted sharing
# Author: Jiaqi Liao / Codex, 2026-11-14
# Inputs: Original identity rows, pinned registry inputs and new matching ledgers.
# Outputs: Candidate/decision/payload/row verification receipt and checked examples.
# The production resolver is not called by this verification.

# 0. Setup and authenticated inputs ----
suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
  library(stringi)
})
set.seed(20261114)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/asif_card/common/paths.R", encoding = "UTF-8")
config <- read_matching_config()
load_matching_helpers()
source("scripts/R/prematched_expanded_status.R", encoding = "UTF-8")
source("scripts/R/asif9813_card_gy_helpers.R", encoding = "UTF-8")
policy <- read_json("config/asif9813_card_GY_current_20261114.json",
  simplifyVector = TRUE)
output <- policy$output
base <- "output/asif9813_card_GY_current_20261114"
seal <- readRDS(file.path(output, "matching_verified.rds"))
stopifnot(seal$passed,
  identical(seal$code_md5, tools::md5sum(names(seal$code_md5))),
  identical(seal$input_md5, tools::md5sum(names(seal$input_md5))),
  identical(seal$artifact_md5, tools::md5sum(names(seal$artifact_md5))))

#' Read one frozen canonical input, failing before read if its pin is absent.
#' @param name Historical registry basename.
#' @return Its authenticated data table.
read_registry <- function(name) {
  original <- paste0("output/asif_card_missing_establishment_20261108/", name, ".rds")
  path <- resolve_matching_path(original, config)
  expected <- config$scientific_inputs_md5[[original]]
  actual <- unname(tools::md5sum(path))
  stopifnot(length(expected) == 1L, !is.na(expected),
    length(actual) == 1L, !is.na(actual), identical(actual, unname(expected)))
  readRDS(path)
}

observations <- readRDS(file.path(base, "source_identity.rds"))
entities <- read_registry("registry_entities")
org <- read_registry("registry_org_aliases")
aliases <- read_registry("registry_full_name_aliases")
raw <- read_registry("registry_source_records")
links <- readRDS(file.path(output, "firm_registry_links.rds"))
stopifnot(nrow(observations) == readRDS(file.path(output, "source_profile.rds"))$source_rows,
  nrow(links) == readRDS(file.path(output, "source_profile.rds"))$firms,
  !anyDuplicated(links$firm_id), sum(links$retained_rows) == nrow(observations),
  identical(links$gy_id, observations$gy_id[match(links$firm_id, observations$firm_id)]))

# 1. Independently rebuild every strict and fallback candidate pair ----
code_aliases <- unique(observations[, .(firm_id, org_key = guarded_card_org(org_raw))])[
  org_key != ""]
expected_code <- unique(merge(code_aliases, org, by = "org_key",
  allow.cartesian = TRUE)[, .(firm_id, entity_id)])
name_aliases <- unique(observations[, .(firm_id, full_name = full_registry_name(name_raw))])[
  full_name != ""]
registry_names <- unique(aliases[,
  .(entity_id, full_name = full_registry_name(full_name))])[full_name != ""]
expected_name <- unique(merge(name_aliases, registry_names, by = "full_name",
  allow.cartesian = TRUE)[, .(firm_id, entity_id)])
strict_ids <- unique(c(expected_code$firm_id, expected_name$firm_id))
fallback_aliases <- unique(observations[!firm_id %in% strict_ids,
  .(firm_id, key = validated_registry_name(name_raw))])[key != ""]
fallback_registry <- unique(aliases[,
  .(entity_id, key = validated_registry_name(full_name))])[key != ""]
expected_fallback <- unique(merge(fallback_aliases, fallback_registry,
  by = "key", allow.cartesian = TRUE)[, .(firm_id, entity_id)])

# Registration proof was originally sought for the baseline's unresolved set.
# Rebuild its positive evidence; old owner/code-compatibility flags are irrelevant.
baseline <- readRDS(file.path(base, "registration_screen", "baseline_roster.rds"))
registration <- observations[firm_id %in% baseline[usable_link == FALSE, firm_id],
  .(firm_id, record_id, year, key = normalized_registry_id(registration_raw),
    full = full_registry_name(name_raw), province = province_name_key(prov_name),
    ey = estab_year, em = estab_month)]
registry_numbers <- raw[, .(entity_id, newgcid,
  key = normalized_registry_id(reg_registration), rp = province_name_key(reg_province),
  ry = as.integer(format(reg_establishment_date, "%Y")),
  rm = as.integer(format(reg_establishment_date, "%m")))]
number_pairs <- merge(registration[valid_reg_code(key)],
  registry_numbers[valid_reg_code(key)], by = "key", allow.cartesian = TRUE)
former <- unique(aliases[, .(newgcid, full = full_registry_name(full_name))])[full != ""]
named <- merge(number_pairs[full != ""], former, by = c("newgcid", "full"))
matched_keys <- unique(named[, .(record_id, entity_id, newgcid)])
number_pairs[, name_agrees := paste(record_id, entity_id, newgcid) %in%
  paste(matched_keys$record_id, matched_keys$entity_id, matched_keys$newgcid)]
number_pairs[, date_place_agrees := !is.na(ey) & !is.na(em) &
  ey >= 1800L & ey <= year & em %in% 1:12 & !is.na(ry) & !is.na(rm) &
  ey == ry & em == rm & province != "" & rp != "" & province == rp]
expected_registration <- unique(number_pairs[name_agrees | date_place_agrees,
  .(firm_id, entity_id)])
expected_stages <- rbindlist(list(
  expected_code[, candidate_stage := "organization_code"],
  expected_name[, candidate_stage := "full_name"],
  expected_fallback[, candidate_stage := "normalized_name"],
  expected_registration[, candidate_stage := "registration_supported"]))
actual_stages <- readRDS(file.path(output, "effective_candidate_stages.rds"))
stopifnot(fsetequal(expected_stages, actual_stages))
pairs <- unique(expected_stages[, .(firm_id, entity_id)])
stopifnot(fsetequal(pairs, readRDS(file.path(output, "effective_candidate_pairs.rds"))))
message("Every name/code/fallback/retained-registration candidate was independently rebuilt.")

# 2. Independently count distinct observed values and decide each GY ----
status <- gy_text_key(entities$reg_status_raw)
distinct_status <- unique(status)
distinct_key <- registry_status_key(distinct_status)
distinct_key[distinct_status == "" | is.na(distinct_key)] <- ""
status_key <- distinct_key[match(status, distinct_status)]
date_key <- as.character(entities$reg_approval_date)
date_key[is.na(date_key)] <- ""
keys <- data.table(entity_id = entities$entity_id, reg_status_raw = status_key,
  reg_approval_date = date_key,
  reg_registration = gy_text_key(entities$reg_registration, identifier = TRUE),
  reg_uscc = gy_text_key(entities$reg_uscc, identifier = TRUE))
evidence <- merge(pairs, keys, by = "entity_id")
stopifnot(fsetequal(evidence, readRDS(file.path(output, "comparison_evidence.rds"))))
long <- melt(evidence, id.vars = c("firm_id", "entity_id"),
  measure.vars = policy$conflict_fields, variable.name = "field",
  value.name = "value", variable.factor = FALSE)
counts <- unique(long[value != "", .(firm_id, field, value)])[,
  .(known_values = .N), by = .(firm_id, field)]
conflicts <- counts[known_values > 1L]
stopifnot(fsetequal(conflicts, readRDS(file.path(output, "field_conflicts.rds"))))
accepted <- setdiff(pairs$firm_id, conflicts$firm_id)
stopifnot(setequal(accepted, links[usable_link == TRUE, firm_id]),
  setequal(conflicts$firm_id, links[status == "ambiguous", firm_id]),
  setequal(setdiff(links$firm_id, pairs$firm_id), links[status == "unmatched", firm_id]))

# 3. Independently choose representatives and reconstruct every filled value ----
ranked <- merge(pairs[firm_id %in% accepted], entities, by = "entity_id")
known <- rowSums(as.data.frame(keys[match(ranked$entity_id, keys$entity_id),
  policy$conflict_fields, with = FALSE]) != "")
ranking <- order(ranked$firm_id, -known, -ranked$information_score,
  -as.numeric(ranked$reg_approval_date), ranked$entity_id, na.last = TRUE)
ranked <- ranked[ranking]
selected <- ranked[!duplicated(firm_id)]
donor_rows <- list()
for (field in policy$conflict_fields) {
  selected_keys <- keys[[field]][match(selected$entity_id, keys$entity_id)]
  need <- selected$firm_id[selected_keys == ""]
  donor <- ranked[firm_id %in% need &
    keys[[field]][match(entity_id, keys$entity_id)] != ""]
  donor <- donor[!duplicated(firm_id)]
  if (nrow(donor)) {
    set(selected, i = match(donor$firm_id, selected$firm_id), j = field, value = donor[[field]])
    donor_rows[[field]] <- donor[, .(firm_id, field = field, source_entity_id = entity_id)]
  }
}
donors <- if (length(donor_rows)) rbindlist(donor_rows) else
  data.table(firm_id = integer(), field = character(), source_entity_id = integer())
stopifnot(fsetequal(donors, readRDS(file.path(output, "fill_provenance.rds"))),
  fsetequal(selected[, .(firm_id, entity_id)], links[usable_link == TRUE, .(firm_id, entity_id)]))
index <- match(selected$firm_id, links$firm_id)
for (field in names(entities)) {
  stopifnot(identical(selected[[field]], links[[field]][index]))
}
stopifnot(all(is.na(links[usable_link == FALSE, entity_id])),
  all(is.na(links[usable_link == FALSE, reg_status_raw])),
  all(is.na(links[usable_link == FALSE, reg_approval_date])))

# 4. Every source row has the right GY profile; shared entity-years are permitted ----
rows <- readRDS(file.path(output, "source_row_links.rds"))
index <- match(rows$firm_id, links$firm_id)
stopifnot(identical(rows$record_id, observations$record_id),
  identical(rows$firm_id, observations$firm_id), identical(rows$gy_id, observations$gy_id),
  identical(rows$sz_id, observations$sz_id), identical(rows$year, observations$year),
  identical(rows$status, links$status[index]), identical(rows$entity_id, links$entity_id[index]))
presence <- merge(unique(observations[, .(firm_id, year)]),
  links[usable_link == TRUE, .(firm_id, entity_id)], by = "firm_id")
stopifnot(fsetequal(presence, readRDS(file.path(output, "registry_source_years.rds"))),
  !anyDuplicated(presence[, .(firm_id, year)]))
# Check required examples for every target GY still present in the current source.
beijing_ids <- c("GY1101052009003842", "GY1101051949001252")
chengdu_ids <- c("GY0010042002876823", "GY0010042002876824")
beijing_present <- intersect(unique(observations$gy_id), beijing_ids)
chengdu_present <- intersect(unique(observations$gy_id), chengdu_ids)
stopifnot(nrow(links[gy_id %in% beijing_present]) == length(beijing_present),
  all(links[gy_id %in% beijing_present, usable_link & entity_id == 73L]),
  nrow(links[gy_id %in% chengdu_present]) == length(chengdu_present),
  all(links[gy_id %in% chengdu_present, usable_link & entity_id == 329449L]))
example_ids <- c(beijing_ids, chengdu_ids, "GY0000001987645798", "GY0000001951705508",
  "GY0000001983628449", "GY0000001999628469", "GY0000002005644782", "GY0010012011131008")
examples <- links[gy_id %in% example_ids]
saveRDS(examples, file.path(output, "verified_examples.rds"))
summary <- readRDS(file.path(output, "summary.rds"))
original_previous <- readRDS(
  "output/asif9813_card_20261114/final/firm_registry_links.rds")
transition_rows <- merge(links[, .(gy_id, retained_rows, new_status = status)],
  original_previous[, .(gy_id, previous_status = status)], by = "gy_id", all.x = TRUE)
transition_rows[is.na(previous_status), previous_status := "not_in_previous"]
transitions <- transition_rows[, .(firms = .N, observations = sum(retained_rows)),
  by = .(previous_status, new_status)]
stopifnot(fsetequal(transitions, readRDS(file.path(output, "status_transitions.rds"))))
removed_GYs <- original_previous[!gy_id %in% links$gy_id]
saveRDS(removed_GYs, file.path(output, "previous_GYs_absent_from_current_source.rds"))
for (value in c("matched", "ambiguous", "unmatched")) {
  stopifnot(summary[[paste0(value, "_firms")]] == links[status == value, .N],
    summary[[paste0(value, "_observations")]] == links[status == value, sum(retained_rows)])
}
result <- list(passed = TRUE, all_candidates_independently_rebuilt = TRUE,
  decisions_depend_only_on_four_GY_fields = TRUE, all_payloads_and_donors_verified = TRUE,
  all_original_row_GY_links_verified = TRUE, shared_entity_years_allowed = TRUE,
  Beijing_and_Chengdu_present_examples_matched = TRUE,
  Beijing_examples_present = length(beijing_present), Chengdu_examples_present = length(chengdu_present),
  transitions_independently_checked_by_GY = TRUE,
  previous_GYs_absent_from_current_source = nrow(removed_GYs),
  source_rows = nrow(observations), firms = nrow(links),
  code_md5 = tools::md5sum("scripts/R/verify_asif9813_card_GY_current.R"),
  matching_receipt_md5 = tools::md5sum(file.path(output, "matching_verified.rds")))
saveRDS(result, file.path(output, "independent_verified.rds"))
write_json(result, file.path(output, "independent_verified.json"),
  pretty = TRUE, auto_unbox = TRUE)
message("Independent GY candidate/decision/payload/fill/source-row verification passed.")
