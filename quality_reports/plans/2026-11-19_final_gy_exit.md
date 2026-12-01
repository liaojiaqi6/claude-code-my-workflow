# Final GY firm exits and six-term DDD

2026-11-19, Asia/Shanghai

1. Authenticate the delivered `Data/ASIF_CARD_final.dta` and read the original
   row index, final firm ID, observation year, duplicate preference, assignment
   fields and accepted row-level CARD payload. Use every row to verify presence,
   and preferred rows to define 2001–2005 incumbency and regression origins.
2. Build one transition from each eligible 2001–2008 observation. Apply the
   latest November I1 design's end-2005 geography, industry harmonization,
   manufacturing, complete assignment (including price-reference coverage),
   both-target and observed-mover rules. Apply the same design to I3. Preserve
   the actual industry observed on each record.
3. Use full presence under the same final ID and later accepted observations
   attached to the origin's CARD group to guard against false disappearance.
   Check all source years through 2013, including excluded alternatives. Treat
   an internal gap as nonterminal. The source has no 2010 observation year.
4. Use the accepted CARD status and dates on each origin row. Apply normalized
   exact `注销` or `吊销` with approval during L+1 through L+w to a terminal
   disappearance. Keep both components for w=1–5 and ASIF disappearance.
   Keep unknown registry outcomes missing, following the November
   component-specific complete-case rules. Preserve invalid chronology and
   missing status/date diagnostics. Check that CARD group presence only guards
   the endpoint and leaves the final firm ID and row-level payload intact.
5. Verify sample flow, annual group/target support, exact row keys, terminal
   year guards, component partitions and window nesting before estimation.
6. Fit I1 and I3 six-term city-clustered DDDs for the 16 outcomes, each static
   and dynamic. Use the original transition-year fixed effects, Post from
   2006, signed targets per ten points, and 2005 as event reference. Report the
   all-lead, pollutant-lead and path-lead tests for 2002–2004, with raw and
   Holm-adjusted p-values. Verify I1/I3 and static/event sample equality within
   outcome, and exact window support within each status component.
7. Save separate models, row membership, endpoint and gate diagnostics, and
   publication tables/figures under `output/exit_final_GY_20261119/`. Review,
   verify and render the deliverables. Check the historical release fingerprints
   and all 42 frozen source hashes before and after. Use new files only on
   the existing reviewed-successor task branch.

## Completion

The final GY gate contains 1,324,712 eligible transitions. The independent
readback from the certified metadata reproduced all origin payloads, final-ID
and group presence maxima, and the 15 registry window outcomes. Later presence
under the origin's CARD group removed 29,885 own-ID-terminal candidates.

The five-year administrative endpoint uses 1,210,914 transitions from 271,737
firms in 305 cities and records 15,678 events. I1 and I3 share those exact rows.
Their raw 18-lead p-values are 0.090135 and 0.134767 (Holm 1.000 for each).

All 64 models, 1,536 coefficients, 352 Wald tests and 138 sealed result files
passed verification. The independent R review scored 93/100. A headless
browser rendered the report, decoded all 32 event-study images and verified
all 36 links. The November historical report/manifest checks and 42 frozen
source hashes match their recorded values.

Reproduce from a fresh destination with `final_gy_exit_prepare.R`, then
`final_gy_exit_verify.R --panel`, `final_gy_exit_estimate.R`, and
`final_gy_exit_verify.R` in `scripts/R/`. The verification receipt and
compiled HTML are in the new output directory.
