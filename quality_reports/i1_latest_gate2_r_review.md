# R Code Review: I1 latest-data Gate 2 pipeline
**Date:** 2026-11-10  
**Reviewer:** r-reviewer agent

## Summary

- **Total issues:** 13
- **Critical:** 1 (blocks scientific correctness/reproducibility)
- **High:** 8 (must be fixed before regression)
- **Medium:** 3 (important hardening)
- **Low:** 1 (style/reporting polish)

The scripts genuinely contain no regression calls: no estimator package is loaded
and no `lm()`, `feols()`, `feglm()`, or equivalent call appears. The exact
NFKC-normalized status comparison for `注销` and `吊销` is correctly implemented.
The present release nevertheless must not pass the regression gate because the
published panels no longer match the current source and unusable CARD links are
encoded as non-exits rather than unknown outcomes. During this review, the
preferred-sample code was corrected to retain unbalanced firms without a
pre/post survival screen; that source-level fix closes the survivorship concern
but still requires a clean rebuild and reseal.

## Issues

### Issue 1: Published panels do not match the current source or sealed code hashes

- **File:** `scripts/R/91_i1_latest_gate2.R:407`
- **Category:** Reproducibility / Domain / RDS
- **Severity:** Critical
- **Current:**
  ```r
  real_gross_investment_netbook = fifelse(
    consecutive_year,
    (fixed_assets_net - lag_fixed_assets_net + current_depr) / ipj * 100,
    NA_real_
  )
  ```
  The published `asif_preferred_panel.rds` instead contains
  `real_gross_investment_accounting` and does not contain
  `real_gross_investment_netbook`. It also lacks the newly required
  `asif_assigned_panel.rds`. The sealed manifest records MD5 values that no
  longer match `90_i1_latest_master.R` or `91_i1_latest_gate2.R`.
  Nevertheless, `92_i1_latest_gate2_verify.R` reports success because it checks
  panel hashes but never checks current code hashes.
- **Proposed fix:**
  ```r
  current_code_md5 <- tools::md5sum(names(manifest$code_md5))
  stopifnot(identical(unname(current_code_md5), unname(manifest$code_md5)))
  stopifnot(
    "real_gross_investment_netbook" %in% names(preferred),
    !"real_gross_investment_accounting" %in% names(preferred)
  )
  ```
  Rebuild Gate 2 from clean staging after all source fixes, reseal the manifest,
  and rerun the verifier. Do not patch the released RDS in place.
- **Rationale:** The current scripts cannot reproduce the currently published
  data. The stale panel contains the earlier, economically incorrect gross-book
  change plus depreciation measure, while the source now implements net-book
  change plus depreciation.

### Issue 2: Unusable CARD links are encoded as zero exits instead of unknown

- **File:** `scripts/R/91_i1_latest_gate2.R:567`
- **Category:** Domain Correctness / Errors
- **Severity:** High
- **Current:**
  ```r
  card[, administrative_exit := fcoalesce(exact_cancelled, FALSE) |
    fcoalesce(exact_revoked, FALSE)]
  ```
  The saved dataset retains `administrative_exit = FALSE` for ambiguous or
  unmatched histories. A downstream binary regression could therefore treat
  unknown registry outcomes as surviving firms.
- **Proposed fix:**
  ```r
  card[, administrative_exit_exact :=
    fcoalesce(exact_cancelled, FALSE) | fcoalesce(exact_revoked, FALSE)]
  card[, `:=`(
    administrative_exit = fifelse(
      usable_link == 1L, administrative_exit_exact, NA
    ),
    cancelled_exit = fifelse(usable_link == 1L, exact_cancelled, NA),
    revoked_exit = fifelse(usable_link == 1L, exact_revoked, NA)
  )]
  ```
- **Rationale:** The scientific rule is that ambiguous/unmatched CARD cases are
  unknown for registry-confirmed exit, not zero. Exact status classification is
  correct, but observability must be separated from the status indicator.

### Issue 3: Gate 2 does not build or audit the exit risk panel

- **File:** `scripts/R/91_i1_latest_gate2.R:543`
- **Category:** Domain Correctness / RDS
- **Severity:** High
- **Current:**
  ```r
  # 8. CESD Gate 2 reference summary
  ...
  # 9. CARD status dictionary for the revised exit endpoint
  ```
  There is no construction of 2002–2009 risk transitions, later-presence checks,
  shared-CARD-entity presence, gap handling, one- through five-year exit windows,
  or a four-term support/sample diagnostic.
- **Proposed fix:** Add a pre-estimation exit-construction module that saves:
  ```r
  saveRDS(exit_risk_panel, file.path(data_stage, "exit_risk_panel.rds"))
  export_gate2("exit_sample_flow", exit_sample_flow)
  export_gate2("exit_window_support", exit_window_support)
  export_gate2("exit_status_component_support", component_support)
  ```
  Require the six-term and four-term designs to share identical rows for each
  outcome/window, and assert later full-panel/shared-entity presence before
  classifying disappearance.
- **Rationale:** The user's principal change concerns exit (`注销` plus `吊销` and
  four-term results). A status dictionary alone is not a reviewed exit sample and
  is insufficient to open the regression gate.

### Issue 4: Two-directory publication is not atomic and has no rollback

- **File:** `scripts/R/91_i1_latest_gate2.R:670`
- **Category:** Reproducibility / Errors
- **Severity:** High
- **Current:**
  ```r
  stopifnot(
    file.rename(data_stage_abs, file.path(data_parent, version)),
    file.rename(audit_stage_abs, file.path(audit_parent, "gate2"))
  )
  ```
- **Proposed fix:**
  ```r
  final_data <- file.path(data_parent, version)
  final_audit <- file.path(audit_parent, "gate2")
  moved_data <- file.rename(data_stage_abs, final_data)
  if (!moved_data) stop("Failed to publish data stage")
  moved_audit <- file.rename(audit_stage_abs, final_audit)
  if (!moved_audit) {
    rolled_back <- file.rename(final_data, data_stage_abs)
    stopifnot(rolled_back)
    stop("Failed to publish audit stage; data publication rolled back")
  }
  ```
- **Rationale:** If the second rename fails, the first final directory remains
  published and subsequent runs refuse to overwrite it. `stopifnot()` does not
  make two filesystem operations transactional.

### Issue 5: Verifier mutates the release after sealing and its outputs are untracked

- **File:** `scripts/R/92_i1_latest_gate2_verify.R:82`
- **Category:** Reproducibility / RDS
- **Severity:** High
- **Current:**
  ```r
  saveRDS(target_support, file.path(audit_root, "target_support.rds"))
  fwrite(target_support, file.path(audit_root, "target_support.csv"))
  ...
  saveRDS(receipt, file.path(audit_root, "verification_receipt.rds"))
  write_json(receipt, file.path(audit_root, "verification_receipt.json"), ...)
  ```
- **Proposed fix:** Produce target support in script 91 inside `audit_stage`, add
  it to `tables`, then publish. Make script 92 read-only, or write its receipt to
  a separately versioned verification directory whose hash is recorded by a
  finalizer.
- **Rationale:** A verifier should not change the artifact it verifies. Repeated
  verifier runs overwrite the receipt timestamp and create files absent from the
  sealed manifest.

### Issue 6: CESD dependency is reused without hashing or alignment assertions

- **File:** `scripts/R/91_i1_latest_gate2.R:544`
- **Category:** Reproducibility / Domain Correctness
- **Severity:** High
- **Current:**
  ```r
  cesd_path <- "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds"
  cesd <- as.data.table(readRDS(cesd_path))
  stopifnot(all(c("I1", "city", "firm_id", "year") %in% names(cesd)))
  ```
- **Proposed fix:** Include `cesd_path` in the run manifest and hashes, and assert
  the exact I1 membership, years, unique firm-year key, target units, geography
  vintage, mover rule, and zero/missing variants. If construction is intentionally
  reused, record its sealed upstream manifest/hash rather than just a dated path.
- **Rationale:** CESD is an analytical input to the requested rerun but is absent
  from `small_inputs`, so it can change without invalidating this release.

### Issue 7: Ten-percentage-point target scaling is not frozen in data or manifest

- **File:** `scripts/R/91_i1_latest_gate2.R:292`
- **Category:** Domain Correctness
- **Severity:** High
- **Current:**
  ```r
  SO2Target = targets$SO2_Target[target_index],
  CODTarget = targets$COD_Target[target_index]
  ```
- **Proposed fix:**
  ```r
  panel[, `:=`(
    SO2Target_raw = targets$SO2_Target[target_index],
    CODTarget_raw = targets$COD_Target[target_index]
  )]
  panel[, `:=`(
    SO2Target_10pp = SO2Target_raw / 10,
    CODTarget_10pp = CODTarget_raw / 10
  )]
  manifest$target_scale <- list(raw_unit = "percentage points",
                                regression_unit = "10 percentage points",
                                divisor = 10)
  ```
- **Rationale:** The approved plan interprets coefficients per 10-percentage-point
  target difference. Leaving only raw targets makes a factor-of-ten error easy
  and the manifest currently does not state the regression scale.

### Issue 8: Intended I1 industry sets are recorded but never asserted

- **File:** `scripts/R/91_i1_latest_gate2.R:337`
- **Category:** Domain Correctness / Errors
- **Severity:** High
- **Current:**
  ```r
  i1_groups[, I1 := fcase(...)]
  ...
  all(sort(unique(preferred$I1)) %in% c("B", "C", "N", "S"))
  ```
  The final assertion only rules out unexpected labels; it does not verify that
  S, C, and B contain the predeclared industry codes.
- **Proposed fix:**
  ```r
  stopifnot(
    identical(sort(i1_groups[I1 == "C", cic2]), c(13L, 14L, 15L, 27L)),
    identical(sort(i1_groups[I1 == "S", cic2]), c(25L, 31L, 32L, 33L)),
    identical(sort(i1_groups[I1 == "B", cic2]), c(22L, 26L, 28L)),
    identical(sort(unique(preferred$I1)), c("B", "C", "N", "S"))
  )
  ```
- **Rationale:** A changed pollution register could silently alter treatment
  assignment while the manifest continues to claim the intended hard-coded sets.

### Issue 9: Investment rates do not guard zero/invalid lagged capital

- **File:** `scripts/R/91_i1_latest_gate2.R:418`
- **Category:** Domain Correctness / Errors
- **Severity:** High
- **Current:**
  ```r
  investment_rate_change = real_fixed_asset_change / shift(rfixed),
  investment_rate_net_legacy = real_net_investment_legacy / shift(rfixed),
  investment_rate_gross_netbook = real_gross_investment_netbook / shift(rfixed)
  ```
- **Proposed fix:**
  ```r
  preferred[, lag_rfixed := shift(rfixed), by = firm_id]
  preferred[, valid_rate_denominator :=
    consecutive_year & is.finite(lag_rfixed) & lag_rfixed > 0]
  preferred[, `:=`(
    investment_rate_change = fifelse(
      valid_rate_denominator, real_fixed_asset_change / lag_rfixed, NA_real_),
    investment_rate_net_legacy = fifelse(
      valid_rate_denominator, real_net_investment_legacy / lag_rfixed, NA_real_),
    investment_rate_gross_netbook = fifelse(
      valid_rate_denominator, real_gross_investment_netbook / lag_rfixed, NA_real_)
  )]
  ```
- **Rationale:** Division by zero creates `Inf`, which is only reclassified as
  nonfinite in diagnostics but remains in the saved panel. Denominator validity
  and consecutive-year support should be explicit before estimation.

### Issue 10: Large accepted ASIF files are trusted, not verified by this run

- **File:** `scripts/R/91_i1_latest_gate2.R:52`
- **Category:** Reproducibility
- **Severity:** Medium
- **Current:**
  ```r
  accepted <- jsonlite::read_json(input_paths[["reference_manifest"]], ...)
  ...
  accepted_dataset_sha256 = accepted$dataset_sha256
  ```
  The script copies expected SHA-256 values into the manifest but never hashes
  the two ASIF files or authenticates a specific passing validation receipt.
- **Proposed fix:** Either compute their SHA-256 values once at Gate 1, or read a
  sealed validation receipt and verify the receipt hash, paths, file sizes,
  timestamps and SHA-256 values before Gate 2. Record that receipt in the manifest.
- **Rationale:** Counts and schema do not establish byte identity. The manifest
  currently presents unverified expected hashes as if they were run evidence.

### Issue 11: Manifest omits the verifier and stores staging-path hash names

- **File:** `scripts/R/91_i1_latest_gate2.R:62`
- **Category:** Reproducibility / Polish
- **Severity:** Medium
- **Current:**
  ```r
  code_paths <- c(
    "scripts/R/90_i1_latest_master.R",
    "scripts/R/91_i1_latest_gate2.R",
    "scripts/R/i1_latest_helpers.R",
    ...
  )
  ...
  panels_md5 = tools::md5sum(panel_paths)
  ```
- **Proposed fix:** Include `92_i1_latest_gate2_verify.R`, and store hashes under
  stable basenames or final relative paths:
  ```r
  code_paths <- c(code_paths, "scripts/R/92_i1_latest_gate2_verify.R")
  panel_md5 <- tools::md5sum(panel_paths)
  names(panel_md5) <- basename(panel_paths)
  ```
- **Rationale:** The verifier is part of the master but is not sealed. Panel hash
  names currently reference staging directories that cease to exist after rename.

### Issue 12: Boolean sample filter can propagate `NA`

- **File:** `scripts/R/91_i1_latest_gate2.R:350`
- **Category:** Errors / Professional Polish
- **Severity:** Medium
- **Current:**
  ```r
  assignment_valid <- panel$ind_code == "C" & panel$geography_resolved &
    panel$industry_resolved & ...
  preferred <- panel[assignment_valid]
  ```
- **Proposed fix:**
  ```r
  assignment_valid <-
    !is.na(panel$ind_code) & panel$ind_code == "C" &
    fcoalesce(panel$geography_resolved, FALSE) &
    fcoalesce(panel$industry_resolved, FALSE) &
    is.finite(panel$SO2Target) & is.finite(panel$CODTarget) &
    !is.na(panel$I1) & is.finite(panel$pj) & panel$pj > 0 &
    is.finite(panel$ipj) & panel$ipj > 0
  stopifnot(!anyNA(assignment_valid))
  ```
- **Rationale:** Explicit two-valued logic prevents missing logicals from being
  interpreted inconsistently by future refactors or alternative subsetting code.

### Issue 13: One non-trivial verifier function lacks required documentation

- **File:** `scripts/R/92_i1_latest_gate2_verify.R:54`
- **Category:** Functions / Comments
- **Severity:** Low
- **Current:**
  ```r
  summarize_target <- function(variable) {
  ```
- **Proposed fix:**
  ```r
  #' Summarize city-level support for one policy target.
  #' @param variable Name of a target column in `target_city`.
  #' @return One-row data.table with quantiles and sign counts.
  summarize_target <- function(variable) {
  ```
- **Rationale:** The project convention requires roxygen-style documentation for
  non-trivial functions.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 7 |
| Functions | No | 1 |
| Domain Correctness | No | 8 |
| Figures | N/A | 0 |
| RDS Pattern | No | 4 |
| Comments | No | 1 |
| Error Handling | No | 7 |
| Polish | No | 3 |

## Positive findings

- All paths are repository-relative and output directories are created with
  `recursive = TRUE`.
- The main master calls `set.seed(20261110)` once.
- Package loading uses `library()` and the pipeline saves both RDS and CSV
  versions of aggregate diagnostics.
- The 2004 gross-output gap is handled transparently: no proxy is imputed, and
  the continuity exception is narrow and documented.
- The current preferred-sample source retains unbalanced nonmovers without a
  pre/post survival screen, closing the survivorship-selection bug found during
  the review; the released RDS still needs to be rebuilt from this source.
- Registry status normalization uses NFKC plus trimming and exact equality;
  composite values such as `吊销，未注销` are not incorrectly classified as
  either exact endpoint.
- The published panel hashes themselves are checked by script 92.
- Gate 2 contains no regression estimator call.

---

## Round 2 Review After Fixes

**Date:** 2026-11-10  
**Scope:** Current versions of the same four Gate 2 scripts; read-only review.

### Round 2 summary

- **Prior issues fully closed in source:** 10 of 13
- **Prior issues partially closed:** 3 of 13
- **Remaining/new actionable issues:** 6
- **Critical:** 1
- **High:** 1
- **Medium:** 3
- **Low:** 1

All four scripts parse successfully. The following fixes are correctly present:

- preferred ASIF firms are unbalanced nonmovers and are no longer required to
  survive into the post period;
- the conventional gross-investment diagnostic is now change in net book fixed
  assets plus current depreciation;
- investment-rate denominators require consecutive observations and positive,
  finite lagged capital;
- unusable CARD links receive missing registry outcomes;
- the exit risk panel covers 2002–2009 transitions, protects later/shared-entity
  presence, and constructs combined/cancellation/revocation outcomes for horizons
  one through five;
- both CESD variants are sealed inputs with identity, I1, mover, year, target and
  pre/post assertions;
- raw and 10-percentage-point targets are explicit and the scale is recorded in
  the manifest;
- exact I1 industry memberships are asserted;
- the verifier is read-only and checks panel, code and small-input hashes;
- stable panel hash names, publication rollback, NA-safe assignment logic and
  function documentation are implemented.

### Round 2 Issue 1: Current on-disk release is still the pre-fix release

- **File:** `scripts/R/92_i1_latest_gate2_verify.R:24`
- **Category:** Reproducibility / RDS
- **Severity:** Critical
- **Evidence:** The current source/verifier require `asif_assigned_panel.rds`,
  `exit_risk_panel.rds`, `exit_firm_endpoints.rds`, and
  `real_gross_investment_netbook`. The existing
  `Data/derived/i1_latest_asif_20261110/` directory contains none of the three new
  files and its preferred panel still contains the retired
  `real_gross_investment_accounting` field. Script 91 will also refuse to rebuild
  while the old final directories exist.
- **Required resolution:** Move the old task-generated release to an explicitly
  versioned failed/pre-fix archive or otherwise remove only those exact generated
  final directories, rerun the master from clean staging, and require script 92
  to pass. Do not patch any RDS or manifest in place.
- **Status of prior Issue 1:** Source-level detection and stable hashes are fixed;
  publication-level closure awaits the clean rebuild/reseal.

### Round 2 Issue 2: Placeholder statuses and invalid registry chronology are treated as observed

- **File:** `scripts/R/91_i1_latest_gate2.R:678`
- **Category:** Domain Correctness / Errors
- **Severity:** High
- **Current:**
  ```r
  registry_status_observed = usable_link == 1L & !is.na(status_normalized)
  ```
  This treats `未公开` and `暂无` as known non-exits. It also does not read
  `reg_establishment_date`, so approval-before-establishment records remain
  eligible. The accepted CARD file contains 58 usable links with placeholder
  statuses and 174 invalid approval/establishment chronologies. Of the latter,
  119 have exact `注销` or `吊销` status and 9 fall within five years after their
  own history's source last year, so this is not merely theoretical.
- **Proposed fix:**
  ```r
  card_columns <- c(card_columns, "reg_establishment_date")
  placeholder_status <- c("暂无", "未公开", "暂未公开", "未知")
  card[, invalid_registry_chronology :=
    !is.na(reg_approval_date) & !is.na(reg_establishment_date) &
    reg_approval_date < reg_establishment_date]
  card[, registry_status_observed :=
    usable_link == 1L & !is.na(status_normalized) &
    !status_normalized %chin% placeholder_status &
    !invalid_registry_chronology]
  ```
  Export counts for each exclusion reason and verify all three registry outcomes
  are missing for these cases.
- **Rationale:** A placeholder is not evidence of active status, and an impossible
  registry chronology cannot identify a dated exit window. The exact-status rule
  remains unchanged for valid records.

### Round 2 Issue 3: Accepted ASIF receipt is not tied to current file identity beyond size

- **File:** `scripts/R/91_i1_latest_gate2.R:70`
- **Category:** Reproducibility
- **Severity:** Medium
- **Current:** The code verifies that the validation receipt contains the accepted
  SHA-256 strings and that current files have the recorded sizes. It does not
  compare the receipt's `stamp.mtime_ns`/file identity to current files or recompute
  current SHA-256 values.
- **Proposed fix:** Authenticate the current NTFS file identity and high-resolution
  modification time against the receipt using the existing ASIF validation helper,
  or rerun the accepted validation immediately before Gate 2 and bind its new
  receipt digest. Full rehashing is also sufficient.
- **Status of prior Issue 10:** Improved from unverified expected hashes to a
  sealed receipt plus size check, but not yet a complete current-file binding.

### Round 2 Issue 4: Geography partial-transfer input is still outside the manifest

- **File:** `scripts/R/91_i1_latest_gate2.R:245`
- **Category:** Reproducibility
- **Severity:** Medium
- **Current:**
  ```r
  partial_transfers <- fread(
    "scripts/config/geography_2005_partial_transfers.csv",
    colClasses = c(code = "character")
  )
  ```
  The CSV affects assignments but is absent from `input_paths`, so it is not in
  `small_inputs_md5` and the read-only verifier cannot detect a change.
- **Proposed fix:** Add a named `geography_partial_transfers` entry to
  `input_paths` and read via that entry. Its MD5 will then be sealed and rechecked.

### Round 2 Issue 5: Exit gate does not yet verify common four-/six-term design support

- **File:** `scripts/R/91_i1_latest_gate2.R:886`
- **Category:** Domain Correctness / Errors
- **Severity:** Medium
- **Current:** `exit_window_support` reports aggregate observed rows/events by
  outcome, but not support by I1 group, year and target arm. It also does not save
  a predeclared estimation-row key proving that four- and six-term models will use
  identical outcome/window samples.
- **Proposed fix:** Before regression, export support by
  `outcome × year × I1`, assert nonzero S/C/B/N support and within-arm target
  variation, and save one row-key RDS per outcome/window. Both model builders must
  consume that key; only the interaction columns may differ.
- **Rationale:** The risk panel is now substantively present, closing the major
  prior omission. This remaining check is needed to implement the user's explicit
  four-term request without accidental sample changes or unidentified terms.

### Round 2 Issue 6: Legacy target aliases still point to raw rather than 10pp units

- **File:** `scripts/R/91_i1_latest_gate2.R:331`
- **Category:** Domain Correctness / Polish
- **Severity:** Low
- **Current:**
  ```r
  SO2Target = SO2Target_raw,
  CODTarget = CODTarget_raw
  ```
- **Proposed fix:** Remove the ambiguous aliases from new regression panels or add
  an explicit comment/assertion that every new estimator formula may use only
  `SO2Target_10pp` and `CODTarget_10pp`. Apply the same construction when the CESD
  estimation panel is materialized.
- **Rationale:** The scale is now correctly frozen, so this is no longer a factor-
  of-ten gate failure. The aliases nevertheless make regression-code reversion to
  raw units unnecessarily easy.

### Round 2 disposition of the original 13 issues

| Prior issue | Status after Round 2 |
|---|---|
| 1. Source/output/hash mismatch | **Partial:** source and verifier fixed; clean rebuild pending |
| 2. Unusable CARD links encoded zero | **Closed** |
| 3. Missing exit risk panel | **Closed**, with common-design support check still needed |
| 4. Non-atomic publication | **Closed** |
| 5. Verifier mutates release | **Closed** |
| 6. Unsealed CESD dependency | **Closed** |
| 7. Unfrozen 10pp scaling | **Closed**, ambiguous legacy aliases remain low risk |
| 8. I1 membership not asserted | **Closed** |
| 9. Invalid investment denominator | **Closed** |
| 10. ASIF files merely trusted | **Partial:** receipt/size binding added |
| 11. Verifier omitted / staging hash names | **Closed** |
| 12. NA-propagating assignment filter | **Closed** |
| 13. Undocumented verifier function | **Closed** |

### Round 2 gate decision

**Not yet approved for regression.** After fixing registry observability/chronology
and sealing the geography input, rebuild the release from clean staging and run
the read-only verifier. The ASIF receipt hardening and common four-/six-term
support artifacts should also be completed before estimation; the legacy target
aliases are a low-risk cleanup.

---

## Round 3 Final Source Gate

**Date:** 2026-11-10  
**Scope:** Focused read-only review of the remaining Round 2 source issues.

### Findings

- Placeholder statuses (`暂无`, `未公开`, `暂未公开`, `未知`) and approval-before-
  establishment chronologies are now explicitly unobserved; combined,
  cancellation-only and revocation-only outcomes remain missing for these cases.
  Exclusion counts are exported and the verifier checks the rule.
- The accepted ASIF receipt is now bound to current file size and nanosecond
  modification time, while its accepted SHA-256 values are cross-checked against
  the reference manifest. The check passes on the current files (observed
  rounding differences are only -256 ns and +1,280 ns, within the declared 1 ms
  tolerance).
- `geography_2005_partial_transfers.csv` is now a named, hashed input and is
  rechecked by the read-only verifier.
- Raw target aliases have been removed from the newly constructed ASIF/exit
  panels; only explicit `_raw` and `_10pp` variables remain.
- Exit support is exported by outcome, year and I1 group. Exact row keys are saved
  for all 16 outcomes and verified against the risk panel. Static and event-study
  support now require all 4 I1 groups, all 8 transition years and positive SO2
  and COD target variation in every S/C/B cell.
- The data.table runtime bug initially found in Round 3 (`by = .(outcome =
  outcome, I1)`) is fixed by grouping on `I1` and then adding the outcome label.
  A focused synthetic execution of the corrected aggregation succeeds.
- All four Gate 2 scripts parse successfully. No regression estimator is called.

### Round 3 issue count

- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0

### Gate decision

**APPROVED FOR CLEAN GATE 2 REBUILD.** The reviewed source is clear to rebuild
the versioned Gate 2 release. This is a source approval, not approval of the stale
pre-fix artifacts currently on disk. Regression may begin only after the old
task-generated release is safely archived/replaced, the master completes from
clean staging, and the read-only verifier passes against the newly sealed panels
and manifest.
