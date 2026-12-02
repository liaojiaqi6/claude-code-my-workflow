# R Code Review: CESD pollutant-specific zeros as missing

**Date:** 2026-10-22  
**Reviewer:** independent r-reviewer check  
**Score:** 96/100 for bounded static review; not a completed-run certification.

## Summary

- Scope: `scripts/R/26_cesd_zero_missing_steps.R`, `scripts/R/26_cesd_zero_missing_estimation.R`, and the subsequently authorized `scripts/R/26_cesd_zero_missing_report.R` and `scripts/R/test_cesd_zero_missing_guards.R`.
- Total issues: 1 deferred documentation observation; Critical: 0; High: 0; Medium: 0; Low: 1.
- No concrete correctness defect found in the reviewed implementation. Static checks support the requested independent cell recoding and unchanged model design. Runtime completion, numerical checks, and rendered output remain pending.
- Followed `.agents/skills/data-analysis/SKILL.md` and `.codex/agents/r-reviewer.toml`. The referenced `.Codex/rules/r-code-conventions.md` does not exist at that location; a bounded filename search under `.codex` and `.agents` found no replacement. Its additional conventions could not be assessed.
- Read all four scripts and parsed all four successfully with R 4.5.2 using `--vanilla`. R startup emitted locale-setting warnings; neither parse call executed script bodies. No models, guards, or report rendering were run; no source scripts were edited.

## Issue 1: Stale estimation input description (deferred)

- **File:** `scripts/R/26_cesd_zero_missing_estimation.R:3`
- **Category:** Structure / Comments
- **Severity:** Low
- **Current:**
  ```r
  # Inputs: verified restricted panel and design from script 25.
  ```
- **Evidence:** Lines 7–20 actually load the script-26 preparation and recoded analysis panel. The inherited design is obtained by the driver from the previous restricted-results manifest; the estimation panel is not the old restricted panel.
- **Proposed fix:** At a future versioned maintenance point, clarify the comment:
  ```r
  # Inputs: verified script-26 recoded base panel; inherited script-25 design.
  ```
- **Rationale:** Prevents readers from mistaking independent recoding for reuse of the old joint-deletion sample. This is not a request to edit the active fingerprinted engine or rerun estimation. The report correctly explains the actual input, so the comment does not block this run.

## Correctness and alignment evidence

1. **Original base and independent recoding:** Driver lines 73–101 load and retain the original 318,926 rows, sort both copies on `source_row`, and recode COD and SO2 independently. Each pollutant's nonzero readings are checked against the original. No joint complete-case deletion occurs. Emission tonnes, logs, and output-normalized intensities are reconstructed from that pollutant's recoded values.
2. **Unchanged measures:** Driver lines 103–108 explicitly check generation quantities, generation tonnes, removal quantities/shares, and facilities. Guard lines 43–67 additionally compare every original column outside the ten permitted changed columns and independently reconstruct the emission transforms. This preserves prior removal-share validation rather than redefining it using missing emissions.
3. **Outcome masks:** Estimation lines 189–196 use `is.finite(get(outcome))`, then the specification's industry groups. Event studies use the same own-outcome mask at lines 222–226. Pre/post support is counted, not used as an additional outcome-specific selection rule. Guard lines 129–136 explicitly check that full-joint emission fits retain opposite-pollutant missing observations and firms lacking usable outcomes in both periods.
4. **Actual-row alignment:** Estimation lines 114–116 recover actual observations before lean serialization. Lines 199–205 enforce exact source-row identity for comparable static models, and lines 225–226 do so for event/static models. The guards separately match saved row IDs to panel rows, compare record and bundle membership, and check nested samples (lines 115–170). Covariance and coefficient comparisons use term names where order may differ.
5. **Model inventory:** Driver lines 41–54 enforce the two definitions, 12 outcomes, 13 specifications, 28 total static terms per definition/outcome, target scale, dates, fixed effects, and small-sample adjustment. Estimation lines 254–262 require 312 static plus four event fits, full rank, and the 24/120 primary/secondary coefficient-family sizes. Guards additionally expect 672 static and 192 event coefficients. These are assertions in source, not evidence that the active run has finished.
6. **Provenance and cache handling:** Preparation stores source, code, and recoded-panel hashes. Estimation lines 7–25 verify preparation provenance and create model provenance; lines 86–95 reject incompatible resumed records. Final checks revalidate direct inputs, the panel, and estimator/driver code. Exact rows, covariance, warnings, model summaries, and session information are saved. Guard lines 87–90 and 139–146 check hashes and record/bundle consistency. Report-generated tables and plotted data are saved in RDS artifacts as well as presentation formats.
7. **Inference:** Six-path restrictions are explicit matrices applied to the full clustered covariance. Event terms omit 2005 and do not multiply by `Post`; 24 lead coefficients enter each pretrend test. The guards independently recompute Wald statistics through Cholesky whitening and check Holm adjustments. Numerical success and covariance definiteness remain unexecuted checks.
8. **Unchanged-outcome replication:** Guard lines 175–201 compare ten outcomes across two definitions, i.e. 20 full-joint fits, with original CESD estimates: exact actual rows, named coefficient alignment, and covariance agreement at tolerance `1e-7`. Inclusion of log emissions/intensities is coherent: their positive-only construction should already exclude zero emissions, so recoding zero levels should not alter their usable samples. Agreement with the original saved objects is still pending execution; the prior engine was not independently re-reviewed.

## Identification and reporting disclosures

- Report lines 212–218 and 235–249 explicitly distinguish the original base from the previous joint restriction, explain independently retained opposite-pollutant readings, disclose actual-sample differences, and state that no additional outcome-specific pre/post filter is imposed.
- Report lines 219–231 describe fixed industry definitions, signed continuous targets and their stored-unit scaling, fixed effects, clustering, the no-B comparison, and conditional-mean interpretation. No added trimming, firm effects, or province trends are represented as part of this design.
- Report lines 252–258 distinguish sample/model changes from contamination-bias estimates and label exclusive cross-target inference exploratory rather than causal spillovers.
- Report lines 267–291 disclose pointwise inference, multiplicity families, the limits of pretrend non-rejection, post-policy outcome selection, genuine abatement zeros, and the distinction from a structural zero-truncated model. Generation/removal/facility measurement limitations are retained.
- The report's completed-model claims rely on the estimator's final count checks. They must not be treated as independently verified until estimation, rendering, and the guard script finish successfully.

## Checklist summary

| Category | Static assessment | Issues |
|---|---|---:|
| Structure & header | Pass with deferred input-description correction | 1 Low |
| Console output | Pass; major-stage messages, no progress print/cat loops | 0 |
| Reproducibility | Relative paths, hashes, seeded entry points; fresh-run execution untested | 0 |
| Functions | Documented helpers; companion dependencies supplied by driver | 0 |
| Domain correctness | Requested recoding and design supported by source; numerical validation pending | 0 |
| Figures | Explicit palette/theme, dimensions, transparent PNG/PDF export; visual inspection pending | 0 |
| RDS pattern | Models, samples, inference, report tables, and figure data persisted | 0 |
| Comments | Substantive interpretation documented; stale header noted above | Same issue |
| Error handling | Convergence, rank, finite estimates, masks, membership, and hash checks present | 0 |
| Polish | Readable and consistent; no material style concern | 0 |

## Pending verification and disposition

The parent should finish the already-running estimation/report and execute the supplied guards as planned. This review did not inspect unfinished outputs, load the full source dataset, compare the engine against script 25, execute the cross-run replication against original script 23, verify installed-package numerical behavior, or inspect rendered HTML/TeX/figures. No repository-wide audit or unrelated documentation changes were performed.

**Disposition:** Static review passes with one deferred Low documentation observation. No estimator change or model rerun is requested. The 96/100 score describes reviewed source quality only; successful runtime guards and visual output verification remain prerequisites for claiming completed verification.

## Parent release-verification addendum — 2026-10-22

- Estimation and reporting exited successfully: 312 static and four event fits, all
  full rank and converged where applicable; the model-warning table is empty.
- Executed `scripts/R/test_cesd_zero_missing_guards.R`: **3,322 checks passed**.
  This includes all model records, exact actual rows, own-pollutant masks, independent
  Wald/adjustment reconstruction, hashes and linked artifacts.
- All 20 full-joint fits for unchanged outcomes reproduce the original CESD actual
  estimation rows, coefficients and covariance (numerical tolerance 1e-7).
- An initial guard failure concerned descriptive attributes inherited from labelled
  source variables, not differing intensity values or missingness. The guard now
  compares numeric intensities exactly after removing descriptive attributes; no
  data, model specification or estimated result was changed to pass the check.
- The parent read `.claude/rules/r-code-conventions.md`, the existing conventions
  location, and checked the scientific palette, relative paths, documented helpers,
  explicit dimensions, transparent backgrounds and RDS output pattern.
- Inspected all four rendered PNG figures: labels and captions readable, reference
  lines and panels correct, no clipped titles or intervals. HTML links and all
  28 HTML / 28 TeX table files pass the release guards. TeX fragments were exported,
  not assembled into a standalone compiled document; tinytable emitted its normal
  required-preamble advisory. Startup locale/package-build advisories did not affect
  estimation. There were no estimation warnings.
- Minor report additions after static review provide sample-policy subtitles,
  standalone table notes and the 13-specification manifest; parent inspected the
  rendered outputs and tested their links. The source-quality score remains the
  independent reviewer's bounded 96/100, not a claim of independent runtime review.
- The low-severity engine-header comment remains deliberately deferred to preserve
  the completed run's code fingerprints. The report accurately identifies the new
  recoded original base panel rather than the prior joint-filtered panel.
