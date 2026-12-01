# R Code Review: prefecture SO2/COD analysis

**Date:** 2026-11-20  
**Reviewer:** r-reviewer agent

## Summary

- **Overall decision:** **FAIL for causal interpretation or paper-ready release; PASS as a provisional exploratory pipeline.**
- **Total issues:** 9
- **Critical:** 0
- **High:** 4
- **Medium:** 3
- **Low:** 2

The scripts run end-to-end, preserve source data, use one prefecture-year row,
retain negative/zero targets, serialize models and plots, and correctly show
strong joint target support in the realized samples. The balanced real-GDP
sample has 265 cities, within-province target correlation 0.132, rank 2,
condition number 1.14, and VIF 1.018. The output is also appropriately labeled
provisional.

The estimates are not ready for causal interpretation. Four of five outcomes
reject the joint lead test, and the GDP joint lead test is marginal at 0.069.
The main sample is additionally selected using full-period outcome availability,
the event-study inference is not repeated at the province-assignment level, and
the structural outcomes do not contain activity levels.

The required `.Codex/rules/r-code-conventions.md` file is absent from this
checkout, so no project-specific rules beyond the supplied `AGENTS.md` and the
existing script style could be verified.

## Issues

### Issue 1: Full-period balance conditions on post-policy outcome availability

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:109`
- **Category:** Domain / Errors
- **Severity:** High
- **Current:**

  ```r
  d <- panel[
    core_covariates == TRUE &
      get(balance_flag) == TRUE &
      is.finite(get(outcome))
  ]
  balanced_cities <- d[, .N, by = city_code_2005][N == 10L, city_code_2005]
  d <- d[city_code_2005 %in% balanced_cities]
  ```

- **Proposed fix:**

  ```r
  # Primary sector-share sample: do not select on 2006-2010 availability.
  d <- panel[core_covariates == TRUE & is.finite(get(outcome))]

  # Report missingness by target dose and pre/post period. If a balanced design
  # is desired, define eligibility from pre-policy coverage only and retain it
  # as a sensitivity analysis.
  attrition <- panel[core_covariates == TRUE, .(
    observed = mean(is.finite(get(outcome)))
  ), by = .(post_11fyp, target_quartile)]
  ```

- **Rationale:** `sector_chain_complete` requires all four sector outcomes in
  all ten years. A city is therefore excluded because of missing post-treatment
  outcomes, which can induce post-treatment selection. `fixest` can estimate
  the city-FE design on an unbalanced panel. For real GDP, the chained index
  inherently requires complete intervening growth rates; annual real GDP growth
  or a documented comparable-price level should be the non-selected primary
  alternative, with the balanced chain retained as sensitivity.

### Issue 2: Cluster-robust confidence intervals and lead tests are incomplete

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:159`
- **Category:** Domain / Inference
- **Severity:** High
- **Current:**

  ```r
  conf_low = estimate - 1.96 * std_error,
  conf_high = estimate + 1.96 * std_error
  ```

  and:

  ```r
  p_value = pchisq(statistic, df = length(keep), lower.tail = FALSE)
  ...
  joint_wald(model, so2_leads, ~city_code_2005, ...)
  ```

- **Proposed fix:**

  ```r
  ci <- as.data.table(confint(model, vcov = vcov_formula), keep.rownames = "term")
  # Merge the package-computed interval onto the coefficient table.

  # Export lead tests under both assignment-relevant inference schemes.
  city_test <- fixest::wald(model, keep = lead_pattern,
                            vcov = ~city_code_2005)
  province_test <- fixest::wald(model, keep = lead_pattern,
                                vcov = ~province)
  ```

  With only 27-30 province clusters, add a small-cluster correction or wild
  cluster bootstrap for the province-level sensitivity.

- **Rationale:** A hard-coded normal critical value is inconsistent with the
  cluster-adjusted degrees of freedom used by `fixest`, especially for
  province-clustered results. The event-study lead tests are only city-clustered
  even though assignment and shocks may be correlated within provinces. The
  current output therefore understates inference uncertainty in the exact place
  where the research design memo requested province-level checks.

### Issue 3: Share outcomes do not establish activity reallocation

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:74`
- **Category:** Domain
- **Severity:** High
- **Current:**

  ```r
  outcome = c(
    "ln_real_gdp_index",
    "secondary_share",
    "tertiary_share",
    "secondary_employment_share",
    "tertiary_employment_share"
  )
  ```

- **Proposed fix:** Add defensible sector activity levels (real sector value
  added, sector employment counts, or total employment paired with the shares).
  If such levels cannot be constructed with consistent definitions, rename the
  exercise as a **composition/share analysis** and explicitly state that it
  cannot distinguish sector expansion from contraction elsewhere.

- **Rationale:** Employment shares are still compositional outcomes. Pairing a
  GDP share with an employment share does not answer whether industry shrank or
  services expanded. The research design explicitly required shares to be
  paired with real sector value added or employment activity.

### Issue 4: Boundary robustness is static only and cannot validate event paths

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:368`
- **Category:** Domain / Reproducibility
- **Severity:** High
- **Current:** Boundary-flag and leverage exclusions are applied only through
  `fit_static()`. All event studies and lead tests retain the flagged cities.
  The full real-GDP sample contains 13 flagged cities; the sector sample contains
  four.

- **Proposed fix:** Refit the joint event studies and lead tests for at least:
  (1) the full provisional sample, (2) boundary flags excluded, and (3) the top
  leverage city excluded. Export a side-by-side lead-test table and event plots.
  Until fixed-boundary provenance is established, label the boundary-excluded
  version as the preferred provisional specification.

- **Rationale:** Static coefficient stability does not show that rejected leads
  or post paths are robust. This is especially important because the current
  sector lead tests reject strongly and two flagged Ningxia cities carry visible
  treatment leverage.

### Issue 5: Linearity, package contrasts, and multiple testing are not audited

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:141`
- **Category:** Domain
- **Severity:** Medium
- **Current:** Only additive linear continuous-dose models are estimated, and
  unadjusted p-values are exported across multiple outcomes, two targets, and
  many lead tests.

- **Proposed fix:** Add pre-specified four-regime or spline/bin diagnostics on
  identical rows; report whether separate slopes are supported across the dose
  range. Add Holm-adjusted p-values for the target-outcome family and clearly
  separate diagnostic lead tests from confirmatory outcome tests.

- **Rationale:** Full rank does not validate linearity/additivity. Apparent
  employment-share significance is not persuasive in a family where the same
  outcomes strongly reject pre-trends.

### Issue 6: The Suihua bridge is asserted rather than reproduced

- **File:** `scripts/R/prefecture_so2_cod_preflight.R:153`
- **Category:** Reproducibility / Domain
- **Severity:** Medium
- **Current:**

  ```r
  city_code_2005 = fifelse(city_code_raw == 2323L, 2312L, city_code_raw)
  ```

  The comment cites 1995 and 2000/2001 county rosters, but those rosters are not
  declared inputs and their membership equivalence is not asserted in code.

- **Proposed fix:** Add an explicit, source-backed crosswalk file with old/new
  codes, component-unit evidence, effective date, and boundary-equivalence
  status. Include it in the manifest and assert that the only applied bridge is
  an approved row. Also export panel-name versus target-name disagreements.

- **Rationale:** A hard-coded identity correction is not independently
  reproducible from the declared inputs. The city is flagged and static
  sensitivity excludes it, which limits current damage, but the primary/event
  results still use the bridge.

### Issue 7: The gate thresholds are not justified or sensitivity-tested

- **File:** `scripts/R/prefecture_so2_cod_preflight.R:505`
- **Category:** Domain / Comments
- **Severity:** Medium
- **Current:** The support gate uses condition number `< 10`, every median cell
  `>= 20`, and at least 200 balanced real-GDP cities without a stated basis.

- **Proposed fix:** Document these as pre-specified screening rules, or relabel
  them as descriptive heuristics. Add the number of rank-2 provinces and maximum
  leverage share directly to the decision rule/report rather than relying only
  on global rank and median cells.

- **Rationale:** The current sample passes comfortably, but arbitrary thresholds
  should not be presented as a formal identification gate.

### Issue 8: Helper functions lack documentation and the theme is below the project review standard

- **File:** `scripts/R/prefecture_so2_cod_preflight.R:34`
- **Category:** Functions / Figures
- **Severity:** Low
- **Current:** Non-trivial helpers (`export_table`, `safe_cor`,
  `official_city_codes`, `joint_wald`, and `extract_target_terms`) have no
  roxygen-style contracts. Both themes default to `base_size = 13`.

- **Proposed fix:** Add concise `@param`/`@return` documentation and raise the
  figure base size to at least 14. Use explicit human-readable labels for the
  Boolean boundary legend.

- **Rationale:** The code is readable, but documented contracts reduce silent
  schema drift and the larger font is safer for projected figures.

### Issue 9: Deprecated plotting API should be replaced

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:428`
- **Category:** Polish
- **Severity:** Low
- **Current:**

  ```r
  geom_errorbarh(aes(xmin = conf_low, xmax = conf_high), height = 0.18)
  ```

- **Proposed fix:**

  ```r
  geom_errorbar(
    aes(xmin = conf_low, xmax = conf_high),
    orientation = "y", width = 0.18
  )
  ```

- **Rationale:** `geom_errorbarh()` is deprecated in ggplot2 4.0.0 and already
  emits a warning during the verified run.

## Checklist Summary

| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes | 0 |
| Console Output | Yes | 0 |
| Reproducibility | No | 2 |
| Functions | No | 1 |
| Domain Correctness | No | 7 |
| Figures | Yes, with polish | 2 |
| RDS Pattern | Yes | 0 |
| Comments | Yes, with caveat | 1 |
| Error Handling | Yes | 0 |
| Polish | No | 1 |

## Output interpretation check

- Joint static GDP estimates are close to zero and imprecise. This is a valid
  descriptive result, not evidence of no effect.
- The GDP target-specific lead tests do not reject, but the joint test is
  marginal (`p = 0.069`); non-rejection is not design validation.
- The SO2 secondary/tertiary employment-share coefficients are statistically
  different from zero under city clustering, but the corresponding event-study
  leads reject. They must not be interpreted as policy-induced reallocation.
- Boundary and top-leverage static estimates are broadly stable, but this does
  not close the event-study or fixed-boundary threats.

## Re-review closure (2026-11-20)

### Closure decision

**Prior High-issue status:**

| Prior issue | Status | Evidence |
|---|---|---|
| 1. Full-period post-policy selection | **Closed** | `prefecture_so2_cod_estimate.R:149-185` now uses observed, outcome-specific unbalanced rows for GDP growth and all composition outcomes. The complete real-GDP chain is retained and labeled as a sensitivity sample. Missingness is exported by pre/post status and joint target quartiles. All 280 unbalanced-sample cities have both pre- and post-policy observations. |
| 2. Inference and lead tests | **Closed with stated approximation** | `:211-258` uses cluster-count t critical values for static CIs. `:308-452` exports city- and province-clustered lead tests with finite-cluster F reference distributions. This is an acceptable initial small-cluster correction; wild-cluster bootstrap remains a desirable later robustness check, not a current High defect. |
| 3. Activity reallocation overclaim | **Appropriately bounded; data limitation remains open** | `:99-121` labels GDP/employment shares as composition-only diagnostics and writes `composition_limitations.csv`, which explicitly says they are not evidence of absolute activity reallocation. No claim should exceed this label until valid level outcomes are supplied. |
| 4. Static-only boundary robustness | **Closed** | `:343-520` refits every event study under full, boundary-clean, and top-leverage-excluded samples, under both city- and province-clustered inference, and exports separate figures and lead tests. |

Additional prior Medium/Low improvements are also visible: the Suihua bridge is
reproduced from declared official rosters; Holm-adjusted static p-values are
exported; gate thresholds are labeled descriptive heuristics and report rank-2
province/leverage metrics; figure base size is 14; the boundary legend is
human-readable; and the deprecated horizontal-errorbar API is removed.

The verification run passes nine structural checks: eight input hashes match,
the panel key is unique, all 60 current models are serialized in the bundle,
event/pretrend tables have the expected sample/inference dimensions, and static
robustness exports reproduce the primary estimates exactly.

### New High issue: stale event-model artifacts survive reruns

- **File:** `scripts/R/prefecture_so2_cod_estimate.R:367`
- **Verification gap:** `scripts/R/prefecture_so2_cod_verify.R:97`
- **Category:** Reproducibility / Output integrity
- **Severity:** High
- **Current:** The updated run writes 18 current event models named
  `event__<outcome>__<sample>.rds`, but the model directory still contains five
  obsolete files from the earlier naming scheme:

  ```text
  event__ln_real_gdp_index__joint.rds
  event__secondary_share__joint.rds
  event__tertiary_share__joint.rds
  event__secondary_employment_share__joint.rds
  event__tertiary_employment_share__joint.rds
  ```

  These files are not members of `all_models.rds`. The verifier checks only that
  the bundle contains 60 models; it does not compare the on-disk model inventory
  with the bundle.

- **Proposed fix:** Remove these five exact obsolete outputs, then make
  verification fail on any future stale model:

  ```r
  expected_model_files <- c(paste0(names(models), ".rds"), "all_models.rds")
  actual_model_files <- list.files(model_dir, pattern = "[.]rds$", full.names = FALSE)
  stopifnot(setequal(actual_model_files, expected_model_files))
  ```

  Prefer a fresh versioned output directory for major schema changes, or record
  and clean only an explicit allowlist of superseded files.

- **Rationale:** A reader can load a plausible-looking obsolete `__joint.rds`
  file and obtain the old balanced-sample model, contradicting the current CSVs
  and bundle. Passing verification while stale analytical models remain is a
  release-blocking reproducibility defect.

### Updated overall decision

- **Technical pipeline:** **CONDITIONAL PASS after the five stale model files are
  removed and the verifier enforces exact model inventory.**
- **Causal interpretation:** **FAIL remains appropriate.** This is now driven by
  the evidence, not an unclosed implementation bug: province-clustered joint
  lead tests reject for the chained GDP index in all three sample variants, and
  most composition outcomes reject under city and/or province inference. Annual
  GDP growth has cleaner full-sample leads, but boundary-clean province-clustered
  joint leads reject (`p = 0.027`).
- **Composition interpretation:** May be reported only as descriptive share
  responses, exactly as the updated output dictionary states.
