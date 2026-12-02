# R Code Review: 106_combined_strict_asif_cesd_card_report.R
**Date:** 2026-11-12  
**Reviewer:** r-reviewer agent  
**Decision:** **REJECT / REVISE BEFORE EXECUTION**

## Summary

- **Total issues:** 3
- **Critical:** 1
- **High:** 2
- **Medium:** 0
- **Low:** 0

The script parses, but it cannot complete with the current sealed inputs. The extension sample-contract table has no `dataset` field, so the line that constructs `cesd_contracts` will fail before table export. In addition, the report trusts mutable source manifests without authenticating those manifests to frozen release hashes, and several exact coverage/scientific claims are not guarded by exact source-table keys.

The requested presentation logic otherwise checks out:

- ladder rows are ordered top-to-bottom as broad, remove other-only, remove both-high, full six-term, restricted four-term;
- compact labels are `SO2*S`, `SO2*B`, `SO2*C`, `COD*C`, `COD*B`, and `COD*S`;
- the current ASIF and CESD event sources contain no 2005 rows or duplicate outcome/model/path/year keys, so adding a zero-valued 2005 reference is scientifically correct;
- ASIF, CESD, and CARD source tables currently contain the advertised outcome/component/window coverage;
- the scientific prose agrees with the current sealed values;
- 19 tables written as RDS+CSV, 28 figure stems written as PNG+PDF, one bundle, and one HTML file correctly yield 96 hashed artifacts and 97 final files including the manifest;
- publication, hash readback, link checking, and rollback are transactionally sound.

Read-only checks only were used. The script was not executed, and no `.report_work` or final combined-report directory exists.

## Issues

### Issue 1: CESD contract filtering references a nonexistent column
- **File:** `scripts/R/106_combined_strict_asif_cesd_card_report.R:637`
- **Category:** Errors / data.table correctness
- **Severity:** Critical
- **Current:**
  ```r
  cesd_contracts <- extension_contracts[dataset == "CESD"]
  ```
  The sealed `sample_contracts.rds` has exactly these columns:
  `model_id`, `full_reference_id`, `estimator`, `full_rows`, `four_rows`,
  `identical_order`, `same_set`, `full_rows_removed`, `four_rows_removed`, and
  `perfect_fit_row_difference`. It has no `dataset` column.
- **Proposed fix:**
  ```r
  cesd_contracts <- extension_contracts[
    grepl("^LADDER__CESD__", model_id)
  ]
  cesd_contracts[, dataset := "CESD"]
  stopifnot(
    nrow(cesd_contracts) == 26L,
    all(cesd_contracts$identical_order),
    all(cesd_contracts$same_set),
    all(cesd_contracts$full_rows == cesd_contracts$four_rows)
  )
  ```
  A cleaner upstream fix is to export parsed `dataset`, `sample`, `outcome`, and
  `dynamic` columns in the extension contract table, then filter those explicit
  fields here.
- **Rationale:** data.table will raise `object 'dataset' not found`; no figures/tables can be sealed or published. The current table contains 18 ASIF and 26 CESD contracts, so filtering by the `LADDER__CESD__` model-ID prefix is unambiguous.

### Issue 2: Source artifact hashes are chained to unauthenticated manifests
- **File:** `scripts/R/106_combined_strict_asif_cesd_card_report.R:39`
- **Category:** Reproducibility / source integrity
- **Severity:** High
- **Current:**
  ```r
  verify_report_artifact <- function(root, relative_path) {
    manifest <- readRDS(file.path(root, "manifest.rds"))
    manifest_key <- gsub("\\\\", "/", relative_path)
    expected <- unname(manifest$artifact_md5[[manifest_key]])
    ...
  }
  ```
  The Windows-separator normalization is correct, and each table is checked against its source manifest. However, none of the three source manifests is compared with a frozen accepted hash. `source_input_md5` at line 133 records the bytes encountered during the run; the final check at lines 943--946 only proves those same paths did not change during the run.
- **Proposed fix:**
  ```r
  source_manifest_paths <- c(
    strict = file.path(strict_report_root, "manifest.rds"),
    extension = file.path(extension_report_root, "manifest.rds"),
    base = file.path(base_result_root, "manifest.rds")
  )
  expected_manifest_md5 <- c(
    strict = "383a7b5c86aca44666140381d0d1fcac",
    extension = "e8451decfa4167b9746d3fe895e3c57d",
    base = "76951118d3a85efa4f6fcaca285fddac"
  )
  observed_manifest_md5 <- unname(tools::md5sum(source_manifest_paths))
  stopifnot(identical(observed_manifest_md5, unname(expected_manifest_md5)))
  ```
  Also assert each manifest's `status == "complete"` before using embedded artifact hashes. If the project has independent final verifiers for these releases, sourcing those read-only verifiers is an acceptable stronger alternative.
- **Rationale:** An altered manifest plus altered table can pass every current source check. The combined report would then label unaccepted estimates “verified” and seal only the altered bytes it happened to read. Frozen manifest hashes provide a trust root while retaining the current per-artifact verification.

### Issue 3: Exact event/CARD coverage and narrative claims are not fail-closed
- **File:** `scripts/R/106_combined_strict_asif_cesd_card_report.R:383`
- **Category:** Domain / Errors
- **Severity:** High
- **Current:**
  ```r
  stopifnot(
    uniqueN(asif_event_data$outcome) == 9L,
    uniqueN(cesd_event_data$outcome) == 10L,
    all(c("Six", "Four") %chin% asif_event_data$path_model),
    all(c("Six", "Four") %chin% cesd_event_data$path_model)
  )
  ```
  These assertions prove only that the two model labels appear somewhere. There are no exact event row/key/path/year checks, no guard that 2005 is absent before synthetic reference rows are appended, and no exact CARD component/window/model/path checks before the report states that W1--W5 retain identical firms and transitions. The prose also asserts that exactly two ASIF static coefficients survive Holm 10% and that their event studies reject, without an assertion tying those facts together.
- **Proposed fix:**
  ```r
  event_key <- c("outcome", "path_model", "path", "year")
  stopifnot(
    nrow(asif_event_data) == 610L,
    nrow(cesd_event_data) == 800L,
    !anyDuplicated(asif_event_data[, ..event_key]),
    !anyDuplicated(cesd_event_data[, ..event_key]),
    !any(asif_event_data$year == 2005L),
    !any(cesd_event_data$year == 2005L),
    uniqueN(asif_event_data[, .(outcome, path_model, path)]) == 90L,
    uniqueN(cesd_event_data[, .(outcome, path_model, path)]) == 100L
  )

  stopifnot(
    nrow(card_coefficients) == 150L,
    nrow(card_counts) == 15L,
    nrow(card_pretrends) == 30L,
    setequal(card_coefficients$component, c("admin", "cancel", "revoke")),
    setequal(card_coefficients$window, 1:5),
    !anyDuplicated(card_coefficients[, .(
      component, window, path_model, path
    )]),
    !anyDuplicated(card_counts[, .(component, window)]),
    !anyDuplicated(card_pretrends[, .(component, window, path_model)]),
    card_counts[, all(uniqueN(transitions) == 1L), by = component]$V1 |>
      all(),
    card_counts[, all(uniqueN(firms) == 1L), by = component]$V1 |>
      all(),
    card_counts[order(window), all(diff(events) >= 0), by = component]$V1 |>
      all()
  )
  ```
  Within `make_event_plot()`, assert exactly ten unique model/path reference keys per outcome before appending 2005. Add a direct guard that `nrow(asif_key_static) == 2L`, both `p_holm < 0.10`, and the corresponding full-six `pre_all` rows have `p_holm < 0.05`.
- **Rationale:** The current files are correct—ASIF has 610 event rows, CESD has 800 base-OLS event rows, neither includes 2005, CARD has exact 150/15/30 coefficient/count/pretrend rows, and CARD transition/firm counts are constant by component across W1--W5. But the report does not prove these facts before synthesizing reference rows and publishing strong coverage/sample-equality claims. Exact guards prevent a legitimately regenerated but incomplete source release from producing a plausible-looking, scientifically false report.

## Verified Scientific and Presentation Checks

### Ladder order and compact labels

`stage_order` maps `broad`, `drop_other`, `exclusive`, `Six`, and `Four` to 1--5. `display_order` then orders paths within each stage, and reversing the factor levels makes the first stage appear at the top of a ggplot discrete y-axis. The observed top-to-bottom order is therefore exactly:

1. `1 Broad comparison`
2. `2 Remove other-only`
3. `3 Remove both-high`
4. `4 Full six-term`
5. `4 Restricted four-term`

Within full-six models, SO2 paths are S, B, C and COD paths are C, B, S; restricted-four models retain S/B for SO2 and C/B for COD. The compact label dictionary is correct. The ladder assertions also confirm 144 strict-ASIF rows and 160 main CESD rows, with eight displayed coefficients per pollutant/outcome.

### Event-reference rows

The omitted reference year is 2005. Current ASIF and CESD event tables exclude 2005 and have no duplicate outcome/model/path/year keys. The unique reference construction yields one zero row per outcome/model/path key and preserves the six full-model plus four restricted-model paths. Explicit assertions requested in Issue 3 are still needed to make this fail closed.

### CESD, ASIF, and CARD coverage

- Strict ASIF: 9 outcomes, 144 ladder coefficients, 610 non-reference event coefficients.
- Main CESD: 10 base-sample OLS outcomes, 160 ladder coefficients, 800 non-reference event coefficients.
- Supplementary CESD: zero-to-missing OLS and two PPML emissions ladders are present in the 256-row all-ladder table.
- CARD: exact `admin`, `cancel`, and `revoke` components; W1--W5; 150 coefficients, 15 count rows, and 30 pretrend rows. Event counts are nested upward with window length, and rows/firms/cities are constant within each component.

### Scientific claims

The current source values support the prose:

- two ASIF static coefficients have Holm-adjusted p-values below 0.10;
- their corresponding full-six all-lead tests reject at 5%;
- ASIF all-lead Holm rejections are 8/9 for full six and 6/9 for restricted four;
- CESD all-lead Holm rejections are 8/10 for full six and 5/10 for restricted four;
- the 2004 output formula and strict-sample flow match the sealed diagnostics;
- the administrative exit endpoint and cancellation/revocation labels preserve exact `注销`/`吊销` reporting.

### Transaction and artifact counts

The artifact arithmetic and transaction are correct:

- 19 tables × RDS/CSV = 38 files;
- 28 figure stems × PNG/PDF = 56 files;
- HTML + report bundle = 2 files;
- 96 hashed artifacts, plus `manifest.rds`, give 97 final files.

The code verifies the staging inventory, hashes each artifact, publishes by directory rename, rereads the final manifest and HTML, recomputes source/code/artifact hashes, verifies local links and required labels, and rolls the final directory back to staging on verification failure.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 1 |
| Functions | Yes | 0 |
| Domain Correctness | No | 1 |
| Figures | Yes | 0 Critical/High |
| RDS Pattern | Yes | 0 |
| Comments | Yes | 0 |
| Error Handling | No | 2 |
| Polish | Yes | 0 Critical/High |

## Gate Decision

**REJECT / REVISE BEFORE EXECUTION.** Issue 1 is a deterministic runtime failure. Issue 2 is required to support the report's “verified releases” claim. Issue 3 should be closed before publication because the report synthesizes reference rows and makes exact sample/coverage claims. After these fixes, a focused static/partial re-review is sufficient; no regressions need to be rerun.
