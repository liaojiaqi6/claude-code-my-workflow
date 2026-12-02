# R code review: continuous I1 five-year exit Cox

**Date:** 2026-11-26  
**Reviewer:** r-reviewer agent  
**Scope:** `scripts/R/final_gy_i1_continuous_cox.R`, its preflight handoff, and the sealed Efron solver it calls. No production regression was rerun for this review. The project R conventions were read from `.claude/rules/r-code-conventions.md` (no matching file under `.Codex/rules/`).

## Summary

Approved for this run. No open Critical or High findings; one Medium and two Low recommendations remain. Two earlier reproducibility findings were fixed before production (file encoding and manifest lineage), and the synthetic fixture's tolerance warnings were removed. Assessed code quality: **93/100**.

### Independent checks

- Reconciled the sealed binomial and finite Cox risk sets. Removing the four cities detected by the local monotonicity screen (4505, 5119, 5133, 6202) removes exactly 292 transitions and 17 exits. Every other binomial-support row remains. The finite Cox sample has 1,052,155 transitions, 244,612 firms, 297 cities, 38 divisions and 16,798 exits across 1,821 nonempty annual city risk sets. The same frozen row group feeds Cox, complementary log–log and linear probability models on that common support.
- Verified the annual counting-process interpretation. Each interval is `(origin_year, destination_year]`; all failures ending in the same city/year are tied. The city-stratified likelihood cancels city × year terms, while city × industry and industry × year effects remain. The event indicator is the five-year confirmed terminal-disappearance endpoint; the administrative confirmation date does not become the event time.
- Checked all 12 pre-fit Cox designs on the actual support without estimating outcomes. Their smallest information reciprocal condition number at zero was `5.21e-05`. In each design, 45 nuisance aliases were verified within risk sets to `1.58e-13` and no treatment column was discarded.
- Ran the 12,160-row synthetic validation for both scales and static/event-study designs. Agreement with individual-row `coxph(ties = "efron", cluster = city)` was within `2.63e-14` in coefficients, `2.92e-13` in city-clustered covariance entries, and `4.99e-10` in log partial likelihood, with no fixture warnings after the tolerance fix. First and second derivatives also passed the existing finite difference checks.
- Independently evaluated the Efron denominator formula for six real-data city/year risk sets at a fixed synthetic linear predictor, including the set with the most tied exits. This was a likelihood evaluation, not a fit. The likelihood matched exactly and absolute risk-set score imbalance was below `2.84e-14`.
- Checked the unscaling: with a treatment column divided by `s`, the original coefficient is `beta / s` and the original covariance is divided by `s %o% s`. Combining risk-set scores at the city level is appropriate here because assignment and stratum are both city-level.

## Open recommendations

### 1. Treat local monotonicity as a targeted check, not a global certificate

- **File:** `scripts/R/final_gy_i1_continuous_cox.R:140`.
- **Category:** Domain / numerical edge cases. **Severity:** Medium.
- **Current:** `stopifnot(!any(local_monotone_cells(cells)$monotone))` checks only the city-industry nuisance direction, followed by the signed solver's Hessian, gradient, step and coefficient-magnitude checks. This is sufficient for the documented comparison in this run if the solver passes. In a future dataset, a joint direction involving national industry-year effects or treatment might still produce a monotone likelihood.
- **Proposed fix:** Keep the documented finite-support analysis and convergence guards. For broader reuse, add a linear inequality feasibility diagnostic using the complete within-set design, requiring every failure to attain the set maximum and at least one non-failure contrast to be strictly negative. Flag a possible recession direction rather than automatically excluding additional rows. In the report describe the four exclusions as a robustness sample.

### 2. Seed side effects from sourced helpers

- **File:** `scripts/R/final_gy_i1_continuous_cox.R:6`.
- **Category:** Reproducibility. **Severity:** Low.
- **Current:** The Cox file sources the continuous estimator, which in turn sources the historical Cox entrypoint. Each sets a seed before the last top-level `set.seed(20261126)` takes precedence. Current production estimates are deterministic and the fixture is reproducible.
- **Proposed fix:** In a future refactor use function-only modules or evaluate the synthetic fixture in a preserved RNG context. Avoid editing frozen source to make this style change.

### 3. Prefer named run sections and a derived status count

- **File:** `scripts/R/final_gy_i1_continuous_cox.R:1`, `:150`, `:175`.
- **Category:** Structure / console. **Severity:** Low.
- **Current:** The header identifies title, author and I/O, but is followed by no numbered sections. Each Cox specification prints a progress line, and the completion line hardcodes 12 although the cardinality check uses the plan.
- **Proposed fix:** Use numbered setup, design, test and export sections. Report progress once per scale and use `nrow(tab$samples)` in the completion message.

## Checklist

| Category | Status |
|---|---|
| Structure and console | Pass with style recommendation |
| Reproducibility and provenance | Pass; manifests bind raw/log to the current preflight and log to raw |
| Functions and comments | Pass; nontrivial design and validation logic are documented |
| Domain and edge cases | Pass for current support; global recession diagnostic recommended for future use |
| Figures | Not applicable to this estimator script |
| RDS pattern | Pass; models, inference tables, risk sets, exact membership and validation are retained |
