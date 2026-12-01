---
title: "China’s 2001–2010 land records"
subtitle: "How the project’s LandChina extract compares with published data"
date: "26 November 2026"
lang: en
header-includes: |
  <style>
    html { background: #f5f6f4; color: #1d2423; }
    body { box-sizing: border-box; max-width: 1024px; margin: 0 auto; padding: 2.4rem clamp(1rem, 4vw, 3.6rem); background: #fff; font-family: system-ui, "Microsoft YaHei", sans-serif; font-size: 16px; line-height: 1.6; }
    header h1 { color: #174d46; margin-bottom: .35rem; }
    h2 { margin-top: 2.2rem; }
    h3 { margin-top: 1.5rem; }
    .subtitle { color: #405653; font-size: 1.18rem; margin: 0; }
    .date { color: #546463; font-size: .9rem; }
    a { color: #205c84; text-decoration-thickness: .07em; text-underline-offset: .13em; }
    nav#TOC { background: #f0f5f3; padding: .35rem 1.15rem; margin: 1.7rem 0; }
    nav#TOC ul { padding-left: 1.2rem; }
    table { border-collapse: collapse; margin: 1rem 0; width: 100%; display: block; overflow-x: auto; }
    th, td { border-bottom: 1px solid #dbe5e1; padding: .42rem .65rem; vertical-align: top; }
    th { background: #eef5f1; color: #214842; }
    td:first-child { font-variant-numeric: tabular-nums; }
    blockquote { border-left: .25rem solid #3f8378; margin: 1rem 0; padding: .05rem .95rem; background: #f0f5f3; }
    pre { background: #f3f5f5; padding: 1rem; overflow-x: auto; }
    code { font-family: ui-monospace, Consolas, monospace; }
    @media (max-width: 600px) { th, td { padding: .35rem .45rem; } }
  </style>
---

## Answer

> Our files are very likely a copy of the public 2.326-million-record LandChina extract. Published researchers document weak early reporting in the same source family. Independent municipal and residential-market records show how much our version misses in the early years.

The closest papers offer two usable precedents. Tian, Wang, and Zhang use yearbooks for 2004–2006 industrial land trends and LandChina for 2007–2010. Gao, Chen, and Su use a separate Nanjing parcel dataset for the full 2001–2010 window. Neither precedent supplies a comparable nationwide pre-2006 listing panel. [Tian et al. (2024), Figure 2 and §3.1](https://www.gsm.pku.edu.cn/__local/6/A6/D2/FAAA2F3825A672542513E8B4645_64B623FF_10C849.pdf). [Gao et al. (2014), §2](https://www.progressingeography.com/CN/article/downloadArticleFile.do?attachType=PDF&id=14543).

## What matches our files

The project uses [three Stata partitions documented in the land audit](prefecture_land_contract_audit_20261121.html). They have **2,326,047 raw rows**, including eight quarantined malformed rows, and **2,326,039 distinct nonmissing electronic supervision numbers**. The public release describes **2,326,039 records**, **37 fields**, and a 2000–2020 date range with partial 2020 coverage. The exact count after removing the malformed rows, the field count, and the date range are strong evidence of the same release. Verifying row-by-row identity would require the distributor’s supervision numbers or original file checksums. [Macrodatas release documentation](https://www.macrodatas.cn/article/738132523).

The unit is a recorded land-supply result for a parcel. The shared fields include electronic supervision number (电子监管号), jurisdiction, area, land use, supply method, contract amount, and signing date. The extract includes agreements (协议出让), tenders (招标出让), auctions (拍卖出让), completed listings (挂牌出让), and administrative allocations (划拨). The annual counts below use contract year. A listing announcement (出让公告) precedes the result and can exist for a parcel that never transacts. [Zhou et al. (2019), §2.2](https://www.geog.com.cn/article/2019/0375-5444/0375-5444-74-1-16.shtml). [2007 land-transfer rules, Articles 8 and 19–22](https://fgk.chinatax.gov.cn/zcfgk/c100013/c5195210/content.html).

### Annual coverage

| Contract year | Our records, all supply methods | Our observed city codes | Our target cities observed (of 282) | Our records in target cities | Wang et al. reporting cities (of 382) |
|---:|---:|---:|---:|---:|---:|
| 2001 | 41 | 11 | 10 | 40 | 76 |
| 2002 | 82 | 22 | 22 | 82 | 161 |
| 2003 | 232 | 43 | 42 | 228 | 179 |
| 2004 | 223 | 57 | 53 | 218 | 220 |
| 2005 | 561 | 90 | 84 | 388 | 233 |
| 2006 | 4,755 | 229 | 192 | 3,724 | 282 |
| 2007 | 110,661 | 342 | 281 | 96,691 | 333 |
| 2008 | 93,804 | 343 | 281 | 82,237 | 334 |
| 2009 | 141,000 | 345 | 281 | 125,359 | 336 |
| 2010 | 180,075 | 342 | 281 | 161,725 | 333 |

Our pre-plan years, 2001–2005, contribute **1,139 of 531,434 records (0.21%)** in the ten-year window. Recorded volume rises **23.3-fold** from 2006 to 2007. Only **five** target cities appear in every year from 2001 to 2010, so a balanced panel would describe a small set of early reporters.

Wang et al.’s 2000–2024 dataset combines official disclosures and administrative records. It shows the same broad improvement in reporting, with more early cities than our extract records. Its 382-unit universe and harmonization differ from our four-digit city codes and 282 policy-target cities. A city observed in either source may still have many unreported parcels. The paper makes data available upon request and checks its GDP association after dropping low-coverage observations. [Wang et al. (2026), Table 3 and data availability](https://pmc.ncbi.nlm.nih.gov/articles/PMC13676738/).

### Direct comparisons with other counts

- **Nanjing, 2001–2010.** Gao, Chen, and Su start with **8,588 paid grants in 11 urban districts** and retain 7,150 geolocated price observations. Our wider Nanjing prefecture code (3201) contains **1,039 records across all methods**, including **659** tagged agreement, tender, auction, or listing. Only **eight** records precede 2007. A companion study confirms access to the municipal land bureau’s 2001–2010 records. Differences in geography and record definitions preclude a parcel coverage rate, but even our broader count falls far short. [Gao et al. (2014), §2](https://www.progressingeography.com/CN/article/downloadArticleFile.do?attachType=PDF&id=14543). [Gao et al. (2013), §2.2](https://g-city.sass.org.cn/_upload/article/files/ba/01/5dce90d540aa984e2363600a185a/6bd02379-f8f5-47cc-8e9a-167003158961.pdf).
- **Selected residential markets, 2003–2005.** Deng, Gyourko, and Wu use Soufun and local land authority websites. Their residential series counts **378**, **681**, and **773** sales in 15, 22, and 24 cities, respectively. Each exceeds our corresponding all-use national-file total of **232**, **223**, and **561**. Their city sample expands over time, and their series omits parcels entirely designated for public housing. [Deng et al. (2012), §II and Table 1](https://www.nber.org/system/files/working_papers/w18403/w18403.pdf).
- **Tianshui, 2001–2006.** Its official gazetteer counts **712 state-owned land grants** across the six years. Our prefecture code (6205) has no record until 2007. The two sources use different reporting scopes, but the gazetteer establishes that the early blank cannot be read as zero grants. [Tianshui gazetteer, Table 4-11](https://gsdfszw.org.cn/gssz_58/del_70/tss_242/202011/P020201102569719775461.pdf).
- **Two other national scrapes.** Song et al. report **2,077,513** LandChina records for 2000–2017, compared with **1,806,628** in our audit for those dates. Their analysis accumulates land area at four input-output benchmark years, and §3.2 supplies no annual early-coverage diagnostic. Zhou et al. scrape **1,146,278** raw records for 2010–2015, close to our **1,135,831** before applying their construction-land filters. These counts show that the same portal can yield different extracts. The 2010–2015 totals differ by about 0.9%. [Song et al. (2025), §3.2](https://eprints.gla.ac.uk/360845/1/360845.pdf). [Zhou et al. (2019), §2.2](https://www.geog.com.cn/article/2019/0375-5444/0375-5444-74-1-16.shtml).

## How the studies handled early coverage

| Study | Land data and working sample | What it establishes for this project |
|:---|:---|:---|
| [Lin, Qin, Yang, and Zhu (2020)](https://www.sciencedirect.com/science/article/abs/pii/S0166046218302965) | Ministry of Land and Resources primary-market records, 2000–2016. The paper reports 340,251 industrial transactions. | §3 says pre-2007 reporting was voluntary and fewer than half of those parcels have buyer names. The paper uses firm data and satellite land-use data separately to study entrant productivity and land conversion. |
| [Tian, Wang, and Zhang (2024)](https://www.gsm.pku.edu.cn/__local/6/A6/D2/FAAA2F3825A672542513E8B4645_64B623FF_10C849.pdf) | Ministry/LandChina archive with 437,409 industrial transactions for 1992–2015. Figure 2 uses yearbooks for 2004–2006 and LandChina for 2007–2010. | §3.1 cites incomplete pre-2007 parcel coverage. About half of 2007–2008 industrial records had industry codes, versus 80% in 2009. Their main reform design uses firm entry. Parcel evidence on industry allocation starts in 2009. |
| [Zhou et al. (2019)](https://www.geog.com.cn/article/2019/0375-5444/0375-5444-74-1-16.shtml) | Yearbook aggregates for national 2003–2015 trends and a separate 2010–2015 LandChina scrape for granular analysis. | §2.2 cites incomplete reporting after the portal opened in 2003 and a later disclosure requirement in 2010. They use electronic supervision numbers to remove duplicates and harmonize historical boundaries. |
| [Zhang, Chen, Song, and Chen (2015)](https://www.jnr.ac.cn/CN/abstract/article/1000-3037/37652) | A 243-city balanced panel for 2001–2011 after excluding cities with incomplete observations. Land-grant amounts come from the national land and resources yearbooks. | Direct precedent for a prefecture fiscal outcome covering the full window. The yearly city series has neither parcel-level use nor listing status. [Data sources, §2.1](https://g-city.sass.org.cn/_upload/article/files/99/33/3f0d0f6441ea919d2089d2bb645b/16a105ee-6366-40c6-9f1d-8001fb8cee7a.pdf). |
| [Cai, Henderson, and Zhang (2013)](https://onlinelibrary.wiley.com/doi/10.1111/1756-2171.12028) | Land bureaus in 15 cities, 2003–2007. The authors’ working-paper tabulation has 4,016 nonindustrial auction listings, including 607 unsold. The price sample uses 2,302 completed auctions with full prices. | Early listings and non-sales can be recovered in selected cities. The authors explicitly handle incomplete price fields and selection into completed auctions. [Working-paper data section](https://www.nber.org/system/files/working_papers/w15067/w15067.pdf). |
| [He, Nelson, Su, Zhang, and Zhang (2022, revised 2023)](https://www.nber.org/system/files/working_papers/w30504/w30504.pdf) | Ministry land sales, 2007–2019. Their 2007–2010 firm-linking exercise begins with 124,341 industrial purchases across agreement, tender, auction, and listing and matches 22,636 to the firm survey. | The closest precedent for trading upfront land revenue against future tax receipts. §2.2 excludes administrative allotments and begins in 2007. The working paper supplies no pre-2007 coverage comparison. |

The timing is consistent with changes in disclosure and in the land market itself. The 2007 rules require publication of tender, auction, and listing results within ten working days and extend the public-sale requirement to industrial land under the rule’s conditions. The 2010 notice is a separate step in online monitoring and real-estate land disclosure. The 2006–2007 jump therefore combines a reporting change with a period of substantive land-market reform. The papers establish neither the exact size of each component nor uniform reporting across places after 2007. [Ministry of Land and Resources Order No. 39, Articles 4, 22, and 28](https://fgk.chinatax.gov.cn/zcfgk/c100013/c5195210/content.html). [2010 implementation notice citing 国土资发〔2010〕34号](https://www.qingdao.gov.cn/zwgk/zdgk/fgwj/zcwj/zfgb/n2010_15/202010/t20201025_1761075.shtml).

## What this means for the 11th Five-Year Plan

For the policy question, there are two distinct outcomes. Completed contracts support a provisional comparison of how recorded land use and transfer method changed from 2007 to 2010 across cities with different SO₂ and COD targets. The policy began by the 2007 baseline, and the early counts do not support a 2006 before-and-after parcel design. Local differences in implementation of the industrial land reform also matter when interpreting tender, auction, and listing shares. [Project estimates](prefecture_land_contract_estimates_2007_2010.html). [Tian et al. (2024), §3.3](https://www.gsm.pku.edu.cn/__local/6/A6/D2/FAAA2F3825A672542513E8B4645_64B623FF_10C849.pdf).

A prefecture-year study of the fiscal trade-off can start with the land and resources yearbooks. Check the 2001–2010 observation-year tables for grant count, area, and grant amount, using the same definition before and after 2006 and reconciling units and historical city boundaries. A contractual grant amount and a fiscal receipt answer different questions. Build the baseline from a consistently measured series and use overlapping years to check agreement with the parcel extract. The annual tables can benchmark aggregate supply and land finance. Studying the government’s listing choices requires municipal announcements with dates, planned use and area, and whether each listing sold, was withdrawn, or was relisted. [Zhang et al. (2015), §2.1](https://g-city.sass.org.cn/_upload/article/files/99/33/3f0d0f6441ea919d2089d2bb645b/16a105ee-6366-40c6-9f1d-8001fb8cee7a.pdf). [Cai et al., §3](https://www.nber.org/system/files/working_papers/w15067/w15067.pdf).

## Comparison method

The review prioritized English- and Chinese-language studies with land observation years overlapping 2001–2010, a named original source, and enough detail to separate an archive’s nominal range from the estimation sample. The comparisons use authors’ data sections and tables, the distributor’s metadata, and one official local gazetteer.

Local figures are sums from the [existing contract audit](prefecture_land_contract_audit_20261121.html), cross-checked against its city-year records. The counts include all supply methods with a usable contract year and city code. A target city is counted when at least one contract matches its exact four-digit target code. The Nanjing paid-method tally sums the audit’s agreement and market-method flags. The public comparisons use published counts and metadata. Paper microdata were unavailable for this comparison, so the evidence establishes source lineage and differences in coverage at the published level of aggregation.

## BibTeX

~~~bibtex
@article{wang2026quantifying,
  author = {Wang, Haijie and Zhang, Tianyi and Hu, Shilei and Feng, Yanchao},
  title = {Quantifying land transfer in {China}: Integrating its impacts on urban economy},
  journal = {iScience}, year = {2026}, volume = {29}, number = {11},
  pages = {117797}, doi = {10.1016/j.isci.2026.117797}
}
@article{lin2020price,
  author = {Lin, Yatang and Qin, Yu and Yang, Yang and Zhu, Hongjia},
  title = {Can price regulation increase land-use intensity? Evidence from {China}'s industrial land market},
  journal = {Regional Science and Urban Economics}, year = {2020},
  volume = {81}, pages = {103501}, doi = {10.1016/j.regsciurbeco.2019.103501}
}
@article{tian2024land,
  author = {Tian, Wenjia and Wang, Zhi and Zhang, Qinghua},
  title = {Land allocation and industrial agglomeration: Evidence from the 2007 reform in {China}},
  journal = {Journal of Development Economics}, year = {2024},
  volume = {171}, pages = {103351}, doi = {10.1016/j.jdeveco.2024.103351}
}
@article{zhou2019landsupply,
  author = {Zhou, Chunshan and Jin, Wanfu and Zhang, Guojun and Li, Ming and Wang, Shaojian},
  title = {中国国有建设用地供应规模时空特征及影响因素},
  journal = {地理学报}, year = {2019}, volume = {74}, number = {1},
  pages = {16--31}, doi = {10.11821/dlxb201901002}
}
@article{song2025unpacking,
  author = {Song, Yaya and Huang, Xianjin and Li, Qianjing and Qi, Xinxian and Sun, Rui and Wang, Mingshu},
  title = {Unpacking {China}'s land use and trade-driven land transfers through telecoupling},
  journal = {Land Use Policy}, year = {2025}, volume = {158},
  pages = {107709}, doi = {10.1016/j.landusepol.2025.107709}
}
@article{gao2014nanjing,
  author = {Gao, Jinlong and Chen, Jianglong and Su, Xi},
  title = {2001--2010年南京市区土地出让价格的影响因素},
  journal = {地理科学进展}, year = {2014}, volume = {33}, number = {2},
  pages = {211--221}, doi = {10.11820/dlkxjz.2014.02.007}
}
@article{gao2013nanjing,
  author = {Gao, Jinlong and Chen, Jianglong and Yang, Diehan},
  title = {南京市城市土地价格空间分布特征},
  journal = {地理科学进展}, year = {2013}, volume = {32}, number = {3},
  doi = {10.11820/dlkxjz.2013.03.005}
}
@techreport{deng2012measurement,
  author = {Deng, Yongheng and Gyourko, Joseph and Wu, Jing},
  title = {Land and House Price Measurement in {China}},
  institution = {National Bureau of Economic Research}, type = {Working Paper},
  year = {2012}, number = {18403}, doi = {10.3386/w18403}
}
@article{zhang2015landfinance,
  author = {Zhang, Yaoyu and Chen, Huiguang and Song, Luyi and Chen, Ligen},
  title = {基于城市规模的地方政府土地财政行为差异研究},
  journal = {自然资源学报}, year = {2015}, volume = {30}, number = {10},
  pages = {1653--1663}, doi = {10.11849/zrzyxb.2015.10.005}
}
@article{cai2013auctions,
  author = {Cai, Hongbin and Henderson, J. Vernon and Zhang, Qinghua},
  title = {{China}'s Land Market Auctions: Evidence of Corruption?},
  journal = {The RAND Journal of Economics}, year = {2013},
  volume = {44}, number = {3}, pages = {488--521}, doi = {10.1111/1756-2171.12028}
}
@techreport{he2022zoning,
  author = {He, Zhiguo and Nelson, Scott T. and Su, Yang and Zhang, Anthony Lee and Zhang, Fudong},
  title = {Zoning for Profits: How Public Finance Shapes Land Supply in {China}},
  institution = {National Bureau of Economic Research}, type = {Working Paper},
  year = {2022}, number = {30504}, doi = {10.3386/w30504}, note = {Revised May 2023}
}
~~~
