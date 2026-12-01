# COD ladder event studies and ASIF sample-construction bridge

## Objective

First estimate COD-specific industry-ladder event studies on the verified
strict ASIF panel. Then isolate how nested sample-construction rules change the
pre-policy coefficients, without choosing a specification because it produces
the largest pretrend p-value.

## Phase 1: COD ladder event studies

### Primary outcomes

1. Log real output — the outcome motivating the diagnosis.
2. Log real sales — a validation outcome unaffected by the 2004 gross-output
   reconstruction and currently showing a similar COD pretrend problem.

### Specifications

All use the current strict panel, COD target per 10 percentage points, 2005 as
the omitted year, city-clustered inference, and city×year, industry×year, and
city×industry fixed effects.

1. Broad: `C+B` versus `S+N`.
2. Remove other-only controls: `C+B` versus `N`.
3. Remove both-high treated industries: `C` versus `N`.
4. Full six-term joint model — reuse the verified stored event model.
5. Restricted four-term joint model — reuse the verified stored event model.

Stages 1–3 contain one COD-target-by-treated event path. Stage 4 models retain
their existing separate paths and identical Six/Four rows. The three new
ladder specifications yield six new event regressions; four existing joint
models are read-only comparison inputs.

### Tests and presentation

- Joint zero test of all 2001–2004 leads for each specification.
- Separate early-lead (2001–2003) and 2004 tests.
- Event coefficients and finite-cluster 95% confidence intervals.
- A two-outcome ladder ordered broad, remove other-only, remove both-high,
  full six-term, restricted four-term.
- Raw p-values are the primary cross-specification diagnostic; Holm-adjusted
  values are reported within predeclared families but will not select a model.

## Phase 2: isolate sample-construction effects

Use the current accepted full-name ASIF base so firm identity and linkage are
held fixed. Construct the following nested samples in the documented order:

1. Current-identity October-style eligibility: 2001–2009 analysis years,
   observed nonmovers, known I1 industry, finite COD target and outcome.
2. Add first observed year no later than 2004 and last year at least 2007.
3. Add finite core variables and the approved 2004 output construction, then
   employment at least 30.
4. Add the accounting-consistency restrictions.
5. Add at least four retained observations and no within-span gaps — the
   verified strict endpoint.

At every stage, record rows, firms, cities, I1 composition, year composition,
and pre/post shares. Estimate the three COD ladder event models for log output
and log sales at every stage. Also estimate the restricted four-term benchmark
at every stage so the existing failure can be traced under a fixed joint-model
parameterization.

### Separating membership from transformations

- Membership bridge: use a single documented outcome construction and fixed
  winsorization cutpoints from the broad current-identity bridge sample across
  all nested stages.
- Endpoint replication: separately verify that the final strict stage using
  its accepted transformations reproduces the sealed strict results exactly.
- Do not treat the historical October and current identity systems as a paired
  firm comparison; the historical estimates remain contextual endpoints.

## Outputs

- Versioned R scripts under `scripts/R/`.
- RDS and CSV tables for model plans, sample flow, coefficients, lead tests,
  and sample contracts.
- PNG/PDF event-study and sample-bridge figures.
- One HTML diagnostic report, preserving all earlier releases.
- Authenticated input/output manifest and transactional publication.

## Quality gates

- Pre-estimation model-plan and exact sample-rule assertions.
- Exact reproduction of the sealed full-six/four strict models.
- Independent R review before results are presented.
- Visual inspection of all primary figures.
- No preferred specification selected solely from pretrend significance.

## Completion status -- 2026-11-12

Completed. Phase 1, Phase 2, and the standalone report are published under
`output/i1_latest_20261110/asif_cod_ladder_events_20261112/`. Independent R
review approved all three scripts. Exact samples, manifests, tables, PNG/PDF
figures, the HTML report, and the session/quality documentation are retained.
