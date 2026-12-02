# Four documented intra-city administrative-change clusters

Verified 2026-10-24. Scope is limited to Foshan 2002, Xinhui 2002, Wuxi/Xishan 2000, and Ningbo/Yin county 2002. The deliverable is an exact-code evidence allowlist, not a generic historical-prefix fallback. No model, pipeline, or firm-level data was run or edited.

## Mapping delivered

The companion file is `scripts/config/geography_2005_documented_city_changes.csv` with exactly the requested columns: `code,city_2005,county_2005,source_url,note`. `code` and a nonmissing `county_2005` are six-digit identifiers; `city_2005` is the four-digit prefecture identifier used by the geography audit. Literal `NA` means that the **2005 city is resolved but the successor county is not unique**. It must not be interpreted as an unresolved city.

| Exact old code | Official historical identity | city_2005 | county_2005 | Reason |
|---|---|---|---|---|
| `320283` | 锡山市 | `3202` 无锡 | `NA` | Source territory split among 锡山、惠山、滨湖 |
| `330227` | 鄞县 | `3302` 宁波 | `330212` 鄞州 | Entire county used for the new district |
| `440602` | 佛山市城区 | `4406` 佛山 | `440604` 禅城 | Entire source district incorporated into 禅城 |
| `440603` | 佛山市石湾区 | `4406` 佛山 | `440604` 禅城 | Entire source district incorporated into 禅城 |
| `440681` | 顺德市 | `4406` 佛山 | `440606` 顺德 | Entire county-level city used for the new district |
| `440682` | 南海市 | `4406` 佛山 | `NA` | 南庄镇 → 禅城; remainder → 南海 |
| `440683` | 三水市 | `4406` 佛山 | `440607` 三水 | Entire county-level city used for the new district |
| `440684` | 高明市 | `4406` 佛山 | `440608` 高明 | Entire county-level city used for the new district |
| `440782` | 新会市 | `4407` 江门 | `NA` | 棠下、荷塘、杜阮 → 蓬江; remaining listed towns → 新会 |

The orders support all nine city assignments. Six rows have a unique destination county/district; three intentionally do not. A many-to-one merger such as 城区 + 石湾 → 禅城 is not ambiguous for either individual source district. Conversely, 南海、新会、锡山市 must not be assigned wholesale to the most similarly named successor district.

## Primary orders

All four full texts were retrieved directly from the official State Council Gazette pages over HTTPS. Wikipedia's change lists were used only to discover the links, not as final evidence. The web reader returned access errors, but direct official HTML retrieval succeeded. No downloaded evidence files were written outside the two assigned deliverables.

### Foshan: 国函〔2002〕109号, approved 2002-12-08

[国务院关于同意广东省调整佛山市行政区划的批复](https://www.gov.cn/gongbao/content/2003/content_62539.htm), published in the 2003 Gazette, issue 3, establishes:

- 禅城区 from the former 城区、石湾区 and 南海市南庄镇.
- 南海区 from former 南海市 **excluding 南庄镇**.
- 顺德区、三水区、高明区 using the complete territory of their respective former county-level cities.

Therefore all six exact old identities remain within 2005 佛山 `4406`, but `440682` has two 2005 district destinations (`440604`, `440605`). The Gazette's publication year is not the approval year. This is not simply six renamings: it includes a merger and a township transfer.

### Xinhui: 国函〔2002〕56号, approved 2002-06-22

[国务院关于同意广东省撤销新会市设立江门市新会区的批复](https://www.gov.cn/gongbao/content/2002/content_61635.htm), 2002 Gazette, issue 22:

- 新会区 receives 会城、大泽、司前、沙堆、古井、三江、崖门、双水、罗坑、大鳌、睦洲十一镇 from former 新会市.
- 棠下、荷塘、杜阮三镇 go to 江门市蓬江区.

Thus old `440782` resolves to 江门 `4407`, but its successor county is `{440705,440703}` and must be `NA` without finer geography. Mapping all old 新会市 to `440705` would lose the three-town exception.

### Wuxi/Xishan: 国函〔2000〕133号, approved 2000-12-21

[国务院关于同意江苏省调整无锡市部分行政区划的批复](https://www.gov.cn/gongbao/content/2001/content_61239.htm), published in the 2001 Gazette, issue 4:

- Abolishes county-level 锡山市 and places fourteen of its towns in the new 锡山区 and twelve in the new 惠山区.
- Places another nine former 锡山市 towns, together with former 马山区, into 无锡市郊区.
- Renames 无锡市郊区 to 滨湖区.

The 2005 destinations of old `320283` are `320205` 锡山、`320206` 惠山、`320211` 滨湖, all within 无锡 `3202`. This is a three-way county split, not a one-to-one 锡山市 → 锡山区 rename.

Important code-reuse guard: the 1995/1999 reference identifies `320205` as **马山区**, whereas the 2000–2009 reference identifies that same numeric code as **锡山区**. No unconditional `320205 → 320211` row is added to the yearless CSV. Likewise, no additional source-code rule is inferred for `320211`; the task's added legacy key is `320283` only. One town name in the retrieved official HTML is rendered merely as “东”; the allowlist does not rely on resolving that township's spelling or assigning any individual town.

### Ningbo/Yin county: 国函〔2002〕8号, approved 2002-02-01

[国务院关于同意浙江省撤销鄞县设立宁波市鄞州区的批复](https://www.gov.cn/gongbao/content/2002/content_61960.htm), 2002 Gazette, issue 8, explicitly establishes 鄞州区 from the entire former 鄞县 territory. Therefore `330227 → 330212`, within 宁波 `3302`, is supported for this change. Do not substitute the modern, later-reorganized 鄞州 boundary for the 2005 district.

## Exact-code reference verification

The existing verified reference files were read without modification:

- `output/geography_2005_audit/reference/county_reference_1995.csv` and `county_reference_1999.csv`.
- `output/geography_2005_audit/reference/mca_2000_2009_code_history.csv`.
- `output/geography_2005_audit/reference/county_reference_2000.csv`, `county_reference_2002.csv`, and `county_reference_2005.csv` for transition/baseline checks.

These are independently collected official MCA snapshots, not name-inferred mappings. Their primary source URLs are [1995](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220913.html), [1999](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220921.html), [2000](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220923.html), [2002](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220927.html), and [end-2005](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220935.html). The previously verified cached references, rather than new downloads of those pages, were used in this bounded task.

| Exact source code list | In 1995 and 1999 | Presence in the 2000–2009 year-end code history | Parent identity verified |
|---|---|---|---|
| `320283` | 锡山市 in both | Absent in all 2000–2009 snapshots | 无锡 `320200` |
| `330227` | 鄞县 in both | 2000 and 2001 only | 宁波 `330200` |
| `440602,440603,440681,440682,440683,440684` | 城区、石湾、顺德、南海、三水、高明, respectively | 2000 and 2001 only | 佛山 `440600` |
| `440782` | 新会市 in both | 2000 and 2001 only | 江门 `440700` |

The end-2005 reference independently confirms all eleven possible destination districts and their parents: `320205,320206,320211`; `330212`; `440604,440605,440606,440607,440608`; `440703,440705`. The CSV uses a county code only where the order maps the complete source territory to one of those destinations.

## Integration and verification limits

- Match the **exact six-digit key**, not its prefix. The nine rows are the entire allowlist; no wildcard, implicit neighboring-code coverage, or generic fallback is authorized.
- Preserve code-vintage flags. A legacy key may support a 2005 city assignment while being absent from the observation year's official code list. The rule does not make that key contemporaneously valid.
- Apply existing explicit partial-transfer/vintage exceptions before general rescue logic. These four documented changes support city-only recovery for their exact keys; they do not weaken other clusters' quarantine rules.
- `NA` is a deliberate county-level missing value, not a failure to establish the city. Do not fill it from similar names, modern labels, or the largest successor district.
- Approval dates are verified above. Local handover dates and dataset adoption dates were not researched or invented; the requested schema has no year-bound fields.
- No missing primary order remains among these four clusters. The unresolved detail is the individual county destination for the three split sources, intentionally represented as `NA`.
- Checks for the delivered file: exact five-column schema; nine unique six-digit keys; all keys found with matching identity in both 1995 and 1999; six nonmissing target counties found under the stated end-2005 cities; exactly three `NA` county values; four HTTPS primary-order URLs; no rows outside the authorized clusters.

The spreadsheet skill informed the typed-identifier, explicit-missing-value, and row-level provenance checks. The user-specified configuration CSV and two-file scope override workbook-format defaults. Main integration and model execution remain outside this sidecar.
