# R code review: Final-GY continuous I1 design and fixed-effect estimation

**Date:** 2026-11-26  
**Reviewer:** r-reviewer agent  
**Scope:** `scripts/R/final_gy_i1_continuous_design.R` and `scripts/R/final_gy_i1_continuous_estimate.R`. The separate Cox solver and HTML rendering are outside this review.

## Summary

- Critical: 0. High: 0. Medium: 2. Low: 2.
- Approved. Code, independent preflight checks, and both published fixed-effect stages pass. The review score is 95/100.

## Verification evidence

- Both scripts parse as UTF-8. Project conventions are available at `.claude/rules/r-code-conventions.md`; the referenced `.Codex/rules/` path is absent in this checkout.
- Independent arithmetic reproduces all 12 combinations of intensity scale, specification, and static/event timing. The four main terms use signed SO₂/COD target pairs and either levels per 100 tonnes per RMB 100 million or base-2 logs. The six-term interaction adds the product of median-centered exposures for each target; the restricted model drops the two direct cross slopes. Static timing starts in 2006; event timing omits 2005. All 305 city target pairs in each input panel reconcile exactly to `Data/Target_11FYP.dta`, with the signed division by 10 applied once.
- The frozen lookup has 39 divisions. The common SO₂ intensity contrast is approximately 3.482 to 51.458 tonnes per RMB 100 million, and the common COD contrast is about 2.363 to 29.120. At the other pollutant’s median, all four endpoints are inside both the raw and logged two-dimensional industry convex hulls of each of the 72 preflight candidate groups. These are fitted comparisons between physical intensities, with no quartile-group assignment.
- I independently reconstructed all 72 exact frozen row-ID lists by sequential fixed-effect pruning of individual observations, separately from the production code’s simultaneous cell-based screening. Firm/city/year/industry keys, outcome finiteness, cell counts and sums, exit status indicators, and sample SHA-256 digests also reconcile. This covers the exclusion of CESD division 44 throughout the main sample, the medical-equipment sensitivity (exact CESD source-row link and pre/post presence rule), exit confirmations and shared endpoints, and the finite Cox comparison membership. Five-year administrative binomial support has 1,052,447 rows. Removing locally separating cities 4505, 5119, 5133, and 6202 removes 292 rows with 17 exits, leaving 1,052,155 matched rows.
- All 464 absorbed design checks pass; the minimum scaled reciprocal condition numbers are 0.000166 (raw) and 0.00762 (log). Leverage remains concentrated. In the raw ASIF output design, paper (22) accounts for 44.9% and electricity/heat (44) for 37.6% of the four policy columns’ leverage; with logs the largest division is ferrous metals (31), at 18.0%. The raw main CESD COD design has 41.3% in paper and 36.8% in ferrous metals. These percentages measure weighted design geometry, independent of the outcome coefficient. City 3506 alone accounts for 20.4% of raw ASIF output, 22.8% of raw CESD COD, and 19.2% of raw exit policy-design leverage. Report the diagnostics and interpret the headline estimates accordingly.
- Weighted cell means and frequencies preserve the summed OLS, grouped-binomial cloglog, and Poisson quasi-score and its city-cluster sums. The microdata count re-enters the `fixest` small-sample correction as `(N - 1)/(N - K)`. OLS within R² adds within-cell SSE to the fitted and FE-only residual sums. Exit LPM coefficients and covariance are rescaled to percentage-point units. Publication writes into a one-shot staging directory, checks the artifacts before rename, and checks them again after rename, with rollback on readback failure.
- I independently verified both fitted-stage manifests, all 508 fixed-effect fits, all 9,264 coefficient inference rows, and all 2,478 Wald tests. The 254 matched raw/log specifications have exactly identical sample SHA-256 hashes and row counts. Wald tests reproduce using a direct covariance solve and exact term block reconstruction (maximum absolute p-value discrepancy: `6.54e-13` raw, `8.55e-15` log); the reported Holm corrections are exact. No saved test has a rank or support failure. The six packaged synthetic comparisons with literal microdata achieve maximum coefficient discrepancy `2.02e-7`, covariance discrepancy `1.03e-7`, and within-R² discrepancy `6.11e-15`.

## Issues

### 1. Record and enforce cross-stage runtime compatibility

- **File:** `scripts/R/final_gy_i1_continuous_estimate.R:393` (stage signature and downstream checks)
- **Category:** Reproducibility. **Severity:** Medium.
- **Current:** The signature records R, `fixest` and `data.table` versions, but later stages explicitly compare only source/data hashes. Other runtime dependencies and the resolved platform/locale are omitted.
- **Proposed fix:** Pin the relevant package versions and R runtime in a named object, record it in the signature, and verify equality against the preflight and raw receipts before consuming them. Record the resolved locale on Windows for the Chinese lookup. This hardens independent reruns; it does not invalidate stages produced in the same pinned local runtime.

### 2. Retain a clear status when a lead block is not estimable

- **Files:** `scripts/R/final_gy_i1_continuous_design.R:261`; `scripts/R/final_gy_i1_continuous_estimate.R:364`.
- **Category:** Inference/edge cases. **Severity:** Medium.
- **Current:** `continuous_tests()` stores `NA` if a covariance block lacks rank or clusters. The estimator checks every coefficient p-value but does not explicitly classify failed lead blocks before sealing. A suppressed package covariance adjustment can also make apparently valid rank depend on a numerical fix.
- **Proposed fix:** Retain a `test_status` or surface the rank and denominator diagnostics where `p_value` is missing; assert finite p-values for the predeclared primary omnibus and target blocks or visibly mark those paths as untestable. Keep raw coefficient uncertainty and support visible. Independently recompute reported blocks from the original covariance matrix.

### 3. One seed contract and a brief recipe for private inputs

- **File:** `scripts/R/final_gy_i1_continuous_estimate.R:13`.
- **Category:** Reproducibility/structure. **Severity:** Low.
- **Current:** Sourcing the inherited Cox file runs its seed and thread settings; the new driver then sets its own seed/thread budget. The explicit final seed makes the fixture deterministic. As intended, sealed input panels are not in a bare code checkout.
- **Proposed fix:** Document the required private artifact receipts and local command sequence. When touching shared legacy code in a separate approved task, provide pure functions so loading them leaves the RNG and runtime settings to the caller. There is no reason to mutate that sealed legacy code for this run.

### 4. Small structure and line-length polish

- **Files:** `scripts/R/final_gy_i1_continuous_design.R:1` and `scripts/R/final_gy_i1_continuous_estimate.R:1`, `:341`, `:395`.
- **Category:** Structure/functions/polish. **Severity:** Low.
- **Current:** Headers describe title, author, inputs and outputs, and nontrivial functions have documentation. The numbered section dividers expected by the conventions are absent, and two non-mathematical source lines run over 100 characters.
- **Proposed fix:** Add numbered setup/design/estimation/export boundaries and break wide integrity and signature expressions across lines during a future functional edit. Existing bounded `message()` progress has informational content and neither script uses `cat()` or `print()` for status.

## Checklist

| Category | Result |
| --- | --- |
| Structure and header | Pass with low-severity notes |
| Console output | Pass |
| Reproducibility | Pass for pinned local run; hardening suggested |
| Function design | Pass |
| Domain correctness | Pass on design, cohort support, and estimator formulas |
| Figures | Out of scope |
| RDS pattern | Pass; private memberships and fitted covariance stay in run artifacts |
| Comments | Pass |
| Error handling | Pass with lead-test status recommendation |
| Polish | Pass with low-severity notes |
