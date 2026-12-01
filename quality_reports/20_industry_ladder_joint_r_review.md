# R Code Review: 20_industry_ladder_joint.R and report companion

**Date:** 2026-10-21  
**Reviewer:** bounded independent r-reviewer  
**Manual implementation score:** 100/100 on the bounded review rubric after closure (initially 94/100).  
**Disposition:** Issue 1 is closed by the focused source/in-memory verification below. No open findings; no Critical or High estimation/inference issue found. Final generated-HTML verification remains with the main workflow.

## Summary

- **Total issues identified:** 1, now closed
- **Open issues:** 0
- **Critical:** 0
- **High:** 0
- **Medium:** 0 open; 1 closed
- **Low:** 0

The requested comparison ladder, exclusive-pair cross-target interactions, six N-referenced slopes, city-clustered F tests, and residualized-design diagnostics agree with the predeclared plan. The revised explicit `modelsummary_list` extractor also preserves the stored inference. The issue documented below affected displayed sample counts only and has now been corrected; its original evidence is retained for the audit trail.

## Scope and review method

Read `.claude/agents/r-reviewer.md`, `.claude/rules/r-code-conventions.md`, and `quality_reports/plans/2026-10-21_industry_ladder_joint_six.md` completely. Read both script-20 sources end to end and the subsequent extractor/plot-formatting changes. Inspected script 19 only to establish the inherited definitions, scaling, fixed effects, finite-sample adjustment, and row-equality contract.

Performed read-only checks in R 4.5.2 with the authorized installed user libraries. Parsed both sources without executing either entry point. Used compact result bundles, audit tables, and saved row-membership objects. Inspected only four unique fitted models:

1. `I1_lnsales_Full_six`
2. `I3_lnoutput_Full_six`
3. `I1_lnemp_SO2_exclusive_joint`
4. `I3_rva_COD_exclusive_joint`

No models were reestimated. No cluster covariance was recomputed: representative restriction checks used each fitted object's cached `cov.scaled`, verified identical to its default `vcov(fit)`. Ten Wald statistics were independently calculated from two cached 6-by-6 covariances. The updated report extractor was evaluated in isolation with its output-writing calls intercepted; one already-reviewed fit was rendered to an in-memory data frame. No source files or result artifacts were modified by this review.

## Issue 1: Overview rounds exact sample counts — closed

- **File:** `scripts/R/20_industry_ladder_report.R:209` (inside `render_table()` in the reviewed extractor revision).
- **Category:** Domain / reporting correctness.
- **Severity:** Medium.
- **Original code:**

  ```r
  if (is.numeric(value[[name]])) value[[name]] <- format(signif(value[[name]], 5), trim = TRUE)
  ```

- **Evidence:** The first completed `overview.html` shows full-model observations as `839290`, whereas the saved model/CSV count is `839292`. It shows firms as `120220` instead of `120218`, and value-added observations as `661340` instead of `661343`. A direct in-memory call to the current `render_table(data.frame(nobs=839292L, firms=120218L))` reproduced `839290` and `120220`. The overview prose and regression tables retain the exact counts, creating an internal contradiction.
- **Proposed fix:** Preserve counts and integer-valued audit fields explicitly, while retaining significant-digit formatting for estimates and test statistics. For example, inside the existing loop:

  ```r
  count_columns <- c("nobs", "firms", "cities", "industries", "first_year",
                     "last_year", "singleton_rows_removed", "df_num", "df_denom")
  if (name %in% count_columns || is.integer(value[[name]])) {
    value[[name]] <- format(value[[name]], scientific = FALSE, trim = TRUE)
  } else if (is.numeric(value[[name]])) {
    value[[name]] <- format(signif(value[[name]], 5), trim = TRUE)
  }
  ```

  Rebuild with the existing report-only mode and confirm the overview cells contain exact counts. No regression rerun is needed.
- **Rationale:** Sample-accounting tables are audit evidence; their count columns should agree exactly with the saved membership and numerical exports. This is a presentation defect and does not invalidate any econometric result.

## Correctness findings

### Ladder and six-term estimand

- Core lines 96-105 specify exactly six restricted-arm models plus three full-group models per definition/outcome: 2 definitions x 5 outcomes x 9 models = 90 new fits. The compact output contains 90 model records, 200 coefficient records, 50 Wald records, 80 ladder records, and 60 full-sample bridge records.
- SO2 models use S+B+N, then S+N, then both targets on S+N. The crucial core lines 133-141 construct the focal indicator from S/B for that arm and interact **both targets with that same indicator**. Thus the added term on the exclusive pair is COD x Post x S; it is not the identically zero COD-high interaction. COD analogously uses C+B+N, C+N, and SO2 x Post x C.
- Full models explicitly construct SO2/COD x Post x each of S,C,B. N is omitted and supplies the relative-response reference. Common city-year target components are absorbed by the city-year fixed effects. The six-term model is additive across targets, not a target-product or synergy model.
- The prior broad single-target models are read from script-19 artifacts, not reestimated. Report labels distinguish changes in population/FE weights from the same-observation exclusive-pair and full-sample comparisons. Neither-high is not described as necessarily unregulated or unaffected.

### Sample identity, provenance, and horizon

- Before the later standalone guard-test update, this review independently verified exact ordered source-row equality for all 20 exclusive single/joint pairs and all 30 full-group models against the script-19 I1 reference for each outcome. All script-19 specifications and both I1/I3 definitions also matched those reference rows. No additional membership rechecks were performed after the main workflow reported its guard tests.
- The saved source MD5 values agree between generations. Current source hashes and all three script-19 input-artifact hashes match the script-20 bundle.
- Full models use 839,292 rows and 305 cities for employment, output, sales, and profit; value added uses 661,343 rows and 305 cities. Its horizon is 2001-2007, versus 2001-2009 for the other outcomes. Restricted samples legitimately differ by definition and arm; for example, the reviewed I3 value-added COD pair uses 303 cities.
- The code preserves signed targets divided by 10, Post from 2006, and city-year/industry-year/city-industry FE with city clustering. No new firm filters, trim rules, province trends, or specification selection were introduced.

### Cluster inference and restriction matrices

- The five restriction sets match the plan: all SO2 slopes zero (3), all COD slopes zero (3), SO2_C and COD_S zero (2), SO2_B=SO2_S plus COD_B=COD_C (2), and all four broad-model restrictions jointly (4).
- Coefficient ordering is asserted before the restriction matrices are applied. `R V R'` is checked for full rank; the quadratic form is divided by the number of restrictions and referred to F(q, G-1). This correctly tests restrictions on the full six-term model using its fitted city-clustered covariance.
- All 200 saved coefficient p-values and 95% intervals agree with their actual model city counts and t(G-1) reference. All 50 saved Wald p-values agree with the saved F statistics and degrees of freedom.
- The four representative fits retain the intended coefficient names, coefficient/SE values, and city-clustering call. The two full fits use G=305 and denominator df=304; the I3 value-added COD pair uses G=303 and df=302.
- Independent cached-covariance calculations reproduce every one of the five Wald tests for both reviewed full fits. In particular, the cross-exposure test for I1 sales is F(2,304)=4.2758076, p=0.0147461643; for I3 output it is F(2,304)=4.9836165, p=0.007419373. These checks support the numerical implementation of the joint restrictions, not a causal interpretation or separate significance of both individual cross slopes.

### Residualized rank diagnostics

- For these unweighted linear `feols` fits, the Hessian supplies the residualized-regressor Gram matrix. Dividing by its diagonal norms yields the standardized Gram matrix; taking the square root of the eigenvalue ratio yields the standardized **design** condition number.
- All 90 compact diagnostic records have full rank. The smallest standardized eigenvalue is 0.4804588, the largest design condition number is 1.768778, and the largest absolute off-diagonal residualized correlation is 0.2702584. None indicates a rank or conditioning problem in this run.
- Recalculated rank, minimum eigenvalue, and condition number from each of the four representative saved Hessians agree with the exported records. This validates numerical identification of the regressors, not parallel trends or exogeneity.

### Revised report extractor

- Companion lines 59-78 now extract `coeftable()`, `confint()`, `nobs()`, and `fitstat(..., "wr2")` directly into a `modelsummary_list`. It does not need the removed original estimation data or an alternative covariance calculation.
- For I1 sales/full-six, the isolated extractor's term order, estimates, standard errors, p-values, confidence limits, and observations agree with saved full-precision records. The actual in-memory `modelsummary` output shows observations `839292` and within-R2 `1.720e-05`, preserving the requested scientific notation.
- Figures use explicit dimensions, the project colors, transparent backgrounds, and documented horizon/reference labels. The subsequent facet-spacing/break changes do not change numerical values. Final visual inspection and final report-only artifact completion remain with the main workflow, as requested.

## Checklist summary

| Category | Result | Open issues |
|---|---|---:|
| Structure and header | Pass | 0 |
| Console output | Pass; section-level messages | 0 |
| Reproducibility | Pass within the declared saved-input workflow | 0 |
| Functions | Pass | 0 |
| Domain correctness | Pass; overview count formatter corrected and verified in memory | 0 |
| Figures | Code checks pass; final visual verification assigned to main workflow | 0 |
| RDS pattern | Fits, membership, summaries, and plots saved | 0 |
| Comments | Pass; interpretation limits explicit | 0 |
| Error handling | Pass for reviewed run | 0 |
| Polish | No additional material issue | 0 |

## Manual score and limitations

Initial score: econometric specification 40/40; inference and diagnostics 25/25; provenance/reproducibility 15/15; numerical reporting 14/20 = **94/100**. The six-point deduction was solely for Issue 1. The focused closure verification restores numerical reporting to 20/20, giving **100/100 on this bounded implementation-review rubric**. This is not a causal-identification score or an assurance beyond the stated review scope.

This was a deliberately bounded independent review: four unique fits, two full-model cached-covariance checks, compact-output validation, and source inspection. It was not an all-fit covariance audit, new estimation, event-study assessment, geography audit, or literature review. R emitted locale-startup warnings and package-built-under-4.5.3 warnings on the installed 4.5.2 executable; the successful validation commands otherwise completed. Two initial review-command errors were corrected locally in command text; neither came from either reviewed source script. The final report-only rerun and standalone guard-test results were not prerequisites for the independent numerical conclusions above and were not claimed as independently executed here.

## Closure addendum — 2026-10-21

**Issue 1 closed.** The revised `render_table()` at companion lines 206-223 formats named count columns or other integer fields with `format(scientific = FALSE, digits = 15, trim = TRUE)`, while retaining five significant digits for other numeric values.

The reviewer parsed the source and evaluated only `escape_html()` and `render_table()` in an isolated in-memory environment. A two-row synthetic fixture verified exact display of numeric `nobs` values 839292 and 661343, integer `firms` 120218, and non-whitelisted integer values 651934 and 436215. It also verified unchanged five-significant-digit formatting of estimates/p-values and HTML escaping. All assertions passed; the former incorrect 839290 and 120220 cells were absent.

A source-only inspection of companion lines 237-266 confirms that the added diagnostics select the saved four-restriction Wald tests and the full-six-model `so2_C` output/sales records directly. The nominal rejection count is calculated from `broad_tests`, all selected test p-values are rendered, and the text explicitly notes unadjusted multiple testing and limits interpretation to conditional regression restrictions. No new material issue was found in this addition; its generated numerical content was not independently reloaded in this closure pass.

This follow-up loaded no saved data, summary bundles, or fitted models; repeated no econometric or membership checks; and wrote only this review report. Exact counts in the final generated HTML and the 147 guard checks remain assigned to the main workflow. **Final status: zero open findings; bounded manual score 100/100.**
