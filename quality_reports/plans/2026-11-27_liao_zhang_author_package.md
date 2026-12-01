# Liao and Zhang employment replication with the supplied author package

This addendum implements the approved November 27 employment sequence on the authors' prepared ASIF file. Preserve the final-GY reconstruction in its original directory. Keep the supplied files byte-identical in a separate source directory.

1. Check the firm-year keys, controls, province targets, industry flags and actual estimation rows against the paper. Report what the cleaning code establishes and what the deposited prepared files permit us to verify.
2. Run the archived log-target baseline columns, employment event study and COD robustness specification. Check their coefficients, clustered standard errors, R² and N against the supplied results. Map the table and figure numbers by content.
3. On the same rows, use the target percentages in levels, as described in the journal. Check the four baseline columns, the SO₂ coefficient in the COD adjustment and the employment event study against the published cells at printed precision. Record mismatches explicitly. Use native Stata/reghdfe and a separate R implementation.
4. Compare the SO₂-only, additive SO₂/COD, restricted four-term and full six-term specifications on the authors’ high flags. For a fixed 10% to 20% SO₂ target change, use 10 in the level model and ln(2) in the logged model. Hold COD fixed in joint models. Report the 2005-weighted high-SO₂ contrast, group slopes, uncertainty, the event-study lead test and tests of pooling and cross terms. Mark any extension as our analysis.
5. Save a self-contained HTML report with the verification results, sample reconciliation and a portable event-study figure.
