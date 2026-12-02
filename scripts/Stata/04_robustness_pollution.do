*====================================*
* 04_robustness_pollution.do
* Program: Robustness — alternative pollution industry definitions
* Input:   ${data}/analysis_sample.dta
* Outputs: ${output}/robust/pretrend_altA.txt   (non-overlapping: ind26 → COD only)
*          ${output}/robust/pretrend_altB.txt   (exclude ind26 entirely)
*          ${output}/robust/pretrend_altC.txt   (COD-only design, no SO2 dimension)
*          ${output}/robust/ES_*_altA.tif        (event study figures, Alt A)
*          ${output}/robust/ddd_altA.tex         (baseline table, Alt A)
*          ${output}/robust/ddd_altC.tex         (baseline table, Alt C)
* Data:    2025-09
*====================================*
* Motivation:
*   Baseline "Both" group = only ind2=26 (one industry). A single-industry group
*   cannot support province×group trend controls: the 30 trend parameters are
*   absorbed by cic2#year FEs × city FE interactions, leaving the pre-trend
*   problem unresolved. Three alternatives are tested:
*
*   Alt A — Non-overlapping groups
*     ind26 classified as COD-only (chemicals are primary water polluters in
*     China's regulatory framework; COD targets were the binding constraint).
*     SO2 = {25,31,32,33} only. "Both" group empty → clean 3-group DDD.
*
*   Alt B — Exclude ind26
*     Drop ind26 from both lists. Firms in ind26 enter the "neither" group.
*     Avoids any classification ambiguity for the overlap industry.
*
*   Alt C — COD-only design (2-group DD/DDD)
*     Drop SO2 dimension. Single treatment interaction:
*     CODTarget × Post × COD_industry. Cleanest identification.
*====================================*

* Paths inherited from 00_master.do globals
cap log close
local fn1 = subinstr("`c(current_date)'"," ","",3)
log using "${logs}/s`fn1'_robustness_pollution.log", text replace

use "${data}/analysis_sample.dta", clear

cap mkdir "${output}/robust"

* Province × pollution-group linear time trends
local trends "i.prov#c.year_c#i.both i.prov#c.year_c#i.COD_only i.prov#c.year_c#i.SO2_only"

*** Shared coefplot options
local ci_opts  "ciopts(lpattern(solid) recast(rcap) msize(medium))"
local sym_opts "msymbol(smcircle) scheme(s1mono)"
local yref     "yline(0, lwidth(vthin) lpattern(dash) lcolor(teal))"
local xref     "xline(5.5, lwidth(vthin) lpattern(dash) lcolor(teal))"

*** Year labels (shared across all alternatives)
local yl_codb "COD_bothpre5=`"2001"' COD_bothpre4=`"2002"' COD_bothpre3=`"2003"' COD_bothpre2=`"2004"' COD_bothpre1=`"2005"' COD_bothpost1=`"2006"' COD_bothpost2=`"2007"' COD_bothpost3=`"2008"' COD_bothpost4=`"2009"'"
local yl_so2b "SO2_bothpre5=`"2001"' SO2_bothpre4=`"2002"' SO2_bothpre3=`"2003"' SO2_bothpre2=`"2004"' SO2_bothpre1=`"2005"' SO2_bothpost1=`"2006"' SO2_bothpost2=`"2007"' SO2_bothpost3=`"2008"' SO2_bothpost4=`"2009"'"
local yl_codc "COD_onlypre5=`"2001"' COD_onlypre4=`"2002"' COD_onlypre3=`"2003"' COD_onlypre2=`"2004"' COD_onlypre1=`"2005"' COD_onlypost1=`"2006"' COD_onlypost2=`"2007"' COD_onlypost3=`"2008"' COD_onlypost4=`"2009"'"
local yl_so2c "SO2_onlypre5=`"2001"' SO2_onlypre4=`"2002"' SO2_onlypre3=`"2003"' SO2_onlypre2=`"2004"' SO2_onlypre1=`"2005"' SO2_onlypost1=`"2006"' SO2_onlypost2=`"2007"' SO2_onlypost3=`"2008"' SO2_onlypost4=`"2009"'"


*=================================================================*
* ALT A: Non-overlapping groups — ind26 classified as COD-only
*   SO2_A = {25, 31, 32, 33}   (no ind26)
*   COD_A = {13,14,15,17,22,26,27}  (unchanged)
*   Both_A = empty (no overlap)
*=================================================================*

di _n "========================================"
di "ALT A: Non-overlapping — ind26 → COD-only"
di "========================================"

preserve

* Redefine groups
drop SO2 COD both COD_only SO2_only
gen SO2_A = (cic2 == 25 | cic2 == 31 | cic2 == 32 | cic2 == 33)
gen COD_A = (cic2 == 13 | cic2 == 14 | cic2 == 15 | cic2 == 17 | ///
             cic2 == 22 | cic2 == 26 | cic2 == 27)
gen both_A    = (COD_A == 1 & SO2_A == 1)   // should be 0 for all obs
gen COD_only_A = (COD_A == 1 & SO2_A == 0)
gen SO2_only_A = (SO2_A == 1 & COD_A == 0)

* Verify no overlap
count if both_A == 1
if r(N) > 0 {
    di as error "WARNING: Alt A still has overlap. Check definitions."
}

* Rename for use with event dummies
rename SO2_only_A SO2_only
rename COD_only_A COD_only
rename both_A     both

* Rebuild treatment interactions
drop CODTarget_Post_both SO2Target_Post_both CODTarget_Post_COD_only SO2Target_Post_SO2_only
gen CODTarget_Post_both     = CODTarget * Post * both        // zero (no overlap)
gen SO2Target_Post_both     = SO2Target * Post * both        // zero
gen CODTarget_Post_COD_only = CODTarget * Post * COD_only
gen SO2Target_Post_SO2_only = SO2Target * Post * SO2_only

label variable CODTarget_Post_both     "COD target × Post × Both"
label variable SO2Target_Post_both     "SO2 target × Post × Both"
label variable CODTarget_Post_COD_only "COD target × Post × COD only"
label variable SO2Target_Post_SO2_only "SO2 target × Post × SO2 only"

global X_A CODTarget_Post_COD_only SO2Target_Post_SO2_only

* Rebuild event dummies
drop COD_bothpre* COD_bothpost* SO2_bothpre* SO2_bothpost* ///
     COD_onlypre* COD_onlypost* SO2_onlypre* SO2_onlypost* x1-x9
tab year, gen(x)

* COD-only group (no "both" in Alt A)
gen COD_onlypre5  = CODTarget * x1 * COD_only
gen COD_onlypre4  = CODTarget * x2 * COD_only
gen COD_onlypre3  = CODTarget * x3 * COD_only
gen COD_onlypre2  = CODTarget * x4 * COD_only
gen COD_onlypre1  = 0
gen COD_onlypost1 = CODTarget * x6 * COD_only
gen COD_onlypost2 = CODTarget * x7 * COD_only
gen COD_onlypost3 = CODTarget * x8 * COD_only
gen COD_onlypost4 = CODTarget * x9 * COD_only

* SO2-only group
gen SO2_onlypre5  = SO2Target * x1 * SO2_only
gen SO2_onlypre4  = SO2Target * x2 * SO2_only
gen SO2_onlypre3  = SO2Target * x3 * SO2_only
gen SO2_onlypre2  = SO2Target * x4 * SO2_only
gen SO2_onlypre1  = 0
gen SO2_onlypost1 = SO2Target * x6 * SO2_only
gen SO2_onlypost2 = SO2Target * x7 * SO2_only
gen SO2_onlypost3 = SO2Target * x8 * SO2_only
gen SO2_onlypost4 = SO2Target * x9 * SO2_only

global event_A COD_onlypre5-COD_onlypost4 SO2_onlypre5-SO2_onlypost4

* Province × group trends (only 2 groups now)
local trends_A "i.prov#c.year_c#i.COD_only i.prov#c.year_c#i.SO2_only"

* ---- Pre-trend results file ----
tempname fhA
file open `fhA' using "${output}/robust/pretrend_altA.txt", write replace
file write `fhA' "Alt A: Non-overlapping groups (ind26 → COD-only)" _n
file write `fhA' "SO2 = {25,31,32,33}; COD = {13,14,15,17,22,26,27}; no overlap" _n
file write `fhA' "Province x group trends. Reference: 2005. Test: 2001-2004." _n
file write `fhA' "========================================================" _n

foreach y in lnemp lnoutput lnsales rprofit rva {

    foreach spec in notrend trend {

        if "`spec'" == "notrend" {
            local sfxA ""
            local slabelA "No trends"
            reghdfe `y' $event_A, ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        else {
            local sfxA "_trends"
            local slabelA "Prov x group trends"
            reghdfe `y' $event_A `trends_A', ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }

        testparm COD_onlypre5 COD_onlypre4 COD_onlypre3 COD_onlypre2
        local p_cod = string(r(p), "%6.4f")
        testparm SO2_onlypre5 SO2_onlypre4 SO2_onlypre3 SO2_onlypre2
        local p_so2 = string(r(p), "%6.4f")

        file write `fhA' _n "[`y' — `slabelA']" _n
        file write `fhA' "  COD only:  p = `p_cod'" _n
        file write `fhA' "  SO2 only:  p = `p_so2'" _n

        * Event study plots (with trends only — that's the preferred spec)
        if "`spec'" == "trend" {

            coefplot, omit vertical keep(COD_only*) ///
                coeflabels(`yl_codc') xtitle("Year") ///
                `yref' `xref' `ci_opts' `sym_opts' ///
                title("COD only  (p-pre = `p_cod')")
            graph save "${output}/robust/ES_COD_only_`y'_altA.gph", replace

            coefplot, omit vertical keep(SO2_only*) ///
                coeflabels(`yl_so2c') xtitle("Year") ///
                `yref' `xref' `ci_opts' `sym_opts' ///
                title("SO2 only  (p-pre = `p_so2')")
            graph save "${output}/robust/ES_SO2_only_`y'_altA.gph", replace

            graph combine ///
                "${output}/robust/ES_COD_only_`y'_altA.gph" ///
                "${output}/robust/ES_SO2_only_`y'_altA.gph", ///
                ycommon col(2) imargin(0 0 0 0) ///
                title("`y' [Alt A — non-overlapping]") scheme(s1mono)
            graph export "${output}/robust/ES_`y'_altA.tif", replace
        }
    }
}

file close `fhA'

* DDD regression table for Alt A
eststo clear
foreach y in lnemp lnoutput lnsales rprofit rva {
    eststo `y'_A: reghdfe `y' $X_A `trends_A', ///
        absorb(city#year cic2#year city#cic2) ///
        vce(cluster prov#cic2)
}
esttab lnemp_A lnoutput_A lnsales_A rprofit_A rva_A ///
    using "${output}/robust/ddd_altA.tex", replace ///
    booktabs label b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep($X_A) order($X_A) ///
    title("Alt A: Non-overlapping Groups (ind26 → COD-only)") ///
    mtitles("ln(Emp)" "ln(Output)" "ln(Sales)" "Real Profit" "Real VA") ///
    stats(N r2_within, fmt(0 3) labels("Observations" "Within R\textsuperscript{2}")) ///
    addnotes("Province×group linear trends included." ///
             "city×year, industry×year, city×industry FEs absorbed." ///
             "SE clustered at province×industry." ///
             "* p<0.10, ** p<0.05, *** p<0.01.")

restore


*=================================================================*
* ALT B: Exclude ind26 from both groups
*   SO2_B = {25, 31, 32, 33}
*   COD_B = {13, 14, 15, 17, 22, 27}  (ind26 dropped)
*   Firms in ind26 enter the "neither" group
*=================================================================*

di _n "========================================"
di "ALT B: Exclude ind26 entirely"
di "========================================"

preserve

drop SO2 COD both COD_only SO2_only
gen SO2_B = (cic2 == 25 | cic2 == 31 | cic2 == 32 | cic2 == 33)
gen COD_B = (cic2 == 13 | cic2 == 14 | cic2 == 15 | cic2 == 17 | ///
             cic2 == 22 | cic2 == 27)

rename SO2_B SO2_only
gen COD_only = COD_B
gen both = 0

drop CODTarget_Post_both SO2Target_Post_both CODTarget_Post_COD_only SO2Target_Post_SO2_only
gen CODTarget_Post_COD_only = CODTarget * Post * COD_only
gen SO2Target_Post_SO2_only = SO2Target * Post * SO2_only

global X_B CODTarget_Post_COD_only SO2Target_Post_SO2_only

drop COD_bothpre* COD_bothpost* SO2_bothpre* SO2_bothpost* ///
     COD_onlypre* COD_onlypost* SO2_onlypre* SO2_onlypost* x1-x9
tab year, gen(x)

gen COD_onlypre5  = CODTarget * x1 * COD_only
gen COD_onlypre4  = CODTarget * x2 * COD_only
gen COD_onlypre3  = CODTarget * x3 * COD_only
gen COD_onlypre2  = CODTarget * x4 * COD_only
gen COD_onlypre1  = 0
gen COD_onlypost1 = CODTarget * x6 * COD_only
gen COD_onlypost2 = CODTarget * x7 * COD_only
gen COD_onlypost3 = CODTarget * x8 * COD_only
gen COD_onlypost4 = CODTarget * x9 * COD_only

gen SO2_onlypre5  = SO2Target * x1 * SO2_only
gen SO2_onlypre4  = SO2Target * x2 * SO2_only
gen SO2_onlypre3  = SO2Target * x3 * SO2_only
gen SO2_onlypre2  = SO2Target * x4 * SO2_only
gen SO2_onlypre1  = 0
gen SO2_onlypost1 = SO2Target * x6 * SO2_only
gen SO2_onlypost2 = SO2Target * x7 * SO2_only
gen SO2_onlypost3 = SO2Target * x8 * SO2_only
gen SO2_onlypost4 = SO2Target * x9 * SO2_only

global event_B COD_onlypre5-COD_onlypost4 SO2_onlypre5-SO2_onlypost4
local trends_B "i.prov#c.year_c#i.COD_only i.prov#c.year_c#i.SO2_only"

tempname fhB
file open `fhB' using "${output}/robust/pretrend_altB.txt", write replace
file write `fhB' "Alt B: Exclude ind26 from all pollution groups" _n
file write `fhB' "SO2 = {25,31,32,33}; COD = {13,14,15,17,22,27}; ind26 → neither" _n
file write `fhB' "Province x group trends. Reference: 2005. Test: 2001-2004." _n
file write `fhB' "========================================================" _n

foreach y in lnemp lnoutput lnsales rprofit rva {

    foreach spec in notrend trend {
        if "`spec'" == "notrend" {
            local slabelB "No trends"
            reghdfe `y' $event_B, ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        else {
            local slabelB "Prov x group trends"
            reghdfe `y' $event_B `trends_B', ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        testparm COD_onlypre5 COD_onlypre4 COD_onlypre3 COD_onlypre2
        local p_cod = string(r(p), "%6.4f")
        testparm SO2_onlypre5 SO2_onlypre4 SO2_onlypre3 SO2_onlypre2
        local p_so2 = string(r(p), "%6.4f")

        file write `fhB' _n "[`y' — `slabelB']" _n
        file write `fhB' "  COD only (excl. ind26):  p = `p_cod'" _n
        file write `fhB' "  SO2 only:                p = `p_so2'" _n

        * Event study figures (trends spec only)
        if "`spec'" == "trend" {

            coefplot, omit vertical keep(COD_only*) ///
                coeflabels(`yl_codc') xtitle("Year") ///
                `yref' `xref' `ci_opts' `sym_opts' ///
                title("COD only (excl. ind26)  (p-pre = `p_cod')")
            graph save "${output}/robust/ES_COD_only_`y'_altB.gph", replace

            coefplot, omit vertical keep(SO2_only*) ///
                coeflabels(`yl_so2c') xtitle("Year") ///
                `yref' `xref' `ci_opts' `sym_opts' ///
                title("SO2 only  (p-pre = `p_so2')")
            graph save "${output}/robust/ES_SO2_only_`y'_altB.gph", replace

            graph combine ///
                "${output}/robust/ES_COD_only_`y'_altB.gph" ///
                "${output}/robust/ES_SO2_only_`y'_altB.gph", ///
                ycommon col(2) imargin(0 0 0 0) ///
                title("`y' [Alt B — excl. ind26]") scheme(s1mono)
            graph export "${output}/robust/ES_`y'_altB.tif", replace
        }
    }
}

file close `fhB'
restore


*=================================================================*
* ALT C: COD-only design — drop SO2 dimension entirely
*   Single treatment: CODTarget × Post × COD_industry
*   COD = {13,14,15,17,22,26,27}  (baseline definition unchanged)
*   Comparison: non-COD-intensive industries
*   Province × COD_only trends only (1 group, 30 params)
*=================================================================*

di _n "========================================"
di "ALT C: COD-only design"
di "========================================"

preserve

* Use baseline COD definition but collapse to single treatment
drop SO2 COD both COD_only SO2_only
gen COD_C = (cic2 == 13 | cic2 == 14 | cic2 == 15 | cic2 == 17 | ///
             cic2 == 22 | cic2 == 26 | cic2 == 27)

drop CODTarget_Post_both SO2Target_Post_both CODTarget_Post_COD_only SO2Target_Post_SO2_only
gen CODTarget_Post_COD = CODTarget * Post * COD_C
label variable CODTarget_Post_COD "COD target × Post × COD-intensive"

global X_C CODTarget_Post_COD

rename COD_C COD_only
local trends_C "i.prov#c.year_c#i.COD_only"

drop COD_bothpre* COD_bothpost* SO2_bothpre* SO2_bothpost* ///
     COD_onlypre* COD_onlypost* SO2_onlypre* SO2_onlypost* x1-x9
tab year, gen(x)

gen COD_onlypre5  = CODTarget * x1 * COD_only
gen COD_onlypre4  = CODTarget * x2 * COD_only
gen COD_onlypre3  = CODTarget * x3 * COD_only
gen COD_onlypre2  = CODTarget * x4 * COD_only
gen COD_onlypre1  = 0
gen COD_onlypost1 = CODTarget * x6 * COD_only
gen COD_onlypost2 = CODTarget * x7 * COD_only
gen COD_onlypost3 = CODTarget * x8 * COD_only
gen COD_onlypost4 = CODTarget * x9 * COD_only

global event_C COD_onlypre5-COD_onlypost4

tempname fhC
file open `fhC' using "${output}/robust/pretrend_altC.txt", write replace
file write `fhC' "Alt C: COD-only design (single treatment, no SO2 dimension)" _n
file write `fhC' "COD = {13,14,15,17,22,26,27}; treatment = CODTarget × Post × COD" _n
file write `fhC' "Province x COD_only trends (30 params). Reference: 2005. Test: 2001-2004." _n
file write `fhC' "========================================================" _n

foreach y in lnemp lnoutput lnsales rprofit rva {
    foreach spec in notrend trend {
        if "`spec'" == "notrend" {
            local slabelC "No trends"
            reghdfe `y' $event_C, ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        else {
            local slabelC "Prov x COD trends"
            reghdfe `y' $event_C `trends_C', ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        testparm COD_onlypre5 COD_onlypre4 COD_onlypre3 COD_onlypre2
        local p_cod = string(r(p), "%6.4f")

        file write `fhC' _n "[`y' — `slabelC']" _n
        file write `fhC' "  COD-intensive:  p = `p_cod'" _n
    }

    * Event study figures for Alt C (trends spec only)
    reghdfe `y' $event_C `trends_C', ///
        absorb(city#year cic2#year city#cic2) ///
        vce(cluster prov#cic2)
    testparm COD_onlypre5 COD_onlypre4 COD_onlypre3 COD_onlypre2
    local p_cod = string(r(p), "%6.4f")

    coefplot, omit vertical keep(COD_only*) ///
        coeflabels(`yl_codc') xtitle("Year") ///
        `yref' `xref' `ci_opts' `sym_opts' ///
        title("COD-intensive  (p-pre = `p_cod')")
    graph export "${output}/robust/ES_`y'_altC.tif", replace
}

file close `fhC'

* DDD regression table for Alt C
eststo clear
foreach y in lnemp lnoutput lnsales rprofit rva {
    eststo `y'_C: reghdfe `y' $X_C `trends_C', ///
        absorb(city#year cic2#year city#cic2) ///
        vce(cluster prov#cic2)
}
esttab lnemp_C lnoutput_C lnsales_C rprofit_C rva_C ///
    using "${output}/robust/ddd_altC.tex", replace ///
    booktabs label b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep($X_C) order($X_C) ///
    title("Alt C: COD-Only Design") ///
    mtitles("ln(Emp)" "ln(Output)" "ln(Sales)" "Real Profit" "Real VA") ///
    stats(N r2_within, fmt(0 3) labels("Observations" "Within R\textsuperscript{2}")) ///
    addnotes("Province×COD-group linear trends included." ///
             "city×year, industry×year, city×industry FEs absorbed." ///
             "SE clustered at province×industry." ///
             "* p<0.10, ** p<0.05, *** p<0.01.")

restore

log close
