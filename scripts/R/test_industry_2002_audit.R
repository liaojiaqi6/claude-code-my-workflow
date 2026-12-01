# Isolated tests for industry-audit helpers; no firm data or pipeline execution.
# Author: project research workflow / Codex; date: 2026-10-24.
# Inputs: parsed helper definitions from diagnostic 36 and synthetic observations.
# Outputs: aggregate test result RDS; all audit exports are intercepted in memory.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
set.seed(20261024)
source_path <- "scripts/R/36_audit_industry_2002.R"
source_hash <- tools::md5sum(source_path)
environment <- new.env(parent = globalenv())
expressions <- parse(source_path)
for (expression in expressions) {
  if (is.call(expression) && identical(expression[[1L]], as.name("<-")) &&
      is.call(expression[[3L]]) && identical(expression[[3L]][[1L]], as.name("function"))) {
    eval(expression, envir = environment)
  }
}
environment$pollution <- data.table(cic2 = c(13L, 14L, 26L, 32L),
  cic2_name = c("Food", "Manufactured food", "Chemicals", "Steel"),
  I1 = c("C", "C", "B", "S"), I3 = c("C", "C", "B", "B"))
environment$old_vintage_last_year <- 2002L
captured <- new.env(parent = emptyenv())
environment$export_audit <- function(name, value) {
  captured[[name]] <- copy(value)
  invisible(NULL)
}

# 1. Missing codes and unknown groups ------------------------------------------
stopifnot(identical(environment$differ_observed(c(NA, 13, 14), c(13, NA, 13)),
  c(FALSE, FALSE, TRUE)))
stopifnot(identical(environment$classify_existing(c(13, 99, NA), "I1"),
  c("C", "Unmatched", "Unmatched")))

# 2. Boundary-only, later changes, and missing history are distinct -------------
synthetic <- data.table(firm_id = rep(c("A", "B", "C"), c(3, 3, 2)),
  year = c(2001L, 2003L, 2004L, 2002L, 2003L, 2004L, 2001L, 2002L),
  analysis_code = c(26L, 32L, 32L, 13L, 13L, 14L, NA_integer_, 13L))
before <- copy(synthetic)
environment$audit_transitions(synthetic, label = "synthetic")
profile <- captured$synthetic_firm_switch_profile
stopifnot(sum(profile$firms) == 3L,
  profile[cross_boundary_interval_only_change == TRUE, sum(firms)] == 1L,
  profile[strict_boundary_only_change == TRUE, sum(firms)] == 0L,
  profile[industry_missing == TRUE & has_observed_change == FALSE, sum(firms)] == 1L,
  sum(captured$synthetic_transitions$changed_pairs) == 2L,
  sum(captured$synthetic_changed_code_pairs$pairs) == 2L,
  identical(synthetic, before))
strict <- data.table(firm_id = c("D", "D"), year = c(2002L, 2003L),
  analysis_code = c(26L, 32L))
environment$audit_transitions(strict, label = "strict")
stopifnot(captured$strict_firm_switch_profile$strict_boundary_only_change,
  captured$strict_firm_switch_profile$cross_boundary_interval_only_change,
  uniqueN(c(13L, NA_integer_)) > 1L,
  uniqueN(c(13L, NA_integer_), na.rm = TRUE) == 1L)

# 3. Exact-name flags do not turn unknown names into errors ----------------------
named <- data.table(firm_id = c("A", "B", "C"), year = rep(2001L, 3),
  analysis_code = c(26L, 13L, 14L), cic2_name = c("Steel", " Food ", "Unknown"))
named_before <- copy(named)
environment$audit_label_agreement(named, "named")
agreement <- captured$named_exact_name_agreement
stopifnot(agreement$rows == 3L, agreement$matched_name_rows == 2L,
  agreement$different_code_rows == 1L, agreement$different_code_firms == 1L,
  identical(named, named_before))

# 4. Save only the test status and source identity ------------------------------
stopifnot(identical(source_hash, tools::md5sum(source_path)))
output_dir <- file.path("output", "industry_2002_audit", "tests")
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(list(status = "passed", source_hash = source_hash,
  covered = c("missing_pairs", "unknown_not_N", "gap_boundary", "later_change",
    "missing_history", "exact_label_only", "no_mutation"), session = sessionInfo()),
  file.path(output_dir, "synthetic_tests.rds"))
message("Industry-audit synthetic tests passed; no firm data were accessed.")
