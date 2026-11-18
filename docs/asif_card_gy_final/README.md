# GY-only ASIF–CARD final release

This pipeline replays approved GY Stage 1–3 decisions. It never reruns matching,
uses a KL identity, or infers ASIF identity from a shared CARD group. Original
supplier identifiers remain only as original ASIF variables, not matching keys.

The final files are `Data/ASIF_final.dta` and `Data/ASIF_CARD_final.dta`. Both
retain all 3,977,346 source observations and all 204 original variables in their
original order, with original metadata and values. Added identity/selection
fields are identical in the two files; the second adds observation-level CARD
information and provenance.

## Approved inputs and expected results

- Original source: `Data/ASIF9813_raw.dta`, SHA256
  `431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d`.
- Stage 1: final approved boundary crosswalk, including all 4,647 splits, in
  `output/asif_card_boundary_approved_20261116/data/approved_identity_crosswalk.rds`.
- Stage 2: retained original-GY outside links plus finalized cohort row decisions
  in `output/asif_card_manual_review_20261117/data/cohort_registry_data.rds`.
- Stage 3: 611 accepted pairs and 125 explicit no-links in
  `output/stage3_accepted_links_20261118/data/`.
- Fourteen nonpreferred overlap alternatives are flagged by
  `output/stage3_overlap_decisions_20261118/data/all_row_decisions.dta`.
- Twenty explicit row exclusions are recorded in
  `output/same_GY_year_exclusions_20261118/data/exclusion_crosswalk.dta`.

The GY system has 922,041 Stage 1 histories and 921,430 final identities after
the approved cross-GY unions. `final_firm_key` is the lexicographically smallest
approved GY history key in each component. `firm_id_final` is its persisted
numeric dictionary index. `source_record_id` identifies the original raw-file
row under the pinned source version; original GY codes remain unchanged.
Row preferences never change identity membership or registration links.

## Selection and registration semantics

All rows remain in both final files. `manual_excluded==1` marks the twenty
explicit exclusions; `overlap_preferred==0` marks the fourteen separately
adjudicated alternatives. `analysis_preferred==1` selects 3,977,312 records,
unique by final firm ID/year. Retained alternatives are not silently discarded.

CARD information is linked per original observation. An identity merge never
fills an unmatched row from another year or sets a single firm-wide operating
status. The full pool has 3,673,398 matched / 303,948 unmatched observations.
`card_link_usable` incorporates explicitly approved manual endpoints; it is not
interchangeable with `card_profile_auto_ok`. In particular, 104 approved manual
profile-conflict overrides retain `card_manual_override==1` and automatic flag 0.
Five historical outside-cohort payload fills retain field-level donor provenance.
Latest-whole-record selections and manually selected records remain distinct
in `card_profile_policy`; they are not replaced by a new global latest rule.

Registry dates/statuses describe the supplied registration profile. Approval
date is not the ASIF-year status observation date. Missing dates remain missing.
Multiple CARD records/groups within a final firm are flagged, not collapsed.
There are 813,389 final identities with at least one matched observation and
108,041 with none; 3,728 have both matched and unmatched rows. These are coverage
counts, not classifications of market survival. Of the final identities, 23,253
have multiple selected CARD records and 23,250 have multiple registry groups.
In total, 326,515 matched observations have no approval date; they remain linked
with `card_date_available==0`.
The registration-history sidecar preserves available canonical supplier records;
it is not an inferred annual lifecycle or a complete set of registration events.

Example after final verification:

```stata
use "D:/my-project/Data/ASIF_CARD_final.dta", clear
keep if analysis_preferred == 1
isid firm_id_final 统计时间
xtset firm_id_final 统计时间
```

## Production entry point and safe reproduction

`scripts/asif_card_gy_final/00_master.ps1` is the sole new phase driver. Default
`-Mode plan` only prints execution order. Actual phases require `-Execute` and an
approved fresh configuration. R 4.5.2 uses data.table, haven, jsonlite and digest;
Python uses numpy and pandas. Configuration is `config/asif_card_gy_final.json`.

Phase order is init/checkpoint, authenticate, metadata, verify-metadata,
preflight, export, verify-binaries, native, publish, verify-preservation. The initial
release checkpoint/branch were established before the reusable init entry point
was added; the same recorded checks precede its authenticated assembly.

Fresh reproduction requires new run/staging/output paths in a separate config,
passed with `-Config`; existing output paths are deliberately refused. It replays
the same frozen decisions, not the old matching entry points. `GY_FINAL_CONFIG`
is the shared configuration environment variable used by the phase entry points.
Create the reviewed `codex/` task branch and external checkpoint before a build.
After init, retain the reviewed code report in the new run as `code_review.md`,
after checking the production-code manifest; changed code requires a new code
review. The latest explicit Critical/High verdict must be zero. This code check
does not repeat any completed identity or CARD manual review.
The driver snapshots exact executed R/Python sources before metadata assembly
and binary export. A later code revision requires a separate receipt; original
executed sources and earlier receipts remain intact.
Staging must retain at least the configured reserve after exact final/sidecar
sizes are calculated. Publication uses new temporary names and SHA256-verified
copies; no old result is overwritten.

The standalone metadata assembler is `scripts/R/assemble_gy_final_metadata.R`.
The independent Python verifier reconstructs IDs from raw ASIF GYs/years and
approved DTA decisions, then compares every CARD payload to prior verified DTA
catalogues. The writer copies source row bytes and original descriptors rather
than round-tripping the 204 business variables through a dataframe. A separate
binary verifier checks every original row byte, metadata body, long string,
missing-value encoding and appended value. A small I/O fixture additionally
covers Unicode strL, value labels and extended missingness.
Scientific proof is bound to the producer receipt and all seven metadata hashes;
binary proof is bound to that scientific proof and the native Stata check.
Publication accepts only those verified hashes. Gate fixtures confirm that
changed metadata and obsolete passing review verdicts are rejected.

Only new CARD text fields use the existing documented Stata transport: character
NA becomes empty and trailing ASCII spaces are trimmed. Original ASIF columns
are untouched. Exact R metadata companions retain the approved original strings.

## Supporting outputs and historical assets

The run directory holds authentication/storage receipts, code review, build and
verification hashes, row crosswalk, final-unit dictionary, CARD counts by final
firm, registration history and legacy donor-fill provenance. Canonical registry
inputs remain under `Data/asif_card_inputs/registry/`; original ASIF/CARD source
files, earlier releases, audit evidence and rollback checkpoints remain intact.

Historical segmentation, exploratory cross-GY screening and earlier row-review
builders are not production entry points. Some older folders retain registry
preparation objects still needed for provenance/replay. Nothing is deleted or
moved merely because its enclosing identity experiment was superseded. Any
future archival must follow a dependency manifest and successful final validation.
This release performs no archival, source deletion, regression, commit or push.
The detailed keep/inactive/staging classification is in `ASSET_DISPOSITION.md`.
