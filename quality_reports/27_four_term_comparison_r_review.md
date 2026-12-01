# R Code Review: four-term comparison

**Date:** 2026-10-22  
**Reviewer:** independent r-reviewer, bounded static review  
**Scope:** `scripts/R/27_four_term_comparison.R`, `scripts/R/27_four_term_estimation.R`, `scripts/R/27_four_term_report.R`, and `scripts/R/test_four_term_comparison_guards.R`.

## Summary

- **Current score: 96/100**, judgment-based static-review score, not an executed quality-score result. Supersedes earlier assessments.
- **Open actionable issues within the bounded workflow: 0; Critical: 0; High: 0; Medium: 0; Low: 0.** All four findings are closed in source for sequential dataset completion, report generation, and final guard execution.
- No demonstrated specification or data.table scoping defect in the reviewed code. Static review passes. The parent now reports both final hardened CESD/ASIF engines exited 0, 639 pre-hardening checks passed, and all nine figures were visually inspected and readable. Report regeneration is in progress; updated final guards follow. This review does not assert that final report generation or updated guards have completed.
- Followed `.codex/agents/r-reviewer.toml`, `.claude/rules/r-code-conventions.md`, and the review stage of the data-analysis/review-r skills. The user-specified conventions path replaces the nonexistent `.Codex/rules` path.
- Sources were read end-to-end. No source edits, model execution, reruns, broad repository scans, or inspection of raw data were performed. Only this review file was written. No compile/render was performed because the assignment is explicitly static-only.
- The parent reports all 48 initial models passed exact-row assertions and both final hardened engines exited zero. Earlier report artifacts were generated and visually inspected; regeneration against the final bundles is underway before updated guard execution. These are supplied execution/status reports, not independently reproduced evidence. Benchmark contents, warnings, numerical matrices, and generated tables/figures were not inspected by this reviewer. Guard source was read end-to-end without running it.

## Finding history and current status

The original snippets and line numbers below document discovery versions. The final hardening addendum gives current source locations and disposition; it supersedes earlier status statements and scores.

### Issue 1: Historical provenance conflicts can be discarded before validation

**Current status: CLOSED in hardened source; see final addendum.**

- **File:** `scripts/R/27_four_term_estimation.R:46`; related `scripts/R/27_four_term_report.R:8`.
- **Category:** Reproducibility.
- **Severity:** Medium.
- **Current:**
  ```r
  source_hashes <- source_hashes[!duplicated(names(source_hashes))]
  stopifnot(identical(source_hashes, tools::md5sum(names(source_hashes))))
  ```
- **Risk:** ASIF combines provenance from static and event bundles. If both record a common source path with different historical hashes, keeping the first occurrence hides the conflict. A current file matching that first hash passes even though the event bundle was produced from another version. Current hashes of benchmark RDS files identify those files but do not reconcile this historical contradiction. The report independently rechecks input and engine-code hashes, but omits the stored transitive `source_hashes` check.
- **Proposed fix:** Before deduplicating, require every repeated path to carry one identical, nonmissing hash, then check current files. Add the transitive check to report-only validation:
  ```r
  hash_groups <- split(unname(source_hashes), names(source_hashes))
  stopifnot(all(vapply(hash_groups, function(x) {
    !anyNA(x) && length(unique(x)) == 1L
  }, logical(1))))
  source_hashes <- source_hashes[!duplicated(names(source_hashes))]
  # In the report's bundle validation:
  stopifnot(identical(bundle$provenance$source_hashes,
    tools::md5sum(names(bundle$provenance$source_hashes))))
  ```
- **Qualification:** No actual conflicting hashes were observed; this is a concrete validation gap, not evidence of stale current estimates.
- **Guard follow-up:** Guard lines 49–51 do recheck transitive source hashes and therefore cover the report-only omission when guards are required. They consume the already deduplicated vector and do not resolve the historical conflict-loss risk.

### Issue 2: Numerical warnings are recorded but not dispositioned before publication

**Current status: CLOSED in hardened source; engine and report now enforce zero warnings.**

- **File:** `scripts/R/27_four_term_estimation.R:178`, `:184`, `:278`; `scripts/R/27_four_term_report.R:14`.
- **Category:** Errors / Domain.
- **Severity:** Medium.
- **Current:** All warnings are muffled and saved. PPML requires `fit$convStatus`, but OLS has no corresponding convergence-warning gate. The report loads warnings without surfacing them in the overview or blocking output.
- **Status after guard review:** Mitigated for this workflow, conditional on a successful guard run being required before release. Guard line 57 requires zero recorded warnings in each bundle, and lines 105–109 recheck saved PPML convergence. This addresses the requested warning gate; no source-engine change is necessary for that bounded purpose. Execution success is still pending in the evidence available to this reviewer.
- **Risk:** Finite coefficients, positive standard errors, and a full-rank Hessian do not establish that fixed-effect demeaning converged. Likewise, a covariance-repair warning deserves explicit review before a Wald result is treated as validated. Recording warnings in CSV is useful, but the current report can look complete despite unresolved numerical warnings.
- **Proposed fix:** Classify captured warnings before accepting a model; fail on demeaning/convergence or covariance failures unless explicitly reviewed. Preserve informational warnings. Add a visible warning summary and require a clean or explicitly dispositioned warning record before final report publication. A separate parent guard can supply this gate if it is required before release.
- **Qualification:** This does not assert that either final run produced numerical warnings. PPML convergence, rank, retained terms, finite estimates, and positive SE checks are already valuable safeguards.

### Issue 3: Final CSV outputs precede closing integrity checks

**Current status: CLOSED in hardened source; checks precede exports and dataset manifests are required.**

- **File:** `scripts/R/27_four_term_estimation.R:280`.
- **Category:** Reproducibility / Errors.
- **Severity:** Medium.
- **Current:**
  ```r
  for (name in names(tables)) fwrite(tables[[name]], ...)
  stopifnot(nrow(tables$model_samples) == ..., ...)
  ```
- **Risk:** A failed final count or changed-input/code hash leaves newly overwritten final CSVs alongside an older `results.rds`. Consumers of the CSVs cannot infer that the run failed. Per-model caches and explicitly named progress output are reasonable, but final tables should carry a successful-run boundary.
- **Proposed fix:** Move all closing validations before final table writes. For stronger consistency, stage the completed dataset outputs and publish a run manifest/completion marker only after every final artifact is saved; report-only mode should require that marker and its matching hashes. Retain progress output separately.
- **Qualification:** The parent reports both final reruns exited zero, so this failure path is not established for the current artifacts.

### Issue 4: Guard checks report counts and existence without linking delivered values to validated bundles

**Current status: CLOSED for the bounded sequential workflow by the final report provenance addition; see latest addendum. Separate exported files are not individually authenticated.**

- **File:** `scripts/R/test_four_term_comparison_guards.R:199`.
- **Category:** Reproducibility / Errors.
- **Severity:** Medium.
- **Current:** The guard validates dataset bundles and model records, then separately checks report counts (48/136/340/1080), extension-based file counts, overview links, and selected disclosure strings.
- **Risk:** An older report generated from a previous run with the same structure can pass all these checks beside newly validated bundles. The guard does not compare `report$tables` or `report$comparison` values against the current bundles, nor tie HTML/TeX/PNG/PDF files to that report generation. Counts and existing links are useful completeness checks but do not establish current numerical content. This is a guard-coverage gap, not evidence that the parent-generated current report is stale.
- **Proposed fix:** Rebuild combined aggregate tables from the two validated bundles and compare keys and values to `report_data.rds`; independently rebuild the retained comparison. Add a report manifest containing both bundle file hashes, report-source hash, and hashes of the actual delivered files, then validate it at release. Check the expected filename set, not only extension counts. Visual inspection remains necessary for presentation quality.

## Requested correctness checks

| Area | Static finding and limits |
|---|---|
| Four-term specification | Driver lines 24–25 and engine lines 138–158 retain SO2×S, SO2×B, COD×C, COD×B. Static construction multiplies each by Post and target/10. Neither cross term enters the restricted formula. |
| All groups retained | No S/C/B/N group restriction is applied. Engine lines 185–187 assert all four groups in the actual fit sample. N remains in fixed effects and baseline comparison; it is not labeled unregulated. |
| data.table scoping | Engine predicates use distinct loop identifiers (`outcome_name`, `definition_name`, `dataset_name`); no `outcome == outcome`-type tautology found. Term construction uses `group_name` against the explicit group column. Report selections also distinguish column and argument names. Report line 18's `dataset := dataset` relies on input outcome tables lacking an existing `dataset` column; using a distinct loop name would make that schema assumption explicit, but no actual collision is demonstrated. |
| Same actual rows | Finite-outcome eligibility is followed by `obs(fit)` extraction and ordered `identical(actual$source_row, benchmark$sample_rows)`. Unique source rows and firm-years are checked. This is substantially stronger than matching N. It aborts rather than silently changing samples if estimator-specific row removal differs. |
| Outcomes and benchmarks | CESD loads the zero-missing panel/bundle and individual six-term records; ASIF loads the stayer panel, static fits, event coefficients/covariances, and saved sample maps. Outcomes are inherited rather than reconstructed. Six-term models are not refitted. ASIF static coefficients are explicitly compared with saved fits. Upstream construction and benchmark record integrity remain trusted inputs in this bounded review. |
| FE / SSC / scale | City-year, industry-year, city-industry FE and target/10 are explicitly checked against both benchmark bundles. SSC equality is checked. New fits cluster by city. ASIF OLS explicitly specifies singleton removal and tighter demeaning settings; CESD uses defaults as written. Historical solver settings and actual benchmark covariance attributes were not independently inspected. |
| Model counts | CESD: 12 outcomes × 2 definitions = 24 static, plus 2 emissions outcomes × 2 = 4 event. ASIF: 5 × 2 = 10 static and 10 event. Total: 34 static + 14 event = 48; per-dataset totals are asserted. |
| Static restrictions | The two omitted slopes are jointly tested using unrestricted coefficients and their full covariance submatrix. Non-rejection is not interpreted as proof of zero. |
| Stronger dynamic restriction | Four retained paths are interacted with every non-reference year. Both cross paths are absent in all such years, including leads; 2005 is normalized. The dynamic restriction test selects all unrestricted cross-path years, not only post-policy coefficients. Report lines 229–237 explain the stronger restriction and discourage selecting a model by pretrend p-values. |
| Lead tests | Explicit 16/24 length checks; `Four_all_16` uses restricted estimates/covariance, `Six_all_24` uses all unrestricted leads, and `Six_retained_16` uses the same 16 names inside the unrestricted covariance. The latter holds the tested coefficient set fixed, while estimation restrictions still differ. Report descriptions preserve that distinction. |
| Wald calculation | `b' V^-1 b / q` is evaluated using the full selected covariance block and compared with F(q, G−1), where G is actual city count. This is a declared finite-cluster Wald convention, not an exact finite-sample guarantee, especially for PPML. Rank checks are present. Actual covariance conditioning/positive definiteness and resulting statistics were not numerically verified. |
| Holm families | Adjustments occur separately inside each dataset engine. Static slopes group by model type and family, pooling I1/I3: restricted CESD 16 primary/80 secondary and ASIF 40; unrestricted 24/120/60. Restriction/pretrend tests group by test type: static 24 CESD/10 ASIF; dynamic and each lead-test version 4 CESD/10 ASIF. Report text matches. Four/Six adjusted p-values use different family sizes and should not be read as a pure change in evidence from restrictions. |
| Standardization | Engine lines 257–259 now export OLS coefficient/outcome SD only for OLS, and NA for PPML. PPML percent changes use `100 * expm1(estimate)`. Static emissions figures transform both estimates and interval endpoints; event figures retain explicitly labeled log-mean coefficients. |
| Report claims and outputs | No preferred-specification or clean-identification claim found. Blank cross-term table cells are explicitly imposed zeros; limitations and selection concerns remain stated. The loops imply 17 HTML/TeX table pairs, 2 static figures, and 7 event figures, each with PNG/PDF/RDS. These counts and visual readability were not checked on disk or rendered. |

## Checklist summary

| Category | Result | Issues |
|---|---|---:|
| Structure/header | Pass; purpose, authorship, inputs/outputs and sections present | 0 |
| Console output | Pass; one dataset-level message, no loop status printing | 0 |
| Reproducibility | Historical hash and dataset export findings closed in hardened source | 0 |
| Functions | Pass for scope; nontrivial functions documented | 0 |
| Domain correctness | Static design aligns with request; numerical execution unverified | 0 |
| Figures | Source meets theme, dimensions, transparency requirements; visual QA pending | 0 |
| RDS pattern | Models, samples, covariance, summaries and figure data persisted | 0 |
| Comments | Restriction interpretation and reporting caveats clear | 0 |
| Error handling | Engine/report enforce zero warnings; report provenance now checked | 0 |
| Polish | Generally consistent; some long lines, no scoring deduction for minor style | 0 |

The single seed uses 42 as the data-analysis skill template specifies, rather than the conventions' date format. This deterministic review does not treat that cosmetic discrepancy as a correctness issue. Package loading is centralized in the driver; companions are deliberately sourced modules.

## Reviewed source fingerprints

SHA-256 snapshots (driver/engine rechecked unchanged during review):

```text
27_four_term_comparison.R  844B7FDB0910C26CBE396861CA8A1DA5F3210B798E75BDEC3FDBD9978DF0438B
27_four_term_estimation.R  5F9D500D80AFB116AC32F186E362C81233F5276543F60C72B6AF34D26888AB82
27_four_term_report.R      1B84C4A39364D9FC33E15A6F24BBB4E623EF91D9A7E80F9C7B560B7AED9A6A0A
test_four_term_comparison_guards.R  034F5A90C746BCFF29738775A31C555B0DBAB762D53CCE43718BEF958CDCBD2C
```

## Guard static-review addendum

The original three source hashes are unchanged from the initial review. Guard source adds meaningful independent arithmetic and original-artifact checks without refitting models:

- Lines 69–146 traverse the 48 metadata entries and read each saved fit. They compare exact sample-row vectors with original CESD records or ASIF sample maps, recompute firm/city/pre/post accounting from the original panel, and compare saved coefficients/covariance with the compact fits and original benchmark artifacts. This extends evidence beyond internal benchmark copies. Actual completion of all checks remains contingent on execution.
- Lines 32–36 correctly whiten with `forwardsolve(t(chol(V)), b)`: since R's Cholesky factor satisfies `V = R'R`, the squared norm equals `b'V^-1b`. Division by the number of restrictions yields the Wald F statistic. Successful Cholesky operations also establish positive definiteness of the tested covariance blocks, beyond the engine's rank checks. The code independently checks denominator degrees of freedom against actual city count at each call.
- Lines 147–171 cover both cross-path restriction tests and all three lead comparisons, selecting unrestricted estimates/covariance for `Six_all_24` and `Six_retained_16`. Dynamic paths, reference year, 16 retained leads, static/event row equality, and the shorter ASIF value-added horizon are checked. The original engine supplies explicit 16/24 lead-count assertions; the guard reconstructs selections and compares their lengths to saved test degrees of freedom.
- Lines 176–192 recalculate Holm adjustments separately within dataset and test version; static slope families also receive explicit size checks. Test-family sizes are supported by model counts and per-model checks, rather than a separate family-size assertion for restriction/pretrend tables.
- Lines 105–115 check PPML convergence, its percent transformation and NA standardization, OLS standardization, and pollutant-specific CESD missingness support. Transformation checks directly cover restricted rows; the common export branch for Four/Six was reviewed in the engine.
- Lines 199–217 check the stated aggregate counts, 17 HTML/TeX pairs by extension, nine PNG/PDF/RDS figures, link existence and key restriction disclosures. They do not validate rendering or current delivered numerical contents (Issue 4).
- No concrete data.table masking bug or Cholesky/Wald formula error was found. Guard helper functions have documentation and the guard saves aggregate CSV/RDS results only after its checks complete.

**Updated disposition:** Score remains **88/100**. Issue 2 is mitigated by the guard's explicit zero-warning gate; Issues 1 and 3 remain, and Issue 4 records the uncovered report-to-bundle identity gap. No source fixes or independent executions were performed. Parent guard execution and visual inspection remain separate evidence needed for release.

## Final bounded hardening follow-up — current disposition

**Score: 94/100. One open Medium finding (Issue 4); no Critical/High findings.** This supersedes all earlier dispositions above. Reviewed the latest engine, report, and guard source; no model or guard execution, source changes, or rendered-artifact inspection was performed. The parent reports 639 checks passed before this hardening and is rerunning engines to match the new fingerprints. That earlier pass is useful execution evidence but does not certify the hardened artifacts.

| Finding | Latest source evidence | Disposition |
|---|---|---|
| 1. Historical hash loss | Engine lines 46–50 splits the full historical vector and rejects missing/conflicting claims before deduplication. Report lines 11–12 validates transitive hashes. Guard lines 53–58 independently reconstructs original historical claims and checks agreement. | Closed in source. |
| 2. Undispositioned warnings | Engine line 285 requires zero warnings before final exports; report line 16 refuses warning-bearing bundles; guard line 67 independently requires zero warnings. | Closed in source. |
| 3. Premature final CSV export | Engine lines 284–288 checks counts, warnings, and all provenance hashes before CSV writes at 289. Lines 299–303 saves `completion.rds` last, hashing results, exact sample RDS, and every final dataset table CSV. Report lines 8–16 and guard lines 43–46 require matching manifest provenance and output hashes. | Closed for the supported manifest-aware workflow. Progress CSV and per-model caches are intentionally outside the final-table manifest. |
| 4. Report-to-bundle identity | Guard lines 209–227 still checks report counts, file counts, links and disclosure phrases. Report lines 260–262 writes overview/report RDS without a downstream report manifest or input-bundle provenance stored in that RDS. | Remains open, Medium. |

The distinction in Issue 4 is specific: `CESD/completion.rds` and `ASIF/completion.rds` authenticate the **inputs to report generation**. They do not hash `report_data.rds`, the combined root-level CSVs, overview, regression HTML/TeX tables, or figures. After new dataset runs, a previous complete report with the same 48/136/340/1080 counts can still pass the current guard. Requiring manifests on report entry is good protection against incomplete dataset exports, but does not make an old report fail the later guard. There is no evidence that the parent's present report is stale; this is a remaining verification limitation.

A bounded fix is to compare report tables and retained comparisons against independently recombined current bundles, then validate a last-written report manifest recording the two current dataset bundle hashes, report-source hash, and expected delivered artifact hashes. This needs report/guard work only, with no specification change or model rerun. Parent visual inspection addresses layout separately.

The report's outcome annotation also now uses the distinct loop variable `dataset_name` at lines 23–24, removing the previously noted conditional masking risk. No change to four-term estimands, retained rows, SSC, lead-test meanings, Holm families, or the no-preferred-specification language was found in the hardening review.

### Current source fingerprints (SHA-256)

```text
27_four_term_comparison.R          844B7FDB0910C26CBE396861CA8A1DA5F3210B798E75BDEC3FDBD9978DF0438B
27_four_term_estimation.R          979E82F26E8C446259182285B3796328E140F5D6AF1772D1EC88C3F787214804
27_four_term_report.R              712ED5DB5822E5C5FCFFA4928ECFA944C6C61190E4272A805EC497AA3BA405F7
test_four_term_comparison_guards.R A85D9896D6C6B6EC9378EEDA51275D89D7197D5EAF3F33DD76F6090EDB64427D
```

## Latest report-provenance follow-up — superseding disposition

**Static review PASS, 96/100; zero open actionable findings within the bounded workflow.** Earlier scores and open-status statements above are retained as review history, not the current conclusion.

Verified report lines 261–265 now save hashes of both current dataset `results.rds` files and `27_four_term_report.R` in `report_data.rds`. Guard lines 210–212 compare both recorded vectors with current hashes, after the earlier dataset-completion manifest checks. An old report generated from different bundle bytes or a different report-source version now fails this guard. The report RDS is saved after its table, figure, and overview generation. This closes Issue 4's concrete stale-report scenario for the intended sequential workflow; an independently rebuilt comparison or full delivered-file manifest is not necessary to close that scenario.

Scope of that conclusion: generate the report after both engines finish, then run the final guards. Hashes are collected at report completion, so this does not establish snapshot isolation against simultaneous replacement of input bundles while rendering. Nor does it detect independent post-generation edits to exported HTML/TeX/figure files. Those are limits of the checks, not new release-blocking findings for the stated workflow. No concurrent report/input mutation or altered export was observed.

Driver and engine fingerprints remain unchanged from the hardening review, supporting the parent's statement that this addition does not change estimation. Only the report tail and revised guard artifact section needed further inspection. No source edits, model reruns, or independent guard execution were performed. Parent reports all nine figures are readable after visual inspection; that observation is recorded as supplied evidence, not reviewer-performed visual QA. The 639-check pass predates hardening and is not substituted for the parent's forthcoming final guard run.

Latest SHA-256 values for the two changed files:

```text
27_four_term_report.R              448BBCC7A6727964F3C994FE138ECD056E48ED68DA5BAAFEBA16289FBD2B5389
test_four_term_comparison_guards.R DC47491AC719DB0B702735105C07F2099D4BAFECED0324B46316E547B3357CC8
```

## Bounded review completion

Final follow-up rechecked all four source fingerprints: each matches the latest reviewed version above. No further source changes or new findings were identified. **Final static-review score remains 96/100; PASS; zero open actionable findings.** All four historical findings are closed for the documented sequential workflow.

Latest parent-supplied execution evidence: both final hardened CESD/ASIF engines exited 0. Report regeneration is in progress and updated guards will run afterward. The earlier 639-check pass and visual inspection of nine readable figures remain recorded, but do not stand in for the upcoming final guard result. This bounded review is complete; release execution verification remains with the parent. No model reruns, guard runs, or source edits were performed by this reviewer.

## Parent runtime addendum — after reviewer completion

Both final engines completed successfully, then report-only regeneration exited 0.
The final guard run exited 0 with **644/644 checks passed**. All nine figures were
visually inspected; the regenerated CESD static chart was rechecked after the final
report run. No model warnings were recorded. Startup locale/package-version notices
and the TeX-fragment preamble reminder are not model convergence warnings. This is
parent-executed evidence, not an expansion of the reviewer's static-only scope.
