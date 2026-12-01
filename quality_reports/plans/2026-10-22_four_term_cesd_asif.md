# Four-term restricted comparison: CESD and ASIF

## Request and fixed interpretation

Estimate SO2 x S, SO2 x B, COD x C and COD x B, all interacted with Post,
on all four industry groups S/C/B/N. Impose SO2 x C = COD x S = 0; do not
exclude B or pool the exclusive and both-polluted slopes. This is an explicitly
restricted comparison, not a new preferred identification specification.

## Frozen inputs and estimators

- CESD: latest script-26 pollutant-specific zeros-as-missing base and actual
  six-term samples; both I1/I3, all 12 outcomes, original PPML/OLS choices.
- ASIF: script-19 observed-stayer panel, script-20 full-six static fits and
  script-21 event fits; both I1/I3 and all five economic outcomes, OLS.
- Preserve signed continuous targets /10, 2006 policy, 2005 event reference,
  city-year/industry-year/city-industry FE and city clustering/SSC.
- No new trimming, missing-value rule, firm-support filter, industry definition,
  fixed effect or trend. Four- and six-term actual rows must match within each
  dataset/outcome/definition; the two datasets are not a common-firm sample.
- ASIF value added retains its shorter 2001–2007 horizon; other outcomes 2001–2009.

## Execution and saved comparisons

1. Inspect manifests, save this plan, verify old input hashes and exact row contracts.
2. New script-27 driver/engine with separate dataset outputs and safe parallel
   model-only runs. Estimate 34 static four-term fits (24 CESD, ten ASIF).
3. Estimate 14 restricted event studies (four CESD emission outcomes/definitions,
   ten ASIF economic outcomes/definitions), retaining the original event samples.
   These impose zero cross paths in every non-reference year, a stronger restriction
   than zero average static cross effects.
4. Reuse six-term fits read-only. Report retained-coefficient changes without
   treating them as bias estimates. From the unrestricted covariance, test the
   two static cross coefficients jointly and all omitted dynamic coefficients jointly.
5. Compare four-term joint 16-lead tests to unrestricted 24-lead tests and to
   the same retained 16 leads within the unrestricted fit. Different hypotheses
   and imposed restrictions mean p-values are not model-selection scores.
6. Holm families declared in advance: four-term static CESD primary emission slopes
   16, CESD secondary slopes 80, ASIF slopes 40. Static restrictions: CESD24/ASIF10;
   dynamic restrictions and each pretrend-test version: CESD4/ASIF10. Keep raw p-values.
7. Save model records, exact rows, covariances, coefficients, audit tables and source/
   code hashes. Separate output/four_term_comparison/; preserve old files and raw data.
8. Generate existing-workflow HTML/TeX tables and PNG/PDF/RDS figures, independent
   R reviewer, numeric/membership/provenance guards and visual inspection. No Canvas
   replacement for this ongoing R analysis and its established report artifacts.

## Interpretation limits

Treat restrictions as imposed even if a Wald test does not reject; ASIF previously
showed cross-group responses and poor pretrends. CESD zero-as-missing selection and
SO2 pretrend failures persist as concerns. N means neither-high, not unregulated.
No automatic model selection or inference of causal effects from significance.

## Completion — 2026-10-22

All eight execution steps completed. Both final dataset engines and report generation
exited 0. All 48 new fits match the actual six-term estimation rows exactly; all 644
final verification checks passed. No model warnings. The nine generated figures were
visually inspected; 17 HTML/TeX table pairs and the overview are saved under
`output/four_term_comparison/`. Independent bounded static review: 96/100, zero open
findings. Runtime checks were performed by the parent, separately from that review.

Reviewer-requested provenance conflict checks, numerical-warning gates, successful-run
manifests and report-source linkage were implemented and verified before delivery.
PPML standardized coefficients were suppressed (percent mean differentials retained);
OLS standardization remains coefficient/outcome SD. No statistical specification,
sample or benchmark was changed during these verification refinements.

The four-term model remains an imposed comparison. CESD's primary emission slopes
are insignificant; SO2 pretrends still reject. ASIF has one Holm-significant profit
slope, but substantial pretrend and dynamic cross-zero restriction concerns remain.
See the session log and overview for complete estimates, families and interpretation.
