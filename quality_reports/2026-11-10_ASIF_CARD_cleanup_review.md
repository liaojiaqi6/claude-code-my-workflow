# ASIF/CARD cleanup implementation review

Status: completed and frozen — bounded prearchive implementation review, including
the final 2,350-item classification and source-packaging addenda below.

**Score:** 95/100

Open Critical/High/Medium: 0

No open Critical, High or Medium findings.

Scope: only the new `scripts/asif_card/` implementation and
`config/asif_card_reference.json`. This review does not authorize matching or
archive execution. The November 10 accepted ASIF/CARD pair is the sole accepted
reference; November 9 artifacts may be archived as predecessor inputs.
The user's separate cleanup authorization covers archive execution by the main
worker after its prearchive gate; this reviewer executed no archive operation.

## Findings

### Issue 1 — Medium — Explicit UTF-8 is required when reading cleanup manifests

Status: Resolved.

`scripts/asif_card/organize.py:139` reads the configuration and inventory using
`Path.read_text()` without an encoding. They are written as UTF-8 with
`ensure_ascii=False` and contain Chinese filenames. On this installed Windows
Python, reading the current config without an encoding raises
`UnicodeDecodeError: 'gbk' codec can't decode byte 0xad`. Consequently archive
execution stops before any move. Specify UTF-8 consistently for JSON/text reads,
including the other manifest reads in this file. Add a Chinese-path fixture.

Resolution: archive config/inventory/gate reads now explicitly use UTF-8. The
actual Chinese-path rollback/retry fixture passed. The current configuration
parses successfully as UTF-8.

### Issue 2 — Medium — Resolve paths consistently and enforce the project boundary

Status: Resolved.

`scripts/asif_card/common/paths.R:5` prepends the project root even to an absolute
project filename. Passing the existing absolute config filename fails with
`Unresolved historical dependency`, while the Python resolver accepts it.
Conversely, `scripts/asif_card/common/paths.py:15` permits a relative `../..`
dependency outside the project; the actual resolver returned that existing
external directory. Canonicalize absolute/relative keys consistently, normalize
them before map lookup, and reject both original and mapped paths that escape the
project. Test absolute, relative, backslash, traversal, and relocated-input paths
in both languages without reading data contents.

Resolution: both resolvers canonicalize paths, enforce the project boundary on
original and mapped paths, and require files. Reviewer reran the actual Python
resolver on relative/backslash/absolute project paths and original/mapped escape
negatives; all passed. Actual R absolute/relative and mapped-escape tests passed.

### Issue 3 — Medium — Reject every descendant of accepted output directories

Status: Resolved.

`scripts/asif_card/stage2_card/run.R:16` checks only whether the immediate parent
of a fresh output directory equals the accepted CARD root. The exact guard
accepts `output/asif_card_fullname_20261110/review_example/new`; any fresh child
under the accepted Stage 1 root is also allowed. A separately authorized future
run could therefore write matching artifacts into the immutable accepted release
tree. Canonicalize the output before loading inputs and reject the accepted
Stage 1/CARD trees and all descendants, including aliases through existing links.
Keep execution authorization and fresh-directory requirements. Add nested-path
negative fixtures.

Resolution: the runner now calls `matching_output_path()` before loading large
inputs. The helper requires a fresh descendant of
`output/asif_card_reproduction`, rejects both accepted output trees, and resolves
existing ancestors. The reviewer reran actual accepted-tree/nested/outside-path
negative expressions and an allowed fresh nested path; all passed without writes.

### Issue 4 — Medium — Include the archive success receipt in rollback/recovery

Status: Resolved.

`scripts/asif_card/organize.py:162` writes `archive_verified.json` after the
move/rollback `try` block. A receipt write error leaves every file moved but no
successful receipt; retry then rejects the already-existing destination or
missing source. Include receipt promotion/readback in the transaction, or
explicitly recognize and authenticate a completed/mixed move state on retry.
Preserve prior receipt bytes as appropriate. A bounded fixture should inject a
failure at the final receipt write and demonstrate either full byte/path rollback
or verified retry recovery. No real archive move was run by this reviewer.

Partial fix reviewed: receipt promotion and readback are now inside the
transaction, and its first injected failure correctly withdraws success and
rolls back moves. However, the handler first renames the receipt to the
deterministic `.withdrawn.<sha256-prefix>` filename. On Windows a second identical
receipt failure finds that diagnostic already present and raises
`FileExistsError` before the reverse-move loop runs. The reviewer executed the
actual `archive()` twice against an in-memory filesystem implementing Windows
rename semantics: attempt 1 restored the original and removed success; attempt 2
left the archived file and success receipt in place. No filesystem writes occurred.

Required closure identified during review: make diagnostic withdrawal tolerate an existing identical
diagnostic (or choose a collision-free name), and ensure file rollback executes
even when withdrawal itself fails. Extend the actual fixture to two consecutive
post-promotion failures followed by clean retry, checking all original contents
and absence of a valid success receipt after each failure.

Resolution: receipt withdrawal now chooses a unique suffix when a hash-named
diagnostic already exists. Withdrawal errors are collected without bypassing
the reverse-move loop, which attempts every rollback. The producer's actual
fixture now injects the identical post-promotion failure twice, verifies both
rollbacks and two preserved diagnostics, and then completes a clean retry.
The reviewer independently executed the current actual `archive()` with Windows
rename semantics in an in-memory filesystem: both failures restored the source
and removed success, and the clean retry succeeded. No real filesystem write or
archive move was made by that test.

## Completed checks

- Parsed the configuration and inventory as UTF-8. All 2,281 original/destination
  mappings agree, destinations are unique, and no listed move touches either
  final ASIF file or either November 10 accepted output tree. Ten selected input
  files are routed to `Data/asif_card_inputs`; the remainder are archived.
  The original generic `Data/ASIF1998_2013_KL_analysis.dta` is now retained at its
  old path for the unchanged exit pipeline; this is a dependency, not an additional
  accepted matching reference.
  The added 16 obsolete registry scripts/launchers are recoverably archived.
  The root Stata master's only reviewed change retires its three optional old
  registry modes with a redirect message; the remaining analysis steps agree
  with the complete original master saved under `before/`.
- Independently extracted and hashed only the small matching source sections.
  The three accepted producer cores and the active engine's marked core all have
  SHA256 `e519924cdbad6fd5a9d1d02f61065b2231df2f571cb31ba190b2481edeee03a3`.
  The full engine SHA agrees with `source_equivalence.json`:
  `d3bc172664788fc89d28557628bbdfebe941f16ec09382f56734fd373d38bb5a`.
- Reviewed the extraction adapter and source-loading wrapper. The core preserves
  claim priority, full-source compatibility guards, and the sequential matching
  stages. Source equivalence is not a newly executed full matching run.
- Reviewed the PowerShell master, Python driver, Stage 1 step manifest, validation
  code and bounded fixtures. The master defaults to validation; all expensive
  modes require an explicit execution flag. Stage 2 also requires the execution
  environment guard. Reproduction output paths are isolated. The Stage 1 manifest
  explicitly describes approved-checkpoint reproduction and the deleted legacy
  exporter limitation; it does not claim a certified raw-only rebuild.
- Reviewed the shared reporting/export adapters outside the unchanged core.
  A tiny actual `add_card_reporting()` execution was compared with the accepted
  producer's original reporting expressions: row transitions, coverage, payload
  row schema and the summary list were identical. It correctly distinguishes
  history-count changes from gains on fixed source observations. All 22 primary
  reproduction exports use the same missing/string/date conventions and complete
  cell readback. The current tiny export fixture includes Unicode, leading-zero
  supplier IDs, missing text, logical flags and a Stata date.
- Stage 2 authenticates its frozen raw/template/dictionary and comparison inputs
  against the configured scientific MD5 values. Before certifying a future run,
  its wrapper compares regenerated scientific tables cell by cell with the
  accepted reference. This is reviewed future execution logic, not a claim that
  the consolidated full matcher was executed during cleanup.
- Small receipts `fixtures_python.json`, `fixtures_R.json`,
  `relationships_before.json` and `prearchive_verified.json` report PASS without
  matching. Independently checked the current inventory/config/relationship
  receipt SHA bindings and the relationship verifier's source MD5. The completed
  main validation authenticated 172 accepted artifact bindings, 2,281 inventory
  identities, both complete accepted dataset SHA256 values, all selected payloads,
  and every cell of the two relationship exports (876,197 x 48 and 3,954,113 x 15).
  Reviewer checked only accepted/raw file stamps and reused those hash receipts;
  neither 16 GB file nor any other large input was rehashed or scanned.
- Independently checked all 2,281 current source identities, unique unused
  destinations, project containment, map/inventory equality and exclusions for
  accepted output trees, final ASIF files and the 16 protected raw inputs. Rehashed
  only 1,348 manifest-listed files no larger than 128 KiB; all larger files were
  checked by filesystem identity/size/time against the existing receipts.
- Reviewed `docs/asif_card/README.md`, `PROVENANCE.md`, the documentation script
  and the concise current-status guidance. They identify only the November 10
  pair as accepted, preserve the old generic exit-analysis dependency, retain
  complete predecessor documentation, distinguish derived inputs from raw files,
  and explicitly state that full matching and a certified raw-only rebuild were
  not performed. Postarchive validation remains the main worker's next gated
  operational check; it is not represented here as already completed.
- Executed only tiny path/guard expressions and source/JSON reads. No matching,
  archive operation, dataset scan, large hash, or RDS load was performed. No old
  review report or producer was edited.

## Original 2,281-item checkpoint and evidence

All four recorded findings are resolved. At the initial freeze the prearchive receipt was PASS
and bound the 2,281-item inventory, scientific-input configuration and
relationship receipt. Both accepted ASIF files retain their previously fully
verified SHA256 values and unchanged file identities; all accepted CARD
relationships/payloads remain the reference. No matching, data rewrite or pointer
adoption is part of this cleanup review. No old frozen report was edited.

Selected SHA256 bindings at that checkpoint (small sources/receipts only; changed
bindings are superseded by the final addendum below):

- `config/asif_card_reference.json`:
  `6c8be08519743b51df4beb74e529da1f051101614f1ef970dbbbcc10edc0e71d`
- `organize.py`:
  `ea79e212b7e46ab5e1aa224410d3d115e1a3915f3b72da7829f62565de17a3b5`
- `driver.py`:
  `60db6a21b864a5660120dbe984296d7065d59726a8e38ab859e9d28c11ac84fd`
- `00_master.ps1`:
  `0faa06c9a901e4775355ec7b68c46f0ebc8567c75dc88fbb35ebb2277d7068b3`
- `common/paths.py`:
  `931cfc2c4874ac45492f92ed52124ea9344cceda56dfc56936b532f9bf254a3b`
- `common/paths.R`:
  `838d7ba613f09eb0b8bab7a066696818896a2673a27f50517ae81b4683486622`
- `stage1_asif/steps.json`:
  `5f69675995e31dceb4ba4451a047d5c634279e22804efbfde93fe3eae30d8c26`
- `stage2_card/run.R`:
  `96b0dde91ac4e85c09b1a2954cd0a136ee6548a493259f5852131f9f9e8f7403`
- `common/reporting.R`:
  `bc8919a567325c2cc7c7792a5488ea7d2697250a4dfd75dbc43d9e650a26a38d`
- `common/export.R`:
  `570ef97f2c0dee7fa3d2995f2f55bbf3d64f0f83923278afe1d4fd6f68103df3`
- `verify/fixtures.py`:
  `c568a7d58ce40fe05dee6f89b350085f414bc94ff3ab614ef42cf7cd8a56cb1d`
- `verify/fixtures.R`:
  `959becde1b198a1e85b6a3c25632dfeaeec68bcfa34340b8a9f1e41e13425416`
- `docs/asif_card/README.md`:
  `45055cc011631a93e48543fa5f72f029a421d093069116c8dc878dc800381a65`
- `docs/asif_card/PROVENANCE.md`:
  `aabbb6d7cada5555025011d3537b48b203050d5b451923e2c261885abbda2ea5`
- Cleanup `inventory.json`:
  `74509f9490db8e0e0b787c60820120801a5917462dcf4e26e45328a93e8f22eb`
- Cleanup `prearchive_verified.json`:
  `43d810fbdd57fc4aa93683c15465df956a215727b1a9dcaff1706c726782983e`
- Cleanup `relationships_before.json`:
  `6e943229986e4f005ce42dd4a7dc555499cf2e757b278d1dd29cb9c98af3a4cd`
- Cleanup `fixtures_python.json`:
  `19b2426c2ecf052a70a04e2538af4f24cad4d79a95ef6428a344b62b6bd2fb84`
- Cleanup `fixtures_R.json`:
  `dcbf01185f7ffd4d06edc27ffebf30e3a1ee9d608b3d0440d776943511708b21`

Source names without a prefix above are under `scripts/asif_card/`; cleanup
receipts are under `quality_reports/asif_card_cleanup_20261110/`.
Archive movement and postarchive validation must still be performed by the main
worker under the user's existing authorization. This frozen score covers the
bounded implementation/prearchive review and does not certify an unexecuted
full matching reproduction.

## Final classification and freeze addendum — 2,350 items

The final delta adds exactly 69 historical matching artifacts: 42 flat output
logs, 24 obsolete matching Python cache files, and three root Stata logs
(`excluded_conflicting_observations.log`, `native_invocation.log`, and
`run_registry_resolutions.log`). The reviewer checked every added original and
destination path, role, file identity/size/time and complete small-file SHA256.
All are archived under the same original relative path, all destinations are
unused and project-contained, and none is a raw input, final ASIF file or member
of either accepted output tree. No scientific input or matching rule changed.

The current 2,350-item inventory exactly matches the current path map, with unique
destinations. `prearchive_verified.json` is PASS for all 2,350 items and binds the
current config, inventory and unchanged relationship proof. Its 172 accepted
artifact bindings and prior complete dataset/payload proof remain valid; no large
data hashes or scientific scans were repeated by the reviewer.

The final organizer additionally requires the review to contain the current
config SHA256, inventory SHA256 and organizer SHA256 before any move. The updated
fixture supplies those same bindings. The reviewer independently executed this
actual final gate and transaction in memory: a stale review was rejected before
any move; a bound review then survived two identical injected receipt-promotion
failures with full rollback, followed by a successful clean retry. Both diagnostic
receipts remained preserved. Actual filesystem writes from this test: zero.

These final SHA256 bindings supersede the corresponding checkpoint values above:

- `config/asif_card_reference.json`:
  `245ca115c62158159180f3a9e35c702919fe49cc25e0da2b2db57e584e1b57af`
- `quality_reports/asif_card_cleanup_20261110/inventory.json`:
  `f53f76a6068aa0b6080bce9059a64b5e59e9c2304e33982462f0c05c9276f59d`
- `scripts/asif_card/organize.py`:
  `b22ffa226d6fe6e3705687cf59e6000782fe2059d7614378d819817060351a23`
- `scripts/asif_card/verify/fixtures.py`:
  `8e5e90d04008ffef5360b43349acb1236c848d24cb5771a828656c350644d8e6`
- `quality_reports/asif_card_cleanup_20261110/prearchive_verified.json`:
  `c56fd440342ff1be95c7791ba25e027164bf68fe38998d6cfd6ad62047f796cb`

Final score remains 95/100; all four issue statuses remain resolved. No archive
operation, matching execution or accepted-data change has occurred in this
review. The main worker may proceed with the already authorized archive and its
postarchive validation under the implemented gates. Earlier scientific review
reports remain frozen and untouched.

## Final source-packaging addendum — 42 unchanged files

Reviewed `package_stage1.py`, the driver materialization delta, the Python
resolver's `source_map` fallback, the updated fixture, and the four README lines
describing this package. All 42 producer/helper/hash-witness files are live under
`stage1_asif/accepted_sources/`; `sources.json` records their original relative
names, packaged locations and SHA256 values. They remain unmodified historical
sources. Their presence is not a claim of a newly executed scientific rebuild.

The reviewer independently checked every packaged file against both its original
and its manifest SHA256, checked package containment and exact `source_map`
agreement, and confirmed that every Stage 1 command is covered. Total packaged
source size is 274,557 bytes. The actual driver's source-restoration loop accepts
all 42 verified copies and rejects a changed expected source hash before copying.
The actual resolver resolves a missing original through its packaged fallback
and rejects a fallback escaping the project. Python source parsing also passed.
These checks used small source reads and in-memory execution only; no matching,
workspace materialization, archive operation or data scan was run.

The current Python fixture receipt reports PASS for all 42 unchanged sources and
the existing execution/path/rollback guards. The fresh prearchive receipt is PASS
and binds the updated config and unchanged 2,350-item inventory. The organizer's
current source and its required review/config/inventory binding guard are
unchanged. Default validation and explicit matching-authorization requirements
are unchanged. No new finding arose.

These current SHA256 values supersede earlier bindings for the same files:

- `scripts/asif_card/package_stage1.py`:
  `05dba158401933c3a98346f10de724cf0f08649302709e1404eaeaf39c8cbd5a`
- `scripts/asif_card/stage1_asif/sources.json`:
  `62689fde7038aa5c31304c0fc8ec69ac60f1b750a4b99f0aff7f2922a8292e65`
- `scripts/asif_card/driver.py`:
  `7b7d1e7fd9e116fea2840687d34c5ca8f043ec8be7f9072a3297708ac6460d52`
- `scripts/asif_card/common/paths.py`:
  `c6260f3e2469cf9015f6fa0c6709cf1d2466cfa3ba20d760239707c1a0f1779e`
- `scripts/asif_card/verify/fixtures.py`:
  `e1de87536452f80a39b4dba7cd099d87e551e60f26a064e58987eb4d4ce43c9f`
- `docs/asif_card/README.md`:
  `57ecb9f22c3786a3f3b2aeac6e19fb51bc5070d9fbb521289fec80017caaabbd`
- `config/asif_card_reference.json`:
  `0392d5da4f27112563fa158e1ccbaa4b2b6d3a12cb0b58be70849e9a1b9926aa`
- `quality_reports/asif_card_cleanup_20261110/inventory.json`:
  `f53f76a6068aa0b6080bce9059a64b5e59e9c2304e33982462f0c05c9276f59d`
- `scripts/asif_card/organize.py`:
  `b22ffa226d6fe6e3705687cf59e6000782fe2059d7614378d819817060351a23`
- `quality_reports/asif_card_cleanup_20261110/prearchive_verified.json`:
  `efa2dc917643040613ccfbbeb8172a07b22065d0254904c3e6e2c35fe1926114`
- `quality_reports/asif_card_cleanup_20261110/fixtures_python.json`:
  `6a1514ced8faec369e279239f5d38a3130a3a7a988d9a3279ed1e322edfd7fc6`

The review remains frozen at 95/100 with all four findings resolved and no open
Critical, High or Medium finding. The main worker retains responsibility for the
authorized archive and subsequent postarchive validation. Earlier scientific
reports and accepted data were not edited.
