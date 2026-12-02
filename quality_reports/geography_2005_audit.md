# ASIF and CESD historical-geography audit

Audit started 23 October 2026; completed 24 October 2026.
Reference geography: **31 December 2005**.
Status: **code-level audit, supported corrections, and independent panel
verification complete; unresolved territorial/code cases remain explicitly
held out.** The verification section below certifies this specific data
version, not complete cadastral coverage or new regression results.

## What this changes—and what it does not

This is spatial harmonization, not freezing a firm's location at its 2005
observation. A firm's records are mapped to a common 2005 city framework, then
the existing observed city/industry mover rules are applied again. Targets,
industry definitions, outcomes, estimation specifications and zero-emission
rules are unchanged. No regressions or slides have been regenerated.

The corrected data are saved as a separate version in
`Data/derived/geography_2005_20261023/`. Existing canonical preparation files,
saved regressions and `Slides/separating_so2_cod.pdf` remain historical. The
new version must be selected explicitly in a future estimation run; do not
mix its rows with historical positional `source_row` model IDs.

## Evidence and corrections

- Official Ministry of Civil Affairs snapshots cover 1995, 1999, and every
  year from 2000 through 2009. The end-2005 reference contains 31 provinces,
  333 prefectures and 2,862 county-code entries; province-level totals reconcile
  with the National Bureau of Statistics yearbook. Municipality and
  province-administered county exceptions are explicit.
- The legacy `5333 -> 5305` rule incorrectly sends Nujiang to Baoshan. The new
  mapping retains Nujiang, and never borrows Baoshan's targets when Nujiang's
  target pair is missing.
- Former Nanning prefecture is resolved by county: its five transferred
  counties belong to Nanning, not Chongzuo. The earlier Liuzhou/Laibin
  county-specific correction is preserved. Hezhou/Wuzhou identities are also
  handled by named county, not an undifferentiated old prefecture prefix.
- Jiyuan's old `410881` code does not confer Jiaozuo's target. Its 2005 identity
  is a province-administered county-level city with no ordinary-prefecture
  assignment in this target register.
- Every one of the 1,054,612 cleaned ASIF firm-years uniquely matches the
  earlier ASIF file on firm/year, with agreeing `gqid`. Seven 2006 Keshan rows
  carry `230000000000`, Heilongjiang and the exact county name in the earlier
  fields, but the working code was `430105`. Their corrected county is
  `230229`, city `2302`, province `23`; the original fields remain preserved.
  Another 68 corroborated aggregate-code records gain county identities
  without changing their cities.
- Known Ningxia partial transfers are held unresolved when a county code
  cannot locate a record uniquely in the 2005 city framework. Documented
  splits, uncertainty about boundary continuity, and early use of successor
  codes have different status labels. These are not interchangeable claims.
- Nine exact legacy identities in Foshan, Jiangmen/Xinhui, Wuxi/Xishan and
  Ningbo/Yin are resolved from their State Council orders. Three retain a
  missing successor county because their territory split among districts,
  while their 2005 city assignment is unique.
- The 2007 Midong district combines 2005 Dongshan (`650108`, Urumqi) and
  Miquan (`652303`, Changji). A retrospectively recorded `650109` cannot
  distinguish the two target cities. These observations remain unresolved
  unless an earlier county or reliable site address becomes available.

The independent reference review caught unsafe surviving-prefix and
prefecture-name fallbacks during development. Those fallbacks were removed;
their counterexamples are included in the synthetic tests. Unsupported
historical renamings remain a review queue, not silently inferred assignments.

## Existing sample rules retained

**ASIF:** form the resolved city-target-key and industry joins; flag observed
city or industry switches in that available panel; exclude switching firms;
then require both finite targets. There is still no new requirement for a
firm to appear both before and after the policy. This preserves the existing
ordering in scripts 01/19, including its limitation: unavailable geography
rows disappear before ASIF mover classification. It is not a new claim that
all raw-history ASIF moves can be observed.

**CESD:** use every observed 2001–2009 record to flag any invalid assignment,
city switch or industry switch; exclude the whole firm under the existing
rule; then require a known manufacturing industry, two finite targets, and
at least one pre-policy and one post-policy observation. Zero COD and SO2
emissions are set missing independently in a separate copy, with no extra
row/history deletion. Generation, removal, facilities and prevalidated
removal shares retain their existing definitions.

Changed sample membership therefore reflects corrected or unresolved
geography under the same rules, not a change from mover exclusion to
baseline-location assignment.

## Rebuilt samples

These are independently verified prepared-panel counts, before any regression's
outcome-specific missing-value or singleton exclusions.

| Panel | Historical firm-years | Corrected firm-years | Historical firms | Corrected firms | Corrected cities |
|---|---:|---:|---:|---:|---:|
| ASIF, existing stayer rule and both finite targets | 839,292 | 837,099 | 120,218 | 120,353 | 305 |
| CESD, existing full-history exclusions and pre/post support | 318,926 | 306,006 | 48,048 | 46,321 | 305 |
| CESD, pollutant-specific zero-as-missing copy | 318,926 | 306,006 | 48,048 | 46,321 | 305 |

ASIF loses 3,413 historical firm-years and gains 1,220; its net change is
minus 2,193 firm-years. CESD loses 13,541 and gains 621, a net change of
minus 12,920. The firm counts accompanying row-membership categories must
not be added: an ASIF firm can retain some years and lose other years.
At the distinct-firm level, ASIF loses 58 firms and gains 193; CESD loses
1,813 and gains 86.

One preserved ASIF limitation matters for interpretation: dropping unresolved
geography rows before flagging movers can also remove the years showing an
industry switch. Among firms present in both joined panels, 117 formerly
industry-only switchers and four formerly both-type switchers become
non-switchers in the available corrected history. This is a consequence of
the existing selection order, not evidence that those firms never changed
industry. A raw-history exclusion or baseline-frozen assignment would be a
separate methodological change, not part of this audit.

The ASIF pre-mover joined panel changes from 1,051,068 to 1,046,485 rows.
Among its common rows, the changed city assignments are 7 Changsha-to-Qiqihar
rows, 27 Chongzuo-to-Nanning rows, and 20 Baoshan-to-Nujiang rows. Nujiang's
missing targets are preserved, not imputed. Among rows common to the old
and new **final stayer panels**, neither ASIF nor CESD has a changed target
pair: here the geography correction changes final sample membership, not
the exposures of common retained observations.

The ASIF sample still includes six pre-only firms and one post-only firm;
no pre/post-support rule was added. CESD retains its existing requirement
for at least one year on either side of 2006. In the CESD zero-missing copy,
83,993 COD zeros and 69,369 SO2 zeros are recoded independently. The copy
still contains all 306,006 rows; positive emission readings number 221,423
for COD and 236,137 for SO2, so log-OLS observation counts will differ by
outcome.

## Resolution coverage and remaining work

Every observed 2001–2009 raw-panel row has a crosswalk status. A supported
city assignment is available for 1,046,687 of 1,054,612 ASIF rows (99.25%)
and 704,234 of 717,056 CESD rows (98.21%). This is **code/city identity
coverage**, not proof that every firm's physical site or every historical
boundary has been independently verified.

| Reason no ordinary 2005 city is assigned | ASIF rows | CESD rows |
|---|---:|---:|
| Historical county identity still needs a supported crosswalk | 4,077 | 7,202 |
| Unresolved/unsupported code | 346 | 3,908 |
| Nonstandard county without adequate city corroboration | 0 | 86 |
| Conflicting city or county name | 3 | 0 |
| Boundary-continuity uncertainty | 63 | 90 |
| Documented partial transfer with insufficient location detail | 26 | 66 |
| Verified province-administered county, but no ordinary-prefecture assignment | 3,410 | 1,470 |
| **Total unassigned** | **7,925** | **12,822** |

These are raw rows, not additional final-sample losses. CESD can lose a
whole history when just one row is unresolved; ASIF applies its historical
post-join mover rule. Province-administered counties are not coding errors.
Unsupported renamings and genuine cross-prefecture splits are also not the
same problem. Further release of held rows requires documented county
successors, township/site evidence, or the appropriate target for a
province-administered unit; it must not be accomplished by restoring a
blanket prefix fallback.

## Target verification: exact scope

The checks distinguish three questions:

1. Does a target-register key identify the intended 2005 prefecture or
   municipality? All 330 keys are checked against the official reference.
   Of these, 329 have the exact reference name; the Pu'er/Simao difference
   is documented as a name-only change. There are 305 finite target pairs
   and 25 incomplete pairs. Missing targets remain missing.
2. Does each retained firm-year receive the exact SO2/COD values recorded for
   its corrected city? Both aliases and ASIF static/event interactions are
   rebuilt and checked. Source target values are not edited, imputed,
   trimmed, floored or otherwise transformed.
3. Did each original target document cover exactly the assumed historical
   territory? The audit does **not** independently re-read all original
   disclosure documents or certify every local boundary adjustment. The
   official provenance supplied by the researcher is accepted. Remaining
   territorial questions are explicit, not treated as target-value errors.

`county_verified` means a supported county-code identity, not a cadastral or
firm-address verification. Some retained rows have a supported city identity
but no uniquely resolved county (for example, a documented within-city
county split). Nonstandard suffixes do not become fictitious county codes.

## Verification and release certificate

The separate verifier reconstructed eligibility from the original geography
extracts plus the audited row crosswalk, rather than trusting the prepared
sample's exclusion flags. **941 checks passed; zero failed.** They cover
source/manifests and reference fingerprints, original field preservation,
official county/city membership, province consistency, partial-transfer
holds, exact panel membership, mover exclusions, target joins, industry
definitions, ASIF static/event aliases, and CESD measurement/zero semantics.
Script 34 additionally checked unchanged outcome values on common historical
rows. Both focused synthetic test suites also passed on the final source.

The first verifier attempt stopped at a schema assertion: `cic2_name` exists
on both sides of the ASIF merge, so the panel correctly retains `.x` and
`.y` columns. The verifier was corrected to check the classification-side
`.y` column exactly and still require both fields. Its failed aggregate
report is preserved in `verification/attempt1/`; the data, builder and
sealed panel manifest did not change to obtain the passing result. The
verifier also distinguishes real raw fields from the CESD inventory's
synthetic missing county-name placeholder.

Release identifiers (MD5 fingerprints for reproducibility, not cryptographic
authentication):

- Version: `geography_2005_20261023`.
- Sealed manifest: `ad7ba43d4523ffe1ba9e8148fd6338d7`.
- Final verifier source: `590706144d00c4977c4d1fa72923204e`.
- Verification result: `output/geography_2005_audit/verification/verification_report.rds`;
  human-readable status: `verification_summary.csv` in that directory.

The sealed manifest keeps its preparation-time status. This separate passing
verification, bound to that manifest fingerprint, records its subsequent
independent certification without rewriting the manifest.

All 3,138 consumed/protected files were unchanged during verification, and
the 3,106-file historical output/figure/slide/paper inventory was unchanged.
Pre-preparation preservation is specifically established for the four
historical prepared panels recorded in the build manifest and the original
inputs recorded in the upstream inventory/ancestor manifests; the broader
historical inventory was fingerprinted at the start of verification, not
retroactively before preparation. No regression, figure or slide-generation
step was run.

Independent static R review scored **98/100**, with no open Critical, High
or Medium findings and two Low advisory items. That is a source-review
assessment; the runtime certification is the 941 passing checks above.

## Reproduction and evidence

Run from the repository root with R 4.5.2. Data-only entry points are scripts
29 (inventory), 31 (ancestor audit), 33 (row crosswalk), 34 (staged panel build),
and 35 (independent verification, requiring `--run`). Script 34 refuses to
overwrite an existing corrected version. An unsuccessful staging directory
is not a published data bundle.

The new bundle contains `asif_analysis_sample.rds`, `asif_stayer_sample.rds`,
`asif_firm_switch_flags.rds`, `cesd_stayer_panel.rds`,
`cesd_zero_missing_panel.rds`, `cesd_firm_switch_flags.rds`, and a sealed
`manifest.rds`. The current CESD zero-as-missing analysis should use
`cesd_zero_missing_panel.rds` when estimation is next explicitly requested.

Do not rerun the historical master to obtain this version: it still builds
the historical paths and includes estimation. Use the new data-only entry
points. In particular, an older upstream Stata Keshan recode is documented
rather than rewritten in this audit; the new ancestor-backed crosswalk
corrects the affected records while preserving the historical build's
provenance.

Aggregate evidence is under `output/geography_2005_audit/`: `mapping/`
contains row-status counts and the unresolved queue; `preparation/` contains
sample flows, target-register verification and old/new membership;
`verification/` contains the independently reconstructed checks and counts.

- [Official reference provenance](geography_2005_reference_sources.md)
- [Administrative changes and unresolved boundary evidence](geography_2005_admin_changes_sources.md)
- [Nine additional documented within-city mappings](geography_2005_additional_city_changes.md)
- [Midong's two end-2005 prefecture origins](geography_2005_midong_source.md)
- [Reference-lookup review](geography_2005_reference_lookup_review.md)
- [R implementation review](geography_2005_r_review.md)

Public audit tables contain aggregates only. Firm-level original fields,
crosswalks and exclusion flags remain under the gitignored `Data/` directory.
