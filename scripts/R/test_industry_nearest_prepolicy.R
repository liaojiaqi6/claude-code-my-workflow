# Synthetic contracts for the nearest-prepolicy imputation helper.
# Author: project research workflow / Codex; 2026-10-26.
# Inputs: synthetic records only. Outputs: named test results; no files written here.

#' Exercise scope, donor, tie, preservation, and failure contracts.
#' @return Named list with pass status and the checks; stops at the first failure.
test_industry_nearest_prepolicy <- function() {
  checks <- list()
  check <- function(name, ok) {
    stopifnot(isTRUE(ok))
    checks[[length(checks) + 1L]] <<- data.table::data.table(test = name, passed = TRUE)
  }
  rejects <- function(expression) inherits(tryCatch({force(expression); NULL},
    error = function(e) e), "error")
  official <- data.table::data.table(level = c(rep(2L, 2L), rep(3L, 3L), rep(4L, 4L)),
    code = c(13L, 14L, 131L, 132L, 141L, 1311L, 1312L, 1321L, 1411L))
  fixture <- function(firm, year, code4) {
    x <- data.table::data.table(source_row = seq_along(firm), firm_id = firm, year = year,
      cic4_2002 = as.integer(code4), dataset = "ASIF")
    x[, `:=`(cic2_2002 = cic4_2002 %/% 100L, cic3_2002 = cic4_2002 %/% 10L,
      code4 = 9999L, industry_candidate_cic2 = "13;14",
      industry_candidate_set_exhaustive = TRUE,
      industry_mapping_status = ifelse(is.na(cic4_2002), "unresolved_test", "supported"),
      industry_resolution_level = ifelse(is.na(cic4_2002), "none", "four_digit"),
      industry_rule_id = "original_rule", industry_evidence_ref = "original_reference",
      industry_mapping_note = "original_note")]
    x
  }
  x <- fixture(c("a", "a", "a", "a", "a", "b", "b"),
    c(2001, 2002, 2003, 2005, 2006, 2002, 2006), c(NA, NA, 1311, 1411, NA, NA, 1311))
  original <- data.table::copy(x)
  out <- impute_nearest_prepolicy(x, official)
  check("input_not_mutated", identical(x, original))
  check("two_early_gaps_imputed", identical(out$assignments$cic4_2002[1:2], c(1311L, 1311L)))
  check("no_cascade", identical(out$decisions$gap[1:2], c(2L, 1L)))
  check("donor_original_row", all(out$donors$donor_source_row == 3L))
  check("late_missing_unchanged", is.na(out$assignments$cic2_2002[5L]))
  check("postpolicy_only_no_donor", is.na(out$assignments$cic2_2002[6L]))
  check("observed_switch_not_erased", out$assignments$cic4_2002[4L] == 1411L)
  check("raw_code_preserved", identical(x$code4, out$assignments$code4))
  check("snapshot_preserved", identical(x$cic4_2002,
    out$assignments$industry_conservative_cic4_2002))
  check("imputed_flag_exact", identical(out$assignments$industry_imputed,
    c(TRUE, TRUE, FALSE, FALSE, FALSE, FALSE, FALSE)))
  check("no_postpolicy_donors", all(out$donors$donor_year <= 2005L))
  check("rerun_rejected", rejects(impute_nearest_prepolicy(out$assignments, official)))
  check("recipient_scope_locked", rejects(impute_nearest_prepolicy(x, official, 2001:2003)))
  check("donor_scope_locked", rejects(impute_nearest_prepolicy(x, official,
    donor_years = 2001:2006)))

  tie <- fixture(rep("tie", 3L), 2001:2003, c(1311, NA, 1411))
  out <- impute_nearest_prepolicy(tie, official)
  check("two_digit_tie_unresolved", is.na(out$assignments$cic2_2002[2L]))
  check("tied_donors_retained", nrow(out$donors) == 2L)
  check("tie_reason", out$decisions$decision == "unresolved_equal_distance_industry_conflict")
  tie[3L, `:=`(cic2_2002 = 13L, cic3_2002 = 131L, cic4_2002 = 1312L)]
  out <- impute_nearest_prepolicy(tie, official)
  check("three_digit_consensus", out$assignments$cic3_2002[2L] == 131L)
  check("four_digit_disagreement_not_invented", is.na(out$assignments$cic4_2002[2L]))
  check("two_tied_years_recorded", out$decisions$donor_years == "2001;2003")
  tie[3L, `:=`(cic3_2002 = 132L, cic4_2002 = 1321L)]
  out <- impute_nearest_prepolicy(tie, official)
  check("two_digit_consensus", out$assignments$cic2_2002[2L] == 13L)
  check("three_digit_disagreement_not_invented", is.na(out$assignments$cic3_2002[2L]))
  tie[3L, `:=`(cic3_2002 = 131L, cic4_2002 = 1311L)]
  out <- impute_nearest_prepolicy(tie, official)
  check("four_digit_consensus", out$assignments$cic4_2002[2L] == 1311L)
  tie[3L, `:=`(cic3_2002 = NA_integer_, cic4_2002 = NA_integer_)]
  out <- impute_nearest_prepolicy(tie, official)
  check("coarse_tied_donor_limits_detail", is.na(out$assignments$cic3_2002[2L]))

  one <- fixture(c("f", "f"), c(2002, 2005), c(NA, 1311))
  one[1L, industry_candidate_cic2 := "14"]
  out <- impute_nearest_prepolicy(one, official)
  check("year_2005_included", out$decisions$gap == 3L)
  check("candidate_conflict_flagged", out$decisions$conflicts_exhaustive_candidates)
  check("user_rule_not_silently_crosswalk_restricted", out$assignments$cic2_2002[1L] == 13L)
  one[1L, industry_candidate_set_exhaustive := FALSE]
  out <- impute_nearest_prepolicy(one, official)
  check("partial_candidates_not_claimed_exhaustive", !out$decisions$conflicts_exhaustive_candidates)
  one[1L, industry_candidate_cic2 := ""]
  out <- impute_nearest_prepolicy(one, official)
  check("empty_candidate_set_not_conflict", is.na(out$decisions$outside_listed_candidates))
  check("no_matching_firm_no_donor", {
    no_match <- data.table::copy(one); no_match[2L, firm_id := "other"]
    is.na(impute_nearest_prepolicy(no_match, official)$assignments$cic2_2002[1L])
  })
  check("invalid_four_digit_donor_rejected", {
    bad <- data.table::copy(one); bad[2L, cic4_2002 := 1399L]
    rejects(impute_nearest_prepolicy(bad, official))
  })
  check("inconsistent_hierarchy_rejected", {
    bad <- data.table::copy(one); bad[2L, cic2_2002 := 14L]
    rejects(impute_nearest_prepolicy(bad, official))
  })
  check("duplicate_firm_year_rejected", {
    bad <- data.table::copy(one); bad[2L, year := 2002]
    rejects(impute_nearest_prepolicy(bad, official))
  })
  no_need <- fixture("known", 2001L, 1311L)
  out <- impute_nearest_prepolicy(no_need, official)
  check("no_recipients", nrow(out$decisions) == 0L && nrow(out$donors) == 0L)
  check("known_early_preserved", out$assignments$cic4_2002 == 1311L)
  missing <- fixture("unknown", 2002L, NA_integer_)
  out <- impute_nearest_prepolicy(missing, official)
  check("no_donors", nrow(out$donors) == 0L && is.na(out$assignments$cic2_2002))
  check("missing_reason", out$decisions$decision == "unresolved_no_prepolicy_donor")
  list(status = "PASS", checks = data.table::rbindlist(checks))
}

if (sys.nframe() == 0L) {
  library(data.table)
  set.seed(20261026)
  source("scripts/R/industry_nearest_prepolicy.R", encoding = "UTF-8")
  result <- test_industry_nearest_prepolicy()
  message("Nearest-prepolicy synthetic contracts: ", nrow(result$checks), " passed.")
}
