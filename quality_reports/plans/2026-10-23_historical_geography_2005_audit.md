# ASIF and CESD historical geography audit

Requested scope: audit historical county-to-city mappings against end-2005
geography, correct supported mappings, and verify city-target assignments.
Keep the existing industry/city mover exclusions and their dataset-specific
ordering (ASIF after joins; CESD over the raw observed history). Do not freeze
firm assignment, change outcomes, rerun regressions, or rewrite slide results.

## Work plan

1. Inventory the raw and prepared ASIF/CESD location fields, target table,
   current recodes, and mover/sample logic. Preserve input fingerprints.
2. Assemble an official-source-backed 2005 county/prefecture reference and
   time-aware crosswalk. Distinguish code/administrative changes from physical
   relocation. Flag ambiguous splits or inconsistent records rather than guess.
3. Audit every observed county code and target-city key in both panels. Resolve
   affected histories using county-level evidence, not blanket city-name rules.
4. Implement a shared validated mapping and integrate both preparation paths.
   Stage corrected panels and recalculate the existing mover exclusions.
5. Verify target values/aliases and geography-derived identifiers, unchanged
   non-geographic fields, firm-year keys, mover transitions, and sample counts.
   Publish only validated changes with recoverable backups and independent
   code/evidence review.
6. Report correction counts, remaining ambiguities, target-coverage limits, and
   downstream results that remain historical until explicitly re-estimated.

## Safeguards

- Preserve original codes/names and record source, effective date, mapping type,
  and resolution status. Use 2005 as a spatial reference, not firm assignment.
- Verify target-table joins and territorial correspondence separately. Official
  target provenance is accepted; do not invent missing allocation information.
- Never assign a firm across a split using arbitrary population/area weights.
- Keep original data and existing result outputs intact; back up any active
  derived panel before replacement. No Git commits of data.
- Match quality checks to the scope; no unrelated repository-wide repairs.

Status: official 1995/1999 and annual 2000–2009 references assembled and
validated; all original ASIF records uniquely matched to the ancestor file;
shared crosswalk and separate data-only preparation implemented. Independent
review identified unsafe historical-prefix/name fallbacks, which were removed.
Completed 2026-10-24: final crosswalk and staged-panel build completed
successfully; corrected bundle published without changing historical panels.
Both focused synthetic test suites pass. Independent panel verification
passed 941/941 checks, with zero failures. Static source review is 98/100 with
no open Critical/High/Medium findings; that score is separate from runtime
verification. Final handoff: `quality_reports/geography_2005_audit.md`.

Final retained panels: ASIF 837,099 firm-years / 120,353 firms / 305 cities;
CESD base and zero-missing copies 306,006 firm-years / 46,321 firms / 305 cities.
All raw rows have statuses, but 7,925 ASIF and 12,822 CESD raw rows lack an
ordinary-prefecture assignment. These include verified direct-admin counties
without an ordinary city target, unsupported historical identities, and
explicit boundary holds. Further resolution requires additional evidence;
these are not silently accepted assignments or newly estimated results.

Publication decision: preserve the canonical historical data/results paths.
Publish corrected panels as an explicit new geography version under
`Data/derived/geography_2005_20261023/`, after an atomic staged build. Existing
regression outputs remain historical; no outcome or mover-rule change is
authorized. Unknown county identities, documented partial transfers, and
specific unverified boundary-continuity cases are reported separately.
