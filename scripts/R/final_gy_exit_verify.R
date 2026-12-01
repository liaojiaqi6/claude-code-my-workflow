# Independently verify final-GY transition provenance and published inference.
# The certified delivery metadata provides a separate readback of row payloads.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(digest)
  library(jsonlite)
})
set.seed(20261119)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")

root <- "output/exit_final_GY_20261119"
gate_dir <- file.path(root, "gate")
result_dir <- file.path(root, "results")
gate <- readRDS(file.path(gate_dir, "manifest.rds"))
stopifnot(isTRUE(gate$passed),
  identical(gate$artifacts, tools::md5sum(names(gate$artifacts))),
  identical(gate$code_md5, tools::md5sum(names(gate$code_md5))),
  identical(gate$geography_md5, tools::md5sum(names(gate$geography_md5))))
t <- readRDS(file.path(gate_dir, "transitions.rds"))

if (identical(commandArgs(trailingOnly = TRUE), "--panel")) {
  cfg <- read_json("config/asif_card_gy_final.json")
  build <- read_json("output/asif_card_gy_final_20261118/ASIF_CARD_final_built.json")
  metadata <- file.path(cfg$staging, "asif_card_metadata.dta")
  stopifnot(identical(digest(metadata, "sha256", file = TRUE), build$metadata_sha256))
  fields <- c("source_record_id", "firm_id_final", "year", "analysis_preferred",
    "card_link_usable", "card_link_status", "card_entity_id", "card_reg_group_id",
    "card_status_raw", "card_approval_date", "card_estab_date", "card_newgcid")
  x <- as.data.table(zap_labels(read_dta(metadata, col_select = tidyselect::all_of(fields))))
  stopifnot(identical(as.integer(x$source_record_id), seq_len(nrow(x))))
  stata_epoch <- as.Date("1960-01-01")
  stopifnot(inherits(x$card_approval_date, "Date"), inherits(x$card_estab_date, "Date"))
  j <- t$origin_record_id
  equal <- function(a, b) isTRUE(all.equal(a, b, check.attributes = FALSE))
  stopifnot(equal(t$firm_id, x$firm_id_final[j]), equal(t$origin_year, x$year[j]),
    all(x$analysis_preferred[j] == 1L), equal(t$usable, x$card_link_usable[j]),
    equal(trimws(t$link_status), trimws(x$card_link_status[j])),
    equal(t$entity, x$card_entity_id[j]), equal(t$card_group, x$card_reg_group_id[j]),
    equal(trimws(t$status_raw), trimws(x$card_status_raw[j])),
    equal(trimws(t$supplier_id), trimws(x$card_newgcid[j])),
    equal(t$approval, as.numeric(x$card_approval_date[j] - stata_epoch)),
    equal(t$establishment, as.numeric(x$card_estab_date[j] - stata_epoch)))
  own <- tapply(x$year, as.integer(x$firm_id_final), max)
  matched <- x$card_link_usable == 1L
  shared <- tapply(x$year[matched], as.integer(x$card_reg_group_id[matched]), max)
  own_by_id <- setNames(as.integer(own), dimnames(own)[[1L]])
  shared_by_group <- setNames(as.integer(shared), dimnames(shared)[[1L]])
  expected_own <- unname(own_by_id[as.character(t$firm_id)])
  expected_shared <- unname(shared_by_group[as.character(t$card_group)])
  stopifnot(equal(t$firm_last_year, expected_own),
    equal(t$group_last_year, expected_shared))
  cohorts <- unique(x$firm_id_final[x$analysis_preferred == 1L & x$year %in% 2001:2005])
  stopifnot(all(t$firm_id %in% cohorts))
  windows <- list(admin = c("注销", "吊销"), cancel = "注销", revoke = "吊销")
  status <- normalize_registry_status(x$card_status_raw[j])
  year <- as.integer(format(x$card_approval_date[j], "%Y"))
  observed <- matched[j] & !is.na(status) &
    !status %in% c("暂无", "未公开", "暂未公开", "未知")
  invalid <- !is.na(x$card_approval_date[j]) & !is.na(x$card_estab_date[j]) &
    x$card_approval_date[j] < x$card_estab_date[j]
  terminal <- t$origin_year == expected_own &
    (is.na(expected_shared) | t$origin_year == expected_shared)
  stopifnot(identical(t$asif_disappearance, as.integer(terminal)))
  for (prefix in names(windows)) for (w in 1:5) {
    qualifying <- status %in% windows[[prefix]]
    event <- as.integer(terminal & qualifying & year > t$origin_year &
      year <= t$origin_year + w)
    event[!observed | invalid | (qualifying & is.na(year))] <- NA_integer_
    stopifnot(identical(event, t[[paste0(prefix, "_exit_w", w)]]))
  }
  proof <- list(passed = TRUE, metadata_sha256 = build$metadata_sha256,
    incumbent_firms = length(cohorts), transitions = nrow(t),
    own_last_rows = sum(t$origin_year == expected_own),
    shared_group_vetoes = sum(t$origin_year == expected_own & !terminal),
    later_own_presence_after_preferred = sum(t$origin_year == t$preferred_last_year &
      t$preferred_last_year < t$firm_last_year),
    unknown_unmatched = sum(!matched[j]),
    unknown_status_matched = sum(matched[j] & !observed),
    unknown_invalid_chronology = sum(observed & invalid),
    unknown_admin_undated = sum(observed & !invalid & is.na(year) &
      status %in% windows$admin))
  stopifnot(sum(unlist(proof[startsWith(names(proof), "unknown_")])) ==
    sum(is.na(t$admin_exit_w5)))
  write_json(proof, file.path(root, "independent_panel_verification.json"),
    auto_unbox = TRUE, pretty = TRUE)
  print(proof)
} else {
  manifest <- readRDS(file.path(result_dir, "manifest.rds"))
  proof <- read_json(file.path(root, "independent_panel_verification.json"))
  stopifnot(isTRUE(proof$passed), isTRUE(manifest$passed),
    identical(unname(manifest$artifacts), unname(tools::md5sum(
      file.path(result_dir, names(manifest$artifacts))))),
    identical(manifest$gate_md5, tools::md5sum(file.path(gate_dir, "manifest.rds"))),
    identical(manifest$code_md5, tools::md5sum(names(manifest$code_md5))))
  tab <- function(name) readRDS(file.path(result_dir, "tables", paste0(name, ".rds")))
  samples <- tab("samples")
  tests <- tab("tests")
  coefs <- tab("coefficients")
  membership <- readRDS(file.path(result_dir, "estimation_row_membership.rds"))
  for (end in names(membership)) {
    ids <- membership[[end]]
    summary <- samples[outcome == end]
    stopifnot(!anyNA(t[[end]][ids]), !anyDuplicated(ids),
      nrow(summary) == 4L, all(summary$nobs == length(ids)),
      all(summary$events == sum(t[[end]][ids])),
      all(summary$firms == uniqueN(t$firm_id[ids])))
  }
  city_df <- samples$cities[match(coefs$model_id, samples$model_id)] - 1L
  shift <- qt(0.975, city_df) * coefs$std_error
  stopifnot(isTRUE(all.equal(coefs$conf_low, coefs$estimate - shift)),
    isTRUE(all.equal(coefs$conf_high, coefs$estimate + shift)))
  lead <- merge(tests[test == "pre_all", .(model_id, p_value, p_holm)],
    samples[, .(model_id, definition, outcome, nobs, firms, cities, events)], by = "model_id")
  write_json(list(panel = proof, headline = lead,
    static = coefs[dynamic == FALSE, .(definition, outcome, path, estimate,
      conf_low, conf_high, p_value, p_holm)]),
    file.path(root, "results_summary.json"), digits = 16, auto_unbox = TRUE, pretty = TRUE)
  message("Verified ", nrow(samples), " models and ", length(manifest$artifacts),
    " sealed result artifacts.")
  print(lead[outcome %chin% c("admin_exit_w5", "asif_disappearance")])
}
