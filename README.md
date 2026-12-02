# Environmental Regulations and Firm Behavior

Research on SO2 and COD regulation under China's 11th Five-Year Plan,
Renmin University of China, Department of Economics.

## Final GY-only ASIF and ASIF-CARD workflow

Use [the GY production guide](docs/asif_card_gy_final/README.md) and
[the reproduction contract](docs/asif_card_gy_final/REPRODUCTION.md).
`Data/ASIF_final.dta` and `Data/ASIF_CARD_final.dta` retain all 3,977,346 source
rows and 204 original variables, with 921,430 final GY-based firm identities.
The CARD file has 3,673,398 matched and 303,948 unmatched observations.
Registration links remain observation-level; identity merges do not propagate
one registration status across a firm history.

The workflow replays the approved 4,647 splits, 611 links and 125 no-links.
`analysis_preferred==1` selects 3,977,312 unique firm-years after the approved
duplicate/overlap preferences; all source rows remain in the delivered files.

```powershell
.\scripts\asif_card_gy_final\00_master.ps1 -Mode plan
```

This default only prints the phase order. Execution requires approval and fresh
run/staging/output paths. Do not rerun phases against the certified release.
The private inputs are recorded in `config/asif_card_gy_final.inputs.json`;
Git contains code and compact provenance, not research datasets or row ledgers.

## Historical workflows and results

The November 10 KL release and November 14 original-GY enrichment remain
preserved historical references. Their separate guide is
[docs/asif_card/README.md](docs/asif_card/README.md), with lineage in
[PROVENANCE.md](docs/asif_card/PROVENANCE.md). KL identifiers and datasets do not
enter the final GY identity pipeline. The old matching master can write receipts
and must not be used as a read-only check of the final GY release.

The withdrawn global identity-split experiment remains withdrawn. The accepted
GY final release uses the separately approved scoped Stage 1-3 decisions.
The November 5 exit estimates use historical KL identities. The November 19
exit study and November 20 production and investment study use final GY
identities and assign industry separately on each ASIF observation. The
reproduction contract explains how those studies handle pre-2003 industry
splits and where the legacy Stata cleaner uses a firm's 2003 code.
[Industry assignment in the manufacturing studies](docs/asif_card_gy_final/REPRODUCTION.md#industry-assignment-in-the-manufacturing-studies)

## Git and retention

Routine research and dissertation writing use `main`. The protected matching
reference is `codex/asif-card-baseline-20261115`. Follow the [Local-session Git
coordination rules](AGENTS.md#git-coordination-across-local-sessions) and the
[checkpoint and targeted rollback procedure](docs/asif_card/README.md#git-baseline-and-future-checkpoints).
Preserve all 42 checksum-bound sources, accepted releases and external backups.
The Git baseline snapshot is
`D:/codex-baseline-backups/20261115_170027_asif_card_git_baseline`.
Only literal reviewed paths may be staged. No directory-wide add, normalization,
automatic data cleanup, history rewrite or remote push is part of finalization.
The [consolidation guide](docs/asif_card_gy_final/CONSOLIDATION.md) separates
runtime dependencies from conditional archive candidates.

`Slides/` contains the joint-target and historical Beamer sources. The four historical decks include their aggregate figures and can be built directly from Git. The project reserved `Paper/main.tex` and `Preambles/header.tex` for the article. No source at either path has been located in this checkout, its reachable Git history or the inspected 11th FYP project archive.

Use [Paper/AGENTS.md](Paper/AGENTS.md) for dissertation writing and [Paper/research_requests/](Paper/research_requests/README.md) to exchange requests and verified results with research sessions.

The [research dependency guide](docs/research_dependencies/README.md) lists the standalone R stages 14–16, the restricted inputs and their checksums, and the procedure for verifying a Git commit without access to the research data.
`scripts/R/00_master.R` and `scripts/Stata/00_master.do` are separate analysis
pipelines, not GY replay entry points. The original generic README is preserved
in `quality_reports/asif_card_cleanup_20261110/before/README.md`.
