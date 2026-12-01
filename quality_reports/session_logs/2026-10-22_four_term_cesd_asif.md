# Four-term restricted comparison: CESD and ASIF

Date: 2026-10-22. Request: estimate the four-term model as a restricted comparison
for both datasets.

## Specification and unchanged design

Retain SO2 x S, SO2 x B, COD x C and COD x B, each interacted with Post. Impose
SO2 x C = COD x S = 0 while keeping all S/C/B/N groups. This is not the earlier
no-B specification. Signed continuous city targets /10, policy in 2006, event
reference 2005, city-year/industry-year/city-industry fixed effects, city clustering
and original small-sample corrections are unchanged. No new trimming or trends.

CESD uses script26's pollutant-specific zero-to-missing sample and original outcome
estimators (four PPML, eight OLS outcomes). ASIF uses the script19 stayer panel and
script20/21 static/event benchmarks, five OLS outcomes. Both I1 intensity and I3
total-emissions definitions are retained. Datasets are not a common-firm panel.

34 static fits (24 CESD, 10 ASIF) and 14 restricted event studies (4 CESD, 10 ASIF)
were estimated. Existing six-term fits were reused read-only. Every new fit matches
its benchmark's actual ordered estimation rows, not merely its observation count.
Event restrictions set both cross-target paths to zero in every non-reference year,
which is stronger than the static average-effect restriction.

## Sample sizes

Same under I1/I3, after estimator exclusions:

| Dataset/outcome | Firm-years | Firms | Cities | Years |
|---|---:|---:|---:|---|
| CESD COD emissions | 231,502 | 40,036 | 304 | 2001–2009 |
| CESD SO2 emissions | 244,521 | 40,749 | 305 | 2001–2009 |
| ASIF employment/output/sales/profit | 839,292 | 120,218 | 305 | 2001–2009 |
| ASIF value added | 661,343 | 120,217 | 305 | 2001–2007 |

CESD does not drop an otherwise valid reading because the opposite pollutant is
missing. Secondary outcome samples are documented individually in the report.

## Static results and restriction tests

- CESD primary emissions: none of 16 four-term slopes has raw p<.05; none survives
  Holm. Among 80 secondary slopes, 10 have raw p<.05 and three survive Holm:
  I1 SO2 x B on log COD (-.028863, Holm p=.008897), I1 SO2 x B on log SO2
  intensity (-.017783, p=.026348), and I3 SO2 x B on log SO2 intensity (-.016673,
  p=.047109). Secondary log results are not primary PPML emission-level effects.
- ASIF: three of 40 slopes have raw p<.05; one survives Holm: I3 COD x C on real
  profit, coefficient -831.895, SE 233.781, raw p=.0004327, Holm p=.0173069.
  Units are the dataset's real monetary units per 10 stored target units.
- Joint static cross-zero tests reject in 1/24 CESD and 4/10 ASIF cases at raw 5%;
  none rejects after the respective Holm corrections. The four ASIF raw rejections
  concern output and sales under both definitions. Non-rejection does not establish
  zero cross-effects or equivalence to the unrestricted model.

## Event studies and identification cautions

Restricted joint tests cover 16 pre-policy coefficients (four retained paths x four
pre-reference years). Also report full six-term 24-lead tests and the same retained
16-lead tests within the unrestricted model; these are different hypotheses.

| CESD restricted pretrends | Raw p | Holm p |
|---|---:|---:|
| I1 COD | .394467 | .788935 |
| I3 COD | .555283 | .788935 |
| I1 SO2 | .000005456 | .000020832 |
| I3 SO2 | .000005208 | .000020832 |

ASIF restricted pretrends reject in 8/10 outcome-definition cases at raw 5%, and
2/10 after Holm (employment under both definitions). The I3 profit pretrend test
has raw p=.066179; this non-rejection does not validate a causal profit effect.

Using unrestricted event covariances, the stronger all-year cross-zero restrictions
reject in 3/4 CESD cases (2/4 after Holm) and 8/10 ASIF cases (7/10 after Holm).
Consequently, the constrained event studies cannot be used to claim cleaner
identification simply because some lead-test p-values increase. No model selection
was performed using these results. The stated Holm families are within-run
exploratory families, not corrections for every historical specification search.

CESD zero-as-missing selection can remove genuine abatement zeros and select on
post-policy behavior. Industry N is neither-high, not unregulated. No causal claim
is established by these restricted comparisons.

## Artifacts and verification

- Entry: `scripts/R/27_four_term_comparison.R`; estimation/report companions;
  verification: `scripts/R/test_four_term_comparison_guards.R`.
- Output: `output/four_term_comparison/overview.html`, dataset bundles and completion
  manifests, 48 compact model records, exact estimation rows, 136 retained-slope
  comparisons, 340 static and 1,080 dynamic coefficients, covariance-based tests,
  17 HTML/TeX table pairs, nine figures in PNG/PDF/RDS.
- Both final engines, sequential report regeneration and final verification exited
  0. All 644 guards passed. Guards independently check row membership, original
  benchmark coefficients/covariances, Wald calculations, Holm families, missingness,
  horizons, convergence/rank, provenance and report linkage. No model warnings.
- All nine figures visually inspected and readable; regenerated representative
  CESD static chart rechecked after final report run. TeX tables are fragments,
  not a compiled standalone paper. HTML and PNG are the inspected presentation.
- Independent bounded static review: 96/100, zero open findings. This is a
  judgment-based review score, not independent reproduction of runtime results.
  Reviewer-requested provenance/warning/completion/report-link safeguards were
  implemented before final runs. Review history is retained in its report.
- Raw data, previous model outputs and unrelated working-tree changes preserved.
  No commit, branch change, target-provenance audit or deferred geography expansion.
