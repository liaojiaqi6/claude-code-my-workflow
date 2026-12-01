# County-geography correction

Date: 2026-10-21. User requested verification and correction of the 29
Guangxi-to-Hubei geography-conflict observations.

## Result

Verified historical codes and the 2002 split of 柳州地区. The correct assignments
are **15 firm-years to 柳州市 (4502)** and **14 to 来宾市 (4513)**, not a blanket
change from 4213 to 4513. Seven counties appear in these 29 rows, all in 2001.
The crosswalk includes all ten constituent county-level units and fails on an
unknown old code. Sources and caveats are in `quality_reports/geography_liuzhou_correction.md`.

## Changes and execution

- Added a documented R county crosswalk and a standalone validation/rebuild runner.
- Updated R preparation and the shared Stata city harmonization script; added
  post-target-merge province-consistency guards in both preparation paths.
- Rebuilt the R sample into staging, then checked all 166 columns and every
  firm-year key before publishing it. Only the expected 11 geography/target/
  event-study fields changed, exclusively within the 29 affected records.
- Original raw data, firm outcomes, pollution groups, original county codes and
  historical names were preserved. R sample size remains 1,051,068 rows and
  148,425 firms. Province conflicts: 29 -> 0. Missing targets remain 4,069 rows.
- Added a geography lesson to MEMORY.md. Updated the current literature memo's
  sample counts and marked the original diagnostic session log as historical.

The first validation failed on Stata metadata attributes rather than target
values; the active sample was untouched. Exact numeric comparisons resolved
that issue. A second run revalidated the staged RDS using every check, then
published it. The reusable runner also supports this explicit staged-file mode.

## Backups and audit

Successful run: `output/geography_correction/20261021T180012/` contains the 29-row
audit, county summary, all-column comparison, validation RDS, session information,
staged corrected RDS and pre-correction joint-design report snapshot.
Original R sample: `Data/backups/geography_20261021T180012/analysis_sample.rds`.
The first attempt's independent backup and staged file also remain recoverable.
These data-bearing directories are gitignored; nothing was committed.

Original sample MD5: `d400684825ca9f4e985b9c3d9ec696ec`.
Corrected sample MD5: `bd3fb2abb326604ba447b526108688d0`.
Raw-input hashes are recorded in the validation bundle and remained unchanged.

## Refreshed descriptive diagnostics

`17_joint_design_diagnostics.R` completed with exit code zero after the correction.
The report now shows zero conflicts, **1,046,999 eligible rows, 147,830 firms and
305 cities**. City-level quantiles, correlations and joint-regime city counts are
unchanged. The 12 residualized I1/I3 designs remain rank 6/6.

Relative to the earlier diagnostics, eligible firm-year changes are:

| Scenario | Before | After | Change |
|---|---:|---:|---:|
| Raw / zero-floor / 5%-each-tail winsorization | 1,046,970 | 1,046,999 | +29 |
| COD 5%-each-tail trim | 953,555 | 953,584 | +29 |
| Joint 5%-each-tail trim | 845,443 | 845,458 | +15 |
| Joint 10%-each-tail trim | 696,346 | 696,346 | 0 |

These comparisons are against the earlier diagnostics that quarantined all 29,
not against prior outcome-regression samples. They do not imply that legacy
trimmed regressions are unaffected by the correction.

## Scope limits

- Stata source mappings are corrected, but `Data/analysis_sample.dta` is NOT
  rebuilt or overwritten. Stata execution was not used in this task.
- Outcome regressions, event studies and slides were NOT refreshed.
- This verifies the former-4522 county mapping, not every historical city split.
- Original target-document provenance and target units remain open research tasks.
- Nonfatal installed-R locale/package-version warnings and a legacy data.table
  shallow-copy warning did not change the successful validation results.

## Review

Independent review is recorded separately in
`quality_reports/geography_correction_r_review.md`.
It scored the scoped correction 94/100, with no Critical/High findings. The
implementer addressed its one Medium and one Low recommendation: explicit R
city-factor/name checks and final Stata county postconditions. All seven focused
guard tests passed, including the complete corrected sample and deliberately
stale fields. No new independent score is claimed after those changes.
All three regenerated diagnostic PNGs were visually inspected; PDF/RDS files
exist, and the overview HTML displays the corrected sample count and zero-conflict
follow-up. `git diff --check` passed (only unrelated CRLF notices).
