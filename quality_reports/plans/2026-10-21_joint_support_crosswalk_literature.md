# Joint target support, industry crosswalk, and replication specifications

Date: 2026-10-21

## Scope

Establish descriptive identification support and document reproducible exposure
definitions and published specifications. Do not estimate firm-outcome effects
or select definitions using their significance or pretrend tests.

## Sequence

1. Inspect raw target, pollution, industry, and analysis-sample schemas and
   provenance. Check uniqueness, missingness, units, dates, and merge coverage.
2. Build a standalone R diagnostic script with city-weighted target summaries,
   joint target regimes, within-province support, industry crosswalks, group
   counts, and fixed-effect-residualized treatment-rank diagnostics.
3. Verify a bounded set of empirical 11th FYP studies and relevant regulatory
   documents against primary sources. Extract exact treatment definitions,
   comparisons, fixed effects, controls, and replication gaps.
4. Run the script, save reusable CSV/RDS tables and PNG/PDF figures, and create
   a readable local report with source references and explicit limitations.
5. Obtain the R review required by the data-analysis skill, resolve substantive
   issues, and verify generated figures and table identities.

## Choices fixed before inspecting outcome estimates

- Keep raw data unchanged and retain signed targets in the main diagnostic.
- Use one record per city for target quantiles and one per industry for exposure
  quantiles. Ties must remain together; missing exposure never means neither.
- Report national and provincial medians, quartile extremes, signed target bins,
  zero floors, and illustrative fixed trims as distinct diagnostic variants.
- Report stored I1/I3 classifications separately from newly calculated cuts.
- Distinguish verified pre-policy source definitions from inherited lists and
  post-policy regulatory documents.
- Preserve legacy scripts and results; the diagnostics form a new starting point.

## Expected deliverables

- `scripts/R/17_joint_design_diagnostics.R`.
- `output/joint_design/` tables, reusable objects, figures, and HTML overview.
- `quality_reports/lit_review_joint_target_replication.md` and source ledger.
- Verified bibliography additions and a dated session log.

## Workflow

The session is in developer-controlled Default mode; this written plan records
the required plan-first step. Delegate only the R review explicitly required
by the data-analysis skill; conduct data work and literature extraction locally.

## Execution record

- Input audit, descriptive script, crosswalk, support tables, figures and
  literature register implemented. No raw files or old analysis scripts changed.
- Primary-source extraction verified the main Liao–Zhang and Shi–Xu benchmarks,
  the Fan et al. working-paper specification, and the Wang–Xu equation.
  Partial-access papers and version differences remain explicitly flagged.
- Successful standalone runs and independent accounting/Gram-matrix checks.
- Independent R review completed on retry: 92/100, no Critical/High findings;
  two Medium issues fixed and outputs regenerated. See the dated session log
  and review report for acceptance checks and limitations.
- Final estimation is outside this task. Missing target provenance and
  historical concordance are substantive next-stage dependencies.
