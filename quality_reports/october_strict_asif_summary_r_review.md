# R Code Review: 105_compare_october_strict_asif_summary.R
**Date:** 2026-11-12  
**Reviewer:** r-reviewer agent  
**Decision:** **REVISE before execution**

## Summary

- **Total issues:** 5
- **Critical:** 0
- **High:** 1
- **Medium:** 2
- **Low:** 2

The comparison logic is scientifically coherent. The October targets are correctly divided by 10, while the current `_10pp` targets remain unchanged. The old `rprofit`/`rva` fields and current `rprofit_strict`/`rva_strict` fields have matching real-thousand-RMB units, and the report correctly discloses the different winsorization timing. The standardized difference uses the conventional equal-weight pooled cross-sample standard deviation. The current files also satisfy the intended I1 firm partition, and the HTML, plotting, data.table expressions, and 16-artifact/17-file transaction are internally consistent.

The release should nevertheless not run yet because the input checks do not authenticate either dataset. The script hashes whatever files are present and records those hashes afterward; a modified file with the same schema and counts would pass. The current strict panel's computed MD5 does match its sealed gate-manifest MD5, and the reviewed October file has MD5 `8b9a54c20275f150ec264fa2123cc94e`, but the script does not assert either fact.

Read-only validation performed:

- Parsed the complete script successfully under R 4.5.2.
- Exercised the I1 composition block under installed data.table 1.18.2.1.
- Confirmed current files contain 839,292/120,218 and 821,206/118,616 row/firm counts.
- Confirmed both panels cover exactly 2001--2009, `Post == 1(year >= 2006)`, and each firm belongs to one I1 group in the current files.
- Confirmed the sums of group-specific unique-firm counts equal the total unique-firm counts (120,218 and 118,616).
- Confirmed current panel MD5 `0cb6c57cdb7b61e693501ac55d5a44a0` equals the strict gate manifest's sealed panel hash.
- Did **not** execute the report or create its work/final output directories.

## Issues

### Issue 1: Input hashes are recorded but never authenticated
- **File:** `scripts/R/105_compare_october_strict_asif_summary.R:130`
- **Category:** Reproducibility / Domain
- **Severity:** High
- **Current:**
  ```r
  old <- as.data.table(readRDS(old_path))
  new <- as.data.table(readRDS(new_path))
  new_manifest <- readRDS(new_manifest_path)
  old_hash <- tools::md5sum(old_path)
  new_hash <- tools::md5sum(new_path)
  new_manifest_hash <- tools::md5sum(new_manifest_path)
  ```
  The checks at lines 146--165 validate schema, counts, keys, status, and target finiteness, but do not compare the computed hashes with reviewed expected hashes. The publication check at line 539 only proves that the inputs did not change *during this run*.
- **Proposed fix:**
  ```r
  expected_old_md5 <- "8b9a54c20275f150ec264fa2123cc94e"
  expected_new_md5 <- unname(
    new_manifest$artifact_md5[["asif_strict_2004_panel.rds"]]
  )

  stopifnot(
    identical(unname(old_hash), expected_old_md5),
    length(expected_new_md5) == 1L,
    identical(unname(new_hash), expected_new_md5)
  )
  ```
  In addition, bind the October target convention to a reviewed provenance object (for example, load the sealed October `results.rds` and assert `target_scale == 10`) rather than relying only on the current source code. If the gate manifest itself has an accepted external hash or verifier, assert/run that before trusting its embedded artifact hash.
- **Rationale:** Counts and column names do not identify an exact research release. A same-sized altered panel would silently generate a different comparison while the HTML continued to call it the “exact saved” and “verified” sample. This is the only gate-blocking issue.

### Issue 2: I1 firm shares rely on an unstated one-group-per-firm invariant
- **File:** `scripts/R/105_compare_october_strict_asif_summary.R:291`
- **Category:** Domain / Errors
- **Severity:** Medium
- **Current:**
  ```r
  old[, .(rows = .N, firms = uniqueN(firm_id)), by = I1]
  ...
  i1_composition[, `:=`(
    row_share = rows / sum(rows),
    firm_share = firms / sum(firms)
  ), by = sample]
  ```
  The later assertions check only `row_share`; they neither establish that each firm has one I1 assignment nor verify that the group firm counts form a partition.
- **Proposed fix:**
  ```r
  stopifnot(
    old[, all(uniqueN(I1) == 1L), by = firm_id]$V1 |> all(),
    new[, all(uniqueN(I1) == 1L), by = firm_id]$V1 |> all(),
    i1_composition[sample == "October", sum(firms)] == uniqueN(old$firm_id),
    i1_composition[sample == "Current strict", sum(firms)] == uniqueN(new$firm_id),
    all(abs(i1_composition[, sum(firm_share), by = sample]$V1 - 1) < 1e-12)
  )
  ```
  Prefer a simpler data.table expression such as `old[, uniqueN(I1), by = firm_id][, all(V1 == 1L)]` to avoid relying on pipe precedence inside `stopifnot()`.
- **Rationale:** If a firm changes I1 group, it is counted in multiple group numerators and `firms / sum(firms)` no longer means the share of sample firms. The current files pass this invariant, but the script should enforce it. Exact year coverage, `Post` construction, and stable city/industry fields should likewise be asserted if Issue 1 is not resolved with immutable input authentication.

### Issue 3: Plot text is below the project review threshold
- **File:** `scripts/R/105_compare_october_strict_asif_summary.R:346`
- **Category:** Figures
- **Severity:** Medium
- **Current:**
  ```r
  theme_custom(11)
  ```
  The year plot repeats the same setting at line 366.
- **Proposed fix:**
  ```r
  theme_custom(14)
  ```
  If the figures are intended only for the HTML report, document that exception and render-test the output at its displayed width.
- **Rationale:** The project R-review convention calls for a base font size of at least 14 for publication/projection readability. The otherwise appropriate manual palette, transparent backgrounds, dimensions, labels, and bottom legend all pass.

### Issue 4: Full wide panels remain resident although only 13 fields are used
- **File:** `scripts/R/105_compare_october_strict_asif_summary.R:130`
- **Category:** Errors / Professional polish
- **Severity:** Low
- **Current:**
  ```r
  old <- as.data.table(readRDS(old_path))
  new <- as.data.table(readRDS(new_path))
  ```
- **Proposed fix:**
  ```r
  old <- as.data.table(readRDS(old_path))[, ..required_old]
  new <- as.data.table(readRDS(new_path))[, ..required_new]
  ```
  Because the required vectors are currently declared after loading, move those declarations above the reads. Authenticate the files before discarding columns.
- **Rationale:** The compressed strict panel alone is about 228.5 MiB and expands substantially in memory. Retaining unused columns increases peak memory and makes the report less robust on a fresh machine without improving any output.

### Issue 5: Work directories are created before input preflight completes
- **File:** `scripts/R/105_compare_october_strict_asif_summary.R:37`
- **Category:** Error handling
- **Severity:** Low
- **Current:**
  ```r
  dir.create(file.path(work_root, "tables"), recursive = TRUE)
  dir.create(file.path(work_root, "figures"), recursive = TRUE)
  ```
  Input reads and all scientific assertions follow at lines 130--318.
- **Proposed fix:**
  ```r
  # Complete all read-only input, provenance, and scientific assertions first.
  dir.create(file.path(work_root, "tables"), recursive = TRUE)
  dir.create(file.path(work_root, "figures"), recursive = TRUE)
  ```
  Alternatively, wrap the work-directory lifecycle in an error handler that removes only the newly created empty/staging directory after a pre-publication failure.
- **Rationale:** A failed input assertion leaves `.work` behind, and the next run stops at line 36. Deferring the mutation makes preflight failures safely retryable.

## Requested Checks That Pass

### Comparability and units

- Old `SO2Target` and `CODTarget` are multiplied by 0.1; current `SO2Target_10pp` and `CODTarget_10pp` are multiplied by 1. This correctly places both releases in 10-percentage-point units.
- Old `rprofit`/`rva` and new `rprofit_strict`/`rva_strict` are all real thousand RMB. The new strict fields preserve the old economic constructs while changing the final-sample winsorization order; the HTML callout accurately discloses that distinction.
- The script uses finite observation counts separately for each variable and sample, so different outcome availability is not hidden.

### Standardized difference

The formula at lines 246--251,

```r
(current_mean - october_mean) /
  sqrt((october_sd^2 + current_sd^2) / 2)
```

is the conventional equal-weight pooled-SD standardized mean difference for a descriptive comparison of two separately constructed samples. Its sign is clearly labeled as current minus October, and finiteness is asserted.

### HTML, figures, and data.table runtime

- Dynamic HTML table values and headers are escaped.
- The installed data.table 1.18.2.1 accepts the grouping and update expressions used in the I1/year blocks; no strict single-symbol filter problem was found.
- The script parses under R 4.5.2.
- Figure scales, colors, labels, dimensions, and transparent backgrounds are explicit.
- No forbidden firm-ID matching is attempted, and the report explicitly warns that these are not matched-firm changes.

### Transactional artifact verification

- Five tables written as RDS+CSV produce 10 artifacts.
- HTML + bundle produce 2 artifacts.
- Two figures written as PNG+PDF produce 4 artifacts.
- Total hashed artifacts are therefore exactly 16; adding `manifest.rds` gives exactly 17 final files.
- The pre-publication inventory is exact, every artifact is hashed, publication is by directory rename, the final directory is read back, input/code/artifact hashes are recomputed, and a verification failure rolls the directory back.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 1 |
| Functions | Yes | 0 |
| Domain Correctness | No | 1 |
| Figures | No | 1 |
| RDS Pattern | Yes | 0 |
| Comments | Yes | 0 |
| Error Handling | No | 2 |
| Polish | No | 1 |

## Gate Decision

**REVISE before execution.** Authenticate the October and strict-panel bytes against accepted hashes (Issue 1). Issues 2--5 are recommended before release; Issue 2 is particularly important if hash authentication is not made immutable. After the provenance guard is added, a focused parse/static re-review is sufficient before running the report.

---

## Round 2: Frozen-input provenance patch

**Date:** 2026-11-12  
**Decision:** **APPROVED FOR EXECUTION**

The prior High-severity blocker is resolved at lines 136--160. The script now:

1. declares exact frozen MD5 values for the October stayer panel, current strict panel, and strict gate manifest;
2. requires the complete named observed hash vector to be `identical()` to that frozen vector; and
3. independently requires the strict panel's observed MD5 to equal the panel hash embedded in the sealed gate manifest.

Read-only confirmation found all three current bytes equal their declared hashes:

| Input | Frozen and observed MD5 |
|---|---|
| October `stayer_sample.rds` | `8b9a54c20275f150ec264fa2123cc94e` |
| Strict `asif_strict_2004_panel.rds` | `0cb6c57cdb7b61e693501ac55d5a44a0` |
| Strict gate `manifest.rds` | `e4df01e843719c20902e1e7aaea3b71e` |

The strict panel hash also equals `new_manifest$artifact_md5[["asif_strict_2004_panel.rds"]]`. I parsed the current script and directly exercised these exact `identical()` guards under R 4.5.2; they pass. No work or final output directory exists, and the report was not executed during review.

The patch changes only provenance enforcement. It does not alter target scaling, variable mappings, standardized differences, I1 composition, figures, HTML, or publication logic. The original Medium/Low recommendations remain non-blocking because immutable authentication now guarantees the reviewed inputs, including their one-I1-per-firm property.

### Round 2 gate decision

**APPROVED FOR EXECUTION.** The sole blocking issue is closed. The script now fails closed on the exact three reviewed inputs and preserves independent gate-manifest linkage for the strict panel.
