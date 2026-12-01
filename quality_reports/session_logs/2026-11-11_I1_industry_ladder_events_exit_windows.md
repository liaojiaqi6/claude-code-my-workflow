# Session log: I1 industry ladders, event studies, and exit windows

Date: 2026-11-11 (Asia/Shanghai)

## Scope completed

- Added the three requested pooled industry ladders for SO2 and COD.
- Added full-six and restricted-four static comparisons.
- Added full-six versus restricted-four event studies for ASIF, CESD, and EXIT.
- Extended administrative exit to exact normalized `注销` or `吊销`, retained
  separate cancellation/revocation outcomes, and compared W1–W5 confirmation
  windows.
- Did not compare estimates with the October ASIF/CESD results or the November 5
  exit release.

## Implementation

- `scripts/R/97_i1_latest_ladder_estimate.R`: exact 194-model extension.
- `scripts/R/98_i1_latest_ladder_verify.R`: independent model, sample,
  restriction, nesting, inventory, and hash verification.
- `scripts/R/99_i1_latest_ladder_report.R`: 12 table sets, 44 figure stems in
  PNG/PDF, offline HTML, report RDS bundle, and signed manifest.

Model inventory: 72 preferred-ASIF OLS fits, 80 base-CESD OLS fits, 14 base-CESD
PPML fits, and 28 zero-to-missing CESD OLS fits. The report reuses the sealed
full-six and EXIT estimates instead of refitting them.

## Verification evidence

- Gate 2 verifier: passed before estimation.
- Existing 114-model release verifier: passed before estimation.
- Extension verifier: `I1 ladder/event extension verification passed: 194 models.`
- Report readback: `complete | 194 | 35 | 114`.
- Final manifest recomputation: passed for source, inputs, report code, and every
  report artifact.
- Exact HTML labels: both `注销` and `吊销` present.
- Visual QA: four ladder panels plus representative ASIF, CESD, and EXIT figures
  inspected. Long facet titles were corrected by changing only the report layout
  from three to two columns and increasing figure height.
- R review: Round 2 approved estimation; Round 3 approved provenance/font fixes;
  Round 4 approved the report-only layout correction.

R 4.5.2 emitted host startup locale warnings and noted that `fixest`/`ggplot2`
were built under R 4.5.3. All scripts completed successfully, model warning
ledgers were clean, hashes were recorded, and no result contract failed.

## Result notes

- ASIF ladder coefficients are sensitive to industry population and joint-path
  structure. Several raw 5% coefficients appear, especially in the COD arm, but
  none survive the prespecified Holm families.
- CESD shows the clearest adjusted static pattern in the restricted-four SO2-by-B
  path: lower COD emissions, SO2 generation, and SO2 intensity. These results
  require caution because several CESD event-study pretrend tests reject.
- Restricted-four pretrend `pre_all` passes at the raw 5% level for 4/9 ASIF and
  3/10 CESD outcomes; Holm adjustment raises those counts to 6/9 and 5/10.
- The dynamic restrictions often reject, so full-six and restricted-four event
  paths should be presented side by side rather than treated as interchangeable.
- W5 captures 16,983 combined administrative exits: 12,171 cancellations and
  4,812 revocations. W1 captures 29.0%, 30.8%, and 24.6% of those W5 totals,
  respectively.
- No EXIT static coefficient survives Holm adjustment in any W1–W5/component/
  model comparison. All restricted-four EXIT `pre_all` tests pass; the only raw
  full-six failure is combined W1 (p = 0.026), which does not survive Holm.

## Preservation

No accepted input or sealed November 10 result was overwritten. Recoverable
pre-fix/report-layout backups remain under `output/i1_latest_20261110/` as hidden
directories. They can be removed in a later cleanup only after explicit review.
