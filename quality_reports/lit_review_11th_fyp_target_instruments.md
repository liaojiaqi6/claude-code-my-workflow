# Instrumental variables for 11th FYP SO₂ and COD reduction targets

26 November 2026

## Recommendation for the thesis

**SO₂.** Cao, Gong and Liu (2025) provide the closest published precedent because they instrument an assigned prefecture-level SO₂ target. Their sulfur critical load is the first candidate to assess if we can recover a historical map and reproduce their city-level construction. Pre-policy city ventilation is easier to construct and is worth testing as a sensitivity analysis. The two candidates have different exclusion problems. Sulfur critical loads helped inform earlier acid-rain regulation. Ventilation directly influences ambient pollution exposure, which can affect firm performance. Both candidates need a first stage in our own sample. [Cao, Gong and Liu](https://www.sciencedirect.com/science/article/abs/pii/S014098832500194X) · [Shi and Xu, §§3–4 and Table 3](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=6) · [Fu, Viard and Zhang](https://doi.org/10.1093/ej/ueab033)

**COD.** The two closest precedents use baseline emissions to allocate national reduction **tonnage** or use annual rainfall to instrument a **province–city target gap**. In a single plan the tonnage formula reduces to baseline COD times a common multiplier. Expressed as the percentage cut studied here, it is constant across cities. Rainfall can change production conditions for water-intensive manufacturers independently of the target. The studies reviewed leave the joint SO₂–COD percentage-target model without a defensible pair of instruments. Keep the DDD interpretation conditional on its own identifying assumptions. For firm exit in particular, the historical five-year-confirmed exit regressions reject joint pre-trends, so that release warrants an associational interpretation. [Gao and Zheng](https://doi.org/10.1016/j.asieco.2024.101738) · [Gao, He, Xu and Nie, §4.2.1](https://www.resci.cn/EN/abstract/article/1007-7588/69798) · [Historical exit results](../output/exit_KL_20261105/README.md)

The original plan identifies baseline emissions, economic development and abatement capacity among the inputs to provincial allocation. For an instrument to address this selection problem, it must predict the assigned target after fixed effects and controls. Conditional on those controls, it must also be unrelated to unobserved drivers of differences in firm outcomes and affect outcomes only through the target or targets included in the model. A pre-policy measure resolves the timing issue. Its economic and regulatory channels determine whether the remaining assumptions are plausible. [2006 national total-control plan, §III](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml)

## Studies that instrument the assigned target

### Cao, Gong and Liu (2025) — Prefecture SO₂ targets and firm emissions

The paper uses the 11th FYP prefecture SO₂ target interacted with the post-policy indicator. It instruments the target using the **critical load of sulfur**, a modeled threshold for long-run sulfur deposition that an ecosystem can tolerate. Table 2 compares OLS and 2SLS for firm CO₂ and SO₂ emissions. The published preview shows firm, province-by-year and industry-by-year fixed effects, with additional specifications controlling for pre-policy city GDP and SO₂ emissions and the plan's energy-intensity target. The public article and working-paper passages verify the choice of instrument and the prefecture design. The exact map version, city aggregation and first-stage statistic remain unverified from those passages. [Published paper, data, empirical strategy and Table 2](https://www.sciencedirect.com/science/article/abs/pii/S014098832500194X) · [2024 working-paper record](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=4928277)

**Assessment.** Environmental capacity was an explicit input to national allocation, giving the instrument a policy rationale. The role of a specific map in city assignment requires verification. The critical-load literature documents its use in designating the earlier Two Control Zones, which imposed separate SO₂ requirements. Soil, terrain, vegetation and land use can also correlate with sector-specific changes in input supply or industrial activity. In our design, city-by-industry effects absorb permanent differences and city-by-year effects absorb shocks shared by firms in the city. Differential industry responses remain a concern. In our sample, examine relevance within provinces, sensitivity to prior zone status interacted with industry exposure and year, and the stability of the result across measures of the historical loading threshold. [2006 target allocation principles, §III](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml) · [1998 Two Control Zones order](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676362.shtml) · [Ge et al., history of critical-load mapping](https://www.nature.com/articles/s41597-023-02178-z)

**Data implications.** Duan et al. (2001) published 1° × 1° maps based on soil weathering and vegetation. Obtain the underlying historical grid or the authors' city series and document the percentile, spatial weights and missing coverage. Ge et al.'s higher-resolution 2023 map uses a modeled 2015 base-cation deposition input, so a historical specification needs a version constructed from pre-policy inputs or evidence that the components used are predetermined. An estimate based on a coarse historical grid should account for shared grid cells and check how much residual city variation remains. [Duan et al. (2001)](https://link.springer.com/article/10.1023/A:1013908629150) · [Ge et al. (2023), Methods and Fig. 6](https://www.nature.com/articles/s41597-023-02178-z.pdf)

### Shi and Xu (2018) — Provincial SO₂ targets and firm exports

The authors exploit differences across provinces, industries and years. The endogenous term in Table 3 is log SO₂ policy intensity × post × log baseline industry SO₂ emissions. They replace the log policy-intensity component with log **ventilation**, defined as wind speed at 10 m × atmospheric boundary-layer height. They average this product over 1998–2004 using the nearest ERA-Interim grid cells to provincial capitals. The two first-stage slopes are −3.932 and −4.503, with reported F statistics of **313.7 and 184.5** for the two export samples. All stages include province-by-year, industry-by-year and province-by-industry fixed effects. Standard errors are clustered by province–industry. [Shi and Xu, §3](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=6) · [Table 3](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=8)

**Assessment.** The paper shows a strong, negative first-stage relationship at the provincial level using its reported inference. The analogous city-level relationship needs to be estimated with city ventilation and actual assigned city targets. Higher ventilation disperses pollution and can lower exposure independently of the target. For this study, the threat is specifically a difference across industries in the effect of changes in ambient pollution, or other ventilation-related conditions, on productivity or exit. Province–industry clusters in the published table also allow a different dependence structure from clustering all observations that share a province-level instrument. A new provincial replication would need province-level inference. [Shi and Xu, Tables 1 and 3](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=6) · [Fu, Viard and Zhang, ambient pollution and manufacturing productivity](https://doi.org/10.1093/ej/ueab033)

**Other ventilation applications.** Qin, Fan, Li and Li (2021) use ventilation in a study of the 11th FYP SO₂ policy and prefecture wage growth and inequality. Xu and Sheng (2023) use provincial ventilation for provincial percentage targets in a study of green patents. The publisher previews verify the stated instruments. Their exact instrument construction and first-stage statistics were unavailable in the passages reviewed. These applications establish precedent across outcomes. They rely on the same underlying dispersion channel and share its exclusion concern for manufacturing outcomes. [Qin et al.](https://www.sciencedirect.com/science/article/abs/pii/S1049007821000014) · [Xu and Sheng](https://www.sciencedirect.com/science/article/pii/S0313592623001819)

### Gao and Zheng (2024) — Joint air and water targets in tonnes

The firm innovation study uses surveys in the Yangtze and Pearl River deltas and spans the 10th through 12th FYPs. In the 11th FYP the two measures are SO₂ and COD reduction volumes. The paper studies both in a joint 2SLS model. Equation (2) constructs a proportional allocation by multiplying each city's share of national base-year emissions by the national target in tonnes. Table 3 reports first-stage F statistics of approximately **360–364 for air and 45 for water** and Kleibergen–Paap rank Wald F statistics around **58**, with standard errors clustered by city. The own-instrument coefficients are positive. The results link air targets to higher innovation and water targets to lower innovation in that sample and across those plan periods. [Article](https://www.sciencedirect.com/science/article/abs/pii/S1049007824000332) · [Published text, Eq. (2) and Table 3](https://www.scribd.com/document/786681907/The-opposite-innovation-impacts-of-air-and-water-pollution-regulations-Evidence-from-the-total)

**Assessment.** Let baseline emissions of pollutant \(p\) be \(B_{pc}\) in city \(c\) and \(B_{pN}\) nationally. For the 11th FYP proportional allocation, the target tonnage and implied rate satisfy

$$
Z^{\mathrm{tons}}_{pc}=0.10 B_{pN}\frac{B_{pc}}{B_{pN}}=0.10B_{pc},
\qquad
\frac{Z^{\mathrm{tons}}_{pc}}{B_{pc}}=0.10.
$$

The published strength pertains to the tonnage treatment. In our single-plan percentage design, the rate offers only a common post-industry term, which the industry-by-year effects absorb. Using the tonnage instrument directly against the percentage target could leave a first stage, but that variation comes entirely from baseline local emissions. Baseline COD and SO₂ capture industrial scale, technology and sector mix. Those characteristics can predict different post-2005 outcomes for pollution-intensive firms even at the same assigned target. A common national mandate therefore supplies no independent city-level shock in the single-plan design. Use the paper as a benchmark for joint estimation, and use baseline emissions to study target allocation and differential trends. [Gao and Zheng, Eq. (2) and Table 3](https://www.scribd.com/document/786681907/The-opposite-innovation-impacts-of-air-and-water-pollution-regulations-Evidence-from-the-total) · [State Council's national 10% targets](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml)

### Yu and Cao (2023) — Rainfall interacted with initial SO₂ intensity

For 230 cities in 2006–2018, the study instruments the SO₂ percentage target with **annual precipitation × 2003 industrial SO₂ emissions per unit of city area**. It argues that low rainfall means less removal of ambient pollution and hence stronger pressure to set a tighter target. Table 5 reports a negative first stage and rank Wald F statistics of **15.938 without controls and 10.495 with controls**. The 2SLS outcome is city economic growth. Section III also explains that some missing 11th FYP targets are proxied with realized emissions changes or attained reductions. [Published text, data section and Table 5](https://www.scribd.com/document/830443515/%E5%81%8F%E5%90%91%E6%80%A7%E5%87%8F%E6%8E%92%E7%9B%AE%E6%A0%87%E5%88%86%E9%85%8D%E4%B8%8E%E5%8C%BA%E5%9F%9F%E9%97%B4%E5%85%B1%E5%90%8C%E5%AF%8C%E8%A3%95-%E4%BD%99%E6%B3%B3%E6%B3%BD)

**Assessment.** The assignment story requires rainfall observable before a target was set. Later rainfall can affect attainment and the resulting proxy for the treatment. The reported controlled statistic is close to the usual heuristic threshold, and the 11th FYP needs its own first stage. Rainfall can affect power supply, agriculture and transport, and interacting it with initial industrial pollution can accentuate the association with industrial composition. I would drop this candidate for our original SO₂ targets.

### Gao, He, Xu and Nie (2024) — Rainfall for SO₂ and COD in resource-based cities

The resource-city study covers 98 cities in 2006–2022. It instruments province–city SO₂ and COD **target gaps** with **annual rainfall** in separate specifications for a city development index. The authors report that both first-stage F statistics exceed 10. This is evidence of relevance for the respective gaps in that setting. A joint model requires a separate rank check for the two endogenous targets. [Published paper, §§3.2.2, 3.3 and 4.2.1, Table 4](https://www.resci.cn/EN/abstract/article/1007-7588/69798)

**Assessment.** Rainfall affects water availability, flood risk and electricity supply. Water-intensive and other firms can respond differently even within the same city and year. The argument from dilution applies most directly to ambient concentrations. The assigned COD target controls emissions **mass**, and a rainfall measure dated after assignment can move observed water quality independently of that assignment. These direct channels make rainfall a poor choice for our COD target. [Gao et al., §4.2.1](https://www.resci.cn/EN/abstract/article/1007-7588/69798) · [11th FYP COD allocation guidance](https://www.mee.gov.cn/gkml/zj/wj/200910/W020061201300621460294.pdf)

## Related water-regulation designs

- **Huang et al. (2023, 《财经研究》).** River density and average wind speed are used separately to instrument whether and when a city enacted an environmental target. The paper reports a positive first stage for river density and a negative one for wind speed. The outcome is firm pollution. The binary adoption measure has a different first stage from our pollutant-specific percentage cuts. River density also changes shipping access and the cost of securing water. These are direct channels for firm performance and exit. [Huang et al., variable definitions and §IV(6)](https://qks.sufe.edu.cn/J/j00001/Article/Html/ef77ab35-6d76-4822-bda7-967dd7c0bc51)
- **He, Wang and Zhang (2020).** The upstream–downstream discontinuity at monitoring stations identifies a local change in water enforcement and has a firm-level outcome. Monitor position is a reasonable starting point for a separate enforcement design if historical stations and firm geocodes can be recovered. It would be a poor excluded variable for the assigned city COD target because it changes treatment of nearby firms directly. [He, Wang and Zhang](https://doi.org/10.1093/qje/qjaa024)
- **Historical COD allocation rule.** SEPA's 2006 guidance uses boundary-section concentration objectives, baseline concentrations and attenuation coefficients for allocating basin or regional COD totals. This is a lead for archival work. A formula-based instrument would need evidence that a province applied a specific rule to its original city target, a surviving first stage after conditioning on existing industrial conditions, and an exclusion argument for the inputs. A model based on hydrology alone can inherit direct water-supply and transport channels. [环发〔2006〕189号, annex §II](https://www.mee.gov.cn/gkml/zj/wj/200910/W020061201300621460294.pdf)

## How to assess a candidate on our data

1. **Match the regressor and instrument.** Let \(T_{pc}\) be the original percentage cut for pollutant \(p\) assigned to city \(c\). Let \(E^0_{pj}\) be pre-policy industry exposure. Instrument \(T_{pc}\times E^0_{pj}\times\mathrm{Post}_t\) with \(Z_{pc}\times E^0_{pj}\times\mathrm{Post}_t\), using the same controls, weights, sample and fixed effects in both stages. The exit benchmark uses city-by-year, industry-by-year and city-by-industry effects. An alternative with firm effects needs a clear rule for movers and industry switches. A province-level instrument interacted with industry can survive city-by-year effects. Province-by-industry-by-year effects absorb it. [Project exit specification](../output/exit_KL_20261105/README.md) · [Joint-target design](research_ideation_joint_targets_firm_exit.md)
2. **Verify assignment and the first stage.** Use documented original city targets and record the provenance of both targets and instruments. Begin with a city-level first stage and report within-province variation. Then estimate the first stage on the residualized treatment terms in the firm design. Pre-policy city ventilation is feasible using the average of \(\sqrt{u_{10}^{2}+v_{10}^{2}}\times H_{\mathrm{BL}}\) over 1998–2004, using harmonized city boundaries. This is a city-level adaptation of Shi and Xu's province-capital construction. Check the first stages on the full verified target support. Trimming both tails of the assigned targets can select on endogenous treatment values and change the population. Compare the project's trimmed sample separately. [Shi and Xu, §3](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=6) · [ECMWF variable documentation](https://confluence.ecmwf.int/pages/viewpage.action?pageId=662510445)
3. **Check rank and inference for both targets.** The matrix of correlations between excluded instruments and endogenous interactions, after residualization, needs rank two in a two-term model and rank six in the six-term S/C/B specification. Two pollutant shifters interacted with each of the three groups and post would supply six columns to evaluate. An SO₂ candidate alone also leaves the endogeneity of COD to address when the two assigned targets are correlated. Allow cross-pollutant first-stage coefficients and report their signs, partial \(R^2\), conditional first-stage strength and weak-IV-robust intervals. Use city clustering as the starting point for city-level instruments and assess province or spatial dependence where assignments or physical inputs are shared. For province-level instruments, use province-level inference. Strength and overidentification diagnostics address testable features of the model. Exclusion rests on the institutional argument. [Lewis and Mertens, robust weak-IV diagnostics for multiple regressors](https://www.newyorkfed.org/research/staff_reports/sr1020)
4. **Probe the exclusion restriction at the level of the comparison.** Check whether the candidate predicts the pre-policy change in the high- versus low-exposure outcome gap, and whether it predicts exposure to prior SO₂ zones, independent energy mandates or other programs with industry-specific effects. For exit, use earlier cohorts genuinely at risk before 2006. A cohort defined to be alive in 2005 has mechanically flat prior permanent exit. Check sensitivity to pre-policy emissions, industry mix and prior environmental designations interacted with group and time. A strong first stage and reassuring placebos are useful evidence, but the institutional case for exclusion still matters. [1998 SO₂ zone policy](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676362.shtml) · [Cohort and pre-trend design](research_ideation_joint_targets_firm_exit.md)

The estimand is the change in a firm outcome associated with a tighter assigned target for more-exposed industries relative to the comparison industries. With heterogeneous responses, any IV result would depend on the particular variation in targets predicted by that instrument. A complementary water-enforcement design or an analysis of mandated plant closures would answer a different policy question.

## Search coverage

The search started from the existing bibliography and prior Zotero matches. The live Zotero API returned a local network permission error during this pass. English and Chinese searches followed instrument names, paper citations, primary journal pages, author copies and original allocation documents. Several previews support the instrument description but leave the implementation or first-stage table unavailable. The first-stage statistics here come from the papers' estimation samples.

## BibTeX entries

```bibtex
@article{cao_gong_liu_mandates_2025,
  author  = {Cao, Jing and Gong, Yazhen and Liu, Qingfeng},
  title   = {Coordinating Climate Mitigation and Pollution Control Policies: Insights from {China}'s {SO2} Reduction Mandates},
  journal = {Energy Economics},
  year    = {2025},
  volume  = {144},
  pages   = {108370},
  doi     = {10.1016/j.eneco.2025.108370}
}

@article{Shi2018_environmental_exports,
  author  = {Shi, Xinzheng and Xu, Zhufeng},
  title   = {Environmental Regulation and Firm Exports: Evidence from the Eleventh Five-Year Plan in {China}},
  journal = {Journal of Environmental Economics and Management},
  year    = {2018},
  volume  = {89},
  pages   = {187--200},
  doi     = {10.1016/j.jeem.2018.03.003}
}

@article{qin_fan_li_li_income_2021,
  author  = {Qin, Ming and Fan, Lin-feng and Li, Jing and Li, Yi-fei},
  title   = {The Income Distribution Effects of Environmental Regulation in {China}: The Case of Binding {SO2} Reduction Targets},
  journal = {Journal of Asian Economics},
  year    = {2021},
  volume  = {73},
  pages   = {101272},
  doi     = {10.1016/j.asieco.2021.101272}
}

@article{xu_sheng_regulations_2023,
  author  = {Xu, Jian and Sheng, Yan},
  title   = {Regulations, Politics, and Firm Green Innovation},
  journal = {Economic Analysis and Policy},
  year    = {2023},
  volume  = {80},
  pages   = {13--32},
  doi     = {10.1016/j.eap.2023.07.014}
}

@article{gao_zheng_opposite_2024,
  author  = {Gao, Yanyan and Zheng, Jianghuai},
  title   = {The Opposite Innovation Impacts of Air and Water Pollution Regulations: Evidence from the Total Emissions Control Policy in {China}},
  journal = {Journal of Asian Economics},
  year    = {2024},
  volume  = {92},
  pages   = {101738},
  doi     = {10.1016/j.asieco.2024.101738}
}

@article{yu_cao_biased_targets_2023,
  author  = {余, 泳泽 and 曹, 瑞},
  title   = {偏向性减排目标分配与区域间共同富裕},
  journal = {数量经济技术经济研究},
  year    = {2023},
  volume  = {40},
  number  = {12},
  pages   = {27--48}
}

@article{gao_he_xu_nie_resource_cities_2024,
  author  = {Gao, Honggui and He, Meixuan and Xu, Yingying and Nie, Anrui},
  title   = {Impact of Environmental Target Constraints on High-Quality Economic Development of Resource-Based Cities},
  journal = {Resources Science},
  year    = {2024},
  volume  = {46},
  number  = {10},
  pages   = {1976--1995},
  doi     = {10.18402/resci.2024.10.06}
}

@article{huang_qi_gan_liu_linkage_2023,
  author  = {Huang, Jiqiang and Qi, Yu and Gan, Xingqiong and Liu, Feng},
  title   = {Environmental Target Constraints, Vertical Industrial Linkage, and Corporate Emission Strategies},
  journal = {Journal of Finance and Economics},
  year    = {2023},
  volume  = {49},
  number  = {12},
  pages   = {77--90},
  doi     = {10.16538/j.cnki.jfe.20230714.301}
}

@article{he_wang_zhang_watering_2020,
  author  = {He, Guojun and Wang, Shaoda and Zhang, Bing},
  title   = {Watering Down Environmental Regulation in {China}},
  journal = {Quarterly Journal of Economics},
  year    = {2020},
  volume  = {135},
  number  = {4},
  pages   = {2135--2185},
  doi     = {10.1093/qje/qjaa024}
}

@article{fu_viard_zhang_pollution_productivity_2021,
  author  = {Fu, Shihe and Viard, V. Brian and Zhang, Peng},
  title   = {Air Pollution and Manufacturing Firm Productivity: Nationwide Estimates for {China}},
  journal = {The Economic Journal},
  year    = {2021},
  volume  = {131},
  number  = {640},
  pages   = {3241--3273},
  doi     = {10.1093/ej/ueab033}
}

@article{duan_et_al_critical_loads_2001,
  author  = {Duan, Lei and Xie, Shaodong and Zhou, Zhongping and Ye, Xuemei and Hao, Jiming},
  title   = {Calculation and Mapping of Critical Loads for {S}, {N} and Acidity in {China}},
  journal = {Water, Air, \& Soil Pollution},
  year    = {2001},
  volume  = {130},
  pages   = {1199--1204},
  doi     = {10.1023/A:1013908629150}
}

@article{ge_et_al_critical_loads_2023,
  author  = {Ge, Xiaodong and Yu, Qian and Duan, Lei and Zhao, Yu and Posch, Maximilian and Hao, Jiming},
  title   = {High-Resolution Maps of Critical Loads for Sulfur and Nitrogen in {China}},
  journal = {Scientific Data},
  year    = {2023},
  volume  = {10},
  pages   = {339},
  doi     = {10.1038/s41597-023-02178-z}
}

@techreport{lewis_mertens_weak_iv_2022,
  author      = {Lewis, Daniel J. and Mertens, Karel},
  title       = {A Robust Test for Weak Instruments with Multiple Endogenous Regressors},
  institution = {Federal Reserve Bank of New York},
  year        = {2022},
  type        = {Staff Report},
  number      = {1020},
  url         = {https://www.newyorkfed.org/research/staff_reports/sr1020}
}
```
