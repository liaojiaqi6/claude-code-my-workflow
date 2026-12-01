# Bind an explicitly reviewed activity proposal snapshot to the candidate build.
# Usage: Rscript --vanilla scripts/R/industry_activity_approve.R --proposal-md5=...
# The caller must first review the exact snapshot; supplying a hash is an
# explicit approval action, not an automatic semantic test of product meaning.
# Author: project research workflow / Codex; 2026-10-24.
# Inputs: explicitly reviewed private proposal RDS and its requested MD5.
# Outputs: separate approved RDS with source and executed-code hash bindings.
# 0. Setup ---------------------------------------------------------------------
library(data.table)
set.seed(20261024)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
args <- commandArgs(trailingOnly = TRUE)
approved_hash <- sub("^--proposal-md5=", "", args[grepl("^--proposal-md5=", args)])
stopifnot(length(approved_hash) == 1L, grepl("^[a-f0-9]{32}$", approved_hash))
source_path <- "Data/derived/industry_harmonization_work/asif_activity_proposed_decisions.rds"
out_path <- "Data/derived/industry_harmonization_work/asif_activity_approved_decisions.rds"
approval_script <- "scripts/R/industry_activity_approve.R"
approval_code_hash <- tools::md5sum(approval_script)
proposal_hash <- tools::md5sum(source_path)
asif_hash <- tools::md5sum("Data/ASIF0109.dta")
stopifnot(!file.exists(out_path), !anyNA(c(approval_code_hash, proposal_hash, asif_hash)),
  unname(proposal_hash) == approved_hash)
d <- as.data.table(readRDS(source_path))
# Independent definition review supports titanium castings at two digits and
# dedicated sports accessories. Hold genuinely ambiguous primary descriptions.
d[, `:=`(proposed_cic2_original = proposed_cic2,
  proposed_cic4_original = proposed_cic4, unresolved_reason_original = unresolved_reason)]
main_reject <- (!is.na(d$proposed_cic2)) &
  ((d$source_code == 3387 & d$evidence_text == "钼制品触媒片") |
   (d$source_code == 2423 & d$evidence_text == "羽毛、球拍"))
d[, main_review_hold := main_reject]
d[which(main_reject), `:=`(proposed_cic2 = NA_integer_, proposed_cic4 = NA_integer_,
  unresolved_reason = "main_review_primary_activity_ambiguous")]
adopt <- d[!is.na(proposed_cic2)]
stopifnot(!anyDuplicated(d$source_row), nrow(adopt) > 0L,
  all(adopt$evidence_year == adopt$year), all(adopt$year %in% 2001:2002),
  all(adopt$secondary_evidence_available), all(adopt$annual_primary_corroborated),
  !any(adopt$any_secondary_source_conflict), !any(adopt$competing_secondary_evidence),
  !any(adopt$unclassified_secondary_evidence),
  all(adopt$evidence_file == "Data/ASIF0109.dta"),
  !anyNA(adopt$evidence_text), all(nzchar(trimws(adopt$evidence_text))),
  !anyNA(adopt$rule_id), all(nzchar(trimws(adopt$rule_id))))
d[, review_status := fifelse(is.na(proposed_cic2), "not_adopted",
  "approved_main_activity_review")]
stopifnot(identical(proposal_hash, tools::md5sum(source_path)),
  identical(approval_code_hash, tools::md5sum(approval_script)),
  identical(asif_hash, tools::md5sum("Data/ASIF0109.dta")))
attr(d, "proposal_input_md5") <- proposal_hash
attr(d, "asif_source_md5") <- asif_hash
attr(d, "approval_script_md5") <- approval_code_hash
attr(d, "approval_note") <- paste("Main reviewed unique product descriptions against",
  "the validated branches; first reported major product interpreted as principal activity.",
  "No value-added ranking independently verified. Secondary conflicts block approval.")
saveRDS(d, out_path)
message("Explicitly approved activity rows: ", nrow(adopt))
