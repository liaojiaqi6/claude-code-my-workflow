# Quality Report: ASIF First≤2004 / Employment≥8 Rerun -- 2026-11-12

## Summary

Completed the approved ASIF I1 rerun after removing the last-year ≥2007
requirement and replacing employment ≥30 with employment ≥8. All earlier
releases remain preserved. The new gate, 90-model core release, six COD event
models, figures, tables, and HTML report are authenticated and independently
reviewed.

## Files Modified

| File | Type | Quality Score |
|------|------|---:|
| `scripts/R/111_i1_asif_first2004_emp8_gate.R` | R data gate | 96/100 |
| `scripts/R/112_i1_asif_first2004_emp8_verify.R` | Independent gate verifier | 96/100 |
| `scripts/R/113_i1_asif_first2004_emp8_estimate.R` | R estimation | 96/100 |
| `scripts/R/114_i1_asif_first2004_emp8_verify_results.R` | Independent results verifier | 96/100 |
| `scripts/R/115_i1_asif_first2004_emp8_cod_events.R` | COD event estimation | 95/100 |
| `scripts/R/116_i1_asif_first2004_emp8_report.R` | HTML/figure report | 95/100 |

## Verification

- [x] Revised gate reconstructs exactly: 1,028,741 rows / 155,565 firms.
- [x] All 821,206 old strict records match revised `record_id`, `firm_id`, and `year`.
- [x] Employment, timing, last-year, winsorization and outcome-support diagnostics pass.
- [x] Ninety core models: 754 coefficients, 234 tests, 18 Six/Four row contracts.
- [x] Six COD event models: 48 coefficients and 18 lead tests.
- [x] Gate: 26 artifacts pass hashes and code verification.
- [x] Core results: 103 artifacts pass hashes and code verification.
- [x] COD events: 18 artifacts pass hashes and code verification.
- [x] Report: 34 artifacts pass hashes and code verification.
- [x] Four PNG figures and corresponding PDFs rendered; all PNGs visually inspected.
- [x] Independent R review approved scripts 111–116.
- [x] Quality gates >=80.

## Status

COMPLETE

## Notes

The revised panel contains 10,362 pre-only firms. They provide no post-policy
outcome observations but can affect fixed-effect residualization and clustered
inference. Strict-versus-revised comparisons also include re-estimated pooled
winsor bounds, so they are not pure membership contrasts.

