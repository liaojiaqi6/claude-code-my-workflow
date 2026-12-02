# R Code Review: I1 ASIF Strict-2004 Results

**Date:** 2026-11-12  
**Reviewer:** r-reviewer agent  
**Scripts:** `scripts/R/102_i1_asif_strict_2004_estimate.R`,
`scripts/R/103_i1_asif_strict_2004_verify_results.R`  
**Current source MD5:** `82942BA7E14F7173EDF1807EDFE3DA80` (102),
`83509A46D649AFAB248B020173A4DD65` (103)  
**Round 2 source MD5:** `694016F8FDB8BF9D8F1E8B372434FB56` (102),
`CF24187B70479B171232FFA355125619` (103)  
**Round 1 source MD5:** `B13617B294120BBAF32A814FA2E985B2` (102),
`9EFC24CFCB3AE968CD7447DB046B434A` (103)

## Latest gate decision

**APPROVED (Round 3, fresh full refit only).**

The original Round 1 disposition and issue record are preserved below. The
revised sources restore the predeclared Holm families, narrow the panel before
model copies, independently reconstruct all scientific/result contracts, and
seal the exact hidden-inclusive artifact inventory. Round 3 corrects the
post-fit sample-contract scoping failure. The 90 old-hash caches must not be
resumed; the approved path archives them intact and performs a fresh full fit.

## Round 1 summary (historical)

- **Total issues:** 7
- **Critical:** 1
- **High:** 4
- **Medium:** 0
- **Low:** 2
- **Regressions run during review:** 0
- **Project result/work directories created:** 0

Static checks passed the following scientific contracts:

- the published gate is `gate_complete; no_regressions_run`, with 821,206 rows
  and 118,616 firms as reported by the parent workflow;
- the nine gate outcomes use the correct windows: three investment outcomes in
  2002–2007, generated value added in 2001–2007, and the other five outcomes in
  2001–2009, always retaining the 2005 event reference;
- 36 joint models plus 54 ladder models equal the exact 90-model schedule;
- the declared windows imply exactly 754 coefficients: 700 joint and 54 ladder;
- the four retained paths imply exactly 280 Six/Four comparisons;
- the shared helper's tests imply 234 saved test rows;
- all models use `city^year + cic2^year + city^cic2` fixed effects,
  `vcov = ~city`, singleton removal for OLS, and the sealed finite-cluster SSC
  (`K.adj=TRUE`, `K.fixef="nonnested"`, `G.adj=TRUE`, `G.df="min"`,
  `t.df="min"`, `K.exact=FALSE`);
- the target regressors consistently use the 10-percentage-point fields;
- warning capture is fail-closed, cache writes are per-model atomic, the cache
  signature is round-trip checked, and failed final verification is designed
  to rename the release back to the work directory.

Both scripts parse under R 4.5.2. Only parse, manifest inspection, schedule
arithmetic, and read-only panel sizing were performed.

## Issues

### Issue 1: Holm families change the predeclared inference

- **File:** `scripts/R/102_i1_asif_strict_2004_estimate.R:287`
- **Also:** `scripts/R/102_i1_asif_strict_2004_estimate.R:297`,
  `scripts/R/103_i1_asif_strict_2004_verify_results.R:89`
- **Category:** Domain Correctness
- **Severity:** Critical
- **Current:**

  ```r
  coefficients[, family_id := paste(model_type, dynamic, outcome, sep = "__")]
  coefficients[, p_holm := p.adjust(p_value, method = "holm"), by = family_id]

  tests[, family_id := paste(dynamic, test, sep = "__")]
  tests[, p_holm := p.adjust(p_value, method = "holm"), by = family_id]
  ```

- **Problem:** The approved plan says inference remains unchanged. Existing
  ASIF inference pools outcomes within the model/specification family and keeps
  Six and Four separate. Existing ladder inference pools all ladder outcomes
  and arms within the ladder family. The new code instead creates 27 small
  coefficient families split by outcome, combines Six and Four inside each
  joint-outcome family, and defines test families by literal test name while
  combining Six and Four. This materially changes adjusted p-values and can
  make them less conservative through outcome-level family splitting. The
  verifier merely recomputes Holm inside these producer-supplied labels, so it
  certifies the changed definition rather than the predeclared one.
- **Proposed fix:** Restore explicit, documented families and assert their exact
  keys and sizes. For this schedule, the coefficient families should preserve
  separate Six-static (54), Six-event (366), Four-static (36), Four-event
  (244), and Ladder-static (54) families. Test families should remain separate
  by Six/Four, static/event, and the existing `family_type` groups.

  ```r
  coefficients[, family_type := fifelse(
    dynamic, "event_coefficients", "static_coefficients"
  )]
  coefficients[, family_axis := fifelse(
    model_type == "Joint", path_model, "Ladder"
  )]
  coefficients[, family_id := paste(
    "coefficient", "ASIF", "strict_2004_output", "OLS",
    family_axis, fifelse(dynamic, "event", "static"), sep = "__"
  )]
  coefficients[, `:=`(
    family_size = .N,
    p_holm = p.adjust(p_value, method = "holm")
  ), by = family_id]

  tests[, family_id := paste(
    "test", "ASIF", "strict_2004_output", "OLS", path_model,
    fifelse(dynamic, "event", "static"), family_type, sep = "__"
  )]
  tests[, `:=`(
    family_size = sum(!is.na(p_value)),
    p_holm = p.adjust(p_value, method = "holm")
  ), by = family_id]
  ```

  The verifier should independently reconstruct these labels and expected
  family sizes before recomputing Holm values.
- **Rationale:** Multiple-testing families are part of the estimand/reporting
  contract, not a presentation choice. Changing them without approval makes
  the adjusted inference non-comparable to the authorized current analysis.

### Issue 2: Full-width panel copies create a preventable multi-gigabyte peak

- **File:** `scripts/R/102_i1_asif_strict_2004_estimate.R:54`
- **Also:** `scripts/R/102_i1_asif_strict_2004_estimate.R:128`,
  `scripts/R/102_i1_asif_strict_2004_estimate.R:200`
- **Category:** Errors
- **Severity:** High
- **Current:**

  ```r
  panel <- as.data.table(readRDS(panel_path))

  value <- data[I1 %chin% groups]

  eligible <- panel[
    year %in% years & is.finite(get(plan_row$outcome))
  ]
  ```

- **Problem:** The published gate panel has 821,206 rows, 132 columns, and an
  in-memory size of approximately 757.9 MiB. Every model first copies all 132
  columns into `eligible`; each ladder fit then makes another full-width copy
  into `value`. A broad ladder arm can therefore retain roughly three panel-
  scale objects before `fixest` creates its own matrices. `mem.clean=TRUE`
  cannot release objects still referenced by the caller. This is an avoidable
  Windows out-of-memory risk during a 90-model run.
- **Proposed fix:** Immediately reduce the loaded panel to the exact 18 needed
  columns, collect garbage, and keep model subsets narrow.

  ```r
  analysis_columns <- unique(c(
    outcomes, "SO2Target_10pp", "CODTarget_10pp", "I1", "year", "Post",
    "city", "cic2", "record_id", "firm_id"
  ))
  stopifnot(all(analysis_columns %in% names(panel)))
  panel[, (setdiff(names(panel), analysis_columns)) := NULL]
  invisible(gc(full = TRUE))
  ```

  The ladder function can additionally select only its outcome and design/ID
  columns before adding `ladder_effect`.
- **Rationale:** Narrowing does not change any row, variable value, formula, or
  hash-sealed input. It substantially lowers peak memory and makes resume after
  long runs more reliable.

### Issue 3: The verifier does not reconstruct the exact 90-model contract

- **File:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:30`
- **Also:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:75`,
  `scripts/R/103_i1_asif_strict_2004_verify_results.R:99`
- **Category:** Reproducibility
- **Severity:** High
- **Current:**

  ```r
  plan[model_type == "Joint", .N] == 36L,
  plan[model_type == "Ladder", .N] == 54L,
  plan[model_type == "Joint" & path_model == "Six", .N] == 18L,
  plan[model_type == "Joint" & path_model == "Four", .N] == 18L,
  all(plan$outcome %in% gate_manifest$outcomes)
  ```

  In each cache payload the verifier checks only the model ID, saved sample,
  warnings, observations, and finite coefficient fields.
- **Problem:** These aggregate counts allow the wrong outcome allocation,
  dynamic flag, ladder stage, pollutant arm, group definition, focal group,
  model ID, or year window to pass. The verifier does not independently rebuild
  the nine-outcome Cartesian schedule; assert the exact six ladder arms; verify
  the gate's outcome-year mapping; check expected coefficient keys/counts per
  model; assert the expected 234 test rows and their exact keys; or validate
  payload `source_signature`, plan row, years, fixed effects, candidate-row
  count/hash, and runtime fields. A global total of 754 could mask offsetting
  per-model mistakes.
- **Proposed fix:** Build `expected_plan`, `expected_outcome_years`, and expected
  model/term/test keys independently in script 103. Require exact equality after
  sorting by stable keys. For every payload, compare the complete stable
  signature fields with the manifest and expected plan row, and assert the
  exact term map and expected coefficient count for that outcome/window.

  ```r
  stopifnot(
    identical(gate_manifest$outcome_years, expected_outcome_years),
    same_table(plan[order(model_id)], expected_plan[order(model_id)]),
    manifest$test_count == 234L,
    nrow(tests) == 234L
  )
  ```

  Add exact per-family and per-model count tables rather than relying only on
  grand totals.
- **Rationale:** The script is labeled an independent verifier. It must derive
  the release contract from sealed inputs and source rules, not accept the
  producer's plan and then check only marginal totals.

### Issue 4: Sample equality and the 280 comparison rows are trusted, not verified

- **File:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:26`
- **Also:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:52`
- **Category:** Domain Correctness
- **Severity:** High
- **Current:**

  ```r
  contracts <- as.data.table(readRDS(
    file.path(root, "tables", "sample_contracts.rds")
  ))
  comparisons <- as.data.table(readRDS(
    file.path(root, "tables", "joint_comparisons.rds")
  ))

  all(contracts$same_rows),
  nrow(comparisons) == 280L
  ```

- **Problem:** A saved Boolean produced by script 102 is not an independent
  check of Six/Four row identity. Likewise, a 280-row producer table is not
  proof that it contains the exact outcome × static/event × retained-path ×
  year keys or that its Six/Four values were copied from the correct
  coefficients. The verifier also never reconstructs the aggregate metadata,
  coefficient, and test tables from the 90 cache records, so a table can differ
  from its model payloads while retaining the expected row count.
- **Proposed fix:** During the payload loop, collect compact metadata,
  coefficients, tests, and sample rows. Rebuild all 18 Six/Four sample
  contracts directly from `samples`, rebuild the 280-row comparison by exact
  merge keys, assert key uniqueness/completeness, and compare reconstructed
  tables with the published RDS tables using exact data-frame equality (to
  ignore only `data.table` self-reference metadata).

  ```r
  same_table <- function(left, right) {
    identical(as.data.frame(left), as.data.frame(right))
  }

  stopifnot(
    all(rebuilt_contracts$same_rows),
    same_table(rebuilt_contracts, contracts),
    !anyDuplicated(rebuilt_comparisons,
      by = c("outcome", "dynamic", "path", "year")),
    nrow(rebuilt_comparisons) == 280L,
    same_table(rebuilt_comparisons, comparisons)
  )
  ```

- **Rationale:** Exact sample identity is essential to interpret Six/Four
  changes as specification changes rather than sample changes. Exact comparison
  provenance is essential for all downstream reporting.

### Issue 5: Hidden temporary files can evade the exact artifact inventory

- **File:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:59`
- **Also:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:69`
- **Category:** RDS
- **Severity:** High
- **Current:**

  ```r
  actual_files <- gsub("\\\\", "/", list.files(root, recursive = TRUE))
  stopifnot(setequal(actual_files, gsub("\\\\", "/", expected_files)))

  published_md5 <- tools::md5sum(
    file.path(root, names(manifest$artifact_md5))
  )
  stopifnot(identical(published_md5, manifest$artifact_md5))
  ```

- **Problem:** Model caches use hidden temporary names beginning with
  `.model_`, but `list.files()` defaults to `all.files=FALSE`. An interrupted
  run followed by `--resume` can therefore publish a stray hidden cache file
  and still pass the claimed exact inventory. The verifier also never requires
  `names(manifest$artifact_md5)` to equal every expected non-manifest artifact,
  so an existing file can be omitted from byte authentication while the
  inventory count still passes.
- **Proposed fix:** Include hidden files, assert the exact 104-file release and
  exact 103-entry hashed-artifact set, and reject missing hash values.

  ```r
  actual_files <- gsub("\\\\", "/", list.files(
    root, recursive = TRUE, all.files = TRUE, no.. = TRUE
  ))
  expected_files <- gsub("\\\\", "/", expected_files)
  expected_hashed <- setdiff(expected_files, "manifest.rds")
  stopifnot(
    length(actual_files) == 104L,
    setequal(actual_files, expected_files),
    length(manifest$artifact_md5) == 103L,
    setequal(names(manifest$artifact_md5), expected_hashed),
    !anyNA(manifest$artifact_md5)
  )
  ```

- **Rationale:** Exact inventory and exact byte sealing are separate contracts.
  Both must cover all artifacts, including interrupted-write remnants.

### Issue 6: Top-level workflow sections are not numbered

- **File:** `scripts/R/102_i1_asif_strict_2004_estimate.R:1`
- **Also:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:1`
- **Category:** Structure
- **Severity:** Low
- **Current:** Both scripts have complete title/author/purpose/input/output
  headers, but neither has numbered top-level sections.
- **Proposed fix:** Add concise numbered dividers such as `0. Setup`,
  `1. Inputs and exact plan`, `2. Estimation`, `3. Contracts and export`,
  `4. Transactional publication`; use corresponding verifier sections.
- **Rationale:** Numbered sections make a long replication script easier to
  audit and align with the repository's R review convention.

### Issue 7: Repeated progress messages exceed the console-hygiene standard

- **File:** `scripts/R/102_i1_asif_strict_2004_estimate.R:257`
- **Category:** Console
- **Severity:** Low
- **Current:**

  ```r
  for (index in seq_len(nrow(model_plan))) {
    records[[index]] <- run_model(model_plan[index])
    if (index %% 10L == 0L) message("Completed ", index, " of 90 models.")
  }
  ```

- **Proposed fix:** Emit one message at the start/end of estimation, or collect
  block progress into a structured log artifact rather than printing nine
  repeated status lines.
- **Rationale:** This is not a correctness problem, but production batch logs
  are more useful when messages identify major state transitions rather than
  loop progress.

## Per-script assessment

### `102_i1_asif_strict_2004_estimate.R`

The exact plan arithmetic, 10pp design, event-year construction, `fixest` API,
fixed effects, city clustering, finite-cluster SSC, warning capture, atomic
per-model cache, source/input/runtime signature, exact Six/Four row comparison,
and final rename/rollback flow are correctly structured. Revision is required
for the Holm family definitions and full-width memory lifecycle. Stronger exact
schedule/family assertions should be added before fitting.

### `103_i1_asif_strict_2004_verify_results.R`

The verifier is read-only and checks current code/input hashes, published bytes
listed in the manifest, cache warning status, finite estimates/SEs, and producer
Holm arithmetic. It does not yet independently reconstruct the scientific and
release contracts it claims to verify. Exact schedule/year/signature checks,
sample/comparison/table reconstruction, and complete hidden-file/hash inventory
checks are required before approval.

## Checklist Summary

| Category | Pass | Issues |
|---|---:|---:|
| Structure & Header | No | 1 |
| Console Output | No | 1 |
| Reproducibility | No | 1 |
| Functions | Yes | 0 |
| Domain Correctness | No | 2 |
| Figures | N/A | 0 |
| RDS Pattern | No | 1 |
| Comments | Yes | 0 |
| Error Handling | No | 1 |
| Polish | Yes | 0 |

## Final decision

**REVISE.** Resolve Issues 1–5 and rerun this pre-estimation review before any
project regression is started. Issues 6–7 are non-blocking polish items.

---

## Round 2 pre-estimation re-review

**Review date:** 2026-11-12  
**Current source MD5:** `694016F8FDB8BF9D8F1E8B372434FB56` (102),
`CF24187B70479B171232FFA355125619` (103)

### Round 2 summary

- **Round 1 issues closed:** 7 of 7
- **New Critical:** 0
- **New High:** 0
- **New Medium:** 0
- **New Low:** 1
- **Round 2 gate:** **APPROVED**

Both scripts parse. An isolated evaluation of verifier Section 1 reconstructed
exactly 90 models, 754 coefficient keys, and 234 test keys without loading or
executing either estimation entry point. Read-only checks confirmed the sealed
outcome-year mapping, exact fixed effects, unique integer `record_id`, exact
`Post = 1(year >= 2006)`, and the B/C/N/S partition. No regression ran and both
the final results directory and `.results_work` remained absent.

### Closure of Round 1 findings

| Prior issue | Status | Round 2 evidence |
|---|---|---|
| 1. Holm families | Closed | Coefficients now form the exact five families: Six static 54, Six event 366, Four static 36, Four event 244, and Ladder static 54. Tests are separated by Six/Four, static/event, and the existing `family_type`; the verifier independently rebuilds labels, sizes, and Holm values. |
| 2. Peak memory | Closed | The 132-column, 757.9 MiB RDS is reduced in place to the exact 18 analysis columns immediately after loading. Ladder fits further select only ten required columns before constructing the treatment regressor. Full-width per-model copies are gone. |
| 3. Exact scientific schedule/signatures | Closed | The verifier independently declares the nine outcomes and year windows, six/four paths, all six ladder arms, exact 90-row plan, 754 coefficient keys, and 234 test keys. It rebuilds every cache signature from current sealed code/input hashes, the exact plan row, candidate-row count/digest, outcome years, and fixed effects. |
| 4. Samples/comparisons trusted | Closed | The verifier reassembles metadata, coefficients, and tests from all 90 cache records; checks each record against exact term/test keys; rebuilds all 18 Six/Four sample contracts directly from saved row vectors; and reconstructs the exact unique 280-row comparison table from coefficient rows. |
| 5. Hidden/exact artifact inventory | Closed | `list.files(..., all.files=TRUE, no..=TRUE)` now includes `.model_*` remnants. The verifier requires exactly 104 total files, exactly 103 hashed non-manifest artifacts, exact hash-name membership, no missing hashes, and byte-identical MD5 values. |
| 6. Numbered sections | Closed | Both scripts now use numbered, purpose-specific top-level sections. |
| 7. Loop progress output | Closed | Per-block loop messages were removed. Estimation now emits only major state-transition messages outside the loop. |

### Independent family and runtime review

The corrected finite-p contract is internally consistent with the shared
helper:

| Path model | Dynamic | Family | Rows | Expected finite p-values |
|---|---:|---|---:|---:|
| Four | No | all leads | 9 | 0 |
| Four | No | pollutant leads | 18 | 0 |
| Four | No | cross paths | 9 | 0 |
| Four | Yes | all leads | 9 | 9 |
| Four | Yes | pollutant leads | 18 | 18 |
| Four | Yes | path leads | 36 | 36 |
| Four | Yes | cross paths | 9 | 0 |
| Six | No | all leads | 9 | 0 |
| Six | No | pollutant leads | 18 | 0 |
| Six | No | cross paths | 9 | 9 |
| Six | Yes | all leads | 9 | 9 |
| Six | Yes | pollutant leads | 18 | 18 |
| Six | Yes | path leads | 54 | 54 |
| Six | Yes | cross paths | 9 | 9 |

The Four specification contains no `so2_C` or `cod_S` coefficient, so its
`cross_paths_zero` row is intentionally an empty restriction with `NA` p-value
in both static and event models. The corrected expectation of zero finite Four
cross-path p-values is therefore exact. Six cross-path restrictions remain
finite because both cross paths exist.

The `same_table()` implementation copies, key-sorts, converts to ordinary data
frames, and then uses `identical()`. It therefore ignores row ordering and
process-local `data.table` metadata only; it retains exact column names/order,
storage types, classes, attributes, and values. Scientific sample order is not
discarded: cache samples are separately compared with direct `identical()`, and
Six/Four contracts also use direct vector identity.

The verifier's loop variables resolve correctly under `data.table`: `id`,
`row$outcome`, and `row$groups` are external scalars, while table columns are
selected explicitly. Expected dynamic terms expand each path across the exact
non-reference years. Payload plan rows are ordinary data frames in both the
producer and verifier, avoiding process-specific `data.table` self-reference
failures in signature round trips.

### New Issue 8: Verifier helper functions lack roxygen documentation

- **File:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:20`
- **Also:** `scripts/R/103_i1_asif_strict_2004_verify_results.R:28`
- **Category:** Functions
- **Severity:** Low
- **Current:**

  ```r
  same_table <- function(left, right, keys) {
    # ...
  }

  split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]
  ```

- **Proposed fix:** Add short roxygen blocks documenting parameters, the
  key-sorting/exact-comparison semantics, and return values.
- **Rationale:** `same_table()` is central to the independent verifier and its
  intentional row-order/data.table-metadata behavior should be explicit. This
  is documentation-only and does not affect correctness or reproducibility.

### Round 2 final decision

**APPROVED.** All seven Round 1 findings are closed. The model schedule,
outcome windows, full-six/four sample identity, 754 coefficient keys, 234 test
keys, five coefficient families, test-family finite-p contracts, 280 comparison
rows, cache signatures, exact artifacts, and rollback path are now guarded
independently. No scientific or runtime blocker remains before estimation.

---

## Round 3 post-fit sample-contract review

**Review date:** 2026-11-12  
**Current source MD5:** `82942BA7E14F7173EDF1807EDFE3DA80` (102),
`83509A46D649AFAB248B020173A4DD65` (103)

### Round 3 summary

- **Sample-contract patch:** **APPROVED**
- **Analogous data.table scoping bugs found:** 0
- **Scientific/model changes:** 0
- **Approved execution path:** Archive the failed work directory intact, then
  run a fresh full fit without `--resume`.
- **Round 3 gate:** **APPROVED FOR FRESH FULL REFIT**

The original run completed all 90 fits and failed only when constructing
`sample_contracts`. At review time the failed `.results_work` contained exactly
90 model RDS files and no table files; the final `results` directory was absent.
This review did not read model estimates, modify caches, or run a regression.

### Scoping patch validation

Both producer and verifier now copy the closure arguments into uniquely named
scalars and address the colliding data.table columns explicitly:

```r
outcome_value <- outcome
dynamic_value <- dynamic
ids <- model_plan[
  model_type == "Joint" &
    get("outcome") == outcome_value &
    get("dynamic") == dynamic_value,
  .(path_model, model_id)
]
```

The same pattern appears in `rebuilt_contracts` against `expected_plan`. It
avoids both sides of the former masking problem: `get("outcome")` and
`get("dynamic")` unambiguously select columns, while `outcome_value` and
`dynamic_value` are unambiguous closure scalars.

Both scripts parse. A synthetic test evaluated the exact assignment expressions
from the parsed on-disk scripts, rather than a retyped approximation. Using the
full reconstructed 90-model plan and a named sample dictionary, both loops
created exactly 18 contracts and selected one Six plus one Four model for each
outcome × static/event pair. All 18 matched. After deliberately replacing one
Four sample vector, the producer loop reported exactly one failed contract,
confirming that the patch retains the intended negative check.

The only remaining `..` use in either source is
`data[I1 %chin% groups, ..required_columns]` in the ladder function. That is the
documented data.table column-selection form in `j`, has no column named
`required_columns` to mask it, and is not analogous to the failed nested-closure
predicate in `i`. Other closure variables are used outside data.table
evaluation or have distinct names. No analogous runtime scoping issue remains.

### Cache provenance and approved recovery path

The failed caches correctly retain the Round 2 code hashes:

- 102: `694016F8FDB8BF9D8F1E8B372434FB56`;
- 103: `CF24187B70479B171232FFA355125619`.

The patched files necessarily have new hashes. Therefore the existing caches
cannot safely pass the current `identical(payload$signature, signature)` resume
guard, and the current verifier would also reject them against a current-code
release manifest. This is correct fail-closed behavior.

The chosen recovery path resolves the incompatibility without weakening
provenance:

1. Move the failed `.results_work` directory intact to a timestamped archive
   sibling.
2. Leave `results` absent and start script 102 without `--resume`.
3. Refit all 90 models, causing every payload and the release manifest to bind
   the current 102/103 hashes.
4. Let script 103 authenticate the current hashes, independently rebuild all
   contracts, and publish or roll back under the existing transaction.

An archive sibling lies outside the final `results` root, so its files cannot
enter the verifier's exact 104-file release inventory. A signature bridge is
neither needed nor approved. Preserving the failed work directory intact retains
the forensic record while the new release remains internally homogeneous and
fully reproducible.

### Round 3 final decision

**APPROVED FOR FRESH FULL REFIT.** The sample-contract fix is runtime-correct,
symmetrical between producer and verifier, and does not change any model,
sample, estimand, family, coefficient, or test definition. Do not use
`--resume` with the 90 Round 2 caches; archive them intact and run from a clean
`.results_work` so all payloads carry the current code hashes.
