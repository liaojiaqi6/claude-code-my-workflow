# Environmental Regulations and Firm Behavior

Research project on SO₂ and COD regulation under China's 11th Five-Year Plan,
Renmin University of China, Department of Economics.

## ASIF–CARD matching

Start with [the matching README](docs/asif_card/README.md). It describes the two
stages, exact accepted rules, inputs, execution and reproduction limitations.
The [provenance guide](docs/asif_card/PROVENANCE.md) distinguishes the accepted
November 10 KL release, the separate retained November 14 GY enrichment, and
the withdrawn identity-split experiment.

Accepted analysis: 3,954,113 observations / 876,197 histories.
CARD: 740,971 matched / 14,796 ambiguous / 120,430 unmatched histories;
matched observations: 3,570,360.

The separate GY release is `Data/ASIF9813_CARD_GY_current_20261114.dta`, using
industrial enterprise identifier 工业企业标识码. It retains 3,977,346 rows /
917,394 GYs: 780,363 matched / 29,096 ambiguous / 107,935 unmatched GYs;
matched observations: 3,428,958. It does not replace the KL analysis pair.

The identity-split release reporting 779,330 matched corrected histories was
withdrawn and rolled back on 2026-11-15. Its files are held only in external
rollback backups; do not use its old publication statements as current guidance.

```powershell
.\scripts\asif_card\00_master.ps1
.\scripts\asif_card\00_master.ps1 -Mode plan
```

The default validates data and writes receipts; it is not a strictly read-only
command. All 15 configured annual `Data/pkugq*.dta` files are present; their
sizes, timestamps and file identities match the historical configuration and
external pre-baseline snapshot. Large input hashes were not repeated. The code
baseline does not certify a raw-only rebuild. Full matching requires separate
approval and an explicit execution switch.

Datasets, generated outputs and backup archives remain outside Git. Narrow
exceptions track two navigation text files and 13 sealed source dependencies.
See the matching guide for exact workflow boundaries and checkpoint practice.

## Local Git baseline

Reference branch: `codex/asif-card-baseline-20261115`. Its commits separate
repository policies, accepted KL sources, retained GY sources, confirmed
retirements, the equivalent capital-stock rename, and current documentation.
The external snapshot at
`D:/codex-baseline-backups/20261115_170027_asif_card_git_baseline` contains the
literal 119-file allowlist, pre-baseline files/history bundle, and complete
pre-commit diffs and verification records. Future task branches should start
from a recorded checkpoint; unrelated dirty files require separate preservation.
Use the [task checkpoint and targeted rollback procedure](docs/asif_card/README.md#git-baseline-and-future-checkpoints)
for branch setup, pre/post checks and recovery without rewriting baseline history.

## Other research components

- `Paper/main.tex`: authoritative paper source.
- `Slides/`: Beamer presentation sources.
- `scripts/R/00_master.R`, `scripts/Stata/00_master.do`: existing research analysis
  pipelines; separate from the new matching master.
- `output/exit_KL_20261105`: historical exit estimates, not rerun during matching
  cleanup. CESD, geography, industry and intensive-margin results remain unchanged.
- `AGENTS.md`: concise project rules; `MEMORY.md`: current reusable decisions.

The previous generic workflow-template README is preserved in
`quality_reports/asif_card_cleanup_20261110/before/README.md`.
