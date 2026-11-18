# Production dependencies and historical assets

No file is deleted, moved or archived by this release. These classifications
describe future retention decisions after final validation.

## Keep as production code

- `scripts/asif_card_gy_final/00_master.ps1`: explicit, gated phase driver.
- `scripts/R/assemble_gy_final_metadata.R`: approved decision replay only.
- `scripts/asif_card_gy_final/driver.py`: checkpoint and input authentication.
- `scripts/asif_card_gy_final/stata118.py`: pure Stata binary layout utilities.
- `scripts/asif_card_gy_final/verify_metadata.py`: independent reconstruction.
- `scripts/asif_card_gy_final/binary.py`: storage checks, export and publication.
- `scripts/asif_card_gy_final/verify_binaries.py`: complete binary readback.
- `scripts/asif_card_gy_final/native_validation.ps1`: native Stata readback.
- `scripts/asif_card_gy_final/verify_preservation.py`: final preservation receipt.
- `scripts/asif_card_gy_final/test_io_fixture.py`: small I/O verification fixture.
- `config/asif_card_gy_final.json` and this documentation directory.

No historical matching script is sourced or executed. The new assembler and
independent verifier intentionally reconstruct identities separately; their
decision checks should not be replaced by one shared identity function.

## Keep as immutable replay inputs

- `Data/ASIF9813_raw.dta`: the pinned current raw ASIF source.
- `Data/asif_card_inputs/registry/source_records.rds` and `entities.rds`:
  accepted CARD source endpoints and canonical entities.
- November 14 original-GY `firm_registry_links.rds`, `source_row_links.rds`,
  `matching_verified.rds` and `fill_provenance.rds` under
  `output/asif9813_card_GY_current_20261114/`.
- That directory's `append_metadata.dta`, `source_firm_map.dta` and
  `append_inputs_verified.json`: independent DTA comparison inputs.
- `output/asif_card_GY_conflicts_scoped_20261115/final/registry_group_members.rds`
  and `preparation_verified.rds`: accepted registry groups and their seal.
- November 16 approved Stage 1 boundary crosswalk, November 17 final cohort and
  manual CARD decisions, November 18 accepted/no-link/overlap/exclusion ledgers.
  Exact paths are in the configuration and independent authentication receipt.
- Each decision release's summary, verification receipt and authenticated exports.

Preserve the original CARD supplier data even though this replay reads its
already verified canonical source records. Preserve raw annual ASIF inputs and
all frozen sources. Hashing legacy frozen code for preservation does not make
that code or its historical identities a production dependency.

## Keep as final deliverables and evidence

- `Data/ASIF_final.dta` and `Data/ASIF_CARD_final.dta`.
- `output/asif_card_gy_final_20261118/data/`: full row crosswalk, persisted
  Stage 1/final ID dictionary, firm-level CARD diagnostics, available supplier
  registration records, and field-level legacy donor provenance, in DTA and RDS.
- The final run's authentication, source/code manifests, independent checks,
  native Stata log and publication/preservation receipts.
- External Git/working-file checkpoint and all earlier rollback backups.

## Historical code and outputs: inactive, preserved

The boundary proposal, approval, cohort rematching, exact-name priority, manual
CARD application, Stage 3 proposal/review/acceptance and overlap-review scripts
remain historical evidence. Examples include
`gy_stage1_boundary2011_20261116.R`,
`rematch_approved_boundary_card_20261116.R`,
`apply_card_exactname_priority_20261117.R`,
`apply_card_manual_review_20261117.R`,
`stage3_POST_only_20261117.R` and the November 18 decision exporters in
`scripts/asif_card/`. They are unnecessary to replay already approved decisions.

Earlier full matching runners such as `run_raw9813_gy_current_native.ps1`, their
R matching entry points, older scoped releases and superseded identity proposals
are not invoked. Do not archive whole historical directories blindly: some
contain the exact replay inputs listed above. KL workflows remain separate and
are not reconciled or used by this GY-only production pipeline.

## Staging and temporary files

The configured C: staging directory contains validated metadata companions,
two binary staging copies and the tiny I/O fixture. The two binary staging files duplicate the published Data files, but their
original paths remain part of historical verification receipts. They may be
archived only with verified copies and an original-path restoration map.
The two main metadata DTA/RDS pairs exist only in staging; all seven pairs are
consumed by the current verification contract. Retain those metadata artifacts
and metadata_objects.rds at their existing paths pending a separately approved
portable preservation plan. The five delivered sidecar pairs alone do not
replace the complete certified metadata set. This task leaves everything intact. Interrupted-attempt code/log evidence is also retained in the run
directory. Any later cleanup requires an explicit, path-specific decision;
the published datasets, sidecars and verification receipts must remain.
