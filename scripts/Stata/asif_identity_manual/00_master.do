version 16
clear all
set more off
args project_root stage
cd "`project_root'"
if "`stage'"=="verify" {
    do "scripts/Stata/asif_identity_manual/verify.do"
    exit, clear
}
capture log close
log using "output/asif_identity_manual_20261103/manual_import.log", text replace
use "output/asif_sz3_manual_review_20261103/SZ3_manual_review.dta", clear
assert matched_firm_id=="" & review_decision=="" & review_notes==""
sort link_status review_case candidate_no year
isid link_status review_case candidate_no year
gen long manual_line=_n
preserve
keep manual_line review_row review_case row_role link_status candidate_id year record_id sz3_record_id 企业匹配唯一标识码 组织机构代码 企业名称
save "output/asif_identity_manual_20261103/sorted_reference.dta", replace
restore
do "scripts/Stata/asif_identity_manual/Untitled_user_original.do"
isid link_status review_case candidate_no year
gen long manual_line=_n
save "output/asif_identity_manual_20261103/manual_review_edits.dta", replace
keep if matched_firm_id!="" | review_notes!="" | review_decision!=""
keep manual_line review_row review_case row_role link_status candidate_id year record_id sz3_record_id 企业匹配唯一标识码 组织机构代码 企业名称 matched_firm_id review_notes review_decision
save "output/asif_identity_manual_20261103/manual_edits_only.dta", replace
count
display "MANUAL DO-FILE IMPORT PASSED"
log close
