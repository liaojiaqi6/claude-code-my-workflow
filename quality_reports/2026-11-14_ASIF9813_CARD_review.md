# R Code Review: ASIF9813–CARD implementation
**Date:** 2026-11-14  
**Reviewer:** r-reviewer agent  
**Status:** FINAL — approved for publication of the independently verified staged release. Source review, bounded fixtures, production byte/payload verification and actual native Stata validation are complete. This report is frozen for the publisher's review-hash binding.

## Summary
- **Total issues:** 5 (two Critical resolved, one Medium resolved, two Low open; detailed below)
- **Critical:** 2 resolved
- **High:** 0
- **Medium:** 1 resolved
- **Low:** 2 open
- **Open Critical/High/Medium:** 0 / 0 / 0
- **Score:** 92 / 100
- **Decision:** PASS. Two Low documentation/layout findings remain; both Critical serialization defects and the Medium provenance defect are resolved. The score is a manual engineering assessment, with eight maintainability points withheld for missing interface contracts and wrapper structure/readability; it is not output from the paper's LaTeX scoring tool.
- **Verified staged output:** `Data/ASIF9813_CARD_20261114.partial.dta`, 12,968,725,171 bytes, 3,977,588 rows, 224 variables (204 original + 20 appended). Build, independent readback and native data seal agree on SHA-256 `90d377766c27ff602027a72e77190a80c5762a47d47a86b0aa220d1c70ebd049`. Hashes were compared between main-worker receipts, not recomputed by this reviewer.

## Scope and review plan

This report is the reviewer's only writable file. No source, old report, data, release, pointer, or other worker's file was changed. The reviewer has not run production preparation, matching, export, large data scans, or data/artifact hashing.

1. Read the new preparation, engine, run, forthcoming verification/export, and `scripts/asif_card/raw9813*.py` sources end-to-end.
2. Compare the marked core with `scripts/asif_card/stage2_card/engine.R`; assess only necessary GY adaptation and concrete regressions, preserving the accepted core.
3. Run bounded in-memory adversarial fixtures and syntax checks; inspect small receipts produced by the main worker.
4. Review preservation of all 3,977,588 rows, 204 original variables, original row bytes and headers, characteristics, long strings, and value labels; verify unresolved rows receive no CARD endpoint/payload.
5. Reconcile open findings against revised source and evidence before assigning a final score. Final approval requires score >=80 and Open Critical/High/Medium = 0, with evidence complete.

The requested `.Codex/rules/r-code-conventions.md` is absent. The repository's existing equivalent, `.claude/rules/r-code-conventions.md`, was read in full. Figures, simulation seeds inside replications, estimators/standard errors, and Quarto slide dependencies are not applicable to this deterministic matching task. A helper module need not set another random seed or write every temporary working table.

## Reviewed source and bounded evidence

- `scripts/R/match_asif9813_card_prepare.R` (57 lines): full source read. GY is authoritative; no row restriction, SZ/KL bridge, or cross-year rebuilding. Historical aliases derive from every row. Distinct firm-years are computed separately from source rows.
- `scripts/R/match_asif9813_card_engine.R` (138 lines): full source read. Marked scientific core independently compared as text; the sole substantive difference is `sum(links$retained_rows)==3954113L` becoming `sum(links$retained_rows)==nrow(p)`. Input/output adapters are outside that block.
- `scripts/R/match_asif9813_card_run.R` (57 lines): full source read. Four frozen registry inputs use configured scientific MD5 pins and archived-path resolution. Named returned artifacts and raw/summary results are saved. Run, engine, helpers and resolver are included in the run's code receipt. No production execution by reviewer.
- Supporting deterministic key, exact-name, temporal, municipality and path-resolution helpers inspected read-only. Accepted canonical registry population assertions remain 908,929 entities / 920,945 source IDs.
- R 4.5.2 syntax checks passed for all three new R files.
- Tiny engine fixtures used four synthetic entities and at most three ASIF rows. Only the two production registry-size assertions were removed **in memory**; disk source and scientific matching core were unchanged. The fixtures exercised actual shared helpers and actual new engine logic.
- Fixture PASS: two 2001 rows for one GY produce mask 8 rather than erroneous mask 16, permitting a separate 2002 claimant and preserving all three row links.
- Fixture PASS: same-year claimants to one registry entity are blocked, with absent selected endpoints.
- Fixture PASS: a strong code claimant blocks an overlapping former-name claimant.
- Fixture PASS: same-record name/code evidence refines a two-code history to the supported entity.
- Fixture PASS: former full-name alias matching, ambiguous-payload blocking, and no-candidate unmatched handling.
- Additional fixture PASS: normalized name/location, province and name-only fallbacks; unresolved multi-code reservations block overlapping name claims; an alias on a later duplicate-year row still participates; source `p` and `rf` remain unchanged; organization-code placeholders are rejected.
- Main-worker small receipts inspected: `profile.json`, `prepared_verified.json`, `core_equivalence.json`. They report 3,977,588 rows / 917,404 GY firms / 3,977,351 distinct GY-years / 237 repeated GY-year groups. These are receipt observations, not an independent production-data recount. The source checksum was read from the receipt, not recomputed.
- `scripts/R/match_asif9813_card_export.R` (60 lines): full source read and syntax check passed. Every review export gets full readback in the main worker; append metadata are one row per ordered firm, with a separate ordered source-row map. Source variables never pass through the export cleaner. Registry export character fields deliberately normalize missing values and trailing ASCII spaces; the original source remains byte-preserved.
- `scripts/R/match_asif9813_card_verify.R` (172 lines): full source read and syntax check passed. Rebuilds code/joint/name/location candidate universes, uses a separate stage resolver, verifies protected claims/holder/sibling checks, reconstructs status/reasons, compares accepted payload fields against frozen entities, checks unique-year presence and aligns every row link. This reviewer executed only the parsed `pair_proof()` and `resolve()` definitions against 100 tiny synthetic claim networks; decisions, accepted pairs, candidate pairs, holder and sibling checks agreed with the production resolver in every case.
- `scripts/asif_card/raw9813_io.py` (185 lines): full source read; Python AST parse passed. The append design preserves original descriptor prefixes, sort keys, characteristics, data-row bytes, original GSO objects and complete value-label/footer contents. Only the global variable count/map offsets change; appended row pointers and GSO IDs shift by the original variable count.
- Writer fixture PASS: executed the actual `build()` function through a virtual filesystem containing three source rows, 204 original variables, four original strLs, a nonempty synthetic characteristics block, numeric value labels and two appended strLs. No on-disk fixture, production input, subprocess or output was used. Compared all original row bytes, descriptor prefixes, characteristics, value labels and GSO objects; all preserved exactly. Repeated/missing/cross-column references and the new +204 GSO variable IDs passed. An independent pandas decoder recovered all original and appended values in source-row order. Column collisions, auxiliary characteristics and auxiliary value labels were correctly rejected. The synthetic characteristics block was byte-preservation-tested; semantic validation of the real source characteristics remains the main worker's native Stata check.
- strL pointer interpretation was cross-checked against the [pandas primary implementation](https://github.com/pandas-dev/pandas/blob/v2.3.3/pandas/io/stata.py#L2823): version 118 uses a two-byte variable component in row references and four/eight-byte variable/observation components in GSO headers. The writer shifts the variable component consistently in both places.
- `matching_verified.rds` is a small main-worker receipt: passed=TRUE, 12 code inputs, five data inputs and 20 result artifacts. Inspected names/counts without rehashing or loading production tables. Reported categories reconcile: matched 773,210 firms / 3,556,559 rows; ambiguous 36,075 / 126,114; unmatched 108,119 / 294,915. Totals equal 917,404 firms / 3,977,588 rows. These are reported coverage, not an independent production recount.
- Main-worker `independent_verified.json` now reports PASS for candidate/decision replay, frozen payload equality and unique-year masks (3,977,588 rows / 917,404 firms). `exports_verified.json` contains 17 completed Stata readback entries, including all 3,977,588 row links, 917,404 firm records, 130,010 ambiguous candidate rows, 20 append fields and the two-column source-row map. `append_inputs_verified.json` reports passed=TRUE and pins the source/metadata/map inputs. Only these small receipts were read; the reviewer did not repeat their production scans or hashes.
- `scripts/R/match_asif9813_registration_screen.R` (65 lines): full source read and syntax check passed. Screen-only results go to a separate subdirectory. Positive evidence requires an exact format-valid registration key and either a same-ASIF-row current/former full name against that supplier ID or a same-ASIF-row province/founding-year/month agreement with the same raw registry record. Existing baseline links are only owners/guards, not replacement targets. Candidate entities must lie within any protected code claims for the focal firm. Production temporal/payload/holder/sibling guards are reused. `registration_screen/summary.json` reports 3,630 recoverable firms / 31,510 rows from 4,724 supported firms; these have not yet been adopted by reviewed code. The three support-route firm counts overlap and must not be added as distinct-firm totals.
- Registration fixture PASS: actual parsed screen transformations on tiny tables verified both proof routes, rejection of registration-only/mismatched-month evidence, no combining registration/name/date across ASIF rows, strong-code containment, protection of overlapping baseline owners, simultaneous sibling conflicts and payload ambiguity.
- `scripts/asif_card/raw9813_verify.py` (105 lines), `scripts/R/match_asif9813_io_fixture.R` (18 lines), `scripts/Stata/asif9813_card/00_master.do` (66 lines) and `scripts/asif_card/run_raw9813_native.ps1` (33 lines) read end-to-end. The launcher actually starts native Stata hidden, pins its tested script/launcher/invocation, requires a fresh log with a standalone PASS marker and normal log close, and does not rely on the process exit code alone.
- Reviewer independently executed `verify()` read-only on the main worker's bounded three-row fixture; it passed. In-memory corruptions of an original cell, a characteristic, an original strL payload and an appended strL payload were all rejected. No production file was read or hashed by these tests.
- **Superseding native evidence:** `io_fixture/native_fixture_prepare.json` reports PASS, but `native_fixture_verify.json` reports **passed=FALSE**, despite process exit code 0. The native log reports `r(688)` when opening the enriched fixture: strL obs/var values are unexpected. Byte/pointer/hash and pandas fixture passes above therefore do **not** establish native Stata validity. Issue 4 identifies the missing GSO ordering constraint. Failed fixture/receipts remain preserved.
- Official format evidence read locally: `D:/Stata16SE Win64/Stata/ado/base/d/dta.sthlp`, section 5.11.2, lines 1599–1602. It requires ascending variables for observation 1, then ascending variables for observation 2, etc. This is lexicographic `(observation, variable)` order, not a source-GSO block followed by a metadata-GSO block.
- **Corrected writer/verifier evidence:** revised `raw9813_io.py` (199 lines) validates each input GSO stream's strict `(o,v)` order, stream-merges source and shifted auxiliary objects and separately hashes original source bytes. Revised `raw9813_verify.py` (108 lines) compares original keyed object contents and validates order through its object iterator. Both revised files were read end-to-end and parsed. Reviewer read-only regression: the revised verifier rejects the preserved original failed fixture specifically for bad observation/variable order and accepts `io_fixture/attempt2/enriched_fixture.partial.dta`. Main-worker `io_fixture/attempt2/fixture_verified.json` and `native_fixture_verify.json` both report PASS; native log/receipt bind the unchanged Stata test script. The failed first attempt remains preserved. Issue 4 is resolved.
- `scripts/R/match_asif9813_registration_finalize.R` (182 lines) and `match_asif9813_final_export.R` (61 lines) read end-to-end; R syntax checks passed. The finalizer verifies every frozen baseline input/artifact/code digest and screen artifact/code digest, checks raw supplier IDs against canonical alias entities, reconstructs positive proof, extracts only tested independent resolver definitions, and compares screen decisions/holder/sibling evidence before adoption. It keeps all baseline accepted endpoint/stage/reason/registry fields identical, recomputes sharing and ownership, verifies all final payload fields, and writes only the new `final/` child. This closes Issue 3. Bounded execution of the actual child-update expressions on four synthetic GY firms/five source rows passed baseline-column preservation, repeated-row retention, recovered payload attachment, sharing updates and missing unresolved endpoints; only the two production population assertions were parameterized in memory.
- Main-worker `final/matching_verified.rds` reports PASS and binds 15 code entries, 36 input entries and 22 result artifacts. `final/independent_verified.json` reports successful registration proof/decision replay, canonical payload checks, source-year ownership and unchanged baseline accepted endpoints. Final reported coverage reconciles exactly: **776,840 matched firms / 3,588,069 rows; 32,628 ambiguous / 95,221; 107,936 unmatched / 294,298**. Recoveries are **3,630 firms / 31,510 rows**, with 917,404 total firms / 3,977,588 total rows. Only small receipts were read.
- `scripts/asif_card/run_raw9813_final_native.ps1` (55 lines) read end-to-end and PowerShell parse passed. It binds the actual staged binary's SHA to the independent binary proof, binds that proof, expected-count script and final presence ledger, checks stable binary size/mtime and dependency hashes across native execution, and retains the fresh-log/PASS/normal-close checks. Reviewer did not run this production launcher or hash its dataset.
- **Final first-use revision:** `raw9813_io.py` (219 lines) and `raw9813_verify.py` (128 lines) read end-to-end and Python AST checks passed. The writer now assigns auxiliary objects to the first actual expanded source-row/physical-column occurrence, including shared cross-column objects, while keeping every original pointer/object unchanged. The verifier derives physical first use from output cells, compares metadata/output payload kind and hash, checks consistent object mapping and complete object cardinalities, and validates global order. Reviewer independently verified the three-row `[2,1,2]` map in `io_fixture/attempt3_shuffled/`; its Python receipt and actual native Stata receipt both PASS. An in-memory negative case kept all payloads intact and GSOs sorted but moved an object's defining pointer forward; the verifier rejected it specifically for not being defined at its first actual cell. Issue 5 is resolved. Earlier shift-only fixture claims are superseded by this final rule.
- Final README read in full: correctly distinguishes authoritative GY IDs from internal numeric IDs, the frozen baseline from the final child, accepted endpoints from candidate payloads, current registry status from historical annual status, and matching from exit analysis. Counts and methods agree with reviewed code/receipts. `final/exports_verified.json` now reports all **18** completed readbacks, including 3,630 recovered firms, all 3,977,588 source-row links/map rows and 917,404 metadata/firm rows. Counts independently reconciled using these small JSON receipts only.
- `final/binary_built.json` reports a completed frozen writer run: 3,977,588 rows, 204 source variables plus 20 appended fields, 119,640 characteristic bytes, four original strL variables, original source SHA matching the preparation receipt, and a staged enriched-file SHA. This is build evidence only; independent production readback and native validation are still required. No reviewer production scan/hash was run.
- **Completed production gates:** `final/binary_verified.json` reports PASS for every original row/storage byte, source descriptors/characteristics/long strings/value labels, every appended registry value and GY alignment. Its source SHA agrees with preparation and append-input receipts; its output SHA agrees with the build. The writer SHA in the build agrees with the successful shuffled first-use fixture's writer SHA. The actual production append contains zero new GSO objects; the generic nonempty appended-strL path is covered by the native shuffled fixture and independent negative regression. The four original source strL variables remain preserved.
- **Actual native main PASS:** `final/native_main.json` reports passed=TRUE, exit_code=0, execution 15:23:28–15:25:14 +08:00; `stata_main.log` closes at 15:25:12 with the standalone success marker. The native data seal binds the exact staged SHA above, `binary_verified.json`, `stata_expected.do` and `registry_source_years.dta`, as well as the Stata master, launcher and invocation. The completed log confirms 917,404 GY firms / 3,977,588 source rows, all three final status counts, row/GY consistency, blank unresolved endpoints/status/approval date, within-firm status consistency and both firm-year and entity-year uniqueness of the presence ledger. Expected-count macros independently reconciled against the final small JSON summary.
- `scripts/asif_card/publish_raw9813.py` (72 lines) read end-to-end and Python AST parse passed. It requires this review score >=80 and zero Open Critical/High/Medium findings; checks all four completed gates; reauthenticates binary/native code, native dependencies and log; reconciles the staged SHA across build/readback/native; checks source-input stamps; confines publication to `Data/`; refuses an existing target; and renames the staged file while checking stable file identity/size/mtime. It binds the final report and delivery proofs in a new receipt. **The reviewer did not execute the publisher.** Publication/packaging is the main worker's authorized action; no new review permission is required.

## Issues

### Issue 1: Document the new adapter and registry loader contracts
- **File:** `scripts/R/match_asif9813_card_engine.R:5`; `scripts/R/match_asif9813_card_run.R:20`; `scripts/R/match_asif9813_card_export.R:9`; `scripts/R/match_asif9813_card_verify.R:72`
- **Category:** Functions
- **Severity:** Low
- **Status:** Open; documentation only, outside the accepted scientific core.
- **Current:**
  ```r
  run_gy_card_engine <- function(p, entities, org, rf, raw) {
  ```
  ```r
  load_registry<-function(path) {
  ```
- **Proposed fix:**
  ```r
  #' Match complete authoritative GY histories to the frozen CARD registry.
  #' @param p Identity rows with unique record_id and one firm_id per gy_id;
  #'   repeated firm-years are allowed and every observed alias is retained.
  #' @param entities Canonical registry entities and payload-ambiguity flags.
  #' @param org Validated historical organization-code/entity aliases.
  #' @param rf Current and former full-name aliases with source-record IDs.
  #' @param raw Frozen registry source records and observed locations.
  #' @return Named list of firm links, source-row links, candidates and guards.
  run_gy_card_engine <- function(p, entities, org, rf, raw) {
    # Existing implementation, including the accepted core, stays intact.
  }

  #' Load one frozen registry input after checking its scientific checksum.
  #' @param path Historical repository-relative registry input path.
  #' @return Registry object read from its resolved, checksum-pinned file.
  load_registry <- function(path) {
    # Existing loader body.
  }
  ```
- **Rationale:** These non-trivial new interfaces should explicitly state GY/row and registry contracts. This is particularly useful because duplicate firm-years are now permitted while the earlier accepted engine required unique history-years. Also document `checked()`, `pair_proof()` and `resolve()`, and prefer names such as `load_export_artifact()`, `write_checked_export()` and `resolve_stage_independently()` for new helpers. Address this in a later implementation revision: even documentation edits change source hashes and therefore require the relevant receipt chain to be refreshed. No scientific-core change is requested.

### Issue 2: Give new wrappers explicit sections, I/O headers and readable statements
- **File:** `scripts/R/match_asif9813_card_prepare.R:5`; `scripts/R/match_asif9813_card_run.R:1`
- **Category:** Structure
- **Severity:** Low
- **Status:** Open; applies to new wrapper code, not a request to restyle the accepted core.
- **Current:**
  ```r
  suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite);library(digest)})
  set.seed(20261114);setDTthreads(4L)
  ```
  ```r
  # Title: Fresh CARD matching over all authoritative GY firm histories
  # Author: Jiaqi Liao / Codex, 2026-11-14
  # No ASIF restriction, KL-ID inheritance or change to the frozen November 10 pair.
  ```
- **Proposed fix:**
  ```r
  # Purpose: Match all authoritative GY histories while preserving source rows.
  # Inputs: Prepared GY identity rows and checksum-pinned registry dictionaries.
  # Outputs: Firm/row links, candidate/guard ledgers, summaries and run receipt.

  # 0. Setup ---------------------------------------------------------------
  suppressPackageStartupMessages({
    library(data.table)
    library(haven)     # Preparation entry point only.
    library(jsonlite)
    library(digest)    # Preparation entry point only.
  })
  set.seed(20261114)
  setDTthreads(4L)

  # 1. Authenticate and load inputs -----------------------------------------
  # 2. Build identities or run matching -------------------------------------
  # 3. Validate and export artifacts ----------------------------------------
  ```
- **Rationale:** The preparation file lacks numbered top-level sections, and the run header omits explicit inputs/outputs. Compressed statements and non-mathematical lines over 100 characters make future review harder. Apply two-space indentation and readable line breaks to new adapter/wrapper code; avoid changing the protected core for cosmetic reasons. Existing sparse section-level `message()` calls are acceptable; there is no non-debugging `cat()`/`print()` or per-replication output.

### Issue 3: Authenticate every registration-screen input against the frozen baseline
- **File:** `scripts/R/match_asif9813_registration_screen.R:17`; `scripts/R/match_asif9813_registration_screen.R:21`; `scripts/R/match_asif9813_registration_screen.R:60`
- **Category:** Reproducibility
- **Severity:** Medium
- **Status:** Resolved by `match_asif9813_registration_finalize.R:16`–`:80` and `final/matching_verified.rds` / `final/independent_verified.json`. Baseline inputs/helpers and screen artifacts/code are authenticated, positive proof is reconstructed and decisions/holder/sibling checks are replayed independently before adoption. The completed screen producer remains frozen.
- **Current:**
  ```r
  p<-readRDS(file.path(base,'source_identity.rds'))
  raw<-readRDS(resolve_matching_path('output/asif_card_missing_establishment_20261108/registry_source_records.rds',cfg))
  rf<-readRDS(resolve_matching_path('output/asif_card_missing_establishment_20261108/registry_full_name_aliases.rds',cfg))
  entities<-readRDS(resolve_matching_path('output/asif_card_missing_establishment_20261108/registry_entities.rds',cfg))
  org<-readRDS(resolve_matching_path('output/asif_card_missing_establishment_20261108/registry_org_aliases.rds',cfg))
  ```
  ```r
  saveRDS(list(passed=TRUE,baseline_matching_md5=tools::md5sum(file.path(base,'matching_verified.rds')),
    code_md5=tools::md5sum('scripts/R/match_asif9813_registration_screen.R'),
    artifact_md5=tools::md5sum(file.path(out,paste0(c(names(result),'summary'),'.rds')))),
    file.path(out,'screen_verified.rds'))
  ```
- **Proposed fix:** Authenticate these five resolved paths against the baseline receipt and bind the screen's helpers as well as its own source. With the producer frozen, do this in the forthcoming independent screen verifier and independently rebuild its proof/candidates/decisions before adopting additions.
  ```r
  # `used_paths` contains source_identity plus the four resolved registry paths.
  expected <- seal$input_md5[used_paths]
  stopifnot(length(expected) == length(used_paths), !anyNA(expected))
  stopifnot(identical(expected, tools::md5sum(used_paths)))
  stopifnot(identical(seal$code_md5,
                     tools::md5sum(names(seal$code_md5))))

  # Rebuild same-record proof and independently resolve all screen candidates.
  # Only then record an independent receipt that binds these input hashes,
  # the screen receipt, verifier/helper source and all adopted screen artifacts.
  ```
- **Rationale:** The baseline authenticates all registry/source inputs, but this new positive-match path directly rereads five of them and records no corresponding input digest. A changed or stale identity/date/registration field could therefore produce a passing screen receipt that is not tied to the accepted baseline input versions. A baseline receipt's own digest alone does not authenticate files consumed later. This is an audit/reproducibility defect in the new screen, not evidence that the actual immutable inputs were changed. No production baseline match is affected while the results remain screen-only.

### Issue 4: Blockwise strL append violates native Stata's required GSO order
- **File:** `scripts/asif_card/raw9813_io.py:160`; `scripts/asif_card/raw9813_verify.py:78`
- **Category:** Domain
- **Severity:** Critical
- **Status:** Resolved. Current `raw9813_io.py:108`/`:191` validate/merge GSO order; current `raw9813_verify.py:99` compares original objects by key. Reviewer regression and successful native second/shuffled-third fixtures confirm the fix.
- **Current (original failing version, preserved here as the finding):**
  ```python
  stream_copy(src,writer,source['strls_length'],source_hash)
  # ...
  for v,o,kind,payload in iter_gso(meta_path,meta):
      writer.write(struct.pack('<3sIQBI',b'GSO',v+source['k'],o,kind,len(payload)))
      writer.write(payload)
  ```
  ```python
  equal_ranges(source_path,source['strls_start'],target_path,
               out['strls_start'],source['strls_length'])
  ```
- **Proposed fix:** Stream-merge unchanged source GSOs with variable-shifted auxiliary GSOs in `(o,v)` order. Preserve every source GSO key/type/payload, source row pointer, header characteristic and value-label body. Hash the original file independently of the output GSO traversal. Replace the verifier's contiguous-source-prefix assumption with keyed or filtered-stream original-object equality and strict global GSO-order validation.
  ```python
  from heapq import merge

  def rebased_objects():
      for v, o, kind, payload in iter_gso(meta_path, meta):
          new = pointer_map[(o << 16) | v]  # First-use map from Issue 5.
          yield new % 65536, new >> 16, kind, payload

  auxiliary = sorted(rebased_objects(), key=lambda item: (item[1], item[0]))
  previous = None
  for v, o, kind, payload in merge(
      iter_gso(SOURCE, source), auxiliary,
      key=lambda item: (item[1], item[0]),
  ):
      key = (o, v)
      require(previous is None or previous < key, 'Nonascending/duplicate GSO')
      writer.write(struct.pack('<3sIQBI', b'GSO', v, o, kind, len(payload)))
      writer.write(payload)
      previous = key
  ```
  The same strict order condition must be checked by the independent verifier. Validate each input stream's order before trusting a streaming merge; compare original objects without renumbering their keys. Run a fresh native fixture against corrected output and preserve the failed fixture and receipt.
- **Rationale:** Actual fixture source keys `(o,v)=(1,2),(2,2)` followed by appended keys `(1,8),(1,10)` are out of order. Native Stata rejects the enriched file with `r(688)` even though every stored value and object hash is preserved and permissive decoders accept it. The local official Stata 118 specification, section 5.11.2, mandates order by observation then variable. Output byte equality alone cannot establish a valid Stata serialization. Large production writing must remain unapproved until this is fixed and native verification passes.

### Issue 5: Shift-only auxiliary references can point forward in expanded source order
- **File:** `scripts/asif_card/raw9813_io.py:153` (original shift-only version; current first-use mapping at lines 145–171); `scripts/asif_card/raw9813_verify.py:84` (current independent first-use check)
- **Category:** Domain
- **Severity:** Critical
- **Status:** Resolved. Main worker identified the remaining format constraint from the official specification before production writing. Reviewer read the final patch and independently validated positive/negative bounded evidence; native `io_fixture/attempt3_shuffled/native_fixture_verify.json` PASS.
- **Current (original shift-only implementation):**
  ```python
  v = pointers & np.uint64(65535)
  extra[name] = (pointers & np.uint64(0xffffffffffff0000)) | np.where(
      pointers == 0, 0, v + source['k']
  ).astype('uint64')
  ```
- **Proposed fix (implemented by the main worker):** Determine the first actual use of each metadata object in expanded source-row order, including physical column order across all appended strL fields. Rebase every occurrence and its emitted GSO to that key; then merge globally by `(o,v)`.
  ```python
  # In actual source-row and appended physical-column order:
  if old_pointer and old_pointer not in pointer_map:
      new_row = source_row_index + 1
      new_column = source['k'] + metadata_column_index + 1
      pointer_map[old_pointer] = (new_row << 16) | new_column
  # Translate each appended pointer through pointer_map, preserving zero.
  # Emit its original kind/payload under the translated key.
  ```
  The implemented version computes first indices per chunk with NumPy and retains a global mapping across chunks. The verifier computes first physical cells independently, compares kind/payload hashes rather than expecting unchanged auxiliary observation IDs, and checks one consistent complete metadata-object mapping. Source pointers and original GSO contents stay unchanged.
- **Rationale:** Auxiliary metadata are in sorted GY order, whereas source rows can start with firm 2 and later contain firm 1. Reusing a metadata observation component may therefore create a forward reference even after globally sorting GSOs. Official installed Stata 118 documentation section 5.11.1 explicitly requires an object to be defined at its first actual cell; subsequent references may only point backward. The corrected shuffled/repeated map and a payload-preserving forward-pointer negative fixture establish this separate constraint.

## Acceptance and limits

All required review evidence is complete. Approval covers the reviewed implementation and exact staged binary identified in the Summary. The main worker may publish that binary using the reviewed publisher; this reviewer has not performed or attested a subsequent rename/delivery receipt.

The final child `output/asif9813_card_20261114/final/` is the delivery lineage; the baseline, failed fixture, passed fixtures and older November 10 release are preserved. Reviewed code neither adopts current-data pointers nor reruns exit regressions. The reviewer inspected source, small ledgers/receipts and bounded fixtures only, and relies on the authenticated main-worker production readback/native receipts for the complete dataset. It did not repeat large scans or hashes. Source identity SHA reported consistently by the preparation/build/readback chain is `7be7c7aa4e0dc52c696fd2d4e3742bc8d06ab7d0d116642979aa40719d24dbf0`.

Low findings should be addressed in a future implementation revision with a refreshed code/receipt chain; editing frozen producers for cosmetic reasons after this approval would invalidate their source bindings.

## Checklist Summary
| Category | Pass | Issues |
|----------|------|--------|
| Structure & Header | No | 1 Low |
| Console Output | Yes | 0 |
| Reproducibility | Yes | 1 Medium resolved |
| Functions | No | 1 Low |
| Domain Correctness | Yes | 2 Critical resolved |
| Figures | N/A | 0 |
| RDS Pattern | Yes | 0 |
| Comments | Yes | 0 |
| Error Handling | Yes; order guard rejects old failed fixture, native launcher catches Stata errors despite exit code 0 | 0 additional |
| Polish | No; included in Issue 2 | 0 additional |
