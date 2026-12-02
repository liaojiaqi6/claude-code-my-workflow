*====================================*
* 02_ddd_baseline.do
* Program: Baseline DDD regressions
* Input:   ${data}/analysis_sample.dta
* Outputs: ${output}/baseline/ddd_baseline.tex      (no trends)
*          ${output}/baseline/ddd_baseline_trends.tex (province-group trends)
* Data:    2025-09
*====================================*
* Specifications:
*   (A) No trends:
*       y = β·X + α(city×year) + α(cic2×year) + α(city×cic2) + ε
*   (B) Province × pollution-group linear time trends:
*       y = β·X + γ·(prov×year_c×group) + α(city×year) + α(cic2×year) + α(city×cic2) + ε
*       Motivation: controls for differential pre-existing trends in high-target
*       provinces specific to each pollution-type industry group.
*   Both: clustered SE at province × cic2.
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
log using "${logs}/s`fn1'_ddd_baseline.log", text replace

use "${data}/analysis_sample.dta", clear

* Re-declare globals (in case run standalone)
global X CODTarget_Post_both SO2Target_Post_both ///
         CODTarget_Post_COD_only SO2Target_Post_SO2_only

* Province × pollution-group linear time trends
* Rationale: high-target cities cluster within provinces that share industrial
* composition and growth paths. Province-group trends (30×3 = 90 parameters)
* absorb the dominant source of differential pre-existing trajectories without
* the parameter explosion of city-group trends (300×3 = 900 parameters).
* Treatment remains city-level; trend control is at province-group level.
local trends "i.prov#c.year_c#i.both i.prov#c.year_c#i.COD_only i.prov#c.year_c#i.SO2_only"

eststo clear


*** (A) Baseline — no province trends
foreach y in lnemp lnoutput lnsales rprofit rva {
    eststo `y': reghdfe `y' $X, ///
        absorb(city#year cic2#year city#cic2) ///
        vce(cluster prov#cic2)
}

esttab lnemp lnoutput lnsales rprofit rva ///
    using "${output}/baseline/ddd_baseline.tex", replace ///
    booktabs label b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep($X) order($X) ///
    title("Baseline DDD: Effects of 11th FYP Environmental Targets on Firm Outcomes") ///
    mtitles("ln(Emp)" "ln(Output)" "ln(Sales)" "Real Profit" "Real VA") ///
    stats(N r2_within, fmt(0 3) ///
          labels("Observations" "Within R\textsuperscript{2}")) ///
    addnotes("All specifications absorb city\$\times\$year, industry\$\times\$year," ///
             "and city\$\times\$industry fixed effects." ///
             "Standard errors clustered at province\$\times\$industry." ///
             "* p<0.10, ** p<0.05, *** p<0.01.")

eststo clear


*** (B) With province × pollution-group linear time trends
foreach y in lnemp lnoutput lnsales rprofit rva {
    eststo `y'_t: reghdfe `y' $X `trends', ///
        absorb(city#year cic2#year city#cic2) ///
        vce(cluster prov#cic2)
}

esttab lnemp_t lnoutput_t lnsales_t rprofit_t rva_t ///
    using "${output}/baseline/ddd_baseline_trends.tex", replace ///
    booktabs label b(3) se(3) star(* 0.10 ** 0.05 *** 0.01) ///
    keep($X) order($X) ///
    title("DDD with City\$\times\$Group Linear Trends") ///
    mtitles("ln(Emp)" "ln(Output)" "ln(Sales)" "Real Profit" "Real VA") ///
    stats(N r2_within, fmt(0 3) ///
          labels("Observations" "Within R\textsuperscript{2}")) ///
    addnotes("City\$\times\$pollution-group linear time trends included as controls." ///
             "All specifications absorb city\$\times\$year, industry\$\times\$year," ///
             "and city\$\times\$industry fixed effects." ///
             "Standard errors clustered at province\$\times\$industry." ///
             "* p<0.10, ** p<0.05, *** p<0.01.")

log close
