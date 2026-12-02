# Dissertation writing

Use this directory for the dissertation manuscript and its publication materials. It starts without a manuscript. Record the source and version in the writing log when an author supplies an existing draft.

## Ownership

The writing session may read the entire repository. It may modify `Paper/` and exactly one outside file, its own task log under `quality_reports/session_logs/`. Use a unique name such as `YYYY-MM-DD_dissertation_<topic>_<chat-id>.md`. Keep writing plans and corrections here or in that log. The [task-log policy](../docs/session-logging.md) describes opt-in hooks and read-only turns.

| Location | Writing use |
|---|---|
| `Paper/` | Manuscript text, chapter files and dissertation-specific layout. |
| `Paper/tables/` | Dissertation table sources, labels, notes and verified aggregate values. |
| `Paper/figures/` | Dissertation figures and captions from verified, shareable aggregates. |
| `Paper/scripts/` | Formatting, plotting verified aggregates and assembling the manuscript. Direct build products and caches to `Paper/` or a temporary directory. |
| `Paper/references/dissertation.bib` | Dissertation citations. Check keys and bibliographic details against the original source. Use the shared bibliography for lookup. |
| `Paper/research_requests/` | Writing-owned requests and research-owned handoffs. Use separate files so both sessions can work independently. |

Research sessions own transformations of research data, sample selection, estimation, inference, robustness checks and scientific validation. Request those operations through [the handoff procedure](research_requests/README.md). Examples include changing an employment cutoff, calculating a new standard error, and fitting another specification. A writer can format a verified interval or redraw an existing series from its verified values. If a new result is needed, leave the claim open and send a request.

## Using evidence in the manuscript

Start with the [research dependency guide](../docs/research_dependencies/README.md) to locate releases, verified source versions and access requirements.

1. Locate the research handoff or an existing verified release. Match the dataset version, pollutant, outcome, sample, model and unit to the proposed claim. Check the estimate, uncertainty and research caveats against the cited table cell or figure panel. Historical KL and final-GY releases have different samples.
2. Record the exact research commit, release or input version, result path and row/column or panel, and validation record. For an ignored or external artifact, record its SHA-256 and access route. Use aggregate evidence cleared for dissertation use. If evidence conflicts, is inaccessible for verification, or is still provisional, return the question to research.
3. Put the handoff ID and source locator beside the claim in a manuscript comment, table-source comment or figure note. A shared source note may cover several claims if each can be matched to its own row or panel. Preserve the reported units, uncertainty and limitations in the text. Recheck each affected claim when a release is superseded.

Use `main` for routine writing. Coordinate paths with other Local sessions before editing shared material. Send proposed changes to root instructions, shared bibliography, empirical scripts or project settings to the responsible owner. Follow the [repository Git coordination rules](../AGENTS.md#git-coordination-across-local-sessions) for every Git write. Commit only reviewed writing files and this task's own log in a focused commit.
