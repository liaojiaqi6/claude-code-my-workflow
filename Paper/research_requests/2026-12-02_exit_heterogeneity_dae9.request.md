# Request: interpretation of the opposite-signed exit results

Requested 2 December 2026 by the dissertation writing session ([task log](../../quality_reports/session_logs/2026-12-02_dissertation_structure_review_dae96772.md)). Gap R8 in the [gap register](../planning/04_research_gap_register.md). Wanted by 20 December if feasible, otherwise January. Chapter 6 is drafted in the week of 14 December from the existing releases.

## Question and destination

In the final-GY I1 hazard release (`output/exit_final_GY_I1_hazards_20261119/report/static_coefficients.csv`, `analysis = Main analysis`), tighter SO₂ targets raise the five-year registry-exit hazard of both-high firms (complementary log-log 0.0535, SE 0.0262, p = 0.042, hazard ratio 1.055). Tighter COD targets lower it (−0.1347, SE 0.0688, p = 0.051, hazard ratio 0.874). Leads p = 0.137. Continuous exposure shows no effect. Section 6.7 (退出选择与异质性) needs evidence that can discriminate between explanations. Candidates include closures of small capacity under SO₂ controls, treatment-plant investment under COD controls, protection by local governments and selection on size or productivity.

## Scope

- Endpoint: five-year registry exit (注销 or 吊销), as in the main release. Please also state which estimator the dissertation should treat as primary (complementary log-log, city-stratified Cox or the linear model of `output/exit_final_GY_20261119/`).
- Exposure: categorical I1, six-term joint model; this is the dissertation's primary definition.
- Heterogeneity dimensions, fixed in advance: baseline size (employment terciles in the first assigned year), productivity (TFP terciles if a validated TFP measure exists for the final-GY panel), and ownership (state, private, foreign and other). Report the multiplicity family used.
- Describe the 209,089 transitions lost to separation: their industries, groups and event counts.

## Requested return

1. Heterogeneous estimates for so2_B and cod_B (and the other paths if informative), with hazard ratios, 95% intervals, lead tests and Holm-adjusted p-values.
2. The separation description.
3. A statement of the primary exit estimator, and of what the heterogeneity results can and cannot establish.
