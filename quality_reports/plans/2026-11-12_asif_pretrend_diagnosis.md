# ASIF pretrend diagnosis plan

## Question

Why do the October ASIF event studies—especially log real output—appear to
have better pretrends than the strict latest-ASIF restricted model, and which
changes could improve identification without selecting specifications for a
larger p-value?

## Steps

1. Recover the October and current strict-ASIF log-output event coefficients,
   joint lead tests, model definitions, and estimation-sample counts.
2. Separate changes due to data/matching and strict cleaning from changes due
   to the full-six versus restricted-four parameterization.
3. Diagnose which pollutant/path/year leads drive the rejection and whether
   the apparent difference is coefficient magnitude, precision, or both.
4. Evaluate only pre-specified, substantively defensible remedies: common
   sample decompositions, alternative pre-period windows, detrending or
   baseline controls fixed before treatment, and narrower treatment/control
   contrasts already motivated by the industry ladder.
5. Recommend a transparent sequence of diagnostic regressions and state which
   approaches should not be used as the headline specification.

## Deliverable

A concise evidence-based recommendation. No regression will be promoted or
replaced merely because its pretrend p-value is larger.

## Completion status

Completed on 2026-11-12. Four authenticated saved log-output event models were
decomposed without refitting. The final artifacts are in
`output/i1_latest_20261110/asif_pretrend_diagnosis_20261112/report/`.
Independent R review approved the final script after exact schema, inference,
sample/design, and transactional-publication guards were added.
