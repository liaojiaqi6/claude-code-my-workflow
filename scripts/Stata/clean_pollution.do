*================================*
*Program: clean SO2 and COD data
*Data: 2024-12
*================================*


 clear all
 clear matrix
 set scrollbufsize 2000000
 set more off
 
 set cformat  %4.3f
 set pformat  %4.3f
 set sformat  %4.2f
 
* Paths inherited from 00_master.do globals: ${data}, ${scripts}, ${output}, ${logs}
* If running standalone, uncomment the block below:
* global root    "."
* global data    "${root}/Data"
* global scripts "${root}/scripts/Stata"
* global output  "${root}/output"
* global logs    "${root}/logs"

 cap log close
 local fn1 = subinstr("`c(current_date)'"," ","",3)
 log using "${logs}/s`fn1'_clean_industry.log", text replace


** Clean industry data
 use "${data}/industry.dta", clear
 
 rename cic2_code cic2
 rename SO2 SO2_emis
 rename COD COD_emis
 
 gen SO2_output = SO2/output
 gen COD_output = COD/output
 
 label variable SO2_output "SO2/output"
 label variable COD_output "COD/output"
 
 xtile SO2_emis_4 = SO2_emis, nq(4)
 xtile COD_emis_4 = COD_emis, nq(4)
 xtile SO2_output_4 = SO2_output, nq(4)
 xtile COD_output_4 = COD_output, nq(4)
 
 save "${data}/pollution.dta", replace
 