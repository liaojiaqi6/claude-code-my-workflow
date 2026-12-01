# Pretrend tests for the full six-path joint model

Date: 2026-10-21. Scope: user's request to test pretrends, following the full
six-term joint model. Choices below are fixed before event-study estimates.

## Preserve the analysis design

- Test the full joint model under I1 and I3 for lnemp, lnoutput, lnsales,
  rprofit and rva: ten event-study fits. This pass does not test every restricted
  industry-ladder specification and does not choose a preferred definition.
- Reuse the script-19 observed-stayer universe and require exact estimated rows
  equal to each script-20 Full_six model. Preserve signed, untrimmed targets / 10,
  city-year/industry-year/city-industry FE, city-clustered covariance and existing
  finite-sample adjustments. No new firm filter, trends, geography edits or bins.
- Keep neither-high N as reference; S=SO2-only high, C=COD-only high, B=both-high.
  Freeze no new firm assignment; existing non-switcher/survivor selection remains.

## Dynamic specification

Y_ict = three pairwise fixed effects
        + sum_{p in SO2,COD} sum_{g in S,C,B} sum_{k != 2005}
          beta[p,g,k] * (Target[p,c]/10) * 1(industry group=g) * 1(year=k)
        + error.

2005 is the omitted reference year; policy starts 2006. Crucially, dynamic
regressors use year indicators instead of multiplying by Post, so pre-policy
coefficients are not mechanically zero. All six paths enter the same regression.
All available outcome years are used: 2001-2009 except rva 2001-2007. Thus each
model has 48 estimated terms, or 36 for rva. No post-year binning.

## Predeclared tests and output

Primary test for each model: all 24 pre-policy coefficients (six paths x
2001-2004) jointly zero. Secondary diagnostics: both 12-restriction pollutant
tests and six 4-restriction target-by-group tests per model. This gives 90 tests:
10 overall, 20 pollutant-level and 60 path-specific. Use clustered Wald F tests
with G-1 denominator degrees of freedom. Assert full restriction-covariance rank;
do not silently drop unidentified coefficients from tests.

Report raw p-values and Holm adjustments separately within these three explicitly
defined families (10/20/60). Plot pointwise city-clustered 95% t intervals, not
simultaneous bands. Include all leads and lags; display 2005 as a normalized zero,
not an estimated coefficient. Report pre-period coefficient magnitudes and
uncertainty as well as tests. No equivalence bound is imposed or invented.

Save fits, actual source-row IDs, coefficient/test tables, sample/group/year audits,
rank/conditioning diagnostics, RDS bundles and HTML/TeX outputs. Produce five
six-panel figures comparing I1/I3 paths, plus an accessible HTML overview. Reporting
must preserve exact integer sample counts and support a report-only rerun.

## Verification and interpretation

- Verify exact full-sample equality with static script-20 fits, 2005 omission,
  all four pre years per path, finite coefficients/CIs, full requested rank and
  actual city clustering. Inputs and previous results must remain unchanged.
- Use independent bounded r-reviewer in parallel with main output verification.
  Address material findings; record implementation quality separately from
  research-design validity. Do not rerun all fits merely for review.
- Rejection warns against the current parallel-trends specification; non-rejection
  does not establish parallel trends or adequate statistical power. Pre-period
  changes can also reflect panel composition or measurement; no causal mechanism
  is assigned by these tests. No specification search to obtain favorable tests.

## Execution and verification

Completed all ten models, 456 estimated coefficients and 90 predeclared tests.
Five six-panel figures and paired HTML/TeX coefficient tables are saved. All
68 post-estimation guards passed; exact static/event samples and input hashes
are unchanged. Every plot was visually checked and all 16 report links resolve.
Independent bounded review verified the numerical tests and reporting correction,
with zero open findings and an implementation score of 100/100.

All ten overall tests reject at nominal 5%; seven reject after Holm adjustment.
No specification was changed in response. Results and limits are recorded in
`quality_reports/session_logs/2026-10-21_joint_event_pretrends.md`.
