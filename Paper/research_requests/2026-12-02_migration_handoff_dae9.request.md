# Request: handoff of the migration study for chapter 7

Requested 2 December 2026 by the dissertation writing session ([task log](../../quality_reports/session_logs/2026-12-02_dissertation_structure_review_dae96772.md)). Gap R12 in the [gap register](../planning/04_research_gap_register.md). Needed by 13 December; chapter 7 is drafted in the week of 21 December.

## Question and destination

Chapter 7 (约束性减排目标的空间后果：人口迁移) will report the Chapter 3 study in `D:\PhDPaper`. The writing session has located its results (evidence inventory rows D5 and H1–H5), but they are not covered by a handoff to this workspace and follow that repository's own rules.

Existing results to confirm:

- SO₂: −0.0924 percentage points of five-year in-migration per 10 points (SE 0.0602, p = 0.126; province wild bootstrap p = 0.283 and 0.288), `D:\PhDPaper\chapter3\output\tables\tab_main_reduced_form.csv`, column `so2_adjusted`, and `tab_wild_cluster_inference.csv`.
- COD: −0.4224 (SE 0.2481, p = 0.090), −0.1056 without Guangdong, −0.1787 with competing-shock controls; `tab_cod_competing_shock_sensitivity.csv`.
- Channels in the 242-prefecture common sample, including the city SO₂ result; `tab_common_sample_responses.csv`.
- Measure validation: correlation 0.9673 with official 2010 tables; `docs/destination_immigration_validation_audit.md`.

## Scope

- Confirm that these outputs are the locked versions and record their commit, scripts and validation records.
- Target convention: Chapter 3 corrects Zhangzhou and Ningde COD (2.0 and 4.1 against stored 2.1818 and 4.4). The dissertation uses stored values elsewhere and will describe this as a departure. Report whether the main SO₂ and COD estimates change when stored values are used.
- Express the null results as bounds: the largest effect consistent with the 95% interval, in percentage points and relative to the sample mean of the outcome.
- Confirm that the aggregate census tables may be reported in the dissertation.

## Requested return

1. A handoff in the format of the [request guide](README.md), covering the results above.
2. The stored-value comparison for the two main coefficients.
3. The bounds.
