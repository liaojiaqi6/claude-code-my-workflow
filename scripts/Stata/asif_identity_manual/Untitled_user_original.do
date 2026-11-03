
use "D:\my-project\output\asif_sz3_manual_review_20261103\SZ3_manual_review.dta" , clear

sort link_status review_case candidate_no year
order review_case row_role link_status

replace review_notes = "drop it" in 1
replace matched_firm_id = "SZ10655813" in 8

replace review_notes = "drop it" in 15
replace matched_firm_id = "SZ10028141" in 19

replace matched_firm_id = "SZ10030251" in 25
replace review_notes = "same as SZ10030251" in 25

replace matched_firm_id = "SZ10188479" in 26
replace matched_firm_id = "SZ40000001" in 27
replace matched_firm_id = "SZ40000001" in 28
replace matched_firm_id = "SZ40000001" in 29
replace matched_firm_id = "SZ40000001" in 30
replace review_notes = "different from 辽宁锦兴电力金具科技股份有限公司" in 27

replace matched_firm_id = "SZ40000002" in 40
replace matched_firm_id = "SZ40000002" in 41
replace matched_firm_id = "SZ40000002" in 42

replace matched_firm_id = "SZ10476368" in 43
replace matched_firm_id = "SZ10476368" in 44
replace review_notes = "same as SZ10476368" in 44

replace matched_firm_id = "SZ10163716" in 49
replace matched_firm_id = "SZ10163716" in 55
replace matched_firm_id = "SZ10163716" in 56
replace matched_firm_id = "SZ10163716" in 57
replace review_notes = "drop it" in 58
replace review_notes = "drop it" in 59

replace matched_firm_id = "SZ10295877" in 60
replace matched_firm_id = "SZ40000003" in 61
replace matched_firm_id = "SZ10295877" in 67
replace matched_firm_id = "SZ10295877" in 68
replace matched_firm_id = "SZ10295877" in 69
replace matched_firm_id = "SZ10295877" in 70
replace review_notes = "different from 湖南湘潭公路机械厂" in 61

replace matched_firm_id = "SZ10782835" in 71

replace matched_firm_id = "SZ10453089" in 83
replace matched_firm_id = "SZ10453089" in 94
replace matched_firm_id = "SZ10453089" in 95
replace matched_firm_id = "SZ10453089" in 96

replace matched_firm_id = "SZ10352344" in 97
replace review_notes = "drop it" in 101

replace matched_firm_id = "SZ10421190" in 107
replace matched_firm_id = "SZ40000004" in 108
replace review_notes = "replace 组织机构代码==183854737" in 109
replace review_notes = "replace 组织机构代码==183854737" in 110

replace matched_firm_id = "SZ10105183" in 121

replace matched_firm_id = "SZ10464842" in 127
replace matched_firm_id = "SZ10464842" in 134
replace matched_firm_id = "SZ10464842" in 135
replace matched_firm_id = "SZ10464842" in 136