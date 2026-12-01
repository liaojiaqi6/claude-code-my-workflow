# Plan: ASIF rerun with first year ≤ 2004 and employment ≥ 8

**Date:** 2026-11-12  
**Status:** COMPLETED — approved and verified on 2026-11-12

## Requested changes

Interpret the requested employment rule as dropping firm-years with employment
below 8, so retained observations satisfy `employment >= 8`.

Relative to the accepted strict-2004 ASIF release:

1. Retain `first observed year <= 2004`.
2. Remove the requirement `last observed year >= 2007` entirely.
3. Replace `employment >= 30` with `employment >= 8`.
4. Keep the approved 2004 gross-output construction:
   main-business product sales minus beginning inventory plus ending inventory.
5. Keep all other approved restrictions unless explicitly changed below.

## Phase 1: build a new versioned analysis panel

Use the authenticated current full-name ASIF preferred panel and create a new
release without overwriting the 821,206-row strict release.

Apply the rules in this order:

1. Current assigned nonmover firm-years with known I1 industry and targets.
2. Firm first observed no later than 2004; impose no last-year requirement.
3. Finite total assets, employment, sales, and completed gross output.
4. Employment at least 8.
5. Current assets do not exceed total assets when observed.
6. Fixed and net fixed assets do not exceed total assets when observed.
7. Accumulated depreciation minus current depreciation is nonnegative when
   both are observed.
8. At least four retained observations and no gaps between the firm's original
   first and last observed years.
9. Pooled 0.5/99.5 winsorization on the final revised sample, followed by the
   existing real-outcome and investment constructions.

The continuity rule is retained exactly as before. Consequently, a firm with a
year below eight employees inside its observed history can fail the no-gap rule;
this will be reported explicitly.

## Phase 2: diagnostics before estimation

Publish and verify:

- Full sample flow with rows, firms, cities and industries at every rule.
- Year, I1 group and target support.
- Distribution of last observed year, including pre-only and pre/post firms.
- Counts removed by the new employment threshold and by the final no-gap rule.
- Outcome missingness, pooled winsor bounds and investment support.
- Exact record-ID relationship to the existing strict sample; the existing
  821,206 strict record IDs should be contained in the revised panel.
- All event-year × I1 cells and target variation required by the models.

No regression begins unless these gates pass.

## Phase 3: regression rerun

Rerun the full current ASIF I1 suite on the revised panel:

1. Full six-term and restricted four-term static and event-study models for all
   nine existing production, employment, profit, value-added, capital and
   investment outcomes.
2. Static SO2 and COD industry ladders in the established order.
3. The six primary COD-ladder event models for log real output and log real
   sales: broad `C+B vs S+N`, remove-other `C+B vs N`, and exclusive `C vs N`.

Retain the existing estimator, 10-percentage-point target scaling, 2005 event
reference, city clustering, small-sample correction, and fixed effects:
city×year, industry×year and city×industry.

Report raw joint lead tests for 2001–2004, early leads for 2001–2003, and 2004
separately. Holm adjustments will be reported for predeclared families but will
not be used to select a sample or specification.

## Phase 4: comparison and report

Create one versioned HTML report containing:

- Revised sample flow and summary statistics.
- Current strict versus revised-sample estimates and pretrend tests.
- Full-six, restricted-four and COD-ladder event figures.
- Explicit distinction between the overall unbalanced incumbent cohort and
  any continuing-firm estimand.
- A warning that firms observed only before treatment contribute to pre-policy
  estimation but not post-policy production effects.

Do not compare with the October ASIF estimates. Do not rerun CESD, CARD or EXIT
in this stage. Preserve all existing reports and releases.

## Quality gates

- Separate scripts for gate, independent verification, estimation, result
  verification and reporting.
- Authenticated inputs, hard sample/count contracts after a dry gate, exact
  model keys, retained estimation-row IDs and transactional publication.
- Independent R review before every estimation/reporting script is run.
- PNG and PDF figures using the project theme, followed by visual inspection.
- Quality score at least 80/100 before presentation.

## Completion status

Completed under `Data/derived/i1_latest_asif_20261110/first2004_emp8/` and
`output/i1_latest_20261110/asif_first2004_emp8/`. The final panel contains
1,028,741 firm-years / 155,565 firms. The 90-model core schedule, six COD event
models, independent verification, four figure stems, HTML report, manifests,
and session/quality documentation are complete. CESD, CARD, EXIT, October ASIF,
and all accepted prior releases were not modified.

