# Evidence inventory

Snapshot of 2 December 2026, compiled read-only by the writing session. No analysis was rerun. Every number below was read from the cited file, and the headline values were checked against the saved coefficient or test tables. This inventory locates the evidence. It is not a research handoff. Under [the writing rules](../AGENTS.md), a claim enters the manuscript only after the research owner confirms it in a handoff, or after the writer records an existing verified release with its version, locator and validation record.

## Versions and access

| Source | State at snapshot | Access |
|---|---|---|
| `D:\my-project` | `main` at `f8fe559`. All `output/` directories are Git-ignored, so the [hash appendix](#sha-256-of-cited-result-files) identifies them. | Local checkout. Firm microdata stay in the research environment. |
| `D:\PhDPaper` | `master` at `ca65e01`. Chapter 1 (NSMF monitoring and COD) and Chapter 3 (migration) outputs are Git-ignored. The latest Chapter 1 outputs date from 20 October and Chapter 3 outputs from 17 October. | Separate repository with its own [rules](../../../PhDPaper/AGENTS.md). Its outputs are not yet covered by a handoff to this workspace. |
| Target roster | `Data/Target_11FYP.dta` in this repository and `D:\PhDPaper\shared\data\Target_11FYP.dta` are byte-identical (SHA-256 `99afd6fd…5baf4`). Chapter 3 applies two documented COD corrections in its analysis file. The firm studies here use the stored values. | Both repositories. |

## Status codes

| Code | Meaning |
|---|---|
| Verified | Computation independently checked, and the identifying diagnostics support the claim as worded. |
| Suggestive | Computation checked. Pre-trend tests are acceptable, but the estimate does not survive multiplicity adjustment or alternative inference, or the reverse. |
| Descriptive | Computation checked, but pre-trend tests or measurement checks fail. Report only as an association or a description. |
| Null | Computation checked. No robust effect. Report with intervals as a bounded or null result. |
| Historical | Superseded sample or identity base. Use only for comparison or provenance. |
| Missing | No analysis exists. |

Unless noted, firm estimates come from OLS with city × year, two-digit industry × year and city × industry fixed effects, standard errors clustered by city, policy onset in 2006 and 2005 as the event-study reference. Targets are signed city reduction assignments scaled per 10 percentage points. Industry groups are S (SO₂-only high), C (COD-only high), B (both high) and N (neither, the reference). In a path label such as so2_S, the first part names the target and the letter names the industry group. "Six-term" means both targets interacted with S, C and B. Holm adjustments use the families defined in each release.

## A. Policy and treatment

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| A1 | Cities received two signed assignments with real joint variation. | 330 prefecture codes, both targets observed for 305. The two targets correlate at 0.295. Negative values permit growth. | `Data/Target_11FYP.dta`; [joint-target ledger](../../quality_reports/separating_so2_cod_evidence_and_notation.md), evidence table rows 1–2; `D:\PhDPaper\chapter3\docs\terp_target_audit.md` | Ledger of 22 Oct; Chapter 3 target audit | Verified |
| A2 | Targets follow an official 2005-baseline, 2010-cap formula, with known discrepancies. | 18 of 20 checked Fujian cells match. Zhangzhou and Ningde COD are published as 2.0 and 4.1 against stored 2.1818 and 4.4. The national hand-coding ledger and the reason for 25 missing roster values are not recovered. Shenzhen and Zhuhai figures conflict with other sources. | `D:\PhDPaper\chapter3\docs\terp_target_provenance.md`; [provincial allocation review](../../quality_reports/lit_review_11th_fyp_provincial_target_allocation.md); [ventilation log](../../quality_reports/session_logs/2026-12-01_firm_behavior_literature_and_ventilation_iv_01a1f9a5.md), open issue 1 | Chapter 3 provenance check (`05c_validate_terp_provenance.log`) | Verified with open issues (gap R7) |
| A3 | The controlled industries are documented in official sources. | SO₂: coal-fired power and smelting. COD: pulp and paper, brewing, textile dyeing. He, Wang and Zhang's QJE Table S2 is traced to the 2010 disclosure consultation and the 2008 listed-company review catalogue (环办函〔2008〕373号). | [Official industry review](../../quality_reports/lit_review_official_so2_cod_industries.md); [QJE source trace](../../quality_reports/he_qje_industry_policy_sources.md); [period evidence](../../quality_reports/11th_fyp_industry_targeting_policy_evidence.md) | Literature and source review, 23–25 Nov | Verified |
| A4 | Policy timing. | The State Council approved provincial allocations in August 2006. Firm studies set Post from 2006. The growth-target study omits the 2006 programme. Chapter 1 uses 2007, when NSMF monitoring started. | [Growth-target report source](../../quality_reports/prefecture_announced_targets.qmd), line 71; `D:\PhDPaper\chapter1\docs\cod_chapter_reframing.md` | Report sources | Verified; harmonization needed (gap R7) |

## B. Data and measurement

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| B1 | Firm identities are consistent over time. | Final-GY ASIF: 3,977,346 rows, 921,430 identities, 204 original variables. `analysis_preferred == 1` selects 3,977,312 firm-years. | [Final-GY reproduction guide](../../docs/asif_card_gy_final/REPRODUCTION.md); [root instructions](../../AGENTS.md), project-state table | Approved Stage 1–3 replay and delivery receipt | Verified |
| B2 | Registry status can be attached to survey firms. | The exit gate built 1,324,712 transitions for 392,529 incumbent firms. 29,885 candidates were removed by shared-group later-presence vetoes. Registry status is unknown for 91,025 unmatched firms. | `output/exit_final_GY_20261119/results_summary.json`, field `panel` | `independent_panel_verification.json` in the same folder | Verified |
| B3 | Industry codes are harmonized across the 2002 classification change. | A pre-2003 split across divisions leaves the row unresolved. Study restrictions are applied after assignment. | [Industry assignment rules](../../docs/asif_card_gy_final/REPRODUCTION.md#industry-assignment-in-the-manufacturing-studies); [harmonization report](../../quality_reports/industry_harmonization.md) | [Independent verification](../../quality_reports/industry_harmonization_verification.md) | Verified, conditional on documented judgments |
| B4 | CESD coverage of thermal power breaks in 2006, while ASIF coverage does not. | CESD records for 4411 fall from 1,221 in 2005 to 87 in 2006, and ASIF records rise from 1,232 to 1,306. Persistent 2006 breaks also affect 3681 and 4420. | `output/final_gy_i1_four_digit_coverage_20261124/report/index.html` | [Coverage review](../../quality_reports/final_gy_i1_four_digit_coverage_r_review.md) | Verified |
| B5 | COD reporting in CESD changes sharply after 2005. | Rows lacking valid COD rise from 0.75% in 2005 to 27.16% in 2006 and 29.85% in 2007. This audit used the `D:\PhDPaper` CESD file, which is not the project's CESD stayer panel. | `D:\PhDPaper\chapter1\docs\cod_cesd_coverage_decomposition.md` | PhDPaper audit of 18 Oct, executive summary, risk 2 | Verified for that file; replication on the project panel needed (gap R4) |
| B6 | The production sample is defined. | First assigned year by 2004, at least 30 employees, accounting checks, at least four years and the complete assigned span. Result: 910,764 firm-years, 135,532 firms, 305 cities, 30 industries. A historical KL sample with employment of at least 8 (1,028,741 rows) was described as the user's preferred revision. | `output/final_gy_i1_production_cesd_20261120/gate/asif_sample_flow.csv`; [project memory](../../MEMORY.md), entries `survivor-sample` and `employment-threshold-bridge` | [Production plan and verification](../../quality_reports/plans/2026-11-20_final_gy_i1_production_cesd.md) | Verified; choice of estimand open (gap R1) |

## C. Production and investment

Main release: `output/final_gy_i1_production_cesd_20261120/`, final-GY categorical I1, six-term joint models, static estimates from `estimates/coefficients.csv` (filter `model = Six`, `arm = Joint`, `dynamic = FALSE`) and joint lead tests from `estimates/tests.csv` (`test = pre_all`). The plan records 96 ASIF and 148 CESD fits and an independent recomputation of all 366 tests.

| ID | Argument supported | Evidence | Locator | Validation record | Status |
|---|---|---|---|---|---|
| C1 | Tighter SO₂ targets slightly reduced output in SO₂-only industries. | so2_S −0.00590 (SE 0.00234, p = 0.0123, Holm 0.629). No other path has p < 0.10. Leads: six-term p = 0.332 (Holm 0.874), four-term p = 0.192. | `ln_real_output`, path `so2_S`; tests `pre_all` | Production plan, verification section | Suggestive |
| C2 | The same pattern appears in sales. | so2_S −0.00608 (SE 0.00239, p = 0.0113, Holm 0.600); cod_C −0.0161 (SE 0.0085, p = 0.060). Leads: six-term p = 0.291. | `ln_real_sales` | Same | Suggestive |
| C3 | Employment did not respond. | Every path has p ≥ 0.34 (largest, cod_C, 0.00677 with p = 0.340). Leads reject: p = 2.75 × 10⁻⁶ (Holm 2.2 × 10⁻⁵). | `ln_employment` | Same | Descriptive (no effect, failing pre-trends) |
| C4 | Profit fell in COD-only industries under COD targets. | cod_C −0.1185 in asinh units (SE 0.0469, p = 0.0121, Holm 0.628). Leads reject: p = 2.6 × 10⁻¹³. | `asinh_real_profit` | Same | Descriptive |
| C5 | Investment responses. | asinh investment cod_S +0.2190 (SE 0.0778, p = 0.0052, Holm 0.280), leads p = 0.0019. Fixed capital leads p = 0.0018. The raw investment-rate change passes its lead test (p = 0.549), with cod_C +8.18 (SE 4.72, p = 0.084) and cod_B +8.12 (SE 4.19, p = 0.054). | `asinh_real_investment`, `ln_real_fixed_capital`, `investment_rate_change_raw` | Same | Descriptive, except investment-rate change: Suggestive |
| C6 | Continuous exposure gives the same direction for output. | 25th–75th percentile SO₂-intensity contrast per 10 points: −0.098% [−0.176, −0.019], p = 0.015 (raw intensity); −0.473% [−0.893, −0.050], p = 0.028 (log intensity). All-lead p = 0.015 (raw) and 0.129 (log). Without electricity and heat: −0.06% and −0.23%, intervals include zero. Investment leads reject (p = 0.039 raw, 1.17 × 10⁻⁷ log). | `output/final_gy_i1_continuous_20261126/report/index.html`, section "Key estimates" | [Review, 95/100](../../quality_reports/final_gy_i1_continuous_20261126_r_review.md) | Suggestive |
| C7 | Output pre-trends are acceptable across exposure definitions once compared on common restrictions. | 989,664 firm-years (960,779 without electricity and heat). Common eight-lead tests: p = 0.710, 0.688, 0.926 (raw, log, quartile), and 0.530, 0.461, 0.834 without electricity and heat. The raw model's own all-lead test moves from 0.015 to 0.720 when electricity and heat are dropped. 2008 SO₂ contrast without electricity and heat: −0.28% (raw), −0.49% (log), −0.85% (quartile). | `output/final_gy_i1_asif_intensity_comparison_20261126/index.html`, "Primary comparison" and pre-trend table | [Review, 95/100](../../quality_reports/final_gy_i1_asif_intensity_comparison_r_review.md) | Verified as a diagnostic |
| C8 | Earlier KL-based production estimates. | November 10 and strict-2004 releases on KL histories. Explorer-reported values have not been rechecked here. | `output/i1_latest_20261110/report/results.html`; `output/i1_latest_20261110/asif_strict_2004_output/` | [Release quality](../../quality_reports/i1_latest_release_quality.md); [strict-2004 review](../../quality_reports/i1_asif_strict_2004_results_r_review.md) | Historical |
| C9 | Adding the second target changes a published employment estimate little. | Liao and Zhang, 859,267 common firm-years: raising the SO₂ target from 10% to 20% gives −3.09% employment in high-SO₂ industries with SO₂ alone and −3.37% with COD added; paired p = 0.494. | `output/liao_zhang_author_20261127/report.html` | [Replication handoff log](../../quality_reports/session_logs/2026-12-01_11fyp_firm_outcomes_replication_handoff_01a1c470.md) | Verified (replication) |
| C10 | No usable instrument exists for the targets. | Ventilation: city first stage F = 5.15 (p = 0.031, 305 cities), sign opposite to the hypothesis; F = 1.44 after trimming. Firm conditional F: 4.39 and 3.44 (output, 989,664 firm-years), 4.33 and 3.51 (investment, 650,496). | `output/ventilation_first_stage_20261201/tables/city_first_stages.csv`, `firm_first_stages.csv` | Ventilation log, verification table | Verified (supports not using IV) |

## D. Emissions and environmental compliance

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| D1 | COD emissions fell in both-high industries under SO₂ targets. | CESD stayer panel (277,932 firm-years, 42,764 firms). so2_B −0.0302 (SE 0.0100, p = 0.0028, Holm 0.165). Leads reject: p = 1.0 × 10⁻⁵ (Holm 8.1 × 10⁻⁵). | Production release, `ln_cod`, sample `base` | Production plan | Descriptive |
| D2 | SO₂ emissions fell in both-high industries under SO₂ targets. | so2_B −0.0177 (SE 0.0074, p = 0.0175, Holm 0.944). Leads reject: p = 4.6 × 10⁻¹². | `ln_so2`, sample `base` | Same | Descriptive |
| D3 | Pollution outcomes in general fail parallel-trend tests. | Of 10 CESD outcomes, 8 reject six-term leads after Holm adjustment. COD generation (p = 0.236) and wastewater facilities (Holm 0.065) are the exceptions. | `estimates/tests.csv`, `dataset = CESD`, `test = pre_all` | Same | Verified as a diagnostic |
| D4 | Continuous exposure does not change the CESD conclusion. | COD × COD intensity −0.131% [−0.614, 0.354], p = 0.594. SO₂ × SO₂ intensity −0.037%, p = 0.850. All-lead p = 0.011 (COD) and 2.13 × 10⁻⁵ (SO₂). | Continuous report, "Key estimates" and lead table | Continuous review | Descriptive |
| D5 | City industrial SO₂ emissions fell where SO₂ targets were tighter. This is the most robust result in the project. | −0.0616 log points (province SE 0.0195, province p = 0.0050; Webb wild p = 0.0054), 484 observations, 242 prefectures. Annualized pre-policy trend −0.0054 per year (province p = 0.325, Rademacher wild p = 0.334). The 2003–05 event-path joint test gives p = 0.534. | `D:\PhDPaper\chapter3\output\tables\tab_common_sample_responses.csv`, row SO2/`ln_so2_emitted`; `tab_environmental_pretrends.csv`, row 1; `D:\PhDPaper\chapter3\docs\migration_channels_common_sample_pretrends.md` | PhDPaper audit, 18 Oct, executive summary row 1 | Verified (conditional on nonrandom assignment) |
| D6 | City COD outcomes and monitored-firm allocation do not give clean evidence. | City log(1 + COD) −0.0447 (SE 0.0229, p = 0.052, 2,931 city-years), leads p = 0.0070. COD removed −0.1203 (SE 0.0374, p = 0.0014), leads p = 0.0004. Manufacturing firm log COD −0.0420 (SE 0.0255, p = 0.101, 417,683 firm-years), leads p = 0.245. Water-roster firm DDD +0.0416 (p = 0.340). | `D:\PhDPaper\chapter1\output\tables\tab_cod_ml_city_main.csv`, `tab_cod_ml_firm_main.csv` and the matching `_tests.csv`; `D:\PhDPaper\chapter1\docs\cod_chapter_reframing.md` | PhDPaper session logs of 20 Oct | Descriptive (city); Suggestive (firm DID) |
| D7 | The project can reproduce the closest COD firm study. | Fan et al. (2025): Table 1(4), Figure 2 and all four Appendix D1 columns match at published precision, with 300,617 firm-years. | `output/fan_cje_2025_replication_20261126/joint/appendix_d1_verification.csv` (all four match flags true) | [Replication review](../../quality_reports/fan_cje_2025_joint_r_review.md); replication log | Verified (replication) |

## E. Firm exit

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| E1 | Registry-confirmed exit has acceptable pre-trends on the final-GY base. | Five-year 注销 or 吊销, linear model: 1,210,914 transitions, 271,737 firms, 305 cities, 15,678 events. 18-lead tests p = 0.0901 (I1) and 0.1348 (I3), Holm 1. Static so2_B +0.0394 percentage points (SE 0.0197, p = 0.046, Holm 1). | `output/exit_final_GY_20261119/results_summary.json`, `headline`; `results/results.html` | [Exit plan with independent review, 93/100](../../quality_reports/plans/2026-11-19_final_gy_exit.md); [exit log](../../quality_reports/session_logs/2026-11-19_final_gy_exit.md) | Suggestive |
| E2 | Hazard models give opposite signs for the two targets in both-high industries. | Complementary log-log, main analysis: so2_B 0.0535 (SE 0.0262, p = 0.042, hazard ratio 1.055); cod_B −0.1347 (SE 0.0688, p = 0.051, hazard ratio 0.874). City-stratified Cox: 0.0524 (p = 0.044) and −0.1334 (p = 0.052). Leads p = 0.137 (log-log) and 0.127 (Cox). Sample 1,001,825 transitions, 233,852 firms, 298 cities, 15,666 events after 209,089 transitions were lost to separation. | `output/exit_final_GY_I1_hazards_20261119/report/static_coefficients.csv` (`analysis = Main analysis`), `pretrend_tests.csv`, `sample_counts.csv` | Hazard plan, `quality_reports/plans/2026-11-19_final_gy_i1_exit_hazards.md` | Suggestive |
| E3 | Survey disappearance is not a valid substitute for legal exit in this design. | On 1,001,606 common transitions (233,742 firms, 295 cities): 15,646 registry exits against 97,552 disappearances. Omnibus lead p = 0.0979 for registry exit and 0.00016 for disappearance. In the full final-GY release, disappearance leads give p = 7.2 × 10⁻⁷ (I1). | `output/exit_final_GY_I1_disappearance_20261121/report/results.html`; `results_summary.json` | `quality_reports/plans/2026-11-21_final_gy_i1_disappearance.md` | Verified (measurement finding) |
| E4 | Continuous exposure shows no exit effect. | Hazard ratio 0.995 [0.987, 1.004], p = 0.279 (SO₂); 0.993 [0.979, 1.008], p = 0.383 (COD). Leads p = 0.203. | Continuous report, "Key estimates" | [Cox review, 93/100](../../quality_reports/final_gy_i1_continuous_cox_20261126_r_review.md) | Null |
| E5 | Historical KL exit estimates. | 1,142,104 transitions, 245,324 firms, 10,290 five-year events. Joint leads reject (p = 0.000394 for I1, 0.001386 for I3) and no baseline coefficient is significant at 5%. | `output/exit_KL_20261105/results.html`, `README.md` | [KL exit review](../../quality_reports/exit_KL_20261105_review.md) | Historical; not causal |
| E6 | October exit studies on the pre-final-GY panel. | Five-year registry exit, disappearance and window comparisons. | `output/exit_ddd_20261030/`, `output/exit_window_robustness_20261030/`, `output/exit_asif_disappearance_20261030/` | [Exit DDD review](../../quality_reports/exit_ddd_review.md) and companions | Historical |

## F. Market-level allocation

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| F1 | Adjustment shifted output or emissions between continuing firms, entrants and exiters. | No decomposition into within-firm, between-firm, entry and exit components exists. No firm productivity outcome has been estimated, although TFP inputs exist (`Data/tfp-to-jiaqi.dta`, `Data/ASIFtfp9809_raw.dta`). | None | None | Missing (gap R5) |
| F2 | Land allocation by industry did not clearly respond. | PPML, 266 cities, 23 provinces, 22,824 count and 22,743 area cells. 2010 relative to 2007: SO₂-only −1.9% (counts) and −0.6% (area); COD-only −4.4% and −11.1%. All intervals include zero; none of 12 tests passes Holm at 5%. | `output/prefecture_land_industry/models/coefficients.csv`; [results report](../../quality_reports/prefecture_land_industry_results.html) | [Land and work-report log](../../quality_reports/session_logs/2026-12-01_prefecture_land_targets_work_reports_5d96c935.md), validation table | Null |
| F3 | Firm entry did not clearly respond. | CARD registrations, Chapter 3 common sample: SO₂ −0.0061 (SE 0.0056, p = 0.285), COD −0.0203 (SE 0.0201, p = 0.315). Chapter 1: −0.00055 (SE 0.0094, p = 0.953). | `tab_common_sample_responses.csv`, `ln1p_firm_entry`; `tab_cod_ml_city_main.csv` | PhDPaper audits | Null |
| F4 | Export responses. | Shi and Xu could not be reproduced. On raw ASIF the exporter-share coefficient is +0.00102 (SE 0.00118) against a published −0.004 (0.001). | `output/shi_xu_2018_raw_sample_20261130/models/benchmark.csv` | Replication log | Missing for substantive claims; usable only as an independent reconstruction |

## G. Government responses

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| G1 | Cities given tighter COD assignments announced lower growth targets. | COD −0.407 percentage points of announced GDP growth (SE 0.134, 95% CI −0.686 to −0.128, p = 0.006, 189 cities); SO₂ −0.065 (SE 0.026, p = 0.022). Pre-period joint test p = 0.115. Restricting both targets to the 10th–90th percentiles widens both intervals across zero. Assignment also predicts whether a report is available (joint p = 0.041). | `output/prefecture_work_reports/target_coding/estimates_coefficients.csv` (`term = post:cod_dose`, `outcome = gdp`); `estimates_pretrends.csv`; [report](../../quality_reports/prefecture_announced_targets.html) | Land and work-report log; [coverage review](../../quality_reports/prefecture_work_reports_availability_r_review.md) | Suggestive |
| G2 | Tighter SO₂ assignments came with lower fiscal revenue targets. | −0.219 points (−0.320 to −0.117), 110 cities. Guangdong and Fujian supply most of the identifying variation. COD fiscal leads reject (p = 0.019). | Same files, fiscal outcomes | Same | Suggestive (SO₂); Descriptive (COD) |
| G3 | Land pledges in work reports. | 1,191 annual programmes coded: 108 link land to revenue, 69 to industrial investment. The SO₂ association with recruitment pledges is +0.97 points in 186 cities and +0.09 after omitting three cities. In Henan, 10 points of tighter COD is associated with 48.7% fewer paid grants (−71.1% to −8.8%). | [Land-pledge report](../../quality_reports/prefecture_land_commitments.html); `output/prefecture_land_yearbooks/analysis/matched_henan_yearbook.csv` | [Land-pledge review](../../quality_reports/prefecture_land_commitments_r_review.md) | Descriptive |
| G4 | Environmental effort and the industrial tax base. | Environmental investment, wastewater treatment rate, industrial VAT and profits-and-taxes: no coefficient survives Holm; 5 of 8 primary joint lead tests reject; wastewater zeros are unresolved. Scientific gate recorded as FAIL. | [Current trade-off record](../../quality_reports/prefecture_government_tradeoff_current_20261120.md); `output/prefecture_so2_cod/tradeoff_current_v2/` | [Trade-off review](../../quality_reports/prefecture_government_tradeoff_estimate_r_review.md) | Descriptive |
| G5 | Monitoring and infrastructure responses in Chapter 1. | Sewage treatment rate +1.044 points (SE 0.767, p = 0.175). NSMF share and gap null. The roster's share of observed COD in the ≥10% target bin rose from 45.21% (2007) to 51.38% (2010). The reconstructed 3,168-ton SO₂ cutoff has a weak local first stage (fuzzy IV KP F ≈ 0.64). | `D:\PhDPaper\chapter1\output\tables\tab_cod_ml_city_main.csv`, `tab_cod_ml_annual_roster_bins.csv`, `tab_fuzzy_iv_verified.tex` | PhDPaper audit, 18 Oct | Null (sewage, NSMF); Descriptive (roster share); not usable for causal monitoring claims |
| G6 | Coverage of the work-report corpus. | 156 of 282 cities have a 2003 candidate. Fifteen complete 2003 speeches remain outstanding. | [Coverage report](../../quality_reports/prefecture_work_report_coverage.html); `output/prefecture_work_reports/priority_2003/open_requests.csv` | Coverage review | Verified (data status) |

## H. Household migration

Chapter 3 in `D:\PhDPaper`: prefecture panel for 2005 and 2010, province × period fixed effects, adjusted sample of 251 prefectures and 502 observations. The outcome is the share of residents aged 15–60 whose hukou prefecture differs from the destination and who arrived within five years, in percentage points.

| ID | Argument supported | Evidence | Source and locator | Validation record | Status |
|---|---|---|---|---|---|
| H1 | SO₂ targets did not detectably change in-migration. | −0.0924 (SE 0.0602, p = 0.126). Province-level wild bootstrap p = 0.283 and 0.288. | `D:\PhDPaper\chapter3\output\tables\tab_main_reduced_form.csv`, column `so2_adjusted`; `tab_wild_cluster_inference.csv` | `D:\PhDPaper\chapter3\docs\baseline_validation_decision.md` | Null |
| H2 | The COD estimate is fragile. | −0.4224 (SE 0.2481, p = 0.090). Province SE 0.3641, Webb p ≈ 0.145. Excluding Guangdong: −0.1056 (SE 0.192). With Wenchuan, six-basin and Guangdong controls: −0.1787 (SE 0.2054). | `tab_main_reduced_form.csv`, `cod_adjusted`; `tab_cod_competing_shock_sensitivity.csv` | Same; `competing_shock_sensitivity.md` | Null (not robust) |
| H3 | Labour-market channels are not robust. | 242-prefecture common sample: employment, wages, CARD entry and immigration are null after small-cluster inference and multiplicity adjustment. The COD wage coefficient (+0.0110, prefecture p = 0.039) is not familywise robust. | `tab_common_sample_responses.csv` | `migration_channels_common_sample_pretrends.md` | Null |
| H4 | The migration measure is valid. | Correlation with official 2010 tables 0.9673 (Spearman 0.9336) for 297 of 299 prefectures, although the official definition is broader. | `D:\PhDPaper\chapter3\docs\destination_immigration_validation_audit.md` | Chapter 3 validation scripts 22a–22c | Verified |
| H5 | Design limits. | Two waves only. The 2000 placebo is not estimable because hukou prefecture is missing in 2000. The 2010 extract lacks Qinghai, Ningxia and Xinjiang. Origin–destination designs were not authorized. | `D:\PhDPaper\chapter3\README.md`, "Remaining limitations" | Chapter 3 README | Verified (limits) |

## Mapping of arguments to evidence strength

| Argument in the narrative | Strongest evidence | Current status |
|---|---|---|
| Aggregate SO₂ fell with target stringency | D5 | Verified |
| Average manufacturing scale effects were small and concentrated in SO₂-only industries | C1, C2, C6, C7 | Suggestive |
| Employment did not adjust | C3, C9 | Descriptive; consistent with replication |
| Capital and investment responded | C5 | Descriptive |
| Firms abated at source | D1–D4, D6 | Descriptive |
| Exit responded, with signs that differ by target | E1, E2 | Suggestive |
| Exit measurement matters | E3 | Verified |
| Reallocation across firms explains the gap between aggregate and firm effects | F1 | Missing |
| Local governments traded growth ambitions against targets | G1, G2 | Suggestive |
| Households did not move in response | H1–H3 | Null |

## SHA-256 of cited result files

Computed on 2 December 2026 from the working copies.

| SHA-256 | Bytes | File |
|---|---:|---|
| `ef1f5e02e0ce94d2da1d8dc694b29316e0cf01f37dfe07d3d0a82d653ec0aaaa` | 603,523 | `output/final_gy_i1_production_cesd_20261120/estimates/coefficients.csv` |
| `476b05e104714ddc74152830292dafcc6058624e1d85b8c41d0adf73a357d021` | 94,343 | `output/final_gy_i1_production_cesd_20261120/estimates/tests.csv` |
| `13c00ab9247660d285f182f22905544f9b9fd760510099014ded35dc620e8e27` | 669 | `output/final_gy_i1_production_cesd_20261120/gate/asif_sample_flow.csv` |
| `011383435915fffd102f6afbd612bd8f96fda9f1848078685a51e830c711dd6c` | 1,056,316 | `output/final_gy_i1_production_cesd_20261120/report/results.html` |
| `72de6204d99d64ee0e48c8ba45a6b782ffcf8900fbb67ad255184911c96ed58f` | 10,398,395 | `output/final_gy_i1_continuous_20261126/report/index.html` |
| `ba303898b41c6c22b3c8147b527beef79d01983960e76e05ec8cace32adfa476` | 472,198 | `output/final_gy_i1_asif_intensity_comparison_20261126/index.html` |
| `df9ed3f7ef10f8d9fafe773d99a339e9e0f88c899daaf0bb643bdb644f04de9a` | 4,243,142 | `output/final_gy_i1_four_digit_coverage_20261124/report/index.html` |
| `3a9ed29555e9bccb19786ec32d010264534a10517b2811256d501779ae610613` | 64,769 | `output/exit_final_GY_20261119/results_summary.json` |
| `c3f143c8c9b224eb25b9db348131b906b3591f50f3b867e06f5f1466ad831297` | 15,487 | `output/exit_final_GY_20261119/results/results.html` |
| `2f3a76b70c0347d9224da6e9624302734112c2cee288a9fdbb80f282f65265e1` | 9,843 | `output/exit_final_GY_I1_hazards_20261119/report/static_coefficients.csv` |
| `bd5a33164693e54749113ade7c9f3c3d5cacd0ff763c3aebf8e51c810db17dd4` | 8,605 | `output/exit_final_GY_I1_hazards_20261119/report/pretrend_tests.csv` |
| `87ac9ad9deb12253b6e8a17cc39d08404f5620cf7f5ff68b60ed61d0eab5f1fe` | 197,972 | `output/exit_final_GY_I1_disappearance_20261121/report/results.html` |
| `b877f44b6edf47307da2bf5105f11ad836a8a2b5fa70b73d8156485b0d11ec2b` | 25,879 | `output/exit_KL_20261105/results.html` |
| `df0087a7cafb8457d5d69c3b0e32500c0187c01a18a9b48a128da5e58f7b0ae6` | 35,737 | `output/prefecture_work_reports/target_coding/estimates_coefficients.csv` |
| `4ae633c8e406b262f846705b2e39ad376dbb3ff03ce94f137f309d59524849f9` | 2,117 | `output/prefecture_work_reports/target_coding/estimates_pretrends.csv` |
| `e28363a356a98717e5579fdee47092452d81055f61957c96149503a2dd28ad2a` | 112,795 | `output/prefecture_land_industry/models/coefficients.csv` |
| `58a020bc098bd202890329ddc7a5c9dd181b7e62151dbda8da73280f4a4655c3` | 7,818 | `output/ventilation_first_stage_20261201/tables/city_first_stages.csv` |
| `227b34e711f82468454c3a7acebf8c3baab082dee1ac6dff71fe59a6c4b47335` | 8,387 | `output/ventilation_first_stage_20261201/tables/firm_first_stages.csv` |
| `d69d6dbaeac6440b38d7c8e37904fa87a9feb213e4efec31d106fa3d8000f6c9` | 839 | `output/fan_cje_2025_replication_20261126/joint/appendix_d1_verification.csv` |
| `f98aeec149fbed0636738db0992756dae962e1e4e07567a1dbba1a180a4833e4` | 111,747 | `output/liao_zhang_author_20261127/report.html` |
| `bd75054486a38cee3dbba5bb63982276b819cd97350ee83330f9a3a5f3efe248` | 779 | `output/shi_xu_2018_raw_sample_20261130/models/benchmark.csv` |
| `e4dc4c2a4e205843bb52e0e11e5338bba4ae852be2da86fd6ece0ca58e0d857a` | 442 | `D:\PhDPaper\chapter3\output\tables\tab_main_reduced_form.csv` |
| `30134d146495e9171fad300a95ea4364d0e646557304164ff9b76b60690218ad` | 2,104 | `D:\PhDPaper\chapter3\output\tables\tab_common_sample_responses.csv` |
| `43616fc630f94e68c8d0fc9c0edef29c1dc1fdd79a1634456182348f8faf3e6c` | 365 | `D:\PhDPaper\chapter3\output\tables\tab_wild_cluster_inference.csv` |
| `4f50254220142b594b910cc86c0e0e189e0fef321acb46e1db837c5708499aaf` | 1,940 | `D:\PhDPaper\chapter3\output\tables\tab_cod_competing_shock_sensitivity.csv` |
| `0a78f36cac928103d201e8b1ccd88e60ddff9345c279cd960a799f7c2ee926fe` | 6,274 | `D:\PhDPaper\chapter1\output\tables\tab_cod_ml_city_main.csv` |
| `185ab34fea059e2c158ca4312e0425b8ea4087523a17f8780f786c76e5b8204a` | 1,927 | `D:\PhDPaper\chapter1\output\tables\tab_cod_ml_firm_main.csv` |
| `99afd6fdbbeea7bd8c4fa35f85dab3c3bdf40a397229f5bf99340af20ea5baf4` | 21,194 | `Data/Target_11FYP.dta` (identical copy in `D:\PhDPaper\shared\data\`) |
