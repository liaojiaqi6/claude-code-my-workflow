# Session log: strict ASIF rerun with completed 2004 output

**Date:** 2026-11-12  
**Scope:** ASIF production and investment, I1 only

## Completed work

- Constructed 2004 gross output as `主营业务产品销售收入千元 - 年初存货千元 + 存货千元`.
- Imposed the approved history, finite-value, employment, accounting,
  depreciation, four-year, no-gap and pooled 0.5/99.5 winsorization rules.
- Published and independently verified a strict panel of 821,206 rows and
  118,616 firms.
- Estimated and verified 90 OLS models: 18 full-six, 18 restricted-four and 54
  static industry-ladder models.
- Published 754 coefficient rows, 234 joint-test rows, 18 exact Six/Four sample
  contracts and 280 retained-path comparisons.
- Rendered a verified offline HTML report with two industry ladders and nine
  combined Six/Four event-study figures in PNG and PDF.

## Scientific result

Only two static estimates remain below 10% after Holm correction, both in the
full six-term model on the `cod_S` cross path: real fixed capital (+0.03139,
Holm p=.0453) and real investment (+0.25114, Holm p=.0720). These are not
interpreted causally because their joint event-study pre-trends reject. The
Holm-adjusted joint all-lead test rejects for eight of nine full-six outcomes
and six of nine restricted-four outcomes; raw investment-rate change is the
only outcome that passes in both specifications.

## Verification and incidents

- Gate and result scripts passed independent R review before estimation.
- The first 90-model execution stopped after estimation at a `data.table`
  scoping error in the sample-contract aggregation. Those caches were archived
  intact; they were not reused or relabeled. A fresh full refit was completed
  under the corrected code hashes.
- The first report render stopped before artifacts at a strict single-symbol
  `data.table` filter. The filter was changed to `dynamic == FALSE`, reviewed,
  and the report was rerun from a clean work path.
- Final results inventory: 104 files, including 90 model payloads.
- Final report inventory: 51 files, including 26 table files and 22 figure
  files. Both inventories and every published artifact hash passed readback.
- Ladder and real-output event-study PNGs were visually inspected; the omitted
  2005 event reference is plotted at zero.

## Deliverables

- Data gate: `Data/derived/i1_latest_asif_20261110/strict_2004_output/`
- Regression release: `output/i1_latest_20261110/asif_strict_2004_output/results/`
- Results report: `output/i1_latest_20261110/asif_strict_2004_output/report/results.html`
- Gate review: `quality_reports/i1_asif_strict_2004_gate_r_review.md`
- Results review: `quality_reports/i1_asif_strict_2004_results_r_review.md`
- Report review: `quality_reports/i1_asif_strict_2004_report_r_review.md`

No CESD, EXIT, I3, historical-release comparison, paper or slide file was
changed.
