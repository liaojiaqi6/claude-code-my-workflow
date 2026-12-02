# Former Liuzhou prefecture: verified county mapping

Verified 2026-10-21. The analysis harmonizes old county records to the city
geography used for the 11th-FYP target merge, not to present-day boundaries.

## Evidence

1. [National administrative codes, GB/T 2260-1999, hosted by Jilin Statistics](https://tjj.jl.gov.cn/tjsj/tjbz/200805/t20080520_5118059.html):
   identifies all ten original six-digit codes under prefecture 452200. The
   indexed full text was inspected; direct retrieval timed out.
2. State Council approval **国函〔2002〕88号, 2002-09-29**, reproduced in
   [Wikisource](https://zh.wikisource.org/wiki/国务院关于同意广西壮族自治区撤销柳州地区设立地级来宾市并调整柳州市行政区划的批复):
   clauses 1–3 establish Laibin and Xingbin (the former Laibin county), while
   clause 4 transfers Luzhai, Rong'an, Rongshui and Sanjiang to Liuzhou city.
   This is a transcription of the primary decision, not a directly retrieved
   State Council-hosted original; its official Gazette link was unavailable.
3. [Guangxi Commerce Department notice, MOFCOM-hosted reproduction, attachment 7](https://policy.mofcom.gov.cn/claw/clawContent.shtml?id=18755):
   supplies the successor county codes and the Liuzhou/Laibin city prefixes,
   including Heshan under 4513. Published in 2013; the attachment states a
   2005-12-31 reference date, although it contains later changes elsewhere.
   Use only the listed Liuzhou/Laibin entries, corroborated by the 2002 decision;
   do not treat this entire attachment as an independently validated 2005 map.

## Crosswalk

| Original code | Original county | Harmonized county code | Target city | Observed 2001 rows |
|---|---|---|---|---:|
| 452201 | 合山市 | 451381 | 4513 来宾市 | 0 |
| 452223 | 鹿寨县 | 450223 | 4502 柳州市 | 11 |
| 452224 | 象州县 | 451322 | 4513 来宾市 | 2 |
| 452225 | 武宣县 | 451323 | 4513 来宾市 | 3 |
| 452226 | 来宾县 → 兴宾区 | 451302 | 4513 来宾市 | 8 |
| 452227 | 融安县 | 450224 | 4502 柳州市 | 2 |
| 452228 | 三江侗族自治县 | 450226 | 4502 柳州市 | 0 |
| 452229 | 融水苗族自治县 | 450225 | 4502 柳州市 | 2 |
| 452230 | 金秀瑶族自治县 | 451324 | 4513 来宾市 | 1 |
| 452231 | 忻城县 | 451321 | 4513 来宾市 | 0 |

Thus 15 observed firm-years belong to Liuzhou, and 14 to Laibin. Changing
4213 to 4513 for the whole former prefecture would still misassign 15 rows.
The county names above come from the code crosswalk, not the original sample's
missing (`.`) county-name field or inference from firm names.

## Implementation scope

The R and Stata preparation paths now use the county-level split. Original
`region_6`, province, historical city name and county-name fields are preserved.
The R sample will be rebuilt to refresh matched target names, both stored
target aliases, event-study interactions and city factors together. Unknown
4522 county codes stop preparation rather than defaulting to Laibin. A
province-consistency assertion checks all matched cities, but does not prove
every within-province historical mapping in the project is correct.

## Execution and validation

The corrected R sample was published after all checks passed on 2026-10-21.
It retains **1,051,068 firm-years, 148,425 firms, and 166 columns**. Exactly 29
city assignments changed: 15 to 4502, 14 to 4513, all in 2001. Province conflicts
fell from 29 to zero; missing targets remain 4,069 rows. All 29 corrected records
have complete targets, bringing diagnostic eligibility to **1,046,999 rows**.

| Destination | Rows | SO2 target | COD target |
|---|---:|---:|---:|
| 柳州市 (4502) | 15 | 29.76 | 9.53 |
| 来宾市 (4513) | 14 | 48.52 | 13.87 |

Targets are the values stored in `Data/Target_11FYP.dta`; their units and original
policy-document provenance were not newly established by this geography check.
All 29 previously had 随州市 (4213), SO2 8 and COD 6.

The all-column comparison found changes in only 11 fields: city, matched target
city name, four target columns/aliases, city factor, and the four 2001 event
interactions. Their changed-row counts are respectively 29 for each geography/
target field, and 10/10/10/7 for COD-both/SO2-both/COD-only/SO2-only event terms.
All other values, including original province/county codes, original names,
outcomes, industry groups, and post-policy interactions, are unchanged. No
firm-year key was added or removed. Unknown county codes fail explicitly.

- Active sample: `Data/analysis_sample.rds`.
- Recoverable original: `Data/backups/geography_20261021T180012/analysis_sample.rds`.
- Full 29-row audit: `output/geography_correction/20261021T180012/corrected_observations.csv`.
- County totals: `output/geography_correction/20261021T180012/county_summary.csv`.
- All 166 fields: `output/geography_correction/20261021T180012/field_comparison.csv`.
- Validation bundle, raw input hashes and session information: same audit directory.

The first verification attempt stopped before publishing because an R comparison
treated Stata label/format attributes as data differences. Both numeric target
vectors matched exactly. The comparison was corrected to test numeric values
exactly, and every validation was rerun on the staged sample before publication.
No failed attempt replaced the active sample.

R and Stata **source mappings** are corrected. The legacy
`Data/analysis_sample.dta` has **not** been rebuilt or overwritten. Existing
outcome regression tables, event studies, and slides are also **not refreshed**;
they should not be represented as results from the corrected sample. This task
refreshes only the R sample and its descriptive joint-design diagnostics.
