# Final bounded R review: CESD restricted steps

Date: 2026-10-22. Reviewer: Codex, following the R-reviewer protocol and `.claude/rules/r-code-conventions.md`.

## Verdict and scope

**Static-review score: 92/100. Critical: 0; High: 0; Medium: 1.** The remaining medium item is incomplete defensive coverage of the cleaned-outcome contract, not evidence of a wrong fitted result. M2 is addressed; M1 is substantially addressed with the narrow residual below. The final lean-storage change is acceptable by static inspection, conditional on the existing assertions passing in the fresh run.

Read the prior review and all four requested scripts end-to-end: `scripts/R/25_cesd_restricted_steps.R`, `scripts/R/25_cesd_restricted_estimation.R`, `scripts/R/25_cesd_restricted_report.R`, and `scripts/R/test_cesd_restricted_guards.R`. Re-read the final changed storage section and corresponding guard section after the storage-only update. No estimation, guard execution, data inspection, rendering, broad scan, or source edit was performed. No separate subagent was available; the review protocol was applied directly. This score is reviewer judgment, not an executed quality score or runtime certification.

Models are being rerun fresh with the final estimation code. Earlier cache/signature mismatches are not a flaw in these new results. The separate runtime-check helper is performance-only and supplies no substantive validation for this review.

## Actionable finding

### M1 residual — Include SO2 intensity in the negative-reading missingness contract

- **Location:** `scripts/R/25_cesd_restricted_steps.R`, the preparation `stopifnot` block checking `keep_positive == FALSE`; `scripts/R/test_cesd_restricted_guards.R:46`.
- **Category/severity:** Domain correctness / Medium.
- **Current:** Preparation explicitly requires missing `so2_tons`, `ln_so2`, and `so2_removal_share` for the retained negative raw SO2 observation. It does not require missing `ln_so2_intensity`, although that variable is an explicitly modeled OLS outcome. The independent guard requires missing `so2_tons`; its unchanged-source checks only prove that derived values were copied unchanged.
- **Impact:** An upstream finite intensity value derived incorrectly from the negative reading could pass these checks and enter the intensity regression. This is a conditional guard gap; no input was inspected and no such erroneous value is alleged.
- **Proposed fix:** Add `all(is.na(panel[keep_positive == FALSE, ln_so2_intensity]))` to the preparation contract and the corresponding independent negative-reading guard. Preserve literal eligibility, the retained COD observation, and legitimate zero-valued removal/facility outcomes. Do not automatically require missing SO2 generation: it has a separate emitted-plus-removed construction.

## Prior M1/M2 verification

- **M1 design checks:** Exact I1/I3 names, ordered twelve outcomes and estimator mapping, six ordered paths and their pollutant/group association, scale 10, 2006 policy year, 2005 reference, 2001–2009 years, fixed effects, and small-sample settings are asserted. Final counts explicitly require 312 static models, four events, and 24/120 coefficient families. The guard script checks the exact I1 and I3 industry-code assignments at lines 66–71. Those assignment checks occur after fitting, so their runtime success remains necessary before releasing results. Negative-reading protection is improved but has the residual above.
- **M2 provenance:** Preparation saves its own code hash and the completed panel hash. Estimation checks both before reading/fitting/restoring models, including the models-only route, alongside upstream input hashes. The final export rechecks the prepared-panel hash and current preparation/estimation code hashes. This closes the identified preparation-code/panel binding gap for the reviewed workflow.

## Final execution-state stripping and lean storage

The final estimation section at lines 158–174 captures coefficients and clustered covariance, verifies `actual$source_row` against `data[obs(fit), source_row]` while the full fit still exists, then calls `summary(fit, lean = TRUE)`. Formula environments and `call_env` are subsequently changed to `baseenv()`. Assertions require identical coefficients and covariance, unchanged observation count, and agreement with the already extracted coefficient table before saving.

All statistical extraction needed by the report—coefficient table, confidence limits, support, rank diagnostics, and Wald tests—occurs before compaction. Exact memberships are saved separately in `record$sample_rows` and the aggregate membership file. The storage note explicitly directs consumers to those memberships. Neither the reviewed reporting code nor the guard calls `obs()` on the compact fit. The former expectation that `obs()` must remain usable after stripping is superseded by this explicit lean-storage contract.

Static and event slope regressors are materialized as named data columns before fitting. The formula uses those names plus the declared fixed-effect interactions; it does not depend on local transformation functions or local target vectors. The city cluster variable is also a data column. This supports removing execution-frame captures for the cached-summary workflow. It does not promise that arbitrary later refits, updates, predictions, or covariance recomputation can recover the original execution frame.

The existing guard reloads each record and checks its coefficients, `nobs`, saved rows, and provenance. Its lines 98–100 compare exported standard errors with the diagonal of the **bundle** covariance; they do not directly compare the reloaded fit's `vcov()` with the stored matrices. As a parent-owned runtime completion check, compare `vcov(record$fit)`, `record$covariance`, and `bundle$covariances[[id]]` after reload. The in-estimation pre/post identity assertion already protects the transformation itself; the missing round-trip comparison is not treated as a demonstrated numerical defect or a second medium finding.

## Reporting and numerical guard review

- **Association:** Exact model IDs combine definition, outcome, and specification. Publication-table extraction and sample-size lookup use those IDs. Ladder joins use specification and term while retaining outcome/definition; event selection uses `outcome_name`, preserving separate COD and SO2 results. The prior comparison joins on definition/outcome/term. No I1/I3 or outcome swap was found. Prior-key uniqueness and completeness are input assumptions, not independently verified here.
- **Transformations:** PPML percent displays use `100 * expm1(beta)` and the same monotone transform on interval endpoints. Event plots show untransformed log-mean coefficients and label that scale explicitly. The omitted 2005 point is normalized to zero and identified as unestimated. Modelsummary tables retain raw coefficients and clustered standard errors; OLS outcomes are not incorrectly exponentiated. Unit labels consistently refer to ten stored target units rather than silently assuming ten percentage points.
- **Families:** Full-joint primary coefficients pool 2 definitions × 2 emission outcomes × 6 paths = 24. The other 10 outcomes yield 120 secondary coefficients. Each static restriction type forms its own 24-test family across outcomes and definitions; the four overall pretrend tests form their own family. Report text matches these boundaries. Pointwise intervals and exploratory ladder estimates are not presented as multiplicity-adjusted intervals.
- **Comparisons and samples:** The report explicitly calls coefficient changes across restricted populations a combination of population, weighting, and model changes, not contamination-bias estimates. It distinguishes the no-B four-slope model from imposing zero cross-effects in the full sample. It labels 153,580 firm-years and 24,815 firms as the starting sample, explains later outcome/industry/FE losses, links all actual sample sizes, and warns that pre/post support does not mean a balanced panel. The literal 305-city headline is not asserted in preparation and must be checked against the final sample-flow output at runtime.
- **Negative SO2 and selection:** The overview correctly explains retention of the one negative raw reading under literal eligibility and missingness of its cleaned SO2 outcome. It preserves zero removal shares/facility indicators and warns that excluding zero/missing pollution, including post-policy readings, can itself introduce selection bias. This does not resolve the missing intensity assertion above.
- **Guard logic:** The script reconstructs membership, checks unchanged variables and industry assignments, checks all saved model memberships/support/provenance, verifies the expected 672 static and 192 event coefficients, and checks nested/event-static row equality. Its Cholesky-whitening calculation uses the full restricted covariance and correctly orders coefficients to covariance names. Holm recalculation and expected output counts are consistent with the design. There are 12 joint tables plus 2 outcomes × 2 definitions × 4 step tables = 28 in each format.

## Runtime boundary and quality checklist

Parent-owned remaining checks are successful completion of the fresh 316-model run, execution of the numerical guards, reloaded compact-fit statistics, realized sample counts (including 305 starting cities), convergence/warnings/covariance validity, and report rendering/visual inspection. File-existence and table-count guards do not certify figure readability or rendered labels. This review does not report those checks as passed.

Headers, relative paths, documented helpers, quiet progress messages, saved model/summary/plot data, consistent colors, explicit figure dimensions, and transparent backgrounds are adequate by inspection. Companion scripts intentionally inherit setup from the entry point. Minor naming, line-length, and seed-format deviations are not substantive findings. No model or significance-driven specification change is recommended.

## Reviewed source fingerprints (SHA256)

- `25_cesd_restricted_steps.R`: `EBCF89F2769BF5D2F00B0C678B161942F85D5DA7465A7312651EE747CCD10A9C`
- `25_cesd_restricted_estimation.R`: `85F929DAE9C77478A56E61E5532257C0031DF514E9FEA7F775988C0E0228214D`
- `25_cesd_restricted_report.R`: `1C0BD3C3D30B9B3512E0FE7B773AEC721A37678CE9BBA0A2A6AA6019F958EB3A`
- `test_cesd_restricted_guards.R`: `240E628B430F3C8BE7E65E985EAD46E65D59B4385D721E040D500A211752A425`

## Addendum: independent release guards (2026-10-22)

**Updated status: M1 residual addressed subject to runtime success; no open critical/high/medium static findings from this bounded review.** This supersedes the residual's open status above, without claiming release readiness or rescoring the full review.

Statically confirmed in `scripts/R/test_cesd_restricted_guards.R`: lines 46–49 explicitly require missing `ln_so2_intensity` for the retained negative-SO2 row; line 50 asserts 305 starting cities; lines 103–105 require exact equality of each reloaded `vcov(record$fit)`, `record$covariance`, and the corresponding bundle covariance. These independent release guards control the residual before delivery, conditional on passing. The earlier guard-file fingerprint describes the pre-addendum version.

Preparation code remains unchanged during the active run to preserve provenance, as reported by the parent agent. The parent agent also reports that a fresh runtime check exactly reproduced baseline coefficients, covariance, and `sample_rows` from the saved lean record; this is attributed evidence, not an independently executed check here. At the time of this addendum the main 316-model run remained ongoing and the full release guards had not yet been reported as passed. This addendum involved only targeted static inspection and a review-document update; no estimation, source edits, or broader review.

## Parent runtime completion note

The final 316-model run subsequently completed successfully. The parent executed
test_cesd_restricted_guards.R: all 2,801 checks passed, including the intensity
missingness and reloaded-covariance checks above. Four generated PNG figures were
visually inspected. These are parent-executed completion checks, not retroactive
claims of independent runtime verification by this reviewer.
