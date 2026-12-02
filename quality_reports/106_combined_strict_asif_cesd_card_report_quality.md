# Quality report: combined strict-ASIF, CESD, and CARD report

**Date:** 2026-11-12  
**Deliverable:** `output/i1_latest_20261110/combined_strict_asif_cesd_card/report/results.html`  
**Script:** `scripts/R/106_combined_strict_asif_cesd_card_report.R`  
**Gate:** PASS  
**Score:** 94/100

## Scope and content — 30/30

- Includes strict-ASIF production and investment results for nine outcomes.
- Includes main CESD base-sample OLS pollution-behavior results for ten outcomes.
- Preserves supplementary CESD zero-to-missing OLS and PPML static ladders in the downloadable all-results table.
- Includes CARD-linked administrative exit, cancellation, and revocation for W1–W5.
- Includes full-six and restricted-four event studies for ASIF and CESD.
- Preserves exact status definitions: administrative exit is `注销` or `吊销`.

## Presentation — 19/20

- All ladders display top-to-bottom as broad, remove other-only, remove both-high, full six-term, restricted four-term.
- Compact path notation is used throughout, including `COD*C` rather than the verbose treatment label.
- Representative ASIF, CESD, event-study, and CARD figures were visually inspected and are legible.
- Plot-only CARD labels use English to avoid Windows PDF glyph conversion; exact Chinese statuses remain in HTML and machine-readable tables.
- One point deducted because the multi-outcome ladder figures are necessarily tall.

## Reproducibility and integrity — 25/25

- Three source manifests are authenticated to frozen MD5 values and must have `status == "complete"`.
- Every source table is independently checked against its authenticated manifest.
- Exact ASIF/CESD event keys, omitted-reference years, CARD coverage, Six/Four contracts, and scientific headline counts are fail-closed.
- Output is written transactionally, hashed, renamed to the final path, and read back.
- Final inventory: 19 table stems, 28 figure stems, 96 hashed artifacts, 97 files including the manifest.

## Scientific caution and provenance — 20/20

- Pretrend failures are reported prominently and outcome by outcome.
- Ladder changes are described as estimand/population changes, not bias estimates.
- Confirmation-window comparisons are explicitly descriptive, not cross-window equality tests.
- The report states that it changes presentation only and does not refit regressions.

## Independent review

Initial R review found one Critical and two High issues. All were fixed. Focused
re-review returned **APPROVE**, with no remaining Critical or High findings.
The review is recorded in
`quality_reports/106_combined_strict_asif_cesd_card_report_r_review.md`.

## Final verification evidence

- Manifest status: complete.
- Artifact hashes: 96/96 reproduced exactly.
- Local HTML links: all resolved.
- Ladder order assertion: passed for every strict-ASIF and main CESD pollutant/outcome panel.
- ASIF all-lead Holm rejections: 8/9 full six-term and 6/9 restricted four-term.
- CESD all-lead Holm rejections: 8/10 full six-term and 5/10 restricted four-term.
- CARD W5 events: 16,983 administrative, 12,171 cancellation, 4,812 revocation.
