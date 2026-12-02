# R Code Review: end-2005 geography correction

**Date:** 2026-10-24  
**Reviewer:** r-reviewer agent  
**Status:** Final targeted static re-review complete; all three remaining Medium findings closed. Script 34/build not executed.

## Summary

- **Total open issues:** 2
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 2 — accepted advisory polish; no further style loop requested.
- **Quality score:** **98/100 — static source review**, up from 88/100. This exceeds the project's source-quality gates but does not certify built panels, sample counts, or estimates.
- **Scoring:** Same reviewer rubric as the preceding report: 100 minus 3 per open Medium and 1 per open Low. This is a reviewer assessment, not output from the automated quality scorer.
- **Disposition:** No open Critical/High/Medium finding remains in this bounded review. The inventory/extract provenance link, missing-code handling, and candidate RDS bundle are closed against the current code. The missing numbered sections and large script-32 console prints are also fixed.

Scope: scripts 29, 30, 32, 33, 34, `geography_2005_crosswalk.R`, and `geography_2005_cesd_measures.R`. The applicable review skill, `.claude/rules/r-code-conventions.md`, `.claude/agents/r-reviewer.md`, and `quality_reports/plans/2026-10-23_historical_geography_2005_audit.md` were read completely. The skill's older `.Codex/rules/r-code-conventions.md` reference is absent; the requested `.claude` standards were used. The skill informed the systematic category checks and report-only workflow.

The final pass is deliberately limited to the requested closures and the finalized optional CSV; it retains the prior end-to-end source review rather than reopening style work. Only this report was written. No source edits, pipeline runs, model fits, data writes, or large-data rehashes were performed by this reviewer. Other agents' changes were preserved.

## Closed findings and latest changes

Line numbers below refer to the source fingerprints at the end of this report.

| Finding | Re-review evidence | Status |
|---|---|---|
| Inventory extracts were not bound to the source manifest — Medium | Script 29:23–24 hashes inputs before reads; 93 checks identical hashes afterward; 94–101 saves nonmissing hashes for both exact extracts. Script 33:18–25 verifies original sources and requires exactly the expected two extract paths with matching hashes before reading them. The current small inventory manifest contains that exact pair with nonmissing hashes. | Closed in source; current manifest schema checked |
| Missing codes disappeared from the lookup — Medium | Resolver:50–51 now uses `sort(unique(as.character(codes)), na.last = TRUE)`. The missing-code row remains available to `match()`, and the loop at 69–71 retains it as unresolved. The synthetic test:53–56 checks one retained row, `city_resolved == FALSE`, and `unresolved_code`. | Closed in source; test read and parsed, not executed by reviewer |
| Candidate diagnostics lacked an RDS bundle — Medium | Script 32:59–66 saves coverage, candidate and disagreement tables, actual legacy map, generic-name exclusions, input/code hashes, and session information to `historical_geography_candidates.rds`. | Closed in source |
| Large script-32 console prints | Script 32 now exports evidence and ends with one concise `message()` at 67–68; the large table `print()` calls are removed. | Closed for script 32; loop progress elsewhere remains advisory |
| Missing numbered sections | Script 32 has sections 0–3; script 33 has sections 0–2; script 34 now has `0. Setup` followed by its existing numbered sections. | Closed |
| Keshan correction retained the old analytical province | Script 34:84–89 carries `prov_original` and sets `prov = as.integer(province_2005)`. Script 33:51/68–75 retains the old province and propagates the corroborated county/city/province repair. | Closed in source; not an open Critical |
| Failed rerun could mix corrected panel versions | Script 34:16–20 refuses an existing final directory and creates a distinct stage. Lines 270–298 complete checks and the manifest, record final-directory panel paths, validate absolute parent containment, and rename the stage only afterward. | Closed in source; no build run |
| Unsafe surviving-prefix or prefecture-name-stem fallback | Resolver:69–103 checks non-generic county identity first, leaves unsupported historical counties unresolved, and limits the municipality special case to direct municipalities. Documented aliases remain explicit. | Closed in source |
| Generic `城区` could become a unique diagnostic candidate | Script 32:28–34 excludes generic names before candidate matching. The old saved `440602 -> 4415` diagnostic is not evidence about current code. The new exact-code documented alias maps `440602` to Foshan separately. | Closed in source |
| City-only code ignored a named province-direct county | Resolver:224–230 distinguishes a successful county-name match from a nonmissing ordinary prefecture and holds a conflicting matched county even when its prefecture is missing. The Jiyuan case is present in the synthetic test:49–52. | Closed in source |
| Preparation was not bound to audited row crosswalks | Script 33:101–109 records source, crosswalk, ancestor, reference, inventory, exception and code fingerprints. Script 34:30–38 verifies the recorded source/crosswalk/ancestor/reference/code/exception hashes before preparation. The separate upstream extract gap is now closed above. | Closed in source |

### Finalized additional-city CSV

`scripts/config/geography_2005_documented_city_changes.csv` is now present and included in this review, together with the complete evidence report `quality_reports/geography_2005_additional_city_changes.md`.

- The loader at resolver:21–28 reads the file with character identifiers and explicit missing values, rejects duplicate keys, and adds it to the reference fingerprint paths returned at line 40.
- The integration at resolver:159–166 applies exact source-code rows, validates target-city/county membership, and retains each source URL and note. It does not restore the rejected generic-prefix fallback.
- A lightweight independent configuration check passed: exact five-column schema, nine unique six-digit source keys, four-digit valid prefectures, populated source/notes, and all six nonmissing successor counties under their stated end-2005 city.
- The remaining three county values are intentionally missing for `320283`, `440682`, and `440782`. Their cities remain resolved; the helper does not fill a non-unique county from its name.
- The CSV agrees with the supplied evidence sidecar for the four intra-city change clusters. This reviewer read that evidence; the primary orders were not downloaded again.
- The final concurrent diff adds `code_valid_in_recorded_year` and `code_vintage_status` at resolver:186–190 and carries them into prepared panels at script 34:84–88. These are diagnostic fields only: they distinguish contemporaneous, retired/retrofitted, and unlisted identities without adding a sample restriction. Both changed files were re-read for this diff and parsed; the hashes below include it.
- The subsequent record-level partial-transfer rules still take precedence over code lookup results. Nothing in the optional CSV relaxes the separate Ningxia holds.

The partial-transfer CSV contains **10 rules with three distinct statuses**: `unresolved_partial_transfer`, `unresolved_boundary_continuity`, and `unresolved_boundary_vintage`. Its schema and year bounds were checked in the preceding pass; its fingerprint is unchanged. The resolver uses each rule's status, so precautionary holds are not relabeled as confirmed splits. Earlier incomplete evidence work was not scored as a completed-claim defect.

The main workflow reports 75 corroborated ASIF ancestral repairs, including seven Keshan records, and a successful script-29 rerun with exit code 0. The reviewer checked the integration and current inventory-manifest schema, but did not rerun the pipelines, rehash their large inputs, or independently certify the repair counts.

## Issues

### Issue 1: Per-dataset progress messages exceed the section-level console convention

- **File:** `scripts/R/29_geography_2005_inventory.R:38`; also line 80 and `scripts/R/33_geography_2005_mapping_audit.R:98`
- **Category:** Console
- **Severity:** Low — accepted advisory
- **Current:**
  ```r
  message("Reading original geography: ", dataset)
  message("Summarizing prepared assignments: ", dataset)
  message(dataset, ": ", toJSON(tables[[dataset]], pretty = TRUE))
  ```
  These statements occur inside dataset loops.
- **Proposed fix:**
  ```r
  message("Original geography inventory saved for ASIF and CESD.")
  ```
  If revisited, use one completion message after each major section and keep per-dataset details in the existing saved tables.
- **Rationale:** The project convention permits at most one progress message per major section. This is log hygiene only; it does not alter assignment, samples, or estimates. No further change is requested for this review's completion.

### Issue 2: Some non-mathematical lines exceed the 100-character convention

- **File:** `scripts/R/32_geography_2005_candidates.R:39`; further examples in script 33:72, script 34:33/142/169, and resolver:63/87/132
- **Category:** Polish
- **Severity:** Low — accepted advisory
- **Current:**
  ```r
  fwrite(codes[in_history == FALSE][order(-rows)], file.path(out_dir, "codes_outside_2000_2009.csv"), bom = TRUE)
  ```
- **Proposed fix:**
  ```r
  fwrite(
    codes[in_history == FALSE][order(-rows)],
    file.path(out_dir, "codes_outside_2000_2009.csv"),
    bom = TRUE
  )
  ```
- **Rationale:** These file-operation, metadata and assertion lines are not covered by the mathematical-formula exception. Optional wrapping would ease review. No further style loop is requested; no mixed pipe style, tab indentation, or logical `T`/`F` shortcut was found in the earlier checks.

## Sample rules, measurements, and historical-model separation

- **ASIF ordering is preserved:** scripts 01/19 first form the target-key/industry-joined panel, then identify city/industry switchers, then require finite targets. Script 34 follows that existing order. It does not add a pre/post survival requirement. Moving switch detection ahead of those joins would itself change the inherited sample rule and is not recommended as a silent review fix.
- **CESD ordering is preserved:** the raw 2001–2009 history supplies invalid-assignment and city/industry switch flags; whole firms are excluded before manufacturing/target restrictions, followed by the existing one-pre/one-post requirement. No assignment is frozen at 2005.
- **Unchanged rules do not imply unchanged membership:** unresolved holds, recovered aliases, and corrected cities can alter eligibility under the same filters. Actual changes require the first build's flow tables and firm-level switch flags; this static review cannot certify their magnitudes.
- **CESD measures:** the completed helper was read end-to-end against scripts 23/26. Its 16 raw-measure cleaning fields, kg-to-ton conversions, positive-only logs, denominators, inclusive 1% accounting tolerance, unit floor, shares and facility indicators match the earlier preparation. Zero recoding is pollutant-specific, keeps rows, and leaves generation/removal/facilities and prevalidated shares unchanged. Helpers copy inputs and have no estimator/file-write dependency. Its source hash is unchanged on this final pass.
- **Common outcomes:** script 34 checks specified outcomes on common firm-year keys. This is not an exhaustive comparison of every non-geographic field or a complete explanation of every membership change.
- **Historical outputs:** script 34 writes a new staged/versioned data bundle and explicitly records that regressions were not rerun. No estimator calls, model-object loads, or historical model/slide writes were found in the reviewed scope. Its manifest warns that new ASIF source-row positions are not historical post-merge model positions.
- **Target scope:** target values are checked against the unchanged register; city identity and aliases are checked separately. Original target-document territorial footnotes are expressly not re-audited. City-name agreement is not represented as proof of territorial allocation.

## Verification and limits

The final targeted pass successfully parsed all seven reviewed R sources plus `test_geography_2005_crosswalk.R` and `test_geography_2005_cesd_measures.R` using **R 4.5.2**; installed **data.table 1.18.2.1** was checked. The four R snippets in this final report were also parsed without evaluation.

The startup emitted locale warnings about `C.UTF-8`. An initial base-R CSV-reader check failed under that locale; rerunning the small check with the project's Windows `.UTF-8` setting and `data.table::fread` succeeded. This was a diagnostic-reader issue, not evidence of malformed configuration or a source-script failure.

Checks were confined to source parsing, existing small aggregate/reference tables, small manifest metadata, the nine-row alias validation, the unchanged exception configuration, and source/configuration fingerprints. No target script or helper function was evaluated in this final pass. Synthetic tests were read and parsed, **not run by this reviewer**; reports that they passed belong to the main workflow.

Script 34 and all other pipelines, regressions, reference downloads, and full source-data verification were not run by this reviewer. Old aggregate outputs are not treated as proof that the latest mapping has been regenerated. The owning workflow must generate script 33's mapping from the current inventory and finalized CSV, then verify the build's sample flows, assertions, preservation checks and published-bundle hashes. This report closes source findings; it does not pre-approve those runtime results.

## Checklist Summary

Each open issue has one primary category; counts do not double-count cross-file findings. “Yes” means no open issue in the applicable static checks, not that the pipeline ran.

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes — numbered sections fixed | 0 |
| Console Output | Advisory — loop progress accepted | 1 |
| Reproducibility | Yes — extract provenance closed | 0 |
| Functions | Yes | 0 |
| Domain Correctness | Yes — earlier findings closed | 0 |
| Figures | N/A — no figures in scope | 0 |
| RDS Pattern | Yes — candidate bundle added | 0 |
| Comments | Yes | 0 |
| Error Handling | Yes — missing-code edge fixed | 0 |
| Polish | Advisory — line lengths accepted | 1 |

## Open issues by script

Cross-file findings appear against each affected file; these counts do not sum to the two unique issues.

| Script | Critical | High | Medium | Low |
|---|---:|---:|---:|---:|
| 29_geography_2005_inventory.R | 0 | 0 | 0 | 1 |
| 30_geography_2005_reference_screen.R | 0 | 0 | 0 | 0 |
| 32_geography_2005_candidates.R | 0 | 0 | 0 | 1 |
| 33_geography_2005_mapping_audit.R | 0 | 0 | 0 | 2 |
| 34_prepare_geography_2005_panels.R | 0 | 0 | 0 | 1 |
| geography_2005_crosswalk.R | 0 | 0 | 0 | 1 |
| geography_2005_cesd_measures.R | 0 | 0 | 0 | 0 |

## Reviewed source fingerprints

SHA-256 of the current reviewed sources, synthetic-test sources, and both configuration CSVs. These identify source/configuration contents, **not generated panels or model results**. The finalized nine-row CSV is included. Subsequent changes require a targeted re-review.

| File | SHA-256 |
|---|---|
| `scripts/R/29_geography_2005_inventory.R` | `D89FB320D83CA2595A7BE49646563F8ED9EA43A53A01945EE8AC36744437E4E2` |
| `scripts/R/30_geography_2005_reference_screen.R` | `B8C16E01B83D896A8DDEEA4FFA2143953925731BFA326E4277C874AB9136912B` |
| `scripts/R/32_geography_2005_candidates.R` | `AB86778BF5D8FD0D88E7C11BDEB1644AB57E9F1C538BA586DD8334C83F46DCDD` |
| `scripts/R/33_geography_2005_mapping_audit.R` | `4FDA285E1159A130391FA823FCAD8C28528F02899293669451FD8120281878F0` |
| `scripts/R/34_prepare_geography_2005_panels.R` | `2A482695E0622B05859494177C2DC40AF5BFC4690B45CBE3E289F0ED3443AB19` |
| `scripts/R/geography_2005_crosswalk.R` | `2DF93658E67E142F022B80BCAF8E69A6BC9B75B448BB046215173E306AF825C9` |
| `scripts/R/geography_2005_cesd_measures.R` | `BF23FFFF69B871787B3934FF5F4EDEBB9C7147741BBDCB104AD0DA431A738908` |
| `scripts/R/test_geography_2005_crosswalk.R` | `E8E9A910FFBC91EA4108F1E63801D50B8BA519E5F8847328F835FE7A86057B47` |
| `scripts/R/test_geography_2005_cesd_measures.R` | `DE66B8A064EB4F927A0414498C4316281CA6B3F424C6405EE9EB4DBA17D9B467` |
| `scripts/config/geography_2005_partial_transfers.csv` | `886E03A732D6D847BD2EB478C46F4C98E44D368E07435B1094DAB73C794E7C24` |
| `scripts/config/geography_2005_documented_city_changes.csv` | `F08D91F0426BABE01DF0049D9EE8DB662B9618914E560E75398953AEA3BE77FD` |
