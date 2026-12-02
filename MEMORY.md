# Project memory

[LEARN:target-iv-outcomes] Applying the pollution-target IV exercise to firm exit → evaluate instruments for the assigned SO₂ and COD targets in the firm production and investment analyses.

Authoritative matching guide: docs/asif_card/README.md. Historical memory is
preserved in quality_reports/asif_card_cleanup_20261110/before/MEMORY.md.

[LEARN:accepted-reference] Mixing the November 9 panel with November 10 CARD
links changes history identities → use only the verified November 10 pair:
3,954,113 retained rows / 876,197 histories; CARD 740,971 matched / 14,796
ambiguous / 120,430 unmatched; 3,570,360 matched rows.

[LEARN:cleanup-scope] November 9 files are predecessor inputs, not a separately
protected final checkpoint. Archive dependencies via the manifest; preserve raw
data, accepted results and manual decisions. Do not run full matching without
separate approval. Current master validates data and writes receipts; do not run
it during a strictly read-only task.

[LEARN:identity] Supplier-ID/SZ3 matching is retired. Current IDs derive from
original records. Preserve the approved 1,291 continuations and the restricted
27,593-case supplement; never generalize those waivers to other firms.

[LEARN:competition] Dropping overlapping same-name pairs before building the
competition graph admits unsafe partial chains → include all relevant pairs
in guards and allow unions only on approved scoped edges.

[LEARN:registry] A unique candidate is not necessarily an accepted link.
Placeholder codes such as 未公开 never create identity edges. Preserve current
and former names, recorded code priority, complete source-year sharing guards
and intact selected registry payloads. Status/date are snapshot attributes,
not annual history; blank accepted fields remain for unresolved firms.

[LEARN:reproduction] Old exporter paths include an intentionally deleted source.
Checkpoint replay is supported; raw-only rebuild is not yet certified. Resolve
archived paths using config/asif_card_reference.json and preserve old seals.

[LEARN:windows-paths] Implicit GBK manifest reads and unbounded relative paths
break archive reproducibility → use explicit UTF-8 and canonical project-bound
resolution; test absolute/relative/Unicode paths and transaction rollback.

[LEARN:exit-reference] The unchanged November 5 exit pipeline still uses the
historical generic ASIF analysis file. Its estimates were not refit on the
November 10 histories. Keep that historical base for reproduction.

[LEARN:exit-status] Restricting registry-confirmed exit to completed cancellation
and excluding bare `吊销` → for the approved November 10 I1 rerun, define the
primary administrative-exit endpoint using normalized status equal to either
`注销` or `吊销`; retain separate status-component outcomes and publish the exact
dictionary so revocation is not silently interpreted as deregistration.

[LEARN:ASIF-2004-output] Treating 2004 gross output as a structural missing-data
exception in strict production cleaning → construct 2004 gross output exactly as
`主营业务产品销售收入千元 - 年初存货千元 + 存货千元`, then apply the same finite-value,
panel-span, accounting-consistency, employment, balanced-within-span and pooled
0.5/99.5 winsorization restrictions used in other ASIF years. Preserve the
reported field separately and version the resulting panel/results rather than
overwriting accepted releases.

## Research and presentation preferences

[LEARN:thesis-literature] Journal-length literature positioning → develop a separate PhD thesis chapter. Give a logical outline before searching, then build a detailed, section-by-section account of theory, policy institutions, identification, outcomes, and competing findings. Give firm exit its own treatment within firm behavior. Start with Zotero and then extend the search to primary online sources.

[LEARN:CESD-presentation] PPML-first CESD slides limited mainly to emissions -> user requested log-OLS presentation in the ASIF table style on 2026-10-23, with emissions, intensities, generation, removal and facilities, plus event studies for every dependent variable. Version 4 keeps six positive-valued outcomes in plain logs and four share/indicator outcomes in levels (displayed in percentage points), preserves earlier versions, and shows all target-group paths together for each outcome/model/definition. The new ten-outcome CESD Holm families are 120/80 static slopes and 20 joint tests per test version; they replace the earlier CESD families only in v4, not in historical results.

[LEARN:regression-tables] Separate target comparison slides, sales-only ladders and vertically centered regressor labels -> user requested preserved v3 on 2026-10-23: combine pooled SO2/COD comparisons as Panels A/B, put all five ASIF outcomes in columns, present each model's complete results before comparing models, and place regressor labels on coefficient rows with SEs underneath. Apply to both I1 and I3; distinguish separate arms from joint fits.

[LEARN:slide-organization] Mixed I1/I3 result tables and visible source footers -> user requested a separate preserved version on 2026-10-23: clickable contents, distinct I1 and I3 result sections, raw-p coefficient stars with a legend, provenance only in TeX, and equations consistently labelled 1a, 1b, 2, 3a, 3b, 4 (4R for the restricted four-term comparison). Preserve existing decks and original Holm families.

[LEARN:slide-format] A new blue minimalist design for the joint-target advisor deck -> user requested the existing results_DDD.pdf format on 2026-10-22. Use its Madrid/Beaver theme, Lato typography, red headings, title-page RUC logo, and three-part footer for this presentation while preserving the current results and caveats.

[LEARN:geography] The R mapping `4522 -> 4213` was a typo, but replacing it with a blanket `4522 -> 4513` is also wrong: the former 柳州地区 split in 2002. Resolve original county codes: 鹿寨/融安/三江/融水 -> 柳州市 (4502); 来宾/象州/武宣/金秀/忻城/合山 -> 来宾市 (4513) in the harmonized target geography. Preserve original `region_6`; rebuild target aliases, event terms and city factors together. Verified crosswalk and sources: `quality_reports/geography_liuzhou_correction.md`.

[LEARN:slide-filenames] Keeping multiple released versions and a `_v4` deck suffix → user requested cleanup and unversioned names on 2026-10-23. The current authoritative deck is `Slides/separating_so2_cod.tex`, with matching `_models.tex`, `_I1.tex`, `_I3.tex`, `_events.tex`, PDF, README and `_source.zip`. Older direct slide versions were recycled; do not recreate them. Generated evidence and historical QA/generator paths retain their version identifiers for provenance.

[LEARN:geography-2005] The broader geography audit was deferred earlier → user explicitly authorized it on 2026-10-23, keeping mover exclusions. The completed audit uses end-2005 spatial geography, NOT firms frozen at 2005 locations. Corrected, independently verified panels are separately versioned in `Data/derived/geography_2005_20261023/`; historical canonical panels, models and slides were not overwritten/refit. Use the new version explicitly for future authorized estimates and consult `quality_reports/geography_2005_audit.md`; 941 independent checks passed on 2026-10-24. ASIF stayers: 837,099 rows / 120,353 firms; CESD base and zero-missing: 306,006 rows / 46,321 firms; each has 305 target cities.

[LEARN:industry-vintage] Treating the 2002 revision year, numeric prefix agreement, or the filename `_raw` as proof of a code's edition → NBS regular reporting adopts GB/T4754-2002 from 2003, and supplied files may already have retrospective conversion. The 2026-10-24 read-only audit finds saved ASIF `ind4 -> ind2/ind3` conversion for 2001–2002, but unresolved last-write rules for2673/3387 (164 exposed rows, not proven errors) and conditional passthroughs. ASIF `ind2` also selects upstream deflators; a future correction may require rebuilding outcomes. Current CESD uses supplied `cic2_code`; its producer, firm-ID recipe and industry standardization are not found locally. Do not blindly apply ASIF's crosswalk to CESD or repair codes from names. See `quality_reports/industry_2002_audit.md`; no industry correction, new exclusion or regression was performed.

[LEARN:industry-audit-flags] Calling any observed transition spanning 2002/2003 a boundary change → distinguish exactly observed 2002-to-2003 changes from changes across longer missing-year intervals; neither proves reclassification or genuine activity switching. Exact code/name disagreements are review flags, not truth labels. Preserve existing mover-rule comparisons and expose missingness separately.

[LEARN:industry-harmonization-scope] Requiring a local producer script as a prerequisite or borrowing later firm industry as an adjudication → user confirms official-source data and authorizes detailed 1994-to-2002 correspondence validation plus contemporaneous activity adjudication, consistent two-digit industries and I1/I3 S/C/B/N, then the existing mover rules; do not freeze industries yet. Official origin does not resolve mixed CESD code vintages. Keep unsupported classifications explicit, and distinguish uncertainty exclusions from confirmed moves. The new industry candidate is separate from canonical panels and historical estimates; consult quality_reports/industry_harmonization.md and its independent verification before using it.

[LEARN:industry-harmonization-release] Treating verified implementation as complete historical identity recovery → the conservative candidate `Data/derived/industry_2002_20261024/` passes 2,077 independent checks, conditional on documented references/activity judgments. It adopts 250 same-year ASIF activity resolutions and leaves 998 ASIF source rows and 25,472 early CESD rows unresolved. Final samples: ASIF 840,769 rows / 120,911 firms; CESD base and zero-missing 277,932 rows / 42,764 firms; each 305 cities. Existing filtering order is preserved: 407 retained ASIF firms have unresolved source rows omitted before mover flags, whereas CESD excludes whole histories with any invalid assignment. ASIF real outcomes are recomputed from unchanged cleaned nominal values using the harmonized price key, not a recovery of upstream cleaning losses. No firm-industry freeze, model refit, or historical-panel replacement was performed. Manifest MD5 `e1916f57f77e386e665a71bca51aafa5`; consult the main and independent-verification reports before authorized estimation.
[LEARN:ladder-presentation] Stage 4-first ordering and verbose labels such as “COD target × COD-only” → order ladders 1 Broad, 2 Remove other-only, 3 Remove both-high, 4 Full six-term, 4 Restricted four-term, and use compact labels such as COD×C and SO2×S.
[LEARN:rbindlist-schema] Relying on positional `rbindlist()` for authenticated term maps with the same fields in different column orders corrupted path/year fields → bind heterogeneous stored schemas with `use.names=TRUE`, assert exact row/subset counts, and test the resulting scientific keys before plotting.
[LEARN:pretrend-comparison] Calling the October ASIF log-output pretrend a clean pass based on Holm p-values → its raw joint tests already reject (six-term p=.0185; restricted p=.0274); compare raw tests under identical nulls first, because adjusted p-values also depend on the family, and diagnose pollutant/path/year drivers rather than selecting a model by p-value.
[LEARN:bridge-winsorization] Assuming the broad current-identity ASIF sample has positive pooled 0.5th-percentile output and sales bounds → both lower bounds are zero; preserve the declared pooled bounds, require positive transformed values only when taking logs, and report the resulting common-log sample explicitly.
[LEARN:sample-bridge] Verifying nested cleaning flags alone → a sample-construction bridge must also reread and verify that every exact regression candidate sample and post-singleton used sample is nested across stages within outcome and specification.
[LEARN:endpoint-comparison] Calling the sealed strict endpoint a same-row transformation comparison → broad-sample zero bounds remove 827/709/607 candidate rows in the broad/drop-other/exclusive bridge; authenticate and label this as a transformation-induced sample change, not a pure same-row transformation contrast.
[LEARN:nesting-count] Reporting 40/40 bridge samples as nested → 40 model payloads are verified, while only 32 between-stage transitions are testable because eight stage-1 roots have no predecessor; report 40/40 payloads and 32/32 transitions separately.
[LEARN:survivor-sample] Requiring last observed year >=2007 in the main production sample conditions on post-policy survival → user retained first observed year <=2004, removed the last-year requirement, and lowered the row-level employment threshold from 30 to 8. The verified revised release has 1,028,741 rows / 155,565 firms, including 10,362 pre-only firms; keep the accepted strict release as a preserved robustness estimand.
[LEARN:adjusted-pretrends] Describing raw 5% pretrend rejections as definitive after also reporting Holm families → label raw and Holm conclusions separately. In the first2004/emp8 production headline, 4 joint plus 6 COD tests make ten tests; none rejects at 5% after Holm adjustment even though three raw tests reject.
[LEARN:sample-outcome-joint-change] Comparing strict and revised ASIF estimates as if only eligibility changed → pooled 0.5/99.5 winsor bounds are re-estimated on each final sample, so differences combine sample membership and outcome-transformation changes; authenticate and report the bound comparison.
[LEARN:employment-threshold-bridge] Treating removal of the last>=2007 survivor condition and lowering employment from 30 to 8 as one indivisible sample change → preserve a bridge with first<=2004, employment>=30, and no last restriction. The verified bridge has 889,731 rows / 132,894 firms and all ten output/sales joint plus COD-ladder headline pretrend tests pass raw and Holm 5% tests; this diagnostic does not by itself choose the causal estimand.

[LEARN:ASIF9813-authoritative-ID] Bridging the supplied ASIF9813 data to KL histories -> the user selected 工业企业标识码 as authoritative for this separate workflow. The first 3,977,588-row release is historical. The retained current-source GY release has 3,977,346 rows / 917,394 GYs in Data/ASIF9813_CARD_GY_current_20261114.dta, paired with output/asif9813_card_GY_current_20261114. It does not replace the November 10 KL pair or historical exit estimates.

[LEARN:GY-CARD-sharing] Applying old cross-history owner/overlap vetoes to the retained GY enrichment -> cross-GY CARD sharing, including overlapping years, is allowed. Within-GY known status, approval date, registration number and credit code must agree; missing values may be filled from agreeing candidates with donor provenance. Names and organization codes may vary as aliases. Retained policy: config/asif9813_card_GY_current_20261114.json; 780,363 matched / 29,096 ambiguous / 107,935 unmatched GYs, including 3,428,958 matched rows. Do not substitute the withdrawn latest-profile experiment.

[LEARN:raw-source-revision] Reusing authenticated compact ASIF identity rows without checking the raw path again -> user had changed ASIF9813_raw.dta from3,977,588 to3,977,346rows after the earlier release. Append count/hash preflight correctly stopped before output; user explicitly chose CURRENT raw and full fresh rerun. At every new matching request, compare current raw header/stat/hash to the cached preparation before using it. Current authenticated source:917,394GYs,20extraFYrows,SHA431150f9a4a1399c74d53bf14f1d80c5b1abf749d8cca196959423dec7961c5d. Fresh numeric indices shift; join historical decisions/rosters by original GY text. Active release rootoutput/asif9813_card_GY_current_20261114; earlierGY_consistentroot is an unpublished old-source checkpoint. Verified current file is now published: Data/ASIF9813_CARD_GY_current_20261114.dta; all3,977,346rows/204originalcolumns preserved,227totalvars. Matched780,363GYs/3,428,958rows; within-GYconflicts29,096/254,105; unmatched107,935/294,283. Native/independent/all-byte checks PASS; productionreview92/100. Receipts and comparisons in active current root. Old datasets/results/pointers unchanged.


[LEARN:CARD-latest-whole-profile] Mixing a chosen latest approval date with another record's status/identifiers -> the later authorized latest-profile rule requires one complete latest-dated record, with older identifiers retained as history and tied/undated conflicts reviewed. This rule is not adopted by the retained GY baseline; any future scoped implementation needs a separate reviewed release.
[LEARN:supplied-GY-identity-repair] Treating the global identity-split result as an accepted GY correction -> that stage exceeded the intended 29,096-conflict-GY scope and was withdrawn and rolled back on 2026-11-15. Its dataset/scripts/results are held only in external rollback backups, not as current inputs. Future supported splits must preserve original GY/raw rows and leave outside-cohort identities and linkage decisions unchanged.
[LEARN:source-alias-bridges] Trusting a transitive source name/code component, or evaluating unknown members without their anchored context -> a bad name-A/code-B row may bridge two firms. Hold unsupported disconnected components and source-only contrasts in both unknown and complete anchored contexts. Cover organization OR registration differences and coexistence OR founding/contact corroboration; known CARD anchors remain protected. Independently reconstruct keys/edges/components/holds/candidates/statuses, not only producer decision ledgers.

[LEARN:GY-latest-profile-release] The 779,330 matched corrected-history result belongs to the WITHDRAWN identity-split experiment. Its 49,141 review buckets are not verified firms. A technical validation pass did not establish approved scope. After rollback, use the retained original-GY enrichment and the accepted KL pair as distinct references; never restore this experiment into a baseline from its backup.

[LEARN:GY-audit-scope] Applying new substantive identity rules to all 917,394 GYs / 3,977,346 rows -> freeze the original 29,096 within-GY conflicts / 254,105 rows from output/asif9813_card_GY_current_20261114/ambiguous_firms.rds for any future correction. Validation may check all rows; identity changes outside that cohort remain unauthorized. The global identity-split stage was subsequently rolled back; no scoped replacement has been adopted.

[LEARN:git-checkpoints] Relying on Desktop Undo or today's HEAD for pre-task state -> use the reviewed baseline SHA 8d38af0042abdc811a289ef4a46a107ba9903d88, isolated task branches/worktrees, exact scoped preimages/absence and index records, and pre/post full-diff/SHA checks. Restore only proven task edits; preserve later work with reviewed inverse hunks or compensating commits. Follow docs/asif_card/README.md#git-baseline-and-future-checkpoints. Keep data/results/frozen sources/backups separate, and never reuse the baseline's one-run helper for another task.

[LEARN:raw-input-preflight] Treating an earlier path-check failure as proof that annual inputs were missing -> all 15 configured annual Data/pkugq files are present and match both historical metadata and the external pre-baseline snapshot. Verify the actual filesystem inventory before declaring an input missing. No raw file was restored or changed and large raw-file hashes were not repeated. The 42 frozen source SHA256 values match; raw-only reproduction still needs the separately validated business adapter.

[LEARN:Stage3-POST-scope] Comparing both PRE and POST split children -> the user clarified that Stage 3 compares only the 4,647 approved ~POST histories / 12,952 rows with the fixed 780,363 previously matched outside GYs. Keep all years of each outside history, exclude PRE children from focal pairs/witnesses/overlaps, preserve previous audits, and do not merge IDs without a later instruction. The corrected audit is output/stage3_post_history_audit_20261117/.

[LEARN:research-framing] Treating local-government response as only pollution investment or reduction -> frame it as a joint environmental-compliance and economic/fiscal policy portfolio under the one-vote system. Estimate environmental effort, compensatory growth policy, target attainment, and economic/tax outcomes jointly; use only baseline economic pressure for heterogeneity and never condition total-effect regressions on post-policy responses.
