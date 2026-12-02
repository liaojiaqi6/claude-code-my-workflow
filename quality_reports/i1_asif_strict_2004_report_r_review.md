# R Code Review: `104_i1_asif_strict_2004_report.R`

**Date:** 2026-11-12  
**Reviewer:** r-reviewer agent  
**Current source MD5:** `474A98BAB89A2EAA2AA9E04564CF180A`  
**Round 2 source MD5:** `ADEFDAD9AEC0244C1BF56F7605FA9EF7`  
**Round 1 source MD5:** `A385A237065F92E5EF7817F8609A39AD`

## Latest decision

**APPROVED (Round 3).**

All three blocking Round 1 findings are closed, and the data.table 1.18 static-
filter runtime failure is fixed. Exact scientific identities,
the normalized 2005 plot reference, direct-input hashes, and the independently
declared 13-table / 11-figure-stem / 50-artifact / 51-file release contract now
fail closed. One Low documentation item remains and does not block execution.

## Round 1 summary (historical)

- **Total issues:** 4
- **Critical:** 0
- **High:** 2
- **Medium:** 1
- **Low:** 1
- **Report executed during review:** No
- **Report work/final directories created during review:** No

### Verified scientific statements

Read-only inspection of the sealed result tables confirms:

- 90 models, 754 coefficients, 234 test rows, 18 sample contracts, and 280
  Six/Four comparison rows;
- all 18 Six/Four contracts use identical row vectors;
- exactly two static coefficients have Holm-adjusted `p < 0.10`:
  - real fixed capital, full Six, `cod_S`, estimate `0.03138681`, Holm
    `p=0.04532070`;
  - real investment, full Six, `cod_S`, estimate `0.25114063`, Holm
    `p=0.07195622`;
- both estimates are positive COD-target × SO2-only cross paths, and the
  corresponding full-Six joint all-lead tests reject at Holm 5%;
- full Six rejects the Holm-adjusted all-lead test for 8 of 9 outcomes;
- restricted Four rejects for 6 of 9 outcomes;
- raw investment-rate change is the only outcome passing in both models;
- the final strict-flow row is exactly 821,206 rows and 118,616 firms;
- the 2004 formula narrative matches the sealed construction: main-business
  product sales minus beginning inventory plus ending inventory.

The current result manifest's estimator/helper hashes all match the on-disk
sources. No October/November historical estimate or release comparison appears
in the report.

### Verified inventory and plotting mechanics

- 13 named tables × RDS/CSV = 26 artifacts;
- two ladder stems plus nine event stems = 11 stems / 22 PNG/PDF artifacts;
- HTML plus the RDS bundle add two artifacts, for exactly 50 hashed artifacts;
- the manifest is the 51st final file;
- the report script parses under R 4.5.2;
- a synthetic `ggplot_build()` under ggplot2 4.0.3 confirms that
  `geom_errorbar(..., orientation="y", xmin=..., xmax=...)` is valid;
- figure dimensions are explicit, the palette is fully manual, the theme is
  consistent, and no default ggplot color scale leaks through;
- table cells and headers are escaped in the correct order (`&` before `<`,
  `>`, and `"`); remaining link/path strings derive only from hard-coded safe
  outcome and artifact identifiers.

## Issues

### Issue 1: Hard-coded scientific claims are guarded only by counts

- **File:** `scripts/R/104_i1_asif_strict_2004_report.R:216`
- **Also:** `scripts/R/104_i1_asif_strict_2004_report.R:398`,
  `scripts/R/104_i1_asif_strict_2004_report.R:404`,
  `scripts/R/104_i1_asif_strict_2004_report.R:405`
- **Category:** Domain Correctness
- **Severity:** High
- **Current:**

  ```r
  stopifnot(
    nrow(key_static) == 2L,
    nrow(key_event) == 3L,
    nrow(contracts) == 18L,
    all(contracts$same_rows)
  )
  ```

  The HTML then states exact outcome/path/sign/pre-trend identities and fixed
  metrics such as `821,206`, `118,616`, `8 of 9`, and `6 of 9`.
- **Problem:** Two different static rows, three different event rows, or a
  different pattern of pre-trend rejections could satisfy the current counts
  while making the headline false. The panel metrics and formula prose are also
  literal strings rather than values selected from exact gate keys. The final
  verifier checks only the presence of two generic phrases, so it would not
  detect a stale or false scientific narrative.
- **Proposed fix:** Select and assert the exact scientific keys before building
  HTML. At minimum:

  ```r
  expected_static <- data.table(
    outcome = c("ln_real_fixed_capital", "asinh_real_investment"),
    model_type = "Joint",
    path_model = "Six",
    path = "cod_S"
  )
  observed_static <- key_static[, .(
    outcome, model_type, path_model, path
  )][order(outcome)]
  stopifnot(
    identical(
      as.data.frame(observed_static),
      as.data.frame(expected_static[order(outcome)])
    ),
    all(key_static$estimate > 0)
  )

  pre_all <- pretrend_tests[test == "pre_all"]
  stopifnot(
    pre_all[path_model == "Six", sum(p_holm < 0.05)] == 8L,
    pre_all[path_model == "Four", sum(p_holm < 0.05)] == 6L,
    identical(
      pre_all[, .(pass_both = all(p_holm >= 0.05)), by = outcome]
        [pass_both, outcome],
      "investment_rate_change_raw"
    )
  )

  final_flow <- sample_flow[
    stage == "At least four years and no within-span gaps after cleaning"
  ]
  stopifnot(
    nrow(final_flow) == 1L,
    final_flow$rows == 821206L,
    final_flow$firms == 118616L
  )
  ```

  Read the gate manifest as a hashed input and assert its exact formula
  expression/label before emitting the construction prose. Build metrics and
  rejection counts from these exact selected rows rather than duplicating
  literals. Extend the post-publication HTML checks to the derived values.
- **Rationale:** The narrative is part of the scientific release. Exact row-key
  guards prevent a numerically valid but substantively false report.

### Issue 2: Final artifact verification trusts manifest-provided filenames

- **File:** `scripts/R/104_i1_asif_strict_2004_report.R:454`
- **Category:** Reproducibility
- **Severity:** High
- **Current:**

  ```r
  expected_files <- c("manifest.rds", names(published$artifact_md5))
  stopifnot(
    published$table_count == 13L,
    published$figure_stem_count == 11L,
    length(published$artifact_md5) == 50L,
    setequal(actual_files, expected_files)
  )
  ```

- **Problem:** This proves that the directory agrees with its own manifest, but
  not that it contains the exact 13 required table stems, 11 required figure
  stems, HTML, and bundle. A wrong table or figure can replace a required one
  while preserving 13/11/50 counts and passing `setequal()`. Duplicate manifest
  names and exact 51-file cardinality are also not asserted independently.
- **Proposed fix:** Independently declare `expected_table_names` and
  `expected_figure_stems`, construct the exact 50-name artifact vector, and
  compare it with the published hash names.

  ```r
  expected_artifacts <- c(
    "results.html", "report_bundle.rds",
    file.path("tables", unlist(lapply(
      expected_table_names,
      function(x) paste0(x, c(".rds", ".csv"))
    ))),
    file.path("figures", unlist(lapply(
      expected_figure_stems,
      function(x) paste0(x, c(".png", ".pdf"))
    )))
  )
  expected_artifacts <- gsub("\\\\", "/", expected_artifacts)
  stopifnot(
    length(expected_artifacts) == 50L,
    !anyDuplicated(expected_artifacts),
    identical(sort(names(published$artifact_md5)), sort(expected_artifacts)),
    length(actual_files) == 51L,
    identical(sort(actual_files), sort(c("manifest.rds", expected_artifacts)))
  )
  ```

- **Rationale:** Exact cardinality and exact membership are separate release
  contracts. The verifier must derive both independently of the manifest under
  test.

### Issue 3: Event lines and ribbons bridge the omitted 2005 reference

- **File:** `scripts/R/104_i1_asif_strict_2004_report.R:269`
- **Category:** Figures
- **Severity:** Medium
- **Current:**

  ```r
  geom_vline(xintercept = 2005, linetype = "dashed") +
  geom_ribbon(aes(ymin = conf_low, ymax = conf_high)) +
  geom_line() +
  scale_x_continuous(breaks = sort(unique(value$year)))
  ```

- **Problem:** Coefficient rows correctly omit 2005, but `geom_line()` and
  `geom_ribbon()` connect 2004 directly to 2006. The resulting interpolation
  draws a non-normalized path and confidence band through the year whose event
  coefficient is fixed to zero. The 2005 tick is also absent. The subtitle says
  “omitted,” but the geometry still visually implies an estimated value there.
- **Proposed fix:** For plotting only, append one 2005 row with
  `estimate=conf_low=conf_high=0` for every observed outcome × path × model
  series, sort by year, include 2005 in axis breaks, and label it as the
  normalized reference. Keep exported coefficient tables unchanged.
- **Rationale:** Event-study figures should display the omitted category's
  normalization or break the pre/post lines; they should not interpolate a
  confidence band across it.

### Issue 4: Report helper functions are undocumented

- **File:** `scripts/R/104_i1_asif_strict_2004_report.R:104`
- **Also:** lines 110, 114, 121, 128, 140, and 154
- **Category:** Functions
- **Severity:** Low
- **Current:** Seven non-trivial presentation helpers are defined without
  roxygen-style parameter and return documentation.
- **Proposed fix:** Add concise roxygen blocks, especially for
  `html_table()`, `theme_project()`, and `save_figure()`.
- **Rationale:** The report's escaping, formatting, and dual-format figure
  publication behavior are release-critical and should be explicit.

## Checklist Summary

| Category | Pass | Issues |
|---|---:|---:|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 1 |
| Functions | No | 1 |
| Domain Correctness | No | 1 |
| Figures | No | 1 |
| RDS Pattern | Yes | 0 |
| Comments | Yes | 0 |
| Error Handling | Yes | 0 |
| Polish | Yes | 0 |

## Final decision

**REVISE.** The sealed results support the current prose, and no likely ggplot,
data.table, HTML-escaping, or file-write runtime error was found. Add exact
narrative-row guards, independently reconstruct the final artifact inventory,
and correct the event-reference geometry before running script 104. The helper
documentation issue is non-blocking.

---

## Round 2 pre-execution re-review

**Review date:** 2026-11-12  
**Source MD5:** `ADEFDAD9AEC0244C1BF56F7605FA9EF7`

### Round 2 summary

- **Round 1 issues closed:** 3 blocking issues of 3
- **Remaining Critical:** 0
- **Remaining High:** 0
- **Remaining Medium:** 0
- **Remaining Low:** 1 documentation-only item
- **Round 2 decision:** **APPROVED**

The current script parses under R 4.5.2. The exact on-disk scientific guard was
evaluated against the sealed tables and passed. Ten direct input files now have
finite hashes, including the gate manifest used for the formula assertion. No
report output or work directory was created.

### Round 1 closure

| Prior issue | Status | Round 2 evidence |
|---|---|---|
| 1. Scientific prose guarded only by counts | Closed | The script asserts exact static keys, signs, exact event keys, Six/Four all-lead rejection counts, the sole outcome passing both, the exact final flow stage/row/firm counts, formula input coverage, absence of reported 2004 output, and the exact formula expression. |
| 2. Manifest-derived artifact inventory | Closed | Thirteen table names and eleven figure stems are declared independently. The script constructs the exact 50 artifact names, requires them before hashing, and then requires the exact 51-file final inventory and exact manifest hash-name membership. |
| 3. Event geometry bridged the omitted reference | Closed | Each outcome receives a plot-only zero row at 2005 for every actually available path/model series. Axis breaks include 2005; event coefficient exports remain unchanged. |
| 4. Missing helper documentation | Open, Low | The presentation helper functions remain undocumented. This has no scientific, runtime, or release-integrity effect. |

### Scientific guard verification

The parsed source expressions—not retyped approximations—were evaluated against
the sealed inputs. They require:

- exactly the two positive full-Six `cod_S` static rows for real fixed capital
  and real investment;
- exactly the three full-Six `so2_C` Holm-significant event rows for output in
  2006/2008 and sales in 2008;
- 8/9 Six and 6/9 Four all-lead Holm rejections;
- raw investment-rate change passing in both models and every other Six outcome
  rejecting;
- exactly one flow row named “At least four years and no within-span gaps after
  cleaning,” containing 821,206 rows and 118,616 firms;
- 278,984 accepted 2004 rows, 278,984 finite formula inputs, zero finite
  reported gross-output values, and the exact sales-minus-beginning-plus-ending
  inventory expression.

The late Round 2 fixes correctly close the two remaining provenance ambiguities:

- `gate_root/manifest.rds` is now a named member of `input_paths`, so the exact
  bytes used for the formula assertion are sealed in `input_md5` and rechecked
  after publication;
- final-flow metrics are selected by the exact final-stage label and require
  `nrow(final_flow) == 1L`, rather than relying on table row order.

### Event-reference construction

Read-only reconstruction produced exactly 90 reference rows: ten available
path/model series for each of nine outcomes. Every reference row has
`year=2005`, `estimate=0`, `conf_low=0`, and `conf_high=0`. No restricted-Four
`so2_C` or `cod_S` reference row is invented because those series are absent
from the coefficient table. The plot value is ordered by path, model, and year
before drawing ribbons and lines, while the exported 610 estimated event rows
remain untouched.

### Exact release inventory

The independent contract is internally exact:

- 13 table stems × RDS/CSV = 26 files;
- 11 figure stems × PNG/PDF = 22 files;
- `results.html` and `report_bundle.rds` = 2 files;
- 50 hashed artifacts plus `manifest.rds` = 51 final files.

The work-directory check includes hidden files and rejects extras before the
manifest is written. The final verifier includes hidden files, requires the
independently declared 51-name set, requires the manifest's 50 hash names to
match the independently declared artifact set, authenticates every byte, and
rechecks all ten direct inputs plus the current report source.

### Round 2 final decision

**APPROVED.** Script 104 is ready for execution. The current sealed results
support every scientific statement; the 2005 normalization is represented
correctly in figures; HTML escaping and ggplot construction remain valid; and
the transactional verifier now authenticates exact content and exact inventory.
The remaining helper-documentation issue is non-blocking.

---

## Round 3 data.table runtime-fix review

**Review date:** 2026-11-12  
**Source MD5:** `474A98BAB89A2EAA2AA9E04564CF180A`

### Round 3 summary

- **Runtime fix:** **APPROVED**
- **Scientific/result logic changed:** No
- **New issues:** 0
- **Report final/work paths:** Both absent and clean for rerun

The failed execution completed the full sealed-results verification and stopped
before producing report artifacts. The empty failed work directory was archived
outside the active paths. This review did not execute script 104 or create any
report output.

### Static-filter validation

All three formerly failing single-symbol static filters now use explicit
logical comparisons:

```r
static_ladder <- copy(coefficients[dynamic == FALSE])
joint_static <- coefficients[model_type == "Joint" & dynamic == FALSE]
key_static <- coefficients[dynamic == FALSE & p_holm < 0.10]
```

The current script parses. The exact parsed assignment expressions were
evaluated against the sealed coefficient table under installed data.table
1.18.2.1 and returned the required 144, 90, and 2 rows, respectively. Every
selected row has `dynamic == FALSE`; the two Holm-10% rows remain exactly the
full-Six `cod_S` fixed-capital and real-investment results. Thus the patch
changes only predicate syntax, not membership, ordering, estimates, inference,
or narrative identities.

The remaining dynamic compound predicates were also evaluated under the same
runtime:

- joint event coefficients: 610 rows;
- dynamic pretrend rows: 54;
- Holm-5% event coefficients: 3.

They execute successfully because `dynamic` appears inside an ordinary compound
logical expression rather than as the strict single-symbol `i` expression that
triggered the runtime error. A scan found no remaining `coefficients[!dynamic]`,
`[!dynamic]`, or analogous static single-symbol predicate.

The new script hash will be sealed by `report_code_md5`; all scientific input
hashes and the exact 50-artifact/51-file verifier remain unchanged.

### Round 3 final decision

**APPROVED FOR RERUN.** The data.table 1.18 compatibility fix is complete and
scientifically neutral. The report may be rerun from the current clean active
paths. The previously noted Low helper-documentation item remains non-blocking.
