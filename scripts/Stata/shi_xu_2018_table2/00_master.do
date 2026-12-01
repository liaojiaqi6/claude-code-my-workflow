* Verify Shi and Xu Table 2 and matched-cell extensions on the frozen design.
* Run from the repository root, or pass the run directory as the first argument.
version 16.0
clear all
set more off
set varabbrev off
args run
if "`run'" == "" local run "D:/my-project/output/shi_xu_2018_table2_20261129"
local dest "`run'/stata"
confirm file "`run'/models/cells_design.csv"
capture mkdir "`dest'"
confirm new file "`dest'/native.csv"
capture log close
log using "`dest'/replication.log", replace text
which reghdfe
import delimited using "`run'/models/cells_design.csv", clear varnames(1) asdouble
isid province industry year
assert inrange(year,2002,2009) & weight >= 1 & weight == floor(weight)
assert inrange(exporter_share,0,1)
assert missing(ln_mean_exports) == (exporters==0)
egen long cl = group(province industry)
egen long py = group(province year)
egen long iy = group(industry year)
tempname table
tempfile rows
postfile `table' str16 outcome str16 zero_rule str8 model str3 term double estimate se p r2 long n_cells n_clusters weight_total using "`rows'"
foreach outcome in exporter_share ln_mean_exports {
    foreach rule in log_zero log1p positive_only {
        local coding "`rule'"
        if "`rule'"=="positive_only" local coding "log_zero"
        generate byte eligible = !missing(`outcome')
        if "`rule'"=="positive_only" replace eligible = 0 if so2_target <= 0 | cod_target <= 0
        generate double sx = x_so2_`coding'
        generate double cx = x_cod_`coding'
        assert !missing(sx,cx) if eligible
        quietly summarize weight if eligible, meanonly
        local weightsum = r(sum)
        foreach model in so2_only joint {
            local regressors "sx"
            if "`model'"=="joint" local regressors "sx cx"
            quietly reghdfe `outcome' `regressors' if eligible [aw=weight], absorb(py iy cl) vce(cluster cl) keepsingletons tolerance(1e-10)
            assert e(sample) == eligible
            foreach reg of local regressors {
                local gas = cond("`reg'"=="sx","so2","cod")
                post `table' ("`outcome'") ("`rule'") ("`model'") ("`gas'") (_b[`reg']) (_se[`reg']) (2*ttail(e(df_r),abs(_b[`reg']/_se[`reg']))) (e(r2)) (e(N)) (e(N_clust)) (`weightsum')
            }
        }
        drop eligible sx cx
    }
}
postclose `table'
use "`rows'",clear
assert _N==18
format estimate se p r2 %21.16g
export delimited using "`dest'/native.csv", datafmt
log close
