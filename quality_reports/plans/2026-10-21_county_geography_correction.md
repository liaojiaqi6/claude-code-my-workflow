# County-level correction of the former Liuzhou prefecture

## Scope

Verify the historical county destinations behind the 29 flagged 2001 records,
correct their city-target assignment, and prevent recurrence in R and Stata.
Do not change raw input files, industry definitions, outcomes, or regression specifications.

## Plan

1. Verify old county codes and the 2002 reorganization using official sources;
   harmonize to the project's pre-policy/2005 city geography.
2. Replace the blanket 4522 recode with a documented county-specific crosswalk.
   Add explicit checks for unresolved old codes and cross-province assignments.
3. Preserve the existing analysis sample and diagnostic outputs, rebuild the R
   sample, and compare every firm-year and variable against the original.
4. Export a local before/after audit for the affected records and rerun the joint
   support diagnostics. Do not rerun outcome regressions in this task.
5. Obtain an independent R review, address material findings, and report verified
   counts, destinations, target values, and any artifacts not rerun.

## Acceptance checks

- All seven observed historical county codes have official evidence.
- No raw input hashes change and no firm-year is added or removed.
- Only intended geography/target fields and their derived variables change.
- Province conflicts fall from 29 to zero; missing-target cases remain unchanged.
- Backups and an audit identify exactly what changed; old regression output is
  explicitly marked as not refreshed.

## Execution status

Steps 1–5 complete: seven observed counties verified; R and Stata mappings
corrected; R sample rebuilt and all-column validated; original preserved;
29 conflicts resolved; joint-design diagnostics rerun successfully. Independent
review scored 94/100 with no blocking findings; both hardening recommendations
were implemented and focused guard tests passed. See the same-date
county-correction session log. The Stata DTA and outcome results remain explicitly
outside this run's refresh scope.
