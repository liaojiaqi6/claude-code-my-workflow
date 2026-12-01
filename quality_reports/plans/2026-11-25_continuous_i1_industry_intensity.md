# Continuous I1 industry exposure for the 11th FYP

**November 25, 2026 · Proposed specification.** Design and input checks only. Estimation follows approval. Preserve the November 23 results, final-GY releases, and raw inputs.

## Exposure and comparison

For two-digit 2002 industry division `j`, construct two fixed national scores from the 2005 reference:

$$
I_{pj}=\frac{\text{2005 emissions of pollutant }p\text{ in tonnes}}{\text{2005 gross industrial output in RMB 100 million}},\qquad
S_j=\log_2(I_{\mathrm{SO_2},j}/m_{\mathrm{SO_2}}),\quad C_j=\log_2(I_{\mathrm{COD},j}/m_{\mathrm{COD}}).
$$

The reference uses NBS [SO₂](https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922837.html), [COD](https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl/2005/202303/t20230302_1922846.html), and [gross output](https://www.stats.gov.cn/sj/ndsj/2006/html/N1404C.HTM) tables. The numerator and denominator are published division aggregates, with the coverage of their respective source tables. In the existing [39-division lookup](../../output/final_gy_i1_industrial_20261123/gate/industry_reference.csv), both pollutant masses are already in 10,000 tonnes. Multiply each published-unit quotient by 10,000 for tonnes per RMB 100 million. The quotients reproduce the historical `SO2_output` and `COD_output` for manufacturing to storage precision; all 39 divisions have finite positive values for both scores. Use one unweighted median `m` for each pollutant from the same 30 manufacturing divisions for every outcome and sample. Zero on either centered score is the corresponding reference median; a one-unit increase doubles intensity.

Join by harmonized two-digit industry, using the approved industry assignment for each endpoint. Freeze the lookup and its scaling across years, estimators, sector exclusions and outcomes. Do not use current firm emissions or output to assign exposure. All represented intensities enter the model, including values below the old quartile cutoff. Use the same signed city target pair as before, divided by 10 using the project convention of 10 percentage points per unit. Audit sign and scale and flag extreme targets during preflight; preserve signed values and distinguish missing targets from zeros.

## Main static and event-study specifications

With cities `c`, industries `j` and calendar years `t`, define the continuous DDD index

$$
D_{cjt}=\mathbf{1}[t\ge 2006]\left(
 \beta_{SS} T^S_c S_j + \beta_{SC} T^S_c C_j
+ \beta_{CS} T^C_c S_j + \beta_{CC} T^C_c C_j
\right).
$$

Here the first subscript is the target pollutant and the second is the industry intensity pollutant. Fit the continuous outcomes with

$$
Y_{icjt}=\alpha_{ct}+\lambda_{jt}+\mu_{cj}+D_{cjt}+\epsilon_{icjt}.
$$

The three fixed effects absorb common city-year shocks, national industry-year shocks, and permanent city-industry differences. They also absorb the lower-order terms. With log real output as the outcome, `β_SS` is the extra post-versus-pre log output response to a 10 pp tighter SO₂ target for an industry twice as SO₂-intensive, holding COD intensity and the COD target fixed. The percentage representation is `100 × (exp(β_SS) − 1)` for the corresponding ratio-of-ratios on the geometric-mean scale. `β_CC` gives the analogous COD comparison. `β_SC` is how the SO₂-target response varies with COD intensity. Estimate COD emissions as an outcome and use the SO₂-target slope across specified intensity profiles to evaluate a differential COD response to SO₂ regulation. Either target's gradient is identified relative to other industry profiles; the city-year fixed effects absorb the overall citywide response.

For the event study, replace `Post` with indicators for each supported calendar year other than 2005 and allow all four slopes to vary by year. Plot the four slope paths and 95% intervals, and jointly test all pre-2005 leads plus the two lead paths for each target. Preserve the available lead years by outcome and destination-year timing for exit. For example, four supported leads per interaction give 16 omnibus restrictions, while three give 12. Use city-clustered inference, report raw and Holm-adjusted target-block p-values, and check sensitivity to correlated province or industry shocks when support allows. Lead tests are diagnostics; also report their precision. The identifying assumption is parallel untreated changes in the industry intensity gradient across tighter- and looser-target cities after conditioning on the two targets and the fixed effects. A causal slope additionally needs sufficient joint support and a credible dose-response specification; otherwise report it as a conditional differential association.

## Nested checks and relation to the old ladder

- **Four-term joint linear model (primary):** the equation above. Include both cross terms to distinguish the SO₂ and COD gradients. Jointly test `β_SC = β_CS = 0`; the two own-pollutant terms alone are a parsimonious sensitivity on the same rows.
- **Six-term joint model:** add `Post × T^S × S × C` and `Post × T^C × S × C`, and their year interactions in the dynamic version. These allow each target's intensity gradient to vary with the other pollutant's intensity. Compare with the four-term linear model by jointly testing the added terms. Report slopes at reference intensity values with support. This gives a continuous counterpart to the old six-term model's separate profile for both-high industries.
- **Four-term counterpart to the old restriction (secondary):** within the six-term model keep the two own terms and both `S × C` terms. Set `β_SC = β_CS = 0`. Here each restriction refers to a cross slope at the reference median of the target's own industry intensity. This is a distinct four-term model from the proposed primary one; label the restrictions explicitly.
- Replace the categorical ladder in the main results with effects per doubling and a pre-specified low-to-high intensity contrast within joint support. Sample percentiles can label the displayed contrast without assigning industries to bins. Contrast the new model with the recent categorical model on identical rows when diagnosing functional-form differences. Fit a levels-per-interquartile-range specification as a shape check; keep the raw range and the extreme divisions visible. Check sensitivity to leaving out division 44 (electricity and heat) and division 22 (paper) in the relevant samples.

## Endpoint scope and research priorities

1. **Coverage and leverage (first, high feasibility).** Verify division-by-year presence in each approved outcome panel and inspect joint intensity and target support, rank after fixed-effect absorption, and leverage by city and industry. The 2005 lookup has 39 divisions; prices and outcome eligibility determine usable ASIF support. Division 44 has about 656 tonnes of SO₂ per RMB 100 million, over three times the highest manufacturing intensity. Division 22 has about 384 tonnes of COD per RMB 100 million. Evaluate support before assessing p-values. Consider an independently harmonized earlier pre-policy intensity reference if available to check sensitivity to anticipation and mean reversion.
2. **Firm activity and emissions (primary, high feasibility on supported samples).** In ASIF retain the final-GY production and investment outcomes, their year windows, and existing accounting, tenure, employment, deflation and geography/industry rules. This includes first observed/assigned year by 2004, employment of at least 30, the 2004 output proxy, and no minimum last calendar year of 2007. Production could contract or reallocate, while investment may fall with contraction or rise with abatement. In CESD keep existing outcome definitions, valid-zero treatment and firm supports. Expect a stronger decline in own-pollutant emissions in more intensive industries facing tighter respective targets, conditional on the other exposure; interpret with the reporting boundary and sample selection below.
3. **Administrative exit (primary endpoint; Cox support to verify).** Preserve final firm IDs, origin-year industry, the 2002–2009 destination-year transitions, and the five-year confirmation definition, including `注销` and `吊销`, later-presence checks, and unknown administrative endpoints. Test whether tighter targets predict a higher relative exit hazard in more intensive industries. Use complementary log–log first, `log[-log(1 − p)] = α_ct + λ_jt + μ_cj + D_cjt`, with `p` the annual exit probability conditional on being at risk. The exponentiated slope represents a multiplicative hazard contrast for the associated DDD comparison under the model. Compare with city-stratified Cox, `h(t) = h_0c(t) × exp(λ_jt + μ_cj + D_cjt)`, using Efron ties, separation/rank checks and documented common support. Include linear probability-model comparisons on matched hazard rows (coefficients in percentage points for `100 × event`). Retain the existing administrative confirmation-window and terminal-disappearance checks as secondary endpoints, with overlap in rows reported.

Keep mining, manufacturing, and utilities in ASIF and exit wherever data support them. For the **main CESD sample**, exclude division 44 symmetrically in all years and retain gas and water divisions, 45–46. The [four-digit coverage audit](../../output/final_gy_i1_four_digit_coverage_20261124/report/index.html) records a drop in thermal power (4411) from 1,221 raw firm-years in 2005 to 87 in 2006 and a drop in electricity supply (4420). A [separate official power-sector reporting system](https://www.mee.gov.cn/gkml/zj/wj/200910/t20091022_172472.htm) and a [study using CESD](https://www.bankofcanada.ca/wp-content/uploads/2024/03/swp2024-7.pdf) document the limits of that dataset for thermal-power inference. Including the observed division 44 CESD rows is a labeled coverage sensitivity, not a reconstruction of the missing power plants. Use the national power series as separate descriptive evidence. Compare production and exit both with and without division 44; use common supported industry sets for direct cross-dataset comparisons. Check CESD sensitivity to excluding medical equipment (3681) symmetrically, given the separate unresolved coverage break. Do not impute unreported emissions as zeros.

## Execution gates after approval

1. Assemble and validate the frozen lookup; audit merge coverage, city target units/sign, and allocation of industry codes by year, dataset and endpoint. Record sample scope and common rows for each comparison before fitting models.
2. Check absorbed design rank, overlap, leverage, and year-specific support for the four-term and six-term designs. Record unsupported coefficients, estimator-specific exclusions and exit separation. Retain estimates with adverse pre-trends and qualify their interpretation rather than tuning the sample to pass a test.
3. Fit static and event models on frozen support, run pre-trend and nested specification tests, and report coefficient units, contrasts, confidence intervals, sample counts and robustness cases. Export in a new output directory; verify the rendered report and leave prior runs untouched.

**Methods references:** Olden and Møen, [The triple difference estimator](https://doi.org/10.1093/ectj/utac010); Callaway, Goodman-Bacon and Sant’Anna, [Difference-in-Differences with a Continuous Treatment](https://doi.org/10.1257/aer.20240137). For the policy setting and CESD, see Callaway, Li, Rodrigue, Sasaki and Tan, [Regulation, Emissions and Productivity](https://www.bankofcanada.ca/2024/03/staff-working-paper-2024-7/).
