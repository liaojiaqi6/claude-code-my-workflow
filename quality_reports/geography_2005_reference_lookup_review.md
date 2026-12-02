# End-2005 reference-lookup: final narrow confirmation

Date: 2026-10-23 (Asia/Shanghai). Status: complete.
This confirmation supersedes the earlier review findings.

Reviewed file: `scripts/R/geography_2005_crosswalk.R` (237 lines).
SHA-256, verified unchanged before and after the tests:

`8450b40ab5e23baa64c55587166653b4573dde14bcb857af41a6675b7bd10777`

## Result

**All four previously reported findings are closed on their reproduced
counterexamples. No High-severity finding remains open within this narrow
confirmation.**

The current module was executed in R 4.5.2 with assertion-based, in-memory
tests against the existing official references. The same report-only
R-review correctness checks were used. No external research, broader review,
firm-data access, pipeline execution, or source edits were performed.
Only this report was updated.

## Closure evidence

| Prior finding | Cases rerun | Verified current result |
|---|---|---|
| Surviving old prefecture prefix caused wrong-city assignment | `420983`; `341223/341224/341227`; `320822`; `321083`; `632124` | Cities `4213`; `3416/3416/3416`; `3207`; `3212`; `6301`, respectively |
| Historical-prefecture name fallback misrouted Bozhou | `342102`, `341281` | Both map to county `341602`, city `3416` through documented overrides |
| Unknown suffix resolved without adequate location evidence | `320899` with blank city and 灌南县; with 淮安市 and 灌南县 | Both city-NA and unresolved; statuses `unresolved_nonstandard_county` and `unresolved_county_name_conflict`, respectively |
| Direct-admin county-name conflict skipped because its city was NA | `410899` + 焦作市 + 济源市; `410800` + 焦作市 + 济源市; `460199` + 海口市 + 琼海市 | All city-NA, `unresolved_county_name_conflict`, `city_resolved=FALSE` |

Positive and conservative controls also pass:

- `320899` with 淮安市 and 金湖县 retains supported city `3208`.
- `410881` and `419001` retain no ordinary-prefecture assignment.
- `110101` retains municipality city `1100`.
- Unsupported generic historical renaming `140112` remains unresolved.
  Conservative unresolved cases are accepted, not defects.

The final direct-admin guard correctly uses name-match existence separately
from the county's deliberately missing prefecture:
`!is.na(name_index)` and
`(is.na(county_city) | county_city != city_2005)`.

## Boundary of this confirmation

At test time, the optional
`scripts/config/geography_2005_documented_city_changes.csv`
was not present/loaded: `ref$additional` was NULL, with zero additional rows.
This confirmation therefore does **not** certify future entries in that CSV
or the pending final build. No synthetic additional CSV was created.

County-specific partial-territory rules, the reported ASIF ancestor repairs,
mover exclusions, and the final 33 build remain the main audit's separate
work. No expansion of research or review was undertaken.
