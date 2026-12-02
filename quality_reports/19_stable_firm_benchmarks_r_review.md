# R Code Review: 19_stable_firm_benchmarks.R

**Date:** 2026-10-21  
**Reviewer:** Independent r-reviewer, direct review without other agents  
**Score:** 96/100 — passes the project's 80-point commit and 90-point PR gates for the scoped initial benchmark implementation. This is a code/output review score, not a causal-identification assessment.

## Summary

- **Unresolved issues:** 2, both minor and nonblocking.
- **Critical:** 0.
- **High:** 0.
- **Medium:** 0.
- **Low:** 2.
- **Disposition:** No material correctness finding requiring a regression change or rerun. Keep substantive conclusions provisional.

Read `.claude/agents/r-reviewer.md`, `.claude/rules/r-code-conventions.md`, the complete target script, and `quality_reports/plans/2026-10-21_stable_firm_first_regressions.md`. Applied the R-review protocol directly, honoring the instruction not to launch other agents. Reviewed the completed output bundle and subsequent reporting corrections. Source and data were read-only; this report is the only file written by the reviewer.

## Scope and verification

The review was bounded to this script and its predeclared benchmark design. It did not reopen the geographic audit, independently authenticate target provenance, review unrelated legacy code, reload the full original analysis panel, or reestimate the 30 regressions. Narrow upstream source inspection was used only to check inherited sample selection and the operating-profit label. No original data were edited.

### Sample construction and exposure definitions

- Switch flags are computed on the entire supplied corrected analysis panel before this script's target, industry-eligibility, and outcome filters (lines 64–92). Firms with either multiple observed two-digit industries or multiple harmonized cities lose their whole available histories.
- Source-row IDs are assigned before joins and restored to source order. Duplicate firm-years, missing identifiers, policy timing, and province/city consistency are checked before estimation.
- The saved switch flags independently aggregate to the reported attrition: industry only **27,451 firms / 206,515 rows**; city only **178 / 1,330**; both **38 / 287**. Total excluded: **27,667 firms / 208,132 rows**. All retained sample firms map to flags with neither switch.
- The saved eligible sample contains **839,292 rows, 120,218 firms, and 305 cities**. The available panel has 1,051,068 rows; removing switchers leaves 842,936, and eligibility removes another 3,644.
- I1 uses the 2005 intensity top-quartile flags; I3 uses the 2005 emissions top-quartile flags. Saved exposure flags agree with `S+B` for SO2 and `C+B` for COD. The both-high group is included in both broad interactions. All four groups remain in the benchmark sample.
- The script uses signed stored targets divided by 10, multiplied by Post and the appropriate broad exposure. There is no target trimming, event study, outcome selection, or additional balancing restriction.

“Before filters” is valid for this script's supplied analysis-panel universe. Upstream cleaning and matching already restrict that universe; this review does not claim to detect moves or industry changes in excluded original records. The plan explicitly acknowledges observation limits and inherited survivor selection.

### All 30 saved models and actual rows

Read all 30 fitted model objects without refitting. Reconstructed each model's actual source-row membership from the saved eligible sample, finite-outcome restriction, and model observation-selection indices. These matched `estimation_samples.rds` exactly, including exact equality across all six models within each outcome.

| Outcome | Actual rows per model | Firms | Actual years | Nonfinite outcome exclusions | FE singletons removed |
|---|---:|---:|---|---:|---:|
| Log employment | 839,292 | 120,218 | 2001–2009 | 0 | 0 |
| Log real output | 839,292 | 120,218 | 2001–2009 | 0 | 0 |
| Log real sales | 839,292 | 120,218 | 2001–2009 | 0 | 0 |
| Real operating profit | 839,292 | 120,218 | 2001–2009 | 0 | 0 |
| Real value added | 661,343 | 120,217 | 2001–2007 | 177,948 | 1 |

Every model has 305 cities and 30 industries. Model counts, firm/city/industry counts, and pre/post row counts match `model_samples.csv`. Value-added missingness is exactly **95,240 rows in 2008 plus 82,708 in 2009**. Its post-policy window is therefore 2006–2007. Cross-outcome row equality is neither required nor claimed.

All saved models contain the intended `city^year + cic2^year + city^cic2` fixed effects and exactly the requested one or two interaction coefficients, without dropped terms. Recorded demeaning iterations were only 5–7 against the 10,000 limit.

### Inference and exported results

- Independently reconstructed the city-clustered covariance matrix for every saved model from its score matrix, Hessian, actual city membership, and recorded small-sample adjustment. The largest relative discrepancy from the saved covariance was **1.83e-15**.
- All models record **305 city clusters** and **304 t degrees of freedom**, with the declared small-sample settings. Recomputed standard errors, t statistics, two-sided p-values, and 95% t intervals.
- All **40 coefficient records** in `coefficients.csv` agree with the fitted objects and independently calculated inference. Maximum scaled numerical discrepancy was **4.30e-15**. Within-R2 values also agree with the model sums of squares.
- Tables embedded in the completed `results.rds` matched their CSV exports. The source hash attached to estimation membership agreed with the bundle's input hash.
- Checked all **10 HTML and 10 TeX tables**: coefficients and standard errors match the CSVs to displayed precision; table cells agree between formats; observation counts and displayed within-R2 match model summaries. No coefficient-column mismatch was found.
- Final tables contain the estimation-year notes and use the corrected **Real operating profit** label. The final saved bundle inspected included the new outcome-year audit and first/last estimation years.

The user/main runner supplied the visual figure check. This reviewer checked the plotting code's use of exported estimates and intervals, explicit dimensions, transparent background, palette, and legend configuration, but did not independently rerender the figure or compile the TeX fragments.

## Corrections already addressed

These are not unresolved findings:

1. `modelsummary` now uses `r2.within`; the final HTML/TeX tables include within-R2.
2. Exact common samples are defined within each outcome, with value-added attrition reported separately.
3. The report and plan disclose inherited survivor selection. `clean_ASIF.do` requires first observation by 2004, last observation through at least 2007, and subsequently at least four observations with the span/count restriction. This script adds no balancing condition.
4. The operating-profit label agrees with `rprofit = op_profit / pj * 100` in the upstream source.
5. The new annual outcome audit and year notes disclose the shorter value-added window. Interpret value-added comparisons accordingly.

## Remaining actionable issues

### Issue 1: Displayed within-R2 values all round to zero

- **File:** `scripts/R/19_stable_firm_benchmarks.R:201`
- **Category:** Professional polish / reporting
- **Severity:** Low
- **Current:** `gof_map = c("nobs", "r2.within")` uses default GOF formatting. The actual within-R2 values range from approximately **5.56e-10 to 1.14e-5**, so all 30 displayed entries are `0.000`.
- **Proposed fix:** Optionally supply an explicit GOF map with scientific formatting, for example `raw = c("nobs", "r2.within")`, `clean = c("Observations", "Within R2")`, and `fmt = c("%.0f", "%.3e")`.
- **Rationale:** The existing numbers are correctly rounded, but conceal small nonzero differences. Full-precision CSVs are correct; this is not an estimation or inference defect.

### Issue 2: Progress messages exceed the local console convention

- **File:** `scripts/R/19_stable_firm_benchmarks.R:145`
- **Category:** Console output
- **Severity:** Low
- **Current:** `message("Estimating ", definition, ": ", outcome_labels[[outcome]], ".")` runs once per definition/outcome combination.
- **Proposed fix:** Optionally move one estimation-stage message before the outer loop, or make per-combination progress opt-in.
- **Rationale:** The local protocol prefers at most one message per major section and no iteration progress. Ten concise messages are harmless but depart from that style rule. No effect on results.

## Checklist summary and score

| Category | Assessment | Unresolved issues |
|---|---|---:|
| Structure and header | Pass | 0 |
| Console output | Minor convention deviation | 1 Low |
| Reproducibility | Pass within the declared inputs and saved environment information | 0 |
| Functions | Pass for these small documented helpers | 0 |
| Domain correctness | Pass for the predeclared initial benchmark, subject to stated identification limits | 0 |
| Figures | Code checks pass; visual check supplied by main runner | 0 |
| RDS pattern | Pass: models, samples, audits, and plot preserved | 0 |
| Comments | Pass | 0 |
| Error handling | Pass for the inspected completed run | 0 |
| Professional polish | Minor GOF-display suggestion | 1 Low |

**Score calculation:** 100 minus 2 points for each of the two minor issues = **96/100**. This is a manual review assessment, not an automated quality-score result. Neither suggestion requires rerunning the regressions. No unresolved Critical, High, or Medium finding remains. Full-window stayer selection, inherited survivor selection, the deferred geographic audit, and the shorter value-added horizon continue to limit interpretation; the results remain provisional benchmarks.
