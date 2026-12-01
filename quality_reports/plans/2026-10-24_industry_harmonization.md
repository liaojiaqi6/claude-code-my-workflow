# Industry harmonization implementation plan

## Authorization and scope

User approves validating the 1994-to-2002 industry correspondence, resolving
ambiguous splits with firm activity evidence, deriving consistent two-digit
codes and S/C/B/N groups, and reapplying unchanged mover-exclusion rules.
No industry freezing, new regression specifications, raw-data replacement,
or slide refresh. Official-source provenance is accepted; code-vintage and
classification consistency still require verification.

## Plan

1. Validate official detailed industry correspondence and industry definitions.
   Preserve sources and explicit evidence for each adopted rule.
2. Inspect firm activity/code/name histories in ASIF and CESD without presuming
   that old labels or stable numeric codes alone determine vintage.
3. Implement deterministic, auditable harmonization. Preserve source fields,
   flag unresolved cases, and never force a guessed destination.
4. Account for ASIF industry-deflator dependencies. Rebuild new versioned
   geography-consistent panels only to the extent supported by source data.
5. Reapply existing dataset-specific city/industry mover filters; do not freeze
   firms' industries. Regenerate I1/I3 groups using the unchanged 2005 register.
6. Verify source immutability, crosswalk uniqueness/coverage, group construction,
   target assignment, sample flow and outcome consistency. Run focused synthetic
   tests and independent R/source reviews. Document remaining uncertainties.

## Parallel audit assignments

- ASIF: activity evidence available for ambiguous cross-sector source codes.
- CESD: vintage diagnostics and feasible evidence-based resolution rules.
- ASIF: deflator and real-outcome rebuild requirements and recoverable inputs.
- Integration: exact current geography-panel and mover-filter order/contracts.

Main agent owns official correspondence validation, implementation integration,
tests, versioned rebuild, final verification and handoff.

## Status

Completed within the evidence-supported conservative-candidate scope. Reference
validation, mixed-vintage investigation, activity review, separate panel rebuild,
source review and independent verification are complete. The code review passes
100/100, the synthetic suite passes 61 checks with 18 independent closure checks,
and the final independent verifier passes 2,077 of 2,077 assertions. All 97 bound
consumed/protected files are unchanged. Candidate manifest MD5:
`e1916f57f77e386e665a71bca51aafa5`.

The candidate is `Data/derived/industry_2002_20261024/`: ASIF 840,769 firm-years /
120,911 firms; CESD base and zero-missing 277,932 firm-years / 42,764 firms.
Both cover 305 target cities. CESD early ambiguity and exceptional ASIF
material/process cases remain unresolved and flagged; no industry freeze,
regression, canonical-panel replacement or slide refresh is introduced.

The bounded ASIF build uses the current cleaned starting sample and recomputes
real values from its saved nominal values using the existing price-key convention.
It does not recover upstream cleaning losses or re-winsorize raw data. The first
unverified candidate is retained recoverably in the private work directory after
three final activity-description holds were reviewed.
