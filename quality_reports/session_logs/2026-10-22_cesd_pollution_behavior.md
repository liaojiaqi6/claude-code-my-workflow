# CESD COD/SO2 pollution behavior

Date: 2026-10-22. Request: study pollution behavior using CESD, emphasizing COD and SO2.

## Deliverables

- `scripts/R/22_cesd_pollution_audit.R`: full raw metadata, coverage, missingness, distributions and accounting audit.
- `scripts/R/23_cesd_pollution_behavior.R`: separate CESD preparation and six-term static/dynamic models; `--prepare-only`, `--models-only`, `--resume`, `--report-only` options.
- `scripts/R/23_cesd_pollution_report.R`: saved-result HTML report, modelsummary HTML/TeX tables and six scientific figures.
- `scripts/R/test_cesd_pollution_guards.R`: sample/measurement/model/inference/export guards.
- `output/cesd_pollution_behavior/overview.html`: user-facing report with all sample and measurement qualifications.
- Source data and ASIF results are unchanged. CESD firm identifiers were not linked speculatively to ASIF.

## Sample and model

Raw CESD has 717,056 observations/214,678 firms in 2001–2009 across all sectors. Switch/invalid-assignment exclusions precede manufacturing and target filters. Requiring observed pre and post years yields 318,926 rows/48,048 firms/305 cities; 11,963 firms have all nine years. Existing geography rules and the verified Liuzhou split are reused; wider historical geography remains deferred.

Fixed 2005 I1/I3 classifications, signed raw targets divided by 10, Post starts in 2006. Six slopes SO2*S/C/B and COD*S/C/B, all interacted with Post. City-year, industry-year, city-industry FE; city clustering and existing finite-sample settings. No trimming, winsorization, province trends or firm FE. PPML is used for nonnegative emitted/generated levels with zeros; OLS for positive-emission logs/intensities, valid removal shares and treatment-facility indicators. PPML's multiplicative conditional-mean estimand differs from prior ASIF additive OLS.

24 static fits plus four dynamic PPML fits. All four event models retain exactly the corresponding static PPML rows (COD 314,446; SO2 316,275); all have 305 city clusters. Desulfur-specific variables are unavailable post-2003 and are not estimated. General exhaust facilities must not be interpreted as desulfurization technology.

## Findings

Balanced fixed-membership 2005–2009: COD mean emissions -25.2584%, SO2 -11.5784%; generated quantities +3.5521%/+10.3825%. Aggregate removed/generated shares 77.6356%→83.8579% (COD), 58.8731%→67.0554% (SO2). These are descriptive reported quantities, not causal effects; generation = emitted + removed mechanically in the source to rounding precision.

Primary static PPML: one raw p<.05 out of 24 (I1 SO2*B on COD emissions, -4.8795% per 10 target units, raw p=.0215042); none survives Holm. This cross-response does not replicate under I3. No general zero-effect claim is warranted.

Pretrends, 24 leads each: I1 COD raw/Holm .0235258/.0470517; I1 SO2 7.5762e-8/3.0305e-7; I3 COD .111425/.111425; I3 SO2 1.0196e-6/3.0588e-6. Thus three of four reject after correction. Secondary outcome event studies are not run in this pass.

Pre-policy C-group observations report positive SO2 about 81% of the time; S observations report positive COD about 36–37%. The labels are high-exposure classifications, not pollutant-exclusive firms.

## Verification and implementation notes

First guard run: all 204 checks passed. Locale was then explicitly set to UTF-8 to suppress avoidable Chinese-column encoding warnings; the second run passed all 204 checks without those warnings. Only standard startup locale messages remain. Final review status will be recorded below.

Inspected rendered emissions forest, descriptive trends and both six-panel event plots; no clipping/overlap observed. All images/tables and data objects saved for reuse.

Initial mapping-expression traversal encountered missing AST arguments; fixed before panel creation. Initial OLS standardization had a data.table outcome-name collision; fixed by computing the outcome SD outside the expression. Six previously completed PPML fits were reused; no sample or specification changed. The remaining models and report completed with no recorded model warnings. R startup/package-version and LaTeX-preamble messages are nonfatal.

Independent r-reviewer required by the data-analysis skill is reviewing scripts and saved output. No commits, raw-data edits or unrelated-file changes requested.

Additional metadata audit: 391 retained observations (198 in 2001, 193 in 2002) have a non-C sector text label despite numeric industry codes defining manufacturing; all available two-/three-/four-digit prefixes agree. Later years have no sector-label disagreement. No CESD preprocessing source was located, so the report flags this provenance uncertainty rather than overwriting labels or reclassifying rows. Industry assignments and observed-stayer status are conditional on the supplied numeric codes.

Future cache safety: `--resume` now rejects cached fits unless their fingerprints match raw inputs/maps, prepared panel, analysis code, fixest version and formula/configuration. The currently completed legacy fits predate these attributes and therefore cannot be resumed after this safety patch; `--report-only` is available and `--models-only` without `--resume` regenerates fits with fingerprints. This maintenance change does not alter the completed estimates, all verified from saved row memberships/covariances.

The negative cache test was executed: attempting `--models-only --resume` correctly stopped at the first unsigned legacy fit before re-estimation. Final saved-result guards again passed 204/204. The initial independent reviewer did not return a report and was stopped; a replacement reviewer is conducting a bounded read-only check.

Final review completed by the replacement independent reviewer: **92/100**, no remaining Critical/High/Medium implementation findings. Review scope was source and existing CSV inspection, not an independent re-estimation or raw-data validation; this score does not certify causal identification. Report saved at `quality_reports/23_cesd_pollution_behavior_r_review.md`. Both reviewers are now closed. All six PNGs inspected, all linked assets resolve, report-only rendering completed, and the report was queued for opening in the user's workspace panel.

Unchanged source MD5: CESD `334eb6bd89c15b1b59b7bea786fcc018`; ASIF analysis `bd3fb2abb326604ba447b526108688d0`; pollution classifications `e8a4e19ddc6083e5fe697e163ee689d6`.
