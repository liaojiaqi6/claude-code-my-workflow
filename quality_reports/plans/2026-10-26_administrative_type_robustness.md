# 2005 administrative-type robustness: ASIF and CESD

## Authorized scope

Exclude jurisdictions classified as 自治州、盟、地区 in the official end-2005
reference; retain Beijing, Tianjin, Shanghai and Chongqing. Reestimate the
six-term joint DDD and its event-study pretrend tests for both I1 and I3.
Keep existing mover rules, continuous target scaling, industry groups and
outcome definitions. Do not overwrite historical full-sample results or slides.

## Fixed analysis plan

1. Bind the independently verified industry-2002 / geography-2005 candidate
   panels, official 2005 reference and verified target register by hashes.
   Export an explicit exclusion ledger and sample-flow checks.
2. Use a new dated output directory. Fit both the audited full sample and the
   administrative-type restriction on the same inputs; older estimates predate
   the audits and are not an appropriate one-change comparator.
3. Estimate six slopes: SO2 x Post x S/C/B and COD x Post x S/C/B, with N as
   reference. Targets are measured per 10 percentage points. Fixed effects:
   city-year, two-digit industry-year and city-industry. City-clustered inference
   and the established small-sample correction are unchanged.
4. ASIF: five established outcomes. CESD: ten established OLS outcomes, with
   plain logs for six positive continuous measures and levels for removal
   shares/facility indicators. Keep pollutant-specific zero-to-missing treatment.
5. Event studies use 2005 as reference and 2001-2004 leads. Test all 24 leads
   jointly, plus pollutant and individual-path families. Report raw and Holm
   p-values, separately by dataset and sample; no specification selection based
   on passing pretrends. Retain outcome-specific observed year support.
6. Save resumable compact fits, exact row membership privately under Data,
   aggregate regression/pretrend tables, event plots and a comparison report.
   Check full/restricted nesting, retained municipalities, unchanged common
   observations, static/event membership and complete-rank inference.
7. Run a scoped R-reviewer review in parallel with estimation/report production;
   fix Critical/High issues and verify output/preservation before handoff.

## Expected base sample checks (before outcome filters)

- Full: ASIF 840,769 rows / 120,911 firms / 305 jurisdictions;
  CESD 277,932 / 42,764 / 305.
- Excluded: 23 complete-target jurisdictions (16 autonomous prefectures,
  3 leagues, 4 prefectures).
- Restricted: ASIF 833,661 rows / 119,894 firms / 282 jurisdictions;
  CESD 268,017 / 41,177 / 282.

## Preservation and interpretation

No source-data edits, manual-review adjudications, mover-rule changes, target
trimming, new industry freezing or canonical baseline promotion. Findings remain
conditional on the audited candidate's documented reference/assignment limits.
Non-rejection of pretrends is not proof of parallel trends. A coefficient change
between these overlapping samples is descriptive, not a test of that change.

## Execution notes

- The classification/preparation assertions confirm the expected base counts.
- The producer remains immutable/hash-bound during estimation. A required
  independent verification stage now rejects nonconvergence, numerical warnings,
  stale model caches or mismatched row membership before the report can render.
- Synthetic tests exercise the actual static/event estimator, signature roundtrip,
  serialized model size, invalid restrictions and convergence-gate rejection.
- Unsuccessful task-local preflight folders were retained with `_preflight`,
  `_preflight2`, and `_preflight3` suffixes; historical results and source panels
  were never moved or overwritten. These are not completed analytical releases.

## Completion

All 120 fits completed. The 774-check suite and the independent 120-model
numerical/membership gate passed; all 1,158 protected checksums are unchanged.
The report includes 16 HTML/TeX tables and 30 paired PNG/PDF event figures.
All 99 report asset links resolve; three representative figures were visually
checked. Scoped R review: 94/100, no open Critical/High findings. Remaining
Medium guard-attestation follow-up and Low console-style finding are documented
in the results report. Estimates and identifying assumptions are not certified
as causally valid by these implementation checks.
