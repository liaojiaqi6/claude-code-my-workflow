# Midong (650109): confirmed mixed end-2005 prefecture origins

Checked: 2026-10-24 (Asia/Shanghai). Status: **primary-government confirmed**.
Scope: documentary evidence only; no implementation, CSV edits, or firm-data
inspection. The 107 ASIF rows are the main audit's supplied count, not recounted here.

## Official approval

[State Council approval, 国函〔2007〕65号](https://www.gov.cn/gongbao/content/2007/content_711046.htm),
**2007-06-30**, titled 《国务院关于同意新疆维吾尔自治区调整昌吉回族自治州与乌鲁木齐市行政区划的批复》.

The original government text approves abolishing 米泉市 and 乌鲁木齐市东山区,
establishing 乌鲁木齐市米东区, and using the administrative territories of both
former units as the new district's territory. Thus this is a merger across
two former prefecture-level parents, not merely a renamed Urumqi district.

The page is in State Council Gazette 2007, issue 23. Its publication metadata
is **2007-08-20**; the signed approval date is **2007-06-30**. These dates are
not interchangeable. The web text reader returned HTTP 403, but direct HTTPS
retrieval succeeded and the original title, document number, merger text,
and signed date were read. Retrieval was in memory; no download file was saved.

## Exact end-2005 origins

The [official MCA 2005 snapshot](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220935.html)
explicitly refers to **2005-12-31**:

| 2005 county code | County name | 2005 prefecture code | Reference city key |
|---|---|---|---|
| `652303` | 米泉市 | `652300` 昌吉回族自治州 | `6523` |
| `650108` | 东山区 | `650100` 乌鲁木齐市 | `6501` |

Important code distinction: **东山区 is `650108`, not `650107`**;
`650107` is 达坂城区 in the same 2005 snapshot.

The [official MCA 2007 snapshot](https://www.mca.gov.cn/mzsj/tjbz/a/201713/201708220939.html),
dated **2007-12-31**, lists `650109` 米东区 under `650100` 乌鲁木齐市;
the two former county codes are no longer listed. `650109` is absent from the
end-2005 snapshot. These checks used the already-saved official extracts
`mca_2005_codes.json` and `mca_2007_codes.json`; no reference file was modified.

## Implication for the main audit

Combining the approval with the 2005 parent records establishes that the
post-merger `650109` footprint has **two end-2005 prefecture origins:
`{6501, 6523}`**. Assigning every such record to 2005 乌鲁木齐 merely from
its `6501` prefix is unsupported. County code alone cannot distinguish the
former 东山 location from the former 米泉 location.

If `650109` is known to be a retrospectively applied post-merger code, holding
it unresolved throughout the audit's 2001–2009 observations is a defensible
source-vintage safeguard. This is **not** a claim that 米东区 legally existed
in 2001–2006, nor proof that every individual firm is ambiguous when a reliable
original county/address is available. No record-level allocation or geographic
weights are established here. An old county identifier or independently
verified site location would be needed to release a particular record.

The bounded search stops with the original approval and official annual-code
evidence. Only this report was created.
