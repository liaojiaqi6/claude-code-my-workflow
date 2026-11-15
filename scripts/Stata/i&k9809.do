*========================================*
*Program: calculate capital and investment
*Data: 2025-09
*========================================*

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
log using "${logs}/s`fn1'_i&k9809.log", text replace


********************************************
************** clean raw data **************
********************************************
use "ASIFtfp9809_raw.dta", clear

keep 统计时间 工业企业标识码 企业匹配唯一标识码 组织机构代码 企业名称 法定代表人 省地县码 省自治区直辖市 地区市州盟 县区市旗 邮政编码 固定电话 开业成立时间年 开业成立时间月 营业状态 行业门类代码 行业大类代码 行业大类名称 行业中类代码 行业中类名称 行业小类代码 行业小类名称 主要业务活动或主要产品1 企业规模 轻重工业 工业总产值_当年价格千元 其中新产品产值千元 工业销售产值_当年价格千元 其中出口交货值千元 工业增加值千元 资产总计千元 固定资产合计千元 固定资产原价合计千元 其中生产经营用千元 累计折旧千元 其中本年折旧千元 固定资产净值年平均余额千元 流动资产合计千元 其中应收账款千元 存货千元 其中产成品千元 流动资产年平均余额千元 长期投资千元 负债合计千元 长期负债合计千元 流动负债合计千元 应付工资薪酬总额千元 应交增值税千元 主营业务产品销售收入千元 主营业务产品销售成本千元 工业中间投入合计千元 产品销售利润千元 管理费用千元 营业利润千元 利润总额千元 年初存货千元 登记注册类型 隶属关系 控股情况 code2013 tfp_opnew tfp_lpnew tfp_wpnew

rename (统计时间 工业企业标识码 企业匹配唯一标识码 组织机构代码 企业名称 法定代表人 省地县码 省自治区直辖市 地区市州盟 县区市旗 邮政编码 固定电话 开业成立时间年 开业成立时间月 营业状态 行业门类代码 行业大类代码 行业大类名称 行业中类代码 行业中类名称 行业小类代码 行业小类名称 主要业务活动或主要产品1 企业规模 轻重工业 工业总产值_当年价格千元 其中新产品产值千元 工业销售产值_当年价格千元 其中出口交货值千元 工业增加值千元 资产总计千元 固定资产合计千元 固定资产原价合计千元 其中生产经营用千元 累计折旧千元 其中本年折旧千元 固定资产净值年平均余额千元 流动资产合计千元 存货千元 其中产成品千元 流动资产年平均余额千元 长期投资千元 负债合计千元 长期负债合计千元 流动负债合计千元 应交增值税千元 主营业务产品销售收入千元 主营业务产品销售成本千元 工业中间投入合计千元 产品销售利润千元 管理费用千元 营业利润千元 利润总额千元 年初存货千元 登记注册类型 隶属关系 控股情况) (year firm_id gqid legal_id firm_name legal_person region_6 prov_name city_name county_name zip tel estab_year estab_month status ind_code cic2_code cic2_name cic3_code cic3_name cic4_code cic4_name product1 size heavy gross_output new_product sales_output export_value va total_assets fixed_assets fixed_assets_orig fixed_assets_prod accum_depr curr_depr fixed_assets_net current_assets inventory finished_goods current_assets_avg long_invest total_liab long_liab current_liab vat sales_revenue sales_cost intermediate sales_profit mgmt_expense op_profit total_profit inventory_begin reg_type affiliation ownership)


*** transfer cic2 to 2003 standard
gen cic02 = cic4_code if year <=2002
gen cic03 = cic4_code if year >=2003
merge m:1 cic02 using "CIC_ADJ-02.dta"
drop _m
rename cic_adj ind4
merge m:1 cic03 using "CIC_ADJ-03.dta"
drop _m
replace ind4 = cic_adj if ind4==.
drop cic02 cic03 cic_adj

tostring ind4, replace
gen ind2 = substr(ind4, 1, 2)


*** 两位数行业固定资产原值1986-2010年间的平均增长率
merge m:1 ind2 using "${data}/gdzcyzzzl.dta"
keep if _merge == 3
drop _merge


***************************************
*************处理开业时间**************
***************************************
replace estab_year = . if estab_year>year | estab_year<1600 //开业年份早于1600年、开业年份大于调查年份、开业时间缺失
gsort firm_id -year
by firm_id: carryforward estab_year, replace

sort firm_id year
drop if estab_year>year | estab_year<1600

gen estab_year1=estab_year
replace estab_year1=1986 if estab_year<1986 //开业时间早于1986年,全部假设为1986年

sort firm_id year
by firm_id: keep if _n == 1

drop if  fixed_assets_orig==. | fixed_assets_orig<0 //删除固定资产原价合计缺失或为负


****************************************************************************************************
*                                                                                                  *
* Stage 1: Calculate birth year capital stock and move forward to 1998 (or first year in database) *
*                                                                                                  *                                              
****************************************************************************************************

gen rk0=0

gen zjl=accum_depr/fixed_assets_orig/(year-estab_year) if year>estab_year //资本折旧率：（累计折旧/固定资产原值）/（进入样本年份-开业年份）

replace zjl=curr_depr/fixed_assets_orig if year==estab_year //非初始年份物质资本折旧以本年折旧为基准

sum zjl if zjl>0 & zjl<1,detail

sort ind2
by ind2:egen zjl_m=mean(zjl)if zjl>0 & zjl<1 //二位数行业折旧率均值

sort ind2 zjl_m
by ind2:replace zjl_m=zjl_m[_cons] if zjl_m==.
replace zjl=zjl_m if zjl==. | zjl<=0 | zjl>=0.45 //折旧率缺失或上下1%的异常值

forvalues i = 1985 (1) 2011 {
	gen nk`i' = .
	gen ni`i' = .
	gen ri`i' = .
} //nk:名义资本存量--固定资产原价合计，ni:名义投资--固定资产投资，ri:真实投资

gen 	p1986	=	0.2949229163
gen 	p1987	=	0.3344387319
gen 	p1988	=	0.3739545475
gen 	p1989	=	0.4549137795
gen 	p1990	=	0.506959
gen 	p1991	=	0.55512
gen 	p1992	=	0.640054
gen 	p1993	=	0.810308
gen 	p1994	=	0.89458
gen 	p1995	=	0.94736
gen 	p1996	=	0.985255
gen 	p1997	=	1.002
gen 	p1998	=	1.00
gen 	p1999	=	0.996
gen 	p2000	=	1.00696
gen 	p2001	=	1.01098
gen 	p2002	=	1.01301
gen 	p2003	=	1.03529
gen 	p2004	=	1.09327
gen 	p2005	=	1.11076
gen 	p2006	=	1.12742
gen 	p2007	=	1.17139
gen 	p2008	=	1.27565
gen 	p2009	=	1.24503
gen 	p2010	=	1.28985
gen 	p2011	=	1.37498 //投资平减指数




/*loop out birth year nominal capital stock for each firm */

local i=2011
while `i'>=1986 {
local j=`i'-1
replace nk`i'=fixed_assets_orig if `i'==year //本年名义资本存量=固定资产原价合计

replace nk`j'=nk`i'/gdzcyzzzl`i' if `i'>estab_year1  & `i'<=year //进入样本后，上年名义资本存量=本年固定资产原价合计/固定资产原值增长率

replace ni`i'=nk`i'-nk`j' if `i'>estab_year1  & `i'<=year //进入样本后，本年名义投资=本年固定资产原值‐上年固定资产原值

replace ni`i'=nk`i' if `i'==estab_year1 //开业当年进入样本的名义投资=当年名义资本存量

replace ri`i'=ni`i'/p`i' if `i'>=estab_year1  & `i'<=year //真实投资=名义固定资产投资/投资平减指数

local i=`i'-1
}

local i=1986
while `i'<=2011 {
replace rk0=(1-zjl)*rk0+ri`i' if `i'>=estab_year1  & `i'<=year //进入样本年份的资本存量：K_{t+1}=(1-\delta)K_t+I_t

local i=`i'+1
}

gen ri0=.
local i=1998
while `i'<=2011 {
replace ri0=ri`i' if `i'==year
local i=`i'+1
}

keep firm_id firm_name year rk0 ri0
sort firm_id year
save "rk0.dta",replace

*************************************************
*                                                                                                  
* Stage 2: Calculate each year's capital stock **
*                                                                                                                                               
*************************************************

use "ASIF9809.dta", clear

tostring ind2,replace

sort ind2
merge m:1 ind2 using "${data}/gdzcyzzzl.dta"
keep if _merge ==3
drop _merge

sort firm_id year
merge m:1 firm_id firm_name year using "rk0.dta"
drop _merge

gen	        pi	=	1	    if 	year	==	1998
replace 	pi	=	0.996	if 	year	==	1999
replace 	pi	=	1.00696	if 	year	==	2000
replace 	pi	=	1.01098	if 	year	==	2001
replace 	pi	=	1.01301	if 	year	==	2002
replace 	pi	=	1.03529	if 	year	==	2003
replace 	pi	=	1.09327	if 	year	==	2004
replace 	pi	=	1.11076	if 	year	==	2005
replace 	pi	=	1.12742	if 	year	==	2006
replace 	pi	=	1.17139	if 	year	==	2007
replace 	pi	=	1.27565	if 	year	==	2008
replace 	pi	=	1.24503	if 	year	==	2009
replace 	pi	=	1.28985	if 	year	==	2010
replace 	pi	=	1.37498	if 	year	==	2011 //投资平减指数


**************************************************************************
**投资和物质资本计算方法1：投资=固定资产原值-上一年固定资产原值-本年折旧**
**************************************************************************
gen ri1=ri0
gen rk1=rk0


**处理固定资产原值**

*2008年1494个样本缺失，2001年5个样本为负，2002年1个样本为负
drop if firm_name == "苏州振跃化纤有限公司"
egen firm_id2 = group(firm_id)
tsset firm_id2 year
replace fixed_assets_orig=l.fixed_assets_orig*gdzcyzzzl2008 if fixed_assets_orig==. & year==2008
replace fixed_assets_orig=l.fixed_assets_orig*gdzcyzzzl2009 if fixed_assets_orig==. & year==2009
replace fixed_assets_orig=l.fixed_assets_orig*gdzcyzzzl2002 if fixed_assets_orig<0 & year==2002
replace fixed_assets_orig=l.fixed_assets_orig*gdzcyzzzl2001 if fixed_assets_orig<0 & year==2001

*固定资产原值为0样本处理:36040个样本，以前一年固定资产原值和行业增长率推算
tsset firm_id2 year
local i=1999
while `i'<=2011 {
local j=`i'-1
bysort firm_id2: replace fixed_assets_orig=l.fixed_assets_orig*gdzcyzzzl`i' if fixed_assets_orig==0 & year==`i' & l.fixed_assets_orig!=. & gdzcyzzzl`i'!=.
bysort firm_id2: replace fixed_assets_orig=l2.fixed_assets_orig*gdzcyzzzl`i'*gdzcyzzzl`j' if fixed_assets_orig==0 & year==`i' & l2.fixed_assets_orig!=. & gdzcyzzzl`i'!=. & gdzcyzzzl`j'!=.
local i=`i'+1
}


**计算投资**

*实际投资*
tsset firm_id2 year
by firm_id2: gen ni1=fixed_assets_orig-l.fixed_assets_orig

forvalues i = 2(1) 13 {
by firm_id2: replace ni1=(fixed_assets_orig-l`i'.fixed_assets_orig)/`i' if ni1==.
}
replace ri1=ni1/pi if ri1==.

*折旧*
gen curr_depr1=curr_depr
by firm_id2: replace curr_depr1=accum_depr-l.accum_depr if curr_depr1==.
gen zjl=curr_depr1/fixed_assets_orig
sum zjl if zjl>0 & zjl<1,detail
sort year ind2
by year ind2:egen zjl_m=mean(zjl)if zjl>0 & zjl<1
sort year ind2 zjl_m
by year ind2:replace zjl_m=zjl_m[_cons] if zjl_m==.
replace zjl=zjl_m if zjl==. | zjl<=0 | zjl>=0.467
replace curr_depr1=fixed_assets_orig*zjl 

*实际净投资*
gen nni1=ni1-curr_depr1
gen rni1=nni1/pi

**计算物质资本**
tsset firm_id2 year
local i=1999
while `i'<=2011 {

replace rk1=l.rk1+rni1 if year==`i' & rk1==.
forvalues j = 2(1) 13 {
replace rk1=l`j'.rk1+`j'*rni1 if year==`i' & rk1==.
}

local i=`i'+1
}


*******************************************************
**投资和物质资本计算方法2：使用生产经营用固定资产原值**
*******************************************************
gen ri2=ri0
gen rk2=rk0


*实际投资*
tsset firm_id2 year
by firm_id2: gen ni2=fixed_assets_prod-l.fixed_assets_prod

forvalues i = 2(1) 13 {
by firm_id2: replace ni2=(fixed_assets_prod-l`i'.fixed_assets_prod)/`i' if ni2==.
}
replace ri2=ni2/pi if ri2==.

*折旧*
gen ssjyyzj=fixed_assets_prod*zjl 

*实际净投资*
gen nni2=ni2-ssjyyzj
gen rni2=nni2/pi

**计算物质资本**
tsset firm_id2 year
local i=1999
while `i'<=2011 {

replace rk2=l.rk2+rni2 if year==`i' & rk2==.
forvalues j = 2(1) 13 {
replace rk2=l`j'.rk2+`j'*rni2 if year==`i' & rk2==.
}

local i=`i'+1
}



*****************************************************
**投资和物质资本计算方法3：使用固定资产净值年平均值**
*****************************************************
gen rni3=ri0
gen rk3=rk0

**处理固定资产净值*

*2008年1514个样本缺失
tsset firm_id2 year
replace fixed_assets_net=l.fixed_assets_net*gdzcyzzzl2008 if fixed_assets_net==. & year==2008
replace fixed_assets_net=l.fixed_assets_net*gdzcyzzzl2009 if fixed_assets_net==. & year==2009

*固定资产净值为0或小于0样本处理
tsset firm_id2 year
local i=1999
while `i'<=2011 {
by firm_id2: replace fixed_assets_net=l.fixed_assets_net*gdzcyzzzl`i' if fixed_assets_net<=0 & year==`i' & l.fixed_assets_net!=. & gdzcyzzzl`i'!=.
local i=`i'+1
}
replace fixed_assets_net=. if fixed_assets_net<0


*计算投资*
tsset firm_id2 year 
by firm_id2: gen nni3=fixed_assets_net-l.fixed_assets_net

forvalues i = 2(1) 13 {
by firm_id2: replace nni3=(fixed_assets_net-l`i'.fixed_assets_net)/`i' if nni3==.
}

replace rni3=nni3/pi if rni3==.


**计算物质资本**

tsset firm_id2 year
local i=1999
while `i'<=2011 {

replace rk3=l.rk3+rni3 if year==`i' & rk3==.
forvalues j = 2(1) 13 {
replace rk3=l`j'.rk3+`j'*rni3 if year==`i' & rk3==.
}

local i=`i'+1
}

keep firm_id firm_name year ri1 rni1 rk1 ri2 rni2 rk2 rni3 rk3
label var ri1 "基于方法1（‘固定资产原值-上年固定资产原值）计算的真实投资”
label var rni1 "基于方法1计算的真实净投资（投资-折旧）”
label var rk1 "基于方法1计算的物质资本存量“
label var ri2 "基于方法2（‘生产经营用固定资产原值-上年生产经营用固定资产原值）计算的投资“
label var rni2 "基于方法2计算的真实净投资（投资-折旧）”
label var rk2 "基于方法2计算的物质资本存量“
label var rni3 "基于方法3计算的真实净投资（固定资产年平均余额-上年固定资产年平均余额）”
label var rk3 "基于方法3计算的物质资本存量“
sort firm_id year
erase "rk0.dta"
save "i&k_9809.dta",replace


/*
use "i & k_9811",clear
merge 1:1 firm_id year using "ASIF9809.dta"
drop _merge

tostring ind2, replace
merge m:1 ind2 year using "deflator_long.dta"
keep if _m ==3
drop _merge

gen rva = va/pj*100
gen ry = sales_revenue/pj*100
gen rm = intermediate/ipj*100
gen log_y = log(ry)
gen log_lab = log(employment)
gen log_materials = log(rm)
gen log_k = log(rk1)
gen log_investment = log(ri1)
egen id = group(firm_id)


// LP method
prodest log_y, method(lp) free(log_lab) proxy(log_materials) state(log_k)  id(id) t(year) reps(50) 
predict lp, resid

//LP method with ACF correction
prodest log_y, method(lp) free(log_lab) proxy(log_materials) state(log_k)  acf id(id) t(year) reps(50)
predict lpacf, resid

//OP method
prodest log_y, method(op) free(log_lab) proxy(log_investment) state(log_k)  id(id) t(year) reps(40) poly(4)
predict op, resid

//OP method with ACF correction
prodest log_y, method(op) free(log_lab) proxy(log_investment) state(log_k)  acf optimizer(nm) id(id) t(year) reps(50)  
predict opacf, resid

//WRDG method
prodest log_y, method(wrdg) free(log_lab) proxy(log_materials) state(log_k)  id(id) t(year) poly(2)
predict WRDG, resid

//MrEst method
*prodest log_y, method(mr) free(log_lab) proxy(log_materials) state(log_k) valueadded lags(1) id(id) t(year) poly(2)
*predict MrEst, resid