# Independent verification of the industry-2002 candidate panels

Status: **PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES**. Completed 2026-10-24 06:07:56 UTC.

Candidate: `Data/derived/industry_2002_20261024`. Manifest MD5: `e1916f57f77e386e665a71bca51aafa5`.
Verifier MD5: `816b6ee1e12bffa4b1874813cf7586fb`.

2077/2077 executed assertions passed. All planned check stages completed.

## Independently reconstructed sample counts

### ASIF

| Independently reconstructed stage | Rows | Firms | Cities |
|---|---:|---:|---:|
| Raw 2001-2009 before all joins | 1054612 | 148879 | 335 |
| City, target-key and industry joins before movers | 1045171 | 148356 | 329 |
| No observed city/industry switches | 844388 | 121455 | 329 |
| Finite target pair; no outcome/pre-post filter | 840769 | 120911 | 305 |

### CESD

| Independently reconstructed stage | Rows | Firms | Cities |
|---|---:|---:|---:|
| Raw 2001-2009 before all joins | 717056 | 214678 | 330 |
| Whole-history invalid/mover exclusions before joins | 537469 | 156000 | 330 |
| Manufacturing register membership | 499124 | 142270 | 330 |
| Finite target pair | 493328 | 140382 | 305 |
| At least one pre and one post year | 277932 | 42764 | 305 |

## Scope and interpretation

This is independent implementation verification, conditional on the bound references and
explicitly approved activity judgments. It does not promote the conservative candidate,
freeze a baseline, certify every semantic branch, or establish full historical CESD identity.
No builder/helper was sourced, no canonical data or parent panel was written, and no model was run.

## Checks

- Bind eight candidate files, sealed aggregate-audit CSVs and their published copies, raw inputs,
  approved activity/proposal/approval-producer attributes, all four producer code hashes, geography
  parent, recorded ancestors/inventory, and pinned reference SHA256 values before reference use.
- Reconstruct every assignment from raw cic2_code/cic3_code/cic4_code and reference candidate sets;
  preserve partial semantic uncertainty and block conflicting exact early-CESD division labels.
- Check approved ASIF evidence against the same raw row/year/product1, approval statuses and
  corroboration/conflict flags. Semantic product interpretation remains conditional, not automated truth.
- Reconstruct ASIF target/industry joins BEFORE mover flags, then finite targets; no pre/post or outcome
  filter. Reconstruct CESD whole-history invalid/mover exclusions BEFORE sectors, targets and pre/post support.
- Check exact row sets/order, raw fields (with documented geography/repricing/measurement exceptions),
  assignment/geography provenance, cic2_prior, target/group registers, all ASIF interactions and factors.
- Verify ASIF saved nominal / new pj * 100 (fixed assets / ipj * 100), saved prior prices/real values,
  logs, CESD nonnegative measures/accounting shares and independent pollutant-zero recoding.
- Compare all unaffected common parent fields and the strict base/stayer and base/zero subset contracts;
  rehash all consumed/protected files after verification. Only aggregate diagnostics are exported.

## Unknown assignment is not a confirmed move

CESD industry_switch retains R34's legacy unique-count behavior, including NA. A known code plus NA
can therefore set it TRUE; resolved_industry_switch requires at least two distinct nonmissing codes.
Unknown assignments independently trigger invalid-assignment whole-firm exclusion. ASIF unknown rows
leave at the industry join before switch checks; retained firms can have incomplete resolved histories.

## Remaining substantive limits

Early CESD edition-invariant assignments are conditional on the supplied codes representing GB1994 or
GB2002; possible upstream backfilling cannot be reversed. Official origin does not establish vintage.
ASIF remains the fixed cleaned input population with original clipping/selection; price-table classification
provenance and first-product versus value-added-ranked principal activity are not independently established.
Hash equality proves consistency with recorded bytes, not correctness of all source content.

## Verifier self-review

R-review checklist applied by the implementing agent; this is not a separate reviewer sign-off.
Synthetic fixtures cover NA versus NaN, malformed codes, unknown versus resolved moves, and
the consequences of applying finite-target filtering before versus after ASIF mover flags.
A preliminary run stopped at an overly strict proposal-equality assertion. The verifier now
checks the pinned original proposal plus only the explicit reviewed hold transformations,
including original-value columns, hold flags, reason text and non-adoption status.

## Reproduction and aggregate outputs

```powershell
Rscript --vanilla scripts/R/38_verify_industry_2002_panels.R --run
```

Aggregate checks, hash bindings, flows and outcome comparisons are in
`output/industry_harmonization/verification/`; `verification.rds` binds results to the exact manifest.
