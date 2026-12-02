# R Code Review: 36_audit_industry_2002.R

**Date:** 2026-10-24  
**Reviewer:** r-reviewer agent  
**Status:** Final targeted re-review complete; both Medium findings closed in source.

## Summary

- **Total open issues:** 1
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 1 — accepted progress-message advisory
- **Quality score:** **99/100 — source/diagnostic review only**, up from 93/100.
- **Scoring:** Reviewer assessment: 100 minus 3 per Medium and 1 per Low; not an automated quality-score result.
- **Disposition:** No open Critical/High/Medium findings remain. This pass checked only the two audit-script fixes and their added test assertions; it did not restart the full review. The fixes add diagnostic distinctions without altering existing pipeline rules, industry assignments, or mover exclusions.

The script, including the exact-name extension, was read end-to-end. The review-r skill, complete `.claude/rules/r-code-conventions.md` and `.claude/agents/r-reviewer.md`, and the industry-audit plan were read. The older `.Codex/rules/r-code-conventions.md` path is absent. The skill informed the systematic checks and report-only workflow. The main report was read only to calibrate interpretation, not reviewed as a separate deliverable.

## Closed Medium findings

### Boundary-gap interpretation — closed

- **Source:** `scripts/R/36_audit_industry_2002.R:98`–120.
- The former broad flag is now explicitly named `cross_boundary_interval_only_change`. A separate `strict_boundary_pair` requires previous year 2002 and current year 2003. The firm-level `strict_boundary_only_change` requires at least one observed change, no missing history, and every observed change on a strict pair. Both flags are exported.
- **Test source inspected:** `scripts/R/test_industry_2002_audit.R:42`–55 distinguishes a 2001→2003 gap from a strict pair and checks a positive 2002→2003 case. Existing later-change and missing-history checks remain.
- The change resolves the naming/aggregation limitation. Neither flag establishes genuine activity changes or causal reclassification.

### Missingness versus observed-code switching — closed

- **Source:** `scripts/R/36_audit_industry_2002.R:220`–230.
- The original `uniqueN(code) > 1L` flags and original two-by-two export are preserved. New fields separately identify supplied/analytical missingness and observed-code switches using `uniqueN(code, na.rm = TRUE)`.
- The separate `ASIF_available_history_switch_missingness` export groups by those diagnostic flags and exports firm counts only, not firm identifiers.
- **Test source inspected:** lines 54–55 explicitly distinguish one known code plus NA from two observed codes. This tests the underlying counting distinction; source inspection confirms its integration into the new aggregate profile.
- No underlying sample or pipeline correction was introduced.

## Issues

### Issue 1: Per-dataset console messages exceed the section-level convention

- **File:** `scripts/R/36_audit_industry_2002.R:145`.
- **Category:** Console
- **Severity:** Low — accepted advisory
- **Current:**
  ```r
  message("Auditing supplied industry fields: ", dataset)
  ```
- **Proposed fix:** Optionally replace the loop message with one section-completion message:
  ```r
  message("Supplied industry-field diagnostics saved for ASIF and CESD.")
  ```
- **Rationale:** The project convention allows one progress message per major section. The current output is modest and has no analytical consequence; this is advisory, not a reason to change the stable source before completing the initial audit.

## Correctness checks and interpretation limits

- **Comparisons and denominators:** `differ_observed()` returns FALSE, not NA or a change, when either value is missing. Transition `pairs` counts consecutive *observations*, including gaps and missing-code pairs. An observed-code change rate must use `pairs - missing_code_pairs` within the selected year-pair stratum. The script does not itself compute an incorrect rate. Group-transition tables include changed-code pairs only; they are not denominators for all firms or all transitions.
- **Exact-name extension:** Matching is literal after `trimws()` against unique nonmissing reference labels. Unknown/missing names do not become disagreement flags. A matched name with a missing analytical code is not a comparable disagreement. For a future disagreement rate, use matched-name rows with observed analytical codes, not every raw row. Current annual outputs show no missing analytical two-digit codes.
- **Names are not ground truth:** `named_code` and name-based I1/I3 groups are hypothetical register lookups, not validated replacements. Exact-name discrepancies are **review flags**, not proven miscoding. Old/stale labels, sector splits, and already-harmonized numeric codes remain possible. No automatic name overwrite or label-based recode occurs. The main-reported 164 unadjudicated ASIF crosswalk-conflict rows were not adjudicated here.
- **Source linking:** `source_row` is assigned before the year restriction, matching the original-row contract of script 34. Prepared rows are matched by that key and checked against firm/year; retained rows also check analytical industry. The joined-ASIF comparison uses the existing pre-mover joined membership, not a newly invented raw-history exclusion rule.
- **Export safety:** All actual write paths are confined to `output/industry_2002_audit/diagnostics/`. Export callers produce aggregates or dictionaries/registers. Raw panels and firm-level flags are not saved. The export helper rejects `firm_id`, `firm_CESD`, `source_row` and `gqid` column names. No forbidden identifier column was found in the current saved aggregate bundle. Dictionary variable names are not exported firm-identifier values.
- **Reproducibility:** Inputs/source files are fingerprinted before and after work. In the earlier completed-run bundle, the recorded script fingerprint matched the then-reviewed source, and the recorded hashes of all three prepared panels agreed with the sealed geography manifest. Those were metadata comparisons, not fresh large-file hashes. The revised source retains the RDS provenance/session mechanism; the current rerun's artifacts were not rechecked in this targeted pass.
- **Causal/provenance boundary:** The 2002/2003 split is explicitly diagnostic, not proof of a particular supplied file's classification vintage. Neither observed code transitions nor name discrepancies establish true activity moves, and this review does not certify outcome-specific sample effects, crosswalk validity, or regression results.

## Verification and scope limitations

Earlier completed reviewer checks are retained: source parsing with R 4.5.2; short in-memory checks of missing-value comparison, `uniqueN` missingness, exact-trim/unknown-name matching and the broad boundary definition; existing aggregate-table and small-manifest inspection. Longer synthetic-helper commands that failed to launch were not counted as passed tests.

The main workflow previously reported two completed diagnostic runs with unchanged inputs and an isolated-test pass. In this final targeted pass, only the changed source, revised test source and this report were read, and their small source-file fingerprints recorded. The revised tests still load function definitions only, intercept audit exports in memory, and use synthetic observations. Their gap-not-strict, strict-positive and missing-versus-observed assertions were inspected, **not executed by the reviewer**. Previous exact-name uncertainty/no-mutation checks remain present.

The main workflow reported a rerun in progress when these fixes were submitted. Its completion and newly generated artifacts are not certified here. No further tests, audit/pipeline runs, firm-level reads, large-data scans or large-file rehashes were performed in this re-review.

Only this report was written. Diagnostic source, tests, data, existing pipelines, other agents' files and the main report were left unchanged. The score concerns reviewed source quality, not validated crosswalks, true firm moves or outcome-specific effects.

## Checklist Summary

Counts assign each issue to one primary category.

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Advisory | 1 |
| Reproducibility | Yes, within stated checks | 0 |
| Functions | Yes; vector-return helpers are appropriate here | 0 |
| Domain Correctness | Yes — boundary distinction fixed | 0 |
| Figures | N/A | 0 |
| RDS Pattern | Yes; aggregate bundle preserved | 0 |
| Comments | Yes; uncertainty is explicit | 0 |
| Error Handling | Yes — missingness separately profiled | 0 |
| Polish | Yes; no over-100-character lines in inspected source | 0 |

## Reviewed fingerprints

Current source snapshot, including both diagnostic fixes:

| File | Algorithm | Fingerprint |
|---|---|---|
| `scripts/R/36_audit_industry_2002.R` | SHA-256 | `046069D53319B7609202B8883F98E00455730CC3800080A5CC8DA3E03D5FFDB5` |
| `scripts/R/36_audit_industry_2002.R` | MD5 | `3516235142fa28a359e4cf0ba39a31db` |
| `scripts/R/test_industry_2002_audit.R` | SHA-256 | `6471CC9707D556B8F3D6246B67EF85ED8E92E21B5752D0425E0AB6E4E9CE7F3C` |

These supersede the earlier source fingerprints. They identify reviewed source/test contents, not a completed rerun or the correctness of underlying industry assignments.
