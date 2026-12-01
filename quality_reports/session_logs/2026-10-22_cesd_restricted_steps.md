# CESD restricted-observation steps 1–3

## Completed request

Reran the empirical three-step roadmap on the exact user-selected 153,580 firm-years,
24,815 firms and 305 cities, 2001–2009. Raw zero/missing COD or SO2 readings are excluded
by observation, followed by retained pre/post-2006 firm support. Original raw data,
the original CESD base panel and previous results remain unchanged.

Entry point: scripts/R/25_cesd_restricted_steps.R. Companion estimation, reporting and
test_cesd_restricted_guards.R keep fitting, presentation and verification separate.
Results: output/cesd_restricted_steps/overview.html and supporting CSV/RDS/HTML/TeX files.

## Fixed design and scope

- I1 and I3 industry assignments remain fixed from 2005 pollution.dta, not CESD outcomes.
- Continuous signed city targets /10 stored units; no target or outcome trimming.
- City-year, industry-year and city-industry FE; city-clustered covariance and the
  previously used small-sample corrections. No firm FE or province trends added.
- Twelve existing CESD outcomes, four PPML and eight OLS.
- 312 static models: 13 specifications × 12 outcomes × 2 definitions.
- Step 1: SO2 broad, COD broad, both broad. Harmonized benchmarks, not exact paper replications.
- Step 2: remove other-only controls, then both-exposed treated industries, then add
  the other target within the same exclusive+N sample; both arms.
- Step 3: S+C+N with all four target-group slopes; full-sample three SO2 slopes and
  three COD slopes as diagnostics; full six-term additive joint model.
- Four primary full-joint PPML event studies, 2005 omitted, 24 joint pre-policy leads.

## Actual full-joint primary estimation samples

COD: 153,555 observations, 24,813 firms, 303 cities, for either industry definition.
SO2: 153,554 observations, 24,813 firms, 303 cities, for either industry definition.
The FE machinery removes 25 rows from each eligible primary outcome sample. One raw
negative SO2 reading remains eligible under the literal requested rule but is an invalid
SO2 outcome; it is not imputed or fed to PPML. Other outcomes and industry subsets have
their own actual counts, all recorded in tables/model_samples.csv.

## Main results (all percent effects per 10 stored target units)

Step 1, I1 SO2-broad model: SO2 emissions -2.0918%, raw p=0.019981.
I3 counterpart: -1.2862%, raw p=0.094940. Neither COD-broad own-emission coefficient
is significant at 5% (I1 p=0.734894; I3 p=0.476289).

Step 2, S+N sample with both targets: COD-target × S on COD emissions is +27.0666%
(I1, raw p=0.028036, 95% interval 2.6159% to 57.3432%) and +51.9178%
(I3, raw p=0.001109, interval 18.1590% to 95.3219%). These are exploratory,
pointwise associations. They do not establish causal spillovers, and restricted-sample
coefficient changes are not identified contamination bias.

Step 3: only one of 24 primary full-joint emission slopes is raw-significant at 5%:
SO2 × B on SO2 emissions under I1 is -4.0102%, raw p=0.031206, Holm p=0.748935.
None of the 24 primary slopes survives its Holm family; none of the 120 secondary
full-joint slopes survives the separate secondary family either. The full-model cross-target
zero restrictions are not rejected for primary emissions (raw p=0.2227–0.4507);
non-rejection is not evidence that those paths equal zero.

Overall 24-lead pretrend tests, raw p / Holm p across four tests:

- I1 COD: 0.106842 / 0.213685.
- I1 SO2: 0.041676 / 0.125028.
- I3 COD: 0.660547 / 0.660547.
- I3 SO2: 0.001229 / 0.004916.

Thus both SO2 outcomes reject at the raw 5% level; I3 SO2 also rejects after Holm.
COD non-rejection does not prove parallel trends. Outcome-based sample selection,
including post-policy readings, remains a causal-identification concern.

## Verification and execution notes

- Main run exited successfully; all 316 cached model signatures match final estimation code.
- 2,801 release guards passed: exact sample reconstruction, stayer restrictions, I1/I3
  industry codes, unchanged source measurements, all model memberships/support, full rank,
  PPML convergence, coefficient/VCV save-load equality, independent Cholesky Wald tests,
  correction families, report links and expected table counts.
- Model warning table is empty. R startup locale/package-build notices and the LaTeX
  table preamble advisory are not estimation warnings; no paper/deck compilation requested.
- Four PNG figures visually inspected; each has a PDF and plotted-data RDS counterpart.
- 28 modelsummary tables exported in each of HTML and TeX formats.
- Bounded independent final static review: 92/100; no remaining critical/high/medium
  static findings after the release-guard addendum. Numerical/visual checks were performed
  by the parent agent, not represented as independently executed by the reviewer.
- Compact fixest summaries preserve coefficients, covariance and nobs exactly. Exact
  source-row identities are stored separately; do not call obs() on the lean cached fit.
- Earlier partial runs were interrupted to remove expensive memory cleanup and execution-frame
  serialization. The final complete run refitted every model with the final fingerprint.
  A fresh baseline check reproduced coefficients and covariance with maximum difference zero
  and identical row membership. Previous CESD results were not overwritten.

No significance-driven model selection was performed. Geography and raw CESD label
harmonization were not reopened; 153 retained early rows carry the existing sector-label caveat.
