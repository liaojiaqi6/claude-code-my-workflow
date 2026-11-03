version 16
clear all
set more off
local root "output/asif_identity_manual_20261103"
capture log close
log using "`root'/stata_verify.log", text replace
include "`root'/native_full_expectations.do"
foreach file in identity_changes SZ3_linkage_updated SZ3_candidates_updated firm_presence competing_SZ3_review SZ3_remaining_review_index {
    quietly describe using "`root'/`file'.dta"
    assert r(k)<2048 & r(N)>0
    quietly use "`root'/`file'.dta" in 1/1, clear
    display "PASS `file'"
}
use "`root'/firm_presence.dta", clear
isid record_id
isid firm_id year
use "`root'/SZ3_linkage_updated.dta", clear
isid record_id
assert _N==73848
count if decision_basis=="user_accepts_6349_unique" & identity_accepted==1
assert r(N)==6349
assert matched_id!="" if identity_accepted==1
assert main_sameyear==0 & competing_sources==0 if included_in_main==1
use "`root'/competing_SZ3_review.dta", clear
isid record_id
assert review_notes=="" & retain_this_record==""
recast strL review_notes
recast str20 retain_this_record
save "`root'/competing_SZ3_review.dta", replace
use "`root'/competing_SZ3_review.dta", clear
local note_type : type review_notes
local retain_type : type retain_this_record
assert "`note_type'"=="strL" & "`retain_type'"=="str20"
display "ALL MANUAL IDENTITY NATIVE CHECKS PASSED"
log close
