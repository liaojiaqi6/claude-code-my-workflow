# Industry-comparison ladder and six-term joint DDD

Date: 2026-10-21. Scope: user's requested stepwise industry comparisons and joint
model, preserving the earlier observed-stayer analysis design.

## Implemented design

The saved script-19 universe remains 120,218 firms, 839,292 firm-years, 305 cities
and 30 industries. I1 is 2005 intensity top quartile; I3 is 2005 total-emissions
top quartile. Targets remain signed/untrimmed and scaled by 10. Post begins 2006;
city-year, industry-year and city-industry FE; city-clustered standard errors and
the earlier explicit fixest small-sample settings. No firm FE or new trends.

Each arm has four comparison steps (S=SO2-only high, C=COD-only high, B=both-high,
N=neither-high):

- SO2: S+B versus C+N; S+B versus N; S versus N; S versus N plus COD x Post x S.
- COD: C+B versus S+N; C+B versus N; C versus N; C versus N plus SO2 x Post x C.

The last two columns use identical actual observations. Earlier steps change
the population and FE weights. The other-target term deliberately interacts with
the focal exclusive group; its conventional high-exposure flag would be zero.

Three further models on identical full-sample observations contain SO2 x Post x
each of S,C,B, COD x Post x each of S,C,B, and all six together. All full-sample
rows match script 19 exactly. The six slopes are relative to N, not absolute
policy effects; targets enter additively, not through a product/synergy term.

There are 90 new fitted models, 200 coefficient records, 50 predeclared joint
tests and 30 HTML/30 TeX tables. Prior broad single-target fitted models are
reused in the comparison tables. No earlier output is overwritten.

## Actual sample changes

For employment, output, sales and operating profit:

| Definition | Arm | After removing other-only controls | Exclusive pair | Pair cities |
|---|---|---:|---:|---:|
| I1 | SO2 | 742,441 | 651,934 | 305 |
| I1 | COD | 729,496 | 638,986 | 304 |
| I3 | SO2 | 763,862 | 573,482 | 305 |
| I3 | COD | 746,281 | 555,900 | 303 |

These are actual estimated rows after FE-singleton removal, not just pre-fit
filter counts. Restricted samples differ across I1/I3. Full models use 839,292
rows for these four outcomes and 661,343 for value added. Value added covers
2001-2007, with post-policy years 2006-2007; other outcomes cover 2001-2009.

## Findings and limits

The broad two-term model's restrictions (SO2_C=0, COD_S=0, SO2_B=SO2_S,
COD_B=COD_C) are jointly rejected for output and sales under both definitions:

| Outcome | I1 p-value | I3 p-value |
|---|---:|---:|
| Output | 0.0001073 | 0.004631 |
| Sales | 0.0001360 | 0.03674 |
| Employment | 0.6877 | 0.7095 |
| Operating profit | 0.3588 | 0.05093 |
| Value added | 0.3528 | 0.2257 |

All p-values are unadjusted across tests/outcomes. These are restrictions on the
conditional regression model, not a test establishing causal identification.

The clearest cross-group pattern is a negative SO2-target association in C:
output coefficients -0.00653 (I1, SE 0.00228) and -0.00682 (I3, SE 0.00223);
sales -0.00638 (I1, SE 0.00219) and -0.00635 (I3, SE 0.00234), all relative to N
and per 10 stored target units. C is only below the SO2-high threshold, not a
zero-SO2-emissions group. This raises concerns about assuming zero SO2 response
in those controls; it does not prove a pollutant-specific mechanism or omitted-
COD bias. Differential confounding remains possible.

For illustration, I1's SO2 sales coefficient moves from -0.00236 (broad), to
-0.00488 (remove C), to -0.00701 (remove B), then -0.00673 (add COD on identical
S+N rows). I3 is less stable: -0.00294, -0.00490, -0.00366, -0.00345. These sample
changes are not pure bias corrections or evidence to select I1 after the fact.

In the full model, COD sales estimates remain negative in C and B but their
individual 95% intervals include zero. Operating-profit point estimates are more
negative in C than B: I1 -411.21 versus -35.75; I3 -767.76 versus -38.53. The
joint two-restriction B/exclusive equality test has p=0.1924 (I1) and 0.01523
(I3); this is not an isolated test of just the COD difference. Employment and
value-added estimates remain imprecise. All outcomes/coefficients are retained.

The earlier broad single-versus-dual-target comparison barely moved. The new
results indicate that group-specific zero/equality restrictions also matter;
one should not equate adding one pooled second-target interaction with estimating
the richer model. Full-sample three-term-to-six-term comparisons separately
record the effect of adding the other target at fixed groups and rows.

No event-study/pretrend validation was run. Full-period non-switcher selection,
inherited survivor selection, remaining geography limitations and the shorter
value-added horizon persist. Neither classification is declared preferred.

## Files and verification

Entry point: `scripts/R/20_industry_ladder_joint.R`. Report companion:
`scripts/R/20_industry_ladder_report.R`. The entry point's `--report-only` mode
rebuilds artifacts from saved fitted models without reestimating.

Output: `output/industry_ladder_joint/`, with `overview.html`, all fitted models,
exact estimated source-row membership, coefficient/sample/group/rank/Wald CSVs,
the saved results bundle, HTML/TeX tables and two PNG/PDF/RDS figures.

All ten full models have residualized rank six. Standardized design condition
numbers range from 1.7402 to 1.7688 (no numerical near-collinearity warning).
Source-hash and core exact-row assertions passed. Final visual/output validation,
independent review and guard-test results are recorded below when complete.

The first table export emitted optional-backend 'Could not get model data'
warnings because saved fits deliberately omit original data objects. The report
now passes explicit tidy/glance summaries from each fit's stored coeftable,
confidence intervals, N and within-R2 to modelsummary. This retains inference
and does not reconstruct data or reestimate models. Tiny within-R2 values use
scientific notation. Adjacent facet axes were separated for readability.

### Final execution checks

- All 90 models, 200 coefficients, 50 joint tests, 30 HTML tables and 30 TeX
  tables are present. All **147 post-estimation guards** passed, including
  actual membership/group restrictions, sample nesting, same-sample equality,
  aggregate accounting, full rank and unchanged source/input hashes.
- Both final PNGs were visually checked; the full-model figure was rechecked
  after separating facet axes. PDF and RDS figure counterparts exist. TeX
  fragments were exported, not assembled into a compiled paper; the only final
  reporting warning is the expected LaTeX-preamble dependency notice.
- The independent review found a Medium overview-formatting issue: rounding all
  numeric fields changed displayed observation counts. The formatter now preserves
  count/year/df fields exactly. A report-only rebuild confirms exact cells
  839292, 120218 and 661343, and absence of the erroneous 839290/120220/661340.
  Estimates and fitted samples were unchanged. All 37 report links resolve.
- `git diff --check` passed, apart from unrelated pre-existing line-ending warnings.
- Source MD5 values remain analysis_sample.rds
  `bd3fb2abb326604ba447b526108688d0`, pollution.dta
  `e8a4e19ddc6083e5fe697e163ee689d6`. Script-19 sample/result/membership hashes
  also match the initial values. No raw inputs or earlier outputs were changed.

Independent review: `quality_reports/20_industry_ladder_joint_r_review.md`.
The initial manual score was 94/100 with no Critical/High findings; the sole
Medium issue was the overview count formatting addressed above. This score
assesses implementation quality, not causal credibility.
The reviewer subsequently verified the corrected formatter in isolation and
closed the sole issue: zero open findings, final bounded implementation score
100/100. The main workflow separately verified the regenerated HTML counts.
