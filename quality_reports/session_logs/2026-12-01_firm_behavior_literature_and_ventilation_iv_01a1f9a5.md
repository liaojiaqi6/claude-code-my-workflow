# Session Log — 2026-12-01 — Firm behavior, pollution targets and the ventilation instrument

**Session period:** 20 November–1 December 2026, Asia/Shanghai  
**Status:** Literature searches, ventilation construction and first-stage diagnostics completed. The thesis chapter is at the research-dossier stage.  
**Repository at logging:** `D:\my-project`, branch `codex/gy-final-consolidation-20261118`, HEAD `ee36b92791cb4cd9aa2dccf8f81e18ca4b061114`.

## Objective

Build the literature base for a standalone PhD thesis chapter on environmental regulation and firm behavior, starting with firm adjustment and exit. Trace how China’s 11th Five-Year Plan (FYP) assigned SO₂ and chemical oxygen demand (COD) targets and selected industries for control. Assess instruments for the assigned city percentage cuts in the production and investment analyses. Construct pre-policy city ventilation from the supplied ECMWF file and test its first stage.

## Incremental work log and decisions

| Period | Work completed and decision |
|---|---|
| 20–21 Nov | Searched the user’s Zotero library before online sources. Prepared separate reviews of firm behavior and exit, then a chapter plan and research dossier. The organizing sequence runs from target assignment and local enforcement to firm adjustment, entry, exit, and industrial composition. The dossier discusses 15 studies in detail and has 79 bibliography records. The exit review distinguishes seven definitions, including plant closure, disappearance from the industrial survey, and legal deregistration. |
| 23–25 Nov | Reviewed studies of the 11th FYP and compared pre-policy sector emissions intensity, total emissions and official lists. Traced He, Wang and Zhang’s QJE Table S2 to the 14 September 2010 disclosure consultation and, through Article 15(1), the ministry’s 24 June 2008 listed-company environmental-review catalogue (环办函〔2008〕373号). Contemporary FYP measures identify coal-fired power and smelting for SO₂ control, and pulp and paper, brewing and textile dyeing for wastewater control. The review preserves the administrative purpose of each list and the authors’ role in mapping activities to industry codes. |
| 26–30 Nov | Reviewed target IVs and provincial allocation rules. The November 26 live Zotero request failed, so that review used earlier library matches and online sources. Jiangsu and Fujian schedules corroborate entries for 13 and seven cities respectively. Zhejiang’s numerical COD rule applied to a limited basin pilot. Historical sulfur critical load emerged as a candidate for the prefectural SO₂ target. Thermal-power suitability includes river and stream distance and can affect firms through electricity supply. Water access can directly affect production costs, transport and investment. Neither proposed geographic instrument was estimated. |
| 1 Dec | Calculated ventilation for all 330 city codes. Following Hering and Poncet’s four-nearest-grid-cell procedure, multiplied monthly scalar 10 m wind speed by boundary-layer height at each cell, then averaged equally over the cells and months. Used the log of the 2000–2004 mean as the baseline and 2000–2005 for sensitivity. The supplied monthly series begins in 2000. It measures the product of monthly means and cannot recover within-month wind–height covariance. |
| 1 Dec | Tested relevance for the recorded city SO₂ percentage and its two post-policy industry-exposure interactions on the production and investment samples. At the user’s request, the IV assessment concerns these two outcomes. Exit remains a literature topic. The subsequent Git inspection was read-only. |

## Files affected and attribution

The conversation’s edit records identify the following deliverables. Each research step also produced a dated plan in the [plans directory](../plans/).

| Work | Conversation-owned files |
|---|---|
| Chapter and firm outcomes | [Firm behavior](../lit_review_firm_behavior_environmental_regulation.md), [firm exit](../lit_review_environmental_regulation_firm_exit.md), [chapter plan](../plans/2026-11-21_thesis_literature_chapter_plan.md), [chapter dossier](../lit_review_thesis_environmental_regulation.md), [chapter bibliography](../thesis_environmental_regulation_literature.bib) |
| Target and industry evidence | [11th FYP target literature](../lit_review_11th_fyp_pollution_targets.md) and [bibliography](../11th_fyp_pollution_targets_literature.bib), [industry definitions](../lit_review_so2_cod_polluting_industries.md) and [bibliography](../so2_cod_polluting_industries_literature.bib), [official classifications](../lit_review_official_so2_cod_industries.md) and [source bibliography](../official_so2_cod_industries_sources.bib), [QJE source trace](../he_qje_industry_policy_sources.md), [period-specific targeting evidence](../11th_fyp_industry_targeting_policy_evidence.md) |
| Allocation and IV assessment | [Published instruments](../lit_review_11th_fyp_target_instruments.md), [provincial rules and target audit](../lit_review_11th_fyp_provincial_target_allocation.md), [thermal suitability and water distance](../thermal_suitability_water_distance_iv.md) |
| Weather construction and first stages | [Ventilation code](../../scripts/R/era5_city_ventilation.R) and [first-stage code](../../scripts/R/ventilation_first_stage.R). The [weather release](../../output/era5_ventilation_20261201/README.md) contains the geography crosswalk, grid matches, monthly and annual panels, pre-policy Stata/CSV data and input hashes. The [first-stage release](../../output/ventilation_first_stage_20261201/index.html) contains the report, its Quarto source, city and firm diagnostics, leave-one-out estimates and input hashes. Both output directories are Git-ignored. |

Two additions to [project memory](../../MEMORY.md) are attributable to this conversation: `[LEARN:thesis-literature]` records the requested depth and chapter-first structure, and `[LEARN:target-iv-outcomes]` records the production and investment scope. The user supplied the ERA5 NetCDF. The city target register and the November 26 firm estimation samples were existing inputs.

The central `Bibliography_base.bib` already had edits, and their authorship remains unverified. The other pending memory entries, `[LEARN:Stage3-POST-scope]` and `[LEARN:research-framing]`, fall outside the two verified edits. Existing settings and Stata master changes, 14 tracked deletions, land research, ASIF–CARD work and separate replication files are outside this log’s attribution. No exit model was rerun. The only file created for this retrospective request is this log.

## Verification results

| Check | Result |
|---|---|
| Weather reproduction | An independent calculation reproduced all 1,320 city–grid matches, 47,520 city-months, 3,960 city-years and both pre-policy series. Maximum absolute ventilation difference was below 10⁻⁹ m²/s. All 305 cities with both targets have ventilation. |
| City SO₂ first stage | Across 305 cities with province fixed effects, a 10% increase in ventilation predicted a **1.56 percentage-point larger** recorded cut. The province-clustered F was **5.15**, p = 0.031, partial R² = 0.0161. The sign ran opposite to the poor-dispersion hypothesis. Trimming both target distributions to their 10th–90th percentiles left 211 cities and reduced F to **1.44**. [City estimates](../../output/ventilation_first_stage_20261201/tables/city_first_stages.csv) |
| Firm first stages | With city-by-year, industry-by-year and city-by-industry fixed effects, the city-clustered Sanderson–Windmeijer conditional F statistics for the SO₂-target terms interacted with SO₂ and COD industry exposures were **4.39 and 3.44** for output (989,664 firm-years), and **4.33 and 3.51** for investment (650,496 firm-years). An independent base-R calculation reproduced the reported diagnostics. [Firm estimates](../../output/ventilation_first_stage_20261201/tables/firm_first_stages.csv) |
| Repository at log creation | At the initial check for this logging request, the worktree had 4 modified tracked files, 14 unstaged deletions and 1,085 untracked files, with an empty staging area. The earlier read-only inventory recorded 1,084 untracked files. During this write, a separate untracked session log appeared, `2026-12-01_11fyp_firm_outcomes_replication_handoff_01a1c470.md`. It belongs to a different conversation. Excluding those two new logs, the before/after Git status and content hashes of the tracked and nonignored untracked files matched. HEAD, the index and the tracked diff also matched. |

**Interpretation.** Ventilation has a weak first stage in the intended specification. Retain it as a sensitivity result. The firm tests treat both COD-target interactions as exogenous. Allowing both targets to be endogenous leaves four endogenous interactions and only two excluded instruments. No second-stage production or investment effects were estimated here.

## Open issues and next steps

1. Reconcile recorded targets with the original province–city responsibility agreements and annexes, starting with Shenzhen’s conflicting figures and Zhuhai’s apparent use of realized reductions. Record the baseline, sign and denominator for each correction.
2. Recover a pre-policy sulfur critical-load map and check its overlap with earlier Two Control Zones regulation. Look for a documented COD allocation rule with verifiable pre-policy inputs. For either candidate, examine direct effects on firms and rerun conditional first stages on each outcome’s sample before estimating causal effects.
3. Expand the dossier into the thesis chapter once the mapping to the thesis’s three formal parts is confirmed. In the investment discussion, describe the outcome as the deflated change in fixed assets at original cost, which includes disposals, and identify 2006–2007 as the two observed post-policy years.
