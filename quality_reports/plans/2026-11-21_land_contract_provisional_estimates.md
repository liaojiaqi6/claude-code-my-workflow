# Plan: provisional land-contract estimates, 2007--2010

**Date:** 2026-11-21

## Objective

Estimate how completed land-supply contracts evolved within 2007--2010 across
prefectures assigned different SO2 and COD reduction targets, and whether those
associations differed with pre-assignment industrial dependence.

These estimates are descriptive associations. They do not identify the effect of
the 11th Five-Year Plan because the source lacks stable pre-2006 coverage and does
not contain the universe of listing announcements.

## Frozen sample

- Contract years 2007--2010.
- Exact four-digit matches to the validated target panel.
- Require finite joint SO2/COD target doses, province, and pre-assignment controls.
- Primary common sample: cities with all four land years and valid 2001--2004
  industrial-dependence and GDP-per-capita measures.
- No price, unit-price, or revenue outcomes.
- Report boundary-flag exclusion as a sensitivity.

## Outcomes

1. Completed contract count.
2. Recorded total contract area in undocumented source units.
3. Industrial share of recorded contract area.
4. Residential plus commercial share of recorded contract area.
5. Tender/auction/listing share of recorded contract area.
6. Negotiated-transfer share of recorded contract area.
7. Administrative-allocation share of recorded contract area.
8. Fourth-quarter share of completed contracts.

## Primary specifications

### Within-plan evolution

Use 2007 as the reference year:

```text
Y_ct = city_FE_c + province-by-year_FE_pt
       + sum_(t=2008)^2010 beta_S,t (SO2Dose_c × year_t)
       + sum_(t=2008)^2010 beta_C,t (CODDose_c × year_t)
       + pre_GDPpc_c × year_FE_t
       + pre_industrial_dependence_c × year_FE_t + error_ct.
```

Use PPML for contract counts and recorded area; use OLS for shares. Cluster by
city, with province-clustered inference as a sensitivity. Coefficients measure
relative evolution from 2007, not the total policy effect.

### Economic-pressure heterogeneity

Primary pressure is the standardized mean secondary-sector GDP share in 2001--2004.
Add year interactions with `SO2Dose × pressure` and `CODDose × pressure`. A
pre-assignment industrial-VAT/GDP measure is an exploratory alternative moderator.

### Cumulative 2007--2010 association

Collapse to one row per city and regress cumulative scale or period composition on
joint SO2/COD doses, province fixed effects, pre-assignment GDP per capita, and
industrial dependence. Use PPML for scale and OLS for shares. Province-clustered
inference is primary; heteroskedasticity-robust inference is a sensitivity.

## Multiplicity and interpretation

- Treat the eight primary outcome-by-target associations as one family within each
  design and report Holm-adjusted p-values.
- Treat pressure heterogeneity as a separate exploratory family and adjust across
  all outcome-by-target tests within each moderator.
- Do not describe coefficients as regulation effects, land-listing effects, or land
  revenue effects.
- Explicitly retain the source-selection, geography, category, and unit warnings in
  every standalone table and HTML report.

## Outputs

- Script: `scripts/R/prefecture_land_contract_estimate.R`
- Verification: `scripts/R/prefecture_land_contract_estimate_verify.R`
- Results: `output/prefecture_land_listing/estimates_2007_2010/`
- HTML: `quality_reports/prefecture_land_contract_estimates_2007_2010.html`

## Quality gates

1. Exact common-sample and aggregation reconciliation.
2. No price/revenue variables enter any model.
3. Model and input provenance recorded with SHA-256 hashes.
4. All focal coefficients and models serialized as RDS.
5. Independent R review; resolve every Critical and High issue.
6. Render the HTML and verify required tables/figures are embedded.
