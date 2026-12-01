# ============================================================
# I1 latest-data rerun: master entry point
# Author: Jiaqi Liao / project research workflow
# Purpose: Run approved data construction and diagnostics before estimation.
# Inputs: Accepted 2026-11-10 ASIF/CARD pair and verified project references.
# Outputs: Versioned Gate 2 data and aggregate diagnostics.
# ============================================================

set.seed(20261110)

if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}

source("scripts/R/91_i1_latest_gate2.R", encoding = "UTF-8")
source("scripts/R/92_i1_latest_gate2_verify.R", encoding = "UTF-8")

message("Gate 2 preparation finished. Regression scripts are intentionally not sourced.")
