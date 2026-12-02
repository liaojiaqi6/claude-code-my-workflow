*====================================*
* 03_event_study.do
* Program: Event study + pre-trend test
* Input:   ${data}/analysis_sample.dta
* Outputs: ${output}/baseline/ES_*.tif          (no trends — baseline)
*          ${output}/baseline/ES_*_trends.tif   (with province-group trends)
*          ${output}/baseline/ES_pretrend.txt   (testparm p-values, both specs)
* Data:    2025-09
*====================================*
* Design:
*   - One regression per outcome with all 36 event dummies (4 groups × 9 periods)
*   - Reference period: t = -1 (2005), coded as zero
*   - Pre-trend test: testparm on pre5–pre2 for each group (both specs)
*   - Preferred spec: province × pollution-group linear time trends
*     to control for differential pre-existing trends in high-target provinces
*====================================*

* Paths inherited from 00_master.do globals: ${data}, ${scripts}, ${output}, ${logs}
* If running standalone, uncomment the block below:
* global root    "."
* global data    "${root}/Data"
* global scripts "${root}/scripts/Stata"
* global output  "${root}/output"
* global logs    "${root}/logs"

cap log close
local fn1 = subinstr("`c(current_date)'"," ","",3)
log using "${logs}/s`fn1'_event_study.log", text replace

use "${data}/analysis_sample.dta", clear

* Re-declare event-study global (in case run standalone)
global event COD_bothpre5-COD_bothpost4 SO2_bothpre5-SO2_bothpost4 ///
             COD_onlypre5-COD_onlypost4 SO2_onlypre5-SO2_onlypost4

* Province × pollution-group linear time trends (preferred spec)
* Rationale: high-target cities cluster within provinces that share industrial
* composition and growth paths. Province-group trends (30×3 = 90 parameters)
* absorb the dominant source of differential pre-existing trajectories without
* the parameter explosion of city-group trends (300×3 = 900 parameters).
* Treatment remains city-level; trend control is at province-group level.
local trends "i.prov#c.year_c#i.both i.prov#c.year_c#i.COD_only i.prov#c.year_c#i.SO2_only"


*** Shared coefplot display options
local ci_opts   "ciopts(lpattern(solid) recast(rcap) msize(medium))"
local sym_opts  "msymbol(smcircle) scheme(s1mono)"
local yref      "yline(0, lwidth(vthin) lpattern(dash) lcolor(teal))"
local xref      "xline(5.5, lwidth(vthin) lpattern(dash) lcolor(teal))"

*** Year labels for each group
local yl_codb "COD_bothpre5=`"2001"' COD_bothpre4=`"2002"' COD_bothpre3=`"2003"' COD_bothpre2=`"2004"' COD_bothpre1=`"2005"' COD_bothpost1=`"2006"' COD_bothpost2=`"2007"' COD_bothpost3=`"2008"' COD_bothpost4=`"2009"'"
local yl_so2b "SO2_bothpre5=`"2001"' SO2_bothpre4=`"2002"' SO2_bothpre3=`"2003"' SO2_bothpre2=`"2004"' SO2_bothpre1=`"2005"' SO2_bothpost1=`"2006"' SO2_bothpost2=`"2007"' SO2_bothpost3=`"2008"' SO2_bothpost4=`"2009"'"
local yl_codc "COD_onlypre5=`"2001"' COD_onlypre4=`"2002"' COD_onlypre3=`"2003"' COD_onlypre2=`"2004"' COD_onlypre1=`"2005"' COD_onlypost1=`"2006"' COD_onlypost2=`"2007"' COD_onlypost3=`"2008"' COD_onlypost4=`"2009"'"
local yl_so2c "SO2_onlypre5=`"2001"' SO2_onlypre4=`"2002"' SO2_onlypre3=`"2003"' SO2_onlypre2=`"2004"' SO2_onlypre1=`"2005"' SO2_onlypost1=`"2006"' SO2_onlypost2=`"2007"' SO2_onlypost3=`"2008"' SO2_onlypost4=`"2009"'"


*** Open pre-trend results file
tempname fh
file open `fh' using "${output}/baseline/ES_pretrend.txt", write replace
file write `fh' "Pre-trend joint F-test (H0: all pre-period coefs = 0)" _n
file write `fh' "Reference: 2005 (t=-1). Test window: 2001-2004 (t=-5 to t=-2)." _n
file write `fh' "========================================================" _n


*** Main loop: event study for each primary outcome
foreach y in lnemp lnoutput lnsales rprofit rva {

    di _n "================================"
    di "Event study: `y'"
    di "================================"

    foreach spec in notrend trend {

        * ---- Run regression ----
        if "`spec'" == "notrend" {
            local sfx ""
            local spec_label "No province trends"
            reghdfe `y' $event, ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }
        else {
            local sfx "_trends"
            local spec_label "Province x group trends"
            reghdfe `y' $event `trends', ///
                absorb(city#year cic2#year city#cic2) ///
                vce(cluster prov#cic2)
        }

        * ---- Pre-trend F-tests ----
        testparm COD_bothpre5 COD_bothpre4 COD_bothpre3 COD_bothpre2
        local p_cod_both = string(r(p), "%6.4f")
        testparm SO2_bothpre5 SO2_bothpre4 SO2_bothpre3 SO2_bothpre2
        local p_so2_both = string(r(p), "%6.4f")
        testparm COD_onlypre5 COD_onlypre4 COD_onlypre3 COD_onlypre2
        local p_cod_only = string(r(p), "%6.4f")
        testparm SO2_onlypre5 SO2_onlypre4 SO2_onlypre3 SO2_onlypre2
        local p_so2_only = string(r(p), "%6.4f")

        file write `fh' _n "[`y' — `spec_label']" _n
        file write `fh' "  COD x Both:  p = `p_cod_both'" _n
        file write `fh' "  SO2 x Both:  p = `p_so2_both'" _n
        file write `fh' "  COD only:    p = `p_cod_only'" _n
        file write `fh' "  SO2 only:    p = `p_so2_only'" _n

        * ---- Four coefplot panels ----
        * Use keep() rather than drop() so province×group trend coefficients
        * (i.prov#c.year_c#i.group) are excluded automatically
        coefplot, omit vertical ///
            keep(COD_both*) ///
            coeflabels(`yl_codb') xtitle("Year") ///
            `yref' `xref' `ci_opts' `sym_opts' ///
            title("COD x Both  (p-pre = `p_cod_both')")
        graph save "${output}/baseline/ES_COD_both_`y'`sfx'.gph", replace

        coefplot, omit vertical ///
            keep(SO2_both*) ///
            coeflabels(`yl_so2b') xtitle("Year") ///
            `yref' `xref' `ci_opts' `sym_opts' ///
            title("SO2 x Both  (p-pre = `p_so2_both')")
        graph save "${output}/baseline/ES_SO2_both_`y'`sfx'.gph", replace

        coefplot, omit vertical ///
            keep(COD_only*) ///
            coeflabels(`yl_codc') xtitle("Year") ///
            `yref' `xref' `ci_opts' `sym_opts' ///
            title("COD only  (p-pre = `p_cod_only')")
        graph save "${output}/baseline/ES_COD_only_`y'`sfx'.gph", replace

        coefplot, omit vertical ///
            keep(SO2_only*) ///
            coeflabels(`yl_so2c') xtitle("Year") ///
            `yref' `xref' `ci_opts' `sym_opts' ///
            title("SO2 only  (p-pre = `p_so2_only')")
        graph save "${output}/baseline/ES_SO2_only_`y'`sfx'.gph", replace

        graph combine ///
            "${output}/baseline/ES_COD_both_`y'`sfx'.gph" ///
            "${output}/baseline/ES_SO2_both_`y'`sfx'.gph" ///
            "${output}/baseline/ES_COD_only_`y'`sfx'.gph" ///
            "${output}/baseline/ES_SO2_only_`y'`sfx'.gph", ///
            ycommon col(2) imargin(0 0 0 0) ///
            title("`y' [`spec_label']") scheme(s1mono)
        graph export "${output}/baseline/ES_`y'`sfx'.tif", replace

    } // end foreach spec

} // end foreach y

file close `fh'

log close
