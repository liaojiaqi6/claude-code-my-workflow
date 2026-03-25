*==========================*
*Program: Merge tfp to ASIF
*Data: 2025-04
*==========================*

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

cap log close
local fn1 = subinstr("`c(current_date)'"," ","",3)
log using "${logs}/s`fn1'_merge_tfp.log", text replace


*** verify duplicate observations in tfp
use "tfp-to-jiaqi.dta", clear
drop if year>2008
run "firmnamechange.do"

duplicates tag legcode year, gen(dupcode)
tab dupcode

preserve
keep if dup !=0
drop dup*
save "tfp_dupcode.dta", replace // 269 TBC
restore

keep if dup ==0
drop dup*
save "tfp_uniqcode.dta", replace // 2,344,530 TBC in step 1



*** verify duplicate observations in ASIF
use "ASIF9809_raw.dta", clear

rename 统计时间 year
rename 组织机构代码 legcode
rename 企业名称 firmname

drop if year==2009
run "firmnamechange.do"

keep year legcode firmname 工业企业标识码 企业匹配唯一标识码
save "gq9809_dup.dta", replace

preserve
duplicates tag legcode year, gen(dupcode)
keep if dupcode ==0
drop dup*
save "gq9809_uniqcode.dta", replace
restore

preserve
duplicates tag firmname year, gen(dupname)
keep if dupname ==0
drop dup*
save "gq9809_uniqname.dta", replace
restore



*** merge data
* step 1 deal with unique code
use "tfp_uniqcode.dta", clear
merge 1:1 legcode year using "gq9809_uniqcode.dta"

preserve
keep if _m==3
drop _merge
save "tfpgq_uniqcode_m3.dta", replace // 2,255,761
restore

keep if _m==1
keep legcode firmname year code2013 tfp* 
save "tfpgq_uniqcode_m1.dta", replace // 88,769 TBC in step 2


* step 2 verify duplicate name
use "tfpgq_uniqcode_m1.dta", clear
duplicates tag firmname year, gen(dupname)
tab dupname

preserve 
keep if dupname !=0
drop dup*
save "tfpgq_uniqcode_m1_dupname.dta", replace // 100 TBC
restore

keep if dupname ==0
drop dup*
save "tfpgq_uniqcode_m1_uniqname.dta", replace //  88,669 TBC in step 3


* step 3 deal with unique name
use "tfpgq_uniqcode_m1_uniqname.dta", clear
merge 1:1 firmname year using "gq9809_uniqname.dta"

preserve
keep if _m==3
drop _merge
save "tfpgq_uniqcode_m1_uniqname_m3.dta", replace // 80,711
restore

keep if _m==1
keep legcode firmname year code2013 tfp* 
save "tfpgq_uniqcode_m1_uniqname_m1.dta", replace // 7,958 TBC


* step 4 generate match data
use tfp_dupcode.dta, clear
duplicates tag firmname year, gen(dup)
tab dup
keep if dup==0

merge 1:1 firmname year using gq9809_uniqname.dta

preserve
keep if _merge==1
drop dup _merge
save "tfp_dupcode_m1.dta", replace //34 TBC
restore

keep if _merge==3
drop dup _merge
save "tfp_dupcode_m3.dta", replace //211


* step 5 append matched data
use "gq9809_dup.dta", clear
duplicates tag 工业企业标识码 year, gen(dup)
tab dup
list * if dup==1
drop if dup==1
drop dup

merge 1:1 工业企业标识码 year using tfpgq_uniqcode_m3.dta
rename _merge match_code
merge 1:1 工业企业标识码 year using tfpgq_uniqcode_m1_uniqname_m3.dta
rename _merge match_name
merge 1:1 工业企业标识码 year using tfp_dupcode_m3.dta

gen match=1 if match_code==1 & match_name==1 & _merge==1
sort 工业企业标识码 year

drop match_* _merge

rename year 统计时间
rename legcode 组织机构代码
rename firmname 企业名称

save "gqtfp9808.dta", replace


* step 6 merge to all variable
use "ASIF9809_raw.dta", clear
duplicates tag 工业企业标识码 统计时间, gen(dup)
tab dup

preserve 
keep if dup !=0
drop dup
save ASIF9809_dupid.dta, replace //30
restore

keep if dup==0
merge 1:1 工业企业标识码 统计时间 using "gqtfp9808.dta"
drop _merge dup
append using "ASIF9809_dupid.dta"
sort 工业企业标识码 统计时间

save "ASIFtfp9809_raw.dta", replace
