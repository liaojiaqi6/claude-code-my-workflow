*========================*
*Program: ASIF data clean
*Data: 2025-09
*========================*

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
log using "${logs}/s`fn1'_cleanASIF.log", text replace


**** clean raw data
use "${data}/ASIFtfp9809_raw.dta", clear

gen prov=substr(省地县码,1,2)

gen employment = 全部从业人员年平均人数人
replace employment = 年末从业人员合计人 if employment==.
replace employment = 从业人数合计 if employment==.

gen va_gen =工业总产值_当年价格千元-工业中间投入合计千元+应交增值税千元
gen wage = 应付工资薪酬总额千元/employment

replace 工会成立情况=0 if 工会成立情况==1
replace 工会成立情况=1 if 工会成立情况==2
bysort  工业企业标识码 : egen union = max(工会成立情况)

keep 统计时间 工业企业标识码 企业匹配唯一标识码 组织机构代码 企业名称 法定代表人 省地县码 省自治区直辖市 地区市州盟 县区市旗 邮政编码 固定电话 开业成立时间年 开业成立时间月 营业状态 行业门类代码 行业大类代码 行业大类名称 行业中类代码 行业中类名称 行业小类代码 行业小类名称 主要业务活动或主要产品1 企业规模 轻重工业 工业总产值_当年价格千元 其中新产品产值千元 工业销售产值_当年价格千元 其中出口交货值千元 工业增加值千元 资产总计千元 固定资产合计千元 固定资产原价合计千元 其中生产经营用千元 累计折旧千元 其中本年折旧千元 固定资产净值年平均余额千元 流动资产合计千元 存货千元 其中产成品千元 流动资产年平均余额千元 长期投资千元 负债合计千元 长期负债合计千元 流动负债合计千元 应付工资薪酬总额千元 应交增值税千元 主营业务产品销售收入千元 主营业务产品销售成本千元 工业中间投入合计千元 产品销售利润千元 管理费用千元 营业利润千元 利润总额千元 年初存货千元 登记注册类型 隶属关系 控股情况 code2013 tfp_opnew tfp_lpnew tfp_wpnew match prov employment va_gen wage union

rename (统计时间 工业企业标识码 企业匹配唯一标识码 组织机构代码 企业名称 法定代表人 省地县码 省自治区直辖市 地区市州盟 县区市旗 邮政编码 固定电话 开业成立时间年 开业成立时间月 营业状态 行业门类代码 行业大类代码 行业大类名称 行业中类代码 行业中类名称 行业小类代码 行业小类名称 主要业务活动或主要产品1 企业规模 轻重工业 工业总产值_当年价格千元 其中新产品产值千元 工业销售产值_当年价格千元 其中出口交货值千元 工业增加值千元 资产总计千元 固定资产合计千元 固定资产原价合计千元 其中生产经营用千元 累计折旧千元 其中本年折旧千元 固定资产净值年平均余额千元 流动资产合计千元 存货千元 其中产成品千元 流动资产年平均余额千元 长期投资千元 负债合计千元 长期负债合计千元 流动负债合计千元 应交增值税千元 主营业务产品销售收入千元 主营业务产品销售成本千元 工业中间投入合计千元 产品销售利润千元 管理费用千元 营业利润千元 利润总额千元 年初存货千元 登记注册类型 隶属关系 控股情况) (year firm_id gqid legal_id firm_name legal_person region_6 prov_name city_name county_name zip tel estab_year estab_month status ind_code cic2_code cic2_name cic3_code cic3_name cic4_code cic4_name product1 size heavy gross_output new_product sales_output export_value va total_assets fixed_assets fixed_assets_orig fixed_assets_prod accum_depr curr_depr fixed_assets_net current_assets inventory finished_goods current_assets_avg long_invest total_liab long_liab current_liab vat sales_revenue sales_cost intermediate sales_profit mgmt_expense op_profit total_profit inventory_begin reg_type affiliation ownership)

label variable prov 省代码
label variable employment 从业人员数
label variable va_gen "总产值-中间投入+增值税"
label variable wage 平均工资
label variable union 工会成立情况

sort firm_id year prov 
order year firm_id prov prov_name city_name region_6

*** transfer cic4 to 2002 standard (GB/T 4754-1994 → GB/T 4754-2002)
*** uses direct replace approach — no external .dta required
gen ind4 = cic4_code
* cic4_2003: firm-level 2003-standard code used to disambiguate ambiguous 1994→2002 mappings
gen cic4_2003_t = cic4_code if year >= 2003
bysort firm_id: egen cic4_2003 = max(cic4_2003_t)
drop cic4_2003_t
run "${scripts}/cic4change94-02.do"
drop cic4_2003

tostring ind4, replace
gen ind2 = substr(ind4, 1, 2)
gen ind3 = substr(ind4, 1, 3)

*** merge to i&k.dta [SKIPPED — capital stock not needed in this stage]
* merge 1:1 firm_id year using "${data}/i&k_9809.dta"
* drop _merge

*** merge to deflator.dta
merge m:1 ind2 year using "${data}/deflator_long.dta"
keep if _m ==3
drop _merge


*** keep manufacturing sector after 2001
keep if ind_code=="C"
keep if year>2000
destring ind2 ind3 ind4, replace

*** tibet and xinjiang
*drop if prov=="54" | prov=="65"

*** keep firms enter before 2004 and exit after 2006
bysort firm_id: egen year_min=min(year)
bysort firm_id: egen year_max=max(year)
drop if year_min>2004
drop if year_max<2007

*** drop missing value
drop if total_assets ==. | employment ==. | gross_output ==. | sales_revenue ==.
*fixed_assets_net, accum_depr,curr_depr missing in 2008 and 2009
*drop if fixed_assets <10000
*drop if sales_revenue <10000
drop if employment <30
drop if total_assets - current_assets <0
drop if total_assets - fixed_assets <0
drop if total_assets - fixed_assets_net <0
drop if accum_depr - curr_depr <0

*** winsor 
winsor2 employment,		cut(0.5 99.5) replace
winsor2 va_gen,			cut(0.5 99.5) replace
winsor2 op_profit,		cut(0.5 99.5) replace
winsor2 fixed_assets,	cut(0.5 99.5) replace
winsor2 gross_output,	cut(0.5 99.5) replace
winsor2 sales_revenue,	cut(0.5 99.5) replace

gen rva		= va_gen/pj*100
gen rprofit = op_profit/pj*100
gen rfixed	= fixed_assets/ipj*100
gen routput	= gross_output/pj*100
gen rsales	= sales_revenue/pj*100

label variable rva "real value added"
label variable rprofit "real op_profit"
label variable rfixed "real fixed_assets"
label variable routput "real gross_output"
label variable rsales "real sales_revenue"


*** keep firms exist more than 3 years and never exit
bysort firm_id :egen t=count(year)
tab t
drop if t< 4
gen t1=year_max-year_min+1
tab t1
gen t2=t-t1
tab t2
keep if t2==0
drop t1 t2 year_max year_min

/*
bysort firm_id: egen prov_min=min(prov)
bysort firm_id: egen prov_max=max(prov)
gen provdiff = prov_max - prov_min
keep if provdiff == 0
*/

*** decile
bysort firm_id: egen setup=min(estab_year)
gen age=2005-setup

foreach var of varlist employment gross_output sales_revenue age{
xtile `var'_decile_t=`var' if year==2005, nq(10) 
bysort firm_id : egen `var'_decile = max(`var'_decile_t)
}

foreach var of varlist employment gross_output sales_revenue age{
drop `var'_decile_t
}

compress
save "${data}/ASIF0109.dta", replace
