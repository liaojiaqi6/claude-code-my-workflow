# Official historical administrative-code reference sources

Scope: reference-source collection for the ASIF/CESD end-2005 geography audit.
No firm data, pipeline changes, mover-rule changes, or regressions are included.
All downloaded evidence and derived reference files belong under
`output/geography_2005_audit/reference/`.

## Reference work plan

The parent plan is `quality_reports/plans/2026-10-23_historical_geography_2005_audit.md`.
This independent task will verify official source identity and reference dates,
retrieve comprehensive 2005 codes and available 2001–2009 snapshots, parse
county/prefecture relationships with explicit exceptions, and validate coverage
and provenance. This report and the designated reference folder are the only
write targets.

Status: complete. Collected and parsed official MCA year-end snapshots for
2000–2009, including a verified comprehensive end-2005 mainland baseline.
The bounded follow-up is also complete: official 1995 and 1999 snapshots were
retrieved and parsed into a separate pre-2000 supplement. All 80 pre-existing
reference evidence/output files remain byte-for-byte unchanged; only the
reference parser's allowed-year and expected-province-count guards were extended.
Access date: 2026-10-23 (Asia/Shanghai). Exact UTC retrieval timestamps and
SHA-256 hashes are retained in the reference validation JSON files.

## Usable files

All paths below are under `D:/my-project/output/geography_2005_audit/reference/`.

| File | Use |
|---|---|
| `county_reference_2005.csv` | Preferred compact baseline: 2,862 county code/name/province/prefecture records, with municipality and province-administered/special flags. |
| `mca_2005_codes.csv` | All 3,226 official 2005 province, prefecture, and county entries; use this to recognize prefecture-level codes as well. |
| `mca_2005_county_to_city.csv` | County baseline with explicit mapping rule, source row, reference date, and URL. |
| `county_reference_2000.csv`, `county_reference_2001.csv`, `county_reference_2009.csv` | Requested early/late endpoint references. Equivalent compact files exist for every intervening year. |
| `mca_2000_2009_code_history.csv` | 32,241 code-year entries retaining each year's name and parent. This is an annual code history, not a cross-year territorial crosswalk. |
| `mca_2000_2009_code_presence.csv` | 3,567 distinct codes, observed years, names, and 2005 presence. Of these, 341 are absent from the 2005 list. |
| `mca_pre2000_codes.csv` | Separate 6,433 code-year records from only the official 1995 and 1999 snapshots; same full schema as the 2000–2009 history. No cross-year name matching. |
| `county_reference_1995.csv`, `county_reference_1999.csv` | Compact county references for the two additional years, with the same fields and exception flags as the 2005 baseline. |
| `pre2000_validation_summary.json` | Earlier-year source URLs, dates, hashes, counts, and the requested old-code evidence. |
| `pre2000_preservation_check.json` | Before/after SHA-256 verification: all 80 existing reference evidence/output files unchanged. |
| `mca_2005_nbs_province_count_validation.csv` | Independent NBS/MCA prefecture and county counts for all 31 mainland provinces. Every comparison passes. |
| `reference_validation_summary.json` | Annual coverage, exact official URLs, source hashes, and retrieval timestamps. |
| `mca_YYYY_official.html`, `mca_YYYY_headers.txt` | Original official HTML bytes and HTTP metadata for each year. |
| `mca_YYYY_codes.json`, `mca_YYYY_validation.json` | Full machine-readable extracts and per-year provenance/validation. |
| `parse_mca_reference.mjs`, `assemble_reference_history.mjs` | Reproducible reference-only parsing and validation. No firm-data access. |

CSV files are UTF-8 with BOM; JSON is UTF-8. Import all code columns as text.
The compact schema is `code`, `name`, `province_code`, `province_name`,
`prefecture_code`, `prefecture_name`, `reference_city_code`,
`reference_city_name`, `municipality`, `province_administered_or_special`,
`reference_date`, `source_url`. Codes have six digits; the province code is
the official six-digit code ending in `0000`.

## Official sources and actual dates

The decisive source is the [MCA end-2005 administrative-code table](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220935.html).
The heading explicitly establishes 2005-12-31 as the reference date. Its
footnotes identify the 2006 administrative-division handbook and the national
administrative-code standard as the basis, and exclude Hong Kong, Macao, and
Taiwan. This is a retrospective official year-end list, not a 2017 geography
inferred from the URL and not a yearbook-2005 table describing 2004.

The downloaded 2005 file is 1,647,701 bytes. SHA-256:
`ddda8d365429a62ea726e80b7344d52eafbd351f3bb09c8066102cd6ea2b3a38`.
It was retrieved at `2026-10-23T15:10:44.274Z` (23:10:44.274 China time).
The HTTP `Last-Modified` value is `2023-04-06 07:15:34 GMT`; that is server
metadata, not the table's reference date or a proven original publication date.
The HTML itself supplies no original release date. No original 2005/2006
publication timestamp is asserted.

Every following link was downloaded directly from the ministry's domain and
its own table heading checked for December 31 of the stated year. All contain
31 mainland provincial units. Per-year footnotes refer to the next year's
administrative-division handbook and the national standard. Exact retrieval
times and hashes are in `reference_validation_summary.json`.

| Reference date | Official MCA table | Prefectures | County entries | Total entries |
|---|---|---:|---:|---:|
| 2000-12-31 | [2000](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220923.html) | 333 | 2,861 | 3,225 |
| 2001-12-31 | [2001](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220925.html) | 332 | 2,861 | 3,224 |
| 2002-12-31 | [2002](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220927.html) | 332 | 2,860 | 3,223 |
| 2003-12-31 | [2003](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220928.html) | 333 | 2,861 | 3,225 |
| 2004-12-31 | [2004](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220930.html) | 333 | 2,862 | 3,226 |
| 2005-12-31 | [2005](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220935.html) | 333 | 2,862 | 3,226 |
| 2006-12-31 | [2006](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220936.html) | 333 | 2,860 | 3,224 |
| 2007-12-31 | [2007](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220939.html) | 333 | 2,859 | 3,223 |
| 2008-12-31 | [2008](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220941.html) | 333 | 2,859 | 3,223 |
| 2009-12-31 | [2009](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220943.html) | 333 | 2,858 | 3,222 |

The [NBS China Statistical Yearbook 2006, table 1-1](https://www.stats.gov.cn/sj/ndsj/2006/html/A0101C.HTM)
explicitly describes end-2005. It reports 333 prefecture-level units and 2,862
county-level units, including 283 prefecture-level cities. Consequently,
"333 prefectures" must not be described as "333 cities." This table supplies
province-level counts, not county codes. Its downloaded original is
`nbs_yearbook2006_table1_1_end2005.html`; its release day is not stated.
Both county and prefecture counts match the MCA extraction in every mainland
province, not merely in the national total.

The [NBS 2004 economic-census coding explanation](https://www.stats.gov.cn/zt_18555/zdtjgz/zgjjpc/dycjjpc/pcfa/202303/t20230306_1935317.htm)
is displayed as published `2004-11-01 15:29:04`, although the migrated URL
contains 2023. It explains the province/prefecture/county positions in six-digit
codes and municipal district/county aggregation codes. Archived locally as
`nbs_2004_coding_rules.html`. This supports the structural interpretation of
codes; it does not prove cross-year territorial equivalence.

## Bounded pre-2000 supplement: 1995 and 1999

Both official MCA URLs returned HTTP 200 and full UTF-8 Excel-exported HTML.
Each heading explicitly gives December 31 of its own year; these are not
tables dated by their URL or HTTP modification timestamp. Their footnotes
cite the next year's administrative-division handbook and the national code
standard, and exclude Hong Kong, Macao, and Taiwan.

| Reference date | Official MCA source | Provinces | Prefectures | County entries | All entries |
|---|---|---:|---:|---:|---:|
| 1995-12-31 | [1995](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220913.html) | 30 | 334 | 2,849 | 3,213 |
| 1999-12-31 | [1999](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220921.html) | 31 | 331 | 2,858 | 3,220 |

The 1995 table lists Chongqing as `510200` within Sichuan, not as a provincial
municipality. Therefore its province-count check is 30, not 31. The existing
parser needed only an extension of the allowed-year guard and this count
check; the code/name extraction and same-year parent rules did not change.
Neither the 2000–2009 builder nor its outputs were rerun or rewritten.

Retrieval/provenance details:

- 1995: `2026-10-23T15:25:44.729Z`; 1,850,417 bytes; SHA-256
  `ecef7f622bd79cb88c23b8a8e106bb44fa0162415c12a584dcfa9f64b21f9de7`;
  HTTP `Last-Modified: Thu, 06 Apr 2023 07:15:31 GMT`.
- 1999: `2026-10-23T15:25:47.257Z`; 1,670,099 bytes; SHA-256
  `83ee63ddde3b4fd02a4272c4f139fd71dc6078d69a9d67da42395623ba611e83`;
  HTTP `Last-Modified: Thu, 06 Apr 2023 07:15:32 GMT`.
- Original HTML, response headers, full/compact CSV, JSON, and validation
  files use the existing `mca_YYYY_*` and `county_reference_YYYY.csv` naming
  conventions. Original publication days are not established by these files.

Requested old-code evidence is directly visible in the [1995 official table](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220913.html):

| Code | Official 1995 name | Level / coded parent |
|---|---|---|
| `410881` | 济源市 | County-level city; prefix parent `410800` 焦作市 |
| `452300` | 桂林地区 | Prefecture-level unit; its county records are retained |
| `452500` | 玉林地区 | Prefecture-level unit; its county records are retained |
| `530200` | 东川市 | Prefecture-level city; no county-level `5302xx` entry occurs in this snapshot |

In the [1999 official table](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220921.html),
`410881`, the `4523xx` and `4525xx` families, and `530200` are absent.
It contains `419001` 济源市 (flagged without a prefecture parent),
`450300` 桂林市, `450900` 玉林市, and `530113` 东川区 under `530100` 昆明市.
These are inventory observations, not a claim that each old territory maps
one-to-one to a listed later unit. In particular, a prefecture-only old code
does not establish the validity or identity of every possible county suffix.

An independent standard-library HTML parser reproduced all 6,433 ordered
code/name pairs exactly. Both compact county CSVs and the combined pre-2000
CSV passed read-back checks. Unlike 2005, these earlier-year counts were not
separately reconciled to a statistical-yearbook control table; they describe
the successfully parsed official snapshots. The search ended after these two
requested downloads and their validation, with no additional evidence crawl.

The supplement performs **no name-only matching**. Generic names such as
城区, 郊区, 市中区, or 新市区 remain legitimate source records keyed by year
and code, but must not become automatic cross-year matches merely because a
filtered candidate set makes the name unique. Historical parent, level, and
territorial-change evidence must constrain any later matching performed by
the main audit. No such matching or target assignment was added here.

## Parsing and parent construction

The MCA sources are complete Excel-exported HTML tables, not scanned images.
They contain a leading blank layout column, numerous empty cells, font tags
inside the heading, trailing whitespace on some code cells, and explanatory
footnotes. The parser extracts a cell containing exactly six digits and the
following name cell. It removes markup, decodes entities, and normalizes
whitespace; it does not modernize names, fix apparent source spellings, or
substitute a different vintage. `source_html_row` records the one-based source
table-row position. The NBS control table declares GB2312 and was decoded
with GB18030; the MCA tables are UTF-8.

The source publishes code/name pairs. Parent and reference-city fields are
derived, clearly labeled fields, not additional ministry-published columns:

- For ordinary counties, the four-digit prefix plus `00` must be an existing
  prefecture record in the *same annual snapshot*. A province record is never
  accepted as a prefecture.
- For Beijing, Tianjin, Shanghai, and Chongqing, `prefecture_code` stays blank.
  `municipality=true`; `reference_city_code` is respectively `110000`,
  `120000`, `310000`, or `500000`. These are analytic city identifiers using
  official municipality codes, not invented prefecture units. The 2005 counts
  are 18, 18, 19, and 40 county units (95 total).
- For 25 end-2005 province-administered/special county units, both prefecture
  and reference-city fields stay blank. The flag is true; the full extract
  retains `direct_county_code6` and `needs_review=true`. These comprise Jiyuan,
  four Hubei units, sixteen Hainan units, and four Xinjiang units. No synthetic
  `xx9000` prefecture or policy target is assigned.
- Early Hainan county codes such as `460001` have a province prefix without a
  prefecture parent. They are flagged too; simply truncating their code would
  incorrectly label Hainan province a city.

The 2005 county reference therefore has 2,742 ordinary prefecture-parent
records, 95 municipality records, and 25 explicitly unassigned special records.
Prefecture-level units without county subdivisions remain in the all-level
code list; a county-only join is not a sufficient check of every location key.

## Verification completed

- Exact six-digit format, nonempty names, no replacement-character decoding
  failures, unique codes within each year, and 31 provinces in all ten files.
- Every derived parent exists in the relevant source year; municipality and
  province-direct exceptions checked separately.
- All 31 NBS end-2005 province county totals and prefecture totals agree with
  the extracted MCA list. National totals agree as well.
- A second parser using Python's standard-library `HTMLParser`, independent
  of the JavaScript row/cell regex extraction, reproduced every ordered
  code/name pair in all ten original HTML files exactly (32,241 pairs).
- Every compact CSV was read back with a CSV reader; county counts agree
  with the corresponding full extract. Original HTML and hashes are retained.

## Limits for ASIF/CESD harmonization and target checks

These lists establish annual official code/name inventories and their coded
parents. They are not polygon boundaries, a legal change-event register, or a
completed historical county-to-end-2005 territorial crosswalk. First/last
observed years in the presence table are snapshot observations, not legal
effective dates. The separate 1995/1999 supplement provides two earlier
observations, not continuous pre-2000 coverage or evidence for every code
already abolished before end-2000. Annual lists may also differ from codes
actually used in a survey's midyear or lagged statistical system.

For example, the [2001 official snapshot](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220925.html)
places 鹿寨县 (`452223`) and 武宣县 (`452225`) under 柳州地区 (`452200`).
The [2005 snapshot](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220935.html)
lists 鹿寨县 as `450223` under 柳州市 (`450200`), but 武宣县 as `451323`
under 来宾市 (`451300`). This demonstrates why a blanket replacement of the old
prefecture prefix cannot supply the historical crosswalk. Matching names
suggests candidates; separate government change notices must establish
territorial continuity and the effective date before operational recoding.

The MCA table inventories administrative units and does not list every
statistical aggregate or extension that may occur in ASIF/CESD. In particular,
generic municipal aggregation entries such as `110100`/`110200` are absent.
Absence from the baseline can mean an old/new administrative code, an aggregate,
a statistical extension, or an erroneous field; it is not by itself proof that
a firm moved or that a code is invalid. Conversely, unchanged codes/names do
not rule out transfers of part of a county's territory.

The reference-city fields do not allocate SO2/COD targets. Municipality,
province-direct, and special units require explicit correspondence to the
policy target register. Prefecture name normalization, aliases, and target
territory must be checked independently. Existing mover exclusions remain
outside this task and were neither changed nor recomputed. No regressions
were run and no pipeline, input data, or prepared panel was touched.

## Access and provenance limitations

The web text reader could not fetch several ministry URLs even though direct
HTTPS retrieval returned the complete HTML successfully. The older
`/article/sj/...` archive paths failed; the working official tables are under
`/mzsj/tjbz/a/201713/`. The original NBS archive index
`https://www.stats.gov.cn/sj/tjbz/xzqhdm/` returned HTTP 404. Current MCA
navigation and older index templates were insufficient to locate all tables.
Search-index and public repository links were used only as discovery aids;
no third-party code list was downloaded or used as final evidence. All final
code/name records come directly from the official MCA URLs above.

The file `mca_historical_index.html` preserves a legacy index template whose
script redirects to an obsolete address; it is not a data table.
`mca_statistics_index.html` preserves a ministry statistical-bulletin index
examined during discovery. Neither is an accepted code-list source. Government
materials pointing to a *June 30, 2005* NBS list were not used as a year-end
baseline. No inference of a 2005 code list was made from a page's publication
year, a search-engine date, or a later page displaying an older national
standard title.

## Reproduction

Run from `D:/my-project`:

```powershell
node output/geography_2005_audit/reference/parse_mca_reference.mjs 2005
node output/geography_2005_audit/reference/assemble_reference_history.mjs
```

To reparse another downloaded year, pass its year and the exact official URL
from the source table above. The scripts read and write only the reference
folder. They do not download anything or inspect the firm-code inventories.

To reproduce only the bounded earlier-year supplement, leaving every
2000–2009 output untouched:

```powershell
node output/geography_2005_audit/reference/parse_mca_reference.mjs 1995 https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220913.html
node output/geography_2005_audit/reference/parse_mca_reference.mjs 1999 https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220921.html
node output/geography_2005_audit/reference/assemble_pre2000_reference.mjs
```
