# Quality Report: COD Ladder Event Studies and Sample Bridge -- 2026-11-12

## Summary

Completed the pre-specified ASIF COD ladder event studies and the five-stage
sample-construction bridge for log real output and log real sales. All source
and result artifacts are authenticated, exact regression samples are retained,
and the final HTML/figures were rendered and visually inspected.

## Files Modified

| File | Type | Quality Score |
|------|------|---:|
| `scripts/R/108_asif_cod_ladder_event_estimate.R` | R estimation | 95/100 |
| `scripts/R/109_asif_cod_sample_construction_bridge.R` | R estimation/audit | 96/100 |
| `scripts/R/110_asif_cod_ladder_bridge_report.R` | R reporting | 94/100 |
| `output/i1_latest_20261110/asif_cod_ladder_events_20261112/` | Versioned release | 96/100 |

## Verification

- [x] Six strict-sample ladder event regressions completed and read back.
- [x] Forty nested bridge models completed and read back.
- [x] All 40 model payloads passed hashes/counts/uniqueness checks.
- [x] All 32 candidate and post-singleton between-stage transitions are nested.
- [x] Exact strict endpoint membership reproduces 821,206 record IDs.
- [x] Endpoint sample discontinuities of 827/709/607 rows are guarded and labeled.
- [x] Holm families, Wald degrees of freedom, coefficient keys and test keys pass.
- [x] HTML report, two PNG figures and two PDF figures rendered successfully.
- [x] Both primary figures were visually inspected with no clipping or overlap.
- [x] Independent R review approved scripts 108, 109 and 110.
- [x] Quality gates >= 80.

## Status

COMPLETE

## Notes

The results diagnose sample construction; they do not authorize selecting a
looser analysis sample because it yields a larger pretrend p-value. The sealed
strict endpoint is explicitly not a same-row transformation-only comparison.

