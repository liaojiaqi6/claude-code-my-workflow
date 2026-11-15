* Validate separately staged global-priority KL datasets before publication.
version 16
args project_root
cd "`project_root'"
clear all
set more off
capture log close
local out "output/asif_KL_global_priority_20261107"
log using "`out'/stata_verify.log", text replace
include "`out'/stata_expected.do"
use record_id kl_firm_id old_kl_firm_id year history_n first_year last_year ///
    source_history_n source_first_year source_last_year duplicate_review ///
    duplicate_only_keep identity_review link_review phone_hold_review ///
    same_year_code_review link_record_id link_stage link_witness_dropped ///
    using "Data/ASIF1998_2013_KL_panel_global_priority_20261107.partial.dta", clear
assert _N == `expected_full_rows'
isid record_id
isid kl_firm_id year
bysort kl_firm_id (year): assert history_n == _N
by kl_firm_id: assert first_year == year[1] & last_year == year[_N]
by kl_firm_id: assert identity_review == identity_review[1]
by kl_firm_id: gen byte first_id = (_n == 1)
count if first_id
assert r(N) == `expected_full_ids'
assert duplicate_only_keep == (duplicate_review == 0)
assert source_history_n == history_n
assert source_first_year == first_year & source_last_year == last_year
assert link_witness_dropped == 0
assert identity_review == 1 if link_review == 1
assert link_review == 1 if phone_hold_review == 1 | same_year_code_review == 1
summarize kl_firm_id if record_id == 1390648, meanonly
local sanlian = r(mean)
assert kl_firm_id == `sanlian' if inlist(record_id, 165084, 168384, 1390648)
assert kl_firm_id != `sanlian' if inlist(record_id, 1053, 1042170)
use record_id kl_firm_id year history_n first_year last_year duplicate_review ///
    duplicate_only_keep source_history_n source_first_year source_last_year ///
    identity_review link_review link_record_id link_witness_dropped ///
    using "Data/ASIF1998_2013_KL_analysis_global_priority_20261107.partial.dta", clear
assert _N == `expected_analysis_rows'
assert duplicate_review == 0 & duplicate_only_keep == 1
isid record_id
isid kl_firm_id year
bysort kl_firm_id (year): assert history_n == _N
by kl_firm_id: assert first_year == year[1] & last_year == year[_N]
by kl_firm_id: gen byte first_id = (_n == 1)
count if first_id
assert r(N) == `expected_analysis_ids'
assert source_history_n >= history_n
assert source_first_year <= first_year & source_last_year >= last_year
assert identity_review == 1 if link_review == 1
display "ALL GLOBAL PRIORITY PANEL CHECKS PASSED"
log close
exit, clear
