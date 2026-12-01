# Final-GY ASIF production and CESD pollution under I1

Proposed on 20 November 2026 before estimation.

## Samples and outcomes

- Authenticate the published `Data/ASIF_final.dta`. Select `analysis_preferred == 1`
  once per `firm_id_final` and year. Rebuild the 2001–2009 ASIF production sample
  from these identities. Use the existing 2005 geography and 2002 industry
  mappings, manufacturing scope, complete target and price assignments, and
  observed city and industry nonmover rule.
- Apply the latest completed ASIF production restrictions from November 12.
  Require a first assigned year no later than 2004, employment of at least 30,
  finite assets, sales and output, the established accounting checks, at least
  four years, and a complete original assigned span after cleaning. Allow an
  early last year. In 2004 construct nominal gross output as main-business
  product sales minus beginning inventory plus ending inventory. Recompute pooled
  0.5th and 99.5th percentile winsor bounds and use existing transformations and
  deflators. Keep the nine approved ASIF outcomes, including the capital and
  investment measures in the previous production run.
- Use the verified CESD stayer panel and its zero-to-missing variant. Keep the
  existing ten pollution outcomes covering emissions, intensity, generation,
  removal and facilities. Run the previous static zero-coding and PPML checks as
  supplementary results. Use CESD firm IDs for the CESD analysis.
- Save sample flows, outcome availability, year and I1 support, input and output
  hashes, and exact per-model estimation membership before publication.

## Estimation

- Use the 2005 I1 intensity definition and signed continuous city SO2 and COD
  targets per 10 percentage points. Keep the three fixed-effect sets (city by
  year, industry by year, and city by industry), city clustering, 2006 policy
  start, and 2005 event-study reference.
- Retain the existing I1 ladder order for both datasets. Start with broad
  comparisons, then drop other-only controls, then also drop both-high treated
  industries. Follow with the full six-term and restricted four-term joint
  models. Estimate static results for all ladder steps and event studies for
  both joint models. Retain the three COD-ladder event studies for ASIF output
  and sales from the latest production schedule.
- Reproduce 96 ASIF fits and 148 CESD fits from the prespecified schedules. Use
  outcome-specific support and the existing covariance-based pre-trend tests.
  Report raw and Holm-adjusted p-values with their family and denominator.
  Flag dropped coefficients and singular lead blocks explicitly if they arise.

## Delivery and verification

- Publish one HTML with separate ASIF and CESD sections, model and sample notes,
  compact `COD×C` labels, ladder coefficients, event-study plots and lead tests.
  Link coefficient, model-sample and diagnostic exports. Put supplementary
  outcomes and specifications in disclosures. Scope is I1 production and
  pollution behavior. Prior releases stay sealed.
- Verify the final-GY input hash, CESD panel pins, ASIF identity and sample
  construction, model and term counts, lead-test ranks, HTML links, plots and
  desktop/mobile rendering. Independently review new R code before delivery.

## Completion

Published `output/final_gy_i1_production_cesd_20261120/report/results.html`.
The cleaned final-GY panel has 910,764 firm-years and 135,532 firms. CESD has
277,932 firm-years and 42,764 firms in each panel variant. The fit-specific
samples are recorded in the report and the model-sample export.

Completed 96 ASIF and 148 CESD models with 1,858 coefficients and 366 tests.
The independent R review verified every fit's membership and recomputed all
366 tests. There were no stored fit warnings. The full and restricted OLS
models and their static and event-study versions use identical rows within
each outcome's main panel. The report includes 21 embedded plots, with PDF
exports, and passed HTML checks at 1440 px and 390 px. All three stage seals,
seven protected pins, and the 42 frozen source hashes verified.

The three entry points, in order, are `final_gy_i1_production_prepare.R`,
`final_gy_i1_production_cesd_estimate.R`, and
`final_gy_i1_production_cesd_report.R` under `scripts/R/`. They write a fresh
release from the repository root. On Windows, set a UTF-8 locale before
sourcing the preparation script so Stata field names retain their encoding.

## HTML simplification

Remove the requested ASIF source sentence and the per-outcome pre-trend and
COD ladder event-study disclosures. Retain the section-level omnibus tables,
static ladders, joint event-study figures, and downloads. Render from the
sealed estimation stage and check the revised HTML and analysis hashes.

Published at the existing HTML path. Edge checks at 1440 px and 390 px
confirmed all three removals, the section-level omnibus tables, and 30 file
links. The 19 joint event-study plots are byte-identical to the original
PNGs, and the analysis files retain their hashes. The original presentation
is preserved in `.report_before_simplification` under the release directory.
