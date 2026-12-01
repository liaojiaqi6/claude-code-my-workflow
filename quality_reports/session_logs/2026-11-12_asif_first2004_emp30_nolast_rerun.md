# Session log: ASIF first2004/emp30/no-last rerun

**Date:** 2026-11-12  
**Status:** COMPLETE

## Request

Retain `first observed year <= 2004`, restore employment >=30, remove the
`last observed year >= 2007` requirement, and rerun the ASIF I1 analysis.

## Completed work

- Built and independently reconstructed a new versioned panel.
- Verified 889,731 firm-years / 132,894 firms.
- Reran and independently verified the full 90-model schedule.
- Reran the six COD-ladder output/sales event studies.
- Created a report comparing strict, emp30/no-last, and emp8/no-last samples.
- Visually inspected all four primary figures.
- Verified all 181 sealed artifacts byte for byte.

## Headline diagnostics

| Outcome/specification | Raw pretrend p | Holm p |
|---|---:|---:|
| Output, full six-term | 0.274 | 0.597 |
| Output, restricted four-term | 0.185 | 0.370 |
| Sales, full six-term | 0.199 | 0.597 |
| Sales, restricted four-term | 0.107 | 0.320 |
| COD ladders, six tests | 0.083–0.245 | 0.497 |

All ten production headline tests pass at 5% both before and after Holm
adjustment. Other outcomes still show substantial pretrend failures.

## Notes

- The data-analysis skill referenced `.Codex/rules/r-code-conventions.md`, but
  that file is absent. Verified conventions from scripts 111–116 were retained.
- No prior release was overwritten. CESD, CARD, EXIT, and October ASIF were not
  rerun or modified.
