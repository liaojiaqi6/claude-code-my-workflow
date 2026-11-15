# Full-name continuity and fresh CARD review

**Date:** 2026-11-10  
**Status:** Completed and frozen bounded review. All three historical findings resolved. Corrected scope/forest replay, independent business-byte readback, fresh CARD independent/scope checks, evidence/export gates, publication fixtures and actual native validation are PASS.  
**Score:** 95/100

Open Critical/High/Medium: 0

No open Critical, High or Medium findings.

This approves the corrected release and reviewed publication route. Final delivery sealing and paired adoption remain the main worker's next authorized actions; no adoption has been performed by this reviewer.

Only this new report is owned by the reviewer. No producer, data, pointer, previous frozen report or other file is edited. No side agents, huge RDS loads or full pipeline runs. The data-analysis/review-r workflow is applied as a report-only sidecar.

## Authorization and scope

Read `quality_reports/plans/2026-11-10_fullname_code_only_merges.md`. The new authorization permits full-name agreement alone despite code changes, without founding-date, telephone, address or code vetoes. Every positive merge edge must have at least one endpoint in the authenticated 27,593 code-only target histories and use retained same-record full-name witnesses. Substantive legal/branch words remain intact. Complete original source years, excluded records and whole-network competition remain hard guards.

Guard-only name edges may expose competitors but cannot themselves authorize out-of-scope unions. Stage 9 must preserve all original undirected forest edges/stages 1–8, raw business values and the existing duplicate-only sample. New CARD matching must rebuild the whole retained population under the unchanged dictionary/linkage policy. The reviewer does not own execution or publication.

The current screen authenticates the target diagnosis and raw/index inputs, uses the established `guarded_full_name()` presentation key, retains all record-to-name support and representative witnesses, and separates scoped edges from guard-only edges. Its acceptance logic does not inspect date, telephone, address or code evidence. That part follows the new authorization. The inherited name helper includes case normalization in addition to NFKC/whitespace handling; it does not fold dots or remove substantive words.

## Issue 1: Overlapping name witnesses disappear from the competition graph

- **Status:** Resolved in current source/fixtures and the authenticated corrected screen; original defect retained below as history.
- **Severity:** High.
- **File:** `scripts/R/screen_fullname_code_only.R:77–90`.
- **Observed:** Guard components are constructed from `pairs[pair_source_overlap == FALSE]`. This removes an overlapping competitor's witness edges before component validation, so it can disappear from the group that decides whether an otherwise disjoint scoped edge merges.
- **Tiny reviewer reproduction:** Three histories have the same full name. Target A has year 1998, B has year 1999, and non-target C has both 1998 and 1999. A–B is scoped/disjoint; A–C is scoped/overlapping; B–C is guard-only/overlapping. Executing the actual parsed screen block accepts A–B, while both edges to C are removed from guard components. The complete same-name witness component contains competing source years and should hold the scoped merge under the authorized whole-network guard.
- **Required correction:** Build the competition/guard graph from the full relevant witness-pair graph, retaining overlapping competitors as guard evidence. Keep pairwise overlap as an explicit hold and continue to build the actual mapping only from approved **scoped** edges. Add the spanning-competitor fixture above, a normal disjoint positive fixture, and a guard-only no-union fixture. Recompute/bind the corrected screen and compare all mapping/metadata artifacts before reusing any preparation or staged binaries. No date/phone/code veto is needed or authorized.
- **Exposure:** Population exposure is not established by this reviewer; the fixture proves a policy defect, not a count of actual erroneous merges. The completed screen summary alone does not resolve it.
- **Closure evidence:** The live screen calls separately bound `fullname_guard_groups()`, which constructs guard components from **all** witness pairs, including pairwise overlaps. Pairwise overlap remains a scoped hold; whole-component overlap vetoes otherwise disjoint scoped pairs; guard-only pairs never become approved merge edges. The reviewer ran the actual current test expressions without receipt writes: spanning-competitor hold, ordinary disjoint acceptance, guard-only no-acceptance, substantive legal/branch/numeral/dot distinctions and invalid-name rejection all passed. A separate test executed the actual screen mapping block with a guard-only connected third member and confirmed it remained unmerged. Empty helper input also passed.
- **Attempt preservation:** Small archived receipts authenticate exact old screen/apply source copies in `output/asif_fullname_code_only_initial_20261110`. Corrected preparation is being rebuilt from the current screen, with no initial staging reused. The current helper/fixture code digests match `fixtures_verified.json`; the corrected screen binds its own entrypoint and the new helper.

## Archived initial summary

The supplied screen summary reports 22,691 of 27,593 targets joined, 4,620 with no other strict-name history and 282 held for source-year competition; these target categories sum correctly. Proposed retained histories are 876,134 versus 893,556, and full histories 891,339 versus 908,761: both reductions are 17,422. It reports 15,540 merge groups, 18,574 accepted scoped pairs, 19,209 scoped candidate pairs and 972 guard-only pairs. These units differ and must remain labeled.

These numbers belong to the preserved initial attempt, not the current corrected mapping. They are not approved for data export or adoption.

## Corrected screen summary

The current small `summary.json` reports **22,606 targets merged / 4,620 with no other strict-name history / 367 held for competition**, totaling 27,593. That is 85 fewer joined targets and 85 more holds than the archived attempt. It reports **876,197 retained / 891,402 full histories**, a reduction of **17,359** in both scopes from 893,556 / 908,761. There are 15,483 approved merge groups, 18,508 accepted scoped pairs, 19,209 scoped candidate pairs and 972 guard-only pairs.

The corrected screen/fixture source, independent universe/forest replay and completed runtime receipts are reviewed. All source corrections below are closed. Final delivery sealing must authenticate this frozen report and the current receipts before paired adoption.

## Original bounded review plan

Review the new apply/export/verifier adapters for exact original-forest preservation including stages, actual retained source witnesses for every Stage 9 edge, no union on guard-only edges, full-source uniqueness, current versus prior-reference metadata, original-business-byte preservation and fixed sample. Then inspect fresh whole-population CARD candidates/claims, fixed-record baseline comparison, small export/native receipts and retry-safe paired-publication gates. No previous report or producer will be changed by this reviewer.

## Preparation and binary-adapter source review

Read `apply_fullname_code_only.R` and compared `asif_fullname_export.py` / `verify_fullname_binary.py` with their verified name/date predecessors. No additional static runtime defect was established in these adapters. The current preparation consumes the corrected screen; the original defective attempt remains archived and is not used for this release.

The apply script validates the screen's code/artifact hashes, copies every original `(a,b,stage)` forest edge, chooses a spanning forest from `accepted_full_name` pairs and adds those edges as stage 9. It appends `pre_fullname_kl_firm_id`, `fn_merge_applied`, `fn_build`; the panel schema grows from 245 to 248 variables. Original `nd_merge_applied` values remain row-specific prior references, with an explicit reference label; current date/code diagnostic flags and history summaries are refreshed. The founding-profile aggregation preserves unknown/mixed cases as diagnostics and does not reinstate a date veto.

Tiny fixtures executing the actual apply selector confirmed that only approved scoped edges enter the selected tree, while a guard-only pair remains unused. Actual profile expressions passed known/unknown/mixed-date aggregation fixtures. The unchanged independent binary mask-equivalence and business-corruption rejection fixtures passed, and the new Python adapters compile. No source data, RDS or binary build was loaded or executed by this reviewer.

The Python changes are confined to the new output/spec, 245-column source, three appended variables via the spec, authorized current/reference metadata fields, immediate prior ID and new graph-verifier path. Completed independent replay verifies old endpoints **and stages**, actual Stage 9 witnesses, scoped membership, source mapping/current merge flags, prior merge participation and the corrected guard network, binding the new spec/metadata and imported code. The separate byte reader checks original business spans and changed/appended metadata without using the assembly function for its value check.

Current binary-adapter SHA256 values:

- `scripts/asif_fullname_export.py`: `da34d1e858425739ae8c808a3633337cf8ca235a7141ecd1a9c8382ab9d94d0a`.
- `scripts/verify_fullname_binary.py`: `65c57311165b066247bff361467d660a6d262d7978a5ccbe1d80a2c6aaccc7bf`.

The initial screen/preparation attempt has been preserved as historical evidence. The correction reruns the actual screen and rebuilds metadata; it does not retrospectively relabel old computed outputs with new hashes. User reports that no initial ASIF binary export was ever built.

## Evidence and fresh CARD adapter review

The updated `export_fullname_evidence.R` authenticates original `raw_identity.rds`, writes a compact raw-name CSV and a record/name-index DTA covering all 3,977,347 source records, and performs complete numeric readback of that index. Original history/year/retention alignment is checked against the prior metadata. The manifest binds the CSV, index, screen/preparation receipts, complete support, witnesses, guards, mapping and selected bridges. The small evidence manifest now reports 11 whole-cell-verified DTA exports. This supplies independent raw-name/source scope without a financial-column scan.

Compared `match_fullname_card.R`, `verify_fullname_card.R`, `verify_fullname_card_scope.R` and the primary export/example adapters with their verified name/date predecessors. The CARD claim/candidate/stage/acceptance/payload core remains byte-identical. New roots, filenames and immediate-prior references are adapted to full-name output; no source-name/code matching policy or registry dictionary change is introduced.

The matcher rebuilds all current claims from retained raw aliases and complete-source code/year guards. Its immediate prior baseline is `output/asif_card_name_date_20261109`, using newly appended `pre_fullname_kl_firm_id`; existing `pre_name_date_kl_firm_id` keeps its older meaning. Record-level old statuses/endpoints are joined through the immediate prior ID, and release labels become `previous_name_date` / `fullname`. The comparison baseline is 735,691 matched / 37,204 ambiguous / 120,661 unmatched histories and 3,505,369 / 118,544 / 330,200 retained rows. Future changes must be interpreted on the unchanged 3,954,113-row universe because history denominators change.

The separately coded CARD resolver, synthetic multi-code checks and exact complete-source presence verifier are retained. Primary exports derive expected history counts from the new summary rather than hardcoding archived screen totals. Fresh matching/independent/scope, primary/extra exports, examples and policy fixture receipts are now PASS with current bound source.

Current reviewed source SHA256 values:

- Corrected screen: `67c2dc8d4cd8d741c406f9425d2c50ab8543e6728dfcd07c7ec4eb044137f4b3`.
- Complete guard helper: `fbeeea7df42725d797a43a0847c1561ad50144e5197074e6f8588c98f8ff6502`.
- Actual helper fixture script: `1654cc4c6ded50505a407cca0b06672ee55366b13762ee95383ec73e58df8bd8`.
- Fresh CARD matcher: `0e27938272f67fec869e0770481a19cfd70edc3b45622e95c59f43889969f21b`.

## Complete-universe independent graph review

Read `scripts/verify_fullname_graph.py`. It independently normalizes the raw-name CSV, aligns the all-record index to the old sealed metadata, reconstructs every target-related retained name membership and representative pair, and includes overlapping/guard-only edges in competition components. Its separate resolver computes scoped-only unions and checks the complete new source mapping, actual scoped bridge proofs, old undirected endpoints **with stages**, current merge flags and unchanged prior name/date participation flags.

The actual pure verifier fixtures passed, plus reviewer cases for invalid names, an empty universe and a mixed scoped/guard-only component. No full verifier was run by this reviewer. The current small receipt is PASS with 27,593 targets / 17,359 exact Stage 9 bridges, rebuilt full raw-name pair universe, complete-source competition and original forest stages preserved. Its code SHA matches the reviewed source. All 14 small bound inputs were independently rehashed; large inputs were not read or hashed. Corrected preparation's small receipt is PASS with current producer code. Source/spec/count checks reconcile 245 original columns plus three appended fields, 3,977,347 full / 3,954,113 retained rows and 891,402 / 876,197 histories.

- Verifier SHA256: `385f39dcf6b99ca71c763c75fba59819af40330f8f89e190f99f1a8f4818350c`.
- Current graph receipt SHA256: `20ff5595c8961dbb8d3359a201601919b0e6a538ac162c498bdcbde7fb1b634b`.
- Apply SHA256: `823716df0c9bca5beecaba1181b46f803bda2f0dab9b50091df42e986eebaf94`.
- Raw-name/evidence exporter SHA256: `10fa369778ee155838340be5c133ed35d3ba8acaa577a092a1fe4bde61bb2554`.

## Staged pairing, native and publication review

Read `prepare_fullname_card_delivery.py`, `seal_fullname_card.py`, `finalize_fullname_card.py`, `test_fullname_card_publication.py`, the installed-Stata launcher and `scripts/Stata/asif_card_fullname/00_master.do`. The current pairing adapter starts from the completed build/spec and graph receipt, authenticates recorded build inputs, computes both actual staged 248-variable ASIF file hashes/stamps and snapshots old navigation. It deliberately permits native checking while independent financial-byte readback is still running. The final sealer reconciles each captured file SHA to the later independent byte receipt by canonical **final** path. A tiny test executed that actual reconciliation block: mixed relative/absolute Windows path forms matched, and changed native-tested bytes rejected. `physical_path()` accepts exactly one staged/final path for each data file; actual function tests passed stage-only/final-only and rejected both/neither. This orthogonal native/readback arrangement does not authorize early publication.

The native master opens both actual staged ASIF files, checks complete/retained keys and history summaries, checks `fn_build`, explicitly renames panel ID/year before the CARD record merge, and verifies matching outcomes and complete-source entity/year uniqueness. The current primary CARD exporter now writes `expected_full_histories` from the corrected ASIF spec, resolving the initial draft's missing native macro before execution.

The finalizer retains the previously verified outer navigation/postcheck rollback wrapper, so verified dated files may remain after a pointer rollback while the old current pair is restored. Actual publisher fixtures passed mixed/all-final retries and unverified-final rejection; separate reviewer in-memory checks also covered the all-staged path. The two gate/recovery changes below are now implemented in new sidecars, preserving the frozen exporter and shared helpers.

## Issue 2: Independent byte gate permits an empty checker identity map

- **Status:** Resolved.
- **Severity:** Medium.
- **File:** `scripts/seal_fullname_card.py`, binary-receipt validation block.
- **Observed:** The initial new gate accepted only generic PASS/business-byte flags. The current version additionally requires `independent_metadata_readback` and iterates `verification_code_sha256`; an empty map still performs no code check and adds no checker to the sealed artifacts. The reviewer executed the actual current block against a tiny receipt with all flags true and `verification_code_sha256={}`; it passed.
- **Required closure:** Require the expected `scripts/verify_fullname_binary.py` identity and current digest, using normalized paths, before accepting/updating the checker map. Retain the independent-readback flags and source binding in the final gate. Add missing/empty-map and stale-checker negative fixtures. This belongs in the new sealer/finalizer and does not require changing the frozen running build/exporter.
- **Closure evidence:** `check_byte_checker()` now requires the canonical expected checker path and current hash before iterating the complete identity map. The actual fixture accepts the absolute expected identity and rejects missing, empty and stale maps. The reviewer executed the current fixture main with all file operations redirected to memory and separately applied the real checker function to the completed independent byte receipt; all passed. The final sealer also requires independent metadata readback and exact equality between native-captured panel hashes and later independent byte-output hashes. No frozen exporter or financial readback rerun was needed for this correction.

## Issue 3: Malformed live ASIF publication receipt prevents clean retry

- **Status:** Resolved.
- **Severity:** Medium.
- **Files:** `scripts/finalize_fullname_card.py`, call to `publish_panel()`; frozen `asif_fullname_export.py:156–172`.
- **Observed:** Both dated ASIF files are promoted before the publisher writes live `published.json` directly. If receipt writing is interrupted after a partial write, later calls try to parse the malformed live JSON and fail before recognizing the verified final-file state. The new finalizer currently calls the frozen publisher without recovery.
- **Reviewer reproduction:** Executed the actual publisher against an in-memory all-final state with both correct digests and a truncated live receipt. It raised `JSONDecodeError` on retry. The corresponding staged/mixed/final states with no malformed receipt passed. Old navigation remains untouched, but delivery cannot resume cleanly.
- **Required closure:** In the separately bound new finalizer, recover only malformed generated receipts after authenticating **both** final data digests, preserve the malformed bytes in a hash-named diagnostic, stage/read back an atomic replacement, then call the unchanged publisher. The existing frozen recovery helper can be reused. Valid-but-inconsistent receipts and unverified finals must reject. Add successful malformed-receipt recovery, unverified-final rejection and valid-inconsistent rejection fixtures. No ASIF rebuild, CARD rerun or old producer edit is needed.
- **Closure evidence:** The production finalizer now calls the unchanged `recover_publication_receipt()` before the frozen `publish_panel()`. Recovery authenticates both finals, preserves malformed bytes and stages/readbacks an atomic repair. Current fixtures pass verified-malformed recovery plus clean retry, bad-final rejection and valid-inconsistent rejection. The reviewer executed these actual fixture paths in memory along with three dataset states, all seven pointer/postcheck failure positions and UTF-8/LF/CRLF rollback/retry. The current fixture receipt binds the sealer, finalizer, frozen recovery/transaction helper, exporter and both independent verifier scripts.

## Fresh CARD result and latest dependency review

The completed result has **876,197 retained histories**: 740,971 matched / 14,796 ambiguous / 120,430 unmatched. Corresponding retained observations are **3,570,360 / 54,070 / 329,683**, totaling the unchanged 3,954,113. Against the immediate prior name/date baseline, fixed-record gains are 65,283, losses 292 and net matched-row gain **64,991** (3,505,369 → 3,570,360). Another 188 rows remain matched but change entity. Shared entities number 7,024. Main independent/payload/loss, scope and export receipts are PASS with current code. History-count differences are not identical-firm recoveries.

The completed ASIF build and independent byte-readback receipts are PASS. They bind the unchanged exporter/helpers, corrected spec/metadata and expected independent checker; the source full-file SHA is the prior verified name/date panel's digest. Native-captured file hashes match both completed byte-output hashes by canonical final path, and current filesystem identities/stamps match the captured immutable files. The reviewer did not read or hash the staged ASIF datasets.

Read `document_fullname_release.py`. Its source correctly labels Stage 9 scope/no date-phone-code veto, all-witness competition guards, immediate versus older ID references, three new flags, unchanged CARD policy/dictionary, fixed-row gains/losses and changed history denominators. Its fresh reproduction sequence includes the evidence export, independent graph/binary checks, fresh CARD verification/exports/loss/tests/example writer, staged pairing/native, R gates, publication fixtures and final seals. Guide preparation writes only the new output guides; current project-status documentation is updated only in the adopted branch after checking adoption pointers and ASIF identities.

The current native paths agree with the preparer's `.partial.dta` derivation and final sealer's canonical final-path reconciliation. Expected full-history count is generated from the corrected spec. No additional path or rollback dependency defect was established; Issues 2/3 and their current fixtures are closed.

## Final runtime verification and freeze

The actual native receipt is **PASS / exit 0**, with one standalone `ALL FULLNAME ASIF CARD CHECKS PASSED` and a unique closed-log marker at **2026-11-10 14:04:36 +08:00**. Closure lies within the actual recorded fresh run interval. The reviewer checked the small native log/receipt and every tested-input hash; the native master/launcher, pairing, matching/export receipts, expectations and invocation remain unchanged. Both staged ASIF key/history checks, all retained CARD record-ID/year/firm-ID joins and registry complete-source sharing checks completed. No Stata run was launched by this reviewer.

The CARD independent receipt covers all 3,954,113 retained rows / 876,197 histories / 908,929 registry entities. Matching, independent, scope, fixtures, examples and both export receipts are PASS with current bound source. There are **23 primary CARD tables + 2 loss tables**, in addition to the **11 ASIF evidence tables**. The R gate manifest is PASS with **143 entries**: all 65 small entries were independently rehashed; its 78 larger entries were not read or rehashed by this reviewer. Original navigation bytes still match all three preserved backups, and no current adoption existed at freeze.

All three findings are resolved: one High competition-guard defect and two Medium publication defects. Corrected scientific outputs were not reused from the initial attempt. Final delivery sealing must bind this report and the current receipts before the main worker performs the authorized paired adoption. No additional scientific/data rerun is required by this review.

Final reviewed source SHA256 values:

- `scripts/seal_fullname_card.py`: `d21f54f3115715e28cf374077835c7572cec7e6ced9ccdf182ce0bea5e9b1caf`.
- `scripts/finalize_fullname_card.py`: `0f2a384d08200b76676995377c3b58605f6e63612bf310a52d60c0fcc10ab2c8`.
- `scripts/test_fullname_card_publication.py`: `b59df9b20111aefb277207447b1a01bb053c1cf34c44e7f323fb35577da08c88`.
- `scripts/document_fullname_release.py`: `46bbb150f876743bc2b7e189abbbf19b4a82e9ecec347705ce9208072fece92e`.

Small receipt/artifact SHA256 values at freeze:

- ASIF `export_verified.json`: `86011316554b900605cada7001b7e39e25dcd762fcb8d3821f37e5c184c7f0a2`.
- CARD `r_gates_verified.json`: `de8065787f1481fbe2942a919044821f630c142b240f418a8d3ea19c0cefd88b`.
- CARD `native_exit.json`: `9713811d3db1965b92254512a762d636698f19f12632054305ac73a5fcf9fda9`.
- CARD `publication_fixtures_verified.json`: `a87fdde4cb8a55aadb7b599edc03aa4a0cb993558aba575c59d35697c0500ce1`.
- CARD `README.md`: `70214d5445cc29b6520521863af014e180c77b50ae9e28a4f380e1e8744ca158`.
