# R code review of prefectural land commitments

**Date** 2026-11-29  
**Reviewer** R review agent  
**Scope** Final estimator and frozen programme-year input. [Estimation script](../scripts/R/prefecture_land_commitments.R) · [Coded panel](../output/prefecture_work_reports/land_pledges/coded_panel.csv)

## Summary

The final input has MD5 `acd129a4ec6814c39e5c28b922de9a91`. The main models use 1,011 programme-years from 186 cities in 23 provinces. There are 95 commitments to use land for revenue and 52 to attract industrial activity, including four documents that contain both. Sixty-six observations contain the narrower public land receipts commitment.

Independent least squares using explicit city and province-by-year indicator matrices reproduced all eight pooled coefficients shown below. The maximum numerical difference was below 4 × 10⁻¹⁵. An independent province-cluster score calculation reproduced the reported standard errors after applying the common finite-sample variance multiplier of 1.047529. When programmes with mixed time horizons were excluded, the six principal slopes agreed within 5 × 10⁻¹⁵.

| Announced commitment | SO₂ slope | COD slope |
|---|---:|---:|
| Revenue | −0.078 | −0.919 |
| Industrial activity | +0.970 | +0.366 |
| Industrial minus revenue | +1.048 | +1.285 |
| Public land receipts | +0.336 | +0.584 |

Units are percentage points of the probability of a pledge per ten percentage points of tighter assigned reduction. Each equation includes both assignments. The formal within-document contrast retains the covariance between industrial and revenue indicators. The two uses of land can appear in the same report.

## Inference and interpretation

The industrial–SO₂ coefficient has a province-clustered 95% confidence interval of [0.331, 1.610] and a leave-province jackknife interval of [0.160, 1.780]. Omitting the three cities with the largest absolute industrial–SO₂ city-year contributions reduces the estimate to 0.089 [−0.935, 1.114]. The omission rule was applied after estimation and is informative about influence. For both pollutants the formal industrial-minus-revenue interval spans zero. The joint pre-policy p-values are 0.00040 for strict revenue, 0.102 for industrial activity, and 0.000042 for their difference. These features limit a causal reading.

## Changes checked

The earlier review raised one reproducibility issue and two low-severity documentation or maintainability issues. All three have been addressed.

| Issue | Verified change |
|---|---|
| Bind the receipt to its input | The estimator hashes the input before reading, checks the digest before any export, and stores the verified digest in the model bundle. |
| Use one event reference | Both assignment and baseline-control interactions use the shared reference-year variable. |
| Identify run inputs and outputs | The header identifies the default coded panel, result directory, estimate files, and model bundle. |

## Final checks

| Category | Finding |
|---|---|
| Structure and console output | Scope, defaults, and outputs are named. The final console table displays fitted estimates. |
| Reproducibility | Fixed seed, relative paths, deterministic fits, and verified input receipt. |
| Functions and comments | Helpers document the support rules, jackknife, exposure decomposition, and joint pre-policy test. |
| Domain and inference | Common-sample fixed effects, signed exposure scale, paired contrast, province clustering, F reference with cluster degrees of freedom, and leave-province inference verified. |
| Sparse outcomes | Counts, within-city changes, province and city-year contributions, and data-dependent influential-city omissions are available. |
| Missing or partial reports | Missing motives do not become zeros. Affirmative findings from incomplete sources enter a separate sensitivity comparison. |
| Saved objects and presentation | The RDS contains fitted models, result tables, settings, input receipt, and session information. The HTML draws its presentation from the results files. |

The final review found no outstanding critical, high, or medium implementation issue.
