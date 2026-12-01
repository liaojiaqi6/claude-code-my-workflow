# Joint environmental targets: replication specification register

Date: 2026-10-21. Scope: establish what to reproduce, not estimate effects yet.

**Subsequent researcher decisions (2026-10-21):** City-target provenance is
confirmed by the researcher: mostly official websites, supplemented by
information-disclosure applications. Accept this provenance for estimation;
it is not a claim that every source document was independently reauthenticated.
The wider county/prefecture audit is deferred. The first regression pass excludes
firms with observed two-digit-industry or harmonized-city changes; pre-policy
frozen assignment is a later check. Its city-target benchmarks are adaptations,
not the faithful paper replications whose missing inputs are listed below.

## Bottom line

Start with a faithful single-target benchmark and its published second-target
robustness specification. Then change the industry comparison and the treatment
model one component at a time, on a common sample. A coefficient change alone
does not establish bias: changing the sample can change the estimand.

Do not claim that the literature has never studied simultaneous SO2 and COD
regulation. Record P4 below is a direct predecessor. The proposed contribution
must instead demonstrate what explicit city-level target support and disjoint
industry comparisons add to identification and interpretation.

Status terminology:

- **Specification verified**: the cited equation/table was inspected; this does
  not mean its data or original code are available locally.
- **Partial**: substantive details remain unverified; do not fill them in from
  another paper or silently call an adaptation a replication.
- **Adaptation**: an explicitly changed geography, period, exposure, sample,
  outcome, or fixed-effect structure.

## P1. Liao and Zhang (2024): priority SO2 benchmark and COD-control comparison

*Environmental regulation and manufacturing employment: Evidence from China's
Eleventh Five-Year Plan*, China Economic Review 87, 102226.

**Specification verified:** Eq. (1), Table 3, and Table 4 column (4).

\[
\log Emp_{ijpt}=\beta T^S_p Post_t H^S_j+
\mu_{pt}+\delta_{jt}+\pi_{pj}+X_{dt}+\varepsilon_{ijpt}.
\]

Firm observations, 2001–2009; Post begins 2006. The target is continuous and
provincial. Industry exposure is the top quartile of **2003–2005 average total
SO2 emissions**, not emission intensity. Fixed effects are province-year,
industry-year and province-industry; inference clusters province-industry.
Controls interact 2005 employment, output and age deciles with year dummies.
The lower-emission industries form the comparison group. Table 4(4) adds
\(T^C_p Post_t H^C_j\), using the analogous COD top-quartile definition.
Figure 4's median splits are descriptive, not the baseline treatment definition.
[Primary publisher text](https://doi.org/10.1016/j.chieco.2024.102226).

**Our implementation prerequisites:** original provincial targets; 2003–2004
industry emissions; original code-list/tie conventions; matching sample and
decile-construction rules. The local 2005 I3 indicator is only a proxy. Replacing
province targets with observed city targets is a separate adaptation.

## P2. Shi and Xu (2018): continuous industry-exposure benchmark

*Environmental regulation and firm exports: Evidence from the eleventh Five-Year
Plan in China*, JEEM 89, 187–200.

**Specification verified:** Section 4, Eq. (1), Table 2 OLS; Table 3 IV is a
separate reproduction target.

\[
Y_{pjt}=\beta\log T^S_p Post_t\log E^S_j+
\mu_{pt}+\pi_{pj}+\delta_{jt}+\varepsilon_{pjt}.
\]

Province-industry-year cells, 2002–2009. Outcomes are exporter share and the log
of exporters' average export value. Exposure is 2003–2005 average total SO2;
industries are harmonized to GB/T 4754-1994. Cell firm counts supply analytical
weights; standard errors cluster province-industry. The IV uses ventilation in
place of the target in the interaction. The inspected baseline does not include
a COD interaction. [Primary full text, pp. 191–194](https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf).

**Our implementation prerequisites:** historical industry crosswalk, original
exposure series and provincial targets, export sample construction and IV data.
The paper reports zero targets but writes log(Target): resolve its zero handling
from original code/appendix before implementation. Do not assume log(1+Target),
especially for the signed city targets. Adding COD here would be our extension,
not a verified published robustness specification.

## P3. Fan et al.: COD benchmark, with explicit version separation

*Going green in China: Firms' responses to stricter environmental regulations*.
The published version is CJE 58(1), 385–410 (2025). The publisher links a
[replication deposit](https://doi.org/10.5683/SP3/KLJJDZ); its contents were not
retrieved in this pass. [Publisher record](https://onlinelibrary.wiley.com/doi/abs/10.1111/caje.12756).

**Specification verified for the 2019 working paper only:** Eqs. (4), (5), (7),
Tables 2–3, and Appendix Table A2.

\[
y_{it}=\beta_1R_cPost_t+\beta_2R_cPost_t Dirty_j+
\beta_3Post_t Dirty_j+\gamma Z_{c,t-1}+\phi_i+\phi_t+\epsilon_{it}.
\]

\(R_c\) is a constructed **absolute COD reduction amount**, allocated from the
provincial amount using industry-weighted city/province output shares across 39
industries; five separately listed cities use their stated targets. Dirty is the
industry's **2005 COD emissions share**, not a binary indicator or emissions/output.
Outcomes include log COD, output and COD/output. Firm and year fixed effects;
city clustering; lagged city log GDP per capita and population controls.
AESPF covers 2001–2010, while the matched ASIF sample covers 2001–2009.
[2019 primary full text, pp. 12–18, 23–24](https://gps.ucsd.edu/_files/faculty/graff-zivin/graff-zivin_research_wp26540-2019.pdf).

**Our implementation prerequisites:** 39-industry allocation inputs, provincial
absolute targets, environmental firm data and matched sample; compare the final
published code before reproducing the final article. Our city target rates and
30-industry manufacturing denominator are not equivalent inputs. No claim is
made here about a final-version SO2 control.

## P4. Huang et al. (2023): mandatory closest-predecessor comparison

*Coordination or contradiction: Evidence from water and air pollution regulation
in China*, Energy Economics 127, 107048.

**Partial.** The publisher confirms simultaneous SO2/COD analysis, provincial
mandates, ex-ante firm pollution variation and an interaction term, using
ASIF–ESR data for 2001–2009. It studies cross-pollutant responses and mechanisms.
The accessible preview does **not** establish the exact Eqs. (1)–(4), exposure
construction, fixed effects, clustering or sample restrictions.
[Primary publisher preview](https://www.sciencedirect.com/science/article/abs/pii/S0140988323005467).

The [2022 SSRN version](https://papers.ssrn.com/sol3/papers.cfm?abstract_id=4291678)
describes DDD, whereas the published abstract describes DID. Do not infer that
their specifications are identical. Retrieve the final full text and supplement
before coding this benchmark or asserting novelty over it.

**Attribution correction:** the simultaneous-policy abstract encountered inside
the Jin et al. webpage belongs to Huang et al.'s citing article, not Jin et al.
It was initially misattributed in a progress update; this register supersedes it.

## P5. Wang and Xu (2022): separate-target productivity comparator

王贤彬、许婷君：《地方政府环境目标约束的企业生产率效应研究》,
经济科学 2022(5), 78–94.

**Equation verified, replication incomplete:** Eqs. (1)–(2), Table 1.

\[
\log TFP_{pijt}=\beta_0+\beta_1(T^k_pPost_t)
 +\beta_2(T^k_pPost_t)Polluting_j+\gamma X_{pijt}
 +\delta_p+\sigma_j+\theta_t+\epsilon_{pijt}.
\]

SO2 and COD enter separate reported specifications. Data cover 1998–2007;
Post starts in 2006. The sample retains 20 provinces with a common 20% energy
intensity target. Polluting is based on the listed-company environmental
verification industry catalogue, following Han et al. (2017), not separate
SO2/COD classifications. The equation includes province, industry and year
fixed effects, not firm or pairwise fixed effects. Controls span provincial,
industry and firm characteristics. Inference clustering remains unverified.
[Primary full text, pp. 84–87](https://ccj.pku.edu.cn/Article/DownLoad?id=340033294&type=ArticleFile).

**Our implementation prerequisites:** original catalogue mapping, TFP
construction, 1998–2000 data, control definitions and inference convention.
Do not silently replace the published FE structure with our preferred DDD model.

## P6. Jin, Liu and Chen (2022): secondary COD benchmark

*Why is COD pollution from Chinese manufacturing declining?—The role of
environmental regulation*, Journal of Cleaner Production 373, 133808.

**Partial.** The abstract verifies a COD-target DID using ASIF and pollution
emissions data. Exact equations, exposure scaling, fixed effects, clustering
and second-target controls are not established by the inspected preview.
[Primary publisher preview](https://www.sciencedirect.com/science/article/abs/pii/S0959652622033844).

**Action:** obtain the full paper before writing a replication script. Do not
substitute P3's model based on similarity of topic.

## What the literature does and does not establish

**Mechanisms:** distinguish output contraction, cleaner production and
pollutant-specific abatement. Their combination motivates allowing each target
to affect every exposure group; technological substitution is not known a priori.

**Empirical comparison:** the records above are intentionally not an effect-size
meta-analysis. Different outcomes, target units, geography and exposure measures
make direct coefficient comparisons misleading.

**Identification:** P1 and P2 supply explicit DDD benchmarks; P3 supplies a
different firm-FE COD design. P4 is direct prior work on simultaneous regulation.
None of this establishes that our proposed comparison group is unaffected.

**Open question for this project:** how much do estimated firm responses and
their interpretation change when both mandates and both exposure dimensions are
represented explicitly, while holding the estimation sample and FE fixed?
This is a testable question, not a presupposed failure of prior work.

## Controlled reproduction ladder to freeze before outcome estimation

1. **Faithful benchmark:** reproduce P1 Eq. (1)/Table 3 and Table 4(4), after
   resolving input gaps. Preserve original geography, industry years, sample,
   controls and inference. Record any unavoidable adaptation in the table title.
2. **City-target adaptation:** swap only the target geography and corresponding
   location FE. This changes the identifying variation; report it separately.
3. **Broad industry comparisons:** SO2 S+B versus C+N; COD C+B versus S+N.
4. **Change only the reference group:** S+B versus N; C+B versus N. Distinguish
   removal of the other-only group from removal of jointly exposed industries.
5. **Exclusive-industry comparisons:** S versus N; C versus N. Estimate both
   target interactions within each restricted sample unless a substantive
   exclusion restriction justifies setting the cross-target effect to zero.
6. **Joint six-term model:** both targets interacted with Post and each of S, C,
   B; N omitted; city-year, industry-year and city-industry FE. These are
   differential effects relative to N, not absolute policy effects.

Within each step, preserve a common sample across one-target, additive-control
and joint models. Compare specifications on both their own and the common sample
when restrictions differ. Outcome-specific missingness must be counted. Adding
Target × Post alone has no identifying role under city-year FE; the relevant
controls involve differential industry exposure. Adding target-product terms
would be a later extension requiring a new support check.

## Industry crosswalk documentation

The generated `output/joint_design/tables/industry_crosswalk.csv` contains all 30
manufacturing industries, raw 2005 quantities, stored quartiles, I1/I3 groups,
median/tercile alternatives, and separately labelled documentary indicators.

- Local I1/I3 use one industry per quantile; stored quartiles are reproduced
  exactly using R type 2 with strict `>` cutoffs. Do not replace these with
  default R type-7 quartiles without reporting the changed definition.
- “N” means below the chosen high-exposure cutoffs for both pollutants. It does
  not mean zero emissions or no regulation.
- The original statistical publication behind `industry.dta` is still unknown.
  Local arithmetic and consistency checks are not provenance verification.
- Script 12's “SEPA/MEP official list” has no document citation; it is retained
  as `legacy_reg_list_UNVERIFIED`, never promoted to a verified baseline.
- The [State Council's 2007 environmental plan](https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676435.shtml)
  names water priorities including paper, brewing, chemicals and textiles/dyeing,
  and air priorities including steel, nonferrous metals, petrochemicals and
  building materials. These motivate partial two-digit mappings, not a complete
  pollutant-specific treatment list. The document postdates onset; unnamed
  sectors are not demonstrated clean controls. Its 2018 webpage path is not
  its policy issuance year.

## Immediate decisions supported by the diagnostics

After the verified county-geography correction on 2026-10-21, the untrimmed
eligible sample has 305 cities and 1,046,999 firm-years. National
median regimes contain 94 HH, 58 HL, 57 LH and 96 LL cities (SO2 first). Quartile
extremes retain only 92 cities, with 17 HL and 15 LH. Thus a median-based display
is a useful first support summary; this does not select it as the main estimand.

Raw city target correlation is 0.295; within-province correlation is 0.164. The
six-term residualized design is full rank for I1/I3 in every tested transform,
but leverage is concentrated: Zhangzhou, Chengdu and Huizhou account for about
38% of I1's raw-target treatment leverage. Verify their target records before
interpreting any continuous-target regression. This is design leverage, not
evidence that these cities drive an outcome effect.

Four industries change group from I1 to I3: textiles (17), pharmaceuticals (27),
chemical fibres (28), and ferrous metals (32). The median-intensity split leaves
only one SO2-only industry and one COD-only industry; a larger high-emission
group need not yield stronger exclusive-industry identification.

Missing targets remove 4,069 firm-years. The 29 province/city mismatches traced
to `4522 -> 4213` were corrected using verified historical county codes: 15 go
to Liuzhou (4502), 14 to Laibin (4513). They are now eligible, with zero remaining
province conflicts. See `quality_reports/geography_liuzhou_correction.md` for
the sources and validation; other within-province mappings are not fully audited.
Also, 27,489 firms in the raw panel change observed two-digit industry. Freeze
pre-policy firm assignment and define entrant treatment before causal estimation.

## Retrieval and reproducibility record

The bounded search covered primary publisher pages, author/university copies,
NBER/SSRN records and the official policy document. Publisher previews/search
extracts were used where direct full-text access failed; unknown fields remain
explicit. No original replication package was executed and no outcome regression
was run. This is not an exhaustive systematic literature review.

Source locators and retrieval status are in
`quality_reports/joint_target_source_ledger.csv`; verified bibliographic metadata
has been appended to the central `Bibliography_base.bib`. Literature definitions
requiring unavailable years or denominators are listed in
`quality_reports/joint_target_replication_inputs.csv`, not imputed into I1/I3.
