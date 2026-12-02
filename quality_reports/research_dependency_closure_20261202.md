# Research dependency verification, December 2

The audit started at `21ead13e20cb0a944961af0255071e26ccf8d907` on `codex/gy-final-consolidation-20261118`. The verified code and input register are in `d1cfe0d09656b508e325698508dba098b76d8792`. This record concerns source availability, input identity and presentation builds. The scientific estimates in earlier reports retain their original validation dates. [Source and input register](../docs/research_dependencies/inputs.json)

| Check | Observed result |
|---|---|
| Git-object resolution | 288 declared source or evidence files resolved. Recursive R source tracing reached 194 files. The verifier classified 65 direct data paths, checked 31 image hashes and accounted for all 110 entries in the final-GY replay manifest. All 42 frozen matching sources matched their original SHA-256. |
| Missing-file tests | In an isolated bare repository, removing the stage 15 estimator, removing the November CARD review, and removing the land-pledge decision-file declaration each caused verification to fail on the corresponding path. The intact test commit passed. |
| Restricted input register | All 212 entries have a path, size, SHA-256, source for the checksum and access route. Direct comparisons covered 178 local files and fresh byte fingerprints covered the 24 annual files in the historical archive. The remaining ten large files were checked by size against the registered release checksum or recorded fingerprint. |
| Historical sources | The 15 and 16 estimator blobs match the original worktree-file bytes. The ASIF activity builder matches the MD5 in its archived probe manifest. The November 14 CARD review matches the SHA-256 in the original publication receipt. |
| Launchers and syntax | R parsed ten materialized source files. The four standalone launchers resolved the intended root in 12 cases covering absolute invocation, relative invocation and interactive use from the checkout root. The checks evaluated path expressions only. |
| Scope preservation | The 127 paths in the opening preservation list retained the same bytes or recorded absence. All 649 unrelated or deferred pending paths retained their initial Git status and working contents. The actual index was empty after the focused commits. |

## Presentation builds

Two XeLaTeX passes per source used only materialized Git blobs for the TeX, logo and figures. All four PDFs resolved their graphics, characters and references. After normalizing the automatic dates, spacing and a stale total-page footer in the old continuous-DDD PDF, the extracted text matched all four archived PDFs.

| Historical deck | Rendered pages | Layout check |
|---|---:|---|
| DDD | 31 | No overfull boxes |
| Robustness | 18 | One 7.56-point vertical overflow warning at source line 235 |
| Continuous DDD | 23 | No overfull boxes |
| Advisor meeting | 22 | No overfull boxes |

The figure review covered 31 aggregate plots and their PNG metadata. Private observations and third-party report quotations stay outside Git. The shared October session log contains identifiable firms and registry records. Its original bytes remain a required private input for release initialization. [Public October record](2026-10-24_industry_audit_public_record.md)

## Outstanding dependencies

The article and preamble are unavailable in the checkout, reachable project history and inspected project archive. The exact Natural Earth river download used for the original map lacks an authenticated checksum. The optional workbook listed in the deflator inventory also lacks a verified copy. Replaying the historical activity probe from ancestors requires a fingerprint of the deferred cleaner. Starting from the approved decision RDS avoids that step. Data access and the historical Shi–Xu reconstruction remain subject to the conditions in the research handoffs. [Dependency guide](../docs/research_dependencies/README.md)
