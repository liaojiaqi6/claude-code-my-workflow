# Plan: full I1 rerun on the 2026-11-10 ASIF–CARD release

Date: 2026-11-10 (Asia/Shanghai)

Status: completed and independently verified. Gate 2, 114 I1 models, and the
technical report were published on 2026-11-10. The release includes exact
`注销`/`吊销` component outcomes and six-term/four-term exit specifications; it
contains no comparison with historical estimates.

## Objective

Rebuild the 11th Five-Year Plan analysis around I1 (2005 sectoral pollution
intensity) using the accepted November 10 ASIF panel and its paired CARD links,
while retaining the established SO2/COD separation. Re-estimate production,
employment, sales, profitability, value added, investment/capital, pollution
behavior and exit in versioned outputs. Preserve every historical input and
result, but do not compare coefficients with the October analyses or the
November 5 exit release.

## Facts fixed before execution

- ASIF input: `Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta`, selected
  only by `duplicate_review == 0`: 3,954,113 rows, 876,197 histories and 248
  variables. Use `record_id` for source observations and the current
  `kl_firm_id` for histories. Years are 1998–2009 and 2011–2013; 2010 is absent.
- Full-presence input: `Data/ASIF1998_2013_KL_panel_fullname_20261110.dta`.
  It is used to prevent duplicate exclusion from manufacturing an apparent exit.
- CARD input: only `output/asif_card_fullname_20261110`. Never attach older CARD
  links by numeric KL ID. Unmatched or ambiguous histories are unknown for a
  registry-confirmed outcome, not surviving firms.
- I1 is fixed from the 2005 pollution register: COD-only industries
  `{13,14,15,27}`, SO2-only `{25,31,32,33}`, both-high `{22,26,28}`, and all
  other supported manufacturing industries are the neither-high reference.
- City treatments remain the two continuous 11th-FYP reduction targets, divided
  by ten for interpretation as a 10-percentage-point target difference. Preserve
  their signed raw values in the main replication; do not trim, bin or transform
  them in response to estimates or pretrend tests.
- Main policy period is 2001–2009 with `Post = 1(year >= 2006)`. Later ASIF years
  are used for presence/exit verification, not as additional 11th-FYP outcome
  years. CESD remains a separate firm panel; no unverified ASIF–CESD firm merge.
- The primary registry-confirmed exit endpoint now includes normalized status
  equal to either `注销` or `吊销`. Preserve separate `注销`-only and `吊销`-only
  outcomes so deregistration and administrative revocation are not conflated in
  interpretation. Do not classify statuses by an unrestricted substring match;
  publish the exact status dictionary used by the run.

## Why a new versioned pipeline is required

The historical `scripts/R/00_master.R` is hard-coded to the old C-drive project,
reads `Data/ASIF0109.dta`, and stops before the October workflows. The current
Stata master also estimates from that old cleaned sample. The November 10 ASIF
file retains raw Chinese business fields plus new identity metadata rather than
the old standardized/deflated analysis columns. Therefore, running either old
master would not be a latest-data rerun.

Create a new relative-path R entry point and modular scripts under `scripts/R/`,
with private derived panels under `Data/derived/i1_latest_asif_20261110/` and all
public results under `output/i1_latest_20261110/`. Never overwrite
`analysis_sample.rds`, the October outputs, or `output/exit_KL_20261105`.

## Phase 1: input validation and provenance

1. Run the ASIF–CARD master in validation mode only. Do not execute Stage 1 or
   Stage 2 matching and do not use `-ExecuteMatching`.
2. Bind the accepted paths, SHA-256 values, row/history counts, schema, target
   register, pollution register, deflators, geography and industry crosswalks in
   a machine-readable run manifest.
3. Assert source immutability before and after the run. Record software/package
   versions and use relative paths; never install packages from the analysis
   script.
4. Save a source-variable dictionary mapping every used Chinese ASIF field to a
   standardized analysis name, unit and construction. Preserve `record_id`,
   original field names and raw values in the derived data lineage.

**Gate 1:** exact accepted counts and checksums, unique `record_id`, unique
`kl_firm_id × year` in the analysis panel, and successful pairing to current CARD.

## Phase 2: rebuild analysis-ready panels

### ASIF intensive-margin panel

1. Read only required columns from the 16 GB source. Standardize employment,
   output, sales, value added, profits, assets, fixed assets, depreciation,
   investment-related cash-flow fields, ownership, establishment date, geography
   and industry fields.
2. Restrict outcome construction to 2001–2009 manufacturing. Apply the verified
   end-2005 geography crosswalk, including the county-specific Liuzhou/Laibin
   split; preserve original codes and unresolved cases.
3. Adapt the verified 1994-to-2002 industry harmonization to the current raw
   records. Do not copy old row-level decisions by position or old firm ID.
   Recompute evidence on current `record_id`; unresolved assignments remain
   explicit. Then construct the fixed I1 S/C/B/N groups from `pollution.dta`.
4. Merge city targets and deflators with uniqueness and province/city consistency
   assertions. Recompute real outcomes rather than carrying old derived values.
   The accepted source has a structural 2004 gap in both gross-output fields.
   Preserve this as missing—do not substitute sales or constant-price output.
   For the cleaning-rule replication only, retain the 2004 firm-year when testing
   continuity and let each regression apply outcome-specific complete cases.
5. Produce two clearly separated samples:
   - **Replication sample:** reproduces the old cleaning/stayer rules as closely
     as the current fields permit, solely as a current-data specification.
   - **Preferred observed-firm sample:** drops verified city/two-digit-industry
     movers but does not require post-2006 survival or post-treatment financial
     completeness. It estimates intensive-margin outcomes only while observed;
     exit is handled in the separate risk panel.
6. Report every restriction in a firm-year/firm/city/industry flow table. Never
   select a sample using coefficient significance or pretrend p-values.

### Investment and capital measurement gate

Investment was skipped by the historical master, and the legacy `i&k9809.do`
uses interpolation and three competing definitions. Before any investment
regression:

1. Reproduce the legacy definitions as diagnostics on current IDs, but do not
   silently adopt their gap interpolation or one-firm exception.
2. Compare gross changes in original fixed assets, depreciation-adjusted/net
   investment, production-use fixed assets, average net fixed assets, reported
   long-term investment and available investment cash-flow fields.
3. Require consecutive-year observations for change measures; treat gaps as
   missing in the primary definition. Deflate with the documented investment
   price index and report negative/zero/missing rates and accounting checks.
4. Freeze a primary investment definition from measurement validity, not from
   regression results. The Gate 2 audit freezes the primary measure as the
   consecutive-year change in reported original fixed assets, deflated by the
   investment price index, plus its ratio to positive lagged real fixed capital.
   Report the signed level with `asinh()`. The legacy change-minus-depreciation,
   net-book change, and net-book change plus current depreciation are robustness
   measures. These asset-change fields have defensible support only for
   2002–2007, so the primary investment event study uses 2005 as reference with
   leads 2002–2004 and lags 2006–2007. Do not impute 2008–2009 asset values or
   present unavailable post-3/post-4 investment coefficients.

### CESD pollution panel

Reuse the separately verified CESD source and harmonization logic, rebuilding
only what is required to align with this run's I1 definition, target scale,
geography, years and mover rule. Retain CESD's own firm identifier. Keep literal
zeros distinct from missing readings and preserve both the base and zero-to-
missing sensitivity panels.

### Exit panel

Rebuild the historical transition workflow on the current ASIF/CARD pair without
using the November 5 estimates as a comparison benchmark. Incumbents are firms
observed in 2001–2005. Risk transitions enter 2002–2009; 2011–2013 full-panel
presence can refute an apparent disappearance. Check later presence across
histories sharing a CARD entity and handle gaps and the missing 2010 year
explicitly. Reapply existing geography, industry and mover rules without freezing
industry. Outcomes are ASIF disappearance and registry-confirmed administrative
exit within one through five calendar years. The primary registry outcome
qualifies a normalized status equal to either `注销` or `吊销`; also construct the
two component outcomes separately. Ambiguous/unmatched registry cases remain
unknown for registry-confirmed outcomes.

**Gate 2:** present the variable dictionary, measurement diagnostics, current
I1 industry membership, target support, unmatched geography/industry counts and
all sample flows before estimation. Regression begins only after these artifacts
pass deterministic checks.

## Phase 3: predeclared I1 regressions

### Common joint-target specification

For each outcome, estimate the six-term model on S, C, B and N industries:

`SO2 target × Post × {S,C,B}` and `COD target × Post × {S,C,B}`,

with N omitted. Include city-by-year, two-digit-industry-by-year and
city-by-industry fixed effects, and cluster by city using the established
small-sample correction. Save exact estimation-row membership and dropped-term
diagnostics. This is the primary replication specification; a firm-fixed-effect
version is secondary and must be labelled as a different estimand/specification.

### Outcome blocks

1. **ASIF production and firm behavior:** log employment, log real output, log
   real sales, real operating profit, real value added, real fixed capital and
   the frozen investment measures. Use outcome-specific samples but identical
   rows across nested specifications of a given outcome.
2. **CESD pollution behavior:** pollutant-specific emissions, emission intensity,
   generation/removal measures and facility indicators. Follow the established
   log-OLS presentation for positive continuous measures and level/percentage-
   point presentation for shares/indicators; keep PPML levels as a substantive
   robustness check where convergence/support permits.
3. **Exit:** linear-probability six-term and four-term models for ASIF
   disappearance and the one-to-five-year CARD-confirmed outcomes, scaled to
   percentage points. The four-term restriction retains `SO2×S`, `SO2×B`,
   `COD×C` and `COD×B`, omitting the two cross-pollutant exclusive-group paths
   `SO2×C` and `COD×S`. Estimate the static and event-study versions of both
   models on identical outcome/window samples, save the two omitted-path Wald
   test from the six-term model, and report the combined `{注销, 吊销}` endpoint
   alongside its two status components. Keep a common estimation sample for
   window comparisons and report match-selection coverage separately.

### Dynamic diagnostics

Replace each Post interaction with target-by-group-by-year terms, omit 2005, and
use actual available years. Test all pre-2006 leads jointly, then pollutant-level
and path-level lead families. Report raw and Holm-adjusted p-values, coefficient
paths and pointwise city-clustered 95% intervals. Do not alter trimming, groups,
outcomes or samples to make pretrends pass. Rejection downgrades causal language;
non-rejection does not establish parallel trends.

## Phase 4: prespecified robustness

1. Rerun the established one-component ladder as a transparent sensitivity
   analysis, clearly identifying sample changes. For exit, the four-term model
   is a required co-primary specification rather than an optional comparison.
2. Keep signed raw targets as primary. Predeclare target trimming, administrative-
   type restriction, alternative clustering, firm fixed effects and alternative
   investment definitions as robustness checks, never model-selection devices.
3. I3 remains out of scope for this stage. Its code paths may be parameterized
   for later use, but no I3 estimates should be generated or reported now.

## Phase 5: outputs, review and verification

- Save every processed panel, model, sample-membership object, table and plotting
  object as RDS; export accessible CSV plus HTML/TeX tables and PNG/PDF figures.
- Produce one technical HTML report with data lineage, sample flow, measurement
  decisions, model definitions, results and interpretation limits. Slides/paper
  are not updated until the empirical release passes review.
- Add fail-fast tests for identities, joins, group partitions, target scaling,
  outcome transformations, event timing, fixed-effect support, model convergence,
  restriction rank, sample equality and report links.
- Run the project `review-r` protocol on every new/modified R script, address all
  Critical/High issues, and run independent numerical/readback verification.
- Render and visually inspect the report/representative figures. Require a final
  project quality score of at least 80/100; target 90 for a research release.
- Confirm all accepted source hashes and all historical output inventories are
  unchanged at handoff.

## Planned deliverables

- `scripts/R/90_i1_latest_master.R` plus modular audit, construction,
  estimation, presentation and verification scripts.
- `Data/derived/i1_latest_asif_20261110/` for private derived panels and exact
  estimation-row membership.
- `output/i1_latest_20261110/` for manifests, diagnostics, models, tables,
  figures and the technical report.
- `quality_reports/session_logs/2026-11-10_I1_full_rerun_latest_ASIF.md` and an
  R review report.

## Approval boundary

Approval of this plan authorizes analysis-data construction and the stated I1
regressions. It does not authorize rerunning ASIF–CARD matching, changing accepted
firm identities or CARD links, overwriting historical releases, estimating I3,
comparing results to historical October/November releases, or updating the
paper/slides.
