# Consolidation and retention boundary

Commit the final replay driver, R assembler, lossless I/O helpers and independent
verification code, accepted config, GY guides and compact source/input/proof pins.
The proposed literal allowlist contains no dataset, decision-row export, output,
log or backup. The existing .gitignore already excludes those assets. Narrow
-text attributes preserve checksum-bound source/config bytes without mass
normalization. Root navigation distinguishes final GY from historical KL work.

Scientific and manual reviews are complete. The static finalization review reuses
them, verifies current source hashes and inventories dependency/retention paths;
it does not rerun matching, regressions or validation pipelines. The current R
source is recommended unchanged (bounded static review 92/100, no Critical/High).
Operational limits and future hardening items are in REPRODUCTION.md.

## Retain at original paths

Preserve final/raw/registry data, all accepted releases, approved/manual ledgers,
historical review evidence, all verification receipts, frozen sources and rollback
backups. The full literal private dependency manifest includes implicit verifier
inputs and preservation-only legacy files. Do not archive a whole output folder
merely because its enclosing experiment is old.

The 2011-boundary workflow still reads
`scripts/R/gy_stage1_rules_20261116.R`; keep that shared file. Other inactive
dry-run helpers must not be confused with required shared dependencies.
Staging metadata and fixture artifacts remain protected by their current paths.

## Conditional archive batches; no action authorized here

- B1: isolated superseded experimental code/config, only after retained callers
  and content hashes are rechecked. Preserve historical source and path maps.
- B2: selected generated RDS caches of the never-published old-source
  `output/asif9813_card_GY_consistent_20261114` branch. Keep its results, ledgers,
  reports and all receipts; this is not the accepted November 14 current release.
- B3: superseded unapplied audit/dry-run caches outside final/reviewed deliveries
  in `output/gy_cross_identity_audit_20261115` and
  `output/gy_identity_stage1_20261116`. Keep delivered evidence and receipts.
- B4: two staged binary copies, already duplicated in Data. Original metadata
  and native/binary receipts still name these paths; restoration is required
  before historical revalidation. Metadata is not covered by this batch.

The file-level review manifest at
`quality_reports/gy_final_consolidation_review_20261118/cleanup_manifest.json`
records paths, logical bytes, retention classes and rollback requirements.
It is a local generated inventory, excluded from the production commit. Archive
candidate totals are not physical space savings or deletion authorization.

## Archive transaction and rollback, after later explicit approval

Choose an archive root on an approved volume with enough free space for the batch
plus the 10 GB reserve. A same-volume archive reorganizes paths, not disk space.
Take external preimages/status/index and source hashes first. Copy literal files
without removing originals. Verify every destination SHA against source and pin;
record original/archive path, size, times and hash. Only then review source
retirement separately. Update path-aware instructions before any live dependency
is moved; accepted releases and receipts remain untouched.

Rollback copies from the verified archive to the recorded original path only if
the destination is absent or still matches the retirement snapshot. If later
work differs, preserve both and stop. Restore no directory wholesale. For code,
use proven preimages or reviewed compensating commits; never blanket reset/clean,
rewrite history, or rely on Desktop Undo. Preserve all rollback backups.

Branch refs require a separate bundle, unique-commit and worktree audit. The
protected baseline, current task branch, main and checkpoint branch stay intact.
Redundant historical refs may be proposed for later retirement only; no branch
is renamed/deleted and no remote is contacted by this proposal.
