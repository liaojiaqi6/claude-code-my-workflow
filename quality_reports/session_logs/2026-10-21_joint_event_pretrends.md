# Pretrend tests: full joint target model

Date: 2026-10-21. Request: test pretrends following the six-term joint model.

## Design fixed before estimation

Ten event studies: I1/I3 x five outcomes. Each includes six target-by-industry
paths simultaneously (SO2 and COD for S, C and B), relative to N, with year-specific
interactions and 2005 omitted. Year indicators replace Post, rather than being
multiplied by Post. The primary null sets all 24 coefficients for 2001-2004 to zero.

Signed targets / 10, the observed-stayer universe, city-year/industry-year/
city-industry FE and city-clustered inference are unchanged. Exact actual source
rows equal the corresponding script-20 Full_six samples. No new trends, trimming,
assignment freeze, outcome selection or sample restrictions were introduced.

Four outcomes use 839,292 rows and 120,218 firms over 2001-2009; value added uses
661,343 rows and 120,217 firms over 2001-2007. Every model has 305 cities.
There are 48 estimated terms per longer-horizon model and 36 for value added,
456 total. Reference-year zeros are plotted separately and are not estimates.

## Primary tests

City-clustered Wald F(24,304) tests of all six pre-policy paths jointly:

| Outcome | I1 raw p | I1 Holm p | I3 raw p | I3 Holm p |
|---|---:|---:|---:|---:|
| Log employment | 0.00001343 | 0.0001138 | 0.0008070 | 0.004035 |
| Log real output | 0.018462 | 0.055386 | 0.001941 | 0.007764 |
| Log real sales | 0.021076 | 0.055386 | 0.021065 | 0.055386 |
| Real operating profit | 0.0002578 | 0.001799 | 0.0002570 | 0.001799 |
| Real value added | 0.000005891 | 0.00005891 | 0.00001265 | 0.0001138 |

All ten primary tests reject at nominal 5%; seven reject after Holm adjustment
across the ten primary tests. The adjusted exceptions are I1 output and both
sales definitions. These exceptions do not validate parallel trends.

The present specification cannot be described as having established clean
pretrends. Earlier static negative output/sales/profit associations remain
descriptive rather than validated policy effects. A rejected joint null does not
show which causal assumption/mechanism failed or establish that every individual
target/group path fails separately.

## Diagnostic families and magnitudes

The 90 saved tests contain 10 overall tests (24 restrictions), 20 target-level
tests (12 restrictions), and 60 target/group tests (4 restrictions). Holm adjusts
separately within the declared 10/20/60 families, not across all 90 together.
Plots show pointwise 95% city-clustered t intervals, not simultaneous bands.

Selected diagnostic examples, with the complete set retained in the report:

- I1 sales: COD in B has raw path p=0.005403, but Holm p=0.3026 across 60 path
  tests. Its largest absolute pre coefficient is +0.02119 in 2002, with pointwise
  95% interval [-0.00223, 0.04461], per 10 stored target units relative to 2005/N.
  The four-year joint test need not agree with a single year's interval.
- Value added: SO2 in C has raw path p=0.0001384 under I1 (Holm 0.008302),
  and p=0.003117 under I3 (Holm 0.1839). The 2002 estimates are -284.82
  [95% CI -504.33, -65.30] and -268.60 [-477.90, -59.30], respectively, in
  the dataset's real monetary units per 10 stored target units.
- Many individual path tests do not reject. The overall test uses their complete
  covariance and can detect combinations of pre-period deviations that separate
  low-dimensional tests do not. Non-rejection is not an equivalence/power result.

All lead/lag coefficients and pre-period magnitude summaries are saved. No model,
definition or target restriction was changed to seek more favorable p-values.

## Files and completed validation

- Entry point: `scripts/R/21_joint_event_pretrends.R`; reporting companion:
  `scripts/R/21_joint_event_report.R`. `--report-only` regenerates artifacts without
  estimating models or loading large fits.
- Guard script: `scripts/R/test_joint_event_guards.R`. All **68 guards passed**:
  exact static/event row equality, sample counts, complete pre-year paths, 2005
  omission, full rank, compact-summary agreement, test-family sizes, F p-values,
  Holm adjustments, references, outcome horizons, exact HTML counts and hashes.
- Output: `output/joint_event_pretrends/overview.html`, ten fitted models, exact
  sample membership, compact covariances/maps/summaries, coefficient/test/support/
  rank tables, five HTML/five TeX tables, and five PNG/PDF/RDS figures.
- All five PNGs were visually inspected: readable six-panel figures, reference
  markers, policy boundary, target scaling and pointwise-interval labels. All
  16 local report links resolve. TeX fragments are exported, not a compiled paper.
- All ten designs have full rank (48 or 36). Standardized design condition
  numbers range from 4.2100 to 4.7653. Numerical rank does not certify identification.
- Original source hashes and prior script-19/20 input-artifact hashes remain
  unchanged. No raw inputs or earlier regression results were overwritten.
- `git diff --check` passed with unrelated pre-existing line-ending warnings only.

The core completed once and saved all fits before the report companion existed;
the initial failure was confined to sourcing that unfinished reporting file.
A report-only run exposed a data.table logical-column lookup in the plot filter;
changing `data[!is_reference]` to `data[is_reference == FALSE]` fixed it. The final
report-only run completed. A parenthesis typo in the separate guard script was
corrected before its successful run. None changed the regressions. Remaining
runtime notices concern local startup locales/package build versions and the
expected LaTeX table-preamble dependencies.

## Independent review and interpretation boundaries

`quality_reports/21_joint_event_pretrends_r_review.md` reports zero open findings
after verifying the plotting fix, with a bounded implementation score of 100/100.
The reviewer independently reconstructed all 90 Wald tests from compact cached
covariances, checked all 456 coefficient intervals and all Holm adjustments,
and verified reference-year handling without refitting a model. This is a code/
numerical implementation assessment, not a parallel-trends or causal-validity score.

This pass tests the full joint specification only, not every restricted-industry
model. Full-period non-switcher selection, inherited survivor selection and the
deferred broader geography question remain. Further work should diagnose these
deviations rather than search restrictions until tests no longer reject.
