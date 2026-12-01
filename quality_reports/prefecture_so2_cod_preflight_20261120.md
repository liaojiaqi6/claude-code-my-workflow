# Prefecture SO2/COD analysis: preflight and provisional estimates

Date: 2026-11-20

## Decision

**Technical pipeline: PASS for provisional exploratory use.**  
**Causal/paper-ready interpretation: FAIL at this stage.**

The economic panel and two-target support are usable for diagnostics, but the
results do not yet satisfy the design's causal gate. Province-clustered lead
tests reject for the chained GDP index and most composition outcomes. Annual
real GDP growth has cleaner full-sample leads, but its boundary-clean
province-clustered joint lead test rejects.

## Inputs and construction

- `Data/city_socioecon_2001_2010.dta`: 2,870 unique city-years, 287 city codes,
  and ten balanced calendar years (2001-2010). SHA-256:
  `0694080AAEA920D939DC0C3E8F6EE6835DE6570CAC534E10C6D9D0A785901504`.
- `Data/Target_11FYP.dta`: signed SO2 and COD assigned reductions, retaining
  negative, zero, and missing values distinctly. SHA-256:
  `99AFD6FDBBEEA7BD8C4FA35F85DAB3C3BDF40A397229F5BF99340AF20EA5BAF4`.
- Whole-prefecture variables are selected explicitly; paired 市辖区 fields are
  not used.
- Current-price GDP is not relabeled as real GDP. The real GDP index chains the
  reported comparable-price growth rates and is normalized within city; annual
  real GDP growth is also estimated directly on an unbalanced observed sample.
- The three GDP shares sum to 100 within 0.02 percentage points for every
  complete row.
- The legacy Suihua code `2323` is bridged to end-2005 code `2312`. The script
  now reproduces this bridge from declared official 1995 and 2000 component
  rosters: ten units in both rosters, with the former county-level Suihua city
  becoming Beilin district and the other nine names persisting.

## Geography and sample audit

- 23 cities receive conservative boundary flags: 17 retrospective series for
  city codes absent from the official 2001 roster, the Suihua bridge, and five
  Ningxia prefectures affected by documented partial-transfer risks.
- Four panel cities have target rows with missing target pairs (Haikou, Wuwei,
  Jiuquan, Karamay); Lhasa has no target row.
- 282 of 287 panel cities have complete target pairs; 280 also have the two
  2005 baseline covariates.
- Real GDP index sample: 2,650 observations / 265 cities, retained only as a
  complete-growth-chain sensitivity analysis.
- Annual real GDP growth: 2,502 observations / 280 cities, with 7-9 observed
  years per city after excluding universally missing 2001 growth.
- Composition outcomes: 2,767-2,770 observations / 280 cities, using observed
  outcome-specific unbalanced samples rather than requiring post-policy
  completeness.
- Missingness by pre/post period and joint target quartiles is exported. Cell
  availability ranges from 94%-100% for annual GDP growth and 92%-100% for the
  composition outcomes.

## Joint target support

On the balanced real-GDP-index sample:

| Diagnostic | Value |
|---|---:|
| Cities | 265 |
| Provinces | 30 |
| Raw SO2/COD correlation | 0.242 |
| Within-province correlation | 0.132 |
| Residualized rank | 2 of 2 |
| Standardized condition number | 1.142 |
| Two-target VIF | 1.018 |
| National-median cells (LL/LH/HL/HH) | 82 / 50 / 50 / 83 |
| Rank-2 provinces | 22 |
| Largest city leverage share | 18.6% (Jiayuguan) |

These thresholds are descriptive screening heuristics, not identification
tests. Singleton-province units contribute no within-province target variation.

## Provisional estimates

All target coefficients are per 10 percentage-point tighter assigned mandate.
Models absorb city and province-year fixed effects and interact 2005 GDP per
capita and the secondary-sector GDP share with year. Primary tables use city
clustering; province clustering and finite-cluster t/F reference distributions
are exported.

### GDP

- Chained log real GDP: SO2 `-0.00024` (city-clustered p=0.839) and COD
  `-0.00199` (p=0.441). The city-clustered joint lead p-value is 0.075, but the
  province-clustered joint lead p-value is 0.0001. This outcome fails the design
  gate.
- Annual real GDP growth: SO2 `-0.025` percentage points (p=0.443) and COD
  `-0.161` percentage points (p=0.026 city-clustered; p=0.012
  province-clustered).
- The annual-growth joint lead tests do not reject in the full sample (p=0.308
  city; p=0.123 province). However, the COD coefficient does not survive Holm
  correction across the 12 joint target-outcome tests (adjusted p=0.286 city;
  0.148 province), its top-leverage exclusion p-values are 0.105/0.082, and the
  boundary-clean province joint lead test rejects at p=0.027. Treat this as a
  candidate signal, not a causal finding.

### Composition outcomes

- The unadjusted SO2 coefficients are `-0.177` points for secondary employment
  share and `+0.228` points for tertiary employment share. Neither survives
  Holm correction across the joint family.
- GDP-share coefficients are small and imprecise.
- Lead tests reject for most GDP/employment share outcomes under city and/or
  province inference, including the boundary/leverage variants.
- The supplied panel has no consistent real sector value-added levels or total
  employment counts. These outcomes are therefore **composition diagnostics
  only** and cannot establish absolute activity reallocation.

## Robustness and inference delivered

- SO2-only, COD-only, and joint continuous-dose columns on identical rows.
- Joint models with and without baseline covariate trends.
- City- and province-clustered static inference with cluster-count t intervals.
- City- and province-clustered event lead tests using finite-cluster F
  reference distributions.
- Full, boundary-flag-excluded, and top-leverage-city-excluded static and event
  specifications.
- Holm-adjusted p-values for the joint static target-outcome family.
- Serialized model, plot, panel, and audit objects.

## Verification and review

- `scripts/R/prefecture_so2_cod_verify.R` passes all 11 checks.
- All eight declared input hashes match the preflight manifest.
- The 2,870-row analysis key is unique.
- The 60-model bundle reloads successfully.
- The on-disk model directory exactly matches 60 named models plus the bundle;
  five obsolete first-run event files were removed and cannot silently survive
  future verification.
- Event output contains 708 coefficient rows and 108 target-specific/joint lead
  tests across three samples and two inference schemes.
- The independent R review closes all four original High issues. Its final
  technical decision is conditional pass after stale-output cleanup; causal
  interpretation remains failed on substantive design evidence.
- Repository quality scoring is not applicable because no paper or slide source
  was changed.

## Main files

- Plan: `quality_reports/plans/2026-11-20_prefecture_so2_cod_analysis.md`
- Preflight: `scripts/R/prefecture_so2_cod_preflight.R`
- Estimation: `scripts/R/prefecture_so2_cod_estimate.R`
- Verification: `scripts/R/prefecture_so2_cod_verify.R`
- Independent review: `quality_reports/prefecture_so2_cod_r_review.md`
- Outputs: `output/prefecture_so2_cod/`

## Reproduction

Run from the repository root with the installed project library:

```powershell
$env:R_LIBS_USER='C:/Users/liaoj/AppData/Local/R/win-library/4.5'
& 'C:/Program Files/R/R-4.5.2/bin/x64/Rscript.exe' --no-save --no-restore --no-site-file --no-init-file scripts/R/prefecture_so2_cod_preflight.R
& 'C:/Program Files/R/R-4.5.2/bin/x64/Rscript.exe' --no-save --no-restore --no-site-file --no-init-file scripts/R/prefecture_so2_cod_estimate.R
& 'C:/Program Files/R/R-4.5.2/bin/x64/Rscript.exe' --no-save --no-restore --no-site-file --no-init-file scripts/R/prefecture_so2_cod_verify.R
```

## Next empirical step

Before paper use, recover source/provenance and fixed-boundary documentation for
the socioeconomic panel, obtain defensible real sector activity levels, add
wild-cluster province inference, and investigate why boundary-clean annual GDP
growth and composition leads reject. Do not promote the current coefficients to
the paper until those gates are resolved.
