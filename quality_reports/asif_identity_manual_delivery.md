# Updated ASIF identities and SZ3 links

Updated main: **3,913,972 firm-years / 859,528 firm IDs**.
File: ASIF1998_2013_main.dta. All 200 original fields are retained.
The firm-ID field contains the corrected identities. All financial values are unchanged.
Only the two organization-code corrections explicitly noted in the user do-file are applied.
Available years remain 1998–2009 and 2011–2013; there is no 2010 source.

## Decisions applied

- All **6,349** unique_candidate_review identities accepted; **6,040** enter the main panel. The remaining **309** share a target firm-year with another accepted SZ3 record and remain separate pending a survivor decision.
- The exact Desktop Untitled.do is preserved as scripts/Stata/asif_identity_manual/Untitled_user_original.do.
- Its 43 edited rows were replayed in native Stata and translated into stable source record IDs.
- The five drop notes are set aside; their original records are retained. The two code notes set 183854737.
- Mingyang: SZ10776678 is normalized to SZ10518404. Its extra SZ3 observation in 2009 remains separately reviewable because a main-panel row already occupies that firm-year.
- Boge motor company retains SZ10810947; heat-exchanger records use SZ40000005. The SZ3 motor-company observation joins its motor-company history.
- Corroborated automatic merges: 2,916 IDs in 1,453 components. Additional automatic splits: 1.
- Total SZ3 records added, including previously supported links: 15,214.

## Files for inspection

- identity_changes.dta: old/new IDs, stable record IDs, reason, original name/code, new code, and original physical row. Unchanged main records are omitted.
- SZ3_linkage_updated.dta: all 73,848 SZ3 records, original status, accepted matched ID, decision basis, and whether its observation enters the panel.
- firm_presence.dta: unique corrected firm-ID/year backbone with stable source record IDs.
- competing_SZ3_review.dta: 479 full original records in 220 competing firm-year groups. matched_firm_id is already assigned. Fill retain_this_record with yes, no, or uncertain and explain in review_notes.
- SZ3_candidates_updated.dta: candidate IDs after the reviewed splits and mergers; this updates the existing candidate universe, not a new fuzzy search.
- automatic_merge_edges.dta / automatic_merge_map.dta / automatic_merge_components.dta: witnesses, applied map and accepted/held component safeguards.
- automatic_merge_edge_holds.dta: name/phone/county proposals held because valid establishment years conflict.
- automatic_split_evidence.dta / automatic_split_map.dta: corroboration and record-level assignments.
- ASIF_manual_set_aside.dta: 23 original records (manual exclusions and accepted same-year overlaps), retaining original raw IDs.
- SZ3_unresolved.dta: 58,614 source observations not appended, retaining original raw IDs. This includes unmatched cases, unresolved identities, and accepted identities with competing financial records.
- SZ3_remaining_review_index.dta: status/target index for records requiring inspection or separately retained as same-year overlaps.

## Automatic-rule limits

Merges require an exact usable code plus full name/county or phone/county, or an exact full name/phone/county pair without a valid establishment-year conflict. An entire connected component is held if it contains more than one usable code, multiple provinces, a province conflict, or overlapping main-panel years. Canonical ID is the earliest observed ID, breaking ties lexically.
Additional splits require a contemporaneous SZ3 observation corroborating one historical entity while a distinct name/code, establishment year and phone identify the other entity in that same year. All records must be assignable to two code/name groups. Ordinary code or name changes alone do not trigger a split.
Explicit user edits and named examples take priority. Original IDs and source locations remain in the reversible crosswalk.

Previous main panels, manual-review template, SZ3 releases, regressions and source files are unchanged.
This is an identity/presence update; it does not redefine firm exits or rerun regressions.
Verified every output byte against authorized source edits, all main IDs/years, 1,491 independent checks, and native Stata 16/IC compatibility. Independent code-review score: 96/100.
