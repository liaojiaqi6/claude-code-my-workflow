# Plan: October versus strict-ASIF summary statistics

**Date:** 2026-11-12  
**Scope:** Read-only descriptive comparison; no regression or source-data edit.

## Samples

- October: exact saved `output/stable_firm_benchmarks/stayer_sample.rds`
  (839,292 rows, 120,218 firms).
- Current: verified strict panel
  `Data/derived/i1_latest_asif_20261110/strict_2004_output/asif_strict_2004_panel.rds`
  (821,206 rows, 118,616 firms).

## Comparison

1. Verify input hashes and declared sample counts.
2. Harmonize comparable saved variables: log employment, log real output, log
   real sales, real operating profit, real generated value added, and city SO2
   and COD targets expressed per 10 percentage points.
3. Report finite N, mean, standard deviation, quartiles, mean difference and
   pooled-SD standardized difference.
4. Compare year composition and I1 S/C/B/N observation and firm shares.
5. Save CSV/RDS tables and a sealed manifest under a versioned output folder.
6. Run the required independent R review before execution and verify output
   hashes after execution.

## Interpretation

This is a comparison of two repeated-cross-section panel distributions, not a
matched-firm change analysis. Old and current firm IDs are not directly
comparable, and profit/value-added winsorization timing differs across releases.

## Completion

Completed and independently reviewed on 2026-11-12. All three inputs were
authenticated against frozen MD5 values. The verified release contains five
CSV/RDS table pairs, two PNG/PDF figure pairs, an RDS bundle, HTML report and
manifest (17 files total). Every standardized mean difference across the seven
comparable measures is below 0.02 in absolute value. The current sample has a
slightly larger post-policy share (51.43% versus 49.84%) but almost identical I1
group composition.
