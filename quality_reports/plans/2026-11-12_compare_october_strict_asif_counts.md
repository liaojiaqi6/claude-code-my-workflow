# Plan and completion: reconcile October and strict-ASIF sample counts

**Date:** 2026-11-12  
**Scope:** Read-only sample-lineage diagnosis; no regression or data mutation.

## Checks

1. Trace 839,292 to its producing script and upstream input.
2. Compare every requested cleaning rule with the October Stata cleaner and the
   November strict gate.
3. Compare the saved October, latest-ASIF replication and strict sample flows.
4. Inspect identifier fields to determine whether row-level subtraction is
   scientifically valid.

## Completion

The October panel did inherit the requested row restrictions, but its displayed
flow begins after upstream cleaning. Its 839,292 rows are from an older ASIF
source/identity release after mover and target filters. Applying the historical
rule logic to the current November full-name-matched ASIF release yields exactly
821,206 rows, identical to the new strict gate. The 18,086-row difference is
therefore a source/matching-vintage difference, not evidence that the strict
rules were omitted in October. Direct firm-level subtraction is invalid without
a crosswalk because the October sample uses historical industrial-enterprise IDs
while the current panel uses current `kl_firm_id` histories.
