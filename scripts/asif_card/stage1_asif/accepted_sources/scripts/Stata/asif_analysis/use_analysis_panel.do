* Current paired exact-full-name KL analysis, verified 2026-11-10.
version 16
clear all
set more off
use "D:/my-project/Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta", clear
assert _N==3954113 & duplicate_review==0
isid kl_firm_id year
egen byte __nd_tag=tag(kl_firm_id)
count if __nd_tag
assert r(N)==876197
drop __nd_tag
xtset kl_firm_id year
* Prior identities and continuity/review flags do not add sample exclusions.
* Pair only with output/asif_card_fullname_20261110/firm_registry_links.dta.
