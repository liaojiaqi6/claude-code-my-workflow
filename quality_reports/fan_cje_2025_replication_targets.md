# Fan et al. (2025) benchmark targets

## Table 1, column (4)

The article reports a coefficient of −0.089 for COD target × post, a city-clustered standard error of 0.023, 436,269 firm-years, and an adjusted R² of 0.802. Match the printed coefficient, standard error, and adjusted R² to three decimal places. Match the observation count exactly.

## Figure 2

The comparison values in [figure2_published.csv](../scripts/Stata/fan_cje_2025_replication/figure2_published.csv) come from the 1,630 × 1,150-pixel image embedded on printed page 397 of the published article. The vertical axis ticks at 0.1, 0, −0.1, and −0.2 are approximately at pixel rows 30.5, 358.5, 687, and 1,015.5. The point estimates use the centres of the plotted markers. The confidence limits use the dashed lines on either side of each year's position, interpolating or extrapolating across the gaps. At this resolution one pixel is approximately 0.00030 coefficient units. Check the point estimate and both 95% limits in every year to within 0.0015 coefficient units (about five pixels). Check the 2005 normalization and the use of the same rows as Table 1(4) exactly.

## Appendix Table D1

The deposited code specifies four regressions of log SO₂ emissions with SO₂ target × post and city-clustered standard errors. The columns use firm and year fixed effects, then add region × year, 4-digit industry × year, or both. All four columns use the firm-years retained by the model with both sets of fixed effects. Follow the first fit and `keep if e(sample)==1` in the deposited appendix script before reproducing any printed column. The main article confirms the direction of the reported SO₂ relationship. The publisher's download for `caje12756-sup-0001-OnlineAppendix_KN.pdf` returned HTTP 403 during preflight. The author-code rerun can be checked across Stata and R while the supplement is pending. Verify all four columns against the printed values before estimating joint models.

Sources: [published article and Supplementary Information](https://onlinelibrary.wiley.com/doi/full/10.1111/caje.12756), [author-hosted published PDF](https://static1.squarespace.com/static/616f4c4bb65cb40907fd0083/t/67bbbe7faab87263af3a8311/1740357250830/Going%2BGreen%2BChina%2BCJE25.pdf), and [Borealis replication package, version 1.1](https://doi.org/10.5683/SP3/KLJJDZ).
