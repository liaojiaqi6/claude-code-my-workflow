# ASIF/CESD industry-classification audit

Date: 24 October 2026. Scope: read-only diagnosis of the 1994-to-2002
classification transition. Status: **initial read-only audit complete**,
including four specialist reviews, independent diagnostic-code review and
focused tests. Industry corrections remain proposed, not implemented.

No original or prepared data, classification assignments, mover exclusions,
regression results or slides were changed. All new outputs are aggregate
diagnostics. This is not a corrected industry-panel release.

## Main conclusion

Industry harmonization is necessary **before** interpreting an industry-code
change as a firm changing activity. ASIF already has a conversion; CESD's
supplied numeric fields need a provenance check before any additional recode.
Applying the ASIF conversion blindly to CESD could double-convert codes.

The proposed common reference is **GB/T 4754-2002**, consistent with the
sector definitions in the project's 2005 pollution register. The [NBS 2005
yearbook](https://www.stats.gov.cn/sj/ndsj/2005/html/cn02i.htm) states that the
new classification was used beginning with **2003 regular statistical
reports**. A standard's revision year is not the same as the first survey
year using it, and a supplied cleaned file can already be retrospectively
harmonized. Dataset-specific adoption must therefore be traced.

The [official standards registry](https://openstd.samr.gov.cn/bzgk/std/newGbInfo?hcno=954CC27DCFFB68FE3912D98CC2D305B1)
separately dates publication to 10 May 2002 and effectiveness to 1 October
2002. The environmental statistics authority's 2003 annual-form instructions
also require GB/T 4754-2002; see the [official-source audit](industry_2002_sources.md)
for the MEE source and its limits concerning the 2002 environmental returns.
None of these dates proves whether a subsequently supplied panel was already
retrospectively standardized.

## ASIF: conversion exists and materially affects mover classification

The source panel retains supplied `cic2_code`, `cic3_code`, `cic4_code` and
separate analytical `ind2`, `ind3`, `ind4`. The current R preparation uses
`ind2`, not the unconverted two-digit field.

In 2001 and 2002, respectively:

- Four-digit codes differ in 45,364 and 55,374 observations.
- Two-digit codes differ in 9,536 and 11,692 observations: **21,228 total**.
- Analytical two-/three-digit codes agree with the analytical four-digit
  prefix for every observed row. No supplied-versus-analytical difference
  appears from 2003 onward.

Among 77,283 firms observed in both 2002 and 2003, the supplied two-digit
code changes for 15,813; the harmonized code changes for 5,595. That decline
is evidence that conversion materially changes the measured transition,
not proof that every removed transition was spurious or every remaining one
is genuine activity change.

On the existing geography-versioned ASIF joined panel, before mover
exclusions, the supplied and analytical fields classify 7,625 firm
histories differently from switcher to non-switcher, and 155 in the opposite
direction. Both classify 27,198 as switchers and 113,378 as non-switchers.
These are diagnostic counterfactual flags; **the actual existing exclusions
were not changed**.

Using supplied versus harmonized codes to look up the same 2005 pollution
register changes S/C/B/N classification for 818 source-panel firm-years
under I1 and 875 under I3, all in 2001–2002. These are effects of the already
existing conversion, not new corrections or a count of proven errors.

### Concrete crosswalk issues requiring adjudication

The source review found six repeated unconditional source-code conditions;
three have later conditional disambiguation and three do not. The important
cross-sector unresolved cases are:

- `2673`: assigned `2039` and later overwritten with `2663`, with no later
  disambiguation. The saved 2001–2002 data contain **124 rows** taking `2663`.
  Competing destinations imply sectors 20 versus 26.
- `3387`: assigned `2530` and later overwritten with `3353`, again with no
  later disambiguation. **40 early-year rows** take `3353`. Competing
  destinations imply sectors 25 versus 33.

These are 164 exposed observations, **not 164 established coding errors**.
The literal rule order is proven; the valid destination for each firm still
requires the official correspondence and, where needed, activity evidence.
The same-sector overwrite for `3626` affects 68 early-year rows but cannot
by itself alter the present two-digit mover flag.

Conditional split rules also retain the supplied code when the firm's 2003
code does not select a listed successor. Examples in the saved data include
106 early rows retaining `4041`, 92 retaining `4391`, and 292 retaining
`4392`. Their listed successors can have different two-digit prefixes. The
separate two-/three-digit fallback file has no located production caller.
Full rule evidence and qualifications are in the [ASIF lineage audit](industry_2002_asif_lineage.md).

An industry repair also has an upstream dependency: ASIF's `ind2` determines
the industry/year deflator join **before** real financial outcomes and the
cleaned sample are constructed. A future verified correction must assess
deflator, outcome and sample effects; changing only the R pollution-group
label could leave the project internally inconsistent.

## CESD: supplied codes are internally consistent, but provenance is unresolved

The current CESD preparation uses supplied `cic2_code` directly. All observed
four-digit codes have consistent supplied two-/three-digit prefixes; that
only establishes hierarchy consistency, not correct historical coding.

There are no two-digit changes among 50,853 adjacent 2001–2002 firm pairs
or 51,973 adjacent 2002–2003 pairs. In 2003–2004, 1,603 of 52,011 pairs
change. Zero changes at the revision boundary are not sufficient evidence
of a correct crosswalk; retrospective coding, backfilling or the original
firm-linkage procedure could also produce this pattern.

No local producer of `CESD0110_raw.dta`, construction of `firm_CESD`, or
industry-vintage conversion/backfilling script was found. The early stability
therefore predates the current R mover restriction, but its cause cannot be
identified from the available pipeline. The filename's `_raw` suffix is not
proof that the fields retain their original survey vintages. The missing
input is the **original CESD preparation/matching code or provider
documentation**, ideally retaining pre-conversion annual codes and names.

An exact-label diagnostic flags 3,357 source observations in 2001 and 3,102
in 2002 whose supplied industry name exactly matches a *different* sector
in the 2005 pollution register. Of these, **1,051 and 1,189 observations
remain in the current geography-versioned CESD sample: 2,240 in total**.
There are no such exact-name flags from 2003 onward. Among the retained
flagged cases, code-based versus exact-name-based groups differ for 869
firm-years under I1 and 1,042 under I3.

These are **review flags, not established misclassifications**. Names may
be stale, old classifications may have moved parts of a sector, or numeric
codes may already have been standardized. The diagnostic does not choose
which field is correct and excludes unmatched names from the comparison.
ASIF also has early-year code/name flags, some of which can arise legitimately
when old sector labels are retained after a detailed-code crosswalk.

## Pollution lookup and branch consistency

The small `industry.dta` and `pollution.dta` files agree on their 30 original
2005 industry records. Independent recomputation reproduces the intensity
ratios and all four quartile classifications. Their code/name structure is
consistent with the intended 2002 edition; this does not establish the
coding vintage of every incoming firm-year.

A separate source discrepancy is documented: the Stata sample-preparation
branch uses hardcoded pollution flags, whereas current R I1/I3 use the
stored quartile definitions. The two branches must not be described as
identical replications merely because they read the same lookup. This does
not mean current R estimates were generated by the Stata flags; no branch
was run or altered in this audit. See the [dependency report](industry_2002_pollution_dependencies.md).

## Safe correction strategy, requiring a separate implementation request

1. Preserve supplied code, supplied name, observation year and confirmed
   classification edition separately for each dataset.
2. Establish an official detailed-code correspondence to GB/T 4754-2002.
   Distinguish one-to-one changes, mergers, and splits; do not infer a
   four-digit mapping from the first two digits alone.
3. Map an ambiguous split to a two-digit sector only if every supported
   successor lies in that same sector. Otherwise seek product/activity
   evidence or flag it unresolved. A later observed code is not by itself
   proof of unchanged earlier activity.
4. Derive common two-digit industries from the verified correspondence and
   join I1/I3 pollution groups in that same classification.
5. Recalculate the **existing** industry/city mover exclusions in their
   existing dataset-specific order; do not introduce baseline-frozen firm
   industry assignments or new sample restrictions implicitly.
6. Report assignment and sample changes before any new regressions. Preserve
   the geography-versioned data and historical results as prior versions.

This follows the [NBS correspondence approach](https://www.stats.gov.cn/english/18round/papers/200501/t20050114_44579.html):
one-to-one conversions and mergers can be treated differently from splits
requiring information on principal activity. A complete official
1994-to-2002 concordance has not been retrieved and certified in this
initial audit, so the current replacement list is not treated as validated
ground truth.

The earlier geography verification established geographic assignments and
consistency with the supplied industry fields. It did not independently
certify those fields' historical industry-classification provenance.

## Reproduction

Run `scripts/R/36_audit_industry_2002.R` from the project root with R 4.5.2.
It reads original ASIF/CESD and the sealed geography-versioned panels and
writes only `output/industry_2002_audit/diagnostics/`. The RDS bundle contains
aggregate tables, input/source fingerprints, interpretation caveats and
session information. Input hashes were unchanged across all completed
diagnostic runs. Firm identifiers are not exported in public tables.

Final diagnostic-script MD5: `3516235142fa28a359e4cf0ba39a31db`.
The geography manifest still has MD5 `ad7ba43d4523ffe1ba9e8148fd6338d7`.
The isolated tests in `scripts/R/test_industry_2002_audit.R` pass for missing
code pairs, explicit unknown groups, long-gap versus strict-boundary changes,
literal name matching, and nonmutation. Final RDS/source/input fingerprints
were verified after the last run.

The [independent code review](36_audit_industry_2002_r_review.md) found no
Critical or High defect. Its two diagnostic clarifications were implemented:
the output distinguishes a strict 2002-to-2003 change from one spanning a
longer interval, and exposes missingness separately in the rule-mimicking
switch comparison. The existing two-by-two ASIF counts and adjacent-year
comparisons are unchanged. No new rule was applied to the actual panels.

Supporting reports:

- [Official standards and reporting dates](industry_2002_sources.md).
- [ASIF lineage and unresolved rule conflicts](industry_2002_asif_lineage.md).
- [CESD upstream-provenance limits](industry_2002_cesd_lineage.md).
- [Pollution definitions, fixed effects and selection dependencies](industry_2002_pollution_dependencies.md).
