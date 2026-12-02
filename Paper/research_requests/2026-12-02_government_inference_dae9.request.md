# Request: inference and selection checks for the government results

Requested 2 December 2026 by the dissertation writing session ([task log](../../quality_reports/session_logs/2026-12-02_dissertation_structure_review_dae96772.md)). Gap R11 in the [gap register](../planning/04_research_gap_register.md). Wanted by 20 December if feasible. Otherwise chapter 4 keeps its December wording and the checks enter in January.

## Question and destination

Chapter 4 (减排目标分解与地方政府的执行响应) is a full empirical chapter in the adopted structure. Its main results are from the work-report target-coding release (`output/prefecture_work_reports/target_coding/`):

- Announced GDP growth: COD −0.407 percentage points per 10 points (SE 0.134, 95% CI −0.686 to −0.128, 189 cities), SO₂ −0.065 (SE 0.026); pre-period joint p = 0.115. Assignment predicts report availability (joint p = 0.041).
- Fiscal revenue targets: SO₂ −0.219 (−0.320 to −0.117, 110 cities), with COD fiscal leads rejecting (p = 0.019).

The December draft will describe these as suggestive. To use them more strongly, chapter 4 needs inference that suits the small number of provinces, and a check of selective report availability.

## Scope

- Wild-cluster bootstrap at province level (Webb weights) for the growth and fiscal coefficients, with the number of provinces reported.
- A selection check for report availability, for example inverse-probability weighting on observed availability predictors or bounds that treat missing reports adversely.
- A statement of which chapter 4 outcomes can be reported and in what terms: growth targets, fiscal targets, land pledges (`quality_reports/prefecture_land_commitments.html`), land allocation by industry (`output/prefecture_land_industry/`) and environmental effort and the tax base (`quality_reports/prefecture_government_tradeoff_current_20261120.md`, scientific gate recorded as FAIL).
- Optional: whether the NSMF roster composition from `D:\PhDPaper\chapter1` (share of observed COD in the top target bin rising from 45.21% in 2007 to 51.38% in 2010) can be handed off for a short descriptive section.

## Requested return

1. Bootstrap p-values and intervals for the growth and fiscal coefficients.
2. Selection-adjusted estimates or bounds for the growth coefficients.
3. A reporting status for each chapter 4 outcome, with its validation record.
