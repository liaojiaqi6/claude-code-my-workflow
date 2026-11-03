# Bounded Functional Review: ASIF Manual Identity Corrections
**Date:** 2026-11-03
**Reviewer:** r-reviewer agent

## Summary
- **Total issues identified:** 1 (resolved)
- **Total open issues:** 0
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 0

Score: 96/100
Open critical/high findings: 0
Decision: APPROVED

The reported merge-evidence defect is resolved in the reviewed code. The establishment-conflict filter runs before union-find, excluded evidence is persisted, and the verifier independently checks the predicate and the five reported pairs. The split-trigger source assignment also vetoes alternative strongly supported identities. The latest build receipt reports successful verification of all output bytes and matches the current decision counts and writer/helper/spec hashes. This approves the bounded functional code review and corrected rule; main's independent verifier, native Stata checks, and final gate remain pending before delivery.

## Scope and method

Read the existing plan `quality_reports/plans/2026-11-03_asif_manual_identity.md` and these scripts end-to-end:

- `scripts/R/asif_identity_manual_inspect.R`
- `scripts/R/asif_identity_manual_decide.R` (initial version and revised 298-line version)
- `scripts/Stata/asif_identity_manual/00_master.do`
- `scripts/Stata/asif_identity_manual/Untitled_user_original.do`
- `scripts/asif_identity_manual_build.py`
- `scripts/R/asif_identity_manual_verify.R` (including revised conflict checks)
- `scripts/R/asif_identity_manual_finalize.R`
- `scripts/Stata/asif_identity_manual/verify.do` and updated master stage dispatch

Also read the writer's layout helper and the existing candidate-witness assessment to establish storage restrictions and the corroboration rule. Used only existing decision artifacts, cached candidate witnesses, small affected histories, and existing logs. No raw-data scans or production runs were initiated. No production code/data was edited. Only this report is owned by the reviewer. Main implementation remains responsible for the final build, physical-output verification, and native Stata checks.

The requested `.Codex/rules/r-code-conventions.md` is absent; `.claude/rules/r-code-conventions.md` was found and read instead. Cosmetic issues are excluded at the user's explicit request. Figure and estimator checks are not applicable to these identity-processing scripts.

## Issues

### Issue 1 (resolved): Name/phone merges accepted contradictory establishment evidence
- **File:** Original finding at `scripts/R/asif_identity_manual_decide.R:119`, `:128`, `:144`. Implemented fix at `scripts/R/asif_identity_manual_decide.R:133`; independent checks at `scripts/R/asif_identity_manual_verify.R:69`.
- **Category:** Domain
- **Severity:** High when identified; no longer open.
- **Status:** Resolved by source inspection, in-memory execution of the actual revised guard, and a bounded check of the new small merge/hold tables. Full final-data verification is delegated to main as requested.
- **Original problematic code:**
  ```r
  mc[name_usable & phone_usable & grepl('^[0-9]{6}$',county_key) & !grepl('00$',county_key),
    .(new_id,record_id,route='name_phone_county',
      key=paste(province,county_key,name,phone,sep='|'))]
  # ...
  merge_review[,accepted:=valid_codes<=1L & provinces==1L &
    !province_problem & !year_collision]
  ```
- **Observed evidence in the initial artifacts:** Five accepted two-ID components had only a `name_phone_county` edge, no shared usable organization code between their histories, and disjoint valid establishment years. They were not merely isolated disagreements on arbitrarily selected witness rows:

  | IDs merged | Establishment years by history | Witness record IDs |
  |---|---|---|
  | SZ10255275 / SZ10310876 | 2003 / 2004–2005 | 2480270 / 1334969 |
  | SZ10257292 / SZ10417456 | 1994 / 2001 | 1628426 / 2610516 |
  | SZ10034666 / SZ10481693 | 1984 / 2001 | 1628428 / 2546972 |
  | SZ10512857 / SZ10571211 | 1995 / 2001 | 2546988 / 1628483 |
  | SZ10031266 / SZ10235562 | 1998 / 2002 | 1870289 / 2413663 |

  One history in each pair lacks organization codes throughout its retained rows. `valid_codes <= 1L` checks absence of disagreement, not positive code agreement. The existing SZ3 strong-witness rule explicitly vetoes valid establishment-year conflicts (`asif_sz3_rematch_assess.R:46`). The original five components bypassed that protection.
- **Proposed fix, now implemented:** Exclude date-conflicting name/phone edges before union-find, preserve those edges in a hold artifact, then rebuild components and downstream decisions. The reviewed implementation is equivalent to:
  ```r
  # A secondary identity match cannot override a known establishment conflict.
  edge_dates <- mc[, .(record_id, observed_year = year, established = estab_year)]
  edges[edge_dates, on = .(witness_a = record_id),
    `:=`(year_a = i.observed_year, estab_a = i.established)]
  edges[edge_dates, on = .(witness_b = record_id),
    `:=`(year_b = i.observed_year, estab_b = i.established)]
  edges[, estab_conflict :=
    !is.na(estab_a) & !is.na(estab_b) &
    estab_a >= 1800L & estab_a <= year_a &
    estab_b >= 1800L & estab_b <= year_b & estab_a != estab_b]
  merge_edge_holds <- edges[
    route == 'name_phone_county' & estab_conflict == TRUE]
  edges <- edges[!(route == 'name_phone_county' & estab_conflict == TRUE)]
  saveRDS(merge_edge_holds, file.path(root, 'automatic_merge_edge_holds.rds'))
  ```
  Exact organization-code routes retain their existing component safeguards. The revised verifier independently recomputes date conflicts from the retained source keys and fails if any retained name/phone edge violates the rule. It also checks that each of the five reported pairs remains distinct. `automatic_merge_edge_holds.rds` is included in decision exports and its Stata export is prepared by the verifier. Initial build receipts certify the previous decisions only; main is rebuilding the affected artifacts.
- **Rationale:** Identical names and telephone numbers can survive a business reorganization or be shared. Conflicting establishment histories do not prove different entities, but do prevent these cases from meeting a conservative automatic acceptance rule without further evidence or an explicit override. This finding does not classify every same-code/date disagreement as a bad merge.

## Functional checks and non-findings

1. **Exact original and row translation.** Desktop `Untitled.do` and the preserved original have identical SHA-256 `8626dbd8574551b72f9d8fd389e3a023fa6a4fbf315617da3e6df64beddc41c4`. The native master sorts by the exact four columns used by the original and asserts that key is unique. The original reloads the input, so recreating `manual_line` afterward is correct. The reference mapping agrees with all 43 edited record IDs. Independently parsed and checked all 47 replace commands against those 43 rows.
2. **Manual precedence.** All supplied matched IDs, all five exclusions (three main rows and two SZ3 rows), and both organization-code corrections agree with the decision table. Automatic changes do not touch protected manual/named main histories. Named Mingyang rows share the requested canonical ID; Boge motor and heat-exchanger rows remain separated. Missing corrections are not inferred merely from organization-code changes.
3. **Explicit 6,349 acceptance.** Initial artifacts contain all 6,349 identity approvals: 6,040 appended and 309 held for competing source records. Holding conflicting firm-years does not revoke identity approval: `matched_id` is preserved in the link table, while unresolved raw records retain original IDs. The 165 previously supported and five fresh competing records are likewise held, for 479 in total. This is consistent with the user's stated survivor-review policy; no automatic survivor selection based on financial completeness is required.
4. **Automatic splitting.** One main history, `SZ10268194`, is separated using two distinct organization codes plus contemporaneous evidence. The other possible history, `SZ10670718`, is held because a name is shared across codes. This avoids treating an ordinary code change alone as proof of a distinct entity.
5. **Split-trigger source improvement.** Initially, source `2743204` remained unresolved because splitting produced two candidate IDs. Previously inspected cached evidence showed exactly one strong candidate, `SZ10268194`, without a main record in 2009; the other candidate, `SZ40000006`, was weak and already present that year. The revised code at decision lines 207–216 resolves supporting witnesses through the final decision table, requires one resulting target, preserves existing accepted links, and vetoes alternative strong current candidates. Later manual-drop and firm-year collision logic still applies. In-memory tests passed for all four decision branches; final artifact verification remains main's task.
6. **Panel accounting.** Initial decision artifacts reconcile 3,972,609 rows into 3,913,971 main, 23 set-aside, and 58,615 unresolved rows. Main firm-year pairs are unique. Counts must be refreshed after decision corrections; these are observations of the initial run, not asserted final delivery counts.
7. **Writer.** The imported layout parser rejects unsupported storage types, checks Stata 118 little-endian layout, and permits only fixed-width strings plus float `year`. Thus the writer's four-byte numeric offset is safe for these accepted schemas. Source checksums, action-mask counts, old-ID checks, non-overwrite guards, field widths, complete byte readback, and final code/spec/mask stability checks are present. Untouched fields are preserved. The initial build receipt reports successful byte verification; the reviewer did not rerun the writer or independently scan the full output.
8. **Verifier.** It compares every physical main ID/year against decisions, checks exact manual target fields and main uniqueness, checks component code/year restrictions, and prepares a full-variable competing-source review export. The new independent checks at lines 69–77 address Issue 1. Earlier bounded checks also verified each of the 6,349 accepted targets against its originally proposed main history after normalization, and confirmed raw SZ3 IDs are unique for the review export lookup. No source-data scans were repeated during the fix review.
9. **Native checks and finalizer.** The master dispatches a separate `verify` stage. Native checks require unique record/firm-year keys, all 6,349 accepted identities, and collision-free included rows. The competing-review fields are widened for user editing; the finalizer compares their values with the RDS version after native rewriting. The finalizer requires successful decision/build/verification receipts, verifier-code and decision-seal hashes, the native success marker, an approved review with score at least 80, and preserved original-file metadata. Its report parser expects a space after each status colon; the plain status lines above match those expressions. No new material functional defect was found in this bounded finalizer review.

## Fix validation

The follow-up used source files, small synthetic objects, and subsequently the new small decision receipt, merge/split maps, and held-edge table. The production decider, writer, verifier, and finalizer were not executed by this reviewer; no large source/decision tables were reread.

- Executed the actual revised date-guard expressions in memory: a conflicting name/phone edge was held; equal dates, unavailable dates, and the exact-code route retained their intended behavior.
- Executed the actual revised split-source expressions in memory: a unique supported target was accepted; an alternative strong identity vetoed assignment; an existing manual target survived; disagreement among trigger targets remained unresolved.
- Parsed all revised decision, verifier, and finalizer R scripts successfully. Confirmed decision source remained unchanged during these checks.
- Reviewed the corrected graph order, saved hold evidence, independent conflict assertions, native-stage dispatch, and finalizer's approval parser.
- After the corrected decision run completed, verified the decision receipt's code hash and checked all five reported pairs against `automatic_merge_map.rds`, `automatic_split_map.rds`, and `automatic_merge_edge_holds.rds`. Each pair retains two distinct original IDs and has explicit held-edge evidence; none is in the automatic split map. The small current receipt reports 1,453 accepted merge components / 2,916 IDs, 15,214 SZ3 additions, and all 6,349 authorized identities accepted. These are current decision counts, not certification of the ongoing physical build.
- Executed the finalizer's actual report-parsing expressions against this report: the unique plain score line, approved decision, zero open Critical/High findings, and minimum score gate all passed.
- Final receipt follow-up: the completed build reports **3,913,972 main rows / 859,528 IDs**, **15,214 SZ3 additions**, **1,453 automatic merge components / 2,916 IDs**, and **one automatic split**. Build and decision partition counts agree; the decision source hash and build writer/helper/spec hashes match current files. All **ten IDs across the five reported pairs** are absent from the automatic merge map, and all five pairs occur in the **216 held edges**. Thus the net reduction of four components does not leave one of the reported pairs merged; component counts reflect repartitioning of the graph. This check used only small receipts and evidence tables, without rereading raw data or full outputs. `verification_passed.rds` was not yet present, so independent verification is not claimed complete.

The original 79/100 / NEEDS REVISION assessment is superseded by the approved code review above. Historical counts in this report describe the initial run and must not be used as final delivery counts.

Reviewed source SHA-256 fingerprints:

| Script | SHA-256 |
|---|---|
| `asif_identity_manual_decide.R` | `cdcb3d4045cb0572afa21f8fa08e088db35353334cd02e2c217babe70c843e5f` |
| `asif_identity_manual_verify.R` | `f60b91eba1f3c99d15d9a26d464c300240b81df3942a4833877aaf57ac88ef41` |
| `asif_identity_manual_finalize.R` | `5187057f28b937734f68386a3df5800c1ae6138b4a3d1c9759efb23e10e9895c` |
| `scripts/Stata/asif_identity_manual/00_master.do` | `a964f79e8e8dbe771a606df55062aa496706f0bacd0b02df352e7f316766763c` |
| `scripts/Stata/asif_identity_manual/verify.do` | `c2f9b4d3138e4b23c8ea370774171dd22fccf4248ca53fbedef6d0d0a109579b` |
| `asif_identity_manual_build.py` | `ab8af1c34b0a21569cb598835e5ee83fa73aa3e76741c36a98e3046d8a97ddbb` |

## Checklist Summary

“Pass” below refers to functional scope only. Cosmetic standards were intentionally excluded; not-applicable categories are explicitly identified.

| Category | Pass | Open issues |
|---|---|---:|
| Structure & Header | Yes, functional scope | 0 |
| Console Output | Not scored: cosmetics excluded | 0 |
| Reproducibility | Yes for inspected snapshot; final rerun pending | 0 |
| Functions | Yes, functional scope | 0 |
| Domain Correctness | Yes, revised guards reviewed | 0 |
| Figures | Not applicable | 0 |
| RDS Pattern | Yes, decision/evidence artifacts persisted | 0 |
| Comments | Yes, functional intent documented | 0 |
| Error Handling | Yes, reviewed fail-closed and collision paths | 0 |
| Polish | Not scored: cosmetics excluded | 0 |

## Approval scope

No Critical or High finding remains open in the reviewed code. Approval covers the bounded functional implementation, including the repaired automatic merge rule and split-trigger assignment. Current decision/build receipts and the five held pairs have been checked as described above. Main retains responsibility for completing the independent output checks, native Stata checks, and finalization before delivery. Those remaining execution gates are not claimed complete by this report.
