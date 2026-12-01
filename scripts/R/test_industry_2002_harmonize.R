# Focused deterministic contracts; no data, files, or model state changed.
library(data.table)
set.seed(20261024)
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
ref <- load_industry_reference()
checks <- 0L

#' Check a scalar condition and count it for the console-only summary.
#' @param condition Logical assertion.
#' @return NULL or an error.
check <- function(condition) {
  stopifnot(isTRUE(condition))
  checks <<- checks + 1L
  invisible(NULL)
}

#' Return whether an expression rejects invalid input.
#' @param expression Unevaluated expression.
#' @return Scalar logical.
rejects <- function(expression) inherits(tryCatch({
  force(expression)
  NULL
}, error = function(e) e), "error")

check(identical(normalize_industry_code(c("1331", "13.5", "bad", NA, "0")),
  c(1331L, NA_integer_, NA_integer_, NA_integer_, NA_integer_)))
old <- function(a, b, c) resolve_industry_tuple(a, b, c, "old", ref)
new <- function(a, b, c) resolve_industry_tuple(a, b, c, "new", ref)
unknown <- function(a, b, c) resolve_industry_tuple(a, b, c, "unknown", ref)
check(old(40L, 401L, 4011L)$cic4_2002 == 3911L)
check(old(41L, 411L, 4111L)$cic4_2002 == 4011L)
check(old(19L, 192L, 1923L)$cic4_2002 == 1922L)
check(old(31L, 313L, 3134L)$cic4_2002 == 3124L)
check(old(35L, 351L, 3515L)$cic4_2002 == 3512L)
check(old(35L, 357L, 3572L)$cic4_2002 == 3592L)
check(old(40L, 404L, 4043L)$cic4_2002 == 3933L)
check(old(41L, 414L, 4143L)$cic2_2002 == 40L)
check(is.na(old(41L, 414L, 4143L)$cic4_2002))
check(is.na(old(26L, 267L, 2673L)$cic2_2002))
check(old(26L, 267L, 2673L)$industry_candidate_cic2 == "20;26")
check(is.na(old(33L, 338L, 3387L)$cic2_2002))
check(old(40L, 404L, 4041L)$cic2_2002 == 39L)
check(is.na(old(40L, 404L, 4041L)$cic4_2002))
check(old(43L, 439L, 4392L)$cic2_2002 == 42L)
check(is.na(old(43L, 439L, 4392L)$cic4_2002))
check(old(37L, 378L, 3783L)$cic2_2002 == 83L)
check(old(17L, 171L, 1711L)$cic2_2002 == 5L)
check(is.na(old(34L, 342L, 3420L)$cic2_2002))
check(is.na(old(35L, 356L, 3563L)$cic2_2002))
check(is.na(old(62L, 629L, 6290L)$cic2_2002))
check(new(40L, 401L, 4011L)$cic4_2002 == 4011L)
check(is.na(unknown(40L, 401L, 4011L)$cic2_2002))
check(unknown(40L, 401L, 4011L)$industry_candidate_cic2 == "39;40")
check(unknown(13L, 133L, 1331L)$cic2_2002 == 13L)
check(is.na(unknown(13L, 133L, 1331L)$cic4_2002))
check(unknown(13L, 132L, 1321L)$cic4_2002 == 1331L)
check(new(13L, NA_integer_, NA_integer_)$cic2_2002 == 13L)
check(is.na(new(99L, NA_integer_, NA_integer_)$cic2_2002))
check(is.na(new(13L, 133L, 9999L)$cic2_2002))
check(is.na(new(32L, 311L, 3111L)$cic2_2002))
check(is.na(unknown(6L, NA_integer_, NA_integer_)$cic2_2002))

p <- data.table(source_row = 1:3, firm_id = c("f", "f", "g"), year = c(2001L, 2003L, 2002L),
  cic2_code = c(40L, 40L, 26L), cic3_code = c(401L, 401L, 267L),
  cic4_code = c(4011L, 4011L, 2673L))
before <- copy(p)
a <- harmonize_industry_rows(p, "ASIF", ref)
check(identical(p, before))

label_case <- data.table(source_row = 1L, firm_id = "label", year = 2002L,
  cic2_code = 32L, cic3_code = 321L, cic4_code = 3210L,
  cic2_name = ref$official[level == 2 & code == 31, name])
label_decision <- harmonize_industry_rows(label_case, "CESD", ref)
check(is.na(label_decision$cic2_2002))
check(label_decision$industry_mapping_status == "unresolved_source_label_conflict")
check(label_decision$industry_source_label_conflict)
check(identical(a$cic2_2002, c(39L, 40L, NA_integer_)))
check(identical(a$source_row, p$source_row))
check(a[firm_id == "f", uniqueN(cic2_2002)] == 2L) # Genuine N-to-N move still counts.
d <- data.table(source_row = 3L, firm_id = "g", year = 2002L, source_code = 2673L,
  proposed_cic2 = 20L, proposed_cic4 = 2039L, evidence_text = "软木塞",
  rule_id = "synthetic_cork", evidence_file = "synthetic_same_year_product1")
d[, `:=`(review_status = "approved_main_activity_review", evidence_year = year,
  secondary_evidence_available = TRUE, annual_primary_corroborated = TRUE,
  any_secondary_source_conflict = FALSE, competing_secondary_evidence = FALSE,
  unclassified_secondary_evidence = FALSE)]
resolved <- apply_industry_activity(a, d, ref)
check(resolved$cic2_2002[3] == 20L)
check(is.na(a$cic2_2002[3]))
d_bad <- copy(d)
d_bad[, proposed_cic2 := 33L]
check(rejects(apply_industry_activity(a, d_bad, ref)))
d_missing <- copy(d)
d_missing[, evidence_text := NA_character_]
check(rejects(apply_industry_activity(a, d_missing, ref)))
d_unapproved <- copy(d)
d_unapproved[, review_status := "PROPOSED"]
check(rejects(apply_industry_activity(a, d_unapproved, ref)))
d_conflict <- copy(d)
d_conflict[, competing_secondary_evidence := TRUE]
check(rejects(apply_industry_activity(a, d_conflict, ref)))
check(is.na(old(75L, NA_integer_, NA_integer_)$cic2_2002))
check(is.na(unknown(75L, NA_integer_, NA_integer_)$cic2_2002))
d_bad <- copy(d)
d_bad[, year := 2003L]
check(rejects(apply_industry_activity(a, d_bad, ref)))
check(rejects(attach_industry_assignments(p, a[-1])))
check(rejects(attach_industry_assignments(p, rbind(a, a[1]))))
attached <- attach_industry_assignments(p, resolved)
check(identical(attached$cic2_code, p$cic2_code))
check(identical(p, before))
check(nrow(harmonize_industry_rows(p[0], "ASIF", ref)) == 0L)
check(rejects(attach_industry_assignments(rbind(p, p[1]), resolved)))
missing_key <- copy(p)
missing_key[1, source_row := NA_integer_]
check(rejects(harmonize_industry_rows(missing_key, "ASIF", ref)))
blank_key <- copy(p)
blank_key[1, firm_id := " "]
check(rejects(harmonize_industry_rows(blank_key, "ASIF", ref)))

# Existing dataset-specific treatment of unknown rows, not a new mover rule.
fixture <- data.table(firm_id = c("a", "a", "b", "b", "c", "c"),
  cic2 = c(13L, NA, 39L, 40L, NA, NA), city = 1101L)
asif_joined <- fixture[!is.na(cic2)]
check(asif_joined[firm_id == "a", uniqueN(cic2)] == 1L)
cesd_flags <- fixture[, .(invalid = any(is.na(cic2)),
  resolved_move = uniqueN(cic2[!is.na(cic2)]) > 1L), by = firm_id]
check(cesd_flags[firm_id == "a", invalid & !resolved_move])
check(cesd_flags[firm_id == "b", !invalid & resolved_move])
check(cesd_flags[firm_id == "c", invalid & !resolved_move])
cat("Industry harmonization synthetic checks passed:", checks, "\n")
