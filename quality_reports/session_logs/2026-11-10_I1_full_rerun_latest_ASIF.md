# Session log: latest-ASIF I1 full rerun

Date: 2026-11-10 (Asia/Shanghai)

## Scope completed

- Rebuilt the I1 analysis inputs from the accepted November 10 full-name ASIF
  analysis release and its paired current CARD linkage.
- Kept SO2 and COD continuous city targets separate and scaled coefficients to
  a 10-percentage-point target difference.
- Re-estimated ASIF production, employment, sales, profit, value added, capital
  and investment outcomes; CESD pollution outcomes; and ASIF/CARD exit outcomes.
- Defined the combined registry endpoint using exact normalized status equal to
  `注销` or `吊销`, and retained the two components separately.
- Estimated static and event-study versions of both six-term and four-term exit
  specifications on identical outcome-specific rows.
- Did not estimate I3, rerun matching, or compare results with any historical
  empirical release.

## Data release and Gate 2

- Accepted ASIF 2001--2009: 2,492,013 rows / 647,020 histories.
- Complete I1, target and price assignment: 2,274,290 rows / 592,165 histories.
- Preferred nonmover sample: 1,941,850 firm-years / 533,632 firms.
- Replication sample: 821,206 firm-years / 118,616 firms.
- Exit risk origins: 1,346,753 transitions / 322,537 firms / 305 cities.
- Five-year exact-status events: 16,983 combined, 12,171 `注销`, and 4,812
  `吊销`.
- Gross output is structurally missing in 2004 and was not imputed.
- Primary investment is the consecutive-year real change in original fixed
  assets; its rate is reported raw and at prespecified 0.5/99.5 winsorization.

Gate 2 artifacts: `output/i1_latest_20261110/gate2/` and
`Data/derived/i1_latest_asif_20261110/`.

## Regression release

The sealed schedule contains exactly 114 models:

- 18 preferred-ASIF static/event models;
- 6 current-data replication-sample static models;
- 20 CESD base OLS static/event models;
- 4 CESD zero-to-missing static models;
- 2 CESD PPML static models;
- 64 exit models: 16 endpoints × static/event × six/four terms.

All models use city-by-year, two-digit-industry-by-year and city-by-industry
fixed effects, city clustering, the frozen small-sample correction and exact
row membership. The release contains 2,300 coefficient rows and 730 joint-test
rows, with raw and Holm-adjusted p-values.

Regression artifacts: `output/i1_latest_20261110/results/`.

## Main empirical reading

- Preferred ASIF has seven static coefficients with raw p < 0.05, but none
  survives the prespecified Holm correction. COD-target exposure among COD-only
  industries is associated with lower output (-2.71%), sales (-3.12%), and value
  added (-0.0526 asinh units) per 10pp higher target.
- Joint pre-trends pass at the raw 5% level for output, sales, value added and
  the raw investment rate. They reject for employment, profit, real investment,
  the winsorized investment rate and fixed capital (the fixed-capital rejection
  does not survive the pretrend-family Holm correction).
- Several CESD static patterns suggest lower pollution on SO2-target/both-high
  paths, but none survives the static-coefficient Holm correction and only one
  of ten CESD outcome families passes the raw joint all-lead test.
- Registry-confirmed exit has much cleaner dynamic diagnostics: 29 of 30
  combined/component × window × six/four models pass the raw joint pretrend
  test. At five years, no six-term combined or component coefficient reaches
  raw 5% significance. The four-term `SO2 target × both-high` estimate is
  +0.0409 percentage points for `注销` (raw p=.032) and +0.0409 pp for the
  combined endpoint (raw p=.055); neither survives Holm adjustment. `吊销`
  estimates are imprecise.
- ASIF disappearance has larger positive COD-path coefficients, but the
  six-term event study rejects pre-trends after Holm adjustment and is not
  interpreted causally.

## Review and verification

- Gate 2 review: `quality_reports/i1_latest_gate2_r_review.md` (approved).
- Regression/report review: `quality_reports/i1_latest_regressions_r_review.md`
  (Rounds 1--7; final approval with no Critical/High/Medium issues).
- Final clean readback passed:
  - Gate 2 deterministic verifier;
  - exact 114-model/file/sample/table regression verifier;
  - exact nine-artifact technical-report verifier.
- Transactional work directories are absent after publication.
- All three PNG figures were inspected at full resolution. A browser rendering
  attempt for the local HTML was blocked by the browser's file-URL security
  policy; the HTML structure, links and hashes were verified programmatically.

## Outputs

- Technical report: `output/i1_latest_20261110/report/results.html`
- Accessible report tables: `output/i1_latest_20261110/report/tables/`
- Report figures: `output/i1_latest_20261110/report/figures/`
- Reproducibility manifests: Gate 2, regression and report release directories.

## Notes

- R 4.5.2 was used; `fixest` 0.14.0 was built under R 4.5.3, producing a benign
  startup warning. Exact R/platform/package versions are sealed in model
  signatures and manifests.
- Pre-fix Gate 2 backups and failed historical staging directories were left
  untouched and recoverable; no raw or accepted input was deleted.
