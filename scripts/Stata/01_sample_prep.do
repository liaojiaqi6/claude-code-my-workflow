*====================================*
* 01_sample_prep.do
* Program: Build analysis sample
* Inputs:  ${data}/ASIF0109.dta
*          ${data}/Target_11FYP.dta
*          ${data}/pollution.dta
*          ${scripts}/citychange98-05.do
* Output:  ${data}/analysis_sample.dta
* Data:    2025-09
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
log using "${logs}/s`fn1'_sample_prep.log", text replace

use "${data}/ASIF0109.dta", clear


*** City code harmonisation
gen city = substr(region_6, 1, 4)
destring city prov, replace

* Municipality sub-districts → municipality code
replace city = 1100 if city == 1101 | city == 1102
replace city = 1200 if city == 1201 | city == 1202
replace city = 3100 if city == 3101 | city == 3102
replace city = 5000 if city == 5001 | city == 5002 | city == 5003

sort city year
drop if city == 4290 | city == 4690   // prefecture-level cities without targets

run "${scripts}/citychange98-05.do"


*** Merge treatment intensity (11th FYP SO2 / COD reduction targets by city)
merge m:1 city using "${data}/Target_11FYP.dta"
keep if _merge == 3
drop _merge

* A valid city-target join must remain in the original recorded province.
assert floor(city / 100) == prov


*** Merge industry pollution classification
gen cic2 = ind2
merge m:1 cic2 using "${data}/pollution.dta"
keep if _merge == 3
drop _merge


*** Post-policy indicator (11th FYP starts 2006)
gen Post = (year > 2005)

*** Treatment intensity variables
gen SO2Target = SO2_Target
gen CODTarget = COD_Target

*** Industry pollution type: SO2-intensive, COD-intensive, both, neither
gen SO2 = (ind2 == 25 | ind2 == 26 | ind2 == 31 | ind2 == 32 | ind2 == 33)
gen COD = (ind2 == 13 | ind2 == 14 | ind2 == 15 | ind2 == 17 | ind2 == 22 | ind2 == 26 | ind2 == 27)

gen COD_only = (COD == 1 & SO2 == 0)
gen SO2_only = (SO2 == 1 & COD == 0)
gen both     = (COD == 1 & SO2 == 1)


*** DDD treatment interactions (treatment intensity × Post × industry type)
gen CODTarget_Post_both     = CODTarget * Post * both
gen SO2Target_Post_both     = SO2Target * Post * both
gen CODTarget_Post_COD_only = CODTarget * Post * COD_only
gen SO2Target_Post_SO2_only = SO2Target * Post * SO2_only

label variable CODTarget_Post_both     "COD target × Post × Both"
label variable SO2Target_Post_both     "SO2 target × Post × Both"
label variable CODTarget_Post_COD_only "COD target × Post × COD only"
label variable SO2Target_Post_SO2_only "SO2 target × Post × SO2 only"

global X CODTarget_Post_both SO2Target_Post_both ///
         CODTarget_Post_COD_only SO2Target_Post_SO2_only


*** Event-time dummies for event study
* Reference period: t = -1 (year 2005), set to zero
* Year mapping: x1=2001, x2=2002, x3=2003, x4=2004, x5=2005(ref), x6=2006, x7=2007, x8=2008, x9=2009
tab year, gen(x)

* COD-and-both group
gen COD_bothpre5  = CODTarget * x1 * both
gen COD_bothpre4  = CODTarget * x2 * both
gen COD_bothpre3  = CODTarget * x3 * both
gen COD_bothpre2  = CODTarget * x4 * both
gen COD_bothpre1  = 0
gen COD_bothpost1 = CODTarget * x6 * both
gen COD_bothpost2 = CODTarget * x7 * both
gen COD_bothpost3 = CODTarget * x8 * both
gen COD_bothpost4 = CODTarget * x9 * both

* SO2-and-both group
gen SO2_bothpre5  = SO2Target * x1 * both
gen SO2_bothpre4  = SO2Target * x2 * both
gen SO2_bothpre3  = SO2Target * x3 * both
gen SO2_bothpre2  = SO2Target * x4 * both
gen SO2_bothpre1  = 0
gen SO2_bothpost1 = SO2Target * x6 * both
gen SO2_bothpost2 = SO2Target * x7 * both
gen SO2_bothpost3 = SO2Target * x8 * both
gen SO2_bothpost4 = SO2Target * x9 * both

* COD-only group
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

global event COD_bothpre5-COD_bothpost4 SO2_bothpre5-SO2_bothpost4 ///
             COD_onlypre5-COD_onlypost4 SO2_onlypre5-SO2_onlypost4


*** Year centered at 2001 (for province-group linear trend controls)
gen year_c = year - 2001

*** Log-transformed outcomes
gen lnemp    = ln(employment)
gen lnoutput = ln(routput)
gen lnsales  = ln(rsales)

label variable lnemp    "ln(Employment)"
label variable lnoutput "ln(Real Gross Output)"
label variable lnsales  "ln(Real Sales Revenue)"
* rva and rprofit already constructed and labelled in clean_ASIF_202509.do


compress
save "${data}/analysis_sample.dta", replace

log close
