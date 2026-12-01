# CESD zeros-as-missing: steps 1–3

## User request and interpretation

Recode zero COD and zero SO2 **emissions** as missing separately, then rerun the
three-stage roadmap. Unlike the prior joint complete-case restriction, a missing
reading for one pollutant must not remove a valid reading for the other pollutant.
Use the original prepared CESD base panel (318,926 rows, 48,048 firms), retaining its
existing geography/industry-stayer and pre/post-observed-firm restrictions.

No additional positive-reading pre/post filter is imposed: this request is cell
recoding, not another firm/sample restriction. Actual outcome-specific pre/post
support must be reported. The original raw data and all prior outputs are read-only.

## Transformations and unchanged quantities

- Recode cod_emis == 0 and so2_emis == 0 to NA independently in a new analysis copy.
- Preserve existing missing and invalid-negative treatment.
- Recompute emitted tonnes, log emissions, emission intensity and log intensity.
- Do not recode zero removal quantities, generation or facility indicators.
- Preserve previously validated removal shares (removed/generated): their numeric
  ingredients are unchanged; the original raw-accounting validation remains the basis.
- Keep recorded generation unchanged rather than reconstructing it from recoded emissions.
- Verify all original rows and valid opposite-pollutant readings are retained.

## Fixed models

Use exactly the last run's 13-specification manifest, I1/I3 2005 industry definitions,
12 outcomes, continuous signed city targets /10, three fixed-effect interactions,
city clustering and finite-sample corrections. Run 312 static models and four joint
emission event studies with 2005 reference; preserve the existing Holm families.
No cutoff search, target trimming, firm FE or province trends added.

## Implementation / release

1. New script-26 entry point, estimation/report companions and independent guard script.
2. Separate outputs in output/cesd_zero_missing_steps/ with hashes, exact row membership,
   zero-recoding audit, outcome-specific support, complete models and tables.
3. Use lean cached fit summaries with separately saved source-row identities; retain
   coefficient/covariance/nobs identity checks before/after compaction.
4. Compare full-joint results with both the original CESD run and the 153,580-row run.
   The ten unchanged-outcome full-joint fits should reproduce the original run.
5. Independent bounded R review, numerical guards, rendered figure checks and HTML report.

Zeros may be genuine behavior. Recoding them as missing still selects the emissions
estimation samples, including on post-policy outcomes; it does not establish cleaner
identification or turn non-rejection into proof of parallel trends.

## Completion — 2026-10-22

Completed the independent recoding and all 312 static / four event models. No model
warnings; all 3,322 numerical, provenance, membership and output guards pass. All
20 unchanged-outcome full-joint fits reproduce the original actual rows, coefficients
and covariance within the specified tolerance. Four rendered PNGs inspected; 28
HTML and 28 TeX regression tables, matching PDF/PNG/RDS figures and HTML overview saved.
Independent bounded static R review: 96/100, with one deferred low-severity header
comment; no substantive findings. See the dated session log for results and caveats.
