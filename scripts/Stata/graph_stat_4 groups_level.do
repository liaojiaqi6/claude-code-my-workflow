*========================*
*Program: Baseline
*Data: 2025-09
*========================*

clear all
clear matrix
set more off

* Paths inherited from 00_master.do globals: ${data}, ${scripts}, ${output}, ${logs}
* If running standalone, uncomment the block below:
* global root    "."
* global data    "${root}/Data"
* global scripts "${root}/scripts/Stata"
* global output  "${root}/output"
* global logs    "${root}/logs"

global results  "${output}/baseline"

cap log close
local fn1 = subinstr("`c(current_date)'"," ","",3)
log using "${logs}/s`fn1'_baseline.log", text replace


***
use "${data}/ASIF0109.dta", clear

gen city = substr(region_6, 1, 4)
destring city prov, replace
replace city = 1100 if city == 1101 | city == 1102
replace city = 1200 if city == 1201 | city == 1202
replace city = 3100 if city == 3101 | city == 3102
replace city = 5000 if city == 5001 | city == 5002 | city == 5003
sort city year
drop if city == 4290 | city == 4690

run "${scripts}/citychange98-05.do"

merge m:1 city using "${data}/Target_11FYP.dta"
keep if _m==3
drop _m

gen		cic2 = ind2
merge m:1 cic2 using "${data}/pollution.dta"
keep if _merge==3
drop _merge

** gen variable
gen 	Post = 1 if year>2005
replace Post = 0 if year<2006

gen 	SO2Target = SO2_Target
gen 	CODTarget = COD_Target

gen 	SO2 = 1 if ind2 == 25 | ind2 == 26 | ind2 == 31 | ind2 == 32 | ind2 == 33
replace SO2 = 0 if SO2 ==.
gen 	COD = 1 if ind2 == 13 | ind2 == 14 | ind2 == 15 | ind2 == 17 | ind2 == 22 | ind2 == 26 | ind2 == 27
replace COD = 0 if COD ==.

gen 	COD_only = 1 if SO2 == 0 & COD == 1
replace COD_only = 0 if COD_only == .
gen 	SO2_only = 1 if COD == 0 & SO2 == 1
replace SO2_only = 0 if SO2_only == .
gen 	both  = 1 if COD == 1 & SO2 == 1
replace both  = 0 if both == .

gen CODTarget_Post_both  = CODTarget*Post*both
gen SO2Target_Post_both  = SO2Target*Post*both
gen CODTarget_Post_COD_only = CODTarget*Post*COD_only
gen SO2Target_Post_SO2_only = SO2Target*Post*SO2_only

global X CODTarget_Post_both SO2Target_Post_both CODTarget_Post_COD_only SO2Target_Post_SO2_only

tab year, gen(x)
gen COD_bothpre5 = CODTarget*x1*both
gen COD_bothpre4 = CODTarget*x2*both
gen COD_bothpre3 = CODTarget*x3*both
gen COD_bothpre2 = CODTarget*x4*both
gen COD_bothpre1 = 0
gen COD_bothpost1 = CODTarget*x6*both
gen COD_bothpost2 = CODTarget*x7*both
gen COD_bothpost3 = CODTarget*x8*both
gen COD_bothpost4 = CODTarget*x9*both

gen SO2_bothpre5 = SO2Target*x1*both
gen SO2_bothpre4 = SO2Target*x2*both
gen SO2_bothpre3 = SO2Target*x3*both
gen SO2_bothpre2 = SO2Target*x4*both
gen SO2_bothpre1 = 0
gen SO2_bothpost1 = SO2Target*x6*both
gen SO2_bothpost2 = SO2Target*x7*both
gen SO2_bothpost3 = SO2Target*x8*both
gen SO2_bothpost4 = SO2Target*x9*both

gen COD_onlypre5 = CODTarget*x1*COD_only
gen COD_onlypre4 = CODTarget*x2*COD_only
gen COD_onlypre3 = CODTarget*x3*COD_only
gen COD_onlypre2 = CODTarget*x4*COD_only
gen COD_onlypre1 = 0
gen COD_onlypost1 = CODTarget*x6*COD_only
gen COD_onlypost2 = CODTarget*x7*COD_only
gen COD_onlypost3 = CODTarget*x8*COD_only
gen COD_onlypost4 = CODTarget*x9*COD_only

gen SO2_onlypre5 = SO2Target*x1*SO2_only
gen SO2_onlypre4 = SO2Target*x2*SO2_only
gen SO2_onlypre3 = SO2Target*x3*SO2_only
gen SO2_onlypre2 = SO2Target*x4*SO2_only
gen SO2_onlypre1 = 0
gen SO2_onlypost1 = SO2Target*x6*SO2_only
gen SO2_onlypost2 = SO2Target*x7*SO2_only
gen SO2_onlypost3 = SO2Target*x8*SO2_only
gen SO2_onlypost4 = SO2Target*x9*SO2_only

global event COD_bothpre5-COD_bothpost4 SO2_bothpre5-SO2_bothpost4 COD_onlypre5-COD_onlypost4 SO2_onlypre5-SO2_onlypost4 

gen lnemp    = ln(employment)
gen lnoutput = ln(routput)
gen lnsales  = ln(rsales)
gen lnfixed	 = ln(rfixed)


foreach i in lnemp{

* no
reghdfe `i' $X, absorb(city#year cic2#year city#cic2) vce(cluster prov#cic2)

outreg2 using "$results\baseline.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes) replace

* emp
reghdfe `i' $X, absorb(city#year cic2#year city#cic2 employment_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes) replace

* output
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 gross_output_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\output.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Output_decile-Year, Yes) replace

* age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Age_decile-Year, Yes) replace

* emp output
reghdfe `i' $X, absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-output.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Output_decile-Year, Yes) replace

* emp age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 employment_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Age_decile-Year, Yes) replace

* output age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\output-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Output_decile-Year, Yes, Age_decile-Year, Yes) replace

* sales age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 sales_revenue_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\sales-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Sales_decile-Year, Yes, Age_decile-Year, Yes) replace

* emp output age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-output-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Output_decile-Year, Yes, Age_decile-Year, Yes) replace
}


foreach i in lnemp lnfixed lnoutput lnsales ri1 rk1 rk3 rprofit rva tfp_op tfp_lp tfp_wp{

* no
reghdfe `i' $X, absorb(city#year cic2#year city#cic2) vce(cluster prov#cic2)

outreg2 using "$results\baseline.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes) append

* emp
reghdfe `i' $X, absorb(city#year cic2#year city#cic2 employment_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes) append

* output
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 gross_output_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\output.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Output_decile-Year, Yes) append

* age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Age_decile-Year, Yes) append

* emp output
reghdfe `i' $X, absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-output.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Output_decile-Year, Yes) append

* emp age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 employment_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Age_decile-Year, Yes) append

* output age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\output-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Output_decile-Year, Yes, Age_decile-Year, Yes) append

* sales age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 sales_revenue_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\sales-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Sales_decile-Year, Yes, Age_decile-Year, Yes) append

* emp output age
reghdfe `i' $X,  absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

outreg2 using "$results\emp-output-age.xls", nocons ctitle(`i') stats(coef se) bdec(4) addtext(City-Year FE, Yes, Industry-Year FE, Yes, City-Industry FE, Yes, Employment_decile-Year, Yes, Output_decile-Year, Yes, Age_decile-Year, Yes) append



*** Event study
* no
reghdfe `i' $event, absorb(city#year cic2#year city#cic2) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'.gph", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'.gph", replace

graph combine ///
    "$results\COD_only-`i'.gph" ///
	"$results\SO2_only-`i'.gph" ///
    "$results\COD_both-`i'.gph" ///
    "$results\SO2_both-`i'.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
	
graph export "$results\NO-`i'.tif", replace


* emp
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 employment_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-emp.gph", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-emp.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-emp.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-emp.gph", replace


graph combine ///
    "$results\COD_only-`i'-emp.gph" ///
	"$results\SO2_only-`i'-emp.gph" ///
    "$results\COD_both-`i'-emp.gph" ///
    "$results\SO2_both-`i'-emp.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
	
graph export "$results\Emp-`i'.tif", replace


* output
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 gross_output_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-output.gph", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-output.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-output.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-output.gph", replace

graph combine ///
    "$results\COD_only-`i'-output.gph" ///
	"$results\SO2_only-`i'-output.gph" ///
    "$results\COD_both-`i'-output.gph" ///
    "$results\SO2_both-`i'-output.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
	
graph export "$results\Output-`i'.tif", replace


* age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-age.gph", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-age.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-age.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-age.gph", replace

graph combine ///
    "$results\COD_only-`i'-age.gph" ///
	"$results\SO2_only-`i'-age.gph" ///
    "$results\COD_both-`i'-age.gph" ///
    "$results\SO2_both-`i'-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
	
graph export "$results\Age-`i'.tif", replace


* emp output
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-emp-output.gph", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-emp-output.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-emp-output.gph", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-emp-output", replace

graph combine ///
    "$results\COD_only-`i'-emp-output.gph" ///
	"$results\SO2_only-`i'-emp-output.gph" ///
    "$results\COD_both-`i'-emp-output.gph" ///
    "$results\SO2_both-`i'-emp-output.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Emp-Output-`i'.tif", replace


* emp age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 employment_decile#year age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-emp-age", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-emp-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-emp-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-emp-age", replace

graph combine ///
    "$results\COD_only-`i'-emp-age.gph" ///
	"$results\SO2_only-`i'-emp-age.gph" ///
    "$results\COD_both-`i'-emp-age.gph" ///
    "$results\SO2_both-`i'-emp-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Emp-Age-`i'.tif", replace


* output age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-output-age", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-output-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-output-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-output-age", replace

graph combine ///
    "$results\COD_only-`i'-output-age.gph" ///
	"$results\SO2_only-`i'-output-age.gph" ///
    "$results\COD_both-`i'-output-age.gph" ///
    "$results\SO2_both-`i'-output-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Output-Age-`i'.tif", replace


* sale age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 sales_revenue_decile#year age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-sales-age", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-sales-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-sales-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-sales-age", replace

graph combine ///
    "$results\COD_only-`i'-sales-age.gph" ///
	"$results\SO2_only-`i'-sales-age.gph" ///
    "$results\COD_both-`i'-sales-age.gph" ///
    "$results\SO2_both-`i'-sales-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Sales-Age-`i'.tif", replace


* emp output age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 employment_decile#year gross_output_decile#year age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-emp-output-age", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-emp-output-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-emp-output-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-emp-output-age", replace

graph combine ///
    "$results\COD_only-`i'-emp-output-age.gph" ///
	"$results\SO2_only-`i'-emp-output-age.gph" ///
    "$results\COD_both-`i'-emp-output-age.gph" ///
    "$results\SO2_both-`i'-emp-output-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Emp-Output-Age-`i'.tif", replace


* emp sales age
reghdfe `i' $event, absorb(city#year cic2#year city#cic2 employment_decile#year sales_revenue_decile#year age_decile#year) vce(cluster prov#cic2)

coefplot, omit drop(_cons COD_both* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_onlypre5="2001" COD_onlypre4="2002" COD_onlypre3="2003" COD_onlypre2="2004" COD_onlypre1="2005" COD_onlypost1="2006" COD_onlypost2="2007" COD_onlypost3="2008" COD_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_only)

graph save "$results\COD_only-`i'-emp-sales-age", replace

coefplot, omit drop(_cons COD_only* SO2_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(COD_bothpre5="2001" COD_bothpre4="2002" COD_bothpre3="2003" COD_bothpre2="2004" COD_bothpre1="2005" COD_bothpost1="2006" COD_bothpost2="2007" COD_bothpost3="2008" COD_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(COD_both)

graph save "$results\COD_both-`i'-emp-sales-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_both*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_onlypre5="2001" SO2_onlypre4="2002" SO2_onlypre3="2003" SO2_onlypre2="2004" SO2_onlypre1="2005" SO2_onlypost1="2006" SO2_onlypost2="2007" SO2_onlypost3="2008" SO2_onlypost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_only)

graph save "$results\SO2_only-`i'-emp-sales-age", replace

coefplot, omit drop(_cons COD_only* COD_both* SO2_only*) xline(5,lwidth(vthin) lpattern(dash) lcolor(teal))  coeflabels(SO2_bothpre5="2001" SO2_bothpre4="2002" SO2_bothpre3="2003" SO2_bothpre2="2004" SO2_bothpre1="2005" SO2_bothpost1="2006" SO2_bothpost2="2007" SO2_bothpost3="2008" SO2_bothpost4="2009") xtitle(Year) vertical yline(0,lwidth(vthin) lpattern(dash) lcolor(teal)) ciopts(lpattern(solid) recast(rcap) msize(medium)) msymbol(smcircle) scheme(s1mono) title(SO2_both)

graph save "$results\SO2_both-`i'-emp-sales-age", replace

graph combine ///
    "$results\COD_only-`i'-emp-sales-age.gph" ///
	"$results\SO2_only-`i'-emp-sales-age.gph" ///
    "$results\COD_both-`i'-emp-sales-age.gph" ///
    "$results\SO2_both-`i'-emp-sales-age.gph", ///
    ycommon col(2) imargin(0 0 0 0) title("`i'") ///
    scheme(s1mono)
graph export "$results\Emp-Sales-Age-`i'.tif", replace
}