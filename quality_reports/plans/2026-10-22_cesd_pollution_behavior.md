# CESD pollution behavior: initial analysis plan

Date: 2026-10-22. User request: use CESD to study pollution behavior, focusing on COD and SO2.

## Scope and fixed choices

- Inspect `Data/CESD0110_raw.dta` without changing it or the existing ASIF analysis.
- Document variable labels/units, annual coverage, duplicates, missing/negative/zero values, extreme values, and pollution accounting identities before estimating anything.
- Start with CESD's own firm identifier, not an unverified ASIF linkage. Audit 2001–2010 coverage; use 2001–2009 for comparability with current regressions.
- Preserve current I1/I3 industry classifications from 2005 `pollution.dta`; do not reconstruct them from CESD outcomes in this pass.
- Drop whole observed firm histories that change two-digit industry or harmonized prefecture within 2001–2009, following the user's initial stayer choice. Audit unresolved identity/geography; do not reopen the deferred historical-boundary project.
- Link both existing city targets only through verified, deterministic project geography mappings. No fuzzy matching, arbitrary target trimming, zero flooring, or outcome winsorization.
- If data and support permit, estimate the unrestricted six target-by-group-by-Post terms with city-year, industry-year and city-industry fixed effects; city-clustered inference, 2006 policy start, targets /10, N reference.
- Core outcomes: COD and SO2 discharged emissions (levels including zero), positive-emission log outcomes, output-normalized intensity with positive output, removal fraction where accounting supports it, and relevant treatment technology indicators. Label conditional-positive/intensity samples and current-price denominator limits.
- Use PPML for core nonnegative discharge levels if feasible (zeros retained); use transparent transformations for other descriptive/model results, not a search over significance. Event-study pretrend diagnostics for the primary emission outcomes where feasible.
- Describe all findings as exploratory conditional associations unless identification diagnostics support stronger interpretation. CESD reporting-panel coverage is not population coverage; stayer and positive-emission selection matter.

## Steps

1. Read metadata and inspect panel/measurement quality; save an auditable variable dictionary and sample flow.
2. Implement a dedicated R pipeline with cached panel, summary objects, diagnostic figures and HTML report in `output/cesd_pollution_behavior/`.
3. Estimate the prespecified models only after documenting data validity and estimable support; record exclusions and any necessary deviations here.
4. Validate transformations, linkage uniqueness, row counts, six-term rank, inference, and report links; independent R-code review required by the data-analysis skill.
5. Hand off the main pollution-behavior results and limitations; leave raw data and previous results untouched.

## Status

Completed: metadata/panel audit, sample construction, 24 static fits and four primary emission event studies; HTML/TeX tables and six PNG/PDF figures generated and visually checked. All 204 saved-result guards pass. Bounded independent code review: 92/100, no remaining Critical/High/Medium implementation findings; this is not a causal-validity score. Review: `quality_reports/23_cesd_pollution_behavior_r_review.md`.

## Decisions made after measurement audit (before estimating the selected outcomes)

- No duplicate CESD firm-year keys or missing IDs. Retained sample: 318,926 observations, 48,048 firms, 305 cities. Require at least one pre-policy and one post-policy observation; the descriptive balanced subset has 11,963 firms observed in all nine years.
- Full raw sample includes nonmanufacturing sectors and expands in 2007. Keep manufacturing industries covered by the existing classification, not the whole raw sample.
- Desulfurization-facility counts/capacity are missing after 2003 and cannot support policy effects. Audit but exclude them. Include general exhaust-treatment presence with an explicit warning that it is not SO2-specific.
- COD removal by new facilities is missing in 2009; audit but omit from main models.
- Selected 12 outcomes per I1/I3: PPML discharged COD/SO2 and generated COD/SO2; OLS positive-emission logs, positive log emissions/output, removal shares, wastewater facility presence and general exhaust facility presence.
- Actual PPML fixed-effect exclusions are recorded. Four primary dynamic PPML fits use identical rows to their corresponding static fits. All fitted slope designs have full rank.
- Joint pretrend tests use all 24 leads (2001–2004, 2005 omitted), with city-clustered Wald F reference (24,304). Holm families: four primary pretrend tests, 24 primary static emission coefficients, and 120 secondary coefficients. These are exploratory diagnostics, not a registered confirmatory design.
- Raw signed targets, industry definitions and outcome tails were not modified in response to results.

## Main results

- Balanced-subset reported COD emissions fall 25.2584%, SO2 11.5784% from 2005 to 2009. Generation rises 3.5521% and 10.3825%; aggregate removal shares rise from 77.6356% to 83.8579% (COD), and 58.8731% to 67.0554% (SO2). Accounting identities do not establish independently measured generation or causal mechanisms.
- Only one of 24 primary coefficients has raw p<0.05 (I1 SO2 target x B on COD emissions); none survives Holm adjustment. Non-significance is not equivalence to zero.
- Primary pretrend raw p-values: I1 COD .0235258; I1 SO2 7.5762e-8; I3 COD .111425; I3 SO2 1.0196e-6. Three of four reject even after Holm adjustment.
- Arithmetic intensity means are outlier-sensitive; positive-output samples differ over time. Report medians, observation counts and positive-log specifications explicitly.
- Industry provenance caveat: 391 retained early observations have conflicting legacy sector text labels despite internally consistent numeric code prefixes. Disclosed without speculative reclassification; classifications remain conditional on supplied numeric codes.
