# R Code Review: 17_joint_design_diagnostics.R

**Date:** 2026-10-21  
**Reviewer:** Independent R reviewer, inherited settings  
**Scope:** Latest script, all 30 exported tables, reusable result bundle, and generated figures.  
**Source reviewed:** `scripts/R/17_joint_design_diagnostics.R`, MD5 `fc3348e8cc28386aa078d49a48d3848e` (567 lines).  
**Latest output observed:** `output/joint_design/diagnostics.rds`, modified 2026-10-21 15:21:07 Asia/Shanghai.

## Summary

- **Total issues:** 2
- **Critical:** 0
- **High:** 0
- **Medium:** 2
- **Low:** 0
- **Score:** **92/100** — 100 minus 5 points for inconsistent reusable scenario fields and 3 for an inaccurate threshold caption.
- **Disposition:** Pass for the stated descriptive diagnostic purpose. No critical/high correctness finding. Correct the two localized issues before reusing the scenario objects or distributing the regime figure.

The numerical tables and weighted fixed-effect diagnostics checked out. Neither finding changes the currently reported counts, overlap shares, residualized correlations, rank, condition numbers, or treatment leverage. This score assesses the diagnostic implementation; it does not certify causal identification or unresolved historical-source provenance.

Read `.claude/agents/r-reviewer.md`, `.claude/rules/r-code-conventions.md`, and the project `review-r` and `data-analysis` skills. Review sequence: read the complete source; inspect inputs and outputs; independently reconstruct accounting and fixed-effect calculations; inspect figures; write this report. Following the explicit write restriction, this report is the only file written by this reviewer. No source, data, figures, or analysis outputs were edited. The literature memo was left to the main agent.

## Issues

### Issue 1: Saved transformed/trimmed scenarios retain raw-sample provincial statistics

- **File:** `scripts/R/17_joint_design_diagnostics.R:153`, also lines 157–176 and 557–559.
- **Category:** RDS / Domain / Reproducibility
- **Severity:** **Medium**
- **Current:**

  ```r
  scenario_list$zero_floor <- copy(base_cities)[,
    `:=`(so2_target = pmax(so2_target, 0), cod_target = pmax(cod_target, 0))]
  # ... trimmed and winsorized scenarios also inherit base_cities columns ...
  scenario_stats <- rbindlist(lapply(names(scenario_list), function(nm) {
    d <- copy(scenario_list[[nm]])
    d[, `:=`(s_within = so2_target - mean(so2_target),
              c_within = cod_target - mean(cod_target)), by = target_province]
    # ... summaries use these correctly recomputed local columns ...
  }))
  ```

  `base_cities` already contains `so2_median`, `cod_median`, `so2_within`, and `cod_within`. Changing target values or removing cities makes these inherited fields inconsistent with each scenario's own targets and provincial sample. The local recalculation inside `scenario_stats` does not update the objects ultimately saved in `diagnostics.rds$scenarios`.

- **Observed evidence:** Recomputing the provincial centers directly from each saved scenario gives the following number of inconsistent city rows, using an absolute tolerance of `1e-10`:

  | Scenario | Stale `so2_within` | Stale `cod_within` | Stale `so2_median` | Stale `cod_median` |
  |---|---:|---:|---:|---:|
  | raw | 0 | 0 | 0 | 0 |
  | zero_floor | 136 | 86 | 48 | 10 |
  | cod_trim_5_each_tail | 54 | 54 | 45 | 46 |
  | joint_trim_5_each_tail | 111 | 111 | 96 | 85 |
  | joint_trim_10_each_tail | 113 | 113 | 72 | 95 |
  | winsor_5_each_tail | 149 | 86 | 10 | 0 |

  For `zero_floor`, the largest errors in the saved within-province SO2 and COD fields are approximately **214.473** and **113.020** stored units. These are substantive discrepancies, not rounding differences.

- **Proposed fix:** After building all scenarios and before computing their summaries, refresh the derived columns within each scenario:

  ```r
  scenario_list <- lapply(scenario_list, function(d) {
    d <- copy(d)
    d[, `:=`(
      so2_median = median(so2_target),
      cod_median = median(cod_target),
      so2_within = so2_target - mean(so2_target),
      cod_within = cod_target - mean(cod_target)
    ), by = target_province]
    d
  })
  ```

  Alternatively, remove these unused derived columns from the scenario objects, or explicitly rename them as raw-baseline statistics if preserving the raw reference is intentional.
- **Rationale:** A downstream user loading the advertised reusable scenarios can currently obtain a different within-province result depending on whether they use the saved centered fields or reconstruct them from the saved target values. Existing `target_scenarios.csv` is correct because its local calculation recomputes centers; the FE calculations also use only target values. This limits the finding to the reusable objects.
- **Acceptance check:** Every retained centered field must equal its scenario target minus that scenario's provincial mean, and every retained median must match the scenario's provincial median. Existing summary and FE tables should be numerically unchanged.

### Issue 2: Heatmap caption incorrectly says all threshold ties remain low

- **File:** `scripts/R/17_joint_design_diagnostics.R:447`; classification at lines 196–200.
- **Category:** Figures / Domain documentation
- **Severity:** **Medium**
- **Current:**

  ```r
  so2_bin = fcase(so2_target <= s_quartile[1], "L",
                 so2_target > s_quartile[2], "H")
  # Figure caption:
  "H > median (or upper quartile); L <= median (or lower quartile). Ties stay low."
  ```

  Median ties do remain low. In the quartile-extremes panel, however, equality to the upper quartile produces `NA` and excludes the city, rather than assigning it to L.
- **Observed evidence:** The upper thresholds are SO2 **18** and COD **16**. Two cities equal the SO2 upper threshold and five equal the COD upper threshold, representing **six distinct cities**. All six have `selected == FALSE` for `quartile_extremes`. The panel contains 92 cities; the other 213 are excluded by the two-target extreme-tail selection rule.
- **Proposed fix:** Keep the implemented classification, but distinguish the two definitions in the caption, wrapping the text to fit:

  ```r
  caption = paste(
    "Median panels: L <= median; H > median.",
    "Extremes: L <= Q25; H > Q75; otherwise excluded. Both targets must qualify.",
    sep = "\n"
  )
  ```

- **Rationale:** The figure is a standalone explanation of sample construction. Its current final sentence misstates the treatment of observed boundary cases. This is a presentation-definition mismatch, not evidence that the strict upper-tail rule itself is incorrect.
- **Acceptance check:** Regenerate the figure, confirm the revised caption is readable and unclipped, and retain the existing four cell counts: HH 26, HL 17, LH 15, LL 34.

## Verification and substantive conclusions

### Input provenance, definitions, NA handling, and ties

All three recorded input MD5 values match the files reviewed:

| Input | MD5 |
|---|---|
| `Data/Target_11FYP.dta` | `f3dbe9b7364ef235001cf7cec0fde20b` |
| `Data/pollution.dta` | `e8a4e19ddc6083e5fe697e163ee689d6` |
| `Data/analysis_sample.rds` | `d400684825ca9f4e985b9c3d9ec696ec` |

- The pollution file has 30 industries and no missing entries. The numerical emission/output inputs are finite and output is positive. Stata variable labels support the stated local units: emissions in ten-thousand tonnes and output in hundred-million RMB. These labels do not independently establish the original yearbook provenance, which the script explicitly leaves unresolved.
- I1 and I3 reproduce the stored intensity and total-emissions top-quartile flags. Independent type-2, strict-greater-than classifications agree. The I1-to-I3 changes are industries 17, 27, 28, and 32; the exported groups match the data.
- `assign_group()` retains missing exposure as missing, rather than N; a direct logical/NA fixture passed. All current quantitative classification inputs are complete. N is explicitly described as neither **high**, rather than unpolluted.
- City quantiles use one city per observation, type 7. Industry cuts use one industry per observation, type 2. Neither calculation accidentally weights quantiles by firm counts. Median ties stay together; the quartile-extreme rule is internally consistent apart from Issue 2.
- Signed bins explicitly separate negative and zero values. The raw sample contains 62 negative SO2 targets, 19 negative COD targets, four SO2 zeros, and three COD zeros. Flooring, winsorization, and trimming remain distinct diagnostic variants.
- The six missing provincial correlations occur in provinces with only one eligible city. They are undefined quantities, not silently imputed zero correlations. Quantile-extreme NA bins indicate deliberate nonselection, not missing raw target data.

### Counts, overlap, and newly added common-support summaries

Independent reconstruction from `analysis_sample.rds` confirms **1,051,068** input firm-years and **148,425** unique firms. Eligibility retains **1,046,970** firm-years, **147,830** unique firms, and **305** cities over 2001–2009. The partition reconciles:

```text
1,046,970 eligible + 4,069 incomplete target pairs + 29 geography conflicts
= 1,051,068 input firm-years.
```

The 29 geography-conflict rows are quarantined as documented. This check validates the script's handling of the known conflict, not all upstream geographic harmonization.

All seven industry definitions' group counts were reconstructed, including within-group unique firms/cities/industries. Their firm-years partition the eligible panel. Regime totals reconcile to their selected city samples; pre plus post counts equal total counts. I1/I3 yearly cells were reconstructed from firm records, including zero cells and the complete year grid. National/provincial median regimes each contain 305 cities; the extreme-tail regime contains 92.

Broad one-target treated plus control firm-years equal the eligible total in all 14 rows. Both-exposure shares use B divided by the relevant treated group, and other-high control shares use C or S divided by the relevant control group. These are descriptive composition shares and are correctly not labeled estimates of bias.

`city_group_year_support` has **21,960** rows: two definitions × 305 cities × four groups × nine years. Reconstructed coexistence summaries agree:

| Definition | All four groups in both pre/post periods | All four groups in every year |
|---|---:|---:|
| I1 | 292 | 273 |
| I3 | 298 | 276 |

The every-year condition implies the pre/post condition. These summaries do not filter `cell_panel` or any rank calculation. They establish observed group coexistence, not common support in a propensity-score sense, the same firms across periods, or causal identification. The current labeling and HTML explanation are adequate for the stated purpose.

### Weighted cell fixed-effect residualization

For cell-constant regressors and the three specified FE sets, expanding each cell into its `weight` firm-years is algebraically equivalent to minimizing the cell-level weighted sum of squared residuals. The script correctly absorbs city-year, industry-year, and city-industry FE with `weights = d$weight`, then constructs the treatment Gram matrix from residuals multiplied by `sqrt(weight)`.

Independent checks performed by this reviewer:

- Reconstructed all **12** I1/I3 × target-scenario designs from input firm records and reran demeaning at tighter tolerance. Maximum disagreement with exported standardized Gram entries was **1.36e-14**; maximum disagreement with city treatment leverage was **5.87e-13**. Saved cell counts, firm-year totals, standardized condition numbers, and maximum VIF values also agreed.
- On an actual-data subset containing **1,213 cells / 54,519 firm-year observations**, compared the weighted-cell Gram with explicitly expanded observations: maximum absolute difference **1.36e-9**.
- Independently projected the same subset onto an explicit FE dummy matrix using weighted QR: maximum Gram difference **9.46e-11**. The larger of the two discrepancies was **4.64e-14** relative to the largest Gram entry.
- All 12 designs have rank **6/6**. Standardized condition numbers range from approximately **1.599 to 2.056**; maximum VIF ranges from approximately **1.127 to 1.306**. Exported FE weighted-mean errors are below **5.73e-10**.
- Treatment leverage sums to six and city shares sum to one in each design. This is incremental treatment-column leverage after FE absorption, not the full model's hat-matrix leverage.

Omitting N is coherent: summing the four group-specific versions of a target × Post reproduces a city-year variable absorbed by city-year FE. The six retained columns describe S/C/B relative to the omitted group. The script expressly limits the result to this FE structure; it does not claim a firm-FE result, valid parallel trends, or adequate causal precision. No weighting or rank-construction defect was found.

### Contemporaneous industry and location caveat

The 2005 industry pollution classification is fixed, but its assignment to a firm follows observed annual `cic2`. The exported all-input switch table contains **27,489 industry-switching firms** and **245 city-switching firms**. Within eligible records, the corresponding numbers are **27,434** and **214**. The difference reflects the stated input sample, not a counting error.

The latest HTML explicitly explains annual industry assignment, recommends a specified pre-policy assignment rule and treatment of post-policy entrants before causal estimation, and warns that unique-firm/city counts are nonadditive. For example, I1 group-specific unique-firm counts sum to 155,681, exceeding 147,830 unique eligible firms because firms can appear in multiple groups over time. Firm-years still partition exactly. This caveat is sufficiently disclosed for the descriptive task and is not an additional finding.

### Reproducibility and plot output

- All 30 CSV tables agree with their RDS counterparts after ordinary import normalization: blank character NA fields, factor-to-character conversion, and the `region_6` identifier's inferred storage type. No numerical CSV/RDS discrepancy was found.
- Package loading, one top-level seed, relative paths, output-directory creation, saved session information, and input fingerprints are present. The reusable tables and three plot objects are saved. Issue 1 concerns the content of saved scenario fields, not missing RDS files.
- Read-only checks used installed R 4.5.2, data.table 1.18.2.1, and fixest 0.14.0. Access to the existing user package library required execution outside the filesystem sandbox; this was an environment-access limitation, not a missing project dependency or script failure. Review checks wrote no auxiliary files.
- Visually inspected all three PNGs and the refreshed scatterplot. Titles, facets, numeric cells, group colors, legends, and captions are readable; no clipping or overflow was observed. The final scatter places the raw sample before the trimmed sample and explicitly discloses different axis scales and unresolved target units. All three PNG/PDF/RDS triplets exist. PDF pages were not separately rasterized; visual conclusions refer to the PNG exports from the same plot definitions.
- The reviewer did not rerun the entire output-writing script, consistent with the write-only-report restriction. Verification instead reconstructed the relevant calculations in memory against the main agent's successful run, including the added support tables. The source's final presentation edits were inspected before this report was written.

## Checklist summary

| Category | Result | Issues |
|---|---|---:|
| Structure & Header | Pass | 0 |
| Console Output | Pass | 0 |
| Reproducibility | Pass for current calculations; reusable fields need correction | 1, cross-listed |
| Functions | Pass for exercised inputs | 0 |
| Domain Correctness | Computations pass; two output-definition inconsistencies | 2, cross-listed |
| Figures | Caption correction needed; visual layout passes | 1 |
| RDS Pattern | Exports present; scenario-field consistency needs correction | 1 |
| Comments | Scope and scientific caveats adequate | 0 |
| Error Handling | Exercised NA/tie/count cases pass | 0 |
| Polish | No additional concrete issue | 0 |

Cross-listed categories refer to the same two findings, not additional issues. Cosmetic preferences and hypothetical failures under different input data were not scored as defects.

## Main-agent resolution — 2026-10-21

Both Medium findings were addressed after the independent review:

1. Removed the four raw-universe median/centering fields from every serialized
   scenario. Scenario correlations continue to use freshly computed centers.
   No target values, sample rules or estimable columns changed.
2. Replaced the heatmap caption with separate median and quartile rules,
   explicitly stating that middle observations and upper-quartile ties are
   excluded from the extreme-tail display.

The diagnostic pipeline was rerun and the scenario schema and unchanged
quantile-cell counts checked. The regenerated caption was visually inspected.
The independent score above remains the pre-resolution score; no new independent
post-fix score is claimed. There are no outstanding Critical, High or Medium
findings from this review.
