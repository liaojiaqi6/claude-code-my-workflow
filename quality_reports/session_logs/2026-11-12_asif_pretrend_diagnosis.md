# Session log: ASIF pretrend diagnosis

**Date:** 2026-11-12

## Question

Assess whether the October ASIF event study had better pretrends than the
current strict restricted model, especially for log real output, and identify
defensible ways to improve identification.

## Work completed

- Authenticated and loaded October/current full-six and restricted-four saved
  log-output event models.
- Recomputed joint Wald tests from stored city-cluster covariance matrices for
  all leads, 2001–03, 2004 alone, SO2, COD, each path, and each lead year.
- Exported 80 pre-policy coefficient records and a direct descriptive October
  versus current restricted-COD comparison.
- No regression was refit and no accepted release was modified.

## Main findings

- October raw pretrend tests also reject: full-six p=.0185 and restricted-four
  p=.0274. Its apparent advantage is larger but still rejecting raw p-values
  and, for the restricted model, a Holm-adjusted p above .05.
- Current strict raw p-values are .0023 (full six) and .0111 (restricted four).
- SO2 is not the problem in the current restricted model (p=.992). COD strongly
  rejects (p=.00060), especially COD*C (p=.00127); COD*B also rejects (p=.0234).
- Joint year tests reject in 2002 (p=.0419) and 2004 (p=.0363).
- Log sales shows the same current COD-path pattern, so the issue cannot be
  attributed only to the reconstructed 2004 output variable.

## Verification

- Independent R review: APPROVE.
- Four headline p-values reproduced within 1e-12.
- Final manifest: complete; 11/11 artifact hashes reproduced.
- Final inventory: 12 files including manifest.
- Figure visually inspected and readable.
