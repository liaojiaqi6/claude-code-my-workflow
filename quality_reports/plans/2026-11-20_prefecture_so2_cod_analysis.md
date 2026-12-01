# Plan: prefecture-level SO2/COD economic-outcome analysis

Date: 2026-11-20

## Objective

Start the prefecture-level analysis proposed in
`quality_reports/research_ideation_prefecture_so2_cod.md` by completing the
priority-1 feasibility gate: identify and audit a whole-prefecture economic
panel, merge the 11th Five-Year Plan SO2 and COD targets without altering the
source register, and establish whether the estimation sample has usable joint
within-province target variation.

## Scope and safeguards

- Work only in new prefecture-specific scripts, `output/prefecture_so2_cod/`,
  and task-specific quality reports.
- Treat `Data/Target_11FYP.dta` as the target source; preserve missing, zero,
  and negative target values as distinct states.
- Use end-2005 prefecture geography and the existing audited geography assets.
  Do not infer historical boundary comparability from code relabeling alone.
- Require whole-prefecture (全市) outcome definitions and explicit unit/vintage
  metadata. Do not silently mix 市辖区 with 全市 series.
- Do not estimate the static or event-study outcome models unless the data and
  support gates pass. A feasibility report is a valid terminal result for this
  first stage.
- Preserve all unrelated dirty-worktree changes.

## Work phases

1. **Inventory and schema audit**
   - Locate candidate prefecture GDP, sector value-added, employment, price,
     and population files already present in the repository or local data
     directories in scope.
   - Record format, years, geography identifiers, coverage concept, units,
     vintages, duplicates, missingness, and provenance.

2. **Reproducible preflight script**
   - Add a descriptive R script under `scripts/R/` with a fixed seed, relative
     paths, explicit assertions, and task-local output directories.
   - Export all computed objects with `saveRDS()` and diagnostic tables as CSV.
   - Fail closed when no admissible whole-prefecture outcome panel is found.

3. **Target and merge audit**
   - Reuse the audited end-2005 jurisdiction reference and target register.
   - Verify one row per prefecture-year, target uniqueness, merge status,
     boundary flags, and outcome coverage for 2001-2010 where available.

4. **Support gate**
   - On the admissible economic-outcome sample, calculate raw and
     within-province target correlations, residual variation, high/low joint
     regimes, province support, and leverage/influence diagnostics.
   - State whether separate conditional SO2 and COD slopes are supported or
     whether only policy-package contrasts are defensible.

5. **Conditional estimation**
   - Only after the gate passes, fit SO2-only, COD-only, and joint continuous
     specifications on identical rows with city and province-year fixed
     effects, clustered prefecture inference, and documented baseline controls
     interacted with year.
   - Fit the joint event study with 2005 as reference, inspect anticipation,
     and report target-specific and joint lead tests. Keep 2006-2010 as the
     policy window and do not extend the post indicator into the next plan.

6. **Verification and review**
   - Run the script from the repository root, inspect all assertions and output
     manifests, and verify that source files are unchanged.
   - Run the R reviewer on the new script and resolve Critical/High findings.
   - Run the repository quality score when a paper or presentation source is
     changed; otherwise document why that gate is not applicable.

## Initial deliverables

- `scripts/R/prefecture_so2_cod_preflight.R`
- `output/prefecture_so2_cod/` containing inventory, coverage, merge, support,
  and serialized audit objects
- `quality_reports/prefecture_so2_cod_preflight_20261120.md`

## Completion criterion for this turn

The first-stage preflight runs reproducibly and ends with an evidence-based
`PASS`, `CONDITIONAL`, or `BLOCKED` decision. Regression estimates are produced
only if the panel and support gates pass.
