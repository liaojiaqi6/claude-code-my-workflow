# Plan: I1 industry ladders, six/four event studies, and exit windows

Date: 2026-11-11 (Asia/Shanghai)

Status: completed and verified on 2026-11-11.

## Objective

Extend the verified November 10 I1 release with transparent industry-comparison
ladders for ASIF production/investment and CESD pollution behavior; complete the
full-six versus restricted-four event-study comparison for ASIF and CESD; and
present confirmation-window comparisons for the combined and component exit
outcomes. Preserve the accepted data, existing 114-model release, and original
technical report as immutable inputs.

## Fixed inputs and common design

- Read only the verified Gate 2 panels and current regression release under
  `Data/derived/i1_latest_asif_20261110/` and
  `output/i1_latest_20261110/results/`.
- I1 groups remain: SO2-only `S`, COD-only `C`, both-high `B`, and neither-high
  `N`. `N` is a relative-exposure reference, not an unregulated sector.
- Keep signed city SO2 and COD targets divided by ten, `Post = 1(year >= 2006)`,
  the 2005 event-study reference, city-by-year, two-digit-industry-by-year and
  city-by-industry fixed effects, city clustering, and the frozen small-sample
  correction.
- Use outcome-specific complete cases. Preserve the structural 2004 gross-output
  gap and the frozen investment definitions; do not impute missing values.
- Do not alter target support, trim tails, change I1 membership, rerun matching,
  estimate I3, or choose specifications/windows from statistical significance.

## Part A: industry-comparison ladder

Estimate separate SO2 and COD arms at the first three stages. Each model contains
one target-by-Post-by-focal-group interaction; the comparison population changes
only as declared below.

### SO2 ladder

1. **Broad:** all `S+B+C+N` industries; treated `S+B`, controls `C+N`.
2. **Remove other-only controls:** retain `S+B+N`; treated `S+B`, control `N`.
3. **Remove both-high treated industries:** retain `S+N`; treated `S`, control `N`.
4. **All-group joint models:** on `S+C+B+N`, compare the existing full six-term
   model with the restricted four-term model retaining `SO2×S`, `SO2×B`,
   `COD×C`, and `COD×B`.

### COD ladder

1. **Broad:** all `C+B+S+N` industries; treated `C+B`, controls `S+N`.
2. **Remove other-only controls:** retain `C+B+N`; treated `C+B`, control `N`.
3. **Remove both-high treated industries:** retain `C+N`; treated `C`, control `N`.
4. **All-group joint models:** the same existing full six-term and restricted
   four-term comparison used in the SO2 ladder.

Stages 1→2 and 2→3 change the industry population and the fixed-effect weighting.
Coefficient changes are therefore descriptive changes in estimands, not estimates
of omitted-variable bias. Stage 4 separates group-specific slopes and must not be
plotted as though it were the same pooled coefficient as stages 1–3. Report its
retained path coefficients separately and test equality of both-high and exclusive
slopes in the full model.

## Part B: datasets and outcomes

### ASIF primary ladder

Use the preferred observed-nonmover panel for all nine outcomes:

- log employment, real output, and real sales;
- asinh real profit and real value added;
- log real fixed capital;
- asinh real investment;
- winsorized and raw consecutive-year investment rates.

The existing current-data replication sample remains an appendix benchmark, not
the ladder's primary sample, because it excludes investment outcomes and imposes
survival/continuity rules that change the estimand.

### CESD primary ladder

Use the base CESD panel for the ten OLS behavior outcomes:

- log COD/SO2 emissions and intensities;
- asinh COD/SO2 generation;
- COD/SO2 removal shares;
- wastewater and exhaust-gas facility indicators.

As a static appendix, apply the same ladder to the four zero-to-missing log
outcomes and the two PPML emission-level outcomes. Do not add PPML or
zero-to-missing event studies in this extension; the dynamic comparison remains
the ten main CESD outcomes, avoiding a new estimator/sample dimension not
requested by the user.

## Part C: full-six and restricted-four event studies

For ASIF, CESD, and EXIT:

1. Replace Post interactions with target-by-I1-group-by-year interactions and
   omit 2005. Use only years actually supported by each outcome.
2. Reuse the sealed full-six event studies read-only: 9 ASIF, 10 CESD, and 16
   EXIT models.
3. Estimate new restricted-four static and event models for the 9 ASIF and 10
   main CESD outcomes. The four retained paths are `SO2×S`, `SO2×B`, `COD×C`,
   and `COD×B`; `SO2×C` and `COD×S` are imposed at zero in every year.
4. Reuse the 16 existing EXIT restricted-four static/event models. Do not refit
   them unless the readback verifier fails.
5. Require exact full-six/four estimation-row equality for each OLS
   dataset/outcome. Compare retained coefficients and confidence intervals;
   report the unrestricted Wald test that all omitted cross-path coefficients
   are jointly zero, both statically and dynamically.
6. Report all-lead, pollutant-lead and path-lead joint tests with raw and
   prespecified Holm-adjusted p-values. A full-versus-four change is not evidence
   that the restriction is correct; a non-rejected restriction is not proof of
   equivalence.

## Part D: EXIT confirmation-window comparisons

Use the already estimated one- through five-year outcomes for:

- combined administrative exit (`注销` or `吊销`);
- `注销` only;
- `吊销` only.

ASIF disappearance has no registry confirmation window and will appear only as
a separate benchmark.

The preflight verifies exact W1–W5 sample equality within status component,
six/four specification, and static/event form. Therefore no new EXIT regression
is planned. The comparison output will:

1. Show event counts, rates, and the share of five-year events captured at W1–W5;
   verify that outcomes are nested within each component.
2. Plot every static path coefficient and 95% CI against confirmation window,
   separately for combined, `注销`, and `吊销`, with six- and four-term results
   clearly distinguished.
3. Tabulate all-lead and path-level pretrend tests by window and specification,
   including Holm adjustments.
4. Provide expandable event-study figures for W1–W5 and side-by-side full-six/
   restricted-four views for retained paths.
5. Report point-estimate changes from W5 descriptively. Do not infer that two
   coefficients differ merely because one is significant and the other is not;
   no cross-window difference test will be claimed without a joint covariance
   estimator.

## Model inventory

Existing sealed models reused read-only:

- full-six static/event: 9 ASIF + 10 CESD main outcomes;
- full-six CESD static robustness: 4 zero-to-missing OLS + 2 PPML outcomes;
- EXIT: 16 outcomes × six/four × static/event = 64 models.

New primary models:

- ASIF: 9 outcomes × (6 ladder-arm static models + restricted-four static +
  restricted-four event) = **72**;
- CESD main: 10 outcomes × the same eight models = **80**.

New CESD static appendix:

- 6 outcome/estimator/sample combinations × (6 ladder-arm models +
  restricted-four static) = **42**.

Total planned new fits: **194**. No new EXIT fit is planned. Model IDs will
encode dataset, sample, outcome, estimator, ladder stage, pollutant arm, and
static/event form. Every fitted object, compact coefficient table, covariance,
actual row ID list, warning ledger, and design metadata will be saved as RDS.

## Inference and comparison families

- Keep raw p-values for every coefficient and joint test.
- Apply Holm correction within predeclared dataset/sample/estimator/model-form
  families, separately for ladder coefficients, full-six coefficients,
  restricted-four coefficients, and each joint-test family.
- Report finite-city-cluster Wald F tests for:
  - all retained slopes jointly zero;
  - both-high equals exclusive slope (`SO2_B=SO2_S`, `COD_B=COD_C`);
  - omitted cross paths zero in the full model;
  - all pre-policy leads, pollutant leads, and path leads.
- Save residualized-design rank/conditioning diagnostics and fixed-effect row
  losses. PPML perfect-fit removals will be reported explicitly; exact six/four
  row equality is a primary OLS contract and a checked diagnostic, not an
  assumption, for PPML.

## Implementation and outputs

Create a versioned add-on without modifying the sealed November 10 release:

- `scripts/R/97_i1_latest_ladder_estimate.R` — model plan, estimation, atomic
  per-model cache and compact records;
- `scripts/R/98_i1_latest_ladder_verify.R` — independent hashes, exact model/file
  inventory, sample contracts, restriction tests and window nesting checks;
- `scripts/R/99_i1_latest_ladder_report.R` — publication tables, PNG/PDF figures,
  and an offline consolidated extension report;
- `output/i1_latest_20261110/ladder_events_windows/` — models, samples, tables,
  figures, manifests and report.

The report will contain:

- SO2 and COD ladder coefficient/CI panels for ASIF and CESD;
- full-six versus four-term static and event-study panels;
- ASIF production versus investment sections;
- CESD emissions, intensity, generation/removal and facility sections;
- EXIT confirmation-window coefficient, event-count and pretrend comparisons;
- complete machine-readable CSV/RDS tables and downloadable PNG/PDF figures.

## Quality gates before presentation

1. Re-run the Gate 2 and 114-model read-only verifiers before estimation.
2. Review scripts 97–99 with the project R-review protocol before any fit; close
   all Critical/High issues.
3. Assert the exact 194-model schedule, unique IDs, input/code/runtime hashes,
   atomic model writes and resumability.
4. Verify all OLS six/four actual-row equality, ladder group membership, target
   scaling, event reference, model rank, convergence, warning ledger, W1–W5
   nesting and exact existing EXIT sample equality.
5. Independently read back all published artifacts and hashes; render and inspect
   representative figures and the HTML report.
6. Require a final quality score of at least 80/100, targeting 90/100.

## Approval boundary

Approval authorizes only this I1 add-on using the verified panels and models. It
does not authorize changes to ASIF–CARD matching, accepted firm identities,
upstream data, I1 classification, the sealed November 10 release, I3 estimation,
historical-result comparisons, or paper/slide updates.

## Completion record

- The approved 194-model schedule was estimated and independently verified.
- The signed report contains 35 event-study panels and 114 hashed artifacts.
- Exact administrative exit uses normalized status `注销` or `吊销`; component
  results retain separate cancellation and revocation outcomes for W1–W5.
- Four ladder figures, representative event studies, and exit-window figures
  passed visual inspection after a two-column facet-layout correction.
- R review gates passed in Rounds 2–4; the final report-only layout change did
  not alter scientific or results logic.
- No matching, I1 classification, I3, paper, slide, or historical-comparison
  input was changed.
