# Plan: prefecture land-listing response audit

**Date:** 2026-11-21

## Objective

Audit `D:/PhDPaper/Data/land.dta` and determine whether it can identify how
prefecture governments adjusted land-listing behavior in response to assigned
11th Five-Year Plan SO2/COD targets and local economic pressure.

## Tasks

1. Record file metadata and inspect the Stata schema without changing the source.
2. Identify time, province/prefecture/county, land area, price, intended use,
   supply method, buyer, and listing/transaction-status fields.
3. Audit time coverage, geographic coverage, missingness, duplicates, units,
   impossible values, and extreme concentration.
4. Determine whether observations represent listings, completed transactions,
   or a mixture; identify the relevant government decision date.
5. Test whether geography can be matched to the validated 2005 prefecture codes
   and SO2/COD target panel without creating an unreviewed crosswalk.
6. Aggregate defensible city-year outcomes and run descriptive diagnostics only
   if the data pass the schema/geography gates.
7. Develop ranked research questions, hypotheses, estimators, threats, and data
   requirements for land-supply behavior.
8. Run independent R-code review and address Critical/High implementation issues.

## Verification

- Preserve `D:/PhDPaper/Data/land.dta` byte-for-byte.
- Save scripts in `scripts/R/` and computed objects/tables/figures in `output/`.
- Save all computed R objects as RDS.
- Verify row counts and key audit tables independently.
- Do not label completed-sale outcomes as listing behavior.
- Do not estimate causal target effects until time, geography, and pretrend gates
  are explicitly passed.

## Completion status

- [x] Source partitions located and audited without modification.
- [x] Schema, encoding, keys, missingness, time coverage, and values reviewed.
- [x] Exact-code target-panel merge and annual coverage diagnosed.
- [x] Provisional city-year descriptive panels saved as RDS; not certified for
  production estimation.
- [x] Independent mechanical and provenance verification completed (16/16 checks
  pass), with geography, encoding, malformed-row, and unit gates left open.
- [x] Research questions and estimator boundaries documented.
- [ ] Causal 11th-FYP land estimate: not authorized because the listing and
  pre-policy coverage gates fail and price/area units remain unvalidated.

