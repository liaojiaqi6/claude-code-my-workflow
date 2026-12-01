* Employment benchmark with the supplied Liao and Zhang prepared files.
* Run with Stata/SE 16 and reghdfe. Optional argument is the absolute run directory.
version 16.0
clear all
set more off
set varabbrev off
args run
if "`run'" == "" local run "D:/my-project/output/liao_zhang_author_20261127"
local data "`run'/source/Data"
local dest "`run'/stata"
capture mkdir "`dest'"
confirm new file "`dest'/native_benchmarks.csv"
capture log close
log using "`dest'/execution.log", text replace
which reghdfe
which ftools
use firm_id year prov cic2 employment employment_decile output_decile age_decile using "`data'/ASIF0109.dta", clear
isid firm_id year
merge m:1 prov using "`data'/emission.dta", keep(master match) keepusing(so2_target cod_target)
assert _merge == 3
drop _merge
merge m:1 cic2 using "`data'/so2_cic2.dta", keep(master match) keepusing(so2_emis_4)
assert _merge == 3
drop _merge
merge m:1 cic2 using "`data'/cod_cic2.dta", keep(master match) keepusing(cod_emis_4)
assert _merge == 3
drop _merge
assert _N == 859267
assert !missing(employment, so2_target, cod_target, so2_emis_4, cod_emis_4)
assert !missing(prov, year, cic2, employment_decile, output_decile, age_decile)
generate lnemp = ln(employment)
generate byte post = year > 2005
local base "prov#year cic2#year prov#cic2"
local fe1 "`base'"
local fe2 "`fe1' employment_decile#year"
local fe3 "`fe2' output_decile#year"
local fe4 "`fe3' age_decile#year"
tempname holder
tempfile coeffs
postfile `holder' str16 scale str10 model int column int year str3 pollutant double estimate se p_value r2 long n clusters using "`coeffs'"
foreach scale in package_log published_level {
    if "`scale'" == "package_log" {
        generate s = ln(so2_target)
        replace s = 0 if missing(s)
        generate c = ln(cod_target)
        replace c = 0 if cod_target == 0
    }
    else {
        generate s = so2_target
        generate c = cod_target
    }
    generate sx = s*post*(so2_emis_4==4)
    generate cx = c*post*(cod_emis_4==4)
    forvalues j=1/4 {
        quietly reghdfe lnemp sx, absorb(`fe`j'') vce(cluster prov#cic2)
        assert e(sample) == 1
        post `holder' ("`scale'") ("baseline") (`j') (.) ("SO2") (_b[sx]) (_se[sx]) (2*ttail(e(df_r),abs(_b[sx]/_se[sx]))) (e(r2)) (e(N)) (e(N_clust))
    }
    quietly reghdfe lnemp sx cx, absorb(`fe4') vce(cluster prov#cic2)
    assert e(sample) == 1
    foreach x in sx cx {
        local name = cond("`x'"=="sx","SO2","COD")
        post `holder' ("`scale'") ("additive") (.) (.) ("`name'") (_b[`x']) (_se[`x']) (2*ttail(e(df_r),abs(_b[`x']/_se[`x']))) (e(r2)) (e(N)) (e(N_clust))
    }
    foreach y of numlist 2001/2004 2006/2009 {
        generate es`y' = s*(year==`y')*(so2_emis_4==4)
    }
    quietly reghdfe lnemp es2001-es2009, absorb(`fe4') vce(cluster prov#cic2)
    assert e(sample) == 1
    foreach y of numlist 2001/2004 2006/2009 {
        post `holder' ("`scale'") ("event") (.) (`y') ("SO2") (_b[es`y']) (_se[es`y']) (2*ttail(e(df_r),abs(_b[es`y']/_se[es`y']))) (e(r2)) (e(N)) (e(N_clust))
    }
    drop es2001-es2009 s c sx cx
}
postclose `holder'
use "`coeffs'", clear
format estimate se p_value r2 %21.15g
assert _N == 28
export delimited using "`dest'/native_benchmarks.csv", datafmt
log close
