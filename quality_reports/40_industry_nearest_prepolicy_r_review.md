# R Code Review: 40_prepare_industry_nearest_prepolicy.R

**Date:** 2026-10-26  
**Reviewer:** r-reviewer agent  
**Scope:** `industry_nearest_prepolicy.R`, `test_industry_nearest_prepolicy.R`,
`40_prepare_industry_nearest_prepolicy.R`, and
`41_verify_industry_nearest_prepolicy.R`. Comparison: script 37 and the directly
used assignment/measurement helpers. Applicable standards:
`.claude/rules/r-code-conventions.md`, as directed because the `.Codex` copy is absent.

## Summary

- **Total open issues:** 1
- **Critical:** 0
- **High:** 0
- **Medium:** 0
- **Low:** 1 — optional helper-argument hardening; no effect on the current builder
- **Final focused review score:** **95/100 — PASS**, exceeding the required 80.
  This is a reviewer assessment, not an automated quality-score result.

**Both High findings are closed on the current verifier.** The targeted closure
tests accepted seven valid synthetic fixtures and rejected all **82 intentional
corruptions**. The normalization and empty-donor edge failures are also fixed.
Two-digit-only candidate diagnostics are the explicitly accepted scope; no claim
of within-division candidate compatibility is made.

The strengthened real-data verification artifact reports
`PASS_IMPLEMENTATION_CONDITIONAL_ON_CONTINUITY_ASSUMPTION`: **1,292 assertions
passed**, with no models run, finished **2026-10-26 09:46:37 UTC**. This reviewer
read that artifact and confirmed that its recorded verifier hash and candidate
manifest hash match the current files. The generated report records 37 helper
checks and 3,888 protected files matching their pre-run hashes. The superseded
1,152-assertion result is not the basis of this final sign-off.

Producer, helper and supplied test hashes are unchanged from the preceding
review after the narrow owner-lock patch. The prior 37-check result and exhaustive
donor oracle remain applicable; a full donor-grid rerun was unnecessary. This
reviewer executed only synthetic tests and read the aggregate verification
artifact, without running production entry points or changing source/data.

## Closure of prior findings

| Prior finding | Final status | Current evidence |
|---------------|--------------|------------------|
| **High: added rows' policy timing and ASIF regressors unchecked** | **Closed** | Script 41:293 checks every row's `Post`; lines 301–343 reconstruct year centering, group flags, factor values, nine year dummies, all four static and 36 event interactions. All 64 separate ASIF field corruptions were rejected. CESD base/zero timing corruptions were rejected too. |
| **High: candidate exhaustiveness trusted from stored decisions** | **Closed** | Script 41:194 binds `candidate_set_exhaustive` directly to original assignments; line 205 computes expected conflicts from the original flag. Both downgraded exhaustiveness plus suppressed conflict, and suppressed conflict alone, were rejected. |
| Medium: detailed candidate conflicts below two digits not flagged | **Accepted scope; not open** | The delivered diagnostics are explicitly labeled as two-digit checks. Script 41:535 states that these flags do not audit disagreements within a division. Donor detail is still limited to the common supported resolution; this does not establish compatibility with every original detailed candidate. |
| Medium: source-code normalization differed from producer | **Closed** | Script 41:255 independently normalizes malformed/nonpositive/nonfinite/fractional codes. Eleven cases at all three code levels passed; deliberately retaining zero as a normalized code was rejected. |
| Medium: no-recipient/no-donor verification crashed | **Closed** | Script 41:211 supplies a typed empty donor schema. Both empty-ledger cases pass. Line 183 uses `setdiff()` for nonrecipients; a corrupted nonrecipient gap is rejected even when there are no recipients. |
| Low: fractional optional helper arguments bypass scope guard | **Open, nonblocking** | Builder uses the approved integer defaults. Future hardening is specified below. |

The earlier assignment-level donor/status/detail finding was already resolved
before this follow-up. Closure tests again independently changed donor year,
gap, count, imputation status, mapping status and detail level: all six changes
were rejected. No corrected High finding remains outstanding.

## Issues

### Issue 1: Fractional optional year arguments bypass the fixed-scope guard

- **File:** `scripts/R/industry_nearest_prepolicy.R:19`
- **Category:** Errors
- **Severity:** Low
- **Current:**
  ```r
  identical(as.integer(recipient_years), 2001:2002),
  identical(as.integer(donor_years), 2001:2005),
  ```
- **Evidence:** `recipient_years = c(2001.5, 2002.5)` passes validation but selects
  no recipients. `donor_years = 2001:2005 + 0.5` passes validation but selects
  no donors. The current builder supplies neither override and uses the locked
  integer defaults, so the actual candidate bundle is unaffected.
- **Proposed fix:** In a future helper revision, validate without truncating
  the supplied values, then canonicalize:
  ```r
  stopifnot(is.numeric(recipient_years), is.numeric(donor_years),
    identical(as.numeric(recipient_years), as.numeric(2001:2002)),
    identical(as.numeric(donor_years), as.numeric(2001:2005)))
  recipient_years <- 2001:2002
  donor_years <- 2001:2005
  ```
  Add rejection tests for both fractional arguments.
- **Rationale:** The validation should inspect the same scope values used for
  selection. This is the previously recorded Issue 6, retained as future
  hardening because the executed builder uses the approved integer defaults;
  it does not block this release.

## Focused closure tests

All tests evaluated the **current** script 41's extracted function definitions
against in-memory fixtures, with reads mocked. No actual builder or full
real-data verifier was executed by this reviewer.

| Test group | Valid fixtures | Corruptions rejected |
|------------|----------------|----------------------|
| Assignment and normalization | 4: exhaustive-conflict baseline, no recipients, no donors, normalized source codes | 10: two conflict suppressions, six donor/status/detail changes, nonrecipient metadata, incorrect normalized zero |
| ASIF added-row panel | 1: all four pollution groups across 2001–2009 | 64: `Post`, `year_c`, nine group flags, four factor values, nine year dummies, four static interactions, 36 event interactions |
| CESD added-row panels | 2: base and zero-to-missing, including zero/negative/missing/infinite measurements | 8: base and zero-panel timing, three period fields, two eligibility fields, preserved removal share |
| **Total** | **7 passed** | **82 rejected** |

The current CESD base and zero/missing fixtures passed **99 and 103 verifier
assertions**, respectively. A changed removal share after zero recoding fails,
confirming that the pre-recode share is preserved as intended.

Runtime: `C:/Program Files/R/R-4.5.2/bin/Rscript.exe --vanilla`, R 4.5.2,
data.table 1.18.2.1. Authorized elevated execution was used for installed-package
access. Startup locale warnings were nonfatal.

## Producer and pipeline assessment

| Contract | Review result |
|----------|---------------|
| Approved donor rule | Only unresolved 2001–2002 recipients; fixed original valid harmonized same-firm donors from 2001–2005; no cascading or postpolicy donors. |
| Ties and resolution | Conflicting nearest divisions remain unresolved; agreeing nearest donors retain only common detail. Known early and later assignments are preserved. |
| Synthetic helper evidence | 37 supplied checks passed. Independent exhaustive oracle passed 16,807 five-year histories, 117,649 synthetic rows and 4,802 recipients, including reversed order, coarse donors and excluded 2000/2006 records. Hashes confirm this prior evidence still applies. |
| ASIF selection | Matches script 37: original cleaned population → geography/target-key/industry joins → mover flags → finite targets. Repricing and interaction construction retain script 37's formulas. |
| CESD selection | Matches script 37: whole 2001–2009 history → invalid-assignment/mover exclusion → manufacturing → finite targets → pre/post support. Measurement and zero-to-missing definitions remain unchanged. |
| Shared builder helpers | Six parsed definitions match script 37 exactly: geography attachment, target checks, parent comparison, stage counts, aggregate export and assignment export. |
| Candidate disagreements | Exhaustive/nonexhaustive disagreement diagnostics are explicitly at two digits. They flag tension without blocking the approved donor rule. They do not certify an imputed assignment as a verified historical conversion. |
| Preserved outputs | Separate versioned destination, protected hashes, private assignments/decisions/donor RDS, aggregate tables and staged promotion; no regression or slide changes. |
| Owner-lock exception | Script 40 excludes only `Data/derived/industry_manual_review_20261026/~$industry_unresolved_manual_review.xlsx`, records it in `excluded_transient_owner_locks`, and retains actual workbook protection. No lock read/deletion or general exclusion is introduced. Acceptable. |

The continuity assumption, supplied CESD identifiers and inherited ASIF
price-series provenance remain documented substantive limitations. They are not
new implementation defects or reasons to reopen unrelated historical pipelines.

## Checklist Summary

Generic documentation, console/style and figure audits were outside the requested
scope and were not scored.

| Category | Pass | Open issues |
|----------|------|-------------|
| Structure & Header | Not audited | — |
| Console Output | Not audited | — |
| Reproducibility | Yes | 0 |
| Functions | Yes, within reviewed scope | 0 |
| Domain Correctness | Yes, conditional on the stated continuity assumption | 0 |
| Figures | Not applicable | — |
| RDS Pattern | Yes | 0 |
| Comments | Not audited | — |
| Error Handling | Pass with nonblocking future hardening | 1 Low |
| Polish | Not audited | — |

## Reviewed source versions

SHA-256 values at final closure check. The first three are unchanged; the verifier
hash below is also bound by the strengthened real-data verification artifact.

| File under `scripts/R/` | SHA-256 |
|-------------------------|---------|
| `industry_nearest_prepolicy.R` | `89EC441664163769FFB4C3171A59CB715D94A9813BBA72FFFEBD9C10235BB862` |
| `test_industry_nearest_prepolicy.R` | `13913FB2F904C5D7FF491D03CE70797AFC2CFC7852293DAB1B469553FE141CE4` |
| `40_prepare_industry_nearest_prepolicy.R` | `7963C2B95F7DA2AAA87B263D362424BADB322F554C14A44A1043F3575C939639` |
| `41_verify_industry_nearest_prepolicy.R` | `C9BE91A6844E41AFD78556279BBFE2140DC9E0466CBCB8593CFA0244B8BEE4A1` |

Candidate manifest MD5: `6c2dc3f05d7645e3e8c585e976d43546`. Verification artifact:
`output/industry_nearest_prepolicy_20261026/verification.rds`.

This reviewer changed only `quality_reports/40_industry_nearest_prepolicy_r_review.md`.
