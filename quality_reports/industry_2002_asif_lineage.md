# ASIF industry-classification lineage audit

Date: 2026-10-24 (Asia/Shanghai). Scope: ASIF lineage only; read-only diagnosis.

## Decision summary

- **A conversion is present in the saved data, not merely proposed in an unused script.** Main's completed diagnostics show `ind4` changes in 45,364 rows in 2001 and 55,374 in 2002; `ind2` differs from `cic2_code` in 9,536 and 11,692 rows respectively. There are no such changes from 2003 onward, and saved `ind2/ind3` agree exactly with the prefixes of `ind4`.
- **This does not prove the complete historical build provenance.** The current source explains the observed architecture and selected rule signatures, but the reviewed materials do not establish which exact script versions built the annual inputs, manually reconciled records, raw panel, and cleaned panel. Do not call every `cic*_code` an untouched survey-original field or infer its edition solely from year.
- **Two high-priority unresolved rule conflicts can change the two-digit destination:** source `2673` is assigned `2039` and then overwritten by `2663`; source `3387` is assigned `2530` and then overwritten by `3353`. No later conditional rule repairs either conflict. Existing aggregates contain 124 and 40 early-year rows taking these last-written destinations. These are exposed rows, **not 164 established coding errors**; official adjudication must determine the correct branch.
- `3626` also has an unconditional overwrite (`3624` then `3673`), observed in 68 early-year rows, but both destinations have two-digit prefix 36. The other three duplicated source conditions (`1529`, `1790`, `4099`) have later conditional disambiguation and must not be lumped with unconditional-only conflicts.
- The two/three-digit fallback file has **no located caller** in the inspected Stata/R pipeline. The executing cleaner derives both lower levels from its adjusted four-digit variable.
- No source, data, current panel, mover rule, or regression was changed. This report is the only file written by this audit. Numeric evidence below is read from Main's existing aggregate outputs, not recomputed from firm data.

## 1. Evidence and access boundaries

Followed the shared [industry-audit plan](D:/my-project/quality_reports/plans/2026-10-24_industry_2002_audit.md). Read the specified Stata sources, their callers, the relevant R sample/mover code, and zero-observation headers with `haven::read_dta(..., n_max = 0)` for `ASIF9809_raw.dta`, `ASIFtfp9809_raw.dta`, `ASIF0109.dta`, and `deflator_long.dta`. A source-only parser enumerated the replacement rules and evaluated a few synthetic code/year/anchor examples in memory. No firm observations were loaded by this lineage audit, no full ancestor scan was made, and no Stata pipeline or regression was executed.

Read the following already-produced aggregate diagnostics:

- [ASIF annual fields](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_annual_fields.csv) and [harmonized hierarchy](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_harmonized_hierarchy.csv).
- [Source-to-harmonized mappings](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_source_to_harmonized.csv).
- [Supplied-code transitions](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_supplied_two_digit_transitions.csv), [harmonized-code transitions](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_analysis_two_digit_transitions.csv), and [available-history switch comparison](D:/my-project/output/industry_2002_audit/diagnostics/ASIF_available_history_switch_comparison.csv).

Official classification validity, CESD lineage, and pollution-definition validation belong to the other audit roles. No external evidence was sourced here. A “proven” finding below means source semantics or an observed saved aggregate, not independently verified economic activity.

## 2. Which fields mean what?

| Field in cleaned `ASIF0109.dta` | Observed header / lineage | Interpretation |
|---|---|---|
| `ind_code` | Character, `%9s`, label `行业门类代码`; direct rename in cleaner line 41 | Supplied section code. Not harmonized by either local replacement file. Used for the manufacturing restriction. |
| `cic2_code`, `cic3_code`, `cic4_code` | Numeric as imported by haven, `%10.0g`; labels `行业大类代码`, `行业中类代码`, `行业小类代码` | Preserved supplied codes relative to the cleaner input. They are the immutable source conditions for the local conversion, not its outputs. |
| `cic2_name`, `cic3_name`, `cic4_name` | Character, `%54s`, `%60s`, `%63s`; corresponding original Chinese name labels | Supplied names; the cleaner does not rewrite them to match adjusted codes. Do not label `ind2` with `cic2_name` without checking edition/semantic agreement. |
| `ind4` | Numeric, `%10.0g`, no variable label | Initialized from `cic4_code`, then locally adjusted for `year <= 2002`; intended common edition is GB/T 4754-2002. Unmatched conditions retain the initialization, not an explicit “unresolved” value. |
| `ind2`, `ind3` | Numeric, `%10.0g`, no variable labels | First two/three characters of stringified adjusted `ind4`, subsequently destringed. Not copied from `cic2_code/cic3_code`. |
| `cic4_2003` | Not present in cleaned metadata | Temporary firm-level maximum of supplied `cic4_code` among 2003 rows; dropped after recoding. Neither its provenance nor the rule that fired is saved. |
| `code2013` | Character, `%9s`, label `六位地区码（2013版）` | A geography field, **not** evidence of a 2013 industry classification. |
| `cic2` in the R analysis panel | Created as `as.integer(ind2)` | Analytical industry key used for pollution joins, industry factors, and two-digit mover flags. |

The raw and TFP-enriched raw headers retain the Chinese industry code/name fields and do not contain the cleaner's `ind2/ind3/ind4`. This establishes field availability, not whether annual suppliers already modified those Chinese fields before the repository's assembly scripts.

## 3. Exact execution lineage and order

1. **Annual assembly precedes local industry harmonization.** [matchPK.do:19](D:/my-project/scripts/Stata/matchPK.do:19) loads `gq1998`; lines 37–43 load `m1998`, rename year, call `clean.do`, and perform generic type conversion. The corresponding annual sections continue through 2009. Supplied `行业小类代码` is itself part of duplicate/match keys, for example [lines 195 and 206](D:/my-project/scripts/Stata/matchPK.do:195) for 2001, 242/253 for 2002, and 290/301 for 2003. Thus industry discrepancies can affect upstream matching; this is not an industry-vintage reconciliation step. `clean.do` handles registration/ownership/contact fields, not a classification crosswalk.
2. **The assembled “raw” panel is already processed.** [matchPK.do:626](D:/my-project/scripts/Stata/matchPK.do:626) onward appends matched, duplicate, and unmatched branches; lines 645–648 carry firm IDs across the supplied matching identifier. Lines [679–680](D:/my-project/scripts/Stata/matchPK.do:679) import a manually handled workbook and append the assembled matches. No explicit industry-code harmonization was located in this script. Manual workbook contents and earlier annual-source construction are not adjudicated here. The 2004 merge uses `update` and saves all merge states at [354–358](D:/my-project/scripts/Stata/matchPK.do:354); its absence from the later unmatched-year loop is therefore **not by itself proof that 2004 was omitted**.
3. **TFP enrichment does not visibly harmonize industry.** [merge_tfp_ASIF_name.do:165](D:/my-project/scripts/Stata/merge_tfp_ASIF_name.do:165) reloads the all-variable raw ASIF, handles duplicate firm/year records separately, merges the TFP link on firm/year, appends the preserved duplicate branch, and saves `ASIFtfp9809_raw.dta` at line 181. The cleaner actually reads this intermediate, not `ASIF9809_raw.dta` directly ([clean_ASIF.do:24](D:/my-project/scripts/Stata/clean_ASIF.do:24)).
4. **Preserve source fields, initialize the adjusted code, then execute the crosswalk.** The cleaner keeps and renames the supplied industry fields at [39–41](D:/my-project/scripts/Stata/clean_ASIF.do:39). Lines [52–60](D:/my-project/scripts/Stata/clean_ASIF.do:52) explicitly say `GB/T 4754-1994 → GB/T 4754-2002`, initialize `ind4 = cic4_code`, construct the 2003 anchor, run `cic4change94-02.do`, and discard the anchor. The crosswalk header independently states 1994-to-2002 ([line 1](D:/my-project/scripts/Stata/cic4change94-02.do:1)). All 501 replacement commands have the `year <= 2002` guard. The source calls 2003 the anchor/implementation period; it does **not** identify a separate “2003 edition.” Survey adoption timing remains for the official-evidence audit.
5. **Classification affects prices and sample selection before the analysis sample exists.** [Cleaner lines 62–79](D:/my-project/scripts/Stata/clean_ASIF.do:62) stringify adjusted `ind4`, derive `ind2/ind3`, merge `deflator_long.dta` on string `ind2` and year, retain matched rows, then restrict supplied `ind_code == "C"` and `year > 2000`. The deflator header confirms string `ind2`. Firm-history filters follow at 85–88, accounting/missingness filters at 90–99, winsorization at 101–107, deflated outcomes at 109–113, and continuity filters at 122–131. The result is saved at 154. A future industry repair can consequently change matched deflators, survival filters, and real outcomes—not just pollution-group labels.
6. **The ordinary master presently consumes prior preparation outputs.** The preparation calls are commented out in [00_master.do:44–66](D:/my-project/scripts/Stata/00_master.do:44); active sample construction starts at 78. The alternative external-table mapping in [i&k9809.do:33–45](D:/my-project/scripts/Stata/i&k9809.do:33) uses `CIC_ADJ-02.dta` / `CIC_ADJ-03.dta`, but the capital-stock stage is commented out in the master and its merge is skipped in cleaner lines 66–68. It is not evidence that the present ASIF analytical industry uses those external tables.

## 4. Proven rule behavior versus unresolved correctness

### 4.1 Repeated unconditional source conditions

Source-only enumeration found 419 unconditional and 82 anchor-conditional replacements over 451 distinct source codes. There are six repeated unconditional source conditions. Every rule reads immutable `cic4_code`, **not previously changed `ind4`**: there is no cascading old-to-new-to-new recode within a run, but a later rule for the same source overwrites the earlier result.

All line numbers below refer to [cic4change94-02.do](D:/my-project/scripts/Stata/cic4change94-02.do). Counts are saved 2001/2002 firm-year rows from Main's aggregate; do not sum per-year firm counts as distinct firms.

| Source | Unconditional sequence | Later disambiguation | Observed saved destinations, rows in 2001 / 2002 | Assessment |
|---|---|---|---|---|
| `2673` | `2039` [113](D:/my-project/scripts/Stata/cic4change94-02.do:113), then `2663` [156](D:/my-project/scripts/Stata/cic4change94-02.do:156) | None | `2663`: 57 / 67 | **High-priority unresolved last-write conflict:** prefix 20 versus 26. Even anchor `2039` cannot rescue the earlier branch in this script. |
| `3387` | `2530` [133](D:/my-project/scripts/Stata/cic4change94-02.do:133), then `3353` [221](D:/my-project/scripts/Stata/cic4change94-02.do:221) | None | `3353`: 16 / 24 | **High-priority unresolved last-write conflict:** prefix 25 versus 33. Even anchor `2530` cannot rescue the earlier branch. |
| `3626` | `3624` [276](D:/my-project/scripts/Stata/cic4change94-02.do:276), then `3673` [292](D:/my-project/scripts/Stata/cic4change94-02.do:292) | None | `3673`: 32 / 36 | Proven four-digit overwrite; both prefixes are 36, so these competing rules alone do not change the two-digit mover flag. |
| `1529` | `1534` [63](D:/my-project/scripts/Stata/cic4change94-02.do:63), then `1539` [65](D:/my-project/scripts/Stata/cic4change94-02.do:65) | [433–434](D:/my-project/scripts/Stata/cic4change94-02.do:433): matching 2003 anchor selects either destination | `1534`: 7 / 7; `1539`: 26 / 29 | Later disambiguation is present. Default is `1539` when neither anchor condition holds; whether that fallback is justified is not documented. Both prefixes are 15. |
| `1790` | `1757` [95](D:/my-project/scripts/Stata/cic4change94-02.do:95), then `1759` [96](D:/my-project/scripts/Stata/cic4change94-02.do:96) | [435–436](D:/my-project/scripts/Stata/cic4change94-02.do:435) | `1757`: 74 / 107; `1759`: 181 / 220 | Later disambiguation is present; unmatched-anchor default `1759`. Both prefixes are 17. |
| `4099` | `3991` [362](D:/my-project/scripts/Stata/cic4change94-02.do:362), then `3999` [364](D:/my-project/scripts/Stata/cic4change94-02.do:364) | [494–495](D:/my-project/scripts/Stata/cic4change94-02.do:494) | `3991`: 3 / 10; `3999`: 54 / 56 | Later disambiguation is present; unmatched-anchor default `3999`. Both destinations have prefix 39. |

**Proven:** command order and the displayed saved outcomes. **Not proven:** which competing destinations are substantively valid for each firm, whether duplicated lines reflect intentional but undocumented defaults, or whether all affected records would move under an officially adjudicated conversion. Do not replace an entire source-code group using this table alone.

### 4.2 Conditional-only mappings can leave old codes silently in place

The [split-mapping block, lines 425–508](D:/my-project/scripts/Stata/cic4change94-02.do:425), is conditional on the **exact** 2003 four-digit code. There are 38 source codes with only conditional rules and no unconditional fallback. If none of those predicates holds, `ind4` stays equal to the supplied code; there is no explicit unresolved flag or edition check. This is a proven coverage limitation, not proof that every unchanged code is wrong.

Examples with two-digit relevance:

- `4041` maps to `3931` or `3932` only at [489–490](D:/my-project/scripts/Stata/cic4change94-02.do:489). Main's aggregate contains **106** early-year rows retaining `4041` (prefix 40), versus the listed destinations' prefix 39.
- `4391` has conditional destinations `3752`, `3755`, `4240`, `4290` at [483–486](D:/my-project/scripts/Stata/cic4change94-02.do:483); **92** early-year rows retain `4391` (prefix 43).
- `4392` has conditional destinations `4230` or `4290` at [505–506](D:/my-project/scripts/Stata/cic4change94-02.do:505); **292** early-year rows retain `4392` (prefix 43).
- Other same-risk source codes visible in the local rules are `2423`, `4069`, `4113`, `4130`, `4143`, `4153`, `4160`, and `6290`. This list is a bounded test queue, not a validated replacement table.

The comment at line 426 emphasizes splits mostly within a two-digit sector, but the rules themselves include cross-two-digit cases (notably `2423` and `4391`). A claim that all unresolved four-digit splits are harmless for two-digit analysis would be false.

**Current-sample nuance:** the existing transition totals equal all 2001 rows for 2001→2002 and all 2002 rows for 2002→2003; annual diagnostics report no missing supplied four-digit codes. With the diagnostic's unique firm/year guard, these aggregates imply a nonmissing 2003 row is available for every retained 2001/2002 firm. Thus missing year 2003 is a general algorithmic risk, **not an established explanation for these retained-code cases**. Test an incompatible 2003 anchor, true activity changes, or historical build differences before assigning a cause.

### 4.3 The 2003 anchor is a maximum, not a uniqueness assertion

[Cleaner lines 56–57](D:/my-project/scripts/Stata/clean_ASIF.do:56) use `egen ... = max(...)` across firm ID. A missing 2003 value supplies no disambiguation; multiple different 2003 codes would silently select the numerical maximum. No uniqueness/anchor-validity assertion appears before this operation. **No duplicate-anchor defect in the current input is established here.** The cleaner constructs this anchor before deflator and sample filters, so a full historical replay must use its input universe; retained cleaned rows alone need not always reconstruct a pre-clean anchor. Reusing a later reported activity also assumes that activity is informative about the earlier split, which requires substantive validation rather than mechanical carryback.

### 4.4 The lower-level fallback is dormant and unsafe to insert blindly

[cic2&3change94-02.do:1–3](D:/my-project/scripts/Stata/cic2&3change94-02.do:1) describes a missing-four-digit fallback, and [162–186](D:/my-project/scripts/Stata/cic2&3change94-02.do:162) supplies two-digit rules. Static enumeration finds 158 three-digit and 24 two-digit rules, all anchor-conditional; no identical full predicates repeat. However:

- No caller was found in inspected `scripts/**/*.do` / `scripts/**/*.R`; cleaner line 59 calls only the four-digit file.
- The caller creates neither `cic2_2003` nor `cic3_2003`, which this file requires.
- The rules do **not** test that a four-digit code is missing despite the stated purpose. Inserting them indiscriminately could overwrite valid lower-level assignments or break agreement with `ind4`; initialization and numeric/string sequencing also matter.
- The saved cleaned panel has no missing supplied four-digit code and exact adjusted hierarchy. This does not establish that pre-clean rows with missing/invalid codes were harmless: unmatched deflator rows were already removed.

### 4.5 Other bounded coverage/provenance limits

No official code-membership or code-length assertion precedes substring extraction in cleaner lines 62–64. Unlisted source codes pass through by design; that is not automatically an omission because unchanged codes may legitimately need no rule. Supplied section `ind_code` is not adjusted when four-digit mappings cross a section boundary; the subsequent `ind_code == "C"` filter deserves a targeted check if the official crosswalk identifies such transfers. Neither issue's affected population is established by this source audit. Supplied names remain attached to their source codes, not to harmonized codes; name disagreement alone is not a license to overwrite `ind2`.

## 5. Propagation to analytical industry and mover exclusions

The principal dependency is:

`supplied cic4_code + 2003 anchor → ind4 → ind2/ind3 → industry/year deflator join and cleaning → ASIF0109 → cic2 = ind2 → target/industry joins → whole-firm observed-mover flags`.

- [R 01_sample_prep.R:134–137](D:/my-project/scripts/R/01_sample_prep.R:134) copies `ind2` into integer `cic2` and inner-joins the pollution register. [Stata 01_sample_prep.do:53–55](D:/my-project/scripts/Stata/01_sample_prep.do:53) does the same linkage. No industry-vintage conversion occurs in these steps. Pollution grouping, DDD/event terms and `cic2_f` inherit this industry key (R lines 146–198 and 209–213); definitions themselves are outside this role.
- [19_stable_firm_benchmarks.R:64–79](D:/my-project/scripts/R/19_stable_firm_benchmarks.R:64) loads the **already joined** analysis sample, asserts unique firm/year and nonmissing assignment, then computes `uniqueN(cic2)` and `uniqueN(city)` over each firm's available history. Lines 80–92 exclude the entire firm for either observed switch, before finite-target/outcome-specific restrictions. This is not a four-digit mover rule and not a full-ancestor-history test.
- The geography-versioned path explicitly preserves that order: [34_prepare_geography_2005_panels.R:149–160](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:149) reads cleaned ASIF, sets `cic2 = ind2`, and joins city targets and industry; [188–207](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:188) computes the same whole-firm switch flags and saves the stayer outputs. No geography preparation repairs industry vintages.
- Existing aggregates show 2002→2003 two-digit changes falling from **15,813 to 5,595 out of 77,283 pairs** after the saved harmonization. Across available cleaned histories, 7,625 firms switch under supplied codes but not adjusted codes, while 155 do the reverse. These are classification-dependent flag differences, **not estimates of genuine activity changes or exact attrition in the post-join stayer sample**.

Consequently, unresolved edition differences can create false movers; anchor-based recoding can also suppress a real change. Four-digit-only discrepancies such as the competing `3626` destinations do not change the present two-digit mover rule. Retain the existing whole-firm industry/city exclusion definitions while measuring these classification sensitivities; do not silently redefine “stayer.”

## 6. Recommended bounded read-only tests for Main

1. **Adjudicate the three unconditional-only conflicts first.** Use the existing aggregate for `2673`, `3387`, `3626`, stratified by year and destination. The exposed counts above are already available; the unresolved question is the correct branch, especially prefixes 20/26 and 25/33. No raw rescan is needed to establish exposure.
2. **Replay only the suspect rules in memory against Main's compact cleaned extraction.** Build a unique 2003 anchor by firm/year; retain “absent,” “conflicting,” and “outside listed destination set” as separate outcomes. Compare saved `ind4` against exact sequential semantics using immutable `cic4_code`, including the conditional block. Check `1529/1790/4099` separately from unconditional-only conflicts and inspect `4041/4391/4392` retained-code cases. Never infer a generic missing-anchor problem solely because a code was unchanged.
3. **Keep source and adjusted evidence separate.** Check supplied `cic2/3_code` and names against the supplied four-digit field, and adjusted `ind2/3` against adjusted `ind4`. Join official vintage dictionaries using the other agent's adjudicated editions. Do not fix the adjusted code from an old label or classify a source/adjusted disagreement as an error by itself.
4. **Measure mover sensitivity on fixed, explicitly named universes.** Compare flags on cleaned ASIF histories and on the existing city/industry-joined analysis universe separately, then recompute whole-firm flags in memory under any adjudicated candidate. Preserve both city and industry exclusions, and report changes in industry key, group, firm eligibility, and retained rows separately. Do not run regressions or write replacement panels.
5. **Coordinate before any pre-clean replay.** If exact anchor provenance, deflator attrition, or missing-code losses cannot be resolved from current extracts, request a selected-field read of the actual cleaner input `ASIFtfp9809_raw.dta` (firm/year/gqid, section, industry codes/names). Resolve duplicate keys explicitly and compare to the assembled ancestor only if necessary. Do not launch another full 5.6/5.8 GB scan independently. Any later approved correction needs a separate versioned build plan because changing `ind2` can also change deflators, outcomes and sample membership.

## 7. Reproducibility and handoff

These are current source-snapshot MD5s, not claims about historical execution:

| Source | MD5 |
|---|---|
| `scripts/Stata/cic4change94-02.do` | `48fef876cb9ce84dc9e6a16c78bc90e1` |
| `scripts/Stata/cic2&3change94-02.do` | `b9ccf251f346310526cbac3330d61d29` |
| `scripts/Stata/clean_ASIF.do` | `db6b5c85020ed64d468f42e305714601` |
| `scripts/Stata/matchPK.do` | `1edb02a20218dd7e3e622a5d1f0369dc` |
| `scripts/Stata/merge_tfp_ASIF_name.do` | `cbbacdaa671fac7f79eb604296ed8864` |
| `scripts/R/01_sample_prep.R` | `07eb07a58949caddb5e7169a581b5e36` |
| `scripts/R/19_stable_firm_benchmarks.R` | `f36c80eb9667e767def47132de4a532e` |
| `scripts/R/34_prepare_geography_2005_panels.R` | `c774cf4caa98248f8b38e16fe13305e2` |

`ASIF0109.dta` was 877,534,000 bytes, modified 2026-03-26 03:40:21 Asia/Shanghai. Main's [input fingerprint file](D:/my-project/output/industry_2002_audit/diagnostics/input_fingerprints.csv) records its MD5 as `e007d65b5eea6e012d8f985ce627b60e`; this audit did not rescan the file to recompute that hash. Raw and immediate-input metadata were inspected header-only (5,591,279,891 and 5,774,612,039 bytes respectively).

The R review/data-analysis workflow was used for field provenance, dependency order, and edge-case checks, within the user-imposed read-only scope. No unrelated source cleanup, automatic correction, new sample restriction, or external evidence sourcing was performed. Remaining substantive questions are the official destinations for conflicting/split source codes and whether an adjudicated alternative changes the existing post-join mover sample.
