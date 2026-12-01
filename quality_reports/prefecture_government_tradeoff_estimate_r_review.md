# R Code Review: prefecture_government_tradeoff_estimate.R
**Date:** 2026-11-20  
**Reviewer:** r-reviewer agent

## Summary

- **Decision:** **FAIL — provisional exploratory output only; not ready for causal interpretation or publication.**
- **Total issues:** 11
- **Critical:** 0
- **High:** 5
- **Medium:** 4
- **Low:** 2
- The current verification package passes 12/12 mechanical checks, the serialized bundle contains 32 uniquely named models, and the model directory currently contains exactly those 32 per-model files plus `all_models.rds`.
- Those checks do not close the substantive issues below. In particular, all four full-sample event studies reject joint leads under province clustering; environmental investment also rejects under city clustering. The script correctly calls results provisional, but the standalone static table does not carry that warning.
- `.Codex/rules/r-code-conventions.md` was not present, so no additional project-specific convention file could be applied.

## Issues

### Issue 1: Known wastewater coding spikes remain in the estimation sample
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:165`
- **Category:** Domain / Errors
- **Severity:** High
- **Current:**
  ```r
  "wastewater_treatment_rate",
  ...
  "provisional pending 2003/2006 zero audit",
  ```
  and the sample filter at lines 277–282 retains every finite value.
- **Observed output:** The realized coverage table contains 98 zeros in 2003 and 36 in 2006, versus 3 in 2004 and none in the other modeled years. These are 34.5% and 13.0% of observed city values in the affected years.
- **Proposed fix:** Complete a source-level audit before estimation. If the spikes are reporting codes or coverage changes, convert the affected codes to missing and document the rule. At minimum, estimate and export prespecified sensitivities that (i) treat suspect zeros as missing, (ii) exclude 2003/2006, and (iii) use an indicator or fractional-response specification appropriate to a bounded percentage outcome.
- **Rationale:** Province-year fixed effects remove a common level shift but do not repair treatment-correlated miscoding or changed city composition. The current wastewater coefficients and lead tests cannot be interpreted substantively while this known measurement problem remains in the estimating data.

### Issue 2: Outcome samples do not enforce usable within-city pre/post support
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:275`
- **Category:** Domain / Errors
- **Severity:** High
- **Current:**
  ```r
  d <- panel[
    core_covariates == TRUE &
      year >= outcome_dictionary$first_year[i] &
      year <= outcome_dictionary$last_year[i] &
      is.finite(get(outcome))
  ]
  ```
  The script only reports, but does not enforce, `pre >= 2L & post >= 2L` at lines 292–294.
- **Observed output:** Only 228/280 environmental-investment cities and 230/280 wastewater cities have at least two pre and two post observations. Environmental investment has 52 cities with fewer than two post observations. Wastewater has 49 cities with fewer than two pre observations, 3 with fewer than two post observations, and one city with no pre observation at all.
- **Proposed fix:** Define the estimand and minimum support in advance, then construct a primary balanced-support sample, for example:
  ```r
  support <- d[, .(
    n_pre = sum(year <= 2005L),
    n_post = sum(year >= 2006L)
  ), by = city_code_2005]
  eligible <- support[n_pre >= 2L & n_post >= 2L, city_code_2005]
  d_primary <- d[city_code_2005 %in% eligible]
  ```
  Retain the current unbalanced specification only as a sensitivity. Export missingness/support by target-dose decile, province, boundary status, and pre/post period.
- **Rationale:** Thin and changing outcome support can make event-time coefficients compare different city compositions and can distort both lead tests and post estimates when missingness correlates with target intensity.

### Issue 3: The VAT-pressure heterogeneity variable is mechanically tied to two outcomes
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:126`
- **Category:** Domain
- **Severity:** High
- **Current:**
  ```r
  baseline_values <- panel[year == 2005L, .(
    city_code_2005,
    baseline_gdp_current = gdp_current,
    baseline_industrial_vat = industrial_vat
  )]
  baseline_values[, baseline_vat_gdp_share :=
    100 * baseline_industrial_vat / baseline_gdp_current]
  ```
- **Proposed fix:** Replace the single 2005 measure with a genuinely pre-assignment construction, preferably a 2001–2004 mean (or a 2004 lag if dictated by timing), winsorized using a documented rule. For VAT and profits-and-taxes outcomes, add leave-one-period-out, alternative-denominator, and baseline-outcome-control sensitivities. Document when target negotiations began and show that the pressure measure predates them.
- **Rationale:** For the VAT outcome, the moderator is the 2005 level of the same numerator divided by the same baseline denominator used in the transformed outcome. For the related profits-and-taxes outcome, it is also a closely related tax-base measure. Triple interactions can therefore reflect regression to the mean and shared measurement error rather than heterogeneous policy response. This is especially consequential because the only Holm-significant heterogeneity results under province clustering use this pressure variable.

### Issue 4: Heterogeneity models have no heterogeneous-parallel-trends test
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:527`
- **Category:** Domain
- **Severity:** High
- **Current:**
  ```r
  heterogeneity_rhs <- paste(
    "so2_dose:post_11fyp + cod_dose:post_11fyp",
    paste0("+ so2_dose:post_11fyp:", pressure),
    paste0("+ cod_dose:post_11fyp:", pressure),
    ...
  )
  ```
  Only static triple interactions are estimated. The event-study and lead-test code at lines 418–482 tests target-dose leads, not `target dose × pressure` leads.
- **Proposed fix:** For each pressure, create `so2_pressure = so2_dose * pressure` and `cod_pressure = cod_dose * pressure`, estimate their year interactions with 2005 as the reference, and jointly test all pre-2005 coefficients under both city and province clustering. Repeat the boundary-flag and leverage exclusions used for the main specification.
- **Rationale:** Pressure-by-year controls absorb generic pressure-specific trends, but they do not test whether target intensity interacted with pressure already predicted outcomes before 2006. Without those lead diagnostics, the triple-interaction coefficients lack a defensible heterogeneous DiD interpretation.

### Issue 5: Holm adjustment is partitioned into families that are too narrow for the reported search
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:576`
- **Category:** Domain
- **Severity:** High
- **Current:**
  ```r
  heterogeneity_coefficients[, p_value_holm := p.adjust(p_value, method = "holm"),
    by = .(pressure, inference, target)
  ]
  ```
- **Observed output:** Province-clustered COD–wastewater (`p = 0.00923`) and SO2–profits/taxes (`p = 0.0150`) are labeled Holm-adjusted `p = 0.0369` and `0.0601`. Adjusting the 16 heterogeneity hypotheses within the same inference method—2 pressures × 2 targets × 4 outcomes—gives `0.1477` and `0.2255`, respectively.
- **Proposed fix:** Declare confirmatory families before inspecting results. If the heterogeneity exercise is one family, use:
  ```r
  heterogeneity_coefficients[, p_value_holm_family :=
    p.adjust(p_value, method = "holm"), by = inference]
  ```
  If pressures or pollutants are scientifically separate preregistered families, document that rationale and label all other tests exploratory. Consider reporting Benjamini–Hochberg q-values as an explicitly exploratory supplement, not a substitute for the familywise adjustment.
- **Rationale:** Splitting by both pressure and pollutant reduces each family to only four outcomes and makes two findings appear multiplicity-robust even though neither survives the natural 16-test heterogeneity family.

### Issue 6: Thirty-cluster province inference needs a small-cluster robustness method
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:331`
- **Category:** Domain
- **Severity:** Medium
- **Current:**
  ```r
  conf_low = estimate - qt(0.975, cluster_count - 1L) * std_error,
  conf_high = estimate + qt(0.975, cluster_count - 1L) * std_error
  ```
  and the joint test uses an `F(q, G - 1)` approximation at lines 347–367.
- **Proposed fix:** Keep the analytic cluster-robust results, but add wild cluster bootstrap-t p-values and confidence intervals at the province level (for example, restricted Webb weights with a fixed seed) for all focal static and heterogeneity coefficients and joint lead tests. State which inference is primary.
- **Rationale:** With 30 province clusters and potentially uneven cluster leverage, a t/F degrees-of-freedom correction alone can still over-reject. This matters most for the two nominally significant province-clustered heterogeneity results.

### Issue 7: Nominal-flow scaling and asinh units do not support a simple effect interpretation
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:152`
- **Category:** Domain
- **Severity:** Medium
- **Current:**
  ```r
  panel[, environmental_investment_baseline_gdp_pct :=
    100 * environmental_investment / baseline_gdp_current]
  ...
  panel[, asinh_environmental_investment :=
    asinh(environmental_investment_baseline_gdp_pct)]
  ```
- **Proposed fix:** Verify and document price bases and units. Prefer deflating annual monetary numerators with a documented province/city price index before scaling. Report effects in both transformed units and interpretable level equivalents at representative baselines. Add robustness using `asinh(real level)` with baseline scale controls or a prespecified ratio transformation.
- **Rationale:** Province-year fixed effects absorb common provincial inflation shocks but do not make annual nominal city flows comparable when relative local prices or measurement practices vary. An asinh of a percentage of fixed 2005 nominal GDP is neither a conventional percentage change nor a stable semi-elasticity.

### Issue 8: Output verification is not provenance-complete and can pass with stale model files
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:709`
- **Category:** Reproducibility / RDS
- **Severity:** Medium
- **Current:**
  ```r
  saveRDS(models, file.path(model_dir, "all_models.rds"))
  saveRDS(panel, file.path(output_dir, "tradeoff_analysis_panel.rds"))
  ...
  writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))
  ```
- **Proposed fix:** Save a run manifest containing input paths, byte sizes, modification times, SHA-256 hashes, script hash, package versions, expected output filenames, and row/model counts. Make the verifier compare the exact model-directory inventory to `names(models)` plus `all_models.rds`, and fail on both missing and unexpected files. Run into a fresh staging directory and atomically promote only after all checks pass.
- **Rationale:** Session information is useful but does not identify the exact raw DTA or upstream preflight artifacts. The current verifier checks `length(models) == 32` but not exact per-file names, so stale model files from an earlier specification can coexist with a passing verification result. The current directory happens to be clean; the pipeline does not guarantee it.

### Issue 9: Cross-outcome graphics and the static table obscure non-comparable windows and failed leads
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:589`
- **Category:** Figures / Domain
- **Severity:** Medium
- **Current:**
  ```r
  title = "Environmental effort and industrial tax-base responses"
  ```
  and the response-vector plot combines outcomes from 2002–2007, 2002–2010, and 2001–2010 with a previously estimated GDP-growth result.
- **Proposed fix:** Put the estimation window, sample size, clustering level, and lead-test status in every standalone table/figure. Rename causal-sounding “responses” to “provisional associations” until diagnostics pass. Separate early-window investment results from full-plan outcomes, or facet/label them prominently. Show province-clustered intervals or both clustering choices for the headline figure.
- **Rationale:** Standardizing by each outcome’s pre-policy SD does not make coefficients comparable when post windows, outcome support, and source models differ. All four full-sample event studies reject joint leads under province clustering; environmental investment also rejects under city clustering (`p = 0.00021` jointly), so standalone presentation must carry that information.

### Issue 10: Non-trivial helper functions are undocumented
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:57`
- **Category:** Functions / Comments
- **Severity:** Low
- **Current:**
  ```r
  export_table <- function(name, value) { ... }
  theme_project <- function(base_size = 14) { ... }
  z_score <- function(x) { ... }
  fit_model <- function(data, outcome, rhs) { ... }
  tidy_coeftable <- function(model, vcov_formula) { ... }
  extract_static <- function(...) { ... }
  joint_wald <- function(...) { ... }
  ```
- **Proposed fix:** Add concise roxygen-style documentation covering arguments, return values, side effects, cluster assumptions, and failure behavior. In particular, document that `export_table()` mutates the global `tables` object and that `joint_wald()` uses a manual finite-cluster approximation.
- **Rationale:** These helpers encode core replication and inference behavior; documentation is necessary for maintenance and auditability.

### Issue 11: Global mutation and hard-coded design constants reduce maintainability
- **File:** `scripts/R/prefecture_government_tradeoff_estimate.R:57`
- **Category:** Polish / Functions
- **Severity:** Low
- **Current:**
  ```r
  tables[[name]] <<- copy(value)
  ```
  with policy/reference years, expected panel rows, colors, and model counts embedded throughout the script.
- **Proposed fix:** Return tables explicitly and collect them at the call site. Define a single design configuration near setup, for example `policy_start`, `reference_year`, `expected_years`, `expected_rows`, `target_effect_scale`, and plot colors; derive lead years and captions from it.
- **Rationale:** Hidden global state and scattered constants make specification changes error-prone and make it easier for code, labels, and verification expectations to diverge.

## Positive findings

- Header, numbered sections, relative paths, recursive directory creation, package loading, and a single top-level seed are present.
- The main specifications jointly include SO2 and COD target doses, city fixed effects, province-by-year fixed effects, and baseline-covariate-by-year controls.
- Both city- and province-clustered coefficient tables are exported, with explicit cluster counts and finite-cluster critical values.
- Main static and event models include boundary-flag and top-leverage-city exclusions.
- Every fitted model is serialized both individually and in `all_models.rds`; tabular and graphical artifacts are also saved in reusable formats.
- Measurement and causal warnings are preserved in a machine-readable table, and the script’s completion message correctly labels all results provisional.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 1 |
| Functions | No | 2 |
| Domain Correctness | No | 8 |
| Figures | No | 1 |
| RDS Pattern | Yes | 0 |
| Comments | No | 1 |
| Error Handling | No | 2 |
| Polish | No | 1 |

## Verification conclusion

Mechanical reproducibility currently passes, but the analysis remains **substantively failed** for causal use. The minimum closure set is: resolve the wastewater zero pattern, define and test a balanced-support sensitivity, reconstruct the VAT-pressure moderator from genuinely pre-policy data, add heterogeneous event-study lead tests, and use a defensible multiplicity family. Until then, conclusions should be limited to descriptive, provisional associations.
