# 2005 pollution definitions: industry-code dependencies and lineage limits

Date: 2026-10-24. Scope: read-only dependency review of the two small industry lookup files, their Stata builder/callers, and R01/17/19/20/23/34. The review-r protocol was applied to domain correctness and provenance, not a general style audit. Only this report was written. No firm-level data were inspected by this sidecar, no official web search was performed, and no cleaning pipeline or regression was run. Numerical cross-dataset diagnostics and official standards verification belong to main/agent1.

## Bottom line

1. **The operational pollution lookup uses a 2002-style two-digit manufacturing classification.** Its code/name fingerprint is pre-2011 and consistent with GB/T 4754-2002, including separate rubber `29` and plastics `30`, nonmetal `31`, electrical `39`, and electronics `40`. The local upstream recoder explicitly targets 1994-to-2002 conversion. This is strong internal evidence of the intended edition, **not proof of the original statistical publication or of the edition of every firm-year code**.
2. The two lookup files agree exactly on their original 30 industry records. Stored intensity ratios and all four quartile classifications reproduce correctly. The problem is not an arithmetic inconsistency in these small files.
3. R consumers join on a bare two-digit number. They do not establish that an incoming number has the lookup's meaning. Wrong-edition numbers can either pass the join with the wrong meaning or fail it altogether. Code changes can also alter fixed effects and whole-firm mover exclusions even when S/C/B/N stays unchanged.
4. The active Stata sample-preparation branch uses hardcoded pollution flags different from R's stored I3 flags. Reading the same `pollution.dta` does not make the two branches definition-equivalent.
5. Main reports **818 I1 and 875 I3 firm-years in 2001–02** with different ASIF assignments under raw-versus-already-harmonized interpretations. These are user-supplied results from diagnostic 36, not recomputed here and not, by themselves, counts of proven misclassification.

## 1. Verified small-file facts

| Property | `Data/industry.dta` | `Data/pollution.dta` |
|---|---|---|
| Size | 6,465 bytes | 10,905 bytes |
| Rows / source year | 30 / every row `2005` | 30 / every row `2005` |
| Key | `cic2_code`, unique, no missing | `cic2`, unique, no missing |
| Exact key support | `13–37, 39–43` | Same; **38 is absent** |
| Fields | `year, cic2_code, cic2_name, SO2, COD, output` | Original fields renamed as below, plus six derived fields |
| Embedded Stata save timestamp | `12 Jan 2025 15:15` | `25 Mar 2026 15:36` |
| Dataset label / value-label dictionaries | Empty / none | Empty / none |

The timestamps are file-save metadata, not statistical reference dates or standards-effective dates. Neither file's metadata explicitly declares a classification edition, publication title, table number, or original source URL.

Original numeric storage: `year` int16; industry code int8; `SO2`, `COD`, and `output` float32. The industry name is a string. Variable labels identify emissions as **万吨** and output as **亿元**. Pollution-file renamings are `cic2_code → cic2`, `SO2 → SO2_emis`, and `COD → COD_emis`. The added fields are `SO2_output`, `COD_output` (float64) and `SO2_emis_4`, `COD_emis_4`, `SO2_output_4`, `COD_output_4` (int8).

After those renamings, all six original columns are exactly equal between files. There are no missing values in either file. Both stored intensities equal the stored emissions divided by stored output, with maximum absolute difference zero. Their unit is 10,000 tonnes per 100 million RMB; these are industry aggregates, not the units of the firm-level pollution outcomes.

Independent recomputation from the 30 lookup rows reproduces all four quartile variables using type-2 / averaged-inverted-CDF cutpoints and **strictly greater than a cutpoint** to move to the next group. There are zero mismatches. Each variable's quartile counts are `8, 7, 8, 7`. Each industry receives one vote; neither firm counts nor sector output weight these cutpoints. This checks the stored values, not the authenticity of the underlying statistical source.

### Code/name fingerprint and exact exposure groups

Selected names are read directly from the lookup:

| Code | Stored name | I1 | I3 |
|---|---|---|---|
| 29 | 橡胶制品业 | N | N |
| 30 | 塑料制品业 | N | N |
| 31 | 非金属矿物制品业 | S | S |
| 37 | 交通运输设备制造业 | N | N |
| 39 | 电气机械及器材制造业 | N | N |
| 40 | 通信设备、计算机及其他电子设备制造业 | N | N |
| 41 | 仪器仪表及文化、办公用机械制造业 | N | N |
| 42 | 工艺品及其他制造业 | N | N |
| 43 | 废弃资源和废旧材料回收加工业 | N | N |

I1 uses top-quartile **emissions/output**; I3 uses top-quartile **total emissions**. S means SO2-high only, C COD-high only, B both high, and N neither high. N does **not** mean clean, zero-emitting, or unregulated.

| Definition | S | C | B | N |
|---|---|---|---|---|
| I1 | 25,31,32,33 | 13,14,15,27 | 22,26,28 | 16,17,18,19,20,21,23,24,29,30,34,35,36,37,39,40,41,42,43 |
| I3 | 25,31,33 | 13,14,15 | 17,22,26,32 | 16,18,19,20,21,23,24,27,28,29,30,34,35,36,37,39,40,41,42,43 |

Thus only `17,27,28,32` change group between these two definitions. Holding the lookup fixed while correcting firm keys is different from rebuilding the lookup or changing the sector universe.

## 2. Dependency and join audit

| Component | Verified behavior | Consequence / limit |
|---|---|---|
| [Stata lookup builder](D:/my-project/scripts/Stata/clean_pollution.do:30), lines 30–47 | Reads `industry.dta`; renames fields; divides emissions by output; runs four unweighted `xtile, nq(4)` operations; saves `pollution.dta`. No edition conversion, crosswalk, or year filter. | The input file supplies both the code meaning and the statistical universe. The current file happens to contain only 2005. |
| [Stata master](D:/my-project/scripts/Stata/00_master.do:66) | `clean_pollution.do` invocation is commented out; `01_sample_prep.do` is invoked at line 78. | A normal run can consume an existing lookup without rebuilding it. Today's builder is not a lineage certificate for an existing binary. |
| [Stata sample prep](D:/my-project/scripts/Stata/01_sample_prep.do:53), lines 53–72 | Copies `ind2` to `cic2`, retains matched lookup rows, then constructs hardcoded SO2/COD flags. | Numeric match only; its flags differ from both stored I1 and I3 (section 4). |
| [R01](D:/my-project/scripts/R/01_sample_prep.R:134), lines 134–156 | Converts ASIF `ind2` to integer `cic2`, drops lookup year, inner-joins on `cic2`; sets baseline pollution flags from emissions quartiles, i.e. **I3**. Saves the resulting analysis sample. | No edition conversion at this join. Unmatched codes disappear; valid but semantically wrong numbers pass. Intensity quartiles remain available for later I1 construction. |
| [R17](D:/my-project/scripts/R/17_joint_design_diagnostics.R:224), lines 224–260 | Builds I1/I3 from the lookup; checks stored quartiles against type-2 cutpoints; explicitly records one vote per industry and source-publication uncertainty. Earlier checks test key uniqueness, 2005, and ratios. | Its industry “crosswalk” is an exposure-definition table, not a 1994-to-2002 concordance. Checks establish numeric consistency, not firm-code meaning. |
| [R19](D:/my-project/scripts/R/19_stable_firm_benchmarks.R:64), lines 64–118 | Starts from R01's already joined analysis sample; excludes firms with observed industry/city changes before its own target/outcome eligibility; joins/reconstructs I1/I3 by `cic2`. | “Full history” here is the supplied analysis panel, after R01's inner join, not necessarily the original raw history. A coding revision can appear to be an industry move. |
| [R20](D:/my-project/scripts/R/20_industry_ladder_joint.R:69), lines 69–126 | Consumes R19's cached stayer sample/results/estimation samples, checks prior input hashes, and uses existing groups for restricted/full six-interaction designs. | Inherits upstream classification and selection. Cache consistency is not standards-validation or a fresh industry harmonization. |
| [R23](D:/my-project/scripts/R/23_cesd_pollution_behavior.R:94), lines 94–152 | Uses raw CESD `cic2_code` directly as integer `cic2`. Whole-firm invalid-assignment/industry-mover checks precede the inner pollution join; target and pre/post-support restrictions follow. | No explicit edition crosswalk. Unmatched history can affect whole-firm selection before disappearing at the manufacturing lookup join. |
| [R34](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:147), lines 147–231 | ASIF uses `ind2`; CESD uses `cic2_code`; both join the same lookup. ASIF mover checks follow city/industry joins; CESD checks precede its industry join. | Preserves different upstream selection orders. Its manifest explicitly says **“Spatial harmonization only”** at line 284; it does not certify industry harmonization. |

R19/R20 and CESD joint designs use industry-based fixed effects as well as pollution groups. A successful N-to-N code correction is therefore not necessarily econometrically neutral: industry-year / city-industry cells and stayer eligibility can change. No coefficient or sample-size impact was estimated here.

### What the upstream ASIF code does—and does not prove

[clean_ASIF.do, lines 54–64](D:/my-project/scripts/Stata/clean_ASIF.do:54) initializes `ind4 = cic4_code`, derives a firm-specific 2003 four-digit code, calls `cic4change94-02.do`, then takes the first two digits of `ind4` to construct `ind2`. The called file's heading explicitly says 1994 codes are unified to the 2002 edition. Rules generally apply to `year <= 2002`; ambiguous cases use the firm's 2003 code.

This proves conversion **intent and current code behavior**, not that incoming historical ASIF codes are raw 1994, that each ambiguous case is resolved, or that today's binary was generated by this version of the cleaner. Unmatched conditions leave the initialized original code in place. If input codes are already harmonized, applying a raw-code conversion again need not be valid. The subsequent deflator join also uses `ind2, year` ([lines 70–73](D:/my-project/scripts/Stata/clean_ASIF.do:70)), so rebuilding from an altered key could affect more than pollution flags; that numerical impact is outside this sidecar.

The separate `cic2&3change94-02.do` contains two-/three-digit rules, but no production `.do`/`.R` invocation was found by a literal filename search; the only current reference found was main's diagnostic 36 input list. In particular, `clean_ASIF.do` invokes the **four-digit** recoder, not this alternate file. Presence of both files does not demonstrate that missing four-digit cases received a two-digit fallback.

## 3. Bounded effects of sector recoding

The following are **mechanical comparisons of literal local rules against the frozen lookup**, not official certification of those rules or counts of affected firms. “Before” means naively looking up the source prefix as if it were already a lookup-vintage number. All listed rules apply to `year <= 2002`; conditional cases additionally require the stated 2003 code.

| Local four-digit rule | Two-digit change | I1 before → after | I3 before → after | Evidence / qualification |
|---|---|---|---|---|
| `2677 → 1494` | 26 → 14 | B → C | B → C | [Rule line 53](D:/my-project/scripts/Stata/cic4change94-02.do:53). |
| `2851 → 1755` | 28 → 17 | B → N | N → B | [Line 89](D:/my-project/scripts/Stata/cic4change94-02.do:89); direction differs between I1/I3. |
| `2676 → 2530` | 26 → 25 | B → S | B → S | [Line 131](D:/my-project/scripts/Stata/cic4change94-02.do:131). |
| `3654 → 2770` | 36 → 27 | N → C | N → N | [Line 168](D:/my-project/scripts/Stata/cic4change94-02.do:168). |
| `3420 → 3210` | 34 → 32 | N → S | N → B | [Line 202](D:/my-project/scripts/Stata/cic4change94-02.do:202). |
| `3532 → 3712` | 35 → 37 | N → N | N → N | [Line 310](D:/my-project/scripts/Stata/cic4change94-02.do:310); transport regrouping still changes industry identity. |
| `4011 → 3911` | 40 → 39 | N → N | N → N | [Line 336](D:/my-project/scripts/Stata/cic4change94-02.do:336); numerical prefix 40 cannot be assumed to mean lookup electronics in every vintage. |
| `4111 → 4011` | 41 → 40 | N → N | N → N | [Line 365](D:/my-project/scripts/Stata/cic4change94-02.do:365). |
| `4311 → 4211` | 43 → 42 | N → N | N → N | [Line 410](D:/my-project/scripts/Stata/cic4change94-02.do:410); legacy 43 must not automatically be labeled recycling. |
| `6290 → 4310 / 4320` | 62 → 43 | Unmatched → N | Unmatched → N | [Lines 507–508](D:/my-project/scripts/Stata/cic4change94-02.do:507), only if the corresponding 2003 code is 4310/4320. This is a join-support change. |
| `2423 → 2422 / 3753` | 24 → 24 / 37 | N → N | N → N | [Lines 442–443](D:/my-project/scripts/Stata/cic4change94-02.do:442), selected by the corresponding 2003 code; not a blanket two-digit mapping. |
| `4391 → 3752 / 3755 / 4240 / 4290` | 43 → 37 / 42 | N → N | N → N | [Lines 483–486](D:/my-project/scripts/Stata/cic4change94-02.do:483), conditional on the corresponding 2003 code. |

Specific requested sectors:

- **Rubber/plastics:** the lookup separately contains 29 and 30, both N under I1/I3. The recoder's rubber/plastics rules at [lines 170–181](D:/my-project/scripts/Stata/cic4change94-02.do:170) stay within those two-digit sectors; no general 29+30 merger is performed there. A correctly established mapping among N sectors leaves current high-exposure flags unchanged, but can change fixed effects/mover selection. Merging the pollution lookup sectors themselves would be a different operation: emissions/output must be aggregated and quartiles recomputed over a changed universe, with potential effects on other sectors. Neither operation was authorized or performed.
- **Electrical/electronics/transport:** listed rules supply concrete N-to-N examples, not blanket prefix conversions. Code 38 has no lookup row. Any incoming 38 will fail these inner joins unless transformed beforehand; its economic meaning cannot be recovered from the number alone. No post-2011 concordance is certified here.
- **Recycling:** lookup 43 means recycling; some local legacy-43 rules lead to 42 or 37, while a conditional legacy-62 rule leads into 43. The comment at [line 422](D:/my-project/scripts/Stata/cic4change94-02.do:422) about inability to match recycling must be read alongside the actual 6290 rules. It is not evidence for a universal exclusion or universal recode of all 43s.
- **Unresolved split conditions:** a missing/nonmatching 2003 reference is not evidence that the original prefix already has 2002 meaning. Whether such residual cases exist and how many survive each join is main's diagnostic question.

## 4. A separate, verified Stata/R definition discrepancy

[Stata sample prep, lines 67–72](D:/my-project/scripts/Stata/01_sample_prep.do:67) hardcodes SO2-high `{25,26,31,32,33}` and COD-high `{13,14,15,17,22,26,27}`. This produces:

- S = `{25,31,32,33}`; C = `{13,14,15,17,22,27}`; B = `{26}`; N = the remaining lookup codes.
- Relative to R's I3: `17 C→B`, `22 C→B`, `27 C→N`, and `32 S→B`.
- Relative to I1: `17 C→N`, `22 C→B`, and `28 N→B`.

The legacy [four-group graph script](<D:/my-project/scripts/Stata/graph_stat_4 groups_level.do:43>) also merges the lookup and then uses the old hardcoded groups. This is a verified source-code discrepancy, not a claim that current R results were generated by that Stata branch. Any claimed Stata/R replication must specify which exposure definition was used.

## 5. Documentation: justified statements versus overstatement

| Wording / location | Assessment |
|---|---|
| [Advisor slides, line 257](D:/my-project/Slides/advisor_meeting.tex:257): two-digit names follow GB/T 4754-2002 | Consistent with the lookup's internal code/name fingerprint. It does not establish source-publication provenance or harmonization of every ASIF/CESD firm-year. |
| [R01, line 148](D:/my-project/scripts/R/01_sample_prep.R:148): top quartile identifies heavy polluters “targeted by the 11th FYP” | Overstates what the lookup proves. These are research exposure groups derived from local 2005 statistics, not an independently verified official list of targeted sectors. |
| [Recoder comment, line 426](D:/my-project/scripts/Stata/cic4change94-02.do:426): split four-digit cases have essentially the same first two digits | Too broad as reassurance: the conditional 2423 and 4391 examples above change two-digit identity. Even N-to-N changes can affect selection and fixed effects. |
| [R17, lines 256–260](D:/my-project/scripts/R/17_joint_design_diagnostics.R:256): local lineage, original yearbook not yet verified | Appropriate qualification; retain it. A numeric crosswalk generated here does not resolve edition provenance. |
| [CESD report, lines 249–255](D:/my-project/scripts/R/23_cesd_pollution_report.R:249): early legacy text labels, preprocessing provenance unavailable, industry assignment provisional | Appropriate qualification. That report's 391-observation statement was not independently recalculated here. Text-label disagreement alone does not determine whether numbers are already harmonized or names are stale. |
| [R34 manifest, lines 282–284](D:/my-project/scripts/R/34_prepare_geography_2005_panels.R:282): differing mover-rule order; spatial harmonization only | Accurate scope boundary. A geography-2005 output must not be relabeled as industry-harmonized without separate evidence. |

No blanket assertion of completed ASIF-and-CESD industry harmonization was established in the reviewed documentation. Claims about *lookup names*, *stored quartile arithmetic*, and *harmonized prefectures* must not be expanded into that stronger claim. The repeated original-source caveats in R17 and the joint-definition literature review are substantive, not resolved by finding that ratios reproduce.

Suggested bounded wording: “Exposure groups are constructed from a local 2005 industry lookup whose code/name structure is consistent with GB/T 4754-2002. Firm industry-vintage harmonization and the original statistical publication remain subject to separate provenance checks.”

## 6. Priority findings and handoff limits

| ID / priority | Finding | Main dependencies |
|---|---|---|
| F1 / High | The lookup's intended edition is identifiable internally, but original publication and input/binary lineage are not established. | Lookup builder; upstream ASIF/CESD; all consumers. |
| F2 / High | Numeric key membership does not validate sector meaning; some conversions change groups or join support. | R01/17/19/23/34; R20 inherits. |
| F3 / High | N-to-N or edition-related code changes can alter fixed effects and whole-firm mover exclusion; filtering order differs by branch. | R19/20/23/34, with R01 upstream filtering. |
| F4 / High | Stata's hardcoded flags are not R I1/I3 even with an identical lookup. | Stata sample prep and legacy graph branch versus R01/17/19/23/34. |
| F5 / Medium | Policy-target language and two-digit split reassurance are stronger than verified evidence. | R01 comment and four-digit recoder comment. |

Priorities describe dependencies requiring resolution before a harmonization claim; they are not estimated error rates or regression results. The top three lineage/assignment/selection risks are F1–F3. This bounded review does not certify unrelated script logic or produce a general code-quality score.

Remaining questions for main/agent1: original 2005 publication/table and population coverage; authoritative edition/concordance validation; whether each ASIF/CESD source already incorporates conversion; binary build lineage; ambiguous-rule coverage; and downstream sample/group/FE changes. The reported 818/875 interpretation-sensitive firm-years demonstrate material sensitivity, but selecting the correct interpretation requires that provenance evidence. No blanket raw-code recoding, name-based reassignment, recycling exclusion, or generic prefix fallback follows from this report.

## 7. Verification and preservation

The two small files were read completely; their original-column equality, key support, ratios, and quartiles were checked in memory. Source scripts were inspected, not executed. SHA-256 hashes matched at the beginning and final read-only lookup check:

| File | SHA-256 |
|---|---|
| `Data/industry.dta` | `8283d34c4c72107218e47af1be9aa77615a73608bd1ad18794bc730c11be00e2` |
| `Data/pollution.dta` | `3259e416a5021a78f2c6f4a281299f7af2f45648152acd43dfe05466fc302863` |

No canonical data, scripts, existing reports, or concurrent agents' changes were modified. This report is the sole write from the pollution-dependency sidecar. No numerical firm-level diagnostics or models were rerun.
