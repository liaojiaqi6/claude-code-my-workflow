# R Code Review: 28_cesd_ols_presentation.R

**Date:** 2026-10-23  
**Reviewer:** independent review following the r-reviewer agent protocol  
**Scope:** `scripts/R/28_cesd_ols_presentation.R` and its saved CESD model records/results.  
**Reviewed source SHA-256:** `44723242164510B5C820C69B29F4ACA050C752D1219CE32FFA4A688CD1A80CAA`

## Summary

- **Total issues: 5. Critical: 0; High: 0; Medium: 2; Low: 3.**
- **Disposition:** The completed run passes the bounded numerical and sample review. No demonstrated incorrect estimate, sample, covariance, event-year label, Wald test, or Holm adjustment remains. The Medium findings concern future-run validation; independent checks described below verified the corresponding provenance and zero-warning conditions for this run. No additional model, sample change, or estimation rerun is requested.
- **Quality assessment: 93/100**, reviewer judgment for this estimation artifact, not an automated score or certification of presentation output.
- Independently inspected **260 saved records: 160 reused static OLS fits, 60 newly fitted static OLS models, and 40 newly fitted event studies**. All 160 reused coefficient vectors, covariance matrices, and actual sample-row vectors exactly match their legacy records. All records use city-clustered covariance with the expected small-sample adjustment; the warning table is empty.
- Followed `.agents/skills/data-analysis/SKILL.md`, `.agents/skills/review-r/SKILL.md`, `.codex/agents/r-reviewer.toml`, and the actual `.claude/rules/r-code-conventions.md`. The nonexistent `.codex/rules` path was not used. No separate R-reviewer launch tool was available, so this reviewer applied its full protocol directly.
- Source and supporting design/cache code were read. Only this report and its review plan were written. No R source, data, model record, historical result, or presentation file was edited; the reviewer did not launch estimation.

## Issues

### Issue 1: Reuse does not enforce the historical provenance of each legacy record

- **File:** `scripts/R/28_cesd_ols_presentation.R:22`, `:58`, `:137`
- **Category:** Reproducibility
- **Severity:** Medium
- **Current:**
  ```r
  identical(prior$provenance$code, tools::md5sum(names(prior$provenance$code)))
  protected_hashes <- tools::md5sum(c(panel_file, prior_file, legacy_files))
  # Within the reuse branch:
  stopifnot(legacy$model$estimator == "OLS", identical(legacy$signature$source_rows,
    data$source_row), identical(legacy$signature$ssc, small_sample),
    identical(legacy$signature$target_scale, target_scale),
    identical(names(coef(legacy$fit)), terms),
    identical(as.character(formula(legacy$fit)), as.character(formula)))
  ```
- **Rationale:** The preparation is checked against current inputs, and the prior bundle's code hashes are checked. However, the prior bundle's historical panel/input hashes are not explicitly matched to that preparation; each reused record's historical provenance is not matched to the bundle. Hashing whatever model file is currently present proves its identity and subsequent preservation, but does not establish that it was fitted from the verified panel. A regenerated panel with changed finite values but unchanged row IDs can leave a stale legacy fit satisfying all the listed reuse predicates. A legacy record from another covariance configuration is also not explicitly rejected by these predicates.
- **Current-run evidence:** The prior panel/input provenance matches preparation. All 160 reused records have the same historical provenance as the prior bundle; all saved covariance attributes identify city clustering, expected degrees of freedom, and the expected `ssc`. No stale record was observed.
- **Proposed fix:** Add these checks to a release guard for the existing run, and incorporate them into reuse at the next versioned maintenance point:
  ```r
  stopifnot(
    identical(prior$provenance$panel, prep$panel_hash),
    identical(prior$provenance$inputs, prep$input_hashes),
    identical(legacy$signature$provenance, prior$provenance),
    identical(legacy$signature$policy_year, policy_year),
    identical(legacy$signature$reference_year, reference_year),
    identical(attr(legacy$covariance, "vcov_type"), "Clustered (city)"),
    identical(attr(legacy$covariance, "ssc"), small_sample)
  )
  ```
  Keep the current file hashes as well; they protect a different part of the provenance chain. These guards do not require refitting the verified current records.

### Issue 2: Captured estimation warnings do not block the completion claim

- **File:** `scripts/R/28_cesd_ols_presentation.R:146`, `:288`, `:292`
- **Category:** Errors / Domain
- **Severity:** Medium
- **Current:**
  ```r
  warning = function(w) {
    captured <<- c(captured, conditionMessage(w))
    invokeRestart("muffleWarning")
  }
  # Warnings are saved in tables$warnings, but the final stopifnot does not check it.
  ```
- **Rationale:** A future fixed-effect convergence or covariance-repair warning could be recorded and suppressed while finite-coefficient, positive-SE, and count checks still pass. The unconditional completion message would not distinguish this case from an unproblematic run. This is a release-validation gap, not a claim that the present estimates failed to converge.
- **Current-run evidence:** All 260 record warning vectors are empty; the final warning table has zero rows. Every inspected covariance is positive definite, and all restriction matrices used in the saved tests admit a Cholesky factorization.
- **Proposed fix:** Require an explicit zero-warning release check, or a documented disposition for any allowed warning:
  ```r
  stopifnot(nrow(tables$warnings) == 0L)
  ```
  This can be checked against the saved bundle now without changing the fingerprinted engine or rerunning models. Future engine changes can place it before the final results/completion claim.

### Issue 3: Diagnostic printing conflicts with the reviewer's console convention

- **File:** `scripts/R/28_cesd_ols_presentation.R:97`
- **Category:** Console
- **Severity:** Low
- **Current:**
  ```r
  print(diagnostics[, .(outcome, available_rows, missing_rows, zero_rows)])
  ```
- **Rationale:** The reviewer protocol explicitly flags non-debugging `print()` calls. These diagnostics are useful and satisfy the data-analysis skill's requirement to show descriptive checks; this is a narrow convention conflict, not a statistical or execution problem. The same diagnostics already persist as CSV and RDS.
- **Proposed fix:** Keep the saved table and consolidate its location into the existing major-stage message, omitting the unconditional print:
  ```r
  message("CESD OLS design fixed; ten-outcome diagnostics saved in tables/diagnostics.csv.")
  ```
  Preserve access to the full diagnostic table in the presentation workflow.

### Issue 4: Seed format differs from the actual project convention

- **File:** `scripts/R/28_cesd_ols_presentation.R:10`
- **Category:** Reproducibility / Polish
- **Severity:** Low
- **Current:**
  ```r
  set.seed(42)
  ```
- **Rationale:** The actual conventions file requests a `YYYYMMDD` seed. The generic data-analysis template uses 42, which explains this choice. There is exactly one seed call and no random sampling in this script, so this does not impair the current results.
- **Proposed fix:** At a future versioned maintenance point, use the project's date-formatted convention:
  ```r
  set.seed(20261023)
  ```
  Do not change the completed-run engine merely for this cosmetic consistency issue.

### Issue 5: Four nonmathematical lines exceed the 100-character convention

- **File:** `scripts/R/28_cesd_ols_presentation.R:94`, `:297`, `:301`, `:305`
- **Category:** Polish
- **Severity:** Low
- **Current:**
  ```r
  for (name in names(tables)) fwrite(tables[[name]], file.path(out_dir, "tables", paste0(name, ".csv")))
  ```
- **Rationale:** These lines are 102–103 characters and are not within the mathematical-expression exception. There is no functional consequence.
- **Proposed fix:** Wrap the export loop and long list/message arguments during future maintenance:
  ```r
  for (name in names(tables)) {
    fwrite(tables[[name]], file.path(out_dir, "tables", paste0(name, ".csv")))
  }
  ```

## Correctness and verification evidence

### Design, targets, groups, and outcomes

- The authoritative inherited design uses I1/I3, years 2001–2009, policy year 2006, reference year 2005, signed targets divided by 10, and `city^year + cic2^year + city^cic2` fixed effects. There is no additional trimming, firm effect, trend, weighting, or sample balancing in this script.
- Both industry-group mappings match the saved upstream industry-definition table for **all 318,926 panel rows**. I1 uses S={25,31,32,33}, C={13,14,15,27}, B={22,26,28}; I3 uses S={25,31,33}, C={13,14,15}, B={17,22,26,32}. Remaining industries are N.
- Static terms at lines 209–212 use the correct pollutant target, group indicator, and `Post`. Broad terms sum the exclusive and both-pollutant components. Group restrictions for broad/drop/exclusive/exclusive-joint specifications match the inherited design. The restricted four-term specification retains all four groups and drops only `so2_C` and `cod_S` regressors.
- Event terms at lines 213–219 use target × group × year, without a `Post` multiplier. The 2005 reference is omitted. There are eight years per path: 48 regressors for six-path events and 32 for four-path events. All 40 saved event models have the expected ordered terms and correctly decoded years.
- Six outcomes are logs. Existing emission and intensity logs were independently checked against saved emission/output values. Generated quantities use plain logs of finite strictly positive tonnes; no `log(1+y)` is introduced. COD excludes 83,741 generation zeros and 593 negative/missing values; SO2 excludes 73,714 zeros and 500 negative/missing values. Positive generation counts are 234,592 and 244,712 respectively.
- Both removal shares remain in [0,1] levels and both facility outcomes remain binary levels. Meaningful zeros are retained. `display_scale=100` and percentage-point labels for these four outcomes are metadata for presentation; saved estimates, covariance, and tests remain in native units. Generation being logged in tonnes while emissions were logged in upstream stored units changes the log outcome by a constant only; the fixed effects absorb it, so this does not change slope interpretation.

### Model inventory and exact-row guarantees

- Static inventory: 2 definitions × 10 outcomes × 11 specifications = **220** records. Reuse: 2 × 8 existing outcomes × 10 legacy specifications = **160**. New static fits: 40 log-generation ladder fits plus 20 restricted-four fits = **60**. Events: 2 definitions × 10 outcomes × 2 specifications = **40**. Total: **260 records / 100 newly estimated fits**.
- All 260 signature eligibility vectors were checked against the panel's own-outcome finite mask and the specification's group restriction. No cross-outcome complete-case filter is imposed. Opposite-pollutant missingness does not automatically delete a usable outcome observation.
- Independently reconstructed iterative singleton removal for the three fixed-effect partitions, without invoking estimation. **All 260 actual sample-row vectors match exactly**, across 100 distinct outcome/definition/group eligibility samples.
- Exact row identity holds across each outcome/definition's broad models, full-six, full-four, and both event studies, and across each exclusive/exclusive-joint pair. Different outcomes are permitted to have different samples; the script correctly does not force identity across outcomes.
- Every saved actual-row vector contains unique eligible source rows; saved sample sizes and actual city counts agree. Every reused coefficient vector, covariance matrix, and actual-row vector is exactly identical to its legacy counterpart.

### Clustered inference, restrictions, and multiplicity

- All 260 saved covariance matrices identify **city clustering**, `df.t = cities - 1`, and the inherited small-sample correction: K adjustment on, nonnested FE counting, G adjustment on, minimum cluster/t degrees of freedom, and K.exact off.
- Recomputed all coefficient two-sided t p-values and 95% t confidence intervals using actual city counts. Checked coefficient/SE/covariance alignment and outcome-SD standardized effects. No discrepancies were found.
- Reconstructed the six hypothesis types independently: static cross-path zeros (2 restrictions); pooled broad-model restrictions including cross-path zeros and exclusive/both equality (4); six-path all leads (24); four-path all leads (16); retained-path leads within the six-path model (16); and dynamic cross-path zeros across all eight nonreference years (16).
- Recomputed all **120 Wald F tests** using Cholesky whitening of each restricted covariance instead of the script's direct solve. Maximum absolute F-statistic difference was **1.96e-14**; maximum p-value difference was **6.39e-16**. Denominator degrees of freedom are actual cities minus one.
- All saved covariance correlation matrices are positive definite; the smallest observed eigenvalue was approximately **0.007586**, with maximum square-root eigenvalue condition ratio approximately **37.99**. Restricted covariance matrices also passed Cholesky factorization.
- Holm adjustment matches the predeclared plan: **120 full-six static slopes**, **80 full-four static slopes**, and **20 tests per hypothesis type**, spanning both definitions and all ten CESD outcomes. The six test types are separate families; benchmark and individual event-coefficient p-values remain unadjusted. They must be described as such in presentation. No family was silently split by outcome or definition.

### data.table scoping and lean serialization

- The reported year-assignment masking bug is fixed at lines 165–166: scalar `if (dynamic)` is outside `co[...]`. Once the coefficient table contains a `dynamic` column, putting that scalar test inside its evaluation scope would read the column. This behavior accords with the [official data.table scoping documentation](https://rdatatable.gitlab.io/data.table/library/data.table/doc/datatable-faq.html).
- The metadata assignments begin with a fresh coefficient table; the outcome-SD lookup occurs before a preexisting `outcome` column can mask its scalar argument. All saved standardized effects were independently reproduced. Loop selectors use distinct `*_name` variables, and dynamic column selection is explicit. No further observed NSE defect was found in this version.
- Actual rows are captured before lean conversion for new fits and retained from the verified legacy records for reused fits. The saved covariance is captured before stripping. All saved fits are lean; their coefficient vectors and covariance matrices match the separately saved record values.
- Inspected nested formulas/environments for execution-frame captures. Formula environments and the saved call environment are stripped; no captured local execution environment was found. Maximum saved record size is approximately **1.60 MiB**, consistent with explicit eligible/actual row vectors rather than serialization of the working panel/record environment.
- Keeping exact row vectors separately is necessary because lean summaries remove observation-length components and some methods become unavailable; see the [official fixest lean-summary documentation](https://lrberge.github.io/fixest/reference/summary.fixest.html). No reliance on `obs()` for a lean legacy fit remains.

### Provenance, warnings, and preservation

- Current-run panel/input provenance, all 160 legacy record provenance lists, and saved covariance configurations were independently checked, supplementing Issue 1's missing engine guards.
- The completed bundle's protected-file hash vector matches current files: the source analysis panel, prior result bundle, and all 160 reused model files. The source code hash also matches. This verifies preservation of the protected prior artifacts; it is not a repository-wide checksum of every historical file.
- All 260 saved warning vectors and the final warning table are empty, supplementing Issue 2's missing release gate.
- The supplied execution-history correction is retained: the first failed execution saved **two single-regressor records** before the multiregressor NSE error. Resume rejected the changed code hash. The main agent restarted without resume in `output/cesd_ols_presentation`. The completed records all match the corrected source hash; this review does not repeat the earlier claim that no files had been saved.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes; title, purpose, author, inputs/outputs, numbered sections | 0 |
| Console Output | Minor convention deviation; useful diagnostics persist | 1 Low |
| Reproducibility | Current artifacts verified; strengthen future reuse guards | 1 Medium, 1 Low |
| Functions | Yes; snake_case, documented helpers, named model/test returns | 0 |
| Domain Correctness | Yes for the specified models and completed numerical results | 0 additional |
| Figures | Not applicable; this script does not render figures | 0 |
| RDS Pattern | Yes; diagnostics, fits, covariance, samples, aggregate tables, session information | 0 |
| Comments | Yes; purpose, transformation policy, and helper contracts are clear | 0 |
| Error Handling | Current warning-free run verified; add future warning gate | 1 Medium |
| Polish | Minor seed/line-format deviations | 2 Low, including seed already counted above |

Unique issue totals are those in the summary; overlapping checklist categories do not add issues.

## Verification limits and handoff

- R 4.5.2 parsed the entire target successfully without executing it. Read-only artifact checks evaluated 2,204 substantive conditions covering design, eligibility, sample comparisons, coefficients, inference, and provenance. A CSV group-map read initially failed because of local encoding/BOM handling; the check was resolved against the authoritative saved RDS table and passed. The separate singleton-reconstruction check passed for all 260 records.
- The sandbox could read model/data artifacts but could not discover the user's installed R package library. Therefore the reviewer used base R to inspect serialized objects and independently reconstruct samples/inference; a proposed small live data.table reproduction could not run. The completed saved results establish that the main agent's installed-package execution succeeded. Startup locale warnings from review subprocesses are distinct from estimation warnings.
- No new estimates were fit or original source data rebuilt. The review does not independently certify raw-data cleaning beyond the saved panel's checked contracts and provenance. Prior design files were consulted to interpret this script, not subjected to a new comprehensive review.
- No presentation script or generated slide/table/page was reviewed or rendered here. The supplied counts of 680 presentation cells, 60 event pages, and 300 paths include presentation work outside this CESD estimator review. Their numeric transcription, visual layout, and publication-ready exports remain the main agent's presentation checks.
- No Critical/High correction or additional estimation run is requested. Preserve the completed model outputs; apply the Medium recommendations as saved-result guards or future versioned hardening, and defer cosmetic engine changes to avoid unnecessary cache invalidation.
