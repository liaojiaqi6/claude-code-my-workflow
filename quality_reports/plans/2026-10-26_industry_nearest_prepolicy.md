# Nearest pre-policy industry imputation

Date: 2026-10-26. Scope: data-only, separately versioned ASIF/CESD samples.

## User-authorized rule

Impute only unresolved 2001–2002 observations from the nearest already-resolved
observation of the same supplied firm ID in 2001–2005. Do not change known early
assignments, any 2003–2009 assignment, original source fields, or the existing
dataset-specific mover-exclusion rules. No baseline freeze and no regressions.

Use harmonized GB2002 donor codes, not unvalidated raw numbers. Freeze the donor
pool before imputation. For an equal-distance tie, require agreement at two
digits; otherwise leave unresolved. Retain only the code detail supported by all
tied donors, recording every tied donor identity. Missing eligible donors remain
unresolved. Preserve candidate-set conflicts as diagnostics rather than silently
claiming the imputed code is a verified crosswalk conversion.

## Plan

1. Inspect the sealed conservative assignments and current sample-construction
   contracts. Keep that release and all historical outputs unchanged.
2. Implement and test a pure nearest-record imputation helper, including no donor,
   tied donors, no cascading, boundary years, valid donor hierarchy, and exact
   preservation outside unresolved 2001–2002 rows.
3. Rebuild ASIF/CESD from the same source population and audited geography using
   the imputed assignments. Recompute two-digit S/C/B/N and ASIF deflator joins;
   reapply the same mover rules, outcome definitions, and target joins.
4. Save new assignment, donor-ledger, panel, sample-flow and aggregate diagnostic
   files under a new private data version. Compare to the conservative release.
5. Independently verify nearest-donor selection, panel membership, unchanged
   later/known assignments, source preservation, and provenance. Run the R-reviewer
   required by the data-analysis skill and fix material findings before delivery.

## Interpretation and limits

This is explicitly assumption-based nearest-year imputation, not recovered
contemporaneous activity evidence. It assumes industry continuity over the donor
gap and can conceal an actual early switch. Observed later switches still trigger
the unchanged exclusions. Supplied CESD IDs are used without a new linkage claim.
The conservative release remains available for comparison. This task does not
rerun models, modify slides, or repeat the administrative-type restriction.

## Output destinations

- `Data/derived/industry_nearest_prepolicy_20261026/`
- `scripts/R/industry_nearest_prepolicy.R`
- `scripts/R/40_prepare_industry_nearest_prepolicy.R`
- `scripts/R/test_industry_nearest_prepolicy.R`
- `scripts/R/41_verify_industry_nearest_prepolicy.R`
- `quality_reports/industry_nearest_prepolicy_20261026.md`

## Execution status

Implementation and independent verification completed. The builder created the
separate version without replacing the conservative release. There were 37
passing synthetic checks and 1,292 passing independent assertions. All 3,888
protected substantive files matched their pre-run hashes. The initial preflight
stopped before data writes on Excel's live owner-lock; only that exact transient
lock was excluded from checksums and recorded in the manifest. The workbook
itself remained protected and untouched.

- ASIF: 976 of 998 early unresolved rows imputed; 22 equally near conflicting
  donor cases remain unresolved. Final sample: 841,435 rows / 120,910 firms.
- CESD: 19,471 of 25,472 early unresolved rows imputed; 6,001 have no eligible
  pre-policy donor. Final sample: 306,798 rows / 46,452 supplied firm IDs.
- Exhaustive original candidate-set conflicts: 119 ASIF and 21 CESD imputed rows;
  retained as assumption-based decisions with explicit flags, not verified fixes.
- ASIF retains 840,763 old rows, adds 672 and excludes six rows of one firm whose
  newly included early record reveals a city move. CESD retains all 277,932 old
  rows and adds 28,866 rows of 3,688 firms.

The first independent run's 1,152-assertion diagnostics are preserved under
`output/industry_nearest_prepolicy_20261026_pre_review/`; its report is retained
with the `_pre_review` suffix. Review identified verifier coverage gaps, not
incorrect produced data. The strengthened run adds direct policy timing and
ASIF regressor checks on all rows, binds candidate exhaustiveness to the original
evidence, and handles empty ledgers and source-code normalization. It passes
1,292 assertions on the identical data manifest. Producer code/data did not
change during this verification repair.

The required independent R-reviewer gate is complete: **95/100 — PASS**, with no
Critical, High or Medium findings. Closure tests accepted seven valid fixtures
and rejected all 82 deliberate corruptions. The helper also passed the reviewer's
exhaustive oracle over 16,807 five-year histories. One nonblocking optional-argument
hardening issue remains: fractional year arguments can pass the helper's integer
cast validation; the builder uses the exact approved integer defaults, so this
does not affect the saved release. Two-digit candidate-conflict diagnostics are
explicitly not a within-division detailed-code compatibility test.

Status: complete. No regressions or slides changed. Final report:
`quality_reports/industry_nearest_prepolicy_20261026.md`. Independent review:
`quality_reports/40_industry_nearest_prepolicy_r_review.md`.
