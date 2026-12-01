version 16.0
clear all
set more off
set varabbrev off

args run_dir section
confirm file "`run_dir'/sources/firm_reg.dta"
capture mkdir "`run_dir'/benchmarks"

if "`section'" == "d1" {
    log using "`run_dir'/benchmarks/d1.log", text replace name(benchmarks)
    which reghdfe
    which ftools
    use year firm_id city_id region_id cic4_id post rcso2 lnso2 using ///
        "`run_dir'/sources/firm_reg.dta", clear
    isid firm_id year
    assert post == (year >= 2006)
    assert !missing(rcso2, post, city_id, region_id, cic4_id)

    local fe1 year firm_id
    local fe2 year firm_id region_id#year
    local fe3 year firm_id cic4_id#year
    local fe4 year firm_id cic4_id#year region_id#year

    // The deposit first defines the common D1 sample using column (4).
    reghdfe lnso2 c.rcso2##c.post, absorb(`fe4') vce(cluster city_id)
    local eligible_rows = e(N_full)
    local preferred_singletons = e(num_singletons)
    keep if e(sample) == 1
    tempname appendix
    tempfile appendix_data
    postfile `appendix' int column double estimate se adjusted_r2 p_value long firm_years ///
        full_rows singletons firms cities double cluster_df using "`appendix_data'"
    forvalues column = 1/4 {
        reghdfe lnso2 c.rcso2##c.post, absorb(`fe`column'') vce(cluster city_id)
        assert e(sample) == 1
        tempvar firm_tag
        quietly egen byte `firm_tag' = tag(firm_id) if e(sample)
        quietly count if `firm_tag' == 1
        post `appendix' (`column') (_b[c.rcso2#c.post]) (_se[c.rcso2#c.post]) (e(r2_a)) ///
            (2 * ttail(e(df_r), abs(_b[c.rcso2#c.post] / _se[c.rcso2#c.post]))) ///
            (e(N)) (`eligible_rows') (`preferred_singletons') (r(N)) (e(N_clust)) (e(df_r))
    }
    postclose `appendix'
    use "`appendix_data'", clear
    export delimited using "`run_dir'/benchmarks/appendix_table_d1.csv", replace
    log close benchmarks
    exit
}

assert inlist("`section'", "", "cod")
log using "`run_dir'/benchmarks/cod.log", text replace name(benchmarks)
about
which reghdfe
which ftools

// Keep the authors' prepared sample and factor notation for Table 1(4).
use year firm_id city_id region_id cic4_id post rc lncod using ///
    "`run_dir'/sources/firm_reg.dta", clear
isid firm_id year
assert inrange(year, 2001, 2010)
assert post == (year >= 2006)
assert !missing(lncod, rc, post, city_id, region_id, cic4_id)
local absorb year firm_id cic4_id#year region_id#year

reghdfe lncod c.rc##c.post, absorb(`absorb') vce(cluster city_id)
generate byte table1_rows = e(sample)
tempname static
tempfile static_data
postfile `static' double estimate se adjusted_r2 long firm_years full_rows ///
    singletons firms cities double cluster_df using "`static_data'"
egen byte firm_tag = tag(firm_id) if table1_rows == 1
quietly count if firm_tag == 1
post `static' (_b[c.rc#c.post]) (_se[c.rc#c.post]) (e(r2_a)) ///
    (e(N)) (e(N_full)) (e(num_singletons)) (r(N)) (e(N_clust)) (e(df_r))
postclose `static'

// Figure 2 uses the target times each year's indicator, with 2005 omitted.
local periods 2001 2002 2003 2004 2006 2007 2008 2009 2010
local terms
foreach year of local periods {
    generate double target`year' = rc * (year == `year')
    local terms `terms' target`year'
}
reghdfe lncod `terms', absorb(`absorb') vce(cluster city_id)
assert table1_rows == e(sample)
tempname event
tempfile event_data
postfile `event' int year double estimate se lower upper using "`event_data'"
foreach year of local periods {
    post `event' (`year') (_b[target`year']) (_se[target`year']) ///
        (_b[target`year'] - 1.96 * _se[target`year']) ///
        (_b[target`year'] + 1.96 * _se[target`year'])
}
post `event' (2005) (0) (0) (0) (0)
postclose `event'

test target2001 target2002 target2003 target2004
tempname lead_test
tempfile lead_data
postfile `lead_test' double statistic numerator_df denominator_df p_value using "`lead_data'"
post `lead_test' (r(F)) (r(df)) (r(df_r)) (r(p))
postclose `lead_test'

use "`static_data'", clear
export delimited using "`run_dir'/benchmarks/table1_col4.csv", replace
use "`event_data'", clear
sort year
export delimited using "`run_dir'/benchmarks/figure2.csv", replace
use "`lead_data'", clear
export delimited using "`run_dir'/benchmarks/figure2_lead_test.csv", replace
log close benchmarks
