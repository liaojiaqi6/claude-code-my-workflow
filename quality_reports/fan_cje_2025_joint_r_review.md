# R code review of the Fan et al. joint-target comparison

**Date** November 26, 2026  
**Reviewer** r-reviewer  
**Score** 96/100

## Verification

- The supplied Table D1 image shows the same fixed effects, coefficient, city-clustered standard error, 300,617 observations, adjusted R², and significance markers as each reproduced column. The joint runner checks the image hash, all four columns, and the earlier Table 1(4) and Figure 2 passes before estimating the joint models.
- The full sample has 436,269 firm-years and 96,247 firms. The common sample has 300,617 firm-years and 67,132 firms after removing 3,760 fixed-effect singletons from 304,377 rows with log SO₂. Both samples contain 285 cities. The code verifies that each one-target and joint fit uses every row in its frozen sample and anchors the original specifications to the native benchmarks.
- The static specifications use target × post with firm, four-digit industry × year and region × year fixed effects. The annual specifications interact each target with year and normalize 2005 to zero. City-clustered covariance supports each four-lead test and the eight-lead joint test. Recomputing all 25 tests from saved covariances by Cholesky factorization reproduced the p-values within 8 × 10⁻¹⁶.
- For the paired change in the coefficient on COD × post, the Frisch–Waugh–Lovell identity gives the negative of the joint SO₂ coefficient times the projection of residualized SO₂ × post on residualized COD × post. The analogous formula holds for the SO₂ coefficient change. The standard error scales the joint standard error of the other coefficient by the absolute projection coefficient, conditional on the observed design. The largest numerical discrepancy in the coefficient identity was 1.27 × 10⁻¹⁴.
- Log COD equals log output plus log COD intensity in the source. Identical samples, weights and regressors carry that identity through to the fitted coefficients. The largest absolute decomposition discrepancy across the eight rows was 1.08 × 10⁻¹⁵.

## Presentation and maintenance

- **Medium** at `scripts/R/fan_cje_2025_joint.R:245`. The exported decomposition shares are algebraically correct but unstable for the joint SO₂ target, where opposite output and intensity slopes leave a small net COD slope. Show the component coefficients for that target and reserve percentage shares for the COD target in the report.
- **Low** at `scripts/R/fan_cje_2025_joint.R:151,164`. Static intervals use a cluster t critical value. Annual plot intervals use 1.96 times the clustered standard error to match Figure 2, and formal lead tests use an F distribution. Label these conventions explicitly. Keep enough digits to distinguish the common-sample joint COD lead p-value of 0.050481 from 0.05.
- **Low** at `scripts/R/fan_cje_2025_joint.R:118`. The full sample-flow table prints to the console and is also exported. A one-line `message()` would meet the project’s console convention.

The common sample conditions on observed log SO₂. Differences from the full sample can reflect reporting and sample composition. The paired changes within either sample hold that composition fixed. The eight-lead tests reject at 5% for each common-sample joint outcome, so the joint results support a specification comparison with a clear pre-trend qualification.
