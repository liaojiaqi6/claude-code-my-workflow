# I1 latest-data release quality assessment

Date: 2026-11-10

Overall score: **92/100 — research release ready**

| Category | Score | Evidence |
|---|---:|---|
| Provenance and data integrity | 20/20 | Accepted ASIF/CARD binding, hashes, exact counts, current IDs, duplicate rule and raw-source immutability verified. |
| Variable construction and samples | 19/20 | Explicit dictionaries, nonmover rules, 2004 missingness, investment diagnostics, exact exit-status dictionary and sample-flow tables. |
| Econometric implementation | 19/20 | 114 prespecified models; fixed effects, clustering, 10pp scaling, event reference, PPML and six/four sample equality all asserted. |
| Inference and interpretation | 18/20 | Raw and Holm p-values, multi-level pretrend tests and cautious causal language; many outcomes genuinely fail diagnostics. |
| Reproducibility and verification | 10/10 | Atomic caches/publication, runtime-aware signatures, exact artifacts/samples, independent readback and rollback guards. |
| Presentation and accessibility | 6/10 | Verified HTML, five CSVs and three legible figures; local browser rendering was blocked by file-URL policy, so full page-level browser QA was unavailable. |

## Gate decision

The release exceeds the project 80-point commit threshold and 90-point research
release target. Empirical limitations are substantive findings rather than
pipeline defects: preferred-ASIF significance is not robust to familywise
adjustment, several ASIF and most CESD outcomes reject pretrends, and the cleanest
registry-exit designs are imprecise.
