# Dissertation structure review, December 2

The owner asked for a review of the existing research for a firm-centred Chinese economics dissertation, with government responses and household migration as complementary analyses. The review was read-only for research files. The task started on `main` at `f8fe559`. No empirical code was changed, no analysis was rerun, no title was chosen and no chapter was drafted. These limits stay in force until the owner approves a structure.

## Sources read

- Workflow rules: the [root instructions](../../AGENTS.md), the [writing instructions](../../Paper/AGENTS.md), the [request guide](../../Paper/research_requests/README.md), the [logging convention](../../docs/session-logging.md), the [research dependency guide](../../docs/research_dependencies/README.md) and the [dependency closure report](../research_dependency_closure_20261202.md).
- Research records: project memory, the session logs of 1 December (firm outcomes and replications, prefecture land and work reports, literature and ventilation IV) and the plans and reviews for the November 19–26 final-GY releases.
- Result files: coefficient, test and sample tables of the production, exit, hazard, disappearance, continuous-exposure, coverage, work-report, land and ventilation releases. The [evidence inventory](../../Paper/planning/03_evidence_inventory.md) lists them with SHA-256 hashes.
- `D:\PhDPaper` at `ca65e01`: README, rules, the October research audit and the Chapter 1 and Chapter 3 documentation and tables. The Chapter 3 migration study and the Chapter 1 monitoring study exist only there.

## Files created

All are new and untracked under `Paper/planning/`:

1. [Research question and narrative](../../Paper/planning/01_research_question_and_narrative.md)
2. [Chapter structures](../../Paper/planning/02_chapter_structures.md), with Option A (margins of firm adjustment) recommended
3. [Evidence inventory](../../Paper/planning/03_evidence_inventory.md)
4. [Research-gap register](../../Paper/planning/04_research_gap_register.md), with essential gaps R1–R13 and optional extensions X1–X12
5. [Completion plan](../../Paper/planning/05_completion_plan.md)

## Findings to carry forward

- The most robust result is the city industrial SO₂ gradient in `D:\PhDPaper` Chapter 3. The firm effects are small, and only output and sales pass their pre-trend tests. CESD emissions fail 8 of 10 lead tests. Registry exit passes its lead tests, but survey disappearance does not.
- No reallocation analysis exists. Target corrections, policy onset and scaling differ across the two repositories.
- One number came from an explorer and was replaced: the main-analysis complementary log-log so2_B coefficient is 0.0534968 (p = 0.0421) in `static_coefficients.csv`. The KL historical production values (inventory C8) were not rechecked.

## Decisions of 2 December

- The dissertation is written in Chinese.
- The pre-defense at the end of December requires a nearly complete draft. The completion plan was rewritten around a four-week schedule with fallback chapter versions built from existing verified releases.
- The firm chapters use the current final-GY production sample: employment of at least 30, at least four observed years.
- Structure: Option B, with data and identification folded into each empirical chapter. Eight chapters, with government responses in chapter 4, production, investment and compliance in chapter 5, exit and reallocation in chapter 6 and migration in chapter 7. The section outline was added to the structure document, and the register and plan were renumbered.
- The draft uses the firm-release treatment convention: stored targets, onset in 2006, per 10 percentage points, city-clustered errors. Departures are stated where they occur.

- The section outline was approved. Categorical I1 is the primary exposure; continuous intensity and I3 are robustness checks.

## Drafting started

- Research requests opened in `Paper/research_requests/`: [SO₂ sector accounting](../../Paper/research_requests/2026-12-02_so2_sector_accounting_dae9.request.md) (R6), [CESD file reconciliation](../../Paper/research_requests/2026-12-02_cesd_file_reconciliation_dae9.request.md) (R4), [migration handoff](../../Paper/research_requests/2026-12-02_migration_handoff_dae9.request.md) (R12), [government inference](../../Paper/research_requests/2026-12-02_government_inference_dae9.request.md) (R11), [exit heterogeneity](../../Paper/research_requests/2026-12-02_exit_heterogeneity_dae9.request.md) (R8) and the [reallocation design memo](../../Paper/research_requests/2026-12-02_reallocation_design_dae9.request.md) (R5). No handoff exists yet.
- LaTeX scaffold: `Paper/main.tex` (ctexbook, XeLaTeX), provisional layout in `Paper/format/thesis_format.tex` pending the Renmin template, GB/T 7714 author-year citations, notation table in `Paper/frontmatter/notation.tex`, chapter files with the approved headings, and `Paper/scripts/build.ps1`. Build output goes to the ignored `Paper/build/`. The I1 group lists in the notation table come from `scripts/R/final_gy_i1_production_prepare.R`, lines 94–100.
- 第2章 文献综述 first draft in `Paper/chapters/ch02_literature.tex`. Claims follow the 21 November literature dossier. Section 2.6 adds four migration studies that the dossier does not cover (Tiebout 1956; Banzhaf and Walsh 2008; Freeman et al. 2019; Chen, Oliva and Zhang 2022). Their summaries are limited to each study's question and need a source check before submission.
- `Paper/references/dissertation.bib` holds the 78 cited entries. `Paper/scripts/check_bib_crossref.ps1` compared the 70 DOI entries with Crossref (`Paper/references/crossref_check.csv`). All entries Crossref covers match on title, year, volume and first page, apart from markup differences. The three DOIs registered outside Crossref (two Chinese journals and a Bank of Canada paper) and the eight entries without a DOI still need a manual check. Chinese author names for 韩超等 (2021) and 王欢欢等 (2023) were confirmed on the journal pages; 王贤彬、许婷君 (2022) was taken from the project bibliography.
- The full build compiles with no undefined citations, references or BibTeX warnings (45 pages).

## 第3章 first draft

- At the author's request, the former sections on target allocation and target measurement were merged into 3.1 “十一五”总量减排目标的形成、分解与测度. The chapter now has six sections, and the outline in `Paper/planning/02_chapter_structures.md` and the "section 3.2" references in the register and completion plan point to 3.1.
- Sources: the 27 November provincial allocation review, the target provenance and audit notes and `tab_terp_target_summary.csv` in `D:\PhDPaper\chapter3`, the 25 November official-industries review and the industry-targeting evidence note. Two documents were read on the government sites: the 2007 assessment rules (国发〔2007〕36号), whose article 9 makes results a basis for evaluating provincial leaders under 问责制 and 一票否决制 and whose failing provinces lose environmental approval of new polluting projects, and the small-power order (国发〔2007〕2号). The SEPA planning guide (环发〔2007〕90号 annex) was read to confirm that city five-year targets follow the provincial responsibility agreements.
- An earlier sentence attributing allocation criteria to the State Council approval was removed because no source supports it; the criteria are attributed to the Inner Mongolia and Heilongjiang notices and the SEPA allocation guidance.
- 3.4 sets out a static model with an unobserved enforcement price λ, abatement, output and an exit cutoff, and a government loss over the emission shortfall, growth shortfall and announced growth target. 3.5 states six hypotheses mapped to chapters 4 to 7. The model symbols were added to the notation table.
- Nine entries were added to `dissertation.bib` (87 entries) with Chinese authors and pinyin sort keys. Provincial documents are cited by document number in the text without bib entries.
- `\label{sec:prod-exposure}` was added to the chapter 5 exposure subsection for the cross-reference. The build compiles cleanly at 56 pages.

## Open decisions

- The exact pre-defense date, the Renmin template, the citation style and the blind-review deadline.

Nothing was committed.
