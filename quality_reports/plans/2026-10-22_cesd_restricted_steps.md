# CESD observation-restricted steps 1–3

## Request and fixed scope

Use the user-selected 153,580 firm-year / 24,815-firm starting sample. Exclude
only raw zero/missing COD or SO2 observations, then require retained observations
on each side of 2006. Preserve all earlier outputs and the raw/prepared inputs.
The one negative SO2 reading remains in sample eligibility, but the existing
invalid-outcome treatment stays NA; never feed a negative outcome to PPML.

## Design (fixed before looking at new estimates)

- CESD 2001–2009; same numeric-industry/city stayers and city-target joins.
- Fixed 2005 I1 intensity and I3 total-emission industry definitions.
- Continuous signed city targets, /10 stored units, no target or outcome trimming.
- City-year, industry-year, city-industry fixed effects; city-clustered covariance
  and existing finite-sample corrections; no firm FE or province trends added.
- All 12 existing CESD outcomes: four PPML emission/generation outcomes and
  eight OLS log emissions, log intensities, removal shares and facility indicators.
- Step 1: broad SO2 alone, COD alone, and two broad exposure interactions.
  These are harmonized literature-style benchmarks, not exact paper replications.
- Step 2: remove the other-only comparison group; then restrict to own-only + N;
  then add the other target interacted with that same own-only group. Both arms.
- Step 3: S+C+N four-slope model (not zero restrictions on the full sample), then
  full-sample SO2-three and COD-three diagnostic models, and full six-term joint model.
- 13 specifications × 12 outcomes × 2 definitions = 312 static models.
- Four full-joint emission event studies, 2005 omitted, 2001–2004 joint lead tests.
- Predeclared full-model Wald restrictions: SO2 paths zero, COD paths zero,
  cross-target paths zero, both=exclusive, and the combined broad-model restrictions.
- Holm correction for 24 primary full-joint emission slopes; 120 secondary full-joint
  slopes separately; 4 overall lead tests; diagnostic restrictions by named test family.
  Ladder coefficients are exploratory and individually reported, not selection criteria.

## Implementation and verification

1. Reconstruct exact eligibility from saved raw-reading flags; verify original hashes,
   firm-year uniqueness, exact counts, and updated pre/post support.
2. Save separate panel, support/descriptives and manifest in output/cesd_restricted_steps/.
3. Fit/checkpoint each model with an input/design fingerprint and exact source-row membership.
4. Confirm common actual rows within nested models on each outcome/sample; record all
   missing-outcome and fixed-effect exclusions instead of claiming every fit uses 153,580.
5. Save complete tables, models, covariances, row membership and session metadata.
6. Generate an HTML overview, publication tables and labelled PNG/PDF figures using cached results.
7. Run independent bounded R review, numerical guards and visual checks; fix high-risk issues.

## Interpretation limits

This is outcome-selected analysis: zeros may be genuine behavior, including post-policy
responses. Excluding them changes the population/estimand, and passing lead tests would
not resolve selection. Do not label changed coefficients as identified contamination bias.
Preserve the previous metadata caveat about early sector labels; do not reopen deferred
geography research or reclassify industries from CESD emissions.

## Completion

Completed 2026-10-22: 312 static fits and four event studies, all report outputs,
2,801 passing guards and four figure inspections. Independent review findings were
addressed through design/provenance assertions and release guards. See the matching
session log for results, actual estimation samples and interpretation limits.
