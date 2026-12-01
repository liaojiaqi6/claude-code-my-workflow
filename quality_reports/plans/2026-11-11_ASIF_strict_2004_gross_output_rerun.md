# Plan: strict-cleaning ASIF rerun with reconstructed 2004 gross output

Date: 2026-11-11 (Asia/Shanghai)

Status: proposed for approval. No regression under this specification has run.

## Objective

Rerun the current I1 ASIF outcome block after imposing the historical strict
cleaning restrictions on the accepted November 10 ASIF release and replacing
the structurally missing 2004 gross-output field with the user-specified
inventory-accounting construction. Keep CESD, EXIT, I3, matching, firm identity,
I1 membership, targets, fixed effects and inference unchanged.

## Fixed source and scope

- Source: `Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta`.
- Retain only the accepted `duplicate_review == 0` population and current
  `kl_firm_id`; do not rerun ASIF-CARD matching or alter identities.
- Policy outcome years remain 2001--2009, with 2005 as the event-study reference
  and `Post = 1(year >= 2006)`.
- Retain manufacturing rows with resolved end-2005 city, harmonized 2002
  two-digit industry, I1 group, both city targets, and positive output/capital
  price deflators.
- Exclude firms that change observed assigned city or two-digit industry.
- Use signed SO2/COD targets divided by ten, without trimming or binning.

## 2004 gross-output construction

Define a new nominal output field without overwriting the accepted source:

`gross_output_completed = sales_revenue - beginning_inventory + ending_inventory`

for 2004, using the exact source fields:

- `主营业务产品销售收入千元`;
- `年初存货千元`;
- `存货千元`.

For all non-2004 years, `gross_output_completed` equals reported
`工业总产值_当年价格千元`. Preserve reported output, all three formula inputs,
the completed value and a source flag in the derived panel.

Read-only source profiling found 278,984 accepted 2004 rows and complete finite
formula inputs for every row. The unfiltered construction yields 272,727
positive, 5,006 zero and 1,251 negative values; minimum is -6,988,927 thousand
RMB, median 15,119, 99th percentile 833,918.5 and maximum 112,977,864. These
facts will be recomputed and asserted in the production script.

Recompute generated value added as
`gross_output_completed - intermediate_input + VAT`, so the 2004 value-added
outcome uses the same completed output concept. Deflate completed output,
generated value added, sales and operating profit by the existing industry-year
output price index; deflate fixed capital by the investment price index.

## Strict cleaning sequence

Starting from the complete assigned nonmover panel:

1. Keep firms first observed no later than 2004 and last observed at least 2007.
2. Require finite total assets, employment, sales revenue and completed gross
   output in every retained firm-year.
3. Require employment of at least 30.
4. When the component is observed, require current assets, fixed assets and net
   fixed assets not to exceed total assets.
5. When both depreciation fields are observed, require accumulated depreciation
   minus current depreciation to be nonnegative.
6. After row cleaning, require at least four remaining years and no gap between
   the firm's original first and last year in the entry/survival window.
7. Winsorize finite employment, completed gross output, sales revenue, completed
   generated value added, operating profit and fixed assets at the pooled 0.5th
   and 99.5th percentiles. Save the cut points and before/after diagnostics.

Nonpositive completed output remains in the cleaned panel and diagnostics, but
log real output is defined only for finite strictly positive real output. No
nonpositive value is silently recoded before the declared winsorization step.

## Outcomes and model schedule

Rerun the complete current ASIF block on this strict sample:

- log employment;
- log real output;
- log real sales;
- asinh real operating profit;
- asinh real generated value added;
- log real fixed capital;
- asinh real fixed-asset investment;
- raw and prespecified 0.5/99.5-winsorized investment rates.

Recompute investment changes and lag denominators on the final cleaned panel;
require consecutive years and positive lagged real fixed capital exactly as in
the current release. Preserve the existing restricted 2002--2007 support for
investment outcomes. Generated value added uses 2001--2007 because its
accounting inputs are unavailable for every I1 group in 2008--2009. The other
five outcomes use 2001--2009. No unavailable year is imputed.

Estimate an exact 90-model ASIF-only schedule:

- 18 full-six models: nine outcomes x static/event study;
- 18 restricted-four models: nine outcomes x static/event study;
- 54 industry-ladder models: nine outcomes x three population stages x two
  pollutant arms, static only.

Full-six and restricted-four versions of each outcome will use identical rows.
The three ladder stages change industry population by design. Use the existing
city-by-year, two-digit-industry-by-year and city-by-industry fixed effects,
city-clustered covariance, finite-cluster small-sample correction, 2005 event
reference, raw and Holm-adjusted tests, and explicit fixed-effect singleton
removal.

## Pre-estimation gate

Before any fit, publish and verify:

- exact source hashes, field names, units and formula identity;
- 2004 input missingness and positive/zero/negative completed-output counts;
- year-by-year completed-output coverage and distribution diagnostics;
- the complete restriction flow in rows, firms, cities and industries;
- winsorization cut points and counts changed for every field;
- continuity, city/industry stability, I1 partition, target and deflator checks;
- outcome-specific eligible rows and event-year support;
- investment lag/consecutive-year diagnostics.

Regression execution will begin only after this plan is approved and the gate
artifacts pass deterministic checks.

## Versioned deliverables

- New scripts under `scripts/R/`; no modification of accepted data or sealed
  November 10/11 results.
- Derived panel and diagnostic RDS files under
  `Data/derived/i1_latest_asif_20261110/strict_2004_output/`.
- Models, CSV/RDS tables, PNG/PDF figures, offline HTML report and manifests
  under `output/i1_latest_20261110/asif_strict_2004_output/`.
- Independent R review before fitting and independent final verification after
  publication.

## Interpretation boundary

This is a newly defined strict-cleaning specification. The 2004 output is an
accounting construction rather than a reported gross-output field. The report
will label it explicitly and will not present it as recovered reported output.
No CESD, EXIT, I3, historical-release comparison, paper or slide update is
authorized by this plan.

## Completion record (2026-11-12)

Completed as approved. The strict gate contains 821,206 firm-years and 118,616
firms. The final release contains exactly 90 verified models, 754 coefficient
rows, 234 test rows, 18/18 identical full-six/four samples and 280 retained-path
comparisons. The report contains 13 table stems, 11 figure stems and 51 sealed
files. See `quality_reports/session_logs/2026-11-12_ASIF_strict_2004_rerun.md`.
