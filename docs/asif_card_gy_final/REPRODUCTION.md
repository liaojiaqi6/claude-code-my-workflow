# Approved-decision reproduction contract

The scientific operation is GY decision replay, not identity discovery. The raw
ASIF and approved ledgers/catalogues remain private, excluded from Git. A code
checkout alone is insufficient. The literal private-file manifest is
`config/asif_card_gy_final.inputs.json`; compact delivery pins and exact runtime
versions are in `provenance.json`.

The October session log is a restricted preservation input. Its December 2 checksum, access route and public scientific audit are documented in the [public checkpoint record](../../quality_reports/2026-10-24_industry_audit_public_record.md). The [research dependency guide](../research_dependencies/README.md) covers downstream analyses starting from the delivered datasets.

## Required layers

1. Build: the original `Data/ASIF9813_raw.dta`, the 15 configured checkpoints,
   accepted identity/row ledgers, canonical CARD records/entities/groups and seals.
2. Authentication: all 25 paths in the completed input seal, including ten
   summaries/verification receipts; the current driver additionally checks 44
   present DTA/RDS exports across the five decision-release summaries.
3. Independent verification: the Stage 1 and final cohort DTA counterparts;
   `output/asif9813_card_GY_current_20261114/append_metadata.dta`,
   `source_firm_map.dta` and `append_inputs_verified.json`.
4. Preservation startup: `scripts/asif_card/stage1_asif/sources.json`, all 42
   listed frozen source files, the baseline Git object recorded in the manifest,
   and the session log copied by initialization. Legacy source hashing supplies
   a preservation guard, not KL identity inputs or matching execution.
5. Run evidence: a reviewed code report plus fresh authentication/storage proofs,
   generated metadata, independent/binary/native proofs and publication receipts.
   These are created in a new run or retained as reviewed code evidence; they
   never justify overwriting an older run.

## Controlled execution order, after separate approval

Use `00_master.ps1 -Mode plan` to inspect the route. Make a reviewed task branch
and external scoped preimages before execution. Review the private manifest's
pins, provision the recorded software, and copy the accepted configuration to a
new local config with fresh run, staging and output paths. Keep source and
decision paths unchanged. Use `-Config` consistently for each phase.

The order is init, authenticate, metadata, verify-metadata, preflight, export,
verify-binaries, native, publish, verify-preservation. Phases require `-Execute`.
After init, retain approved code-review evidence in the fresh run after comparing
code hashes. Stop on any input/decision/no-link/endpoint/preservation failure.
Do not execute a legacy matching master or rerun manual reviews.

The initialization and authentication gates currently require over 80 GB on
staging and 35 GB on D: Data; exact export/publication gates retain a 10 GB reserve.
Python/R/Stata executable and R-library defaults are Windows-local. Review them
before another installation; native Stata has its own executable parameter.
Run from the repository root; disable Python optimization because guards use
assertions. Do not treat the init manifest as a full source-preimage backup:
external scoped preimages are a separate checkpoint prerequisite.

## One-shot and historical validation limits

Never reuse the certified run directory. Some low-level proof writers are
one-shot and are not independently protected against every direct invocation.
Standalone R does not bind config SHA to its input seal or independently refuse
an existing producer receipt; fresh-run discipline is required. These are future
hardening items, not evidence of changed accepted results. The optional tiny
fixture hardcodes the default config and is not a fresh-config production phase;
do not invoke it against the existing release.

Keep all seven metadata DTA/RDS pairs in C: staging. The two main metadata pairs
are absent from delivered sidecars. Current metadata/binary/native verification
also expects original staging paths and generated receipts. Historical rechecks
after any approved archival require verified restoration to those exact paths.

The successful native receipt is `native_passed.json`, not the earlier failed
log-only receipt. Executed R/writer snapshots and later configuration/guard-only
revisions have different hashes; retain both and never rewrite original receipts.

## Analysis contract

Use final GY keys/IDs and the complete source-row crosswalk. All original rows
and 204 variables remain; `analysis_preferred` only applies approved duplicate
and overlap choices. CARD profile selection stays per observation, including
manual overrides, donor provenance and missing dates. Mixed profiles/groups
are diagnostic flags and do not authorize a new identity merge or firm-wide
registration status. Available registration records are not an annual lifecycle.

### Industry assignment in the manufacturing studies

The released files preserve the industry codes reported on each ASIF observation.
The November 19 final-GY exit study and November 20 final-GY production and
investment study harmonize those fields when constructing their samples.

| Workflow | How an ASIF observation from 2002 or earlier gets its industry |
|---|---|
| Legacy Stata cleaner | The approved rule for the proposed `clean_ASIF.do` replacement is `year == 2003`. For a split listed in the Stata crosswalk, the cleaner uses the four-digit code observed for that `firm_id` in 2003 if it matches a listed destination. Without a match, that conditional replacement is skipped. The dated cleaner in Git used `year >= 2003`, which selected the numerically highest nonmissing code the firm reported from 2003 onward. |
| Final-GY manufacturing samples | Each preferred ASIF row is classified from its own reported industry codes. Through 2002 the R harmonizer uses the validated GB/T 4754-1994 to GB/T 4754-2002 concordance. From 2003 onward it checks the row against the GB/T 4754-2002 register. A split with several four-digit destinations can still supply a two-digit division when all destinations fall in that division. A split spanning divisions leaves the division missing and the row drops out at sample construction. Other classifiable years for the same `firm_id_final` remain eligible under the study's sample rules. |

For example, old code `2423` can become `2422` (division 24) or `3753`
(division 37). If a firm reports `3753` in 2003, the legacy conditional rule
assigns its earlier `2423` row to division 37. The final-GY studies leave that
earlier row unresolved and evaluate the 2003 observation on its own evidence.
The cleaner replacement and its validation are deferred.
[Legacy conditional rules](../../scripts/Stata/cic4change94-02.do) ·
[Observation-level harmonizer](../../scripts/R/industry_2002_harmonize.R) ·
[Production and investment sample](../../scripts/R/final_gy_i1_production_prepare.R) ·
[Exit sample](../../scripts/R/final_gy_exit_prepare.R)
