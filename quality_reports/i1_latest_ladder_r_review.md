# R Code Review: I1 Latest Industry-Ladder Extension
**Date:** 2026-11-11  
**Reviewer:** r-reviewer agent

## Summary

- **Scripts reviewed:**
  - `scripts/R/97_i1_latest_ladder_estimate.R`
  - `scripts/R/98_i1_latest_ladder_verify.R`
  - `scripts/R/99_i1_latest_ladder_report.R`
- **Round 1 issues:** 12
- **Round 2 remaining issues:** 0
- **Round 3 remaining issues:** 0
- **Round 4 remaining issues:** 0
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0
- **Latest gate decision:** **APPROVED FOR ESTIMATION**

> The detailed issues below preserve the Round 1 audit trail. All 12 are closed
> in the current source; see the Round 2 section at the end of this report.

Round 1 found that the core estimands were correctly encoded: the six pooled
ladder arms matched the approved SO2/COD populations, the exact 194-model
arithmetic was correct, all 44 restricted-four models pointed to existing sealed
full-six IDs, and synthetic OLS and PPML fits succeeded for every ladder arm. It
did not approve execution because several prespecified inference, diagnostic,
verification and report outputs were absent. Those findings are retained below
as the historical audit trail and are all closed in Round 2.

No project regression or report script was run. Neither
`.ladder_events_windows_work` nor `ladder_events_windows` was created by this
review.

## Review evidence

### Model schedule

The plan expands exactly as follows:

| Block | Ladder static | Four static | Four event | Total |
|---|---:|---:|---:|---:|
| ASIF preferred OLS: 9 outcomes | 54 | 9 | 9 | 72 |
| CESD base OLS: 10 outcomes | 60 | 10 | 10 | 80 |
| CESD zero-to-missing OLS: 4 outcomes | 24 | 4 | 0 | 28 |
| CESD base PPML: 2 outcomes | 12 | 2 | 0 | 14 |
| **Total** | **150** | **25** | **19** | **194** |

There are 44 unique Joint/Four models and 44 unique sealed full-six reference
IDs. Every reference ID exists in the 114-model base plan.

### Six ladder arms

| Arm | Included groups | Focal groups | Comparison |
|---|---|---|---|
| SO2 broad | S+B+C+N | S+B | C+N |
| COD broad | C+B+S+N | C+B | S+N |
| SO2 remove-other | S+B+N | S+B | N |
| COD remove-other | C+B+N | C+B | N |
| SO2 exclusive | S+N | S | N |
| COD exclusive | C+N | C | N |

These definitions match the approved plan. A synthetic panel with the production
fixed effects, target scaling, all four I1 groups, eight years and 24 city
clusters successfully estimated all six arms under both OLS and PPML. Each fit
returned one finite pooled coefficient, positive standard error, the intended
group support, and PPML convergence.

### Other targeted checks

- All three scripts parse successfully with R 4.5.2.
- All 44 full-six restriction matrices could be constructed from the sealed
  model records. The current omitted-path and both-equals-exclusive Wald tests
  were finite and full rank for every static/event reference.
- The sealed data currently satisfy exact W1-W5 row equality and binary outcome
  nesting for combined, 注销 and 吊销 endpoints; this was checked read-only against
  `exit_risk_panel.rds`, `exit_estimation_rows.rds`, and the 114-model samples.
- Outcome transformations, the structural 2004 output gap, 10pp targets, 2005
  reference year, fixed effects, city clustering and small-sample correction are
  carried over consistently.
- Per-fit inputs are narrowed before estimation, model files are written
  atomically, signatures use serialization-stable data frames, and explicit
  garbage collection limits peak memory. Retaining exact sample-row vectors for
  all 194 records is sizable but proportionate to the audit requirement.

## Script 97: Estimation

### Issue 1: Prespecified retained-slopes joint-zero test is missing

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:661-718`
- **Category:** Domain Correctness / Inference
- **Severity:** High
- **Current:** For each full-six reference, the code constructs only:
  ```r
  test = "omitted_cross_paths_zero"
  test = "both_equals_exclusive"
  ```
  There is no test that all four retained paths are jointly zero, statically or
  dynamically.
- **Proposed fix:** Construct a third restriction matrix from full-six terms with
  paths `so2_S`, `so2_B`, `cod_C`, and `cod_B`, using every supported event year
  for dynamic models, and pass it to `test_linear_restriction()`:
  ```r
  retained_terms <- full_record$term_map[
    path %chin% c("so2_S", "so2_B", "cod_C", "cod_B"), term
  ]
  retained_matrix <- identity_matrix[retained_terms, , drop = FALSE]
  ```
  Save it as `test = "retained_paths_zero"`, include its Holm family, and assert
  one such row for every Joint model.
- **Rationale:** The approved inference plan explicitly requires a finite-cluster
  Wald test of all retained slopes jointly zero. Individual coefficient p-values
  are not a substitute.

### Issue 2: Residualized-design rank and conditioning diagnostics are absent

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:298-323, 395-408`
- **Category:** Domain Correctness / Diagnostics
- **Severity:** High
- **Current:** Metadata records term counts, fixed-effect row losses and within
  R-squared, and estimation stops on dropped coefficients. It does not save the
  prespecified within-fixed-effect design rank, singular values, or condition
  number for ladder or restricted-four regressors.
- **Proposed fix:** Residualize each model's treatment columns against the frozen
  fixed effects on the actual estimation sample, save at least `design_rank`,
  `design_columns`, `smallest_singular_value`, and `condition_number`, and assert
  full rank. Add a diagnostic RDS/CSV table and verifier checks. For PPML, report
  diagnostics on the final perfect-fit sample.
- **Rationale:** A coefficient surviving fixest's collinearity screen does not
  quantify weak within-design support. The approved quality gate specifically
  requires rank/conditioning diagnostics.

### Issue 3: PPML perfect-fit removals are not explicitly identified

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:244-256, 304-322, 380-399`
- **Category:** Domain Correctness / Diagnostics
- **Severity:** Medium
- **Current:** PPML correctly uses `fixef.rm = "perfect_fit"`, and metadata saves
  the generic `fixed_effect_rows_removed`. The output does not separately name or
  report PPML perfect-fit removals, even though the approved plan requires this
  diagnostic and does not impose OLS sample equality on PPML.
- **Proposed fix:** Add `perfect_fit_rows_removed` for PPML, zero/NA as appropriate
  for OLS, and expose full-six/four PPML row-count/set differences in a dedicated
  diagnostic table and report note.
- **Rationale:** PPML estimates may use different rows after changing the
  regressors. Users need an explicit diagnostic rather than inferring it from a
  generic row-loss field.

### Issue 4: Comparison and restriction coverage is not asserted exactly

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:580-742, 750-762`
- **Category:** Error Handling / Completeness
- **Severity:** High
- **Current:** The producer asserts 194 model records but does not assert the
  exact number or keys of `sample_contracts`, `retained_comparisons`, or
  `restriction_tests`. A failed merge or omitted loop entry can therefore
  publish an incomplete comparison release.
- **Proposed fix:** Assert exact key coverage derived from `model_plan`. Under the
  current design, the expected counts are:
  ```r
  stopifnot(
    nrow(sample_contracts) == 44L,
    uniqueN(sample_contracts$model_id) == 44L,
    nrow(retained_comparisons) == 656L,
    uniqueN(retained_comparisons$model_id) == 44L,
    nrow(restriction_tests) == 88L, # 132 after adding Issue 1's third test
    uniqueN(restriction_tests$model_id) == 44L
  )
  ```
  Also assert exact term-key equality between each Four record and its retained
  comparison rows.
- **Rationale:** `rbindlist()` and `merge()` can return valid but incomplete
  tables without an error. Completeness is part of the predeclared estimand.

## Script 98: Independent verifier

### Issue 5: EXIT nesting is claimed but never checked, and its inputs are unsealed

- **File:** `scripts/R/98_i1_latest_ladder_verify.R:97-121`
- **Category:** Domain Correctness / Reproducibility
- **Severity:** High
- **Current:** The comment says W1-W5 outcomes “must remain nested,” but the code
  checks only:
  - equality of the five `exit_estimation_rows` vectors within component; and
  - equality of the five fitted sample vectors within specification/dynamic form.

  It never reads outcome values or checks `W1 <= W2 <= ... <= W5`. Moreover,
  `exit_estimation_rows.rds` is read by the verifier but is not included in the
  extension manifest's `input_md5`.
- **Proposed fix:** Seal `exit_risk_panel.rds`, `exit_estimation_rows.rds`, and
  `exit_window_support.rds` as inputs. Read the exit-risk panel and assert, for
  every component and common finite row:
  ```r
  all(w1 <= w2 & w2 <= w3 & w3 <= w4 & w4 <= w5)
  ```
  Retain the existing exact row/order checks.
- **Rationale:** The report explicitly interprets shorter windows as later events
  being recoded to zero. Sample equality alone cannot establish that nesting.

### Issue 6: Verifier checks permit vacuous or incomplete scientific tables

- **File:** `scripts/R/98_i1_latest_ladder_verify.R:49-80`
- **Category:** Verification / Completeness
- **Severity:** High
- **Current:** Checks such as
  ```r
  all(restrictions$restrictions > 0L)
  all(is.finite(comparisons$full_estimate))
  ```
  are true for zero-row tables. The verifier does not assert exact model-key
  coverage or expected counts for contracts, comparisons, restrictions,
  coefficients, or tests.
- **Proposed fix:** Independently derive expected keys/counts from `plan` and
  enforce them. With the current design before Issue 1 is added:
  - coefficients: 806 rows;
  - model tests: 252 rows;
  - sample contracts: 44 rows;
  - retained comparisons: 656 rows;
  - restriction-test result rows: 88 (two per Joint model);
  - unique full-reference files: 44.

  After adding the retained-path test, require 132 restriction rows. Assert
  uniqueness of the appropriate compound keys, not only row counts.
- **Rationale:** An independent verifier must prove schedule completeness rather
  than validate only whatever rows happen to exist.

### Issue 7: Exact artifact verification excludes published CSV tables

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:774-794`; `scripts/R/98_i1_latest_ladder_verify.R:27-40, 63-66`
- **Category:** RDS / Transactional Publication
- **Severity:** Medium
- **Current:** Script 97 writes eight RDS and eight CSV tables, but the manifest
  and verifier hash/check only the RDS files. Missing, stale, or extra CSV files
  do not affect verification. The verifier also trusts the manifest's
  full-reference inventory rather than matching it to the plan's exact 44 IDs.
- **Proposed fix:** Add CSV hashes or a unified stable-relative artifact manifest;
  assert exact RDS and CSV inventories and exact equality between full-reference
  filenames and `unique(plan[model_type == "Joint", full_reference_id])`.
- **Rationale:** CSVs are declared release outputs and inputs to downstream human
  review. Exact publication should cover them too.

## Script 99: Report and plots

### Issue 8: Required event/pretrend tests are omitted from downloadable report tables

- **File:** `scripts/R/99_i1_latest_ladder_report.R:408-453, 530-542`
- **Category:** Domain Correctness / Reporting
- **Severity:** High
- **Current:** `report_tables` omits the extension `tests` table entirely.
  `exit_window_pretrends` filters base tests to `test == "pre_all"`, so it omits
  pollutant- and path-level lead tests. Nevertheless the HTML says “pretrend
  tests are in the downloadable tables.”
- **Proposed fix:** Export:
  - all Four-model `pre_all`, `pre_SO2`, `pre_COD`, and `pre_path_*` tests with
    raw and Holm p-values;
  - EXIT all-lead, pollutant-lead, and path-lead tests for every W1-W5 and
    Six/Four specification;
  - the retained-path, omitted-path, and equality restriction families.

  Keep a separate `pre_all` subset for the existing overview plot.
- **Rationale:** The approved plan explicitly requires all-lead,
  pollutant-lead, and path-lead diagnostics. Omitting them from the report bundle
  hides the main dynamic-identification evidence.

### Issue 9: Report provenance does not seal `exit_window_support.rds`

- **File:** `scripts/R/99_i1_latest_ladder_report.R:49, 559-590`
- **Category:** Reproducibility / Transactional Publication
- **Severity:** High
- **Current:** EXIT counts and capture shares are generated from
  `exit_window_support.rds`, but the report manifest stores only the extension
  manifest hash and artifact hashes. The extension manifest does not hash this
  support file. The report can therefore verify after the support input changes
  without recording which input generated its numbers.
- **Proposed fix:** Include a complete named `input_md5` in the report manifest,
  at minimum covering the extension manifest, all directly read extension/base
  tables, and `exit_window_support.rds`. Recompute it after publication. Ideally
  add the three EXIT files to the extension manifest as described in Issue 5.
- **Rationale:** Artifact hashes establish post-generation integrity, not full
  scientific provenance.

### Issue 10: Planned EXIT rates and W5-relative coefficient changes are absent

- **File:** `scripts/R/99_i1_latest_ladder_report.R:341-406, 442-453`
- **Category:** Domain Correctness / Reporting
- **Severity:** Medium
- **Current:** `exit_counts` computes `capture_vs_w5` but no event rate. The
  static coefficient table/figures show windows but do not save the planned
  descriptive `estimate_change_from_w5`.
- **Proposed fix:** Add:
  ```r
  exit_counts[, event_rate := events / transitions]
  exit_static[, estimate_change_from_w5 :=
    estimate - estimate[window == 5L],
    by = .(component, path_model, path)]
  ```
  Export and label both fields, with the existing warning that these are not
  formal cross-window difference tests.
- **Rationale:** These are prespecified descriptive outputs and are central to
  the confirmation-window comparison.

### Issue 11: Expected plot/artifact schedule is not asserted

- **File:** `scripts/R/99_i1_latest_ladder_report.R:231-339, 548-595`
- **Category:** Figures / Verification
- **Severity:** Medium
- **Current:** The event loop silently executes `next` when a key lacks Six or
  Four data. `artifact_files` is then built from whatever figures happened to be
  generated, so final verification accepts an incomplete report. Required text
  is checked against the in-memory `html` string instead of rereading the
  published HTML file.
- **Proposed fix:** Derive and assert the expected key/artifact inventory before
  publication. Under the current plan there should be:
  - 35 full-six/four event-study keys;
  - 4 ladder figure stems;
  - 5 EXIT figure stems;
  - 44 total figure stems and 88 PNG/PDF files;
  - 9 report tables in both RDS and CSV form;
  - 108 total report artifacts including HTML and bundle.

  Replace `next` with a failure for an expected key, assert unique stems, and
  reread `final_root/results.html` for content checks.
- **Rationale:** A manifest constructed from observed outputs is internally
  consistent even when planned figures are missing.

### Issue 12: Helper documentation and console progress do not meet project polish standards

- **File:** `scripts/R/97_i1_latest_ladder_estimate.R:503-535`; `scripts/R/99_i1_latest_ladder_report.R:59-149, 194-229, 284-310`
- **Category:** Functions / Console / Polish
- **Severity:** Low
- **Current:** Script 97 emits progress from inside all three model loops. In
  script 99, nontrivial helpers such as `theme_custom()`, `save_figure()`,
  `html_table()`, `make_ladder_plot()`, and `make_event_plot()` have no roxygen-
  style parameter/return documentation.
- **Proposed fix:** Emit one structured message per major dataset block rather
  than loop progress, and add concise roxygen blocks documenting expected input
  columns, units, output paths, and whether each helper mutates its input.
- **Rationale:** The project convention requires nontrivial functions to be
  documented. This is non-blocking after the scientific issues are fixed.

## Checklist Summary

| Category | Pass | Issues |
|---|---|---:|
| Structure & headers | Yes | 0 |
| Console output | Partial | 1 Low |
| Reproducibility / resume signatures | Partial | 2 |
| Function design/documentation | Partial | 1 |
| Ladder domain correctness | Yes | 0 |
| Exact 194-model schedule | Yes | 0 |
| Full-six reference IDs | Yes | 0 |
| OLS Six/Four sample equality | Yes | 0 |
| PPML estimator handling | Partial | 1 |
| Event restriction tests | No | 2 |
| Rank/conditioning diagnostics | No | 1 |
| data.table scoping/runtime | Yes | 0 |
| Memory management | Yes | 0 |
| EXIT W1-W5 equality | Yes | 0 |
| EXIT W1-W5 nesting verification | No | 1 |
| Exact extension artifacts | Partial | 2 |
| Report plots/HTML | No | 4 |
| Historical-comparison boundary | Yes | 0 |

## Positive findings

- Estimation reuses the sealed Gate 2 and 114-model verifiers before loading the
  large panels.
- The ladder group populations and focal definitions exactly match the approved
  plan; stage-to-stage changes are correctly described as estimand changes.
- ASIF and CESD outcome construction matches the sealed release, including the
  structural output gap and frozen investment-rate bounds.
- PPML uses nonnegative outcomes, `fixef.rm = "perfect_fit"`, convergence checks,
  and separate estimator IDs/families.
- Every new model has a serialization-stable resume signature, candidate-row
  digest, atomic sibling temporary write, and exact readback check.
- Existing full-six model files are read only and individually hashed.
- OLS full-six/four actual-row order and set equality is enforced for every Joint
  model.
- The current full-six omitted-path and both-equals-exclusive restriction
  matrices are correctly formed and full rank on all 44 references.
- Figure code uses the project palette, custom theme, explicit dimensions,
  transparent backgrounds, city-clustered intervals, and clear Six/Four labels.
- The HTML correctly warns that ladder movement changes the estimand and that
  separate-model significance is not a cross-window difference test.

## Round 1 gate conclusion (superseded)

**NOT APPROVED FOR ESTIMATION.** Close the High-severity inference,
verification, EXIT-nesting, and report-provenance gaps before starting any of
the 194 fits. The model schedule and core estimation formulas are sound, so the
required changes are chiefly completeness and fail-closed verification work,
not a redesign of the ladder estimands.

---

## Round 2 pre-estimation review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `97_i1_latest_ladder_estimate.R` — MD5
  `EDC323506F36D5967EBDE0E0D3725BC0`
- `98_i1_latest_ladder_verify.R` — MD5
  `72903E635A80982111A61F69CA92ABBC`
- `99_i1_latest_ladder_report.R` — MD5
  `207214F267A92490FE346A999FCFD71D`

### Round 2 summary

- **Prior issues closed:** 12 of 12
- **Remaining Critical:** 0
- **Remaining High:** 0
- **Remaining Medium:** 0
- **Remaining Low:** 0
- **Gate decision:** **APPROVED FOR ESTIMATION**

The current scripts implement the prespecified 194-fit extension and now fail
closed on model, coefficient, test, design, contract, comparison, restriction,
reference-model, table, figure and report-artifact completeness. No project
regression or report was executed during this review.

### Closure of Round 1 findings

| Round 1 issue | Status | Current evidence |
|---|---|---|
| 1. Retained-slopes joint-zero test | Closed | Script 97 constructs `retained_matrix` from all four retained paths and emits `retained_paths_zero` for every one of the 44 Joint references. |
| 2. Residualized-design diagnostics | Closed | `diagnose_design()` uses the fitted OLS/PPML Hessian, standardizes the residualized Gram matrix, and records columns, rank, smallest singular value, condition number and maximum absolute correlation for all 194 fits. Full rank and finite positive diagnostics are enforced by producer and verifier. |
| 3. PPML perfect-fit removals | Closed | Every fit records `perfect_fit_rows_removed`; the two PPML Six/Four contracts record row counts, set/order equality, full/four removals and their difference without imposing an OLS-style equality condition. |
| 4. Producer coverage assertions | Closed | Script 97 requires exactly 806 coefficient rows, 252 model-test rows, 194 design rows, 44 contracts, 656 retained comparisons and 132 restriction rows, with model coverage and exact term-key checks. |
| 5. EXIT nesting and sealing | Closed | The extension input signature seals the exit-risk panel, estimation-row map and support table. Script 98 verifies binary values, exact row vectors, `W1 <= ... <= W5`, event counts against sealed support, and fitted-row equality for Six/Four static/event specifications. |
| 6. Vacuous verifier checks | Closed | Script 98 independently requires exact row cardinalities, unique compound keys, exact model coverage and all three restriction names. Empty or partial tables can no longer pass. |
| 7. CSV/reference inventory | Closed | The manifest hashes all nine RDS tables and all nine CSV tables separately. The verifier checks exact disk inventories and matches the 44 reference filenames exactly to the Joint plan. |
| 8. Event/pretrend exports | Closed | The report exports Four `pre_all`, pollutant and path lead tests, plus all corresponding EXIT window lead tests; raw and Holm-adjusted p-values remain in the exported tables. |
| 9. Report input provenance | Closed | Every object directly read by script 99 is represented in `report_input_md5`, including the sealed exit-window support input; final verification recomputes these hashes. |
| 10. EXIT rates and W5 deltas | Closed | Exported EXIT tables include `event_rate`, `capture_vs_w5`, and path-specific `estimate_change_from_w5`, with the correct descriptive-inference warning. |
| 11. Plot/artifact schedule | Closed | Script 99 requires 35 event keys, 44 unique figure stems, 88 PNG/PDF files, 12 RDS/CSV table pairs and exactly 114 pre-manifest artifacts; it then rereads the published HTML and verifies the exact final-path inventory and hashes. |
| 12. Documentation/progress hygiene | Closed | Nontrivial helpers now have roxygen documentation and estimation progress is limited to one message per major ASIF/CESD block. |

### Round 2 targeted tests

- All three scripts parsed successfully under R 4.5.2.
- A synthetic balanced panel exercised the current `fit_joint_extension()` and
  `fit_ladder_binary()` implementations for OLS static, OLS event, PPML static
  and a pooled ladder model. The expected 4, 28, 4 and 1 coefficient rows were
  produced, the expected static/event test rows were produced, PPML converged,
  and every new Hessian diagnostic reported full rank.
- All 44 sealed full-six references were loaded read-only. The omitted-cross,
  both-equals-exclusive and retained-path restriction matrices were full rank
  and returned finite p-values, yielding the required 132 tests.
- The exact EXIT verification block was run read-only against the sealed risk
  panel, row map, support table, base plan and base samples. It passed all three
  status definitions (`admin`, `cancel`, `revoke`), all five windows, and both
  Six/Four static/event row contracts.
- Static inspection confirms the exact 194-model decomposition remains
  ASIF 72 / CESD base OLS 80 / CESD zero-to-missing 28 / CESD PPML 14. The six
  ladder arms, 10pp target units, 2005 event reference, estimator-specific
  fixed-effect handling, city clustering and finite-cluster Wald inference are
  unchanged and correctly encoded.
- Resume signatures seal code, direct inputs, runtime versions, exact plan rows
  and candidate-row digests. Per-model writes use sibling temporary files and
  readback; release and report publication both have rollback-capable final-path
  verification.
- Neither `.ladder_events_windows_work` nor `ladder_events_windows` existed
  before or after the review. No output or report directory was created.

### Round 2 checklist

| Category | Pass | Remaining issues |
|---|---|---:|
| Structure and headers | Yes | 0 |
| Console output | Yes | 0 |
| Reproducibility and resume | Yes | 0 |
| Function design/documentation | Yes | 0 |
| Six ladder arms/domain correctness | Yes | 0 |
| Exact 194-model schedule | Yes | 0 |
| Full-six reference IDs/restrictions | Yes | 0 |
| OLS sample equality | Yes | 0 |
| PPML perfect-fit handling | Yes | 0 |
| Event/reference/pretrend construction | Yes | 0 |
| Rank and conditioning diagnostics | Yes | 0 |
| Multiple-testing families | Yes | 0 |
| EXIT W1-W5 equality and nesting | Yes | 0 |
| Exact extension artifacts | Yes | 0 |
| Report figures/tables/HTML | Yes | 0 |
| Transactional publication | Yes | 0 |

### Final Round 2 gate

**APPROVED FOR ESTIMATION.** The current source closes all Round 1 blockers and
the prescribed partial tests pass. This approval covers starting script 97; the
194-fit run must still finish without warnings, satisfy the embedded exact-count
assertions, and pass script 98 before script 99 is executed.

---

## Round 3 focused provenance and plotting review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `97_i1_latest_ladder_estimate.R` — MD5
  `3D3B2FBB63D51DCE10101106CCFA7177`
- `99_i1_latest_ladder_report.R` — MD5
  `B8B0DF360DE5A4F306039452851F4130`

### Round 3 summary

- **Remaining Critical:** 0
- **Remaining High:** 0
- **Remaining Medium:** 0
- **Remaining Low:** 0
- **Gate decision:** **APPROVED**

### Focused findings

1. **Estimator provenance is correctly scoped.** Script 97's `code_paths`
   contains the estimator itself, the independent extension verifier, and both
   helper files:

   ```r
   code_paths <- c(
     "scripts/R/97_i1_latest_ladder_estimate.R",
     "scripts/R/98_i1_latest_ladder_verify.R",
     "scripts/R/i1_latest_regression_helpers.R",
     "scripts/R/i1_latest_helpers.R"
   )
   ```

   Report-only script 99 is no longer included, so a presentation-only change
   cannot invalidate or change resume signatures for the 194 scientific fits.
   Reinserting only the removed script-99 line into the current bytes reproduced
   the exact Round 2 script-97 MD5
   `EDC323506F36D5967EBDE0E0D3725BC0`. This establishes that no other estimator,
   schedule, transformation, inference, resume or publication logic changed.

2. **Report code is independently sealed.** Script 99 writes
   `report_code_md5 = tools::md5sum("scripts/R/99_i1_latest_ladder_report.R")`
   into its report manifest. After atomic publication, the final-path verifier
   recomputes that hash from the stored path and requires exact equality before
   accepting the report. This cleanly separates scientific-model provenance
   from presentation-code provenance.

3. **The horizontal interval replacement is valid.** The ladder plot now uses
   `geom_errorbar()` with `xmin`/`xmax` and explicit `orientation = "y"`.
   A minimal test using the installed ggplot2 version successfully built the
   layer, preserved both horizontal endpoints, and rendered a transparent PDF
   without warnings. This is the supported orientation-explicit replacement for
   the superseded `geom_errorbarh()` call and does not alter plotted estimates or
   confidence limits.

4. **Plot text is English while exact legal statuses remain auditable.** All
   EXIT titles, legends and facets use `component_plot_labels` with
   “Administrative exit: cancellation or revocation,” “Cancellation,” and
   “Revocation.” The Chinese strings therefore do not reach the PDF plotting
   devices. Exact normalized statuses `注销` and `吊销` remain in the exported
   table columns through `component_label`, and the HTML explicitly states the
   combined endpoint and separately reports both components. Final HTML
   verification still asserts that both exact strings are present.

5. **No scientific model or results logic changed.** Reversing only the focused
   report edits—error-bar geometry, English plot-label columns, the explanatory
   HTML sentence, and report-code hash fields/check—reproduced the exact Round 2
   script-99 MD5 `207214F267A92490FE346A999FCFD71D`. Thus coefficient selection,
   W1–W5 deltas and event rates, test selection, table contents, artifact counts,
   and all model-derived results logic remain unchanged. Both current scripts
   also parse successfully.

No project estimator or report was executed. The graphics check used only a
synthetic two-row data frame and a temporary PDF, which was removed immediately.
This review created no project output directory. The final
`ladder_events_windows` directory appeared during the review from concurrent
work by another agent and was not read or used for this focused source gate.

### Final Round 3 gate

**APPROVED.** The provenance separation is correct, the report is independently
code-sealed, the ggplot orientation change is valid, and the English-only plot
labels remove the Chinese PDF-font exposure without weakening exact status
reporting. No revision is required before estimation.

---

## Round 4 report-only visual QA review

**Review date:** 2026-11-11  
**Source reviewed:** `scripts/R/99_i1_latest_ladder_report.R`  
**MD5:** `403D20A67F9471640C744093C4953465`

### Round 4 summary

- **Remaining issues:** 0
- **Gate decision:** **APPROVED**

The visual QA patch is limited to three presentation constants:

- the static ladder facet layout changes from three columns to two;
- ASIF ladder figure height changes from 12 to 15.5 inches;
- CESD ladder figure height changes from 13 to 15.5 inches.

Reversing exactly those three changes in memory reproduced the approved Round 3
MD5 `B8B0DF360DE5A4F306039452851F4130`. Therefore no coefficient selection,
transformation, model/test filtering, table construction, figure data, numerical
claim, artifact inventory or transactional-publication logic changed. The
current script parses successfully.

The existing report provenance remains correct: script 99 records its current
source hash in `report_code_md5`, then recomputes and requires the same hash from
the published manifest during final-path verification. The new layout and
dimensions will therefore be sealed in the regenerated report release.

### Final Round 4 gate

**APPROVED.** This is a report-only readability improvement with no scientific
or results change. No R-source revision is required.
