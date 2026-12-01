# Prefecture government tradeoff analysis: current-data baseline

**Date:** 2026-11-20  
**Status:** Mechanically verified; exploratory only; causal/publication use not authorized

## Question

How did prefecture governments balance assigned SO2/COD reduction targets
against pressure to preserve economic growth and the industrial tax base?

This package begins the analysis before annual government work reports are
available. It estimates environmental-effort and industrial-tax-base outcomes
with a common joint-target design, then tests whether responses vary with
predetermined industrial dependence.

## Implemented outcomes

| Family | Outcome | Primary window | Primary cities | Interpretation |
|---|---|---:|---:|---|
| Environmental effort | Environmental-control investment | 2002-2007 | 228 | Early implementation only |
| Environmental effort | Centralized wastewater-treatment rate | 2002-2010 | 230 | Diagnostic pending source audit |
| Economic/tax base | Industrial VAT payable | 2001-2010 | 280 | Industrial tax-base proxy, not retained fiscal revenue |
| Economic/tax base | Industrial profits-and-taxes | 2001-2010 | 280 | Industrial tax/profit-base proxy, not retained fiscal revenue |

Every primary sample requires at least two observed pre-policy and two observed
post-policy years per city. Unbalanced, boundary-excluded, and top-target-
leverage-city-excluded specifications are preserved as sensitivities.

Annual monetary outcomes are divided by fixed 2005 GDP and transformed with
`asinh`. Province-year fixed effects absorb common province-year price changes,
but no claim is made that this fully resolves relative local-price measurement.

## Specifications

The common static model is:

```text
Y_ct = city_FE + province×year_FE
       + beta_S(SO2 dose × Post)
       + beta_C(COD dose × Post)
       + baseline GDP per capita × year_FE
       + baseline secondary share × year_FE + error.
```

The event study replaces the two post interactions with target-dose-by-year
terms and uses 2005 as the reference. Both city- and province-clustered
inference are exported.

Heterogeneity uses two predetermined moderators:

1. 2005 secondary-sector GDP share.
2. The winsorized city mean of industrial VAT/GDP during 2001-2004.

The second moderator is no longer constructed from 2005, but it remains closely
related to the tax outcomes and must be interpreted as exploratory. Static
triple interactions are paired with target-dose-by-pressure event studies and
lead tests.

## Main exploratory estimates

For a 10-percentage-point tighter assigned target, the balanced-support,
city-clustered joint models estimate:

| Outcome | SO2 estimate | COD estimate | Holm-adjusted conclusion |
|---|---:|---:|---|
| `asinh` environmental investment / 2005 GDP | 0.0177 | -0.0106 | Neither significant |
| Wastewater-treatment rate, percentage points | 0.0084 | 0.9392 | Neither significant |
| `asinh` industrial VAT / 2005 GDP | -0.0119 | 0.0011 | Neither significant |
| `asinh` industrial profits-and-taxes / 2005 GDP | -0.0068 | -0.0132 | Neither significant |

No primary static coefficient survives Holm adjustment across the eight
target-outcome hypotheses. These are provisional associations, not causal null
effects, because the lead gates fail.

The wastewater result is also not a substantive estimate. Recorded zeros spike
to 98 cities in 2003 and 36 in 2006. Three prespecified sensitivities—treating
those zeros as missing, excluding 2003/2006, and estimating a positive-rate
linear probability model—produce no multiplicity-adjusted finding. They do not
replace a source-level audit.

No heterogeneous coefficient survives the revised 16-test Holm family within
an inference/sample. Heterogeneous lead tests fail widely, so the interactions
cannot currently identify differential causal responses to economic pressure.

## Scientific gates

| Gate | Result | Evidence |
|---|---|---|
| Measurement | FAIL | Wastewater 2003/2006 zero coding is unresolved |
| Main parallel trends | FAIL | 5/8 primary joint lead tests reject at 5% |
| Heterogeneous parallel trends | FAIL | 11/16 joint heterogeneity lead tests reject at 5% |
| Province small-cluster inference | NOT RUN | Wild-cluster bootstrap package/method not yet installed or implemented |
| Causal/publication authorization | NO | All preceding scientific gates must pass |

All four primary outcomes reject joint leads under province clustering.
Environmental investment also rejects joint leads under city clustering. The
tax-base outcomes pass the city-clustered joint lead tests but fail the province-
clustered tests, which makes province-level inference and leverage a central
diagnostic rather than a cosmetic robustness exercise.

## Verification and review

- 83 model objects were serialized with an exact model-file inventory.
- Inputs and the estimation script have SHA-256 hashes in `run_manifest.csv`.
- Mechanical verification passes 18/18 checks.
- Scientific approval is recorded separately as `FAIL`.
- Independent R review passes the revised package for provisional exploratory
  execution but not causal/publication use.
- The project-specific `.Codex/rules/r-code-conventions.md` referenced by the
  data-analysis skill is absent, so the established prefecture-script style was
  used as the fallback.

## What can proceed while work reports are collected

1. **Wastewater source audit:** trace the 2003 and 2006 zero codes to the
   yearbook/source tables and determine whether they mean zero, missing, or a
   reporting-regime change.
2. **Province-level inference:** implement a fixed-seed wild-cluster bootstrap
   and inspect province influence/leverage behind the city/province lead-test
   disagreement.
3. **Alternative trend design:** assess target-specific baseline trends,
   pre-policy matching/reweighting, and narrower outcome-specific designs. Do
   not select a specification only because it passes a pretrend test.
4. **Environmental performance outcomes:** add verified emissions or ambient
   pollution so effort can be separated from actual compliance.
5. **Work-report schema:** while collection proceeds, freeze fields for numeric
   GDP growth targets, environmental commitments, industrial-support actions,
   document availability, OCR quality, and source provenance.

The work reports will add the missing policy-choice layer: they can show whether
governments lowered growth ambitions, emphasized environmental enforcement, or
promised compensatory support. The current panel mainly observes realized
effort and outcomes, not the full balancing strategy.

## Files

- Estimation: `scripts/R/prefecture_government_tradeoff_estimate.R`
- Verification: `scripts/R/prefecture_government_tradeoff_verify.R`
- Outputs: `output/prefecture_so2_cod/tradeoff_current_v2/`
- Independent review: `quality_reports/prefecture_government_tradeoff_estimate_r_review.md`
- Research design: `quality_reports/research_ideation_local_government_environment_economy_tradeoff.md`

