# Research ideation: how local governments balance environmental mandates and economic pressure

**Date:** 2026-11-20  
**Setting:** Prefecture-level responses to assigned SO2 and COD reduction targets
under the 11th Five-Year Plan

## Central question

The project should not ask only whether stricter mandates produced more
pollution-control investment or larger emission reductions. The deeper question
is how local governments adjusted a **portfolio of policies** when environmental
target responsibility and the environmental-protection "one-vote" system pushed
toward compliance, while growth, employment, and tax incentives pushed toward
protecting local industry.

The empirical object is therefore a vector:

1. **Environmental effort:** pollution-control investment, treatment capacity,
   inspections, fines, closures, and mandated abatement.
2. **Economic shielding or compensation:** subsidies, infrastructure, land or
   credit support, tax concessions, project approvals, and announced growth
   targets.
3. **Environmental performance:** emissions, ambient pollution, and target
   attainment.
4. **Economic/fiscal performance:** GDP and industrial growth, employment,
   industrial tax base, and—when collected—retained local fiscal revenue.

Reduced-form estimates can show how that portfolio changed. They cannot by
themselves recover the government's welfare weights or prove that an observed
combination was optimal. Recovering preference weights would require a later
structural model with explicit policy constraints and stronger assumptions.

## Common causal design

For every outcome `Y_mct`, estimate the same signed joint-dose model:

```text
Y_mct = city_FE_c + province×year_FE_pt
        + beta_S,m (SO2Dose_c × Post_t)
        + beta_C,m (CODDose_c × Post_t)
        + baseline_c × year_FE_t + error_mct.
```

`SO2Dose` and `CODDose` are assigned reduction targets, signed so that larger
values mean stricter mandates and scaled in 10-percentage-point units. Estimate
SO2-only, COD-only, and joint models on identical samples, but interpret the
joint model as primary. Replace `Post` with target-by-year interactions for the
event study and use 2005 as the reference year.

The coefficients identify conditional target-dose responses among cities with
different assigned target intensity; they do not identify the national effect
of introducing the Five-Year Plan. Existing lead failures must be resolved or
clearly reported before any coefficient is described as causal.

Do not put environmental investment, enforcement, realized emissions,
compliance, post-policy industrial composition, or post-policy fiscal outcomes
on the right-hand side of a GDP or tax regression. Those are outcomes or
mediators, not baseline confounders.

## Research questions and hypotheses

### RQ1. How did stricter mandates change the policy portfolio?

**H1a:** Own-pollutant mandates increase environmental effort. COD targets
should have a stronger effect on wastewater treatment, while SO2 targets should
have a stronger effect on air-pollution controls and enforcement of dirty
industrial sources.

**H1b:** If governments protect the economic base while complying, stricter
targets should also increase compensatory pro-growth actions, especially in
industry-dependent cities.

Estimate the common model separately for all green and pro-growth action
outcomes. For counts such as inspections or closures, use PPML with the same
fixed effects; for continuous spending use `asinh(real per-capita spending)`
and a positive-spending indicator; for bounded treatment rates use percentage-
point OLS as primary.

### RQ2. Does pre-existing economic pressure change the response strategy?

Define pressure only with information measured by 2005 or earlier. Candidate
components are the industrial share, industrial employment dependence,
industrial VAT payable relative to baseline GDP, export dependence, and—after
a proper fiscal panel is collected—fiscal self-sufficiency or fiscal gaps.

```text
Y_mct = ... + beta_k (Dose_k,c × Post_t)
             + gamma_k (Dose_k,c × Post_t × Pressure_c,pre)
             + Pressure_c,pre × year_FE_t + error_mct.
```

**H2a (shielding):** High-pressure cities increase compensatory economic
support and experience smaller losses in industrial output, employment, or tax
base for a given assigned target.

**H2b (environmental compromise):** High-pressure cities make smaller gains in
environmental performance or rely more on end-of-plan campaigns and reporting
adjustments.

**H2c (capacity):** An alternative is that richer or fiscally stronger cities
can finance both compliance and economic protection. Signs are therefore an
empirical question; the interaction should not be presented as mechanically
measuring resistance.

Use components separately first. A pressure index may be added only after its
components and weights are frozen using pre-policy data.

### RQ3. Did cities achieve environmental improvement while preserving growth and the tax base?

Estimate environmental and economic outcomes as a system, not as a regression
of one realized outcome on another. Stack outcomes after standardizing each
with its **pre-policy** mean and standard deviation:

```text
Z_mct = city×outcome_FE_cm + province×year×outcome_FE_ptm
        + sum_m beta_S,m (SO2Dose_c × Post_t × 1[outcome=m])
        + sum_m beta_C,m (CODDose_c × Post_t × 1[outcome=m])
        + error_mct.
```

This produces comparable coefficients for environmental effort, environmental
performance, growth, employment, and tax-base outcomes. Report the full vector,
confidence intervals, and joint Wald tests:

- Did green effort and environmental performance rise jointly?
- Did economic shielding rise at the same time?
- Were gains in environmental performance accompanied by losses in growth,
  employment, or the industrial tax base?
- Are effects different between SO2 and COD mandates?

Cluster by city for serial correlation and report province-clustered and wild-
cluster-bootstrap inference as sensitivity checks. Do not combine all outcomes
into a single "balance score" unless outcome weights are justified externally.

For communication, plot each target's estimated response vector as an
environmental/economic policy map. This is a reduced-form tradeoff map, not a
causal production frontier.

### RQ4. Did governments change tactics over the plan cycle?

Use target-by-year estimates to distinguish:

- early investment and treatment-capacity construction;
- ongoing enforcement or economic compensation;
- late-plan shutdowns, production restrictions, or target "sprints";
- discontinuities or bunching in reported target completion near 2010.

The 2008 global shock is an important confounder. Province×year effects absorb
common provincial shocks, but not differential exposure across cities. Add a
pre-2006 export-dependence-by-year control or estimate heterogeneity by baseline
export exposure. Do not use realized 2008 export declines as controls.

### RQ5. Did the one-vote system alter political accountability?

If leader data are assembled, test whether target assignment and verified
target completion predict party secretary/mayor turnover or promotion,
conditional on pre-policy characteristics and economic performance. Separate
assigned pressure from realized attainment:

- Assigned target intensity is predetermined treatment intensity for the main
  response analysis.
- Realized compliance is endogenous and must not replace assigned targets as
  treatment.
- A career regression using realized compliance is associational unless a
  credible additional identification strategy is developed.

This extension would connect the policy portfolio to the political mechanism,
but it is not necessary for the first prefecture-level paper.

## Descriptive balance typology

For interpretation, cities can be classified after the fact into four groups:

| Environmental target | Economic/tax performance | Description |
|---|---|---|
| Met | Preserved | Win-win |
| Met | Weakened | Environmental priority |
| Missed | Preserved | Growth priority |
| Missed | Weakened | Lose-lose |

Use this only as a descriptive outcome or in a multinomial summary. Do not
condition the causal regressions on these realized categories, because both
axes can be affected by the assigned mandates.

## Outcomes available now

### Environmental side

- **Environmental pollution-control investment:** usable mainly for 2002-2007;
  234 cities have at least two pre- and two post-policy observations. This is an
  early-implementation outcome, not a full-plan outcome.
- **Centralized wastewater-treatment rate:** partially observed for 2002-2010;
  234 cities have at least two pre and two post observations. The suspicious
  concentrations of zeros in 2003 and 2006 must be audited first.
- **Emissions/target attainment:** use verified pollution data when available;
  distinguish official reported performance from independent or firm-based
  measures where possible.

### Economic and tax-base side

- GDP growth and other socioeconomic outcomes already used in the prefecture
  preflight.
- `规模以上工业企业本年应交增值税_全市_万元` (industrial VAT payable) and
  `利税总额_全市_万元` (total industrial profits-and-taxes) have at least two
  pre and two post observations for 286 cities. Deflate monetary values and use
  `asinh(real per-capita amount)` or a ratio to **baseline** GDP as primary
  transformations.
- These variables measure the above-scale industrial tax/profit base. They are
  not retained prefectural fiscal revenue and must not be labeled as such.
- The supplied `地方一般公共预算收入_全市_万元` is populated only in 2010,
  so it cannot identify a panel response. Consistent fiscal revenue, spending,
  transfers, and expenditure-category data must be collected separately.

### Pro-growth policy actions still needed

Priority collection targets are annual government work-report growth goals,
industrial subsidies, development-zone or infrastructure spending, land
supply/land concessions, bank credit or guarantees, tax concessions, and major
project approvals. These distinguish active economic shielding from a merely
small negative economic outcome.

## Specifications to avoid

1. **Do not regress growth on realized emission reduction** and call the slope
   the cost of regulation; both are jointly determined by policy choices and
   shocks.
2. **Do not use assigned targets as an instrument for realized reduction** in a
   growth equation without defending exclusion. Targets can directly change
   investment, enforcement, expectations, and economic support, so exclusion
   is unlikely to hold.
3. **Do not control for realized compliance or policy effort** when estimating
   total target effects.
4. **Do not use investment per ton reduced as the primary outcome.** Noisy or
   endogenous reductions create unstable denominators; such ratios can be
   descriptive accounting only.
5. **Do not infer government preferences from one coefficient.** A smaller GDP
   loss may reflect successful compensation, weak enforcement, industrial
   structure, measurement error, or greater administrative capacity.

## Immediate estimation package

### Package A: feasible with current data

1. Re-estimate the joint SO2/COD event study for GDP growth and industrial
   outcomes, retaining all existing pretrend and leverage diagnostics.
2. Add industrial VAT payable and total profits-and-taxes as tax-base outcomes;
   audit units, deflators, zeros, and breaks before estimation.
3. Estimate early environmental investment responses for 2002-2007.
4. Estimate wastewater-treatment responses only after resolving the 2003/2006
   zero-reporting problem.
5. Stack the validated outcomes and report target-specific response vectors and
   joint tests. Treat results as descriptive/conditional when lead tests fail.
6. Add pre-2006 industrial-dependence heterogeneity, using frozen baseline
   measures and target-by-year controls.

### Package B: highest-value data extension

Build a city-year panel of government work-report growth targets and concrete
environmental/economic policy commitments, followed by consistent prefectural
fiscal accounts. This directly measures the government's intended balancing
strategy rather than inferring it only from realized outcomes.

### Package C: political mechanism

Merge party secretary and mayor tenure/promotion histories, inspection episodes,
and verified target attainment. Use this to test whether political incentives
explain variation in the policy portfolio.

## Ranking

| Priority | Analysis | Feasibility | Contribution |
|---:|---|---|---|
| 1 | Joint environmental/economic response vector | High/medium | Directly answers how the portfolio changed |
| 2 | Baseline industrial/tax dependence heterogeneity | High/medium | Tests how economic pressure changes tactics |
| 3 | Work-report growth goals and policy commitments | Medium after collection | Measures intended balancing strategy |
| 4 | Full fiscal reallocation panel | Low with current data | Separates budget crowd-out from tax-base effects |
| 5 | Political careers and one-vote accountability | Medium/low after collection | Tests the political mechanism |

## Bottom line

The preferred estimand is not a single pollution-investment coefficient or a
single GDP cost. It is the **joint causal response vector** of environmental
effort, compensatory economic policy, environmental performance, and
growth/tax-base performance. The key second-order test is whether that vector
changes with predetermined local economic pressure. This design captures how
governments tried to satisfy both objectives without conditioning on the very
choices and outcomes the mandates caused.

Related project material: `quality_reports/research_ideation_prefecture_so2_cod.md`,
`quality_reports/research_ideation_local_government_environmental_response.md`,
and `quality_reports/prefecture_so2_cod_preflight_20261120.md`.

