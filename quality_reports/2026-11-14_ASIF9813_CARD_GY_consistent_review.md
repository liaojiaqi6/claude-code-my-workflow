# R Code Review: NEW GY-consistent ASIF9813–CARD matching
**Date:** 2026-11-14  
**Reviewer:** r-reviewer agent  
**Status:** FINAL PRODUCTION REVIEW — APPROVED for publication of the independently verified CURRENT-source staged release. All current preparation, matching, independent, roster, export, byte/payload and actual native Stata gates PASS. This report is final and frozen for the publisher's review-hash binding. Prior-source results remain an unpublished checkpoint.

## Summary
- **Total issues:** 9 (eight resolved/compensated; one nonblocking Low open)
- **Critical:** 3 resolved
- **High:** 1 resolved
- **Medium:** 3 resolved/compensated in the current production path
- **Low:** 2 (one resolved, one open)
- **Open Critical/High/Medium:** 0 / 0 / 0
- **Score:** 92 / 100 (manual engineering and replication-package assessment including completed current production verification and actual native proof; not the paper's LaTeX scoring utility)
- **Decision:** PASS — approved for the main worker to publish the exact staged CURRENT-source artifact below, subject to the publisher's existing final integrity/no-overwrite checks. Source drift and roster provenance are resolved. The unused fixture-phase interface is Low and does not affect the successfully tested main path. Prior-source receipts/counts are historical checkpoint evidence only.
- **Approved current artifact:** 3,977,346 rows / 917,394 GYs / 227 variables (204 original + 23 appended), 13,119,078,764 bytes. Staged: `Data/ASIF9813_CARD_GY_current_20261114.partial.dta`; intended final: `Data/ASIF9813_CARD_GY_current_20261114.dta`.
- **Approved output SHA-256:** `4c0691e0b7424343a3ba5088da17c2e0e83aebaa5758464811cae8a1a0b046bf`.
- **Authenticated current source SHA-256:** `431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d`.
- **Current coverage:** matched 780,363 GYs / 3,428,958 rows; within-GY conflicts 29,096 / 254,105; unmatched 107,935 / 294,283. All rows retained. Current-row aligned transitions are reported below, including old matches newly held for real four-field conflicts.

## Scope, controlling policy, and review plan

This report is the reviewer's only writable file. No source, configuration, dataset, prior report, release, or other worker's file was edited. No production matching, full pipeline, large-file hash, or production-data scan was run.

The user's revised policy supersedes historical cross-GY owner, code-compatibility, geography, simultaneous-claimant, and overlapping-year restrictions. Distinct GYs may share any CARD entity, including in the same year. Only disagreement among observed normalized values in the confirmed four fields may block the focal GY: `reg_status_raw`, `reg_approval_date`, `reg_registration`, and `reg_uscc`. Missing values may be filled from agreeing candidates with donor provenance. Names and organization-code changes remain aliases. Legacy `payload_ambiguous` is informational and must not veto acceptance. Frozen canonical registry records remain frozen; this review does not authorize registry-global merges.

Candidate search must retain all historical organization-code OR exact current/former full-name candidates across every GY; agreed cleaned-name fallback applies only without strict evidence. Previously validated positive registration proof remains a nonexclusive candidate even when its old `code_compatible` flag is false. A representative may be chosen only after comparing every candidate in the focal GY.

**Source amendment authorized by the user:** use the CURRENT raw file and rerun.
Current headers show 3,977,346 rows / 204 original variables; final counts must
come from fresh preparation and completed binary proof, not hardcoded old
3,977,588-row expectations. Rebuild the numeric index and all row-bound evidence.
Map old registration-search and comparison populations by original GY text.
Keep the previous 13 GB enriched release, accepted November 10 release, and
abandoned prior-source rule checkpoint unchanged. Beijing/Chengdu assertions
apply only to target GYs actually present, with explicit presence counts.

1. Read preparation and dependencies end-to-end, then review the actual pure helper against the confirmed policy.
2. Execute tiny adversarial fixtures against actual code, bounded by eight firms and six entities per fixture.
3. Review forthcoming matcher/export/independent verifier/wrapper/native scripts and inspect only small main-worker receipts.
4. Check preservation of every row and all 204 original columns of the authorized source version, original bytes/metadata, the prior enriched release, and the accepted November 10 pair. The active output root is `output/asif9813_card_GY_current_20261114`; the earlier rule checkpoint remains separate.
5. Update findings and evidence against current source. Do not infer production approval from helper tests.

The requested `.Codex/rules/r-code-conventions.md` does not exist. The existing `.claude/rules/r-code-conventions.md` was read in full, together with the data-analysis and review-r skills. Deterministic helpers need no second seed or persisted intermediate table; no plots, simulation inference, or Quarto dependencies arise here. Diagnostic printing is not a High-severity finding.

## Rule implementation and historical checkpoint review

This section retains the earlier implementation/fix audit trail. Current-source
production evidence in the next section governs the final approval above.

- `scripts/R/prepare_asif9813_card_gy_candidates.R` (113 lines): read end-to-end. Code/name evidence is unioned rather than selecting an owner; complete joins fail on memory bounds rather than truncate. No geography or cross-GY overlap restriction is applied. Individual source-record IDs are preserved in evidence. Named evidence, candidates, history, and summary objects are saved as RDS.
- `config/asif9813_card_GY_consistent_20261114.json`: read in full. Confirms the four fields, missing-fill policy, semantic status keys, shared entities/years, retention of registration proof, separate output path, and deterministic selection after agreement.
- `scripts/R/asif9813_card_gy_helpers.R` (106 revised lines): read end-to-end after the legacy ambiguity veto was removed. Actual `resolve_gy_payloads()` is tested, not a separately reimplemented resolver. The helper compares every candidate before ranking and records field-specific fill donors. Missing status now passes through the same sentinel normalization as other text fields; distinct statuses are classified once and mapped back to the original row order.
- `scripts/R/match_asif9813_card_gy_consistent.R` (revised after the second safely failed attempt): read end-to-end, including the dependency fix, explicit logical-column predicates, before/after task-code seal, and mandatory scalar MD5 pins for all three candidate registry inputs. Retains registration proof without filtering `code_compatible`; unions candidates before resolution; preserves unresolved candidate payloads separately; keeps firm/row links and transitions against the previous release. It permits shared selected entity-years. Old accepted matches are allowed to become ambiguous when the broader candidate union reveals a real within-GY contradiction. No defect is alleged merely because coverage falls for these histories.
- `scripts/R/export_asif9813_card_gy_consistent.R` (125 revised lines): read end-to-end, including before/after exporter code binding and the new `matched_multiple_candidates` RDS/Stata ledger. That ledger retains every accepted alternative's canonical payload, representative entity ID, and fill flag for multi-entity GYs. Authenticated named artifacts get Stata exports with full readback in the main worker. Append metadata contain 23 fields, including fill and multiple-consistent-candidate indicators. A separate exported fill-provenance table identifies field-specific donor entities. All original source variables remain outside the export cleaner. Unresolved candidate payloads remain in their review ledger; the append uses resolved firm links only.
- `scripts/R/verify_asif9813_card_gy_consistent.R`: read end-to-end, including revised explicit logical-column predicates and unique-status mapping. Rebuilds strict/fallback and prior positive registration candidates from original identities and pinned raw registry records; ignores obsolete registration compatibility flags; independently counts normalized distinct values, ranks with base `order()`, reconstructs fills, compares all entity payload columns, and checks row/GY links and reported counts. It does not call the production resolver. Actual bounded decision/selection/fill expressions now pass after Issue 6's fix.
- `scripts/asif_card/raw9813_gy_release.py` (54 lines): read end-to-end and Python AST parse PASS. Imports the frozen writer, independent binary verifier, and publisher; changes only module path constants in memory; confines output and target to the exact new policy paths; uses before/after small-code hashes; requires independent matching verification; records adapter mode/code/path receipts. In-memory execution of the actual wrapper's build/verify/publish branches with mocked scientific operations and intercepted writes confirms each branch routes to the new roots. This is a routing test, not a byte-verification or publication execution.
- `scripts/Stata/asif9813_card_GY/00_master.do` (40 lines) and `scripts/asif_card/run_raw9813_gy_native.ps1` (72 lines): read end-to-end; PowerShell parse PASS. Native Stata checks row/GY mapping and status counts; every appended field except the necessarily varying `card_source_row` is constant within GY. Shared entity-years are counted and compared with the summary, not rejected. The hidden native launcher binds the actual staged dataset SHA to binary proof; also binds summary, count macros, presence ledger, tested scripts and invocation; requires a fresh PASS/closed log and stable dataset/dependency metadata. This prior-source branch stopped before producing a wide file; actual successful current-source native evidence is recorded below. Unsupported advertised fixture phases are Issue 7, a Low interface defect outside the main path.
- Shared key/name/status/path helpers were read as dependencies. `registry_status_key()` delegates to `classify_expanded_status()`; the test process explicitly sourced its existing definition. Entry-point loading of that dependency remains an integration check.
- The frozen `scripts/asif_card/raw9813_io.py` and `raw9813_verify.py`, prior final exporter, and prior native Stata master were read as integration context. The reviewer did not execute their production operations or modify them. The current wrapper/native implementation was subsequently reviewed and verified below; the historical `isid entity_id year` restriction was correctly removed from the new policy's native check.
- Candidate fixture: actual parsed preparation expressions, eight GYs and six entities, eight checks passed. Retains both entities when code and full name disagree; retains multiple historical names; permits three GYs to share an entity; rejects placeholder keys; uses cleaned-name candidates only for histories without strict candidates; retains all fallback alternatives and source-record evidence.
- Actual helper fixture: eight GYs and six entities. PASS for duplicate entity selection across GYs, semantic active-status synonyms, different registration numbers despite identical status/date/USCC, complementary missing fields, complete filled core payload, donor provenance, and status disagreement. Separate actual-helper calls PASS for zero accepted groups and zero candidate pairs. Existing entity/pair values remain unchanged (`all.equal()`); no scientific input mutation was found.
- Revised-policy fixture: setting an entity's legacy `payload_ambiguous=TRUE` does not block either of two GYs sharing it. PASS.
- Clean-process entry fixture: actual matcher setup (`paths.R`, `load_matching_helpers()`, GY helper) followed by one firm/one entity fails with `could not find function "classify_expanded_status"`. Tests above explicitly loaded this dependency to isolate the resolver; production must load it too. This reproduces Issue 4.
- Negative fixture: one GY/two entities, matching date/registration/USCC, statuses `存续` versus `未知`. The actual helper incorrectly returns `consistent=FALSE`, with `conflict_fields="reg_status_raw"`. Replacing `未知` with actual `NA_character_` correctly accepts the group. This reproduces Issue 1.
- Superseding regression: revised actual helper passes eight missing-status forms (`NA`, blank, `未知`, `不详`, `未提供`, `暂未公开`, `N/A`, full-width `Ｎ／Ａ`). Each test deliberately selects a record with missing status, fills it from an agreeing donor, retains both GYs sharing that representative, and verifies both donor rows. No helper warning is emitted. Issue 1 and Issue 3 are resolved.
- Additional actual-helper fixture: eight firms/six entities, all four conflict dimensions, duplicate evidence, hidden conflicting alternatives, reversed pair/entity order, zero accepted groups, and zero candidates. PASS. Ranking occurs after conflict determination; reversing candidate order changes neither decisions nor selected/fill values.
- Cross-GY fill fixture: two GYs share the same selected entity with missing status, one filling active and the other cancelled from their respective nonconflicting candidate sets. Both correctly pass, with separate donor provenance. The rule is local to the GY; no new cross-GY payload-equality condition is imposed.
- Actual linkage-expression fixture (eight GYs/six entities/ten source rows; only the two production population constants changed in memory) stops at `links[!usable_link, selected_newgcid]`. data.table reports that the bare logical column is not found in calling scope. No production code was edited and no output was written. This reproduces Issue 6; earlier pure-helper PASS does not cover the failing adapter assertions.
- Superseding adapter regression: actual revised main linkage expressions, exporter metadata expression, and independent-verifier decision/representative/fill expressions PASS on eight GYs/six entities/ten rows. Only production population constants and artifact reads are replaced in memory; matching logic is unchanged. All ten original row identifiers survive repeated GY-years, shared entity-years remain allowed, ambiguous/unmatched endpoint and approval fields remain missing, and all 23 metadata columns are present. The independent verifier agrees with the manually expected accepted set and actual resolved values. Issue 6 is resolved.
- Unique-status regression: actual optimized helper equals direct semantic classification after missing normalization, including repeated entity IDs and reordered/synonym/missing labels. No alignment or semantic change was found.
- Revised independent fill lookup regression: actual verifier uses precomputed canonical keys for the current field, which has not yet been filled. Three-firm/three-entity fixture PASS: two fields filled per accepted GY, identical representative shared across GYs with different own status donors, four donor records checked, and a conflicting third GY excluded. A single GY containing every alternative remains held. The optimization does not reuse the production resolver or hide any alternative.
- Negative loader fixture: actual parsed `registry_input()` with an absent manifest entry proceeds to deserialization because `stopifnot(logical(0))` succeeds. The test read only the small script for its checksum and substituted an in-memory deserializer. This reproduces Issue 2.
- Small main-worker `candidate_summary.json` reports 917,404 GYs / 3,977,588 source rows; 777,826 strict-candidate GYs, 31,459 fallback GYs, 809,285 GYs with candidates, 108,119 without, and 840,993 distinct pairs. These are receipt observations, not an independent production recount. They precede addition of retained registration proof and are not final match counts.
- R runtime: 4.5.2, packages from the existing user library. Startup locale warnings were followed by explicit UTF-8 locale setup. No package installation, on-disk fixture, or heavy input read was needed.
- Revised preparation/helper/matcher/exporter R syntax checks PASS. The two frozen Python I/O implementations also parse; their small source-file SHA-256 values match the prior final build/readback receipts. No dataset hash was computed.
- `attempt1_failure.json` reports failure before any matching output because of the missing classifier dependency and preserves the failed log hash. The revised matcher sources and pins that definition before resolution and captures/checks its task code before/after execution. Fresh retries passed after the dependency/selector fixes; the earlier-source branch then correctly stopped at source-version preflight.
- Final report structure verification covers nine numbered findings, required issue fields, balanced code fences, and existing referenced source/configuration paths. This report is the only authored deliverable.
- Production independent verification PASS: reviewer read `independent_verified.json` and the small RDS receipt. It reports reconstruction of every strict/name/fallback/retained-registration candidate, decisions depending only on four fields, every selected payload and donor, all original row/GY alignments, unrestricted shared years, and the Beijing/Chengdu examples. Its matching-receipt MD5 matches the current small seal and its verifier-code MD5 matches the reviewed code. The reviewer did not repeat its production input/artifact hashes.
- The small fill ledger contains exactly five rows for five GYs, all filling `reg_registration`, with explicit source entity IDs. The small verified-examples object shows two Chengdu GYs sharing entity 329449 in 2004, and two Beijing GYs sharing entity 73 with overlap in 2009. They retain distinct original GY IDs; neither was merged away.
- Production export verification PASS: `exports_verified.rds`/JSON contain 17 completed full-cell Stata readbacks; the RDS binds the reviewed exporter and current matching receipt. Includes 917,404 firm rows, all 3,977,588 source-row links/map rows, 59,538 unresolved candidate rows, 79,673 field-conflict rows, all five donor rows, and 2,558 accepted-alternative rows for the 1,276 compatible multi-entity GYs. Append metadata have 917,404 rows and 23 fields, so the lossless output must have 204 + 23 = 227 variables. `append_inputs_verified.json` reports PASS and pins the original source, metadata, and row map. Only the small manifests were read; no production export was rehashed or rescanned by this reviewer.
- **Source-drift audit:** reviewer ran only the frozen read-only layout reader on small header/descriptor/footer sections and read the small preparation receipt. Current `Data/ASIF9813_raw.dta` is a structurally valid 204-column file with **3,977,346 rows**, size **8,580,912,258 bytes**, mtime **2026-11-14 16:45:31**. Preparation records **3,977,588 rows**, **8,581,432,807 bytes**, mtime **2026-11-14 11:43:17**, SHA-256 `7be7c7aa4e0dc52c696fd2d4e3742bc8d06ab7d0d116642979aa40719d24dbf0`. Current size/mtime fail exact comparison with that receipt; the row difference is 242. Append metadata still have 917,404 rows/23 columns and the source map 3,977,588 rows/two columns, agreeing with the export specification. The raw path, not these two append-input dimensions, is inconsistent. No claim is made about who changed it or why; no large source hash was computed by this reviewer. The expected target partial file was absent when checked. This is Issue 8; the safe preflight is functioning as intended.
- Recovery evidence available: prior final `binary_built.json`, `binary_verified.json`, and `delivery_verified.json` bind `Data/ASIF9813_CARD_20261114.dta` to the same original source SHA, 3,977,588 rows, 204 original columns plus 20 appended fields, 119,640 original characteristic bytes, four original strL variables, and zero newly appended strL objects. That proof could support recovery of the original source bytes into a new file by removing the prior appended descriptors/row tails and restoring original header/map values, while retaining original characteristics, strL objects, and labels. This is a proposed recovery route, not a recovery performed or certified by this reviewer; its output must reproduce the exact original SHA before use. Neither existing file should be overwritten.

## Current-source adapter review and preparation

- `scripts/R/prepare_asif9813_card_GY_current.R` (159 lines) read end-to-end. Fresh current-file read; original sequential row IDs; new sorted GY index; unique-year mask retaining duplicate-year rows; complete strict OR candidates; cleaned fallback only absent strict evidence; registration proof rebuilt from current rows for previously unresolved/new GY text IDs; previous-status comparison mapped by GY text. Four registry inputs have scalar checksum requirements. Raw SHA is computed and size/mtime checked stable across preparation; code is checked before/after. Issue 9 concerns the additional historical/derived roster binding, not the correctness of the implemented GY mapping.
- Current matcher, independent verifier, and exporter read and compared against the previously reviewed versions. `quality_reports/asif9813_GY_current_adapter_lineage.json` source/derived SHA values independently match all three small code files. Differences are new paths/policy, dynamic population checks, current registration roster, and presence-aware GY-string examples; no conflict-rule or helper change was found.
- Current Python I/O/publication wrapper, current PowerShell native launcher, current Stata master, and current policy read in full. Actual in-memory wrapper build/verify/publish routing PASS with all writes intercepted. Current R/Python/PowerShell parse checks PASS. Frozen I/O is still imported; the target is the separately named current file. Issue 7's unused fixture-phase interface remains inherited in the new native launcher.
- Actual current-preparer fixture PASS, three GYs/three entities/six rows. Adding a new earlier-sorting GY and removing an old one shifts numeric IDs, but previous statuses and registration-search membership still follow GY text. Fresh record IDs and all current rows survive. New GYs are searched, old accepted GYs remain outside the explicitly retained registration-search population, and registration/name evidence from different source rows is not combined.
- Actual current example-check fixture PASS with one Beijing GY present and no Chengdu GYs. Presence counts are one/zero, and a wrong endpoint for the present GY fails. No absent GY is asserted to have matched; old numeric IDs are not used.
- Actual current matcher/export fixture PASS with four GYs/two entities/five rows, without substituting any population constants. Dynamic counts, retained duplicate GY-years, allowed shared entity-years, all three linkage statuses, blank unresolved endpoints, and all 23 metadata fields behave correctly.
- **Current preparation receipt PASS:** 3,977,346 rows / 917,394 GYs / 204 original columns; 20 extra rows in repeated firm-years retained. Source size 8,580,912,258 bytes; source SHA-256 `431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d`. `source_profile.json` reports 777,819 strict-candidate GYs, 809,276 name/code/fallback candidate GYs, and 4,816 GYs with positive registration proof before union. These are preparation counts, not final coverage.
- Reviewer read only small profile/candidate receipts and verified their source SHA agreement, task-code MD5s, and current raw size/mtime agreement. Six input references and eight candidate artifacts are recorded. The source SHA was produced by the main worker; the reviewer did not hash the large raw file. Compared with the old source, there are 242 fewer rows and ten fewer GYs. No original old IDs/rows are silently represented as present in the current version.
- The current independent verifier was subsequently extended to reconstruct status transitions directly from the original previous-final GY text roster and save a separate list of previous GYs absent from the current source. This is the right comparison population: current-row weights for currently present GYs, with removed GYs documented separately. Historical roster pinning/reconstruction remains Issue 9. The original adapter-lineage manifest described the earlier verifier version and must be refreshed or explicitly labeled historical when the final verifier is sealed.
- **Current production independent verification PASS:** small JSON/RDS receipts bind the current matching seal and reviewed verifier code and report all candidate universes, four-field decisions, ranking, selected payloads, five fills, every current row/GY alignment, and transitions reconstructed by GY text. Both Beijing GYs and both Chengdu GYs are actually present and matched to entities 73 and 329449 respectively. The small removed-GY roster contains ten unique GYs: three previously matched, six ambiguous, one unmatched. No absent GY is included in current counts.
- **Current production exports PASS:** 17 completed full-cell readbacks in JSON/RDS; matching-receipt and exporter-code bindings checked by this reviewer using small files only. Includes 3,977,346 row links/map rows, 917,394 firm/metadata rows, 59,532 unresolved candidate rows, 79,663 field-conflict rows, five donor rows, and 2,558 accepted-alternative rows. Metadata contain 23 added fields. Current append specification pins source SHA `431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d`, metadata SHA `1f71250606f64b196302fad1f38f90b4ba4c4c0852e24fb57a2971b90cbbf042`, and map SHA `aecf1231b2df8d91d150e3060dcc0bacfc1bf7de89f2679809ebceff70a1faa8`. No large export was rehashed by the reviewer.
- Refreshed `asif9813_GY_current_adapter_lineage.json` binds the final transition-aware verifier and both other current adapters; all six small source/derived SHA values were rechecked and match. Historical roster authentication/mapping is also complete through the companion proof below.
- **Companion roster verification PASS:** `scripts/R/verify_asif9813_card_GY_rosters.R` (63 lines) read end-to-end and parsed. Its actual mapping expressions pass a three-GY fixture with shifted IDs/new/removed GYs and reject an incorrectly inherited eligibility flag. The production receipt authenticates old baseline/final rosters against their existing seals, current index against fresh preparation, reconstructs both derived rosters by GY text, binds the current profile/source SHA, checks stable input metadata, and records ten input digests. Reviewer checked its small RDS/JSON receipts, code MD5, expected historical/index pins, profile/matching SHA agreement, and five small input-file hashes. Large roster/index files were not reread or rehashed by the reviewer. Issue 9 is resolved without editing sealed producers.
- Companion evidence pins: `rosters_independent_verified.json` SHA-256 `9acaabc0fc2ed0bc6099b2a3f0a2a7c9fa08a86336f1f16503f9f13dc788ccaf`; its RDS SHA-256 `04817c68c337f77903408b97727d4dca089ece3d8f0a6e7bc19ea6d5f65120f4`; companion code MD5 `aa9a265b0f0aea781a445ee542bc657a`.
- **Current binary build and full independent readback PASS:** `binary_built.json`, `binary_verified.json`, and adapter build/verify receipts agree on current source SHA `431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d` and output SHA `4c0691e0b7424343a3ba5088da17c2e0e83aebaa5758464811cae8a1a0b046bf`. They report all 3,977,346 source rows, 204 original plus 23 added variables, unchanged original row/storage bytes, characteristics, four original strL columns, original labels, every appended payload value, and GY alignment. No new strL objects were added. Original characteristics are correctly 119,349 bytes. Issue 8's actual current-source hash/preservation condition is satisfied.
- Reviewer additionally inspected only the actual current/raw and staged header/descriptor/footer sections: staged file is 13,119,078,764 bytes, 3,977,346 rows / 227 variables; first 204 variable names/types/formats/labels and all characteristics match the current source exactly. All small code SHA bindings in binary/adapter receipts match the reviewed wrapper, frozen I/O/verifier/publisher and policy. No large data hash or full byte scan was repeated by this reviewer.
- **Actual current native Stata PASS:** `native_main.json` reports passed=TRUE, phase=main, exit_code=0; execution 2026-11-14 21:29:16.745738–21:33:55.509993 +08:00. The fresh `stata_main.log` contains the standalone PASS marker and closes at 21:33:54. It confirms 3,977,346 rows / 917,394 GYs, all three status counts, original row/GY alignment, blank unresolved endpoint/core fields, every appended field constant within GY except the row identifier, unique GY-year presence, and **14,500 shared entity-year groups explicitly allowed**.
- Reviewer verified the native log SHA `074c3d97f593b11d2fafd8d45b74bc9c71a788d6eb7e5810d61a3a24388cab12`, fresh timestamp, tested Stata/PowerShell/invocation code hashes, and small bound binary-proof/summary/count-macro hashes. Every macro independently agrees with the current summary. The native receipt's actual full staged-dataset SHA equals the build/readback output SHA above; the large native data/presence hashes were compared as recorded proofs, not recomputed by this reviewer.
- Final metadata check: current raw, append metadata and row-map stamps remain identical to the successful build's source stamps. The prior 13 GB enriched release's file identity/size/mtime still match its old delivery seal; it was not overwritten. Accepted November 10 files and current research pointers are not output targets of any reviewed entry point. No exit analysis was rerun.

### Current sealed matching and aligned transitions

The current small matching receipt reports PASS, the fresh current source SHA
agrees with `source_profile.rds`, and all four task-code/policy MD5s match the
reviewed code. The reviewer did not rehash production inputs or result tables.

- **Matched:** 780,363 GYs / 3,428,958 rows.
- **Within-GY conflict:** 29,096 GYs / 254,105 rows.
- **Unmatched:** 107,935 GYs / 294,283 rows.
- **Total:** 917,394 GYs / 3,977,346 rows, exactly reconciled.
- **Multiple agreeing candidates:** 1,276 matched GYs; five GYs filled;
  71,708 selected entities shared across GYs; 14,500 shared entity-year groups.

| Previous status of current GY | Current status | GYs | Current source rows |
|---|---|---:|---:|
| Matched | Matched | 753,422 | 3,376,546 |
| Ambiguous | Matched | 26,941 | 52,412 |
| Matched | Within-GY conflict | 23,415 | 211,330 |
| Ambiguous | Within-GY conflict | 5,681 | 42,775 |
| Unmatched | Unmatched | 107,935 | 294,283 |

Every current status subtotal and the full current population reconcile to the
small transition ledger. On this aligned population, the previous-matched group
contains 776,837 current GYs / 3,587,876 current rows. Net matched coverage is
**+3,526 GYs / −158,918 rows**. The original previous release had three additional
matched GYs absent from the current source; its full-source denominator must not
be mixed with the current-row transition weights. Ten old GYs in total are absent
from the current source and will be documented separately by the verifier.

The current raw header independently shows 204 variables, four strL variables,
119,349 characteristic bytes, a 29,367,894-byte strL section and an empty
value-label body. These actual current descriptors must drive binary
preservation checks. The old 119,640-characteristic-byte constant is not correct
for this release; the current README has been corrected to 119,349.

## Prior-source checkpoint: sealed matching results and coverage transitions

**Superseded for delivery by the user-authorized current-source rerun. No binary
was published for this checkpoint. These counts are not current-source results.**

The reviewer read the small `matching_verified.rds`, `summary.json`, and
`status_transitions.json`, and checked only the four small task-code/policy MD5s
against the seal. The matching receipt reports PASS, four confirmed conflict
fields, six input references, and 20 result artifacts. No production artifact
or dataset hash was recomputed by the reviewer.

- **Matched:** 780,369 GYs / 3,429,163 rows.
- **Within-GY conflicts:** 29,099 GYs / 254,127 rows.
- **Unmatched:** 107,936 GYs / 294,298 rows.
- **Totals:** 917,404 GYs / 3,977,588 rows; all status totals reconcile exactly.
- **Compatible multiple candidates:** 1,276 matched GYs; missing checked fields
  filled for five GYs; 71,709 selected entities shared across GYs; 14,506 shared
  entity-year groups permitted.

| Previous final status | New status | GYs | Source rows |
|---|---|---:|---:|
| Matched | Matched | 753,421 | 3,376,722 |
| Ambiguous | Matched | 26,948 | 52,441 |
| Matched | Within-GY conflict | 23,419 | 211,347 |
| Ambiguous | Within-GY conflict | 5,680 | 42,780 |
| Unmatched | Unmatched | 107,936 | 294,298 |

The transition ledger independently reconciles to the new summary and previous
final release's 776,840 matched GYs / 3,588,069 matched rows. Net matched coverage
is **+3,529 GYs and −158,906 rows**. This is not a uniform coverage expansion:
removing cross-GY vetoes recovers histories, while unioning historical code OR
exact-name candidates exposes genuine four-field contradictions for some old
matches. Those 23,419 histories remain explicit conflicts; they are not silently
kept matched, discarded, or hidden by a representative. Earlier data files are
separate and are not overwritten. The numbers above are reconciled main-worker
receipts, not an independent rescan of the production rows.

## Issues

### Issue 1: Missing-status sentinels become false within-GY disagreements
- **File:** `scripts/R/asif9813_card_gy_helpers.R:30`
- **Category:** Domain
- **Severity:** High
- **Status:** Resolved in the unsealed helper before the clean retry; actual regression PASS. The snippet below records the original defect.
- **Current:**
  ```r
  value <- if (field == "reg_status_raw") {
    key <- registry_status_key(records[[field]])
    key[is.na(key)] <- ""
    key
  }
  ```
- **Proposed fix:**
  ```r
  value <- if (field == "reg_status_raw") {
    status <- gy_text_key(records[[field]])
    key <- registry_status_key(status)
    key[status == "" | is.na(key)] <- ""
    key
  }
  ```
  Add tiny actual-helper cases for `NA`, blank, `未知`, `不详`, `未提供`,
  `暂未公开`, and `N/A` against an agreeing observed status. Require acceptance,
  and require the missing selected status to be filled with a recorded donor.
- **Rationale:** `gy_text_key()` explicitly declares these labels missing, but the status branch bypasses that policy. The existing semantic helper handles only a subset, yielding e.g. `literal:未知`. Missing information then becomes a prohibited extra exclusion, contrary to the user's sole four-field nonmissing-disagreement condition. This affects both eligibility and field completeness/ranking.

### Issue 2: Registry checksum validation fails open when its manifest pin is missing
- **File:** `scripts/R/prepare_asif9813_card_gy_candidates.R:33`
- **Category:** Reproducibility
- **Severity:** Medium
- **Status:** Resolved in the active current-source path: the new preparer's `registry()` requires a scalar nonmissing configured pin and exact checksum equality; current matcher and independent verifier repeat explicit scalar-pin checks and production reconstruction passes. The original sealed candidate producer remains unchanged as historical evidence; its prior-source branch was protected by downstream checks. No present data corruption is asserted.
- **Current:**
  ```r
  stopifnot(unname(tools::md5sum(path)) ==
    config$scientific_inputs_md5[[original]])
  ```
- **Proposed fix:**
  ```r
  expected <- config$scientific_inputs_md5[[original]]
  actual <- unname(tools::md5sum(path))
  stopifnot(length(expected) == 1L, !is.na(expected),
    length(actual) == 1L, !is.na(actual), identical(actual, unname(expected)))
  ```
- **Rationale:** A missing entry is `NULL`; comparing a checksum to `NULL` produces `logical(0)`, which `stopifnot()` accepts. The function's checksum-pinned contract should fail before reading any unpinned registry input. The predecessor loader already checks scalar length.

### Issue 3: Nested data.table field lookup emits a warning on every helper call
- **File:** `scripts/R/asif9813_card_gy_helpers.R:75`
- **Category:** Polish
- **Severity:** Low
- **Status:** Resolved in the unsealed helper; revised nonempty, empty, zero-accepted, and sentinel regressions emit no helper warning.
- **Current:**
  ```r
  ranked[, core_fields_known :=
    rowSums(as.data.frame(key_rows[, ..fields]) != "")]
  ```
- **Proposed fix:**
  ```r
  known_count <- rowSums(as.data.frame(key_rows[, fields, with = FALSE]) != "")
  ranked[, core_fields_known := known_count]
  ```
- **Rationale:** The outer data.table expression exposes `..fields` to the nested lookup, which warns that both `fields` and `..fields` exist. Current numerical results are correct; this is warning hygiene, not a matching failure.

### Issue 4: Fresh matcher process cannot call the semantic-status classifier
- **File:** `scripts/R/match_asif9813_card_gy_consistent.R:18`
- **Category:** Reproducibility
- **Severity:** Critical
- **Status:** Resolved. Revised matcher line 23 sources the existing pure definition, line 25 asserts availability, and the code receipt includes it. Actual revised setup/helper fixtures PASS. The failed first attempt is preserved and produced no matching outputs.
- **Current:**
  ```r
  load_matching_helpers()
  source("scripts/R/asif9813_card_gy_helpers.R", encoding = "UTF-8")
  # ...
  resolved <- resolve_gy_payloads(pairs, entities, policy$conflict_fields)
  ```
- **Proposed fix:**
  ```r
  load_matching_helpers()
  source("scripts/R/prematched_expanded_status.R", encoding = "UTF-8")
  source("scripts/R/asif9813_card_gy_helpers.R", encoding = "UTF-8")
  stopifnot(exists("classify_expanded_status", mode = "function"))
  ```
  Include `prematched_expanded_status.R` in the code receipt and load it in the
  independent verifier. Restart the unsealed matcher after changing source:
  the current process already sourced the helper before its input hashes.
- **Rationale:** None of the nine frozen modules loaded by `load_matching_helpers()` defines or sources `classify_expanded_status()`. `registry_status_key()` calls it at the first payload comparison, so a clean `Rscript` run cannot finish. The frozen shared loader need not be modified; the task-owned entry point can supply this dependency.

### Issue 5: Receipt hashes code only after the running process has used it
- **File:** `scripts/R/match_asif9813_card_gy_consistent.R:146`
- **Category:** Reproducibility
- **Severity:** Medium
- **Status:** Resolved. Revised matcher lines 16–19 capture task-code/policy digests before sourcing the helper, and line 158 checks equality before sealing. The dependency definition is included. No mismatched production receipt was observed.
- **Current:**
  ```r
  # Helper is sourced near the beginning; expensive input hashing follows.
  # Code digest is first captured after resolution and artifact writes:
  code_md5 = tools::md5sum(c("scripts/R/match_asif9813_card_gy_consistent.R",
    "scripts/R/asif9813_card_gy_helpers.R", policy_path))
  ```
- **Proposed fix:**
  ```r
  code_paths <- c("scripts/R/match_asif9813_card_gy_consistent.R",
    "scripts/R/asif9813_card_gy_helpers.R",
    "scripts/R/prematched_expanded_status.R",
    "config/asif9813_card_GY_consistent_20261114.json")
  code_md5 <- tools::md5sum(code_paths)
  # Capture before sourcing the task helper and reading policy.
  # ... execute the matching ...
  stopifnot(identical(code_md5, tools::md5sum(code_paths)))
  # Save this original code_md5 in matching_verified.rds.
  ```
- **Rationale:** This is an actively shared workspace. Editing the helper while the process hashes inputs does not update the function already loaded into memory. A final-only digest could then certify the revised disk code for decisions actually made by the old helper. Before/after code equality plus restarting after edits prevents a false provenance seal without changing any matching rule.

### Issue 6: Bare logical-column row selectors stop the matcher before saving
- **File:** `scripts/R/match_asif9813_card_gy_consistent.R:96`; `scripts/R/verify_asif9813_card_gy_consistent.R:76`
- **Category:** Errors
- **Severity:** Critical
- **Status:** Resolved in both task-owned scripts before the clean retry. The actual revised linkage/export/independent-verifier fixture now passes; no bare selectors remain in either source. Main worker reports preserving the second failed attempt's sources/log and restarting in a fresh process before any seal.
- **Current:**
  ```r
  all(is.na(links[!usable_link, selected_newgcid])),
  all(is.na(links[!usable_link, reg_status_raw])),
  all(links[usable_link, conflict_fields == ""])
  ```
- **Proposed fix:**
  ```r
  all(is.na(links[usable_link == FALSE, selected_newgcid])),
  all(is.na(links[usable_link == FALSE, reg_status_raw])),
  all(links[usable_link == TRUE, conflict_fields == ""])
  ```
  Apply the same explicit predicates to verifier lines 76, 127, 154, 159–161,
  and 171, including `baseline[usable_link == FALSE, firm_id]`. Preserve the failed
  unsealed attempt and retry with the revised code; do not edit a sealed producer.
- **Rationale:** A single-symbol data.table row selector (also under unary `!`)
  is looked up in calling scope. `usable_link` exists as a table column, not a
  caller variable, so the actual code raises an error instead of checking the
  invariant. Explicit column predicates work for ordinary, all-false, and empty
  groups and preserve the intended four-field policy.

### Issue 7: Native launcher advertises fixture phases that the new Stata master cannot run
- **File:** `scripts/asif_card/run_raw9813_gy_native.ps1:2`; `scripts/asif_card/run_raw9813_gy_current_native.ps1:2`; `scripts/Stata/asif9813_card_GY_current/00_master.do:7`
- **Category:** Functions
- **Severity:** Low
- **Status:** Open; the intended `main` phase is unaffected.
- **Current:**
  ```powershell
  [ValidateSet('fixture_prepare','fixture_verify','main')][string]$Phase
  ```
  ```stata
  log using "`work_root'/stata_main.log", text replace
  use ... using "Data/ASIF9813_CARD_GY_consistent_20261114.partial.dta", clear
  ```
- **Proposed fix:**
  ```powershell
  [ValidateSet('main')][string]$Phase = 'main'
  ```
  Keep bounded generic I/O fixtures on their existing frozen fixture runner, or
  implement explicit phase branches and phase-specific log paths if new fixture
  modes are actually required.
- **Rationale:** The new Stata master always executes the production main check
  and writes `stata_main.log`. A declared fixture phase instead makes the launcher
  seek `stata_fixture_prepare.log` or `stata_fixture_verify.log`, so those accepted
  CLI values cannot succeed. This does not justify blocking a valid `main` run.

### Issue 8: Raw source changed after the original cohort was authenticated
- **File:** `scripts/asif_card/raw9813_io.py:130`; `Data/ASIF9813_raw.dta` (binary header; no text line number)
- **Category:** Reproducibility
- **Severity:** Critical
- **Status:** Resolved. User authorized the current source; fresh preparation/matching/exports and actual complete binary writer/readback all agree on its new SHA and 3,977,346 rows. Original current-source bytes/metadata and appended values pass full verification. The original incompatible append correctly stopped, and the old-source checkpoint remains separate and unpublished.
- **Current:**
  ```python
  # Frozen writer's actual invariant correctly rejects the current source.
  source = read_layout(SOURCE)
  require(source['n'] == spec['source_rows'] and meta['n'] == spec['firms'],
      'Append input counts')
  # Observed source['n'] = 3_977_346; spec['source_rows'] = 3_977_588.
  ```
- **Proposed fix:**
  ```python
  # User chose a fresh current-source version; frozen I/O checks stay intact.
  expected_sha = '431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d'
  require(spec['source_sha256'] == expected_sha, 'Wrong source version')
  require(read_layout(SOURCE)['n'] == current_profile['source_rows'],
      'Current source cohort differs')
  # Fresh current row map, candidates, decisions and metadata must all be used.
  # Frozen writer/readback recompute and compare the full current source hash.
  ```
  Authorization to adopt the changed cohort has now been given and acted upon.
  Do not truncate the old map, reuse row positions/numeric IDs across versions,
  overwrite either source/release, or relabel old matching seals as current proof.
- **Rationale:** All candidate and payload decisions currently refer to the
  authenticated 3,977,588-row cohort. Appending its positional row map to a
  different 3,977,346-row file would misattach identities and violate original-row
  preservation. Exact source authentication is needed even if some firm IDs or
  most rows appear unchanged. The original count/hash guards must remain intact.

### Issue 9: Current-source registration scope and comparison rosters lack complete input binding
- **File:** `scripts/R/prepare_asif9813_card_GY_current.R:94`; `scripts/R/prepare_asif9813_card_GY_current.R:153`; `scripts/R/verify_asif9813_card_GY_current.R:76`
- **Category:** Reproducibility
- **Severity:** Medium
- **Status:** Resolved by the separate `verify_asif9813_card_GY_rosters.R` and its production PASS receipts. Historical roster MD5s match old seals; the current index is authenticated; both derived rosters are independently reconstructed by GY text; current profile, matching/preparation source SHA and ten input paths/digests are bound. Actual companion fixtures reject wrong eligibility. Final adapter-lineage pins also match reviewed code. No sealed producer was edited.
- **Current:**
  ```r
  old_baseline <- readRDS(file.path(old, "firm_registry_links.rds"))
  previous <- readRDS(file.path(old, "final", "firm_registry_links.rds"))
  # Neither consumed historical roster is included in the new input_md5.
  # baseline_roster.rds is not in the new artifact_md5, and the verifier trusts it:
  baseline <- readRDS(file.path(base, "registration_screen", "baseline_roster.rds"))
  ```
- **Proposed fix:**
  ```r
  # Compensating independent check if preparation has already sealed:
  # authenticate historical roster files against their existing old release seals;
  # then reconstruct their mapping using current original GY text.
  expected_roster <- merge(current_index,
    authenticated_old_baseline[, .(gy_id, usable_link)], by = "gy_id", all.x = TRUE)
  expected_roster[is.na(usable_link), usable_link := FALSE]
  stopifnot(fsetequal(expected_roster, baseline))
  expected_previous <- merge(current_index,
    authenticated_old_final[, .(gy_id, status, entity_id, final_reason)],
    by = "gy_id", all.x = TRUE)
  expected_previous[is.na(status),
    ':='(status = "not_in_previous", final_reason = "new_GY")]
  stopifnot(fsetequal(expected_previous, current_previous_roster))
  ```
  Bind the historical roster paths/digests, current derived rosters, and source
  profile in the independent current-run receipt. A future preparer version can
  also include these in its own input/artifact manifest; do not edit a sealed one.
  Existing historical seals provide expected MD5s:
  `output/asif9813_card_20261114/firm_registry_links.rds` →
  `dbf36187445c505235ff35b4cbd8648c`, and its `final/firm_registry_links.rds` →
  `2eac28b6b97cff27c5944b0d70b78e02`. These expected values were read from the
  small old receipts; this reviewer did not hash either large roster file.
  Refresh the current verifier's derived SHA in the adapter-lineage manifest
  after these unsealed verification changes, or label that manifest as the
  historical initial derivation rather than a pin of final executable code.
- **Rationale:** These two old data inputs determine which current GYs receive
  registration search and how transitions are labeled. Reusing an unauthenticated
  derived roster in both preparation and checking leaves a common-mode lineage
  gap precisely where numeric IDs changed. Authenticating/reconstructing by GY
  text closes that gap without any cross-GY matching veto or rule change.

## Delivery gates and limits

- **Source checked:** dependency loading; exactly four within-GY conflict fields; complete strict/fallback/retained-registration candidate union; no cross-GY veto; conflicting-candidate retention; deterministic representative and field-specific fill provenance; blank unresolved endpoints; complete source-row mapping; 23-field append metadata; isolated frozen-I/O delegation; and native checks that allow shared entity-years.
- **Bounded execution checked:** actual candidate/helper/main/export/independent-verifier expressions, empty/zero-accepted helpers, conflicting alternatives, normalized status/ID keys, complementary fills, shared representatives, repeated GY-years, and wrapper routing. Fixtures never exceed eight firms/six entities. Only population constants and I/O are substituted for adapter tests; the scientific resolver is the actual implementation.
- **Current production gates completed:** sealed preparation/matching, independent candidate/decision/payload/fill/row/transition reconstruction, and all 17 full-cell export readbacks for 3,977,346 rows / 917,394 GYs. The reviewer checked small receipt/code bindings and reconciled the current summary/transition counts.
- **Additional current production gates completed:** companion roster authentication/GY mapping; complete original-byte/header/characteristics/value-label/strL and appended-payload verification for all 204 original columns and **3,977,346 current rows**, including **119,349 characteristic bytes**; build/readback output-SHA agreement. Old-source checkpoint counts are not current coverage.
- **Native production gate completed:** actual successful current Stata run, fresh closed PASS log, all current counts/GY invariants, 14,500 permitted shared entity-years, and exact build/readback/native staged-SHA agreement. All scientific, source-preservation, export and native gates required for this approval are complete.
- **Publication is next:** the main worker may run the existing current wrapper/publisher's final integrity/no-overwrite checks and rename this exact staged file to the intended final path. Its delivery receipt is produced after publication; this review is intentionally finalized before that operation so the publisher can bind the frozen report.
- **Preservation limits:** the reviewer inspected small receipts/code, tiny fixtures, actual headers, the native log, and file stamps, and did not repeat the large raw/output scans or hashes. Current original-byte/payload preservation is supported by the completed main-worker full-verification proofs plus those independent scoped checks. The old enriched file's stamp is unchanged; the accepted November 10 pair is outside all output paths. No broader external-filesystem immutability claim is made.
- The frozen publisher checks the review threshold, zero blocking findings, actual production gate receipts, tested code/data hashes, fresh native PASS/closed log, input stamps, and absent final target before publication. The reviewer did not execute it or any full pipeline.

## Checklist Summary
| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | Yes (reviewed files) | 0 |
| Console Output | Yes | 0 |
| Reproducibility | Yes (all current production gates PASS) | 5 resolved/compensated |
| Functions | No (unused fixture interface only) | 1 open |
| Domain Correctness | Yes (current independent production PASS) | 1 resolved |
| Figures | Yes (not applicable) | 0 |
| RDS Pattern | Yes (current preparation/export PASS) | 0 |
| Comments | Yes | 0 |
| Error Handling | Yes (bounded and current matching PASS) | 1 resolved |
| Polish | Yes | 1 resolved |
