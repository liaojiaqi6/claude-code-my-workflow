# Combined strict-ASIF, CESD, and CARD report plan

## Objective

Create one versioned HTML report that consolidates the verified strict-ASIF production and investment results, CESD pollution-behavior results, and CARD-linked administrative-exit results. Existing releases remain unchanged.

## Inputs

- Strict ASIF release: `output/i1_latest_20261110/asif_strict_2004_output/`
- Verified CESD and ladder/event release: `output/i1_latest_20261110/ladder_events_windows/report/`
- Verified base I1 results needed for full six-term CESD models: `output/i1_latest_20261110/results/`
- CARD-linked exit confirmation-window tables from the verified ladder/events/windows report

## Presentation rules

1. Display ladder specifications from top to bottom as:
   1. Broad comparison
   2. Remove other-only controls
   3. Remove both-high treated industries
   4. Full six-term joint model
   4. Restricted four-term joint model
2. Use compact coefficient notation throughout, including `COD×C`, `COD×B`, `SO2×S`, and `SO2×B`; do not display verbose labels such as “COD target × COD-only.”
3. Label the exit section explicitly as CARD-linked firm exit and state that administrative exit includes both 注销 and 吊销.
4. Preserve the scientific caveats and pretrend diagnostics from each verified release.

## Implementation

1. Add a standalone R reporting script under `scripts/R/` that reads only verified result objects and does not rerun regressions.
2. Generate a new output directory at `output/i1_latest_20261110/combined_strict_asif_cesd_card/` with:
   - self-contained HTML report;
   - PNG/PDF figures;
   - CSV/RDS report tables;
   - an artifact manifest with hashes and provenance.
3. Regenerate ladder and event-study figures so ordering and notation are consistent in every panel.
4. Include strict-ASIF sample construction and cleaning rules, CESD outcome definitions, CARD confirmation-window comparisons, and downloadable result tables.

## Verification and quality gates

- Verify source artifact hashes/manifests where available.
- Assert ladder display order and compact labels in the exported tables and HTML.
- Assert expected dataset/outcome/specification coverage and no duplicate model keys.
- Confirm every HTML image and download link resolves.
- Visually inspect representative ASIF, CESD, and CARD figures.
- Run the R reviewer and address all Critical/High findings before delivery.
- Record a session log and quality score; release only at 80/100 or above.

## Completion status

Completed on 2026-11-12. The final report is at
`output/i1_latest_20261110/combined_strict_asif_cesd_card/report/results.html`.
The focused R re-review approved the final script, the transactional read-back
verified all hashes and links, and representative ASIF, CESD, and CARD figures
were visually inspected.
