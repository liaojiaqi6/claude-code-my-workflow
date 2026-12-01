# Industry-comparison ladder and full six-term joint model

Date: 2026-10-21. User requested changing one comparison component at a time,
then estimating the full six-term model. Plan fixed before new estimates.

## Fixed inputs and design

- Reuse the saved observed-stayer sample from script 19, not a newly selected
  sample. Verify its provenance against current source hashes. Keep I1 and I3,
  the same five outcomes, signed raw targets divided by 10, Post >= 2006,
  city-year/industry-year/city-industry FE and city-clustered inference.
- No target trim/floor/bins, new firm exclusions, province trends, firm FE,
  pretrend-based selection, or wider geography audit. Source files and earlier
  outputs remain unchanged. Frozen pre-policy assignment remains deferred.
- S = SO2-only high, C = COD-only high, B = both-high, N = neither-high.
  N is a relative-exposure reference, not demonstrated to be unregulated.

## One-component comparison ladder

For SO2 (reverse S and C for the COD arm):

1. Reuse broad single-target benchmark: S+B versus C+N, all groups.
2. Remove C from controls: S+B versus N, sample S+B+N, same SO2 interaction.
3. Remove B from treated: S versus N, sample S+N, same SO2 interaction.
4. On the exact stage-3 rows, add COD target x Post x S; allow S to respond
   differentially to COD despite being classified only SO2-high.

Steps 1->2 and 2->3 deliberately change the industry population and can change
FE-supported observations/weights. Do not label coefficient shifts as pure bias
corrections. Steps 3->4 are nested same-observation comparisons. I1/I3 restricted
samples need not match because their industry membership differs.

## Full-sample bridge and six-term model

On all S,C,B,N observations, separately fit the three SO2-by-group terms, the
three COD-by-group terms, and all six together. This isolates adding the other
target at fixed industry groups and fixed observations. Require exact row equality
with script 19 for each outcome and across both definitions. Returning from
restricted pairs to this model changes sample and shared FE estimation; it is
not itself a one-component coefficient comparison.

Y_ict = city-year FE + industry-year FE + city-industry FE
        + sum_{g in S,C,B} [beta_SO2,g * (SO2Target/10) * Post * 1(g)
                          + beta_COD,g * (CODTarget/10) * Post * 1(g)] + error.

The six slopes are relative to N and additive in the two targets. This is not
an SO2Target x CODTarget interaction/synergy model. There are 90 new models:
2 definitions x 5 outcomes x (6 restricted-arm models + 3 full-group models).
Reuse earlier fitted broad single-target benchmarks rather than reestimate them.

## Tests and verification specified before estimation

- Save all fits, coefficients/95% CIs, actual row membership, sample/industry-group
  accounting, actual year ranges and residualized-design rank/conditioning.
- Exact sample equality within each restricted single/joint pair, and within
  all full-group models plus script-19 full-sample benchmarks.
- Cluster-Wald tests from the full model: all SO2 slopes zero (3 restrictions),
  all COD slopes zero (3), cross-exposure slopes zero (SO2 on C, COD on S; 2),
  equal B/exclusive slopes (SO2_B=SO2_S, COD_B=COD_C; 2), and all four broad-model
  restrictions jointly (4). Finite-cluster F reference with G-1 denominator df.
  P-values descriptive/unadjusted for multiple testing; no model selection on them.
- Export HTML/TeX tables, accessible HTML overview, PNG/PDF/RDS figures and all
  numerical audit tables/RDS. Show within-R2 in scientific notation.
- Independent r-reviewer on the new code/output while main agent verifies artifacts.
  Address Critical/High findings and record score >=80 for implementation quality.

## Interpretation limits

No new event study or parallel-trend validation here. Full-period non-switcher
and inherited survivor selection remain. rva covers 2001-2007 (post 2006-2007),
other outcomes 2001-2009. Coefficient differences across samples are descriptive,
not estimates of omitted-variable bias. No specification search or clean-effects
claim. Main task is implementing and comparing these predeclared models.

## Execution and verification

Completed 90 new fits, 200 coefficient records, 50 predeclared Wald tests,
30 HTML/30 TeX tables, and both comparison figures. All 147 standalone guards
passed. Exact full-model and exclusive-pair sample equality holds; restricted
samples shrink as intended and actual FE-singleton losses are recorded.
All full models have rank six and modest standardized-design condition numbers.

Independent review found no Critical/High issues and one Medium overview-count
formatting issue. It was fixed and verified by a report-only rebuild; no models
were reestimated for reporting changes. The final report has exact counts and
37 valid local links. See the session log and independent review for findings,
implementation scores and causal-interpretation limits.
