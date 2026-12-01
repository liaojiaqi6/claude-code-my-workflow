# R Code Review: final_gy_i1_asif_intensity_comparison.R

**Date:** 2026-11-26  
**Reviewer:** r-reviewer agent  
**Decision:** Approved, 95/100. No material correction needed.

## Summary

- **Total issues:** 3
- **Critical:** 0
- **High:** 0
- **Medium:** 1
- **Low:** 2

## Independent verification

- Rejoined both complete estimation samples to the prepared ASIF release by original
  record ID, verified both SHA-256 row hashes, and confirmed the exact deletion of
  28,885 records in division 44 (989,664 to 960,779). Both samples have 305 cities.
  All log output is finite. Verified the reference includes the same 37 divisions
  in the two panels with fixed group assignments.
- Confirmed the group-by-year terms are the archived joint quartile specification
  and its published restriction. The reproduction tables show a maximum absolute
  coefficient discrepancy of 1.82e-14 and city covariance discrepancy of 8.47e-14
  against the archived firm-level results. Raw/log replication checks pass.
- Reconstructed every contrast matrix independently from the physical 2005
  intensities and quartile indicators. All 256 contrast cells, their transformed
  percentages, and covariance and standard errors match to numerical precision.
  Recomputed all 96 F tests by a direct covariance solve (maximum absolute p-value
  difference 1.81e-14). Each common omnibus uses 8 restrictions (4 by pollutant).
  The 16- and 24-restriction native tests evaluate different hypotheses from that
  common projection. Denominator degrees of freedom are 304. Holm-adjusted
  pollutant p-values agree in both families.
- Rehashed the final manifest, all listed files, and the linked code and upstream
  manifests. Independently verified all three embedded PNGs and five embedded CSVs
  against their file bytes. The main figure has shared scales across the two
  coverage panels within each pollutant, distinct series markers, a policy marker,
  and legible year labels. The report uses appropriate pointwise wording, and
  distinguishes weak evidence of pretrends from proof of the identifying assumption.
- In the main comparison, the common 8-lead p-values (raw, log, quartile) are
  .710, .688, .926 with division 44 and .530, .461, .834 without. The native raw
  main-four p-value shifts from .015 to .720 when division 44 is dropped. In the
  equal-count six-term comparison, native p-values change from .000387, .0574,
  .211 to .198, .414, .438. These results support sensitivity of the native raw
  pretrend diagnostics to electricity and heat, with the common plotted SO2 and
  COD contrasts showing no joint rejection in any main specification. Post-policy
  SO2 remains negative after dropping division 44; the later COD decline is
  strongest in quartile-six and remains visible in raw-six, but not in log-six.

## Issues

### Issue 1: Strengthen the run's end-of-job input guarantee

- **File:** `scripts/R/final_gy_i1_asif_intensity_comparison.R:501`
- **Category:** Reproducibility
- **Severity:** Medium (hardening, not a result defect)
- **Current:** The source manifests and their listed files are authenticated on
  load, but the final read-back only rehashes the source manifest files. A data
  artifact changed concurrently after authentication might not be detected.
- **Proposed fix:** Just before publishing a future release, also run
  `invisible(lapply(sources, read_continuous_stage))` (and repeat the archived
  gate-file verification if mutable inputs share the workspace). Current release
  hashes were stable in the independent read-back.

### Issue 2: Add numbered sections and consolidate progress

- **File:** `scripts/R/final_gy_i1_asif_intensity_comparison.R:1`, `:113`, `:260`
- **Category:** Structure / Console
- **Severity:** Low
- **Current:** Purpose is implicit in the title, sections are unnumbered, and the
  fit loop logs one line per model.
- **Proposed fix:** Add numbered setup, authenticated inputs, estimation,
  reporting, and execution headers. Emit one verified-fit total per sample rather
  than `message("Verified ", id, ...)` inside the model loop.

### Issue 3: Distinguish web and projection sizing

- **File:** `scripts/R/final_gy_i1_asif_intensity_comparison.R:302`
- **Category:** Figures
- **Severity:** Low
- **Current:** The web chart uses `theme_minimal(base_size = 11)`; the same base
  size is used for the PDF export.
- **Proposed fix:** Keep the web setting. If used in Beamer, export a dedicated
  variant with a 14-point base and test labels at the target slide dimensions.

## Checklist Summary

| Category | Pass | Issues |
|---|---:|---:|
| Structure and header | Yes, polish | 1 |
| Console | Yes, polish | 1 |
| Reproducibility | Yes, hardening | 1 |
| Functions | Yes | 0 |
| Domain correctness | Yes | 0 |
| Figures | Yes, web; projection follow-up | 1 |
| RDS pattern | Yes | 0 |
| Comments | Yes | 0 |
| Errors and edge cases | Yes | 0 |
| Professional polish | Yes | 0 |

Issue 2 touches two checklist categories. No refits or source edits were performed
by the reviewer.
