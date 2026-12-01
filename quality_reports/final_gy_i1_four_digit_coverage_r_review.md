# R Code Review: final_gy_i1_four_digit_coverage.R
**Date:** 2026-11-24  
**Reviewer:** r-reviewer agent

## Summary
- **Decision:** APPROVED
- **Total issues:** 3
- **Critical:** 0
- **High:** 0
- **Medium:** 2
- **Low:** 1

The sealed aggregate audit is numerically valid. Artifact/code/input hashes pass; all
3,150 saved boundary records reproduce exactly from the annual counts; all 2,219,010
cohort-origin firm-years reconcile; and the stated CESD 2006 and ASIF 2008 findings
reproduce. No regression was fitted during this review.

## Issues

### Issue 1: Fitted-stage discontinuity screens are not exported
- **File:** `scripts/R/final_gy_i1_four_digit_coverage.R:277`
- **Category:** Domain
- **Severity:** Medium
- **Current:**
  ```r
  boundary <- rbindlist(lapply(c("source_rows", "consistent_source_rows", "prepared_rows"),
    function(stage) boundary_screen(yearly, stage)))
  ```
- **Proposed fix:** Include the applicable fitted series in a separate fitted-stage
  boundary table, with explicit dataset applicability, or document that they are a
  supplemental calculation.
- **Rationale:** Fitted counts are saved, but the published screen covers only raw,
  hierarchy-consistent, and prepared rows. Independent supplementation found no fitted
  class with at least 30 observations in 2005 falling by half in 2006; only three
  one-row classes disappear after 2005.

### Issue 2: The known 4411 benchmark is not a fail-closed invariant
- **File:** `scripts/R/final_gy_i1_four_digit_coverage.R:307`
- **Category:** Errors
- **Severity:** Medium
- **Current:** The general annual table contains code 4411, but the script does not
  assert its known sequence.
- **Proposed fix:** Add an exact post-construction assertion for CESD code 4411:
  ```r
  expected_4411 <- c(1130L, 1180L, 1221L, 87L, 63L, 73L, 69L, 56L)
  stopifnot(identical(
    yearly[dataset == "CESD" & code == 4411L, source_rows],
    expected_4411
  ))
  ```
- **Rationale:** The independent readback passed, including 1,221 in 2005, 87 in 2006,
  69 in 2009, and 56 in 2010. Encoding the benchmark would make future drift fail closed.

### Issue 3: Final status uses `print()`
- **File:** `scripts/R/final_gy_i1_four_digit_coverage.R:327`
- **Category:** Console
- **Severity:** Low
- **Current:**
  ```r
  print(boundary[(persistent_drop | disappears_after_2005) & stage == "source_rows", ...])
  ```
- **Proposed fix:** Save the headline subset as a named table and emit one concise
  `message()` with its row count.
- **Rationale:** Project conventions reserve `print()` for debugging and prefer sparse,
  section-level messages.

## Verified Findings

- CESD persistent 2006 source breaks: exactly **3681, 4411, and 4420**.
- ASIF persistent 2006 source breaks: **none**.
- CESD 4411 source counts, 2003–2010: **1130, 1180, 1221, 87, 63, 73, 69, 56**.
- ASIF classes present in 2007 and absent in 2008: **47**; **36** had at least 30
  source rows in 2007.
- The same 47 gaps are present in the original 2008 annual ASIF file.
- For those 47 classes, the 2007 cohort totals 11,188 firms: 9,846 absent in 2008,
  1,198 moved divisions, and 144 changed class within division.
- Supplemental fitted screen: no material 2006 half-drop; three tiny fitted classes
  disappear after 2005 (CESD COD 3673; CESD SO2 3683 and 4129).

## Checklist Summary
| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | No | 1 |
| Reproducibility | Yes | 0 |
| Functions | Yes | 0 |
| Domain Correctness | Yes | 1 nonblocking scope item |
| Figures | N/A | 0 |
| RDS Pattern | Yes | 0 |
| Comments | Yes | 0 |
| Error Handling | Yes | 1 hardening item |
| Polish | Yes | 0 |
