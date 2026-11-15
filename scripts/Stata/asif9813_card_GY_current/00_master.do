version 16
args project_root phase work_root
cd "`project_root'"
clear all
set more off
capture log close
log using "`work_root'/stata_main.log", text replace
include "`work_root'/stata_expected.do"
use 工业企业标识码 统计时间 card_* using "Data/ASIF9813_CARD_GY_current_20261114.partial.dta", clear
assert _N==`expected_n'
isid card_source_row
assert card_source_row==_n
assert 工业企业标识码==card_gy_id
assert inlist(card_link_status,"matched","ambiguous","unmatched")
assert missing(card_entity_id) & missing(card_newgcid) & missing(card_status_raw) & missing(card_approval_date) & missing(card_reg_no) & missing(card_uscc) if card_link_status!="matched"
assert !missing(card_entity_id) & !missing(card_newgcid) if card_link_status=="matched"
egen byte __firm_tag=tag(card_firm_id)
count if __firm_tag
assert r(N)==`expected_firms'
foreach s in matched ambiguous unmatched {
    count if card_link_status=="`s'"
    assert r(N)==`expected_`s'_rows'
    count if card_link_status=="`s'" & __firm_tag
    assert r(N)==`expected_`s'_firms'
}
bysort card_firm_id (card_source_row): assert card_gy_id==card_gy_id[1]
foreach v of varlist card_* {
    if "`v'"!="card_source_row" {
        by card_firm_id: assert `v'==`v'[1]
    }
}
use "`work_root'/registry_source_years.dta", clear
isid card_firm_id year
duplicates tag entity_id year, generate(__shared)
egen byte __entity_year=tag(entity_id year)
count if __shared>0 & __entity_year
assert r(N)==`expected_shared_entity_years'
display "ASIF9813 CARD NATIVE VALIDATION PASSED"
log close
exit, clear
