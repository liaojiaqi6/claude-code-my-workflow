# Correct Stage 3 to POST split histories only

The user clarified that only POST children should be compared with the fixed
780,363 previously matched outside GYs. Preserve both prior audits and all IDs.

- Focal universe: the 4,647 approved `~POST` histories / 12,952 source rows,
  observed in 2011–2013. Exclude every `~PRE` child from candidate pairs, source
  witnesses, overlap details and focal coverage. Outside GYs retain their
  complete 1998–2009 and 2011–2013 histories, not just their post-2010 rows.
- Reuse the hash-bound, independently verified all-child audit. Its candidates
  were complete for the larger focal set and each pair's evidence/classification
  depends only on that focal history and its outside partner. Restricting the
  focal set preserves complete POST candidate coverage and the pairwise result.
  No full source normalization, registry matching or raw-data pipeline rerun.
- Recalculate partner counts, coverage, category totals and guard diagnostics
  within POST scope. Drop the old PRE/POST sibling-anchor flag; it is not a
  POST-only comparison. Retain parent pair IDs for provenance, without changing
  any ASIF identifier. Filter outside source rows to the touched outside GYs
  but retain all years of each of those GYs.
- Save a separate result at `output/stage3_post_history_audit_20261117/` with
  candidate/supported/review pairs, key witnesses, overlaps, source records,
  full POST-history coverage and a corrected report/review view.
- Independently check exact POST membership against the current accepted cohort,
  rebuild name/code candidates from the parent verified source index, check
  every retained pair's evidence and overlaps, recalculate all scope-sensitive
  fields/totals and verify every export. Bounded R review is required.
- Save an external checkpoint before edits. Preserve all 42 frozen sources,
  datasets, prior releases and unrelated working files. Append the session log
  and the required `[LEARN]` scope correction to MEMORY.md; snapshot both and
  verify append-only contents. Git HEAD, staging and unrelated diffs stay exact;
  only the authorized MEMORY.md append changes its working diff.

The initial restricted count is 736 pairs, including 461 supported pairs
(249 joint name/code and 212 exact-name/missing-code), with 336 supported POST
histories and 461 supported outside GYs. No supported pair overlaps; 23 review
pairs overlap with differing known codes. Final results require verification.
No IDs are merged, no financial rows are selected, and no Stage 1/2 dataset,
matching relationship, regression, commit or remote push is changed.
