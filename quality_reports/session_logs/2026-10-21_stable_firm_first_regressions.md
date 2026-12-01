# First regressions: observed non-switching firms

Date: 2026-10-21.

## User decisions implemented

- Wider county/prefecture splits and mergers: **deferred**, not declared solved.
- Target provenance: **accepted as researcher-confirmed** official websites and
  information-disclosure requests; not independently authenticated in this pass.
- Initial assignment rule: **exclude whole firm histories** with an observed
  two-digit-industry or harmonized-city change during 2001–2009. Freeze pre-policy
  industry/location in a later analysis, not in this initial sample.

## Scope fixed before seeing results

`scripts/R/19_stable_firm_benchmarks.R` estimates 30 models: five outcomes x two
industry definitions (I1 intensity top quartile, I3 emissions top quartile) x
three specifications (SO2 alone, COD alone, both broad interactions).
No target trimming, winsorizing, flooring, bin search or province trends.
Targets are scaled by 10 solely for presentation. Three pairwise fixed effects:
city-year, industry-year, city-industry. Standard errors cluster by city, with
explicit fixest finite-sample adjustments and t inference. No firm FE in this pass.

The broad treatment groups include both-high industries. SO2-high compares S+B
against C+N; COD-high compares C+B against S+N. The two-term joint benchmark is not
the unrestricted six-term joint model and does not isolate N as the reference.
These are city-target adaptations, not faithful paper replications. No event-study
or pretrend assessment has been conducted in this initial pass.

## Sample accounting

Changes are detected on the complete available corrected analysis panel BEFORE
target or outcome filters, with no modifications to that input file.

| Observed status | Firms | Firm-years |
|---|---:|---:|
| No industry/city switch | 120,758 | 842,936 |
| Industry change only | 27,451 | 206,515 |
| City change only | 178 | 1,330 |
| Both changes | 38 | 287 |
| Total | 148,425 | 1,051,068 |

Thus 27,667 firms and 208,132 firm-years are excluded for switching. Complete
target pairs leave **120,218 firms, 839,292 rows, 305 cities, 30 industries**.
The target-pair restriction removes 3,644 rows from the non-switching sample.

Four outcomes (employment, output, sales, operating profit) use all 839,292 rows.
Value added excludes 177,948 nonfinite outcomes and one FE singleton, leaving
**661,343 rows and 120,217 firms**, still in 305 cities. Exact source-row membership
is checked equal across all six models within EACH outcome; cross-outcome equality
is neither imposed nor claimed.
All 177,948 missing value-added observations are in 2008 (95,240) and 2009 (82,708).
Value-added regressions therefore cover **2001–2007**, with post-policy years
2006–2007; they do not estimate the same post-policy horizon as the other outcomes.

## Initial findings (not a clean-effects claim)

Including the other broad-exposure interaction changes point estimates little
under either I1 or I3. This benchmark does not demonstrate a large single-target
coefficient distortion; it also cannot establish that comparison groups are clean.

COD-by-Post-by-COD-high is negative for log sales and real operating profit in
both definitions. In the joint benchmark, log-sales coefficients are -0.01304
(I1, SE 0.00641) and -0.01471 (I3, SE 0.00599) per 10 stored target units.
Operating-profit coefficients are -328.57 (I1, SE 126.62) and -349.80 (I3,
SE 128.78) in the dataset's real monetary units. Do not silently interpret the
target scale as percentage points without documenting the stored unit convention.
Employment and value-added estimates are imprecise. Report all outcomes, not only
the statistically significant ones. Full estimates and 95% intervals are saved.

## Selection and measurement caveats

- Full-period non-switcher selection can exclude regulation-induced moves or
  industry changes. It is an initial conditional sample, not total policy effects.
- Location means harmonized prefecture, not physical address or within-city moves.
  Moves outside the available matched manufacturing panel cannot be detected here.
- `scripts/Stata/clean_ASIF.do` already requires first observation <= 2004, last
  observation >= 2007, at least four observations and no within-span gaps. These
  upstream restrictions were not added or removed. The initial data are already
  survivor-selected; later frozen assignment alone does not undo that selection.
- The inherited outcomes were cleaned/winsorized upstream. "No trimming or
  winsorizing" in this pass refers to city targets and no additional transformations.
- Six eligible firms appear only before 2006 after the inherited merges/filters;
  all other eligible firms have observed pre/post rows. No new pre/post-presence
  restriction was introduced. See `retained_firm_periods.csv`.

## Deliverables and verification

`output/stable_firm_benchmarks/` contains the separate compact stayer sample,
firm-level switch flags, exact estimated-sample row IDs with source hash, 30 fitted
model objects, coefficient/sample audits, 10 HTML and 10 TeX regression tables,
an overview HTML report, and the PNG/PDF/RDS coefficient-comparison figure.
Raw inputs and earlier regression outputs remain unchanged.

The final full run completed successfully: all 30 saved models, 40 coefficient
rows, 20 single-versus-joint comparisons, 10 HTML tables and 10 TeX tables were
verified. Earlier reruns corrected the within-R2 table key (`r2.within` for the
installed modelsummary), clarified inherited selection and operating-profit
labels, and added actual estimation years plus the outcome-year coverage audit.
These reporting changes did not alter the specification. Every outcome's actual
source-row membership is identical across all six models. The largest absolute
single-to-joint coefficient change is 0.1061 of its single-target standard error.

Input hashes remain unchanged: analysis_sample.rds
`bd3fb2abb326604ba447b526108688d0`; pollution.dta
`e8a4e19ddc6083e5fe697e163ee689d6`. The final coefficient-comparison PNG was
visually inspected and the value-added table's 2001-2007 year note and within-R2
row checked. `git diff --check` passed (unrelated existing line-ending warnings).
TeX exports are table fragments using modelsummary's tabularray/siunitx
dependencies, not a compiled paper. Script 17's future-report wording was updated
but that older diagnostics report was not regenerated in this pass.

Independent R review: `quality_reports/19_stable_firm_benchmarks_r_review.md`.
Completed with **96/100**, a manual code/output-review score, not a causal-design
endorsement. No Critical, High or Medium findings remain. The reviewer independently
checked all 30 saved models, exact samples, clustered covariance/inference and all
20 formatted tables. Two Low suggestions are left explicit: display tiny within-R2
values in scientific notation (full-precision CSVs already preserve them), and
reduce per-outcome progress messages. Neither affects estimates or requires a rerun.
