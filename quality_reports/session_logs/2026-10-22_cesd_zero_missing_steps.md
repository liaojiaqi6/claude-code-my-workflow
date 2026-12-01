# CESD pollutant-specific zero-to-missing rerun

Date: 2026-10-22. Request: mark zero COD and SO2 emissions missing and rerun steps 1–3.

## Implemented policy

Returned to the original prepared CESD base of 318,926 firm-years, 48,048 firms,
305 cities, 2001–2009. Existing industry/location-stayer and observed pre/post
requirements remain. Set zero COD and SO2 emitted quantities missing independently
in a new analysis copy; do not delete a row because the other pollutant is missing.
No additional outcome-specific pre/post-support restriction. Raw data and previous
outputs remain unchanged, verified by source hashes.

COD: 86,722 zeros recoded, 593 previously missing, 231,611 positive readings.
SO2: 73,836 zeros recoded, 501 previously missing, 244,589 positive readings.
There are 59,992 valid-COD/missing-SO2 rows and 72,970 valid-SO2/missing-COD rows.
Emission tonnes, logs and intensities recomputed. Generation, removed/generated
shares validated against the original records, and facilities unchanged; their
genuine zero outcomes remain valid. Existing negative-value treatment is unchanged.

## Fixed design and execution

- Entry: `scripts/R/26_cesd_zero_missing_steps.R`; separate estimation/report
  companions; `scripts/R/test_cesd_zero_missing_guards.R` for verification.
- Output: `output/cesd_zero_missing_steps/overview.html`, new panel/results RDS,
  exact estimation-row membership, compact saved model records, 28 HTML and 28
  TeX tables, and four figures in PNG/PDF/RDS.
- Same 13-specification manifest, 12 outcomes and I1/I3 2005 definitions as script25.
  Continuous signed targets /10, no trimming; city-year, industry-year and
  city-industry fixed effects; city clustering and the original SSC. No firm FE
  or province trends added. Four PPML outcomes and eight OLS outcomes.
- 312 static models and four joint emission event studies; 2005 reference, 2006
  policy. Full six-term model retains both cross-target paths. The no-B four-term
  model is not a full-sample model imposing zero cross-target effects.

## Actual full-joint emission samples (same under I1 and I3)

| Outcome | Firm-years | Firms | Cities | Firms with usable pre and post readings |
|---|---:|---:|---:|---:|
| COD | 231,502 | 40,036 | 304 | 34,450 |
| SO2 | 244,521 | 40,749 | 305 | 36,313 |

These are after 109 COD / 68 SO2 fixed-effect exclusions. They are not a common
cross-pollutant sample and are not the previous 153,580-row joint restriction.

## Results

- Step 1 own-pollutant broad benchmarks: COD I1 −3.615% (p=.54495), I3 −6.810%
  (p=.16850); SO2 I1 −.462% (p=.59937), I3 −.106% (p=.88747). All percentages
  are PPML conditional-mean differentials per 10 stored target units.
- Step 2 S+N with both targets: COD target × S on COD emissions is +29.496%
  (I1, raw p=.002718) and +45.577% (I3, raw p=.001710). These exploratory
  associations are not, by themselves, causal spillover estimates.
- Step 3 full six-term model: one of 24 primary coefficients has raw p<.05:
  I1 SO2 target × B on COD emissions −4.686%, raw p=.016566, Holm p=.397577.
  None of the 24 primary slopes survives Holm; none of the separate 120 secondary
  slopes survives its Holm family. Cross-exposure joint-zero tests do not reject
  (raw p=.14024/.46146/.40618/.66403 for I1 COD/I1 SO2/I3 COD/I3 SO2), but this
  does not establish zero cross-effects or justify imposing them automatically.

| Joint 24-lead pretrend test | Raw p | Holm p (four tests) |
|---|---:|---:|
| I1 COD | .100801844 | .201603688 |
| I1 SO2 | 6.93046e-9 | 2.77218e-8 |
| I3 COD | .274222246 | .274222246 |
| I3 SO2 | 1.45112e-7 | 4.35335e-7 |

COD non-rejection is not proof of parallel trends; SO2 rejects under both definitions,
including after multiplicity adjustment. Zero-to-missing recoding selects on reported
pollution, including post-policy behavior, and may remove genuine abatement zeros.
It does not solve identification. PPML on positive readings is not a structural
zero-truncated model. The earlier industry-label caveat (391 rows) remains disclosed;
no deferred geography work or target-provenance audit was reopened.

## Verification and release

All 316 fits complete, full rank; no model warnings. All 3,322 guards pass, including
source/code/panel hashes, exact rows, independent inference and report links. The
20 unchanged-outcome full-joint fits reproduce the original CESD samples, coefficients
and covariance within 1e-7. All four rendered PNGs visually checked. Independent
bounded static review scored 96/100 with one deferred low-severity header comment;
see `quality_reports/26_cesd_zero_missing_r_review.md` for scope and runtime addendum.

The only verification repair was to ignore descriptive source-label attributes when
checking numeric intensity reconstruction; all numeric values and missing masks
already matched. No estimator or data change was needed. No commits or unrelated
project-file edits were made.
