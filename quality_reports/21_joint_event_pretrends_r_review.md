# R Code Review: 21_joint_event_pretrends.R and report companion

**Date:** 2026-10-21  
**Reviewer:** bounded independent r-reviewer  
**Manual implementation score:** **100/100 on the bounded implementation rubric**, after verification of the main workflow's report-filter fix.  
**Disposition:** No open correctness or reproducibility findings within the requested scope. One reporting defect encountered and corrected by the main workflow is documented below. This score concerns implementation, not causal identification, parallel trends, or statistical power.

## Summary

- **Open issues:** 0.
- **Critical:** 0.
- **High:** 0 open; 1 closed reporting defect.
- **Medium:** 0.
- **Low:** 0.

The six-path dynamic specification, omitted reference, lead restrictions, cached city-clustered inference, and three Holm families match the predeclared plan. Independent calculations reproduce all 90 saved Wald tests and all 456 estimated coefficient intervals. No fitted model was loaded or reestimated.

## Scope and method

Read `.claude/agents/r-reviewer.md`, `.claude/rules/r-code-conventions.md`, and `quality_reports/plans/2026-10-21_joint_event_pretrends.md` completely. Read both script-21 sources end to end, including the report-filter correction. Inspected relevant script-20 source and compact metadata to establish inherited scaling, fixed effects, finite-sample corrections, and the static-row contract.

Executed read-only checks using R 4.5.2 and installed user libraries. Parsed the estimation source without executing its entry point. Exercised its extracted Wald helper on small synthetic inputs. Numerical checks used only `results.rds`, its `covariance_matrices`, `term_maps`, `model_summaries`, aggregate tables, and the 90-test CSV. Isolated report reference-row construction and HTML helper functions were evaluated in memory, with `export_table()` replaced by a no-op.

No source file, result bundle, or figure was changed. No other agent was launched. No estimation, full-fit review, geography check, literature search, or repeated sample-membership audit was performed. Only this review report was written. Main retained responsibility for exact membership guard execution and final visual inspection; its completion update is recorded below without duplicating those checks.

## Issue 1: Bare negated column lookup stops plot export — closed

- **File:** `scripts/R/21_joint_event_report.R:86`.
- **Category:** Errors / reporting.
- **Severity:** High for completion of the reporting pipeline; no effect on saved estimation results.
- **Original code:**

  ```r
  geom_errorbar(data = data[!is_reference], aes(ymin = conf_low, ymax = conf_high),
                width = 0.10, linewidth = 0.45)
  ```

- **Evidence:** The reviewed initial source contained this expression. The main workflow reported that report-only execution stopped at the `data.table` logical-column lookup. In this bare negation form, lookup does not resolve the intended logical column as required here.
- **Concrete fix, already applied by main:**

  ```r
  geom_errorbar(data = data[is_reference == FALSE],
                aes(ymin = conf_low, ymax = conf_high),
                width = 0.10, linewidth = 0.45)
  ```

- **Closure verification:** Confirmed the corrected source at line 86. Independently evaluated the report's reference-row construction in memory: the corrected filter selects exactly 456 estimated rows and excludes all 60 normalized reference rows. Both reference standard errors and p-values remain missing. The report-only run subsequently produced `overview.html` and an updated compact bundle, timestamped 22:25:11 local time. Final plot appearance remains with main.
- **Rationale:** Error bars must use estimated coefficients only, and their filter must not abort report generation. The correction requires no model rerun.

The earlier missing-companion-file failure was a construction-order event: the core saved the complete estimation bundle before the reporting file existed. The companion is now present and parses successfully. This is not an outstanding defect in the completed two-file implementation.

## Verified implementation

### Joint specification and horizon

- Core lines 82-83 define exactly `so2_S`, `so2_C`, `so2_B`, `cod_S`, `cod_C`, and `cod_B`. Lines 100-119 construct every non-reference-year interaction and include all six paths in the same regression. Neither-high N remains the reference group.
- Lines 109-111 multiply signed target/10 by the relevant group and year indicators. There is no Post multiplier. The equation retains the inherited city-year, industry-year, and city-industry fixed effects.
- The compact maps contain 48 estimated terms for each employment, output, sales, and profit model, and 36 for each value-added model: 456 estimated rows in total. Each path has exactly the intended years with 2005 absent. Leads are 2001-2004; value added spans 2001-2007, and the other outcomes span 2001-2009.
- Core lines 122-127 compare ordered source-row IDs selected by `obs(fit)` against the corresponding script-20 `Full_six` membership and stop on a mismatch. This is an actual-estimation-row assertion, not a comparison of input counts. The source contract was reviewed; its full membership check was intentionally not duplicated.

### Cluster inference and exact restrictions

Core lines 142-153 select all 24 lead terms, the 12 lead terms for each pollutant, and the four lead terms for each target/group path. The helper at lines 37-48 requires coefficient presence, distinct restrictions, full normalized restriction-covariance rank, and positive definiteness. It computes the quadratic form divided by the restriction count and uses F(q, G-1).

Independently reconstructed every restriction set from the compact term maps and evaluated its quadratic form using Cholesky whitening, rather than the helper's direct `solve()` calculation.

| Family | Tests | Restrictions per test | Denominator df |
|---|---:|---:|---:|
| Overall | 10 | 24 | 304 |
| Pollutant | 20 | 12 | 304 |
| Target/group path | 60 | 4 | 304 |

All ten cached covariance matrices identify `Clustered (city)`, G=305, and t df=304. Their stored finite-sample adjustment objects equal the bundle and script-20 settings: K adjustment enabled, nonnested FE counting, G adjustment enabled, and minimum-cluster reference degrees of freedom. Scaling remains 10.

- Maximum absolute difference in independently calculated Wald F statistics: **6.217249e-15**.
- Maximum absolute difference across checked Wald and coefficient p-values: **5.551115e-16**.
- Maximum absolute difference in coefficient standard errors: **0**.
- Maximum absolute difference in 95% t confidence limits: **0**.
- All 90 restriction-covariance matrices have full requested rank. The smallest eigenvalue of their normalized covariance matrices is **0.01151351**.
- Synthetic helper checks confirm the expected F statistic for a known diagonal-covariance example and rejection of a missing coefficient or singular restriction covariance.

These checks verify use of the saved clustered covariance and its metadata. They do not independently rebuild a cluster sandwich covariance from firm-level residuals.

### Multiple testing and numerical exports

Core lines 193 and 205-208 apply and check the separate 10/20/60 test families. Recomputed Holm adjustments match all saved values. The exported 90-test CSV agrees with the compact bundle to numerical precision.

Compact summaries, covariance diagonals, term maps, and coefficient tables agree in ordering and values. The saved sample summaries report 839,292 observations for the four longer-horizon outcomes and 661,343 for value added, with 305 cities in every model. These counts also agree with each compact model summary. This is a compact-record consistency check, not an independent membership audit.

All ten saved design-diagnostic rows report full rank, with the smallest standardized design eigenvalue 0.07724026 and largest standardized design condition number 4.765300. The underlying large-fit Hessians were not loaded or recomputed.

### Reporting and normalized references

- Companion lines 50-59 create 60 reference rows separately from the 456 estimated coefficients. Their year is 2005, estimate is zero, and standard error, statistic, and p-value are missing. `is_reference` explicitly distinguishes them. Estimated-coefficient exports contain no 2005 rows.
- In-memory construction produces exactly 516 plot rows. The corrected error-bar filter selects only estimated rows; hollow reference points and the caption explain normalization. Value-added plot data contain no years after 2007.
- Companion lines 25-45 use the saved `modelsummary_list` objects and term maps. Report-only mode does not load full fitted models or call an estimator. Counts use integer formatting and within-R2 uses scientific notation.
- Isolated tests of `render_table()` preserve exact counts 839292, 661343, and 120218, and correctly escape HTML text. Source inspection confirms separate handling of small p-values.
- Plot code uses the specified project colors, explicit dimensions, a transparent background, and a base font size of 14. Visual layout checks were deliberately left to main.
- The reporting text distinguishes the overall, pollutant, and path families; explains pointwise intervals; and labels the largest absolute lead as descriptive. No implementation check here implies that an overall rejection means every individual path rejects. No substantive causal findings are assigned in this review.

## Checklist summary

| Category | Result | Open issues |
|---|---|---:|
| Structure and header | Pass; documented entry point and companion | 0 |
| Console output | Pass; sparse section/completion messages | 0 |
| Reproducibility | Pass within declared saved-input workflow | 0 |
| Functions | Pass; documented helpers and explicit inputs | 0 |
| Domain correctness | Pass for the specified numerical implementation | 0 |
| Figures | Source/data checks pass; final visual QA assigned to main | 0 |
| RDS pattern | Fits, membership, compact inference, tables, and plots saved | 0 |
| Comments | Pass; dynamic interaction and interpretation choices explained | 0 |
| Error handling | Pass after report-filter correction | 0 |
| Polish | No additional material issue | 0 |

## Manual score and limits

Specification and term construction **35/35**; clustered inference and multiplicity **30/30**; saved-input contracts and reproducibility **15/15**; numerical reporting and reference handling **20/20**. Total: **100/100 within this bounded review**.

This score is separate from research-design validity. It does not certify parallel trends, sufficient power, causal mechanisms, the inherited survivor/non-switcher design, or out-of-scope geography decisions. Exact source-row membership guards and final rendered-figure review remain assigned to main.

**Final coordination update:** Main reports that report-only execution completed with only the expected LaTeX-preamble warning, all five plots were visually inspected, and all 68 guards passed, including actual memberships, static-row equality, complete leads, normalized references, Holm families, and output counts. Main reports no model changes. These are main-workflow results, not additional independent reviewer checks; no guard suite or visual review was repeated here.

The successful R checks completed without estimation or output writes. R emitted locale startup warnings, and fixest reported that it was built under R 4.5.3 while the executable is 4.5.2; the completed numerical checks passed. An initial reviewer assertion used strict integer/double identity for year vectors; replacing that with value equality resolved the reviewer-side mismatch without changing either source script.
