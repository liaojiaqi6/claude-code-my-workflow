# Title: Authenticate and independently rebuild current-source comparison rosters
# Author: Jiaqi Liao / Codex, 2026-11-14
# Purpose: Close historical-roster provenance without editing sealed producers.
# Inputs: Historical release seals, fresh current index and derived GY rosters.
# Output: A compensating independent provenance receipt; matching is unchanged.

suppressPackageStartupMessages({
  library(data.table)
  library(jsonlite)
})
set.seed(20261114)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
old <- "output/asif9813_card_20261114"
out <- "output/asif9813_card_GY_current_20261114"
old_base_seal <- readRDS(file.path(old, "matching_verified.rds"))
old_final_seal <- readRDS(file.path(old, "final", "matching_verified.rds"))
current_seal <- readRDS(file.path(out, "candidates_verified.rds"))
matching <- readRDS(file.path(out, "matching_verified.rds"))
baseline_path <- file.path(old, "firm_registry_links.rds")
previous_path <- file.path(old, "final", "firm_registry_links.rds")
index_path <- file.path(out, "firm_index.rds")
paths <- c(baseline_path, previous_path, index_path,
  file.path(out, "registration_screen", "baseline_roster.rds"),
  file.path(out, "final", "firm_registry_links.rds"),
  file.path(out, "source_profile.rds"),
  file.path(old, "matching_verified.rds"),
  file.path(old, "final", "matching_verified.rds"),
  file.path(out, "candidates_verified.rds"), file.path(out, "matching_verified.rds"))
pins <- c(old_base_seal$artifact_md5[baseline_path],
  old_final_seal$artifact_md5[previous_path], current_seal$artifact_md5[index_path])
stopifnot(length(pins) == 3L, !anyNA(pins))
hashes <- tools::md5sum(paths)
stopifnot(identical(unname(hashes[paths[1:3]]), unname(pins)))
before <- file.info(paths)[, c("size", "mtime"), drop = FALSE]
index <- readRDS(index_path)
baseline <- readRDS(baseline_path)
previous <- readRDS(previous_path)
expected_baseline <- merge(index, baseline[, .(gy_id, usable_link)],
  by = "gy_id", all.x = TRUE)
expected_baseline[is.na(usable_link), usable_link := FALSE]
actual_baseline <- readRDS(file.path(out, "registration_screen", "baseline_roster.rds"))
stopifnot(fsetequal(expected_baseline, actual_baseline))
expected_previous <- merge(index,
  previous[, .(gy_id, status, entity_id, final_reason)], by = "gy_id", all.x = TRUE)
expected_previous[is.na(status),
  ':='(status = "not_in_previous", final_reason = "new_GY")]
actual_previous <- readRDS(file.path(out, "final", "firm_registry_links.rds"))
stopifnot(fsetequal(expected_previous, actual_previous))
profile <- readRDS(file.path(out, "source_profile.rds"))
stopifnot(profile$source_sha256 == current_seal$source_sha256,
  profile$source_sha256 == matching$source_sha256, nrow(index) == profile$firms,
  identical(before, file.info(paths)[, c("size", "mtime"), drop = FALSE]))
result <- list(passed = TRUE, historical_rosters_authenticated = TRUE,
  both_current_rosters_reconstructed_by_GY_text = TRUE,
  current_index_authenticated = TRUE, source_profile_bound = TRUE,
  firms = nrow(index), source_rows = profile$source_rows,
  source_sha256 = profile$source_sha256, input_md5 = hashes,
  code_md5 = tools::md5sum("scripts/R/verify_asif9813_card_GY_rosters.R"))
saveRDS(result, file.path(out, "rosters_independent_verified.rds"))
write_json(result, file.path(out, "rosters_independent_verified.json"),
  pretty = TRUE, auto_unbox = TRUE)
message("Historical inputs and both current GY-text roster mappings verified.")
