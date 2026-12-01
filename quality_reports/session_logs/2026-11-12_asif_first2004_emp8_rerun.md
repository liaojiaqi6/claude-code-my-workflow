# Session Log: 2026-11-12 -- ASIF First≤2004 / Employment≥8 Rerun

**Status:** COMPLETED

## Objective

Retain firms first observed by 2004, remove the last-observed-year ≥2007
restriction, retain firm-years with employment ≥8 rather than ≥30, and rerun
the current ASIF I1 regression schedule without overwriting accepted releases.

## Changes Made

| File | Change | Reason | Quality Score |
|------|--------|--------|---:|
| `scripts/R/111_i1_asif_first2004_emp8_gate.R` | New versioned panel and diagnostics | Implement approved sample rules | 96/100 |
| `scripts/R/112_i1_asif_first2004_emp8_verify.R` | Independent reconstruction and containment audit | Fail closed before regression | 96/100 |
| `scripts/R/113_i1_asif_first2004_emp8_estimate.R` | Full 90-model I1 rerun | Re-estimate production/investment outcomes | 96/100 |
| `scripts/R/114_i1_asif_first2004_emp8_verify_results.R` | Full model/table/sample verifier | Authenticate estimates and contracts | 96/100 |
| `scripts/R/115_i1_asif_first2004_emp8_cod_events.R` | Six COD ladder event studies | Re-estimate primary production/sales ladders | 95/100 |
| `scripts/R/116_i1_asif_first2004_emp8_report.R` | Comparison report and four figures | Present revised versus accepted strict results | 95/100 |

## Design Decisions

| Decision | Alternatives Considered | Rationale |
|----------|------------------------|-----------|
| Keep `first year <=2004` only | Retain last-year ≥2007 | Avoid conditioning the main sample on post-policy survival |
| Retain employment ≥8 | Employment ≥30 | Implement approved lower size threshold |
| Keep ≥4 observations/no gaps | Remove continuity screen | User changed only span and employment rules |
| Preserve pre-only firms | Require at least one post observation | Follow the approved no-last-year design and report support explicitly |
| Recompute outcomes on final sample | Reuse old winsor bounds | Preserve the accepted cleaning workflow; report that bounds change |

## Incremental Work Log

- Revised gate and independent verifier approved and executed.
- Gate published 1,028,741 firm-years / 155,565 firms.
- Full 90-model schedule completed and independently verified.
- Six COD ladder event studies completed and sealed.
- Comparative HTML report and four PNG/PDF figure stems rendered.
- Final byte-level verification passed for all 181 published artifacts.

## Learnings & Corrections

- [LEARN:survivor-sample] Last-year ≥2007 selects post-policy survivors and is not neutral for the main production estimand.
- [LEARN:adjusted-pretrends] Distinguish raw and Holm conclusions and count the exact ten production headline tests.
- [LEARN:sample-outcome-joint-change] Re-estimated winsor bounds mean the comparison is not membership-only.

## Verification Results

| Check | Result | Status |
|-------|--------|--------|
| Revised sample | 1,028,741 rows / 155,565 firms | PASS |
| Timing support | 145,203 pre/post; 10,362 pre-only firms | PASS |
| Old strict containment | 821,206 exact record/firm/year matches | PASS |
| Core models | 90 models / 754 coefficients / 234 tests | PASS |
| COD event models | 6 models / 48 coefficients / 18 tests | PASS |
| Raw output/sales Six pretrends | p=.094 / p=.112 | PASS |
| Holm production headline tests | 0 of 10 reject at 5% | PASS |
| Visual QA | Four primary figures legible and unclipped | PASS |
| Artifact hashes | 26 gate +103 core +18 COD +34 report | PASS |

## Open Questions / Blockers

- [ ] Decide whether the revised sample becomes the preferred main estimand or remains alongside the continuing-firm strict robustness sample.

## Next Steps

- [ ] Interpret the two Holm-surviving static SO2×S coefficients only alongside their event-study paths and estimand choice.
- [ ] If desired, add an estimand that requires pre-policy presence but at least one observed post-policy outcome without requiring survival through 2007.

