# First regressions on an observed-stayer sample

## User decisions

- Defer the wider historical county/prefecture split-and-merge audit; preserve
  the verified former-Liuzhou correction and do not reopen that audit now.
- Accept the researcher's confirmation that target records were collected from
  official websites and information-disclosure requests. This is author-confirmed
  provenance, not a new independent source authentication.
- Exclude firms that change industry or location for this initial pass; later
  retain firms and freeze assignment at a pre-policy value.

## Implementation choices fixed before estimation

- Use the corrected `Data/analysis_sample.rds`, without overwriting it.
- Define an observed switch as more than one two-digit industry (`cic2`) or
  harmonized prefecture (`city`) over 2001–2009 in the complete available analysis
  panel, before target/outcome exclusions. Drop the whole history of such firms.
  Within-city moves and moves outside observed panel coverage are not measured.
- Require both finite targets, a known manufacturing industry, and province/city
  consistency. Preserve signed raw targets; no trim, floor, winsorization or bins.
- Keep the observed unbalanced panel; do not add a balanced-panel/incumbent filter.
  Upstream `clean_ASIF.do` already requires first observed year <= 2004, last
  observed year >= 2007, and later at least four observations without within-span gaps. Preserve and disclose
  that inherited survivor selection; this is not an unrestricted entry/exit sample.
- Use existing I1 (2005 intensity top quartile) and I3 (2005 emissions top quartile)
  as parallel definitions, not alternatives selected for significant results.
- For each definition and outcome, estimate broad SO2 exposure alone, broad COD
  exposure alone, and both exposure interactions together. Broad exposure includes
  the both-high group. This joint model is a two-term benchmark, NOT the full
  six-term joint model with neither-high as the sole reference.
- Fixed effects: city-year, industry-year, city-industry. City-clustered inference.
  Target coefficients are scaled to a 10-unit change on the stored target scale.
- Outcomes: log employment, log output, log sales, real profit, real value added.
  Hold the outcome-specific sample identical across the three models and both
  industry definitions. Report differences in samples across outcomes explicitly.
- Label these harmonized city-target benchmarks/adaptations, not faithful
  literature replications or established clean causal effects. No event-study
  assessment or six-term/restricted-group model is claimed in this pass.

## Work sequence

1. Build a separate stayer regression sample and report firm/row attrition,
   including industry-only, city-only and joint switchers and observed-year coverage.
2. Estimate the predeclared 30 models (2 definitions x 5 outcomes x 3 specifications),
   verify sample equality, estimator/inference settings, dropped terms and finite
   inputs, and preserve fitted objects and actual estimation-sample membership.
3. Export accessible tables/report and coefficient comparison figure with intervals.
4. Obtain independent R review, address material findings, verify artifacts, and
   record user decisions in project memory and current documentation.

## Interpretation limits

Full-window stayer selection can condition on post-treatment behavior; these are
initial results for observed non-switchers, not total effects including reallocation.
Inherited survivor selection remains; firm FE and pre-policy assignment are separate next-stage
choices. A changed coefficient after joint inclusion is not proof of omitted-variable
bias. No specification will be selected on significance or a pretrend p-value.

## Execution record

The observed-stayer sample, all 30 benchmark models, exact common-sample checks,
10 paired-format regression tables and the comparison figure are complete. Both
source-file hashes are unchanged. Value added is absent in 2008-2009, so its
models cover 2001-2007 rather than 2001-2009; that limitation is now explicit in
the report and table notes. Counts, estimates and verification details are in
`quality_reports/session_logs/2026-10-21_stable_firm_first_regressions.md`.
Independent review is complete at 96/100 with no unresolved Critical, High or
Medium findings; two nonblocking presentation/convention suggestions are documented
in `quality_reports/19_stable_firm_benchmarks_r_review.md`. All four work steps are
complete for this initial benchmark scope.
