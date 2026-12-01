# Industry classification transition: official-source initial audit

Checked: 2026-10-24. Scope: official evidence only, not an audit of local ASIF/CESD records. Method: distinguish standard metadata, survey instructions, and classification correspondence; stop at verified examples rather than extract a national concordance. Only this report was created; no source code, configuration, or data was changed.

## Main conclusion and dates

**The confirmed NBS adoption boundary is the start of 2003 regular reports, not simply calendar year 2002.** The 2002 standard's publication and technical effective dates are different. Neither date alone identifies the edition used in an ASIF/CESD extract.

| Evidence | Confirmed date / scope | Official source |
| --- | --- | --- |
| GB/T 4754-1994, predecessor edition | Replacement relationship confirmed. Its exact issue and effective dates were **not verified from accessible official primary material** in this bounded audit. | [SAMR standard registry, replacement history](https://std.samr.gov.cn/gb/search/gbDetailed?id=71F772D79DA6D3A7E05397BE0A0AB82A) |
| GB/T 4754-2002 | Published **2002-05-10**; effective **2002-10-01**; entirely replaces GB/T 4754-1994. | [SAMR official standard metadata](https://openstd.samr.gov.cn/bzgk/std/newGbInfo?hcno=954CC27DCFFB68FE3912D98CC2D305B1) |
| NBS statistical reporting | New classification used **from 2003 regular reports** (定期报表). This is the authoritative reporting-adoption statement requested by main. | [China Statistical Yearbook 2005, explanation of principal statistical indicators](https://www.stats.gov.cn/sj/ndsj/2005/html/cn02i.htm) |
| Environmental annual reporting, relevant to CESD | The **2003** environmental annual report's compilation notes require the industry-category field, item 7 of **环年基1**, to use GB/T 4754-2002 instead of GB/T 4754-1994. Reporting authorization is identified as **国统函[2003]159号**. | [MEE-hosted 2003 China Environmental Statistics Annual Report, printed/PDF page 54](https://www.mee.gov.cn/hjzl/sthjzk/sthjtjnb/201605/U020160604795641148935.pdf#page=54) |

The NBS yearbook loosely combines publication and implementation in its wording for 2002-05-10. Use SAMR's separately labeled fields for the technical dates; retain the yearbook as evidence for reporting adoption. The environmental notes compare the revised form with **2001**, so they establish the 2003 requirement but do **not**, by themselves, establish what every 2002 environmental return used. The PDF URL's 2016 directory is not the survey year.

## Verified official correspondence evidence

[NBS, Jia Nan, “China's Experience on the Classification Standard between New and Old Industries and Data Conversion,” posted 2005-01-14](https://www.stats.gov.cn/english/18round/papers/200501/t20050114_44579.html), contains machine-readable HTML examples explicitly comparing **2002 with 1994**, not a later revision:

| 1994 -> 2002 | Meaning / consequence |
| --- | --- |
| `1321 -> 1331`; `1322 -> 1332` | Edible/non-edible vegetable oils: renumbering, respectively. |
| `1331`, `1332`, `1334 -> 1340` | Cane, beet, and processed sugar categories merge. |
| `0110 -> 0111` through `0119`, plus `0121`, `0122` in the displayed excerpt | Planting splits into crop-specific classes; the displayed excerpt is not an exhaustive concordance. |

Manufacturing retains **30 divisions**, but classes fall **544 -> 482**. The paper describes resolving ambiguous conversions using principal activities, and some provinces collecting dual codes in the **2002 basic-unit questionnaire**. This register evidence does **not** establish an ASIF-wide 2002 switchover.

[NBS industrial-statistics FAQ, question 15, dated 2023-05-22](https://www.stats.gov.cn/hd/cjwtjd/202302/t20230207_1902277.html), explicitly directs users to the relevant edition's revision explanation, new/old structural table, and new/old category table in the classification annotations. The complete 1994/2002 category correspondence table was **not retrieved and certified** here. The NBS paper above provides verified examples and confirms the correspondence approach, not a complete deliverable crosswalk.

## Consequences for the local audit

- **Edition must be attached to the survey field, not inferred from the observation-year label alone.** The 2003 regular-report statement supports the transition investigation but does not alone establish the annual ASIF filing rule, retrospective recoding, or compliance of every local record. CESD has separate, direct 2003 annual-form evidence. Keep 2002 vintage identification subject to the local documentation/diagnostics owned by the other agents.
- **Four-digit identity is unsafe across editions.** For example, `1331` is cane sugar in the old example but edible vegetable oil in the new one. A name change, renumbering, merge, and split are different operations; a code-validity check cannot distinguish them.
- **Two-digit comparability is a separate question.** The oil/sugar changes above remain inside division `13`; the displayed planting split remains inside `01`. Such splits may be unresolved at four digits yet unambiguous at two. Conversely, aggregating first cannot establish that a whole old division preserves its meaning. Conceptually, examine the set of destination divisions for each old class: a singleton can support a two-digit assignment; multiple divisions require activity evidence or an explicitly ambiguous/coarser treatment. This is a methodological recommendation, not an implemented or nationally verified mapping.
- **Definitions matter, not merely labels.** The [NBS reproduction of GB/T 4754-2002, sections 2-4, posted 2004-11-01](https://www.stats.gov.cn/zt_18555/zdtjgz/zgjjpc/dycjjpc/pcfa/202303/t20230306_1935325.htm), specifies principal-activity classification and the two-/three-/four-digit hierarchy. Do not assign every part of a split old category to one new industry, infer unchanged production from recoding, or infer production switching solely from a code change. Polluting-industry eligibility and industry fixed effects need the chosen edition's definitions.

## Access and verification limits

Primary evidence is from SAMR, NBS, and the MEE government archive. The environmental instruction was checked in the PDF text at page 54; remote screenshot rendering failed, so no visual verification is claimed. No reference files were downloaded. Exact 1994 standard dates, a universal annual-ASIF implementation instruction, the 2002 environmental form's edition, and a complete official concordance remain unverified here. Search/indexing dates and migrated URL dates were not used as adoption dates. No nationwide crosswalk extraction or implementation was attempted.
