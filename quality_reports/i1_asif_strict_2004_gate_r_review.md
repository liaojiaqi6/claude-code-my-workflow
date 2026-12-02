# R Code Review: I1 ASIF Strict 2004 Gate
**Date:** 2026-11-11  
**Reviewer:** r-reviewer agent

## Summary

- **Scripts reviewed:**
  - `scripts/R/100_i1_asif_strict_2004_gate.R`
  - `scripts/R/101_i1_asif_strict_2004_verify.R`
- **Round 1 issues:** 6
- **Round 2 prior issues closed:** 6 of 6
- **Round 2 new remaining issues:** 1
- **Round 3 remaining issues:** 0
- **Round 4 remaining source issues:** 0
- **Round 5 remaining source issues:** 0
- **Round 6 remaining source issues:** 0
- **Round 7 remaining source issues:** 0
- **Round 8 remaining source issues:** 0
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0
- **Latest gate decision:** **APPROVED**

> The six detailed issues below preserve the Round 1 audit trail and are all
> closed in the current source. Round 2 identified one new peak-memory blocker,
> which is closed in Round 3; see the appended sections.

The requested 2004 formula is implemented exactly as sales revenue minus
beginning inventory plus ending inventory. The production script preserves the
reported field, applies the approved final-sample pooled 0.5/99.5 winsorization,
recomputes generated value added and investment after cleaning, and contains no
regression call. Both scripts parse, and the winsor helper passes a synthetic
pooled-quantile test.

Round 1 did not approve publication because the accepted raw DTA was not hashed,
the verifier did not reconstruct the strict sample or all outcome identities,
diagnostic files were not exactly sealed, and publication lacked final-path
rollback verification. The current source closes each of those findings; the
Round 2 section documents the subsequently found peak-memory risk and Round 3
documents its closure.

No project gate, report, or regression was run during this review. No strict
work or final output directory was created.

## Review evidence

### Correct scientific construction

- The exact 2004 identity is:

  ```r
  gross_output_formula :=
    sales_revenue_raw - beginning_inventory + ending_inventory
  ```

  The exact accepted source fields and thousand-RMB units are preserved in the
  manifest. Reported gross output is retained separately and is not relabelled
  as recovered reported output.
- The hard checks reproduce the approved source profile: 278,984 accepted 2004
  rows, 272,727 positive, 5,006 zero and 1,251 negative constructed values, and
  no finite reported 2004 gross-output value.
- The actual restriction logic first applies entry/survival-span eligibility,
  then financial/employment row cleaning, then requires the cleaned panel to
  retain every year from the firm's original first through last year and at
  least four years. This correctly rejects internal gaps or any financially
  invalid year inside the original span.
- `winsorize_with_diagnostic()` computes type-7 0.5th/99.5th percentiles on all
  finite observations pooled across the final strict panel. A synthetic check
  confirmed pooled bounds, tail replacement, and preservation of missingness.
- Generated value added uses completed gross output, and the real outcome and
  investment formulas are applied only after the final strict panel and pooled
  winsorization have been constructed.
- Neither script loads fixest nor calls `feols()`, `fepois()`, `lm()`, `glm()`,
  or any project regression script. `model_count_planned = 90L` is metadata
  only. These scripts cannot run a regression.

## Issues

### Issue 1: The raw ASIF source is not authenticated at the time it is read

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:102-115,129-137,447-460`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:41-60`
- **Category:** Reproducibility / Provenance
- **Severity:** Critical
- **Current:** The producer compares a SHA-256 string stored in the old base
  manifest to a hard-coded expected string, but never hashes `raw_path` itself.
  It then reads the current DTA bytes. The new `input_md5` covers only the
  preferred panel and base manifest:

  ```r
  input_md5 <- tools::md5sum(c(preferred_path, base_manifest_path))
  accepted_asif_sha256 = base_manifest$accepted_dataset_sha256[[raw_path]]
  ```

  The verifier repeats the manifest-to-manifest comparison and likewise never
  authenticates the DTA that supplied the three 2004 formula fields.
- **Proposed fix:** Hash the actual raw file before `read_dta()` and require it
  to equal the accepted SHA-256. Store that newly computed value, include the
  raw path in the input inventory, and recompute it independently in script 101:

  ```r
  accepted_sha256 <-
    "37d83c26962c24f73894ca1d6fee099f47e47f8fa36fe596e4cd10a44a7142a7"
  actual_sha256 <- hash_file_binary(raw_path, "sha256")
  stopifnot(identical(actual_sha256, accepted_sha256))

  input_md5 <- tools::md5sum(c(
    preferred_path, base_manifest_path, raw_path
  ))
  manifest$accepted_asif_sha256 <- actual_sha256
  ```

  Script 101 should source the same binary-hash helper or implement an
  independent binary SHA-256 calculation and compare current raw bytes to the
  manifest and accepted constant.
- **Rationale:** A stale base manifest can describe an accepted file while a
  different DTA exists at the same path. Hard-coded row counts and sign counts
  do not cryptographically identify all source values used in the formula.

### Issue 2: The verifier does not reconstruct the exact restriction order or final sample

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:229-298,468`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:91-127`
- **Category:** Domain Correctness / Verification
- **Severity:** High
- **Current:** Script 100 combines all financial and employment restrictions
  in one filter and saves one combined flow row:

  ```r
  strict_financial <- strict_span[
    is.finite(total_assets) & ... & employment >= 30 & ...
  ]
  ```

  Script 101 checks only that the published final rows satisfy the end-state
  conditions. It never rebuilds span eligibility, applies the restrictions to
  the preferred panel in the declared order, validates each flow stage, or
  proves exact equality of final `record_id` values and ordering. A proper
  subset with omitted eligible firms would pass.
- **Proposed fix:** Materialize and save a flow row after each of the seven
  approved steps. In script 101, independently rebuild the completed-output
  preferred panel from the sealed preferred panel and inventory extract, apply
  each restriction in order, recompute the flow, and assert:

  ```r
  stopifnot(
    identical(rebuilt_flow, manifest$tables$strict_sample_flow),
    identical(rebuilt_strict$record_id, panel$record_id)
  )
  ```

  Remove the duplicate descriptive “Final strict nonmover panel” flow entry or
  mark it explicitly as a summary rather than a restriction.
- **Rationale:** Final-condition checks prove validity of retained rows but not
  completeness or faithful execution of the approved sample-construction
  sequence.

### Issue 3: Value-added and investment recomputation are not independently verified

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:215-216,333-395`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:129-177`
- **Category:** Domain Correctness / Verification
- **Severity:** High
- **Current:** The producer's formulas match the plan, but script 101 verifies
  only real output, real value added, `Post`, and two denominator conditions. It
  does not verify:

  - `va_generated_completed = gross_output_completed - intermediate + vat`;
  - real sales, profit, or fixed-capital identities;
  - exact within-firm lag year, original fixed assets, or real fixed capital;
  - the consecutive-year investment numerator;
  - the raw investment-rate identity and its missingness mask;
  - the pooled 0.5/99.5 investment-rate bounds and transformed field;
  - the nine final outcome transformations.

  The separate `investment_rate_winsorization.rds` is never read by the
  verifier.
- **Proposed fix:** Recompute all identities independently, using a copied panel
  ordered by `firm_id, year`, and compare with `all.equal()` including missing
  values. For example:

  ```r
  check <- copy(panel)
  setorder(check, firm_id, year)
  check[, `:=`(
    expected_lag_year = shift(year),
    expected_lag_orig = shift(fixed_assets_orig),
    expected_lag_rfixed = shift(rfixed_strict)
  ), by = firm_id]
  check[, expected_consecutive := year - expected_lag_year == 1L]
  check[, expected_investment := fifelse(
    expected_consecutive,
    (fixed_assets_orig - expected_lag_orig) / ipj * 100,
    NA_real_
  )]
  check[, expected_valid_rate :=
    expected_consecutive &
      is.finite(expected_lag_rfixed) & expected_lag_rfixed > 0]
  check[, expected_rate := fifelse(
    expected_valid_rate,
    expected_investment / expected_lag_rfixed,
    NA_real_
  )]
  ```

  More concretely, recompute the three lag columns by firm, calculate
  `(fixed_assets_orig - lag_fixed_assets_orig) / ipj * 100` only for consecutive
  years, reconstruct the positive-lag-capital mask and raw rate, then recompute
  the pooled type-7 rate bounds and compare both the field and saved diagnostic.
  Also verify all real and transformed outcomes from their declared inputs.
- **Rationale:** These are central scientific outcomes. A verifier that checks
  only denominator admissibility can accept an incorrect numerator, lag, rate,
  winsorized rate, or transformed outcome.

### Issue 4: The pre-estimation gate does not prove outcome-specific model support

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:397-429`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:179-193`
- **Category:** Domain Correctness / Error Handling
- **Severity:** High
- **Current:** The producer saves outcome-by-year counts and checks target
  variation only in the full panel by I1 group and year. The verifier requires
  merely that every outcome has at least one finite value somewhere. Neither
  script asserts positive finite deflators in the final panel or the exact
  outcome-complete group/year/target support needed for static and event models.
  The planned restricted 2002--2007 investment event support is not checked.
- **Proposed fix:** Assert, for every scheduled outcome and supported event
  year, that the outcome-complete sample contains the required I1 groups,
  multiple cities, nonzero variation in both 10pp targets, and the 2005
  reference year. Explicitly enforce the investment event window and check:

  ```r
  stopifnot(
    all(is.finite(panel$pj) & panel$pj > 0),
    all(is.finite(panel$ipj) & panel$ipj > 0),
    all(is.finite(panel$SO2Target_10pp)),
    all(is.finite(panel$CODTarget_10pp))
  )
  ```

  Save and independently verify a model-support table keyed by outcome, year,
  I1 group and applicable event window.
- **Rationale:** Aggregate panel support can conceal an outcome-specific empty
  group, missing reference year, or zero target variation that makes a planned
  regression unidentified or changes its event support.

### Issue 5: Published artifact verification checks a count, not the exact release

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:43-55,440-476`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:61-64,138-159,195-196`
- **Category:** RDS / Reproducibility / Transactional Publication
- **Severity:** High
- **Current:** The manifest hashes only the two data RDS artifacts. It does not
  hash any of the 16 diagnostic RDS/CSV files. The verifier accepts any 17 CSV
  or RDS files in the gate directory:

  ```r
  table_files <- list.files(gate_root, pattern = "\\.(csv|rds)$", full.names = TRUE)
  stopifnot(length(table_files) == 17L)
  ```

  It does not require the exact eight table stems, exact RDS/CSV pairs, or
  equality between published RDS tables and `manifest$tables`. The data
  directory's exact three-file inventory is also not asserted.
- **Proposed fix:** Add named hashes for every diagnostic RDS and CSV, assert
  the exact expected filenames in both directories, and verify each RDS table
  against the corresponding manifest object. For example:

  ```r
  table_stems <- c(
    "formula_2004_diagnostic", "completed_output_coverage_by_year",
    "strict_sample_flow", "winsorization_diagnostics",
    "investment_rate_winsorization", "outcome_support_by_year",
    "group_year_support", "investment_diagnostics"
  )
  expected_gate <- c(
    "manifest.rds",
    as.vector(outer(table_stems, c(".rds", ".csv"), paste0))
  )
  stopifnot(setequal(basename(list.files(gate_root)), expected_gate))
  ```

  Store and recompute stable hashes for all 16 diagnostic files.
- **Rationale:** A cardinality-only test passes when one required file is
  replaced by an unrelated or stale file. CSV diagnostics are declared release
  artifacts and must be sealed too.

### Issue 6: Publication is not followed by final-path verification and rollback

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:478-490`
- **Category:** Error Handling / Transactional Publication
- **Severity:** High
- **Current:** The script rolls back the data directory if the second rename
  fails, but once both renames succeed it immediately announces success. It
  never runs script 101 against the final paths, and therefore cannot roll back
  a release that fails formula, sample, artifact, or hash verification.
- **Proposed fix:** After both renames, source script 101 in an isolated
  environment inside `tryCatch()`. On failure, rename `gate_final` back to
  `gate_work` and `data_final` back to `data_work`, require both rollbacks to
  succeed, and stop with the verifier error. Announce publication only after
  final-path verification passes.
- **Rationale:** Atomic renames prevent partial file writes, but they do not
  prove scientific completeness. The project's established release pattern
  requires independent readback verification before a final directory is
  accepted.

## Checklist Summary

| Category | Pass | Issues |
|---|---|---:|
| Structure and headers | Yes | 0 |
| Console output | Yes | 0 |
| Reproducibility and source provenance | No | 1 Critical |
| Function design/documentation | Yes | 0 |
| Exact 2004 formula | Yes | 0 |
| Strict restriction implementation | Yes | 0 |
| Exact restriction-flow verification | No | 1 High |
| No-gap logic | Yes | 0 |
| Pooled 0.5/99.5 winsorization | Yes | 0 |
| Value-added/investment construction | Yes | 0 |
| Value-added/investment verification | No | 1 High |
| Outcome/model support gate | No | 1 High |
| Artifact inventory and hashes | No | 1 High |
| Transactional publication | No | 1 High |
| Regression-free gate | Yes | 0 |
| Polish | Yes | 0 |

## Positive findings

- The user-specified accounting formula, source fields, units and source label
  are exact and auditable.
- Reported output is preserved separately; 2004 constructed output is never
  represented as a reported field.
- The strict final-sample logic correctly requires original-span endpoints,
  at least four years, and complete within-span continuity after row cleaning.
- Nonpositive completed output remains in the panel and diagnostics; the log is
  created only for strictly positive real output.
- All requested level variables are winsorized on the pooled final panel rather
  than within year or group, using explicit type-7 quantiles.
- The producer recomputes generated value added, real outcomes, investment
  changes and rate denominators on the strict panel in the intended order.
- Work and final paths are versioned, existing releases are protected, and the
  two-directory rename sequence rolls data back if the gate rename fails.
- Both scripts are regression-free and explicitly label the output as a
  pre-estimation gate.

## Gate conclusion

**REVISE.** Do not publish this gate or authorize the planned 90 regressions
until the raw DTA is authenticated directly, the exact strict sample and all
outcome/investment identities are independently reconstructed, model-specific
support is asserted, the complete artifact inventory is hashed, and final-path
verification is integrated with rollback.

---

## Round 2 review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `D576FC140BF53FF5013847721DA57E07`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `A44BDFA07510903511AF8C1D0533E523`

### Round 2 summary

- **Round 1 findings closed:** 6 of 6
- **New Critical:** 0
- **New High:** 1
- **New Medium:** 0
- **New Low:** 0
- **Gate decision:** **REVISE**

Both revised scripts parse successfully. No gate, final output, or regression
was run. The four strict work/final directories remained absent throughout the
review.

### Closure of Round 1 findings

| Round 1 finding | Status | Current evidence |
|---|---|---|
| Raw ASIF source not authenticated | Closed | Both scripts compute SHA-256 directly from the current DTA with `digest(..., file = TRUE, serialize = FALSE)`, compare it with the accepted constant/manifest, and record the raw SHA-256 alongside MD5 hashes for the preferred panel and base manifest in an exact input inventory. |
| Exact restriction order/sample not reconstructed | Closed | Producer and verifier implement the same eight named stages separately. The verifier rebuilds from the sealed preferred panel plus inventory extract, compares the complete eight-row flow with both published RDS and manifest table, orders by firm/year, and requires exact final `record_id` order equality. |
| Value-added/investment identities incomplete | Closed | The verifier reconstructs completed generated value added, all six pooled winsors and their diagnostics, every real outcome, all within-firm lags, consecutive-year investment, positive lag-capital mask, raw rate, pooled rate winsor, all nine transformations, and the investment diagnostics. |
| Outcome/model support incomplete | Closed | The producer and verifier require positive finite deflators and finite targets, construct the full outcome × supported year × four-I1-group grid, use 2002–2007 for the three investment outcomes and 2001–2009 otherwise, and assert rows, multiple cities, both target standard deviations, and 2005 reference support. |
| Artifact inventory/hashes incomplete | Closed | The data directory is restricted to its exact three files. The gate directory is restricted to its manifest plus nine RDS/CSV pairs. All data artifacts and all 18 diagnostic artifacts are hashed, and every published RDS table is compared with its manifest copy. |
| No final-path verification/rollback | Closed | After both atomic renames, script 100 sources script 101 in an isolated environment. Any verifier error renames both final directories back to their work paths and stops; success is announced only after verification. |

### New Issue 7: Full-width stage copies remain live during a second complete verification pass

- **File:** `scripts/R/100_i1_asif_strict_2004_gate.R:125-136,238-323,579-607`;
  `scripts/R/101_i1_asif_strict_2004_verify.R:38-40,163-286,371-494`
- **Category:** Reproducibility / Memory / Error Handling
- **Severity:** High
- **Current:** The preferred-panel RDS is already about 285 MB compressed and
  expands substantially in memory. Script 100 retains all of these full-width
  data.tables simultaneously because each remains bound to a distinct name:

  ```r
  preferred
  strict_span
  strict_complete
  strict_employment
  strict_current_assets
  strict_fixed_assets
  strict_depreciation
  strict
  ```

  It then invokes script 101 without removing them. The verifier loads another
  `preferred`, `panel`, and `inventory`, copies the preferred panel into
  `rebuild`, creates successive full-width restriction subsets, and later copies
  the final panel into `check`. The producer performs no garbage collection
  after line 197. This can make a scientifically correct gate fail or thrash on
  an otherwise supported machine, and an out-of-memory termination can occur
  after expensive raw hashing and reconstruction.
- **Proposed fix:** Reuse one stage object during production or remove each
  superseded stage immediately after its flow row is recorded. Before invoking
  script 101, preserve only scalar publication counts, remove every large
  producer object, and force collection:

  ```r
  published_rows <- nrow(strict)
  published_firms <- uniqueN(strict$firm_id)
  rm(
    preferred, strict_span, strict_complete, strict_employment,
    strict_current_assets, strict_fixed_assets, strict_depreciation,
    strict, span, remaining, inventory
  )
  invisible(gc(full = TRUE))
  ```

  Use `published_rows` and `published_firms` in the final message. In script
  101, after exact record-ID and flow equality is established, remove
  `preferred`, `rebuild`, `value`, `span`, `remaining`, and `inventory` before
  constructing `check`, followed by `gc(full = TRUE)`. Alternatively, use one
  reassigned `value` object for the producer's eight stages and explicitly
  collect before final-path verification.
- **Rationale:** The final-path verifier is intentionally a second independent
  full reconstruction. Independence does not require retaining the producer's
  multiple gigabytes of obsolete intermediate subsets. Peak-memory control is
  necessary for reproducible completion of this large-panel gate.

### Round 2 checklist

| Category | Pass | Remaining issues |
|---|---|---:|
| Exact 2004 formula and raw SHA-256 | Yes | 0 |
| Exact eight-stage restriction order | Yes | 0 |
| Exact final record IDs | Yes | 0 |
| No-gap logic | Yes | 0 |
| Pooled level/rate winsorization | Yes | 0 |
| VA/real/lag/investment/rate identities | Yes | 0 |
| Outcome transformations/diagnostics | Yes | 0 |
| Exact model support/investment years | Yes | 0 |
| Exact files, hashes and manifest tables | Yes | 0 |
| Final verification and two-directory rollback | Yes | 0 |
| Regression-free gate | Yes | 0 |
| Peak-memory control | No | 1 High |

### Final Round 2 gate

**REVISE.** All six scientific, provenance, artifact and transactional findings
from Round 1 are closed. Before executing the gate, release obsolete full-width
producer stages and force garbage collection before the independent verifier.
No scientific formula or sample-definition change is required.

---

## Round 3 focused lifecycle review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `758F33EC2D6A40A4605BFAAB97438375`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `8D8768C9D67F2E696E9C5B1E9113E557`

### Round 3 summary

- **Round 2 peak-memory issue:** Closed
- **Remaining Critical:** 0
- **Remaining High:** 0
- **Remaining Medium:** 0
- **Remaining Low:** 0
- **Gate decision:** **APPROVED**

Both current scripts parse successfully. No gate, output, verifier, or
regression was executed, and all strict work/final directories remained absent.

### Object-lifecycle verification

The producer now releases each large object only after its final use:

- `preferred`, `inventory`, `coverage_by_year`, and `eligible_span_ids` are
  removed after completed-output coverage, the original firm span, and the
  first eligible full-width subset have been constructed.
- Each full-width restriction stage is removed immediately after the next
  stage and its flow count exist. `strict_fixed_assets` is retained through the
  depreciation filter; `strict_depreciation` is retained through final firm
  selection; neither is removed prematurely.
- `span` remains available through the original-endpoint continuity merge and
  is removed only after manifests and final scalar counts are complete.
- The final strict panel remains available through all winsorization, real and
  investment construction, diagnostic tables, support assertions, panel RDS,
  artifact hashes, manifests, and `final_rows`/`final_firms`. It is removed only
  before the final-path verifier reloads the published release.
- All other large support/diagnostic objects are removed after their RDS/CSV
  files, hashes, and manifest copies have been created. `gc(full = TRUE)` runs
  before publication and therefore before `sys.source()` starts the independent
  second pass.

The verifier lifecycle is also safe:

- `preferred` is removed only after `rebuild <- copy(preferred)`.
- `rebuild` is removed only after completed-output coverage, the original span,
  first flow row, and first eligible subset have been materialized.
- The single reassigned `value` object carries stages 2–7, avoiding six
  simultaneously named full-width copies.
- `rebuilt`, all flow/restriction intermediates, `inventory`, the 2004 panel
  subset, and coverage table remain live through exact table and record-ID
  comparisons, then are removed before `check <- copy(panel)`.
- The published panel remains available for final restriction/winsor checks and
  the concluding row/firm message; no required object is removed before its last
  use.

### Scientific-logic check

The patch changes object lifetime and final-message inputs only. It preserves
the 2004 formula, eight restriction filters and their order, no-gap definition,
pooled winsorization, real/value-added/investment identities, model-support
years, artifact inventories and hashes, and two-directory rollback behavior.
The final message now uses scalar counts captured before freeing `strict`, which
is semantically identical to the former `nrow(strict)` and
`uniqueN(strict$firm_id)` expressions.

### Final Round 3 gate

**APPROVED.** The explicit `rm()`/`gc(full = TRUE)` lifecycle closes the Round 2
peak-memory High without premature removal or scientific changes. The strict
pre-estimation gate may be executed; its embedded final-path verifier must still
pass before any of the planned regressions are authorized.

---

## Round 4 focused Windows streaming-hash review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `C291726C805C8DD0E63FE831C7346AF2`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `DED918DB4B307A76ED2B48EF184D9F7B`

### Round 4 summary

- **Remaining source issues:** 0
- **Gate decision:** **APPROVED**

Both scripts parse successfully. The replacement helper in each script opens
the path through a binary connection, registers deterministic connection
cleanup, and passes that connection to OpenSSL:

```r
hash_sha256_stream <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  as.character(openssl::sha256(connection))
}
```

### Focused findings

1. **The Windows `digest(file = TRUE)` failure is closed.** The code no longer
   asks `digest` to perform file-access handling. Base R opens the existing path
   explicitly in binary mode and OpenSSL consumes the live connection. A direct
   test on `AGENTS.md` produced
   `d78ac2eb41db8288e754e780e9fbaae2ee7bc1f7c6090c0abb4cbd3e6aac2dca`
   from both the R helper and PowerShell `Get-FileHash -Algorithm SHA256`.

2. **The implementation remains streaming and memory-safe.** OpenSSL dispatches
   connection inputs to its `connectionhashes()` implementation, rather than
   the raw-vector or character hashing paths. Therefore the large DTA is read
   progressively from the connection instead of being loaded into an R raw
   vector. A connection-count test confirmed that `on.exit(close(connection))`
   leaves no open connection after the helper returns.

3. **Producer and verifier authenticate the same current bytes independently.**
   Script 100 hashes `raw_path` before reading its accounting fields and requires
   the accepted SHA-256 constant. Script 101 separately opens and hashes the same
   final `raw_path`, compares it with the published manifest, and also reconciles
   the exact input inventory. Any source change between construction and final
   verification causes rollback.

4. **Code sealing remains valid.** `code_paths` still contains scripts 100 and
   101 plus the shared helper. The manifest therefore seals both independent
   OpenSSL implementations, and script 101 recomputes `code_md5` from those exact
   paths. Both scripts load `openssl` at startup, and session information records
   the runtime package environment.

5. **The reviewed lifecycle and science are unchanged.** The only substantive
   source change is the hash dependency/helper and its call sites. The explicit
   `rm()`/`gc(full = TRUE)` lifecycle remains in place. The 2004 formula,
   restriction sequence, winsorization, outcomes, investment calculations,
   support checks, artifacts, and rollback path are unaffected.

### External execution-state note

No final data or gate directory exists. However, contrary to the task-state
description, two empty work directories from the failed runtime attempt were
present at the end of this review:

- `Data/derived/i1_latest_asif_20261110/.strict_2004_output_work`
- `output/i1_latest_20261110/asif_strict_2004_output/.gate_work`

Both contained zero children and had timestamps of 2026-11-11 23:41:17. This
review did not create or modify them. Script 100 deliberately requires both work
paths to be absent, so they must be removed or archived before rerunning. This is
an external cleanup precondition, not a source-code revision.

### Final Round 4 gate

**APPROVED.** The documented OpenSSL connection implementation closes the
Windows file-access failure while preserving streaming SHA-256 authentication,
independent final verification, code provenance, and peak-memory protections.
After the two empty stale work directories are cleared, the strict gate may be
rerun; its embedded verifier must pass before regressions are authorized.

---

## Round 5 focused hash-scalar normalization review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `E957BABD11E0D86A25A23B727EBE04A5`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `56F68F819738FD9056FE997F3D43F7D3`

### Round 5 summary

- **Remaining issues:** 0
- **Gate decision:** **APPROVED**

Both hash helpers now return:

```r
unname(unclass(as.character(openssl::sha256(connection))))
```

This is the appropriate normalization for strict `identical()` checks. The
OpenSSL character rendering retains hash-specific classes; `unclass()` removes
those attributes and `unname()` guarantees no name attribute remains. A direct
test established that the result is a length-one base character vector with
`attributes(value) == NULL`. Its text still exactly matched PowerShell SHA-256
for `AGENTS.md`:

`d78ac2eb41db8288e754e780e9fbaae2ee7bc1f7c6090c0abb4cbd3e6aac2dca`.

Replacing only the normalized return expression with the former classed
`as.character(...)` expression in memory reproduced the exact Round 4 hashes
for both scripts. Therefore no formula, restriction, artifact, lifecycle,
verification, rollback, or other scientific logic changed. Both current scripts
parse successfully.

The code-provenance contract remains valid: script 100 hashes both current
scripts in `code_md5`, and script 101 recomputes those exact paths. The new
normalization is therefore bound into the manifest and independently checked.
All strict work and final directories were absent at the end of this review.

### Final Round 5 gate

**APPROVED.** Plain-scalar normalization closes the class-sensitive
`identical()` failure while preserving the exact streaming SHA-256 bytes and all
previous scientific, memory, provenance, and transactional safeguards.

---

## Round 6 focused data.table grouping review

**Review date:** 2026-11-11  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `5940BA5B7B9A3CE98786EAD591AE9092`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `E62861A9F2CF92E0C98624224330E9E3`

### Round 6 summary

- **Remaining issues:** 0
- **Gate decision:** **APPROVED**

Both model-support loops now aggregate only on columns present in the analysis
table and add the scalar outcome label afterward:

```r
value <- data[
  year %in% supported_years & is.finite(get(outcome)),
  .(
    rows = .N,
    firms = uniqueN(firm_id),
    cities = uniqueN(city),
    so2_target_sd = sd(SO2Target_10pp),
    cod_target_sd = sd(CODTarget_10pp)
  ),
  by = .(year, I1)
]
value[, outcome := outcome]
setcolorder(value, c("outcome", "year", "I1"))
```

This is exactly equivalent to first attaching a constant outcome-label column
to the eligible rows and grouping by that column, year, and I1. A synthetic
two-outcome comparison returned `identical()` tables with the intended schema:

`outcome, year, I1, rows, firms, cities, so2_target_sd, cod_target_sd`.

The subsequent complete-grid merge, missing-cell failure, target-variation
checks, 2005 reference support, sorting, RDS/CSV output, manifest copy, and
independent producer/verifier equality remain unchanged. Producer and verifier
use the same corrected schema, while the verifier still independently rebuilds
the statistics from the published panel.

Replacing only the revised aggregation blocks with the former failing
`by = .(outcome = outcome, year, I1)` expressions in memory reproduced both
Round 5 source hashes exactly. Thus no formula, sample, winsorization, outcome,
support definition, lifecycle, provenance, artifact, or rollback logic changed.
Both scripts parse successfully, and `code_md5` continues to bind their current
bytes.

The incomplete staging directories had been removed before this review. All
four strict work/final paths were absent at the end; this review created none.

### Final Round 6 gate

**APPROVED.** The corrected data.table scoping produces the exact intended
outcome × year × I1 support table and closes the runtime failure without any
scientific or release-contract change.

---

## Round 7 actual-year support review

**Review date:** 2026-11-12  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `A07ABE6E8811F8A9235C24BCDD7A67CA`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `241642FD46CFE33A00183D0CB815CDDF`

### Round 7 summary

- **Remaining issues:** 0
- **Gate decision:** **APPROVED**

### Domain and schedule findings

The revised mapping exactly partitions the nine outcomes:

- `asinh_real_investment`, `investment_rate_change_w005`, and
  `investment_rate_change_raw`: 2002–2007;
- `asinh_real_va`: 2001–2007;
- `ln_employment`, `ln_real_output`, `ln_real_sales`,
  `asinh_real_profit`, and `ln_real_fixed_capital`: 2001–2009.

This is scientifically preferable to manufacturing support. The completed
gross-output construction does not make missing 2008–2009 intermediate-input
and VAT accounting fields available, so generated value added remains missing
in those years. Excluding unsupported value-added years from the planned model
support is transparent and does not impute, carry forward, or substitute another
accounting concept. The updated approved plan states the same five/one/three
partition and explicitly prohibits imputation.

The mapping creates exactly 280 expected outcome × year × I1 cells:

- three investment outcomes × six years × four groups = 72;
- one value-added outcome × seven years × four groups = 28;
- five other outcomes × nine years × four groups = 180.

Every outcome retains the 2005 event-study reference year. The existing
complete-grid merge and fail-closed row/city/target-variation assertions still
apply to every one of these 280 keys.

### Producer/verifier symmetry and sealing

Scripts 100 and 101 independently declare byte-identical `outcome_years`
mapping blocks. The producer uses the mapping for both observed aggregation and
the expected support grid, then stores the named mapping in
`manifest$outcome_years`. The verifier reconstructs the mapping from its own
source, requires exact equality with the manifest, uses it independently for
observed aggregation and the expected grid, and still requires exact equality
with the published support RDS.

The broader `outcome_support_by_year` diagnostic remains unrestricted and will
therefore continue to disclose the missing 2008–2009 value-added rows rather
than hiding them. Only the model-support contract is limited to years with
actual accounting support.

Both scripts parse successfully. A direct schedule test confirmed the nine
named mappings, exact 280-cell cardinality, and 2005 inclusion for every
outcome. The source files remain included in `code_md5`, and no formula,
restriction, transformation, winsorization, lifecycle, artifact, or rollback
logic changed. All four strict work/final paths were absent at the end of this
review.

### Final Round 7 gate

**APPROVED.** The actual-year support mapping reflects observed accounting
availability, is independently reconstructed and manifest-sealed, preserves the
event reference year, and introduces no imputation or unsupported inference.

---

## Round 8 data.table self-reference comparison review

**Review date:** 2026-11-12  
**Source versions reviewed:**

- `100_i1_asif_strict_2004_gate.R` — MD5
  `A07ABE6E8811F8A9235C24BCDD7A67CA`
- `101_i1_asif_strict_2004_verify.R` — MD5
  `128FA3554EA87EA3A17F46D0C1F240A7`

### Round 8 summary

- **Remaining issues:** 0
- **Gate decision:** **APPROVED**

### Exact-comparison finding

The prior final-verifier rollback was correct fail-closed behavior, but its
trigger was a false negative: `identical()` compared a live `data.table` with a
serialized and reloaded `data.table`, including the process-specific
`.internal.selfref` external pointer. The new helper is appropriately narrow:

```r
same_table <- function(left, right) {
  identical(as.data.frame(left), as.data.frame(right))
}
```

Converting both arguments with `as.data.frame()` removes the `data.table` class
and its non-scientific internal self-reference/key/index metadata. It does not
coerce the columns. The subsequent `identical()` therefore still requires exact
column names and order, row order and row names, storage types, column classes
and attributes, and values; it introduces no numeric tolerance. A focused test
confirmed that a save/read round trip passes, while changing a value, changing
integer to double, reversing rows, reordering or renaming columns, or changing
factor-level metadata each fails.

Every reconstructed tabular contract now uses `same_table()`: the 2004 formula
diagnostic, completed-output coverage, strict sample flow (including the
manifest copy), each pooled-winsor diagnostic, the investment-rate winsor
diagnostic, outcome support, model support, group-year support, and investment
diagnostics. The verifier continues to compare published artifact and gate-file
MD5 vectors with strict `identical()`, so byte authentication and exact file
inventories are unaffected.

### Scientific logic, provenance, and state

Script 100 is byte-for-byte unchanged from Round 7. Script 101 changes only the
comparison helper and the reconstructed-table comparison call sites; the 2004
formula, restriction order, winsorization, generated outcomes, actual-year
support mapping, identities, and publication/rollback logic are unchanged.
Both scripts parse successfully. The producer's `code_paths` still includes the
verifier, and the verifier recomputes `manifest$code_md5`, so the revised
comparison implementation is sealed by the release provenance contract.

The failed release remains safely rolled back: both final directories are
absent, while the data and gate work directories remain present with three and
nineteen entries, respectively. This review did not modify or remove those
directories and did not run the project gate or any regression.

### Final Round 8 gate

**APPROVED.** The patch eliminates only process-local `data.table` pointer
false negatives while retaining exact scientific table equality, artifact-byte
integrity, code provenance, and fail-closed transactional publication.
