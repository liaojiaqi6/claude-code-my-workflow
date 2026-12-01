# Session log: October versus current strict-ASIF summary statistics

**Date:** 2026-11-12  
**Scope:** Descriptive comparison only; no regression.

The exact saved October sample (839,292 rows, 120,218 firms) was compared with
the verified current strict panel (821,206 rows, 118,616 firms). Inputs were
authenticated by frozen MD5 and the current panel was linked independently to
its gate manifest.

Comparable measures were log employment, log real output, log real sales, real
operating profit, real generated value added, and SO2/COD targets expressed per
10 percentage points. All absolute standardized mean differences are below
0.02. I1 S/C/B/N row shares differ by at most 0.17 percentage points. The main
composition change is temporal: the current panel has 48.57% pre-policy rows,
versus 50.16% in October.

Profit and value-added differences combine sample-composition changes with a
change in winsorization timing and are descriptive. Direct matched-firm changes
were not computed because the releases use different identity systems.

Deliverables:

- `scripts/R/105_compare_october_strict_asif_summary.R`
- `output/i1_latest_20261110/asif_strict_2004_output/october_sample_comparison/report/results.html`
- `quality_reports/october_strict_asif_summary_r_review.md`
