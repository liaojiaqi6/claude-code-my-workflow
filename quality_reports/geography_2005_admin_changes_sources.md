# Official-evidence sidecar: county geography to end-2005 prefectures

Evidence reviewed 2026-10-23. This is a source/target provenance report, not an implemented crosswalk. Only this Markdown file was written; no firm-level data, scripts, models, or other agents' changes were modified.

## Immediate partial-transfer rules

The table is bounded to the audited 2001–2009 window. `ambiguous` means county code alone cannot allocate every location to one **2005** prefecture; it does not mean every observed record is misallocated. Candidate prefectures are four-digit codes. Annual transition years are conservatively included where within-year timing or the data's boundary vintage is unknown.

**Code correction: 陶乐县 is `640222`; `640223` is 惠农县.** The government-hosted GB/T 2260-1999 table distinguishes them. Do not attach the Taole split to `640223` merely because it was called Taole in an earlier discussion. [Historical code table](https://tjj.jl.gov.cn/tjsj/tjbz/200805/t20080520_5118059.html).

| code | year_min | year_max | city or ambiguous | Evidence and interpretation | sourceURL |
|---|---:|---:|---|---|---|
| `640222` 陶乐 | 2001 | 2004 | ambiguous `{6401,6402}` | Confirmed split: 月牙湖乡 → 银川兴庆; 红崖子乡、高仁乡、马太沟镇 → 石嘴山平罗. Approval 2003-12-31; include transition 2004 conservatively. | https://www.gov.cn/gongbao/content/2004/content_63116.htm |
| `640324` 同心 | 2001 | 2004 | ambiguous `{6403,6405}` | Official county history dates 喊叫水、下流水 → 中卫 to 2004. Pre-transfer county includes land in both 2005 cities; exact handover day not established. | https://www.tongxin.gov.cn/zjtx/txgk/lsyg/201802/t20180201_684390.html |
| `640322` 中宁 | 2001 | 2003 | ambiguous `{6403,6405}` | **Documented transfer year is 2003**, not 2004: 土窑子、头道沟、三道沟、营盘井一带约39.02平方公里 → 红寺堡/吴忠; retained 中宁 → 中卫 by 2005. Include 2003 transition. | https://www.hongsibu.gov.cn/zjhsb/hsbgk/lsyg/201712/t20171208_628432.html |
| `640322` 中宁, stale code | 2004 | 2009 | ambiguous unless post-carve-out footprint proved | Persistence of the old code does not prove a new boundary. Hold if it denotes the pre-2003 county, or its boundary vintage is unknown. This is a provenance guard, **not** evidence that the transfer occurred throughout 2004–09. | https://www.hongsibu.gov.cn/zjhsb/hsbgk/lsyg/201712/t20171208_628432.html |
| `640522` 海原 | 2008 | 2009 | ambiguous `{6404,6405}` | Receives 原州 territory belonging to 固原 in 2005, while retaining original 海原 in 中卫. Unchanged recipient code does not mean unchanged geography. | https://www.nxzw.gov.cn/zwgk/bmxxgkml/stjj/fdzdgknr_50012/tjxx_50028/201811/t20181101_1146124.html |
| `640324` 同心 | 2008 | 2009 | ambiguous `{6403,6405}` | Receives 海原兴隆乡, which belonged to 中卫 in 2005; original retained 同心 belongs to 吴忠. | https://www.tongxin.gov.cn/zjtx/txgk/lsyg/201802/t20180201_684390.html |
| `640222` 陶乐, stale code | 2005 | 2009 | ambiguous `{6401,6402}` unless location resolved | The abolished old county was split; do not release a later record merely because its observation year is after the reorganization. No such later rows were seen in the supplied inventories. | https://www.gov.cn/gongbao/content/2004/content_63116.htm |

For `640324` in 2005–2007, the contemporaneous retained county maps to `6403` on the documented events. **If source provenance instead preserves the pre-2004 county footprint, retain ambiguity in those years too.** The unchanged code cannot by itself distinguish those encodings. Similarly, a nominal successor code must not be used to erase known pre-split geometry.

The audit's proposed pre-2004-through-transition-2004 quarantine is supported for Tongxin and conservatively appropriate for Taole. This is an audit judgment, not a separate restriction explicitly chosen by the user. For Zhongning, evidence establishes a **2003** carve-out: the documented window is 2001–2003, with 2004 and later old-code records held under the stale/unknown-vintage rule above. No exact implementation day was established for the local 2003 or 2004 transfers. The 2008–2009 recipient quarantine is supported; no narrower month-specific release is certified.

### Controls: boundary changes that do not establish a cross-2005-city split

| code | year_min | year_max | city or ambiguous | Reason | sourceURL |
|---|---:|---:|---|---|---|
| `640221` 平罗 | 2001 | 2009 | `6402`, for documented changes | 2002 losses 隆湖吊庄乡、崇岗乡长胜/九泉/潮湖三村 → 大武口; 2003 approval's Taole receipts also lie within 2005 石嘴山. County-boundary flag, not a cross-prefecture exception on this evidence. | https://www.gov.cn/gongbao/content/2002/content_61820.htm |
| `640223` 惠农 | 2001 | 2009 | `6402`, nominal successor `640205` | 惠农县 + 石嘴山区 → 惠农区. Do not confuse with 陶乐 `640222`. Later old-code use still needs a code-vintage flag, but this merger alone does not create cross-city ambiguity. | https://www.gov.cn/gongbao/content/2004/content_63116.htm |
| `640521` 中宁 | 2008 | 2009 | `6405`, for the 2008 event | Receives 海原徐套乡: both source and destination are in 2005 中卫. This event alone is not a cross-2005-prefecture split. Earlier source-vintage issues remain separate. | https://www.nxzw.gov.cn/zwgk/bmxxgkml/stjj/fdzdgknr_50012/tjxx_50028/201811/t20181101_1146124.html |
| `640502` 沙坡头 | 2008 | 2009 | `6405`, for the 2008 event | Receives 海原兴仁、蒿川等 territory already in 2005 中卫. County-boundary change, not a new cross-2005-city ambiguity from that receipt. | https://www.nxzw.gov.cn/zwgk/bmxxgkml/stjj/fdzdgknr_50012/tjxx_50028/201811/t20181101_1146124.html |

These are event-specific conclusions, not certificates that every historical boundary of each code was unchanged.

## Ningxia evidence details and unresolved cases

### 2003 approval versus earlier county footprints

[国函〔2003〕139号, 2003-12-31](https://www.gov.cn/gongbao/content/2004/content_63116.htm) establishes 中卫市, defines 沙坡头 using the then-existing 中卫县 territory, and transfers 中宁 from 吴忠 and 海原 from 固原. Thus the **nominal** identifier chains are:

- `640321` 中卫县 → `640502` 沙坡头 → `6405` 中卫.
- `640322` 中宁县 → `640521` 中宁 → `6405`, **except the earlier territory transferred to 红寺堡**.
- `642222` / `640421` 海原 → `640522` 海原 → `6405` for their historical pre-2008 county footprint. Do not retain the obsolete `6422 → 6404` assignment for that footprint.

The approval's same-territory wording concerns the county as it stood at approval, not a proof that its 2001 footprint was identical. **The proposed earlier transfer from old 中卫县 `640321` to 同心/吴忠 was not verified or disproved.** Its observed 2001–2003 records therefore have high-confidence nominal successor `6405`, but incomplete boundary-continuity evidence. If a strict no-unverified-boundary policy is required, preserve an unresolved hold; do not label it a confirmed `{6403,6405}` split. Resolving it requires the relevant local boundary order or a reliable township-level historical concordance.

The [红寺堡区政府 history](https://www.hongsibu.gov.cn/zjhsb/hsbgk/lsyg/201712/t20171208_628432.html) explicitly records the 2003 中宁 transfer and identifies 红寺堡 as under 吴忠 from 2002. It also records transfers from 青铜峡/利通 and 2004 同心/盐池 land into 红寺堡, which stay within 2005 吴忠. Do not invent a 2005 `640303` county identifier: the formal 红寺堡区 was established in 2009. The evidence is sufficient for the **2005 prefecture** `6403`, not for an unverified 2005 ordinary-county code covering every development-zone parcel.

The [同心县政府 history](https://www.tongxin.gov.cn/zjtx/txgk/lsyg/201802/t20180201_684390.html) records the 2004 out-transfer to **中卫市** and the 2008 incoming 兴隆乡. It is sufficient for the cross-city exception. The original 2004 order, exact handover day, and a primary document establishing the complete recipient-county allocation of 喊叫水/下流水 were not retrieved. Do not substitute an unverified month/day for the history's year.

### 2008 transfer extent and statistical-series vintage

The official [银川统计年鉴 PDF](https://tjj.yinchuan.gov.cn/zzb/ndsj_72224/202104/P020251208402560462724.pdf), **PDF page 618, printed page 654, table 15-9 notes 1–2**, was visually checked. It identifies the 2008 recipient changes, notes adjustment of affected statistical series, and says 2009 onward uses the new boundaries. This supports retaining both 2008 and 2009 as recipient-risk years; an observation year is not sufficient evidence of boundary vintage.

The fuller [中卫市统计局 official history, 2018-11-01](https://www.nxzw.gov.cn/zwgk/bmxxgkml/stjj/fdzdgknr_50012/tjxx_50028/201811/t20181101_1146124.html) specifies:

- 原州区 **黑城镇、七营镇、甘城乡北部、炭山乡五个村** → 海原县.
- 海原 **兴仁镇、蒿川乡（含西安镇两个村）** → 沙坡头; **徐套乡** → 中宁; **兴隆乡** → 同心.

Consequently the short yearbook note must not be read as proof that *all* 甘城乡 moved. The five 炭山 villages and two 西安 villages are not individually named in the retrieved source; exact village-level resolution remains unavailable. No exact 2008 effective day was established.

### Lingwu: nominal reassignment is verified; whole-footprint release is not

The [吴忠中级人民法院 official history](https://wz.nxfy.gov.cn/wzfygk/wzsq/201301/t20130116_1119908.html) records **2002-10 灵武改由银川代管**. This supports the nominal chain `640382 → 640181 → 6401`, correcting a blanket old-city `6403` assignment.

A potential **2003 郭家桥乡 / 新华桥镇部分村 → 利通** carve-out was encountered in secondary material, but the underlying government transfer order was **not verified** before the requested stop. The official [银川民政局新华桥 history](https://mzj.yinchuan.gov.cn/mzyw/qhdm/201707/t20170712_269992.html) establishes abolition of 新华桥镇 in June 2003, not the complete cross-city allocation. Therefore do not certify all pre-2003 灵武 land as 2005 银川 on the nominal city reassignment alone.

Pending review: hold `640382` observed in 2001–2002 (and any later genuinely pre-carve-out footprint), plus transition `640181` in 2003 if its boundary vintage is unknown. This is an **unverified boundary-continuity hold**, not a primary-proven, fully delimited split rule. No additional national-history search is required to use the confirmed exception table above.

## Observed-code scope and counts

Only the supplied aggregate files `output/geography_2005_audit/inventory/ASIF_county_year.csv`, `CESD_county_year.csv`, and `candidates/legacy_city_disagreements.csv` were used for exposure/provenance checks. Counts below sum the supplied `rows` field, not distinct firms. Dataset names/city labels were not used as historical evidence: CESD labels may be retrospectively modernized.

| Code / scope | ASIF observed exposure | CESD observed exposure |
|---|---|---|
| `640222` 陶乐 | 2003: 1 row | 2001/2002/2003: 4/4/1 rows |
| `640223` 惠农 | 2001–2003: 2/2/2 rows | 2001–2003: 5/7/9 rows |
| `640322` 中宁 | 2001–2003: 3/5/6 rows | 2001–2003: 7/9/9 rows |
| `640321` 中卫 | 2001–2003: 7/8/15 rows | 2001–2003: 13/21/20 rows |
| `640324` 同心 | Observed throughout 2001–2009 | Observed throughout 2001–2009 |
| `640522` 海原 | No rows observed | 2004–2009; 2008: 3, 2009: 8 rows |
| `642222` 海原 | No rows observed | 2001/2002: 3/3 rows |
| `640421` 海原 | No rows observed | 2003: 3 rows |
| `640382` 灵武 | 2001/2002: 10/8 rows | 2001/2002: 9/13 rows |
| `4521` listed counties | 2001: 48 rows | 2001–2002: 637 rows |
| `4524` observed counties | 2001: 13 rows | 2001–2002: 111 rows; includes obsolete `452426` |
| `4525`, `4523`, `5302` prefixes | No rows observed | No rows observed |
| `410881` 济源 | 383 rows: 2002–2005, 2007–2009 | No rows observed |

Use inventory `year` for exposure windows. The candidate file's `first_year/last_year` do not coincide with several raw inventory observation windows and must not silently replace them.

## Guangxi: exact listed counties, not blanket prefix conversion

The government-hosted [GB/T 2260-1999 code table](https://tjj.jl.gov.cn/tjsj/tjbz/200805/t20080520_5118059.html) corroborates the then-existing county identities. Legal approvals below establish named territorial membership. Numeric successor labels are for alignment with the main audit's already-verified historical reference; an approval date is not itself the date a statistical file adopted a new numeric code.

### Former Nanning prefecture `4521`

[国函〔2002〕121号, 2002-12-23](https://www.gov.cn/gongbao/content/2003/content_62553.htm) divides the prefecture by named counties:

| Exact legacy county codes | 2005 prefecture | Nominal successor county codes |
|---|---|---|
| `452122` 横县; `452123` 宾阳; `452124` 上林; `452126` 隆安; `452127` 马山 | `4501` 南宁 | `450127`; `450126`; `450125`; `450123`; `450124`, respectively |
| `452128` 扶绥; `452129` 崇左; `452130` 大新; `452131` 天等; `452132` 宁明; `452133` 龙州 | `4514` 崇左 | `451421`; `451402` 江州; `451424`; `451425`; `451422`; `451423`, respectively |
| `452101` 凭祥 | `4514` in the main 2005 reference's administered-city grouping | `451481`; approval says 自治区直辖, so distinguish legal direct administration from the reference's delegated prefecture grouping |

The approval makes 江州 from the whole then-existing 崇左县 and lists five whole counties going to 南宁. It does **not** describe a township carve-out across the two new prefectural destinations. This is high-confidence evidence for the listed nominal county assignments, **not an exhaustive certificate against every separate township boundary order**. No 2001–2002 county-grain cross-city partial split was established for these listed source codes. Earlier unobserved `4521` aliases are not covered by this list. Do not conflate this 2002 prefecture division with later changes to 邕宁县 within 南宁市.

### Baise `4526`

[国函〔2002〕47号, 2002-06-02](https://www.gov.cn/gongbao/content/2002/content_61537.htm): county-level 百色 becomes 右江; the named counties belong to the new 百色市. All **listed** codes have 2005 prefecture `4510`:

| Source → successor | Source → successor | Source → successor |
|---|---|---|
| `452601 → 451002` 百色/右江 | `452622 → 451021` 田阳 | `452623 → 451022` 田东 |
| `452624 → 451023` 平果 | `452625 → 451024` 德保 | `452626 → 451025` 靖西 |
| `452627 → 451026` 那坡 | `452628 → 451027` 凌云 | `452629 → 451028` 乐业 |
| `452630 → 451029` 田林 | `452631 → 451031` 隆林 | `452632 → 451030` 西林 |

The last two suffixes are **not** a mechanical sequence substitution. The retrieved approval does not establish an inter-prefecture partial transfer for these listed counties.

### Hechi `4527`

[国函〔2002〕52号, 2002-06-18](https://www.gov.cn/gongbao/content/2002/content_61631.htm): nominal successors below are grouped under 2005 `4512`:

`452701 → 451202` 河池/金城江; `452702 → 451281` 宜州; `452723 → 451225` 罗城; `452724 → 451226` 环江; `452725 → 451221` 南丹; `452726 → 451222` 天峨; `452727 → 451223` 凤山; `452728 → 451224` 东兰; `452729 → 451227` 巴马; `452730 → 451228` 都安; `452731 → 451229` 大化.

The approval specifies 宜州为自治区直辖; its `4512` grouping follows the main audit's delegated-admin reference, not a claim that the decree itself says 河池 directly administers 宜州. 金城江 uses the former county-city territory. No cross-prefecture partial transfer was established by this approval.

### Wuzhou/Hezhou `4524`

Two events matter, so `4524 → 4511` is not a universal historical rule:

1. [国函〔1997〕12号, 1997-02-27, Gazette printed pp.590–591](https://www.gov.cn/gongbao/shuju/1997/gwyb199712.pdf): 贺县 becomes county-level 贺州市 using its existing territory; 梧州地区 becomes 贺州地区. 藤县、蒙山 go to 梧州市, which also takes over 岑溪; 贺州地区 retains 贺州、昭平、钟山、富川.
2. [国函〔2002〕51号, 2002-06-18](https://www.gov.cn/gongbao/content/2002/content_61630.htm): 八步区 combines former county-level 贺州 **and 钟山县西湾镇**. Thus 钟山 has a county-boundary change, but both sides belong to 2005 贺州 `4511`.

| Source code(s) | Nominal 2005 assignment | Qualification |
|---|---|---|
| `452402`; earlier `452426` 贺县 | `451102` 八步 / `4511` 贺州 | CESD observes the obsolete `452426` in 2001–2002; preserve an obsolete-code flag, not a name-only assignment. Use the main verified pre-1997 code reference for that alias. |
| `452424` 昭平 | `451121` / `4511` | Whole named county in the approval |
| `452427` 钟山 | `451122` retained; 西湾 → `451102`; both `4511` | Not one-to-one at county grain; unique prefecture for this event |
| `452428` 富川 | `451123` / `4511` | Whole named county in the approval |
| `452423` 藤; `452425` 蒙山; `452401` 岑溪 | `450422`; `450423`; `450481`, all `4504` 梧州 | Earlier, unobserved members of the same legacy prefix; do not send to 贺州 |

### Former Yulin `4525` and Guilin `4523`: unobserved in supplied inventories

These checks explain why blanket legacy-prefix rules/exclusions are unsafe; they are not a request to extend implementation beyond observed codes.

- [国函〔1995〕96号, 1995-10-27, Gazette printed pp.1133–1134](https://www.gov.cn/gongbao/shuju/1995/gwyb199527.pdf) establishes 贵港市; county-level 贵港 splits into 港北/港南, 平南 goes to 贵港, 桂平 is stated as 自治区直辖. For the main reference's administered-city grouping: `452502` 贵港, `452504` 桂平, `452524` 平南 belong to 2005 `4508`, not 玉林. Do not infer exact 2005 district polygons from this 1995 approval alone.
- [国函〔1997〕26号, 1997-04-22, Gazette printed p.688](https://www.gov.cn/gongbao/shuju/1997/gwyb199715.pdf) creates 玉林市: `452501` county-city 玉林 splits into `450902` 玉州 and `450924` 兴业, both `4509`. Other listed legacy identities: `452503` 北流 → `450981`; `452525` 容县 → `450921`; `452527` 陆川 → `450922`; `452528` 博白 → `450923`, grouped under `4509`. The decree describes 北流 as 自治区直辖; delegated grouping must come from the historical reference.
- [国函〔1998〕73号, 1998-08-27, Gazette printed p.990](https://www.gov.cn/gongbao/shuju/1998/gwyb199825.pdf) assigns remaining 桂林地区 counties to 桂林市 `4503`: `452322` 灵川 → `450323`; `452323` 全州 → `450324`; `452324` 兴安 → `450325`; `452325` 永福 → `450326`; `452327` 灌阳 → `450327`; `452328` 龙胜 → `450328`; `452329` 资源 → `450329`; `452330` 平乐 → `450330`; `452331` 荔浦 → `450331`; `452332` 恭城 → `450332`. Blanket exclusion of these historical identities is not justified by the dissolution. Earlier already-transferred aliases require their own reference vintage.

The pre-1997/1998 numeric aliases in this subsection are to be matched to the main audit's verified historical code snapshots. This sidecar independently verifies the named administrative events, not every original code-issuance document.

## Other identity exceptions

### Jiyuan `410881`

The [济源政府-authored forest-development plan, section 2.1.1](https://zrzyghj.jiyuan.gov.cn/14195/17128/21513/t757317.html) records 焦作代管 after the 1988 county-to-city change and **省直管 from 1997**. Therefore the 383 observed ASIF rows carrying `410881` must not be allocated to ordinary prefecture 焦作 `4108` solely by prefix. Preserve 济源 as province-direct / no ordinary-prefecture assignment. Modern `419001` is an identity label, not proof of its use as a 2005 source code, and `4190` must not be fabricated as an ordinary prefecture. No city-target value was verified in this source audit; do not inherit 焦作's target.

### Nujiang `5333`

The [government-hosted 1999 table](https://tjj.jl.gov.cn/tjsj/tjbz/200805/t20080520_5118059.html) identifies `533300` 怒江傈僳族自治州 and `533321` 泸水、`533323` 福贡、`533324` 贡山、`533325` 兰坪. Those county identities belong to prefecture `5333`; a different-prefecture legacy rename is unsupported. `533300` is a prefecture aggregate, not a county observation.

### Former Dongchuan `5302`

No `5302` rows were observed. The official 1999 code table places `530113` 东川区 under 昆明 `5301`. The original 1998 dissolution approval's complete boundary text was **not independently verified** before stopping; do not promote a secondary citation or an unverified Gazette issue pointer into primary evidence. The nominal old-Dongchuan → 昆明 direction is consistent with the official successor snapshot, but old `530200`/aggregate-code handling and complete historical footprint continuity remain a reference-provenance task, not a fully certified county-level rule here. Do not invent a `5302xx` county list.

## Confidence, limitations, and handoff

- **High confidence:** the named transfers in retrieved State Council approvals; official-history evidence of the 2003 中宁 loss, 2004 同心 loss, and 2008 海原/同心 receipts; 陶乐/惠农 code distinction; 济源's province-direct status.
- **Year-level timing only:** local 2003/2004/2008 transfers. Approval, local implementation, statistical-series revision, and source-file code adoption are different dates. Transition-year quarantine is deliberately conservative, not a claimed legal effective date.
- **Unresolved:** possible earlier `640321` land → 同心/吴忠; primary delimitation of the potential 2003 灵武 carve-out; original village-level 2008 schedules; exact local handover dates; old Dongchuan boundary approval. These gaps were not filled with modern city names or prefix arithmetic.
- **No automatic rehabilitation of stale codes:** retired pre-split codes remain ambiguous in later years when their footprint crosses 2005 cities. Conversely, an old code whose entire known footprint remains within one 2005 city is not made cross-city ambiguous solely by its age. Unknown retrofitted source boundaries require their own provenance flag.
- **Reference caution:** a later government attachment described as a 2005 code list was encountered with anachronistic entries (including 龙圩); it was not accepted as a clean 2005 authority. Use the main audit's independently verified dated snapshots for code validity and delegated-city identity.
- Verification for this sidecar is documentary and aggregate-only: original Gazette scans were visually checked where cited, relevant official HTML histories were read, and exposure counts were checked against the supplied inventories. No model run, firm inspection, script edit, or nationwide exhaustive history is implied.

