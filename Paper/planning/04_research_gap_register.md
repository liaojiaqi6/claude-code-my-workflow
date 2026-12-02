# Research-gap register

Proposal for author and advisor review, 2 December 2026. Essential gaps (R) must be closed, or explicitly narrowed with advisor approval, before the affected chapter can be drafted as planned. Optional extensions (X) would strengthen the dissertation but are not needed for the approved firm-centred structure. Evidence identifiers refer to the [evidence inventory](03_evidence_inventory.md).

In the owner column, A is the author with the advisor (decisions), R is a research session (data, estimation, validation) and W is the writing session (text, tables built from verified values, references). Research work is requested through `Paper/research_requests/` and is not done by the writer. Effort is a rough size: S is days, M is one to two weeks, L is several weeks.

## Summary

| ID | Gap | Chapters | Owner | Effort | Priority |
|---|---|---|---|---|---|
| R1 | Choose the firm estimand and main production sample (sample decided; exposure definition open) | 5, 6 | A, then R | S | 1 |
| R2 | Pre-trend failures for employment, profit, value added, capital and investment | 5 | R, with A | M | 2 |
| R3 | Pre-trend failures and reporting changes in CESD outcomes | 5 | R, with A | M–L | 2 |
| R4 | COD reporting audit on the project's CESD panel and reconciliation of the two CESD files | 5 | R | S | 2 |
| R5 | Decomposition of market-level reallocation | 6 | R | L | 2 |
| R6 | Sources of the city SO₂ reduction | 1, 5, 6, 8 | R | S–M | 1 |
| R7 | One treatment convention across chapters (draft convention decided; check open) | 3, all | A, then R | S | 1 |
| R8 | Interpretation of the opposite-signed exit results | 6 | R | M | 1 |
| R9 | Heterogeneity analyses for the firm chapters | 5, 6 | R | M | 3 |
| R10 | Theory section, hypotheses and the mechanism tests that go with them | 3–7 | W and A, then R | M | 1 |
| R11 | Verification of the government evidence | 4 | R | S–M | 2 |
| R12 | Handoff of the migration results and alignment with firm conventions | 7 | R | S | 2 |
| R13 | Institutional requirements: language, template, citation style, pre-defense | All | A | S | 1 |

## Essential gaps

### R1. Firm estimand and main production sample

The current final-GY production release (inventory B6, C1–C5) requires employment of at least 30, at least four observed years and the complete assigned span. Project memory records that the user had earlier removed a survival requirement and lowered the employment threshold to 8 on the KL base (1,028,741 rows). That version was not rebuilt on final-GY. A four-year presence requirement conditions on survival, which matters because chapter 6 studies exit. The categorical I1 six-term model and the continuous-intensity model give different pre-trend verdicts for output (C6, C7). I1 and I3 serve different purposes and need defined roles.

Decide: the identity base (final-GY), the employment threshold, the panel-length rule, the exposure definition used for headline tables (categorical I1, continuous intensity, or both with one primary), and the role of I3. Research then names the release that implements the choice, or rebuilds it.

Decided on 2 December: the firm chapters use the current final-GY production sample (employment of at least 30, at least four observed years, complete assigned span). Its survival condition is stated as a limitation and discussed alongside chapter 6. Still open: the primary exposure definition and the role of I3.

Deliverable: one handoff naming the main release, sample flow and model families for chapters 5 and 6.

### R2. Pre-trends in the production and investment outcomes

Output and sales pass the joint lead tests, but employment, profit, value added, fixed capital and investment do not (C3–C5). Investment is part of the approved direction, so chapter 5 needs a defensible treatment of this margin. Research options include sensitivity bounds that allow limited departures from parallel trends, outcome-specific pre-period balancing, and a narrower investment measure such as the raw investment-rate change, which passes its lead test. Selecting a model because it passes a pre-trend test is not acceptable (project memory, `pretrend-comparison`). If no defensible design emerges, chapter 5 reports these outcomes as descriptive and confines causal language to output and sales.

Deliverable: a handoff stating which outcomes support causal language, with the diagnostics behind each judgment.

### R3. Emissions and compliance in CESD

Eight of 10 CESD outcomes fail joint lead tests after Holm adjustment (D3), and continuous exposure does not change this (D4). The thermal-power series breaks in 2006 (B4). The compliance section of chapter 5 needs either a credible compliance estimate or a clear account of why the data cannot provide one. Candidate checks: a balanced or consistently reporting cohort, exclusion of division 44, PPML on levels, and outcome-specific diagnosis of which paths and years drive the rejection. In the PhDPaper audit, a stable 2006–10 reporter cohort moved the city COD estimate from −0.0447 to −0.0147 (SE 0.0176), so cohort definition can change the answer.

Deliverable: a handoff with the preferred compliance outcomes and samples, or a research memo concluding that the compliance section should be framed as measured compliance and its limits.

### R4. COD reporting coverage on the project's CESD panel

The COD reporting audit (B5) used `D:\PhDPaper\shared\data\cesd_clean.dta`. The firm studies use the CESD stayer panel built in this repository. Whether these are the same records, and whether the jump in missing COD from 0.75% to 27.16% applies to the stayer panel, is not documented.

Deliverable: a short reconciliation of the two CESD files and the missing-COD profile of the stayer panel.

### R5. Market-level reallocation

The approved direction includes market-level resource allocation, but no analysis of it exists (F1). The only related evidence is null: land allocation by industry (F2) and business registrations (F3). The question for chapter 6 is whether target stringency shifted output and emissions between continuing firms and through entry and exit within city-industry cells. A dynamic decomposition of the Melitz–Polanec type, applied to output shares and, where coverage allows, emissions, would answer it. The TFP inputs in `Data/` could support selection by productivity. Survey entry is affected by the ASIF size threshold, and emissions coverage is affected by R3 and R4, so research must define entry and the emissions universe before estimation.

If this cannot be completed, chapter 6 becomes 企业退出与市场选择, and the reallocation question moves to the limitations. The structure document records this fallback.

Deliverable: a design memo, then a handoff with decomposition components and their relation to target stringency.

### R6. Sources of the city SO₂ reduction

The robust city result (D5) uses city-yearbook industrial SO₂, which includes power plants. The firm results cover manufacturing in ASIF and the CESD stayer panel, where thermal-power coverage breaks. The narrative's central puzzle is how a robust aggregate decline coexists with small average firm effects. A descriptive accounting of the 2005–2010 change in SO₂ by sector (power versus manufacturing, and the largest emitters within each) would show how much of the gradient the firm chapters can explain. This is also needed for the 绪论 and the conclusion.

Deliverable: a handoff with a sector accounting of the city SO₂ change and its relation to the SO₂ target, using sources whose coverage is documented.

### R7. One treatment convention across chapters

The chapters currently differ in several respects:

- Target values: the PhDPaper migration study corrects Zhangzhou and Ningde COD (2.0 and 4.1 against stored 2.1818 and 4.4); the firm studies use stored values. Shenzhen and Zhuhai figures are disputed, and 25 roster values are missing without explanation (A2).
- Policy onset: 2006 in firm studies, 2007 in the PhDPaper Chapter 1 monitoring study, and 2006 omitted in the work-report study (A4).
- Scaling: per 10 percentage points in most work, per unit target fraction in parts of PhDPaper Chapter 1.
- Inference: all models use firm or prefecture observations, but clustering differs. Firm models cluster by city, the government models by province, and the migration models by prefecture with a province-level wild bootstrap as a check. Holm families are defined per release.

A Chinese dissertation is expected to define treatment once. Decide the convention, then research reports whether the headline estimates change when the corrections are applied.

Decided on 2 December: the draft uses the firm-release convention (stored targets, onset in 2006, per 10 percentage points, city-clustered errors). The migration study's corrections and the 2007 monitoring onset are reported as stated departures.

Deliverable: a convention note in section 3.1 (writer) and a research check of the headline estimates under the corrected targets.

### R8. Opposite-signed exit results

Under tighter SO₂ targets, the exit hazard of both-high firms rises (hazard ratio 1.055, p = 0.042). Under tighter COD targets, it falls (0.874, p = 0.051) (E2). Continuous exposure shows no effect (E4). Chapter 6 needs a tested interpretation. Possibilities include different enforcement instruments for the two pollutants (closures of small capacity for SO₂, treatment plants for COD), protection of firms by local governments, and selection on size or productivity. The 209,089 transitions lost to separation in the hazard models should be described, and the decision on the primary endpoint (five-year combined 注销 or 吊销) recorded.

Deliverable: a handoff with heterogeneity by firm size, productivity and ownership for the five-year registry-exit endpoint, and a statement on the primary estimator.

### R9. Heterogeneity in the firm chapters

The standard chapter template includes 异质性分析. No heterogeneity results exist on the final-GY base. Ownership (state, private, foreign), size, age, and baseline emission intensity are the dimensions the literature uses. They should be specified before estimation and limited in number, with the Holm families stated.

Deliverable: a pre-specified heterogeneity plan from the author, then a handoff.

### R10. Theory, hypotheses and mechanism tests

There is no written theory section. Chapter 3 needs a model in which a firm chooses output, abatement and continuation under an expected penalty set by a local government that also values growth, with industries differing in their emission technology for each pollutant. The model should produce the hypotheses tested in chapters 4–7: scale effects concentrated in own-pollutant industries, abatement where abatement is cheap, exit of low-productivity exposed firms, reallocation toward cleaner firms, weaker enforcement where growth pressure is high, and an ambiguous migration response. Each empirical chapter's 机制分析 section must map to one of these. The current mechanism evidence is thin, so the mapping will show which tests research still needs.

Deliverable: a theory draft after the structure is approved (writer and author), followed by a list of mechanism tests sent to research.

### R11. Government evidence for chapter 4

The growth-target estimates (G1, G2) rely on province-clustered errors with few provinces and on a corpus whose availability is predicted by the targets (joint p = 0.041). The trade-off outcomes failed their gates (G4). Chapter 4 is now a full empirical chapter, so this gap rose in priority. Before chapter 4 uses G1 and G2 as more than suggestive evidence, research should add small-cluster inference and a check of selective report availability, and state which government outcomes can be reported.

Deliverable: a handoff covering G1–G3 with the added inference and selection checks.

### R12. Migration results in this workspace

The migration evidence lives in `D:\PhDPaper` under different rules and has not been handed off. Its target values include the Zhangzhou and Ningde corrections (see R7). The null results would be more informative if expressed as bounds, for example the largest effect consistent with the confidence interval, in units comparable to the firm results.

Deliverable: a handoff confirming the locked PhDPaper Chapter 3 results for dissertation use, their target convention and bounds on the effect.

### R13. Institutional requirements

Decided on 2 December: the dissertation is written in Chinese, and the pre-defense at the end of December requires a nearly complete draft. Still needed from the author: the exact pre-defense date, the current Renmin University 研究生院 and School of Economics templates and format rules, the required citation style, the blind-review (盲审) submission date, and the advisor's view on chapter count and on the use of material already submitted or published as papers.

## Optional extensions

| ID | Extension | Why optional | Evidence or source |
|---|---|---|---|
| X1 | An instrument for the targets, such as sulfur critical load or the formula COD allocation | Ventilation is weak (C10) and the formula COD instrument has F ≈ 1.44; the firm designs do not depend on an IV | Ventilation log; `D:\PhDPaper\chapter3\docs\formula_cod_iv_first_stage.md` |
| X2 | Enforcement discontinuity using Jiangsu's 2010 midyear scores and warning letters | Data not yet obtained; the jump in warnings at the threshold is unverified | Land and work-report log, open issue 4 |
| X3 | NSMF threshold RD-DID | First stages are weak or unstable; it can stay in an appendix or be dropped | G5; PhDPaper Chapter 1 |
| X4 | The 15 outstanding 2003 work reports | Would lengthen the pre-period for G1 and G2 | `output/prefecture_work_reports/priority_2003/open_requests.csv` |
| X5 | Export responses | Shi and Xu were not reproduced (F4); exports are not central to the approved direction | Replication log |
| X6 | Within-province and interprovincial migration components, origin–destination designs | Components exist but have not been estimated; pair designs lack support | `D:\PhDPaper\chapter3\README.md` |
| X7 | Innovation and productivity as outcomes | Productivity enters R5 as a selection variable; outcome use is an addition | TFP inputs in `Data/` |
| X8 | Leakage to affiliated firms | The former Chapter 2 plan has no data build | `D:\PhDPaper\idea-stage\IDEA_REPORT.md` |
| X9 | Land-price discount eligibility and project-level land data | Needed only to explain land patterns that are already null | Land and work-report log, open issue 3 |
| X10 | Ambient pollution outcomes | Would separate source reductions from exposure; not needed for firm chapters | Literature dossier, section 6 |
| X11 | Interaction of the two targets | The additive design does not test synergy; the Chapter 1 grid found no extra COD interaction (p = 0.655) | `D:\PhDPaper\chapter1\docs\joint_so2_cod_target_grid.md` |
| X12 | PPML versions of CESD models | 32 PPML fits already exist as supplementary checks; useful for an appendix | Production release, `estimates/coefficients.csv`, `estimator = PPML` |

## Questions that remain open regardless of further work

- Assignment of targets is not random. Province × year (or city × year) fixed effects and pre-trend tests reduce, but do not remove, the risk that targets track unobserved local trends.
- Registry exit dates record administrative action, not the end of production.
- The migration data have two waves and no usable pre-period for the exact outcome.
- Two years of post-policy investment data (2006–2007) limit what the investment results can show.

These belong in the limitations sections and the conclusion's 研究不足与展望.
