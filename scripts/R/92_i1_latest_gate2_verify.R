# ============================================================
# I1 latest-data rerun: Gate 2 read-only verifier
# Author: Jiaqi Liao / project research workflow
# Purpose: Verify the sealed Gate 2 release without mutating it.
# Inputs: Versioned Gate 2 panels, manifest and diagnostics.
# Outputs: Console pass/fail only.
# ============================================================

if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}

library(data.table)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")

data_root <- "Data/derived/i1_latest_asif_20261110"
audit_root <- "output/i1_latest_20261110/gate2"
stopifnot(dir.exists(data_root), dir.exists(audit_root))

manifest <- readRDS(file.path(data_root, "manifest.rds"))
preferred <- as.data.table(readRDS(file.path(data_root, "asif_preferred_panel.rds")))
replication <- as.data.table(readRDS(file.path(data_root, "asif_replication_panel.rds")))
exit_statuses <- as.data.table(readRDS(file.path(data_root, "card_exit_statuses.rds")))
exit_risk <- as.data.table(readRDS(file.path(data_root, "exit_risk_panel.rds")))
exit_estimation_rows <- readRDS(file.path(data_root, "exit_estimation_rows.rds"))
preferred_flow <- readRDS(file.path(audit_root, "preferred_sample_flow.rds"))
replication_flow <- readRDS(file.path(audit_root, "replication_sample_flow.rds"))
target_support <- readRDS(file.path(audit_root, "target_support.rds"))

stopifnot(
  identical(
    manifest$status,
    "gate2_data_and_diagnostics_complete; no_regressions_run"
  ),
  identical(manifest$regression_status, "Not run; Gate 2 review required"),
  identical(manifest$target_scale$divisor, 10),
  !anyDuplicated(preferred[, .(firm_id, year)]),
  !anyDuplicated(replication[, .(firm_id, year)]),
  !anyDuplicated(exit_risk[, .(firm_id, year)]),
  nrow(preferred) == preferred_flow[stage ==
    "Retain unbalanced observed firms; no pre/post survival screen", rows],
  nrow(replication) == replication_flow[stage ==
    "Confirmed observed city/industry nonmovers", rows],
  preferred[year == 2004L, sum(is.finite(gross_output))] == 0L,
  preferred[year != 2004L, sum(is.finite(gross_output))] > 0L,
  "real_gross_investment_netbook" %in% names(preferred),
  !"real_gross_investment_accounting" %in% names(preferred),
  all(is.na(exit_statuses[usable_link != 1L, administrative_exit])),
  all(is.na(exit_statuses[usable_link != 1L, cancelled_exit])),
  all(is.na(exit_statuses[usable_link != 1L, revoked_exit])),
  all(is.na(exit_statuses[
    invalid_registry_chronology | status_normalized %chin%
      c("暂无", "未公开", "暂未公开", "未知"),
    administrative_exit
  ])),
  all(exit_statuses[administrative_exit == TRUE,
    status_normalized %chin% c("注销", "吊销")]),
  all(exit_statuses[exact_cancelled == TRUE, status_normalized == "注销"]),
  all(exit_statuses[exact_revoked == TRUE, status_normalized == "吊销"]),
  all(exit_risk[usable_link != 1L,
    rowSums(!is.na(.SD)) == 0L,
    .SDcols = patterns("^(admin|cancel|revoke)_exit_w")]),
  identical(
    names(exit_estimation_rows),
    c(
      "asif_disappearance",
      paste0("admin_exit_w", 1:5),
      paste0("cancel_exit_w", 1:5),
      paste0("revoke_exit_w", 1:5)
    )
  ),
  all(vapply(names(exit_estimation_rows), function(outcome) {
    identical(
      exit_estimation_rows[[outcome]],
      exit_risk[is.finite(get(outcome)), transition_id]
    )
  }, logical(1)))
)

target_city <- unique(preferred[, .(
  city,
  SO2Target_raw,
  CODTarget_raw,
  SO2Target_10pp,
  CODTarget_10pp
)])
stopifnot(
  nrow(target_city) == 305L,
  target_city[, uniqueN(SO2Target_raw), by = city][, max(V1)] == 1L,
  target_city[, uniqueN(CODTarget_raw), by = city][, max(V1)] == 1L
)
expected_target_support <- rbindlist(list(
  summarize_policy_target(target_city$SO2Target_raw, "SO2Target_raw"),
  summarize_policy_target(target_city$CODTarget_raw, "CODTarget_raw"),
  summarize_policy_target(target_city$SO2Target_10pp, "SO2Target_10pp"),
  summarize_policy_target(target_city$CODTarget_10pp, "CODTarget_10pp")
))
stopifnot(isTRUE(all.equal(target_support, expected_target_support)))

panel_paths <- file.path(data_root, names(manifest$panels_md5))
current_panel_md5 <- tools::md5sum(panel_paths)
names(current_panel_md5) <- basename(panel_paths)
current_code_md5 <- tools::md5sum(names(manifest$code_md5))
stopifnot(
  identical(current_panel_md5, manifest$panels_md5),
  identical(current_code_md5, manifest$code_md5),
  identical(
    manifest$small_inputs_md5,
    tools::md5sum(names(manifest$small_inputs_md5))
  )
)

message("Gate 2 verification passed. No regression was run.")
