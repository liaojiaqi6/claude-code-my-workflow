# Quality report: ASIF first2004/emp30/no-last rerun

**Date:** 2026-11-12  
**Status:** COMPLETE

| File | Type | Score |
|---|---|---:|
| `scripts/R/117_i1_asif_first2004_emp30_nolast_gate.R` | Data gate | 96/100 |
| `scripts/R/118_i1_asif_first2004_emp30_nolast_verify.R` | Independent gate verifier | 96/100 |
| `scripts/R/119_i1_asif_first2004_emp30_nolast_estimate.R` | Core estimation | 96/100 |
| `scripts/R/120_i1_asif_first2004_emp30_nolast_verify_results.R` | Independent results verifier | 96/100 |
| `scripts/R/121_i1_asif_first2004_emp30_nolast_cod_events.R` | COD event estimation | 95/100 |
| `scripts/R/122_i1_asif_first2004_emp30_nolast_report.R` | Comparative report | 95/100 |

## Verification

- [x] Exact requested gate: first observed year <=2004, employment >=30,
  and no last-year restriction.
- [x] All other approved cleaning and outcome rules retained.
- [x] Final sample: 889,731 rows / 132,894 firms / 305 cities / 30 industries.
- [x] Timing: 124,164 pre/post firms and 8,730 pre-only firms.
- [x] Accepted strict sample is an exact subset of the new panel.
- [x] Ninety core models: 754 coefficients, 234 tests, 18 Six/Four contracts.
- [x] Six COD event models: 48 coefficients and 18 tests.
- [x] All ten output/sales headline pretrend tests pass raw and Holm 5% tests.
- [x] Four primary PNGs visually inspected at native resolution; PDFs present.
- [x] Independent R review approved scripts 117–122.
- [x] Byte-level verification: 24 gate + 103 core + 18 COD + 36 report artifacts.
- [x] Quality gate >=80.

## Interpretation boundary

The panel contains 8,730 firms with only pre-policy observations. They do not
identify post-policy production effects directly, although they can affect
fixed-effect residualization and clustered inference. Pooled winsor bounds are
re-estimated for each final sample, so cross-sample differences combine sample
membership and outcome-transformation changes.
