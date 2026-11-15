# Title: Export the separately versioned GY-consistent CARD linkage
# Author: Jiaqi Liao / Codex, 2026-11-14
# Inputs: Sealed within-GY decisions and complete original source-row mapping.
# Outputs: Stata review files and fully checked inputs for the lossless append.

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(jsonlite)
  library(digest)
})
set.seed(20261114)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/asif_card/common/paths.R", encoding = "UTF-8")
export_code_md5 <- tools::md5sum("scripts/R/export_asif9813_card_GY_current.R")
policy <- read_json("config/asif9813_card_GY_current_20261114.json",
  simplifyVector = TRUE)
output <- policy$output
stopifnot(!file.exists(file.path(output, "exports_verified.rds")))
seal <- readRDS(file.path(output, "matching_verified.rds"))
stopifnot(seal$passed)

#' Load an authenticated artifact produced by the new GY matching run.
#' @param name Artifact basename without .rds.
#' @return The checksum-verified serialized object.
load_artifact <- function(name) {
  path <- file.path(output, paste0(name, ".rds"))
  stopifnot(unname(tools::md5sum(path)) == unname(seal$artifact_md5[path]))
  readRDS(path)
}

#' Write a new Stata file and compare every exported cell to its readback.
#' @param data Source table; it is copied before export conversions.
#' @param path Previously absent Stata destination.
#' @return One-row manifest of dimensions and file MD5.
checked_export <- function(data, path) {
  value <- copy(data)
  setnames(value, "firm_id", "card_firm_id", skip_absent = TRUE)
  stopifnot(!file.exists(path), all(nchar(names(value), type = "bytes") <= 32L))
  for (field in names(value)) {
    if (is.logical(value[[field]])) set(value, j = field, value = as.integer(value[[field]]))
    if (is.character(value[[field]])) {
      text <- enc2utf8(as.character(value[[field]]))
      text[is.na(text)] <- ""
      set(value, j = field, value = sub(" +$", "", text))
    }
  }
  write_dta(value, path, version = 14L, strl_threshold = 2045L)
  back <- as.data.table(read_dta(path))
  stopifnot(identical(names(value), names(back)), nrow(value) == nrow(back))
  for (field in names(value)) {
    if (is.character(value[[field]])) {
      stopifnot(identical(value[[field]], as.character(back[[field]])))
    } else {
      stopifnot(identical(as.numeric(value[[field]]), as.numeric(back[[field]])))
    }
  }
  message("Verified Stata export: ", basename(path), " / ", nrow(value), " rows.")
  data.table(file = path, rows = nrow(value), columns = ncol(value),
    md5 = unname(tools::md5sum(path)))
}

# 1. Review and comparison files ----
tables <- c("firm_registry_links", "source_row_links", "matched_firms",
  "ambiguous_firms", "unmatched_firms", "ambiguous_candidates", "GY_decisions",
  "field_conflicts", "fill_provenance", "registry_source_years", "shared_registry_years",
  "status_transitions", "recoveries_by_previous_reason", "reason_counts")
manifest <- rbindlist(lapply(tables, function(name) {
  checked_export(load_artifact(name), file.path(output, paste0(name, ".dta")))
}))

# 2. One coherent payload per GY and the complete original row map ----
links <- load_artifact("firm_registry_links")
setorder(links, firm_id)
stopifnot(identical(links$firm_id, seq_len(nrow(links))))
entity_path <- resolve_matching_path(
  "output/asif_card_missing_establishment_20261108/registry_entities.rds",
  read_matching_config())
expected <- seal$input_md5[entity_path]
stopifnot(length(expected) == 1L, !is.na(expected),
  identical(unname(tools::md5sum(entity_path)), unname(expected)))
entities <- readRDS(entity_path)
multiple <- links[usable_link == TRUE & candidate_entities > 1L,
  .(firm_id, gy_id, representative_entity_id = entity_id, payload_filled)]
multiple_candidates <- merge(load_artifact("effective_candidate_pairs")[
  firm_id %in% multiple$firm_id], multiple, by = "firm_id")
multiple_candidates <- merge(multiple_candidates, entities, by = "entity_id")
saveRDS(multiple_candidates, file.path(output, "matched_multiple_candidates.rds"),
  compress = FALSE)
manifest <- rbindlist(list(manifest, checked_export(multiple_candidates,
  file.path(output, "matched_multiple_candidates.dta"))))
metadata <- links[, .(card_source_row = 0L, card_firm_id = firm_id, card_gy_id = gy_id,
  card_link_status = status, card_link_method = match_stage, card_link_reason = final_reason,
  card_entity_id = entity_id, card_newgcid = selected_newgcid, card_reg_name = reg_name_raw,
  card_org_code = reg_org_raw, card_former_names = reg_former_names,
  card_status_raw = reg_status_raw, card_approval_date = reg_approval_date,
  card_estab_date = reg_establishment_date, card_uscc = reg_uscc,
  card_reg_no = reg_registration, card_province = reg_province,
  card_city = reg_city, card_county = reg_county,
  card_registry_shared = as.integer(registry_shared),
  card_candidate_entities = candidate_entities, card_payload_filled = as.integer(payload_filled),
  card_multiple_consistent = as.integer(usable_link & candidate_entities > 1L))]
saveRDS(metadata, file.path(output, "append_metadata.rds"), compress = FALSE)
manifest <- rbindlist(list(manifest,
  checked_export(metadata, file.path(output, "append_metadata.dta"))))
rows <- load_artifact("source_row_links")
rowmap <- rows[, .(card_source_row = record_id, card_firm_id = firm_id)]
manifest <- rbindlist(list(manifest,
  checked_export(rowmap, file.path(output, "source_firm_map.dta"))))
write_json(list(passed = TRUE, source_rows = nrow(rows), firms = nrow(links),
  source_sha256 = seal$source_sha256,
  metadata_sha256 = digest(file = file.path(output, "append_metadata.dta"), algo = "sha256"),
  row_map_sha256 = digest(file = file.path(output, "source_firm_map.dta"), algo = "sha256")),
  file.path(output, "append_inputs_verified.json"), pretty = TRUE, auto_unbox = TRUE)
stopifnot(identical(export_code_md5,
  tools::md5sum("scripts/R/export_asif9813_card_GY_current.R")))
saveRDS(list(passed = TRUE, exports = manifest,
  matching_receipt_md5 = tools::md5sum(file.path(output, "matching_verified.rds")),
  code_md5 = export_code_md5),
  file.path(output, "exports_verified.rds"))
write_json(manifest, file.path(output, "exports_verified.json"),
  pretty = TRUE, dataframe = "rows")
message("All review files and all appended payload values passed export readback.")
