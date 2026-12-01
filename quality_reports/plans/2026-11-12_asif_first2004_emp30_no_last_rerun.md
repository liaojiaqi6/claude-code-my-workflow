# Plan: ASIF rerun with first year <= 2004, employment >= 30, and no last-year restriction

**Date:** 2026-11-12  
**Status:** COMPLETED — approved, executed, and verified on 2026-11-12

## Requested specification

Create a separate versioned ASIF I1 release that:

1. Retains `first observed year <= 2004`.
2. Removes `last observed year >= 2007` entirely.
3. Retains firm-years with employment at least 30.
4. Keeps the approved 2004 gross-output construction: main-business product
   sales minus beginning inventory plus ending inventory.
5. Keeps every other accepted accounting, continuity, outcome-construction,
   winsorization, treatment, fixed-effect, clustering, and inference rule.

This is the employment-threshold bridge between the accepted strict sample and
the completed first2004/emp8 sample. It will not overwrite either release.

## Execution

1. Rebuild and independently verify the panel from the authenticated current
   full-name ASIF preferred panel.
2. Publish the full sample flow, timing support, last-year distribution,
   outcome support, winsor bounds, and exact nesting relationships to both the
   strict and emp8 releases.
3. Rerun the complete 90-model I1 ASIF schedule.
4. Rerun the six COD-ladder event studies for output and sales.
5. Produce a comparison report covering strict, emp30/no-last, and emp8/no-last
   samples, with raw and Holm-adjusted pretrend conclusions stated separately.
6. Independently review all new R scripts, verify manifests and hashes, and
   visually inspect every primary figure.

## Scope controls

- Do not rerun or modify CESD, CARD, EXIT, October ASIF, or prior releases.
- Do not select specifications based on pretrend p-values.
- Re-estimate pooled 0.5/99.5 winsor bounds on this final sample and disclose
  that cross-sample changes therefore combine membership and transformation.
- The data-analysis skill's referenced `.Codex/rules/r-code-conventions.md`
  file is absent; follow the conventions in verified scripts 111–116 and note
  this missing reference in the session log.

## Quality gates

- Separate construction, verification, estimation, result-verification, COD
  event, and report scripts.
- No estimation before the panel gate passes.
- R-review approval before presenting results.
- Quality score at least 80/100.

## Completion

Published under `Data/derived/i1_latest_asif_20261110/first2004_emp30_nolast/`
and `output/i1_latest_20261110/asif_first2004_emp30_nolast/`.

- Final panel: 889,731 firm-years / 132,894 firms.
- Timing: 124,164 pre/post firms and 8,730 pre-only firms.
- Core schedule: 90 models / 754 coefficients / 234 tests.
- COD ladder: 6 models / 48 coefficients / 18 tests.
- Report: three-sample comparison, four PNG/PDF figure stems, 13 tables.
- All 181 sealed artifacts passed byte-level verification.
- CESD, CARD, EXIT, October ASIF, and prior releases were not modified.

