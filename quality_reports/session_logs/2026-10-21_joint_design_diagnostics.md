# Joint-target design foundation

Date: 2026-10-21

**Subsequent correction (same day):** The findings below record the original
diagnostic run. The 29 flagged county assignments have since been verified and
repaired: 15 to Liuzhou and 14 to Laibin. The refreshed eligible sample has
1,046,999 firm-years and zero province conflicts. See
`quality_reports/geography_liuzhou_correction.md` and the follow-up session log.
The original diagnostic outputs are preserved under
`output/geography_correction/20261021T180012/joint_design_before/`.

## Requested scope and work completed

Established joint city-target support, a 30-industry definition crosswalk, and
a primary-source literature replication register. No firm-outcome regressions,
event studies, target-driven pretrend selection, or changes to raw data/legacy
analysis were performed.

Implementation: `scripts/R/17_joint_design_diagnostics.R`.
Generated deliverables: `output/joint_design/overview.html`, 30 CSV tables,
`diagnostics.rds`, session information, and three PNG/PDF/RDS figures.
Documentation: literature memo, source ledger and replication-input register
under `quality_reports/`; eight verified bibliographic records added centrally
(six articles plus two distinct working-paper versions).

Run from the repository root with Rscript and the standalone diagnostic script.
The existing master pipeline is intentionally not invoked because it runs
unrequested outcome models and has a different hardcoded root.

## Findings

- Raw panel: 1,051,068 firm-years. Missing target pairs: 4,069 observations in
  23 panel cities. Another 29 observations have province/city conflicts.
  Diagnostic eligibility: 1,046,970 observations, 147,830 unique firms, 305 cities.
- Raw target file: 330 city records, 25 with missing pairs; two missing-target
  cities do not appear in the panel. No finite city-target pair is silently
  assigned to the low group.
- National-median cells (SO2 first): HH 94, HL 58, LH 57, LL 96. Provincial-median
  cells: HH 67, HL 67, LH 62, LL 109. Quartile-extreme cells: 26, 17, 15, 34,
  respectively. The latter retain only 92 cities.
- Raw city correlation: 0.2953; within-province correlation: 0.1639. Signed-target
  baseline, floors, winsorization and fixed trims remain distinct variants.
- I1 groups: S=4, C=4, B=3, N=19 industries. I3: S=3, C=3, B=4, N=20.
  Industries 17, 27, 28 and 32 change group. The two stored quartile definitions
  match type-2 recomputation exactly; industry weighting is equal, not firm-weighted.
- All four groups have pre/post observations in 292 I1 cities and 298 I3 cities;
  all four appear every year in 273 and 276 cities, respectively.
- All 12 tested I1/I3 × target-transform six-term designs are full rank after
  city-year, industry-year and city-industry FE. Standardized condition numbers
  range 1.599–2.056. These checks do not cover firm FE or prove causality.
- I1 raw-target treatment leverage: Zhangzhou 18.86%, Chengdu 11.78%, Huizhou
  7.32%; combined 37.96%. This warrants source verification, not automatic deletion.
- Raw-panel industry switching affects 27,489 firms. Pre-policy assignment and
  treatment of entrants must be specified before causal estimation.

## Unresolved inputs, not repaired by assumption

1. The inherited `4522 -> 4213` remapping links some Guangxi observations to
   Hubei. A county-level historical concordance is needed; do not replace this
   with a blanket alternative city code. Current diagnostics quarantine these
   records, and do not claim all other city mappings have been verified.
2. Original city target documents, units, negative-target interpretation and
   original statistical provenance of the 2005 industry file remain unverified.
3. The legacy regulatory list lacks a document citation. Separate 2007 policy
   mention fields are partial mappings, not a pre-policy binary classification.
4. Literature reproductions need original inputs and conventions. In particular,
   the 2005 industry data do not reproduce 2003–2005 averages, constructed
   absolute reduction amounts do not equal city target rates, and working-paper
   equations must not be labelled as final published specifications.
5. Huang et al. (2023) is direct prior work on simultaneous SO2/COD regulation;
   its exact final equations remain to be obtained. It was initially misattributed
   to a citing webpage's host article in a progress update; the register corrects it.

## Verification performed

- Standalone pipeline completed successfully, including a clean `--vanilla` run.
- Asserts cover city/industry uniqueness, no duplicate firm-year records, policy
  timing, target merge equality, missingness handling, exposure arithmetic,
  stored/recomputed classifications and accounting identities.
- Separate validation reconciled all untrimmed regime/industry sample totals,
  leverage sums and unchanged input MD5 hashes.
- A synthetic expanded-observation check reproduced the weighted-cell
  fixed-effect treatment Gram matrix to tolerance 1e-8.
- Weighted means of residualized treatment columns within every absorbed FE
  group are below 1e-6 (observed errors below 6e-10).
- All three generated raster figures were visually inspected; PDF companions
  and reusable plot objects were produced. No paper or slide TeX changed.
- Central bibliography has no duplicate entry keys; `git diff --check` passed
  for the bibliography. No commit was made.
- R 4.5.2 emits startup locale warnings from the inherited environment and
  package-build warnings for packages built under 4.5.3. These are nonfatal;
  UTF-8 is set for data labels and session details are saved.

## Review status

The data-analysis skill required an independent R review. The first reviewer
failed due to model capacity; the replacement completed the review at **92/100**,
with no Critical/High issues and two Medium issues. Both were fixed: stale
raw-universe summary fields were removed from serialized transformed scenarios,
and the quartile-tie figure caption was corrected. The pipeline was rerun and
the fixes checked. No outstanding findings remain; the score is the independent
pre-fix score, not a new post-fix rating. See
`quality_reports/17_joint_design_diagnostics_r_review.md`.

The reviewer independently reconstructed all 12 FE designs and the observed-data
cell/expanded-observation Gram calculations. This provides a separate check
beyond the main agent's synthetic fixture. Source provenance remains unresolved
and is not certified by the implementation score.

## Recommended next stage

Validate the flagged target/geography records, obtain original literature inputs,
and freeze pre-policy industry/location assignment. Then reproduce the selected
SO2 baseline and its published COD-interaction control on a common sample before
moving to restricted and joint industry comparisons. Do not use the current
descriptive support results to declare a specification causally clean.
