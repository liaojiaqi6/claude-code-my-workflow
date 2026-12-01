# Final-GY I1 five-year exit hazard analysis

Proposed on 2026-11-19 (Asia/Shanghai). Approval precedes estimation.

## 1. Freeze the exit sample and design

- Verify the published gate and model manifests, then join the archived
  `admin_exit_w5` estimation IDs to `gate/transitions.rds` under
  `output/exit_final_GY_20261119/`. Reconcile 1,210,914 transitions, 271,737
  final firm IDs, 305 cities, and 15,678 events. This is the I1 linear DDD
  starting sample after singleton removal.
- Retain the 2002–2009 observed intervals `(origin_year, transition_year]`,
  incumbency, manufacturing, valid city/industry/target assignments, and
  observed nonmover restrictions. Enter each firm at its first eligible origin.
  Use observed intervals through its last eligible origin, with gaps outside
  the risk set. Verify at most one event per firm and no intervals after it.
- Use the sealed five-year `注销` or `吊销` outcome. The event year is (L+1)
  for a last ASIF year (L). CARD approval confirms it during (L+1) through
  (L+5). Existing row-level CARD rules and later-presence guards carry through.
  Unknown outcomes remain outside the estimation sample.
- Use I1 classifications S, C, B and N. Keep six `target × Post × group`
  interactions, one for each pollutant and S, C and B. N is the reference.
  Keep signed targets per ten points and Post beginning with the transition into
  2006. In event studies replace Post with transition-year interactions and
  omit 2005.

## 2. Fit complementary log–log first

Fit two binomial models with the complementary log–log link, one static and
one event study. The outcome is the binary exit indicator on the 0/1 scale.
Use city × year, two-digit industry × year, and city × industry fixed effects
and city-clustered inference. Check the installed fixed-effects binomial
estimator on a small separated-cell fixture before fitting the full sample.
[Grouped proportional hazards](https://doi.org/10.2307/2529588) ·
[Fixed-effects GLM documentation](https://lrberge.github.io/fixest/reference/feglm.html)

The starting sample contains 697 city-year, 2 industry-year, and 3,843
city-industry cells with zero events. These counts overlap through their rows.
Audit iterative perfect prediction and singleton removal. Publish exact
removed IDs and reasons, by year and I1 group, along with the retained numbers
of rows, firms, cities and events. Check finite coefficients, convergence,
rank and covariance support for all six static paths and 42 event-study
coefficients. If a required term or lead block lacks support, mark it
non-estimable and show the diagnostic.

## 3. Fit city-stratified Cox as a robustness check

Use calendar time, the same start–stop intervals and the complementary
log–log estimation rows for the like-for-like comparison. City strata give
each city its own baseline hazard over calendar time. Include industry × year
controls and time-constant city × industry effects as ordinary covariates.
Normalize collinear nuisance effects while preserving the six treatment paths.
Use city-clustered inference and the Efron tie method on the observed annual
exit clock. Document city-year risk-set sizes, events, ties and effective
support. City-years with no exits contribute no Cox event comparison.
[Cox model documentation](https://stat.ethz.ch/R-manual/R-devel/library/survival/html/coxph.html)

Assess computation before a full fit. The archived sample has 7,222
city-industry cells, so a dense observation-level design with their indicators
would be large. If direct `coxph` is impractical, evaluate the unweighted
Efron partial likelihood from city-industry-year risk and event counts, using
sparse nuisance controls. Validate likelihoods, slopes and city-clustered
covariance against unweighted `coxph` on smaller panels with tied events.
Keep Efron's original risk-set counts in the grouped likelihood. Frequency
weights in standard `coxph` generally give a different Efron calculation.

Audit separation and any further sample changes. Use a common estimable
intersection for an additional comparison if the two hazard models need
different support. Report any full-sample Cox specification that cannot be
validated or identified, with its diagnostic.

## 4. Inference, comparison and output

- For each event study, retain the omnibus 18-lead test for 2002–2004, the
  two nine-lead pollutant tests, and the six three-lead path tests. Use the full
  city-clustered covariance and report each block's rank and degrees of
  freedom. Report raw p-values throughout. Apply Holm within the two pollutant
  blocks and within the six path blocks of each estimator. The omnibus is the
  primary test for this one endpoint. Keep the archived I1 omnibus raw
  p-value (0.090135) as the starting benchmark and label its original Holm
  family separately.
- Report log-hazard coefficients and exponentiated coefficients with 95%
  intervals, in static and 2005-referenced event-study displays. Use the
  linear DDD's percentage-point scale for its own estimates. Refit the same
  I1 linear DDD on hazard-model rows if support changes, to distinguish
  estimation-scale changes from changes in the sample.
- Save reproducible code, exact memberships, four planned hazard fits,
  coefficient and lead-test tables, 6-path figures and an HTML comparison in
  a fresh output directory. Verify joins, outcome counts, risk sets, design
  rank, clustered inference and result readback. The versioned final-GY
  release provides the benchmark and source inputs. Scope is I1 and this
  single five-year endpoint.

## Execution record

The recursive binomial support check removed 209,089 transitions and 12
events in four rounds. The complementary log–log and matched linear models
use 1,001,825 transitions from 233,852 firms in 298 cities, with 15,666 exits.

The city-stratified Cox model encountered monotone likelihood from local
city–industry effects in four cities. The finite contrasts are estimated at
the Efron likelihood limit, where 62 non-exit transitions in 10 risk cells
receive zero weight. All 15,666 exits and 298 city strata remain. The full
risk-set likelihood converges to the reduced likelihood under a diverging
local-effect offset. Unweighted `coxph` fixtures with tied failures verify
slopes, likelihoods, and the city-level sandwich covariance.

The common finite-fit sensitivity excludes the four cities with monotone
likelihood and uses 1,001,578 transitions, 233,737 firms, 294 cities, and
15,649 exits for all three estimators. All new 18-, nine-, and three-lead
test blocks have full covariance rank. The main 18-lead omnibus p-values
are 0.13690 for complementary log–log, 0.12747 for Cox, and 0.19837 for
the matched linear benchmark. The corresponding four-city exclusion values
are 0.15937, 0.14663, and 0.23806.

From the repository root, run the following in order against the sealed
November 19 exit release and a fresh output location. The scripts use R
4.5.2 and record package versions in the stage manifests.

```text
Rscript --vanilla scripts/R/final_gy_i1_hazard_cloglog.R
Rscript --vanilla scripts/R/final_gy_i1_hazard_cox.R
Rscript --vanilla scripts/R/final_gy_i1_hazard_report.R
```

The report is at `output/exit_final_GY_I1_hazards_20261119/report/results.html`.
All three run manifests, the 42 frozen source hashes, and the three protected
exit-release pins verified. The CSV readback recovered 42 static coefficients,
294 event-study coefficients, and 63 lead tests across the main and sensitivity
comparisons. An independent R review verified the likelihood and inference.
The HTML rendered at desktop and mobile widths with both figures and all
twelve linked files available. The hazard and linear figures also have PDF
exports. After a display correction, the final render reused the completed
four-city fits from a checkpoint that matched an independent rerun byte for
byte.

## November 20 HTML update

Add a model column to the sample-flow table and a collapsed model guide with
the I1 treatment terms, four fitted equations, the event-study variant, and
an SO₂×B example. Build the update from the sealed report and its existing
CSV files. Verify the four sample assignments, equation rendering, disclosure
controls, and local links at desktop and mobile widths. Preserve the original
report and verify that the model objects, figures, tables, and estimation
manifests keep their original hashes.

Published at the existing report path. The presentation script
`scripts/R/final_gy_i1_hazard_model_guide.R` takes the original report directory
and a fresh sibling directory. The original report is preserved in
`output/exit_final_GY_I1_hazards_20261119/.report_before_model_guide_20261120/`.
Both presentation manifests verified, the eleven result assets matched their
original hashes, and the estimation manifests and all 42 frozen sources
verified. At 1360 px and 390 px, Edge confirmed the four sample assignments,
six equations, keyboard and mouse disclosure controls, and twelve local links.

## Static p-values and section order

Add raw coefficient p-values beneath the reported intervals in the main and
four-city static tables. Move the main pre-trend tests below the event studies
and place the four-city static estimates before the corresponding lead tests.
Render both the workspace report and the shareable copy from sealed estimates.
Verify each displayed p-value against the static coefficient export and check
the new reading order in the browser.

Published both HTML copies at their existing paths. Browser readback at
1360 px and 390 px verified the new section order and matched all 42 displayed
p-values to the coefficient export at four decimal places. The isolated
offline attachment displayed both figures. The model seals, numerical and
figure assets, and all 42 frozen source files verified.
