# Apply manual ASIF/SZ3 identity corrections

Status: completed. Independent verification passed 1,491 checks, native Stata
16/IC checks passed, and bounded code review approved at 96/100 with no open
critical/high findings. Final acceptance is recorded in delivery_verified.rds.

1. Preserve the Desktop Untitled.do byte-for-byte in the project. Reproduce its
   exact Stata sorting and row edits against the delivered review template;
   translate positional edits into stable original record IDs. Keep the input
   template, accepted corrected main, SZ3 source and previous results unchanged.
2. Accept all 6,349 unique_candidate_review links by the user's explicit decision.
   Apply the reviewed record-level changes and inspect the two named merge/split
   examples against complete retained histories. Keep unreviewed proposed identity
   changes separate unless the user authorizes a broader corroboration rule.
   User subsequently authorized other cases with corroborating identity details.
   Apply exact-code/name/county or exact-code/phone/county evidence, and exact
   full-name/phone/county evidence without valid establishment-year conflict.
   Hold whole proposed components with conflicting codes/provinces or overlapping
   firm-years. Additional splits require corroborated contemporaneous evidence
   for two entities and complete assignment of their retained historical rows.
3. Build a reversible record-ID crosswalk with old/new supplied IDs, reasons,
   manual evidence, removals and organization-code corrections. Handle duplicate
   normalized firm-years explicitly; never silently discard conflicting records.
4. Produce a new full-variable panel and separate set-aside/review files. Reconcile
   rows, source values, ID changes, SZ3 status counts and panel uniqueness. Verify
   Stata compatibility and obtain bounded independent code review.
5. Commit only the task scripts, original manual do-file and relevant task
   documentation on a new codex branch. Preserve unrelated working-tree changes;
   no data commit or remote publication. Update session log and project memory.

Implementation notes: the native do-file replay identifies 43 edited records,
including five exclusions and two organization-code correction notes. All 6,349
identities are accepted; financial-record collisions remain separately reviewable
without revoking those identity approvals. Independent review found five proposed
secondary-evidence merges with establishment conflicts; a guard now holds such
edges and the verifier explicitly checks the five pairs. Final panel: 3,913,972
rows / 859,528 firm IDs, including 15,214 SZ3 rows. All 6,349 requested identities
are accepted; 6,040 enter the main file and 309 remain in competing-record review.
Across all acceptance routes there are 479 competing source observations. The
corroborated automatic changes merge 2,916 IDs into 1,453 components and split
one additional supplied ID. Earlier panels/results remain unchanged.
