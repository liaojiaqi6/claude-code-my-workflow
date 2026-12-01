# CESD industry-classification lineage audit

Date: 2026-10-24. Scope: CESD source-to-panel lineage only. Read-only code,
header metadata and existing aggregate diagnostics; no new raw-data scan,
pipeline execution, model fitting, recode or geography change. This report is
the only file written by this task. The R-review checklist was used to separate
implemented transformations from undocumented data provenance; no quality
score or independent-review claim is assigned.

## Decisive finding

The available CESD path does **not** implement a 1994-to-2002 industry
conversion. It consumes `firm_CESD` and the supplied industry fields, then
creates `cic2 = as.integer(cic2_code)`. No producer of the supplied CESD file or
`firm_CESD`, industry-by-year identifier recipe, numeric-code backfill/freeze,
or original-to-converted CESD record linkage was found in the inspected local
scripts and CESD documentation. This is a bounded absence-of-evidence finding,
not proof that upstream conversion/backfilling never occurred.

The zero early transitions already occur in the supplied source before the
analysis stayer restrictions. Thus the current R23/R34 industry-switch filter
cannot explain them. Static/backfilled early numeric codes with unchanged
names, industry-conditioned upstream matching/IDs, and other upstream
processing remain unresolved explanations. The available code cannot choose
among them. Do not certify CESD as harmonized, apply an extra conversion, or
treat the supplied names as corrective truth on this evidence.

## Fields and implemented lineage

Header-only inspection of [CESD0110_raw.dta](D:/my-project/Data/CESD0110_raw.dta)
and the existing [CESD dictionary](D:/my-project/output/industry_2002_audit/diagnostics/CESD_dictionary.csv)
establish the following. The filename's `_raw` suffix is not evidence of
untouched annual survey codes.

| Field | Supplied meaning/type | What the available code establishes |
|---|---|---|
| `firm_CESD` | Character; no variable label | Consumed as the firm identifier, not constructed locally. |
| `ind_code` / `ind_name` | Character sector/section code (`行业门类代码`) and name | Not the numeric two-digit industry; retained as source fields. |
| `cic2_code` / `cic2_name` | Numeric major-industry code (`行业大类代码`) and character name | The supplied numeric code is the analysis key; its name is not used to correct it. |
| `cic3_code`, `cic4_code` and names | Numeric middle/small-class codes (`行业中类代码`, `行业小类代码`) and character names | Available for diagnostics, not inputs to CESD's local two-digit construction. |
| Derived `cic2` | Integer copy of `cic2_code` | Storage coercion/alias, not a standards crosswalk or a fresh four-digit prefix calculation. |

No `ind2`/`ind3`/`ind4`, `cic2_2003`/`cic3_2003`/`cic4_2003`, or explicit
industry-vintage field appears in the supplied CESD schema. No standard
edition is documented by the inspected variable labels/header attributes.

1. **R22 audits the supplied file.**
   [22_cesd_pollution_audit.R:47](D:/my-project/scripts/R/22_cesd_pollution_audit.R:47),
   lines 47–67, reads the source, exports labels/types, adds `source_row`,
   checks `firm_CESD`–year keys, and groups coverage by supplied `cic2_code`,
   `cic2_name`, `ind_code`. It neither constructs the firm identifier nor
   recodes industry. Identifier-length summaries at line 67 do not document
   how an identifier was formed.
2. **R23 uses supplied numeric two-digit codes.**
   [23_cesd_pollution_behavior.R:93](D:/my-project/scripts/R/23_cesd_pollution_behavior.R:93),
   lines 93–100, reads the file, creates `cic2 = as.integer(cic2_code)`,
   restricts to 2001–2009 and validates supplied firm-year keys. Lines 129–137
   join only `cic2`, `I1`, `I3` from the 2005 pollution register. Consequently
   supplied names survive; the register's `cic2_name` is not substituted.
3. **The local Stata conversion is not evidence of CESD conversion.**
   No CESD source/identifier reference or CESD producer was located in
   `scripts/Stata`. The operational call found is
   [clean_ASIF.do:52](D:/my-project/scripts/Stata/clean_ASIF.do:52), lines 52–64:
   it creates `ind4`, constructs a firm-level 2003 anchor, invokes
   `cic4change94-02.do`, and derives `ind2`/`ind3` from the converted `ind4`.
   This is the ASIF path. The separate
   [cic2&3change94-02.do:162](D:/my-project/scripts/Stata/cic2&3change94-02.do:162),
   lines 162–166, contains missing-four-digit fallback rules conditional on
   `year <= 2002` and `cic2_2003`; no CESD invocation or creation of these
   required anchors was found. Presence of these files does not establish a
   CESD execution history.
4. **The geography-versioned panels preserve this industry construction.**
   [34_prepare_geography_2005_panels.R:213](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:213),
   lines 213–223, reads the same source, aliases `firm_id = firm_CESD`, and
   again copies `cic2_code` to integer `cic2`. Line 231 joins only
   `cic2`/`I1`/`I3`. Lines 248–265 construct measurements and publish
   [cesd_stayer_panel.rds](D:/my-project/Data/derived/geography_2005_20261023/cesd_stayer_panel.rds)
   and [cesd_zero_missing_panel.rds](D:/my-project/Data/derived/geography_2005_20261023/cesd_zero_missing_panel.rds).
   The [measurement helper:13](D:/my-project/scripts/R/geography_2005_cesd_measures.R:13)
   lists measurement fields only; lines 21 and 64 make non-mutating copies,
   and lines 66–80 recode pollutant-specific emission zeros and derived
   emission measures, not identifiers or industry fields.

Two similarly named provenance fields must not be overinterpreted:

- `industry_original` in the geography extract is merely renamed supplied
  `cic2_code`, not a recovered pre-conversion code:
  [29_geography_2005_inventory.R:49](D:/my-project/scripts/R/29_geography_2005_inventory.R:49),
  lines 49–57.
- `code_valid_in_recorded_year` and `code_vintage_status` refer to
  `region_original` and official county-code history, not industry:
  [geography_2005_crosswalk.R:186](D:/my-project/scripts/R/geography_2005_crosswalk.R:186),
  lines 186–190.

## Exact switch and sample rules

[R23:116](D:/my-project/scripts/R/23_cesd_pollution_behavior.R:116), lines
116–127, and [R34:220](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:220),
lines 220–231, flag an industry switch as `uniqueN(cic2) > 1L` within the
supplied firm identifier over its entire observed 2001–2009 history. Whole
firms with an invalid assignment, city switch or industry switch are removed
**before** the numeric industry-register join and target restrictions.

This is neither an adjacent-year-only comparison nor a pre-policy/2005-frozen
industry rule. Changes in sector letters, names, or three-/four-digit classes
within the same two-digit code do not trigger `industry_switch`. Missing
`cic2` makes the firm invalid; missing `cic4_code` alone does not. Manufacturing
eligibility is numeric register membership, not an `ind_code == "C"` test or
an exact-name agreement test. R23 lines 138–151 and R34 lines 233–242 then
require both finite city targets and observations before and from 2006.

Accordingly, any unresolved source-code problem can affect switch-based
membership, register inclusion and I1/I3 assignment; the local checks do not
establish the economic identity of a numeric code. They also cannot reveal
industry switching concealed by upstream identifier construction.

## Existing diagnostic evidence and its limits

No diagnostics were rerun for this report. Main owns full counts and strict
2005-name comparisons.

- The existing [transition table](D:/my-project/output/industry_2002_audit/diagnostics/CESD_analysis_two_digit_transitions.csv)
  reports 0 changes in 50,853 adjacent 2001→2002 pairs and 0 in 51,973
  adjacent 2002→2003 pairs; the 1,938 observed 2001→2003 gap pairs also have
  zero changes. In contrast, 1,603 of 52,011 adjacent 2003→2004 pairs change.
  [R36:92](D:/my-project/scripts/R/36_audit_industry_2002.R:92), lines 92–103,
  sorts by supplied firm ID/year and compares successive observed codes.
  Lines 147–157 obtain source fields and restrict years, without imposing
  stayer eligibility; line 192 runs the analysis-code transition audit.
  Thus early stability predates downstream stayer selection. Later changes
  show that codes are not universally fixed over the complete history, but
  cannot rule out early-period freezing/backfilling or period-specific
  industry-dependent matching/IDs. The `firm_CESD` construction remains
  undocumented; the current scripts only consume or alias it.
- The existing [annual-field table](D:/my-project/output/industry_2002_audit/diagnostics/CESD_annual_fields.csv)
  has no missing supplied two-digit codes and no observed four-to-two or
  four-to-three prefix disagreements. Four-digit codes are nevertheless
  missing every year, including 1,722 rows in 2001 and 1,883 in 2002. The
  comparisons at [R36:158](D:/my-project/scripts/R/36_audit_industry_2002.R:158),
  lines 158–164, test observed numeric relationships, not vintage or economic
  identity. Consistent prefixes could have been created together upstream;
  they are not independent corroboration, and the available producer code
  does not establish how the supplied levels were derived.
- Selected entries in [CESD_code_year.csv](D:/my-project/output/industry_2002_audit/diagnostics/CESD_code_year.csv)
  confirm multiple unrelated supplied names under 2001 numeric code `32`:
  `化学原料及化学制品制造业` with `321/3210`, `造纸及纸制品业` with
  `321/3210`, and `食品制造业` with `324/3240`. Code `40` also appears with
  `化学原料及化学制品制造业` (`402/4020`) and `造纸及纸制品业`
  (`403/4032`). These examples demonstrate a non-unique code/name association
  despite agreeing numeric prefixes; they do not identify the correct code
  or prove that names are original, accurate, or merely stale.
- Main's updated exact-label diagnostic reports 3,357 CESD rows in 2001 and
  3,102 in 2002 whose supplied two-digit name exactly matches a different
  2005 pollution-sector code, with zero from 2003 onward. These counts are
  supplied by main, not independently recomputed here. Treat them as
  conflicts to explain, not automatic coding errors: old aggregate labels
  can remain beside legitimate reclassified subclasses. Neither the names
  nor the numbers should be selected as truth by assumption. Retained-sample
  conflict totals and comparison with ASIF are main's separate work.

The combined early stability and early name conflicts are consistent with an
upstream numeric recode/freeze that left names unchanged, but do not establish
that mechanism. A label problem, source merge/matching issue, classification
revision, or other preprocessing could produce overlapping symptoms. No
local CESD code was found that backfills numbers while preserving old names.

## Proven preservation versus unresolved classification

The already-completed [verification_tests.csv](D:/my-project/output/geography_2005_audit/verification/verification_tests.csv)
records passing CESD base/zero `expected.cic2`, `raw.industry_original` and
`raw_ind_code` checks on 306,006 retained rows. It also records unchanged
base-to-zero `cic2_code/name`, `cic3_code/name`, `cic4_code/name`, and
`ind_code/name`. These cached checks support faithful downstream preservation,
not correctness of the supplied industry identities or vintage. They are not
a fresh source comparison of every higher-digit/name field in this audit.
Script35 was not rerun or changed.

The published manifest records source CESD MD5
`334eb6bd89c15b1b59b7bea786fcc018` (not rehashed from the large raw file here).
The inspected published manifest MD5 is `ad7ba43d4523ffe1ba9e8148fd6338d7`;
the frozen script35 MD5 is `590706144d00c4977c4d1fa72923204e`. File identity
does not provide missing upstream lineage.

What remains unresolved is the actual standard vintage by year/row, whether
or how many times CESD was converted before delivery, whether early codes
were backfilled/frozen, whether supplied names were left stale, and whether
firm matching/ID creation used industry. No original-versus-converted CESD
pair or documented reversible roundtrip was located. The visible R path
adds no conversion; that is not proof of either upstream non-conversion or
successful single conversion. A second year-based conversion could be wrong
if the supplied values were already harmonized; doing nothing could preserve
mixed vintages if they were not.

## Minimal recommendation

Keep historical and geography-versioned panels/results frozen. Describe CESD
industry as **supplied numeric classification, upstream vintage and identifier
construction unverified**, with the documented early stability and code/name
conflicts. Do not apply an ASIF crosswalk to CESD, repair codes from names, or
derive replacement codes from prefixes on the present evidence.

The next useful evidence, if obtainable, is the original CESD preparation/
matching script or provider documentation explaining `firm_CESD`, code
standardization and any fixed-year/backfill treatment, ideally with original
annual code/name fields and a documented before/after correspondence. Until
then, report the uncertainty and main's aggregate exposure diagnostics.
Any later implementation would require separate authorization and versioned
fields retaining both supplied and validated codes/names; none is proposed
for execution in this initial audit.
