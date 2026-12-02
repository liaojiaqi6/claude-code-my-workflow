# Request: sector accounting of the city SO₂ reduction

Requested 2 December 2026 by the dissertation writing session ([task log](../../quality_reports/session_logs/2026-12-02_dissertation_structure_review_dae96772.md)). Gap R6 in the [gap register](../planning/04_research_gap_register.md). Needed for the pre-defense draft, ideally by 18 December.

## Question and destination

The city industrial SO₂ result is the most robust in the project. In the 242-prefecture common sample, emissions fell by 0.0616 log points per 10 points of SO₂ target (province-clustered SE 0.0195, Webb wild p = 0.0054; `D:\PhDPaper\chapter3\output\tables\tab_common_sample_responses.csv`, row SO2/`ln_so2_emitted`). The firm results in the final-GY production release are small and cover manufacturing. The dissertation needs to say how much of the city decline the firm chapters can account for, and how much came from power plants or other sources. The answer frames the 绪论 (section 1.1), the benchmark in section 5.7 and the conclusion (section 8.1).

## Scope

- Period: 2005 against 2010, and annual 2003–2010 if available.
- Aggregate: city industrial SO₂ emitted from the city statistical yearbooks, as built by `D:\PhDPaper\chapter3\code\python\16_extract_city_yearbook_environment.py`.
- Components, as far as the data allow: CESD-reported SO₂ from thermal power (division 44, in particular 4411), CESD-reported SO₂ from manufacturing (divisions 13–43) and the remainder not covered by CESD. The 2006 break in CESD thermal-power coverage (records for 4411 fall from 1,221 in 2005 to 87 in 2006; `output/final_gy_i1_four_digit_coverage_20261124/report/index.html`) must be handled explicitly. A fixed-reporter or 2005-coverage version may be needed.
- Treatment convention: the firm-release convention adopted for the dissertation (stored target values, onset in 2006, per 10 percentage points). Any regression should use prefecture observations, with standard errors clustered as in the Chapter 3 city SO₂ result (province clusters with a wild bootstrap) and prefecture-clustered errors reported alongside.
- Descriptive accounting is the priority. A regression of each component's change on the SO₂ target, in the Chapter 3 specification, is welcome if coverage supports it.

## Requested return

1. A table of national (and, if possible, sample-city) SO₂ in 2005 and 2010 by component, with the change and its share of the total change.
2. If estimable, the target gradient for each component with 95% intervals and the number of cities, plus a statement on whether the components add up to the aggregate gradient.
3. Coverage diagnostics: CESD records and reported SO₂ by component and year, and the definition used to handle the 2006 break.
4. A statement of what can and cannot be concluded about where the reductions came from.
