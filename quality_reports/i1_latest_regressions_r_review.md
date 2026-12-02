# R Code Review: Latest-ASIF I1 Regression Pipeline
**Date:** 2026-11-10  
**Reviewer:** r-reviewer agent

## Summary

- **Total issues:** 11
- **Critical:** 0
- **High:** 5
- **Medium:** 6
- **Low:** 0
- **Gate decision:** **NOT APPROVED FOR REGRESSION**

Both scripts parse successfully, and neither the regression work directory nor
the final results directory exists. No project regression has been run. The
fixed-effect formula, city clustering, 10-percentage-point target variables,
2005 event-study reference convention, full-covariance Wald calculation, and
within-dynamic Six/Four sample equality are directionally correct. The pipeline
must nevertheless be revised before execution because exit coefficients are not
in the predeclared units, required PPML and dynamic diagnostics are absent, the
exit event-study schedule is incomplete, and the current event-design data copy
can impose several gigabytes of avoidable memory pressure.

## Model schedule implied by the current code

| Block | Models |
|---|---:|
| ASIF preferred: 8 outcomes × static/event Six | 16 |
| ASIF replication: 6 outcomes × static Six | 6 |
| CESD base: 10 outcomes × static/event Six | 20 |
| CESD zero-to-missing: 4 outcomes × static Six | 4 |
| Exit: 16 static outcomes × Six/Four | 32 |
| Exit: 4 event outcomes × Six/Four | 8 |
| **Total currently scheduled** | **86** |

The code does not assert these counts, and this schedule omits the prespecified
PPML models and event studies for exit horizons 1–4.

## Issues

### Issue 1: Exit coefficients are probabilities, not percentage points

- **File:** `scripts/R/93_i1_latest_regressions.R:363`
- **Category:** Domain Correctness
- **Severity:** High
- **Current:** All exit outcomes enter `feols()` as zero/one variables, and the
  returned coefficient/covariance tables are not rescaled.
- **Proposed fix:** Either create explicitly named outcomes such as
  `admin_exit_w5_pp = 100 * admin_exit_w5` before estimation, or multiply exit
  coefficient estimates, standard errors, confidence limits and covariance
  matrices by the appropriate factors before saving. Record
  `outcome_unit = "percentage points"` in metadata. Wald statistics and p-values
  remain unchanged under consistent scaling.
- **Rationale:** The approved plan requires exit effects in percentage points.
  Current estimates would be in probability units and therefore off by a factor
  of 100 in tables and interpretation.

### Issue 2: Required CESD PPML robustness models are never scheduled

- **File:** `scripts/R/93_i1_latest_regressions.R:304`
- **Category:** Domain Correctness / Runtime
- **Severity:** High
- **Current:** `fit_i1_model()` contains a PPML branch, but every call to
  `run_outcome()` uses the default `estimator = "OLS"`. No level-emissions PPML
  model is run.
- **Additional runtime defects if PPML is added unchanged:**
  1. `model_id` omits `estimator`, so an OLS and PPML model with the same other
     fields collide on one filename and one record name.
  2. `fixef.rm = "singletons"` does not remove Poisson fixed effects that
     perfectly predict zero. With the installed fixest 0.14.0, PPML should use
     `fixef.rm = "perfect_fit"` unless a documented alternative is intended.
- **Proposed fix:** Add prespecified PPML level outcomes (at minimum `cod_tons`
  and `so2_tons`, and any supported generation levels), include estimator in
  model IDs and record names, use the appropriate Poisson perfect-fit rule, and
  give PPML a separate expected-model count and multiple-testing family.
- **Rationale:** The approved plan calls PPML levels a substantive CESD
  robustness check where support permits. The current unused branch creates a
  false impression that this requirement is implemented.

### Issue 3: Dynamic diagnostics and Holm families do not match the plan

- **File:** `scripts/R/i1_latest_regression_helpers.R:161`
- **Category:** Domain Correctness / Inference
- **Severity:** High
- **Current:** Only two tests are created: one joint test of all pre-2005 terms
  and one joint test of the two cross paths. The approved plan also requires
  pollutant-level and path-level lead tests.
- **File:** `scripts/R/93_i1_latest_regressions.R:398`
- **Current multiple-testing family:**
  ```r
  coefficients[, p_holm := p.adjust(p_value, "holm"), by = .(
    dataset, sample, path_model, dynamic
  )]
  ```
  This pools every outcome, path and year within a broad block rather than
  constructing the predeclared outcome- and path-level lead families. No family
  identifier or family size is saved.
- **Proposed fix:** Generate and label at least:
  - joint all-lead tests;
  - SO2-lead and COD-lead tests;
  - one lead-family test for each treatment path;
  - static cross-path tests and, if retained, clearly labelled dynamic cross-path
    tests.
  Define explicit `family_id`, `family_type`, and `family_size` columns before
  applying Holm. Separate OLS and PPML families.
- **Rationale:** Multiple-testing adjustment is only interpretable relative to a
  declared family. The current adjustment is reproducible but does not implement
  the predeclared inference structure.

### Issue 4: Exit event studies are limited to five-year outcomes

- **File:** `scripts/R/93_i1_latest_regressions.R:367`
- **Category:** Domain Correctness / Completeness
- **Severity:** High
- **Current:**
  ```r
  event_exit_outcomes <- c(
    "asif_disappearance", "admin_exit_w5", "cancel_exit_w5", "revoke_exit_w5"
  )
  ```
  Horizons 1–4 receive static Six/Four models only. The plan states that static
  and event-study versions of both path models should use identical
  outcome/window samples.
- **Proposed fix:** Either schedule event models for all 16 exit outcomes or amend
  the approved plan before estimation with a substantive reason that horizon 5
  is the sole dynamic endpoint. Assert that row IDs are identical across horizons
  1–5 within each status component when the design claims a common window sample.
- **Rationale:** This is a prespecified-model omission, not a presentation choice.
  Current Six/Four equality is correctly enforced within each fitted dynamic, but
  it cannot validate models that are never run.

### Issue 5: Event models copy far more data than needed and risk exhausting memory

- **File:** `scripts/R/i1_latest_regression_helpers.R:48`
- **Category:** Runtime / Memory
- **Severity:** High
- **Current:** `make_i1_design()` copies the complete eligible panel, then adds as
  many as 48 dense numeric interaction columns. `fit_i1_model()` subsequently
  creates `actual <- design$data[fixest::obs(fit)]`, another copy that includes
  all source and interaction columns even though only row IDs and four metadata
  fields are used.
- **Impact:** With roughly 1.9 million preferred ASIF rows, 48 new doubles alone
  require about 745 MB, before the full-panel copy, fixest model matrix and
  `actual` copy. Repeating this for many outcomes on Windows is a credible OOM
  risk.
- **Proposed fix:** At entry to `fit_i1_model()`, retain only `outcome`, target,
  group, year/Post, fixed effects, cluster, row ID and firm ID. After fitting,
  use observation indices to extract individual vectors rather than copying the
  full design. Consider fixest `i()` interactions or path-by-path construction
  if they reduce peak allocation. Call `gc()` between large event models after
  confirming no required object remains referenced.
- **Rationale:** `mem.clean = TRUE` only cleans fixest internals; it does not
  remove the two explicit data.table copies.

### Issue 6: The expected model schedule and identifiers are not asserted

- **File:** `scripts/R/93_i1_latest_regressions.R:404`
- **Category:** Error Handling / Completeness
- **Severity:** Medium
- **Current:**
  ```r
  nrow(metadata) == length(records)
  ```
  This is self-consistency, not a check against the predeclared schedule. If a
  loop or outcome is accidentally removed, both sides shrink and the assertion
  still passes.
- **Proposed fix:** Build a model-plan table before fitting, including dataset,
  sample, outcome, estimator, path model and dynamic flag. Assert exact equality
  between its model IDs and metadata model IDs, exact uniqueness, and an explicit
  expected count. The current OLS-only code implies 86 models; the corrected
  count must include all approved event and PPML models.
- **Rationale:** A release gate should prove completeness, not only internal
  consistency of whatever happened to run.

### Issue 7: Event reference-year presence is assumed rather than enforced

- **File:** `scripts/R/i1_latest_regression_helpers.R:48`
- **Category:** Domain Correctness / Errors
- **Severity:** Medium
- **Current:** `setdiff(unique(year), 2005)` silently creates an event design even
  if 2005 is absent from an outcome-specific sample.
- **Proposed fix:**
  ```r
  if (dynamic) stopifnot(reference_year %in% value$year)
  ```
  Save `reference_year` and actual event years in model metadata and the release
  manifest.
- **Rationale:** Without an observed omitted year, coefficients no longer have
  the declared 2005-reference interpretation and the formula may become rank
  deficient.

### Issue 8: Frozen exit-row membership is not checked for exact set equality

- **File:** `scripts/R/93_i1_latest_regressions.R:195`
- **Category:** Sample Integrity
- **Severity:** Medium
- **Current:** Fixed rows are selected with `%in%`, but the script never asserts
  that every predeclared row ID appears exactly once. A missing ID silently
  reduces the sample. It also does not assert common row IDs across horizons
  1–5 within each registry component.
- **Proposed fix:** For `fixed_rows`, assert
  `setequal(eligible[[row_id]], fixed_rows)` and equal lengths. Add a pre-fit
  cross-window assertion for admin/cancel/revoke row-key families. After fitting,
  assert `length(fixest::obs(fit)) == nobs(fit)` and preserve the existing exact
  Six/Four actual-sample comparison.
- **Rationale:** The existing Six/Four comparison is good but cannot detect a
  predeclared ID that disappeared before both models.

### Issue 9: Resume signatures omit package/runtime versions and model writes are not atomic

- **File:** `scripts/R/93_i1_latest_regressions.R:115`
- **Category:** Reproducibility / Resume
- **Severity:** Medium
- **Current:** Signatures contain source/input hashes and design fields but not
  `packageVersion("fixest")`, R version, or platform. A package upgrade can reuse
  an old fitted model under `--resume`. Individual model RDS files are written
  directly; interruption during `saveRDS()` can leave a corrupt file that makes
  resume fail.
- **Proposed fix:** Add R and relevant package versions to `source_signature`.
  Save each model to a sibling temporary file, verify readback/signature, then
  atomically rename it to the final work filename.
- **Rationale:** Resume must mean identical numerical software as well as
  identical source/data, and partial model files should be recoverable.

### Issue 10: Published manifest hashes retain `.results_work` paths

- **File:** `scripts/R/93_i1_latest_regressions.R:429`
- **Category:** Transactional Publication / Verification
- **Severity:** Medium
- **Current:** `tools::md5sum(model_files)` and table hashes retain names under
  `.results_work`. After renaming the directory to `results`, those named paths
  no longer exist. There is no post-publication read-only verifier.
- **Proposed fix:** Store hashes under stable paths relative to the release root
  (or basenames when unique), publish the directory, then run a read-only verifier
  that reconstructs final paths and checks model signatures, hashes, counts,
  sample membership and tables.
- **Rationale:** The directory rename is a good transactional publication step,
  but the manifest must remain actionable after that rename.

### Issue 11: The primary investment-rate transformation is silently winsorized

- **File:** `scripts/R/93_i1_latest_regressions.R:249`
- **Category:** Transformations / Documentation
- **Severity:** Medium
- **Current:**
  ```r
  investment_rate_primary = winsorize_finite(investment_rate_change)
  ```
  The helper defaults to 0.5/99.5 percent tails, but neither the variable name nor
  model metadata records this transformation, and the raw-rate model is not run.
- **Proposed fix:** Rename the outcome to identify winsorization, store the exact
  cutoffs and realized bounds in metadata, and include the raw consecutive-year
  rate as a prespecified robustness model (or justify why it is excluded).
- **Rationale:** This changes the estimand and must be visible in the release.

## Checklist Summary

| Category | Pass | Issues |
|---|---|---:|
| Structure & headers | Yes | 0 |
| Parsing / basic runtime | Yes | 0 |
| fixest API | Partial | 2 |
| Model schedule | No | 3 |
| Exit Six/Four sample equality | Partial | 2 |
| 10pp target scaling | Yes | 0 |
| Event/reference construction | Partial | 2 |
| Pretrend/cross-path tests | Partial | 1 |
| Multiple-testing families | No | 1 |
| Transformations | Partial | 2 |
| Row identifiers | Partial | 1 |
| Resume safety | No | 1 |
| Memory management | No | 1 |
| Transactional publication | Partial | 1 |

## Positive findings

- Both scripts parse, and no regression output/work directory currently exists.
- All treatment interactions use explicit `_10pp` target columns.
- The main fixed effects and city clustering match the approved primary design.
- Event terms use actual available years and omit 2005 when it is present.
- Wald tests use the full clustered covariance matrix rather than independent-
  coefficient approximations.
- Exit Six/Four models are fitted from the same eligible rows and their actual
  fixest observation IDs are compared exactly within each dynamic specification.
- Outcome-specific row IDs are saved for every fitted model.
- Source/input hashes are checked again before the final one-directory rename.
- The final release directory is published by a single same-parent rename only
  after all scheduled models and aggregate assertions finish.

---

## Round 2 Review After Fixes

### Round 2 summary

- **Date:** 2026-11-10
- **Scripts reviewed:**
  - `scripts/R/i1_latest_regression_helpers.R`
  - `scripts/R/93_i1_latest_regressions.R`
  - `scripts/R/94_i1_latest_regression_verify.R`
- **Round 2 issues:** 5
- **Critical:** 1
- **High:** 1
- **Medium:** 2
- **Low:** 1
- **Gate decision:** **NOT APPROVED FOR REGRESSION**

All three current scripts parse successfully. No `.results_work` or `results`
directory exists, so no project regression has been run. Nine of the eleven
Round 1 issues are substantively closed. The memory issue is only partly closed,
and the new post-publication verifier contains a reproducible data.table scoping
error that will make every completed 114-model run fail verification and roll
back. This verifier defect is a hard pre-run blocker.

### Round 1 issue closure status

| Round 1 issue | Round 2 status | Evidence |
|---|---|---|
| 1. Exit units | Closed | All 16 exit outcomes are multiplied by 100 and labelled `percentage_points` (`93`:485-490, 217-221). |
| 2. PPML schedule/API | Closed | `cod_tons` and `so2_tons` PPML models are in the plan; estimator enters IDs; PPML uses `fixef.rm = "perfect_fit"` (`93`:136, 434-450; helper:122-134). |
| 3. Diagnostics/families | Closed | All-lead, pollutant-lead, path-lead, and cross-path tests have explicit family types and IDs (`helper`:177-214; `93`:520-549). |
| 4. Exit event schedule | Closed | All 16 outcomes receive static/event Six/Four models (`93`:104-109, 137, 492-507). |
| 5. Memory | **Partly closed** | The fit helper reduces columns and no longer creates `actual`, but `run_outcome()` first copies every source column for eligible rows (`93`:279-283). |
| 6. Exact model plan | Closed | The declared plan is unique and asserted at exactly 114 models, then matched to metadata (`93`:131-148, 556-560). |
| 7. Reference year | Closed | Dynamic designs require observed 2005 and save the reference/event years (`helper`:50-55, 228-232). |
| 8. Frozen exit rows | Closed | Exact length/set equality, unique row IDs, cross-window equality, and Six/Four fitted-sample equality are asserted (`93`:284-295, 316-321, 478-483). |
| 9. Resume safety | Closed | Runtime/package versions enter signatures and model writes use same-directory temporary files plus readback (`93`:82-88, 185-249). |
| 10. Stable hashes/verifier | **Partly closed** | Hash names are stable and rollback exists, but the verifier always errors at line 53; see Round 2 Issue 1. |
| 11. Investment rate | Closed | The winsorized outcome is explicitly named, realized bounds are sealed, and the raw rate is also estimated (`93`:90-94, 332-350, 550-555). |

### Round 2 Issue 1: Exit-sample verifier uses an invalid data.table pronoun in `i`

- **File:** `scripts/R/94_i1_latest_regression_verify.R:50-56`
- **Category:** Runtime / Transactional Publication
- **Severity:** Critical
- **Current:**
  ```r
  for (outcome in unique(exit_plan$outcome)) {
    ids <- exit_plan[
      outcome == ..outcome & dynamic == dynamic_value,
      model_id
    ]
  }
  ```
- **Observed behavior:** With the installed data.table, `..outcome` is not
  resolved in `i`; the expression errors with
  `object '..outcome' not found`. The `..` pronoun is supported for column
  selection/evaluation in `j`, not as written in this row-filter expression.
- **Proposed fix:** Give the loop value a name that cannot collide with the
  `outcome` column and refer to it normally:
  ```r
  for (outcome_name in unique(exit_plan$outcome)) {
    for (dynamic_value in c(FALSE, TRUE)) {
      ids <- exit_plan[
        outcome == outcome_name & dynamic == dynamic_value,
        model_id
      ]
      stopifnot(
        length(ids) == 2L,
        identical(samples[[ids[1L]]], samples[[ids[2L]]])
      )
    }
  }
  ```
- **Rationale:** After the producer renames `.results_work` to `results`, this
  verifier error is caught and publication is rolled back. Consequently, the
  current pipeline cannot publish a regression release even if all 114 models
  estimate successfully.

### Round 2 Issue 2: Eligible-row filtering still copies the full 96-column ASIF panel

- **File:** `scripts/R/93_i1_latest_regressions.R:279-283`
- **Category:** Runtime / Memory
- **Severity:** High
- **Current:**
  ```r
  eligible <- if (is.null(fixed_rows)) {
    data[is.finite(get(outcome))]
  } else {
    data[get(row_id) %in% fixed_rows]
  }
  ```
- **Evidence:** The sealed preferred ASIF object has 1,941,850 rows, 96 columns,
  and an in-memory size of approximately 1,304 MB. The code above materializes
  an outcome-specific row subset with all 96 columns before
  `fit_i1_model()` reduces it to the required columns at helper lines 97-110.
- **Proposed fix:** Select only the estimation columns before filtering. One
  robust pattern is to centralize the required-column calculation and pass a
  narrow table to `run_model()`:
  ```r
  needed <- unique(c(
    outcome, "SO2Target_10pp", "CODTarget_10pp", "I1", "year", "Post",
    "city", "cic2", row_id, firm_id
  ))
  narrow <- data[, ..needed]
  eligible <- if (is.null(fixed_rows)) {
    narrow[is.finite(get(outcome))]
  } else {
    narrow[get(row_id) %in% fixed_rows]
  }
  ```
  Avoid making another full copy in the helper when the input is already narrow.
- **Rationale:** The earlier `actual` copy is correctly gone, and design growth
  is now limited to necessary columns, but this remaining full-width allocation
  can still add roughly a gigabyte to peak memory before fixest constructs the
  event-study design. This is a credible Windows out-of-memory failure mode.

### Round 2 Issue 3: Executed Gate 2 verifier is omitted from the code signature

- **File:** `scripts/R/93_i1_latest_regressions.R:38-52`
- **Category:** Reproducibility / Resume
- **Severity:** Medium
- **Current:** The script executes
  `scripts/R/92_i1_latest_gate2_verify.R` with `sys.source()`, but `code_paths`
  hashes only scripts 93, 94, the regression helper, and the shared helper.
- **Proposed fix:** Add the executed verifier to the sealed code set:
  ```r
  code_paths <- c(
    "scripts/R/92_i1_latest_gate2_verify.R",
    "scripts/R/93_i1_latest_regressions.R",
    "scripts/R/94_i1_latest_regression_verify.R",
    "scripts/R/i1_latest_regression_helpers.R",
    "scripts/R/i1_latest_helpers.R"
  )
  ```
- **Rationale:** Changing an executed precondition check should invalidate the
  resume signature and be recorded in the release manifest. The current
  signature does not fully describe the code that authorized the run.

### Round 2 Issue 4: The verifier does not enforce exact artifact cardinality

- **File:** `scripts/R/94_i1_latest_regression_verify.R:24-47`
- **Category:** Verification / RDS Pattern
- **Severity:** Medium
- **Current:** Model paths are reconstructed only from entries already present
  in `manifest$model_md5`. The verifier checks metadata and plan counts but does
  not assert 114 model hashes/files, unique sample names, exactly 114 sample
  lists, or absence of unmanifested model files.
- **Proposed fix:** Add exact-set and cardinality checks before reading models:
  ```r
  disk_models <- list.files(
    file.path(root, "models"), pattern = "[.]rds$", full.names = FALSE
  )
  expected_models <- paste0(metadata$model_id, ".rds")
  stopifnot(
    length(manifest$model_md5) == 114L,
    identical(sort(names(manifest$model_md5)), sort(expected_models)),
    identical(sort(disk_models), sort(expected_models)),
    length(samples) == 114L,
    !anyDuplicated(names(samples)),
    setequal(names(samples), metadata$model_id)
  )
  ```
- **Rationale:** Producer logic should create the correct set, but an independent
  verifier should prove that the release contains exactly the declared models,
  rather than trusting the manifest's own hash inventory.

### Round 2 Issue 5: Model-loop progress emits 114 console messages

- **File:** `scripts/R/93_i1_latest_regressions.R:252`
- **Category:** Console Output / Polish
- **Severity:** Low
- **Current:**
  ```r
  message("Completed ", model_id, " (N=", record$metadata$nobs, ").")
  ```
- **Proposed fix:** Emit one message per major dataset block, or record progress
  in a structured work log rather than printing once per model.
- **Rationale:** The project convention permits sparse section-level messages;
  114 iteration messages make batch logs noisy and obscure actionable warnings.

### Round 2 checklist

| Category | Pass | Round 2 issues |
|---|---|---:|
| Structure & headers | Yes | 0 |
| Console output | Partial | 1 |
| Reproducibility / resume | Partial | 1 |
| Functions | Yes | 0 |
| Domain correctness | Yes | 0 |
| fixest API | Yes | 0 |
| Exact 114-model schedule | Yes | 0 |
| Exit units and Six/Four equality | Yes | 0 |
| Event/reference construction | Yes | 0 |
| Pretrend/cross-path inference | Yes | 0 |
| Multiple-testing families | Yes | 0 |
| Transformations | Yes | 0 |
| Memory management | No | 1 |
| Transactional publication | No | 1 |
| Independent artifact verification | Partial | 1 |

### Round 2 gate conclusion

**Do not start the regressions yet.** Fix Round 2 Issue 1 before execution;
otherwise the post-publication verifier is guaranteed to fail after all models
finish. Round 2 Issue 2 should also be fixed before the large ASIF event models
to avoid unnecessary gigabyte-scale peak allocation. Issues 3-5 are smaller but
straightforward to close before sealing the release.

---

## Round 3 Final Pre-Regression Review

### Round 3 summary

- **Date:** 2026-11-10
- **Round 3 issues:** 1
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 1
- **Gate decision:** **APPROVED FOR REGRESSION**

All correctness, reproducibility, sample-integrity, memory, and publication
blockers from Rounds 1 and 2 are closed. The remaining finding is console-log
polish only and does not affect estimation or release integrity. No project
regression was run during this review, and neither `.results_work` nor `results`
exists at the time of approval.

### Round 2 closure verification

| Round 2 issue | Status | Round 3 evidence |
|---|---|---|
| 1. Invalid `..outcome` scoping | Closed | The loop now uses `outcome_name`, and the exact expression passed a targeted data.table runtime test (`94`:69-75). |
| 2. Full-width eligible-row copy | Closed | Row filtering and column projection now occur in one data.table operation using ten required columns (`93`:282-298). A targeted test confirmed that an unused source column is absent from the result. |
| 3. Script 92 omitted from signature | Closed | `92_i1_latest_gate2_verify.R` is now included in `code_paths` (`93`:47-53). |
| 4. Artifact cardinality incomplete | Closed | Both producer and verifier assert exactly 114 model files, exact model filenames, exactly 114 uniquely named sample lists, and exact RDS table inventories (`93`:595-607; `94`:24-60). |
| 5. Per-model console output | Mitigated; Low remains | Progress output is reduced from 114 messages to one per ten completed models (`93`:253-255), but it remains loop-based rather than section-based. |

### Runtime checks performed

- Parsed all three reviewed scripts successfully with R 4.5.2.
- Confirmed the corrected verifier filter returns the intended row under the
  installed data.table runtime.
- Confirmed the revised eligible-row expression returns only the declared narrow
  column set and excludes an intentionally added unused column.
- Ran synthetic helper tests only—not project regressions—for:
  - OLS static Six-path model: 6 coefficients;
  - OLS event-study Six-path model: 42 coefficients with 2005 omitted;
  - PPML static Six-path model: 6 coefficients and successful convergence.
- Confirmed the reviewed producer still declares and asserts exactly 114 unique
  model IDs.
- Confirmed no regression work or final-results directory was created.

### Round 3 Issue 1: Progress messages remain inside the model loop

- **File:** `scripts/R/93_i1_latest_regressions.R:253-255`
- **Category:** Console Output / Polish
- **Severity:** Low
- **Current:**
  ```r
  if (length(model_files) %% 10L == 0L) {
    message("Completed ", length(model_files), " of 114 scheduled models.")
  }
  ```
- **Proposed fix:** Optionally emit one message after each major dataset block or
  write structured progress state to the work directory for long-running resume
  diagnostics.
- **Rationale:** This is substantially cleaner than one message per model and is
  operationally reasonable for a long run, but the strict project convention
  asks for at most one message per major section. It is non-blocking.

### Round 3 checklist

| Category | Pass | Remaining issues |
|---|---|---:|
| Parsing / targeted runtime | Yes | 0 |
| fixest OLS and PPML API | Yes | 0 |
| Exact 114-model schedule | Yes | 0 |
| Exit percentage-point scaling | Yes | 0 |
| Exit Six/Four exact samples | Yes | 0 |
| Event-study reference construction | Yes | 0 |
| Pretrend and cross-path inference | Yes | 0 |
| Explicit multiple-testing families | Yes | 0 |
| ASIF/CESD row IDs | Yes | 0 |
| Narrow-column memory path | Yes | 0 |
| Resume signatures | Yes | 0 |
| Stable hashes and exact artifacts | Yes | 0 |
| Read-only verification and rollback | Yes | 0 |
| Console output | Partial | 1 Low |

### Round 3 gate conclusion

**APPROVED FOR REGRESSION.** The 114-model I1 pipeline is ready to run. The only
remaining observation is non-blocking console verbosity; it does not justify
delaying estimation.

---

## Round 4 Serialization Patch Review

### Round 4 summary

- **Date:** 2026-11-10
- **Scope:** Regression-cache signature serialization patch only
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0 new issues
- **Gate decision:** **APPROVED TO RESUME REGRESSION**

The first real model fit exposed a serialization property that a synthetic fit
alone could not reveal: a data.table contains an internal self-reference that is
not preserved identically by `saveRDS()` and `readRDS()`. The patch correctly
stores the path dictionary as a plain `data.frame` in the cache signature while
continuing to pass the original data.table to the estimator.

### Patch reviewed

- **File:** `scripts/R/93_i1_latest_regressions.R:186-201`
- **Current:**
  ```r
  signature <- list(
    source_signature = source_signature,
    model_id = model_id,
    outcome = outcome,
    estimator = estimator,
    dynamic = dynamic,
    # data.table's internal self-reference is intentionally not stable across
    # saveRDS/readRDS; seal a plain data.frame so exact cache checks are valid.
    paths = as.data.frame(paths),
    eligible_rows = length(data[[row_id]]),
    eligible_rows_md5 = digest(data[[row_id]], algo = "md5"),
    fixed_effects = fixed_effects
  )
  ```

### Verification performed

- The patched script parses successfully.
- Exact signature round trips passed for both the Six-path and Four-path
  dictionaries:
  `identical(readRDS(file)$signature, signature)` is `TRUE`.
- Converting the path dictionary for the signature does not mutate `paths`; the
  estimator still receives the original data.table at line 207.
- Path row order, column order, character types, and values are preserved in the
  plain-data-frame signature.
- The script's own immediate readback assertion at line 248 will now validate
  the intended stable representation.
- The code hash includes script 93, so the patch changes the source signature
  and prevents reuse of any cache produced by different code.
- The failed attempt left no publishable artifact:
  - `models/`: 0 files;
  - `tables/`: 0 files;
  - `.model_*.rds`: 0 files;
  - final `results/`: absent.

### Round 4 gate conclusion

**APPROVED TO RESUME REGRESSION.** Because `.results_work` intentionally remains
as an empty recovery directory, the next invocation must use `--resume`; a
non-resume invocation will correctly stop at the existing-work-directory guard.
No source or output cleanup is required before resuming.

---

## Round 5 Pre-Execution Review: Technical Results Report

### Round 5 summary

- **Date:** 2026-11-10
- **Scripts reviewed:**
  - `scripts/R/95_i1_latest_results_report.R`
  - `scripts/R/96_i1_latest_results_report_verify.R`
- **Total issues:** 5
- **Critical:** 0
- **High:** 2
- **Medium:** 2
- **Low:** 1
- **Gate decision:** **NOT APPROVED FOR REPORT EXECUTION**

Both scripts parse successfully, the 114-model regression release has the
expected 2,300 coefficient rows and 730 test rows, and the corrected accepted-
ASIF headline selects one explicit row with 2,492,013 observations. Most
hard-coded narrative numbers agree with the verified tables. Execution should
nevertheless wait because one headline treatment-path interpretation is wrong
and the report manifest omits four Gate 2 files that directly determine reported
sample counts.

No report script was executed. Neither `.report_work` nor the final `report`
directory existed during this review.

### Round 5 Issue 1: Employment narrative misidentifies the two raw-significant paths

- **File:** `scripts/R/95_i1_latest_results_report.R:381`
- **Category:** Domain Correctness / Numerical Claims
- **Severity:** High
- **Current:**
  ```r
  Employment is positive on the two cross-pollutant paths
  ```
- **Verified result:** The two employment coefficients with raw `p < 0.05` are:
  - `so2_C`: estimate 0.006844, raw p = 0.001893;
  - `cod_C`: estimate 0.017888, raw p = 0.044931.

  Only `so2_C` is a cross-pollutant path. The other cross path, `cod_S`, has
  estimate 0.002893 and raw p = 0.774271. Thus the prose omits the significant
  own-pollutant `cod_C` coefficient and implicitly elevates a non-significant
  `cod_S` coefficient.
- **Proposed fix:** State the paths explicitly, for example:
  ```text
  Employment is positive for SO2-target exposure in COD-only industries
  (so2_C) and COD-target exposure in COD-only industries (cod_C).
  ```
- **Rationale:** This changes the substantive interpretation of which treatment
  arm generates the employment signal. It must be corrected before publication.

### Round 5 Issue 2: Four files used for headline counts are absent from the input manifest

- **File:** `scripts/R/95_i1_latest_results_report.R:38-41, 422-429`
- **Category:** Reproducibility / Transactional Publication
- **Severity:** High
- **Current:** The HTML directly uses:
  - `asif_assignment_flow.rds`;
  - `preferred_sample_flow.rds`;
  - `replication_sample_flow.rds`;
  - `exit_sample_flow.rds`.

  None appears in `input_paths`; only `exit_window_support.rds` is sealed from
  the Gate 2 report inputs.
- **Proposed fix:** Add every output-determining flow file to `input_paths`:
  ```r
  input_paths <- c(
    metadata = file.path(result_root, "tables", "metadata.rds"),
    coefficients = file.path(result_root, "tables", "coefficients.rds"),
    tests = file.path(result_root, "tables", "tests.rds"),
    transformations = file.path(result_root, "tables", "transformations.rds"),
    regression_manifest = file.path(result_root, "manifest.rds"),
    exit_support = file.path(gate_root, "exit_window_support.rds"),
    asif_flow = file.path(gate_root, "asif_assignment_flow.rds"),
    preferred_flow = file.path(gate_root, "preferred_sample_flow.rds"),
    replication_flow = file.path(gate_root, "replication_sample_flow.rds"),
    exit_flow = file.path(gate_root, "exit_sample_flow.rds")
  )
  ```
- **Rationale:** The post-publication verifier can currently pass even if the
  source files behind four displayed sample counts change. Artifact hashes prove
  that the generated report was not altered afterward, but not which complete
  set of inputs generated it.

### Round 5 Issue 3: Narrative estimates and p-values are hard-coded without assertions

- **File:** `scripts/R/95_i1_latest_results_report.R:381, 386, 389, 393-394`
- **Category:** Domain Correctness / Error Handling
- **Severity:** Medium
- **Current:** The prose embeds values such as `-2.71%`, `-3.12%`, `-0.0526`,
  `-0.0425`, `p=0.021`, `p=0.026`, `Holm p=0.396`, `+0.0409`, and
  `Holm p=0.006` as literal strings.
- **Current-table audit:** These literals currently agree with the verified
  coefficient/test tables after the stated rounding. The path-label error in
  Issue 1 demonstrates, however, that the narrative can drift independently of
  the data while all artifact checks still pass.
- **Proposed fix:** Select each narrative result by exact keys and format the
  values from the table, or at minimum assert exact row uniqueness and rounded
  equality before constructing the HTML. Example:
  ```r
  output_cod_c <- asif_static[outcome == "ln_real_output" & path == "cod_C"]
  stopifnot(nrow(output_cod_c) == 1L)
  output_percent <- fmt_number(100 * output_cod_c$estimate, 2L)
  ```
  Apply the same pattern to named pretrend and exit claims.
- **Rationale:** A verified technical report should fail closed when underlying
  results change instead of silently retaining stale prose.

### Round 5 Issue 4: Three sample metrics rely on the last flow-table row

- **File:** `scripts/R/95_i1_latest_results_report.R:368-375`
- **Category:** Data Semantics / Error Handling
- **Severity:** Medium
- **Current:**
  ```r
  preferred_flow[.N, rows]
  replication_flow[.N, rows]
  exit_flow[.N, rows]
  ```
- **Verified current values:** The current ordering yields 1,941,850 preferred
  firm-years, 821,206 replication firm-years, and 1,346,753 exit risk origins.
  The values are numerically correct today.
- **Proposed fix:** Follow the accepted-ASIF correction and select explicit stage
  labels, then assert each match has exactly one row. The intended stages are:
  - `Retain unbalanced observed firms; no pre/post survival screen`;
  - `Confirmed observed city/industry nonmovers`;
  - `Observed 2001-2008 risk origins`.
- **Rationale:** Table ordering is presentation metadata, not a stable semantic
  key. Reordering or appending a diagnostic stage would silently change the
  headline and design-section counts.

### Round 5 Issue 5: Two unused Gate 2 objects are loaded

- **File:** `scripts/R/95_i1_latest_results_report.R:42-43`
- **Category:** Reproducibility / Polish
- **Severity:** Low
- **Current:** `target_support.rds` and `i1_industry_groups.rds` are read but
  never referenced afterward.
- **Proposed fix:** Remove the two reads until their contents are actually
  presented, or add them deliberately to the report and input manifest.
- **Rationale:** Unused reads create unnecessary failure dependencies and make
  the true report-input set harder to audit.

### Numerical-claim audit that passed

- Model/table dimensions are exactly 114 / 2,300 / 730.
- Accepted ASIF is 2,492,013 rows and the explicit stage match is unique.
- Preferred, replication, and exit-flow counts currently equal 1,941,850,
  821,206, and 1,346,753.
- Preferred ASIF has seven raw-5% static coefficients and zero Holm-5%
  coefficients.
- The stated output, sales, value-added, CESD PPML, pretrend, and five-year exit
  point estimates/p-values agree with the verified tables after rounding.
- CESD and exit statements correctly report no Holm-significant static
  coefficient.
- Registry pretrends pass in 29 of 30 outcome-window/path-model combinations;
  the only raw rejection is `admin_exit_w1` under Six (p = 0.026405,
  Holm p = 0.396081).
- The five-year combined/cancel Four-model estimates are 0.040901 and 0.040908
  percentage points with raw p-values 0.054867 and 0.032241.

### Publication and historical-comparison audit

- Work-to-final rename and verifier-triggered rollback are correctly structured.
- Artifact paths are stable and the verifier enforces the exact nine-artifact
  set plus manifest.
- Artifact, code, and declared-input hashes are recomputed from final paths.
- The current report source contains no October, November 5, 2026-11-05, or
  prior-estimate comparison. It explicitly states that no historical comparison
  is made.
- The verifier checks for both `注销` and `吊销`, four-term reporting, Holm
  language, and absence of the two explicitly forbidden English date labels.

### Round 5 gate conclusion

**NOT APPROVED FOR REPORT EXECUTION.** Correct the employment-path narrative and
seal all four flow inputs before running script 95. The key numerical findings
otherwise match the verified release, and the transactional publication design
is sound once the full input set is hashed.

---

## Round 6 Final Pre-Execution Review: Technical Results Report

### Round 6 summary

- **Date:** 2026-11-10
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0 new issues
- **Gate decision:** **APPROVED FOR REPORT EXECUTION**

Both scripts parse successfully, all five Round 5 issues are closed, and the
new exact-row narrative guards pass against the verified regression release.
No project report was executed, and neither `.report_work` nor the final
`report` directory exists at the time of approval.

### Round 5 closure verification

| Round 5 issue | Status | Round 6 evidence |
|---|---|---|
| 1. Employment paths misstated | Closed | The prose now names SO2-target×COD-only and COD-target×COD-only; `setequal()` guards the raw-significant paths as exactly `so2_C` and `cod_C` (`95`:344-345, 373-374, 453). |
| 2. Four flow inputs unsealed | Closed | All four assignment/sample-flow RDS files now enter `input_paths` and therefore `input_md5` (`95`:494-507). |
| 3. Narrative values hard-coded | Closed | Named rows are selected through `one_row()`, claim directions/thresholds are asserted, and displayed estimates/p-values are formatted from the selected table values (`95`:316-388, 453, 458, 461, 465-466). |
| 4. Last-row flow semantics | Closed | Accepted, preferred, replication, and exit metrics use exact stage labels and require one row (`95`:316-333). |
| 5. Unused Gate 2 inputs | Closed | The unused target-support and I1-group reads were removed; every remaining Gate 2 object is used and hashed. |

### Claim and runtime checks performed

- Parsed scripts 95 and 96 successfully with R 4.5.2.
- Reproduced every new `one_row()` selection against the verified tables; all
  selected exactly one row.
- Reproduced every new narrative `stopifnot()` condition successfully.
- Confirmed explicit stage counts:
  - accepted ASIF: 2,492,013 rows;
  - preferred sample: 1,941,850 rows;
  - replication sample: 821,206 rows;
  - exit risk origins: 1,346,753 rows.
- Confirmed dynamically formatted narrative values:
  - ASIF output `cod_C`: -2.713774 percent on the coefficient-times-100 scale;
  - ASIF sales `cod_C`: -3.120961 percent;
  - ASIF value added `cod_C`: -0.052632 asinh units;
  - CESD PPML SO2 `so2_B`: -0.042539, raw p = 0.023327;
  - fixed-capital pretrend: raw p = 0.020775, Holm p = 0.103875;
  - one-year combined-exit Six pretrend: raw p = 0.026405,
    Holm p = 0.396081;
  - five-year cancellation/combined Four estimates: 0.040908 and 0.040901
    percentage points;
  - disappearance Six pretrend: Holm p = 0.006031.
- Confirmed the ASIF pass-label sentence is generated from the four current
  non-rejections: output, sales, value added, and raw investment rate.
- Confirmed no forbidden October, November 5, or 2026-11-05 comparison appears
  in the report source.

### Publication verification

- Work-to-final transactional rename and rollback remain correct.
- The verifier still enforces the exact nine-artifact inventory plus manifest.
- Artifact, code, and the now-complete input hashes are recomputed from final
  paths.
- The read-only verifier checks model/table counts, content hashes, required
  status labels (`注销`, `吊销`), four-term and Holm reporting, and the declared
  absence of historical-estimate comparisons.

### Round 6 gate conclusion

**APPROVED FOR REPORT EXECUTION.** The presentation scripts are numerically
consistent with the verified 114-model release, use stable semantic selectors,
seal every output-determining input, and retain transactional publication with
exact artifact verification.

---

## Round 7 Windows Dependency-Loading Patch Review

### Round 7 summary

- **Date:** 2026-11-10
- **Scope:** Script 95 startup dependencies and sealed-verifier compatibility
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0 new issues
- **Gate decision:** **APPROVED FOR REPORT EXECUTION**

The report's preflight sources the sealed regression verifier before generating
any artifact. Under the current Windows R 4.5.2 user-library configuration,
`packageVersion("digest")` and `packageVersion("fixest")` were not discoverable
until those namespaces were loaded. The patch correctly loads the two packages
alongside data.table before verifier 94 is sourced.

### Patch reviewed

- **File:** `scripts/R/95_i1_latest_results_report.R:13-19`
- **Current:**
  ```r
  suppressPackageStartupMessages({
    library(data.table)
    # The sealed regression verifier records these package versions. On the
    # Windows user library, packageVersion() requires the namespaces to be loaded.
    library(digest)
    library(fixest)
  })
  ```

### Verification performed

- Scripts 95 and 96 parse successfully.
- The patched startup resolves the exact installed versions used by the sealed
  regression release:
  - data.table 1.18.2.1;
  - digest 0.6.39;
  - fixest 0.14.0.
- With those namespaces loaded, `sys.source()` of
  `scripts/R/94_i1_latest_regression_verify.R` completed successfully and
  reported: `Regression release verification passed: 114 models.`
- Loading digest and fixest has no effect on the report's table selection,
  narrative assertions, plotting logic, hash inventory, or publication paths.
- Script 95 remains in the report `code_md5`, so the dependency change is sealed
  in the eventual report manifest.
- The prior failed attempt left no report payload: `.report_work` and final
  `report` were both absent during this review.

### Round 7 gate conclusion

**APPROVED FOR REPORT EXECUTION.** The startup dependency patch is necessary,
minimal, and verified against the complete sealed regression release. It closes
the Windows user-library failure without changing any research result or report
claim.
