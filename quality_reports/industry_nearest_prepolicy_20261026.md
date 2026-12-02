# Nearest pre-policy industry imputation

Date: 2026-10-26.

## Rule and interpretation

Only previously unresolved 2001-2002 industries are imputed. Donors are the same
supplied firm's original supported harmonized assignments in 2001-2005, minimizing
absolute year distance. Imputed rows never become donors. Equally near donors must
agree at two digits; otherwise the recipient remains unresolved. Only common code
detail is retained. Every original code, conservative decision and donor is preserved.

This assumes industry continuity over the donor gap. It is not verified contemporaneous
activity evidence and can conceal an early real switch. Known industries in 2001-2002
and all 2003-2009 assignments remain unchanged. No post-policy donor, whole-panel
industry freeze, regression rerun, administrative-type exclusion, or slide edit is made.

## Imputation counts

- ASIF / imputed_nearest_prepolicy: 976 rows on 578 distinct supplied IDs.
- ASIF / unresolved_equal_distance_industry_conflict:  22 rows on  22 distinct supplied IDs.
- CESD / unresolved_no_prepolicy_donor:  6,001 rows on  4,661 distinct supplied IDs.
- CESD / imputed_nearest_prepolicy: 19,471 rows on 11,931 distinct supplied IDs.

Counts refer to source observations across the original input populations, not necessarily
manufacturing observations retained in estimation. Firms can appear in multiple reason
categories; do not sum distinct-firm counts across categories.

## Candidate-set conflicts

- ASIF: 119 imputed rows conflict with an exhaustive original two-digit candidate set; 181 are outside the listed two-digit candidates in total (including nonexhaustive lists).
- CESD: 21 imputed rows conflict with an exhaustive original two-digit candidate set; 99 are outside the listed two-digit candidates in total (including nonexhaustive lists).

These flags indicate tension between the borrowed industry and the original code's
supported two-digit interpretations. They do not establish which field is economically correct.
These are two-digit conflict flags, not an audit of disagreements within a two-digit industry.
The user-authorized nearest-record rule is applied, but these cases must not be described
as confirmed harmonization corrections. Their imputation may conceal a genuine switch.

## Final sample comparison

- asif_stayer_sample.rds: 840,769 to 841,435 firm-years; 120,911 to 120,910 firms.
- cesd_stayer_panel.rds: 277,932 to 306,798 firm-years; 42,764 to 46,452 firms.

ASIF preserves mover checks after target/industry joins, followed by finite targets.
CESD preserves whole-history invalid-assignment and mover exclusions, then manufacturing,
finite targets and pre/post support. Zero-to-missing outcome definitions remain unchanged.

Only early industry assignments change. Reapplying firm-level exclusions can nevertheless
change which later-year observations enter the analytical samples.

## Audit trail and limitations

Private assignment, recipient-decision and nearest-donor RDS files are in
`Data/derived/industry_nearest_prepolicy_20261026/`, alongside the rebuilt panels.
`industry_imputed`, donor years/gap, conservative snapshots and candidate-conflict flags
distinguish imputation from a verified conversion. Candidate conflicts are flagged, not
silently removed under a different rule. The conservative release and manual-review
exports remain unchanged. ASIF upstream cleaning and price-series provenance limits,
and CESD supplied-ID and upstream coding limitations, are not resolved by imputation.

## Verification

1292 independent assertions and 37 synthetic helper checks passed. 3888 protected files matched their pre-run hashes.
The verifier reconstructs donors and sample membership without sourcing the producer
or imputation helper, checks code scope, raw keys, assignments, target/group joins,
policy timing on every row, ASIF static/event interactions, and candidate-flag provenance,
ASIF repricing, CESD outcome construction and unchanged common-panel fields.
This verifies implementation, not
the assumption of historical activity continuity. Aggregate diagnostics and the bound
verification object are in `output/industry_nearest_prepolicy_20261026/`.

Candidate manifest MD5: `6c2dc3f05d7645e3e8c585e976d43546`.

## Independent R review

The data-analysis workflow required a separate R review and a donor-level audit
trail. The [final review](D:/my-project/quality_reports/40_industry_nearest_prepolicy_r_review.md)
scores **95/100 — PASS**, with no Critical, High or Medium findings. Seven valid
closure fixtures passed and all 82 deliberately corrupted variants were rejected.
The saved data did not change during verifier repairs. The initial verification
output is retained under the `_pre_review` suffix for transparency.

One Low future-hardening issue remains for manually supplied fractional year
arguments to the helper. The production builder uses the exact approved integer
year defaults; its saved output is unaffected. Conflict flags cover two-digit
candidate compatibility, not conflicts within a division at three/four digits.
