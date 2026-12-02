*=================================================================*
* 00_master.do — Environmental Regulations and Firm Behavior
* Project: 11th FYP
* Institution: Renmin University of China, Department of Economics
* Author: Jiaqi Liao
* Last modified: 2026-03-25
*=================================================================*
* Entry point for the full analysis pipeline.
* Run this file to reproduce all results from scratch.
*
* PIPELINE:
*   Step 1a: matchPK.do            → match m*.dta + gq*.dta panels
*   Step 1b: merge_tfp_ASIF_name.do → merge TFP into ASIF panel
*   Step 2:  [i&k9809_202509.do]   → capital stock (skipped this stage)
*   Step 3:  clean_ASIF_202509.do  → clean & filter ASIF → ASIF0109.dta
*   Step 4:  clean_pollution.do    → industry pollution intensity
*   Step 5:  graph_stat_4 groups_level.do → DDD + event-study regressions
*=================================================================*

* Reject retired registry commands before changing the caller's Stata session.
args task
if inlist("`task'", "registry_resolutions", "exact_registry_merge", "unique_registry_merge") {
    display as error "Historical TFP registry modes are archived. Use scripts/asif_card/00_master.ps1."
    exit 198
}

clear all
set more off
cap log close

* --- Global path definitions (all paths relative to project root) ---
global root    "."
global data    "${root}/Data"
global scripts "${root}/scripts/Stata"
global output  "${root}/output"
global logs    "${root}/logs"

* --- Create output directories if they don't exist ---
cap mkdir "${output}"
cap mkdir "${output}/baseline"
cap mkdir "${logs}"
cap mkdir "${data}/temp"

* --- Session log ---
local fn1 = subinstr("`c(current_date)'"," ","",3)
log using "${logs}/s`fn1'_master.log", text replace

* =================================================================
* Steps 1–4: DATA PREPARATION (outputs already exist — uncomment to re-run)
* =================================================================

* Step 1a: Match raw ASIF annual panels (m*.dta + gq*.dta)
*          Output: match.YYYY.dta (temp), then appended into ASIF9809_raw.dta
* NOTE: requires clean.do (not yet in scripts/Stata/) and all gq/m raw files
* do "${scripts}/matchPK.do"

* Step 1b: Merge TFP estimates into ASIF panel
*          Output: ASIFtfp9809_raw.dta
* do "${scripts}/merge_tfp_ASIF_name.do"

* Step 2: Calculate real capital stock and investment [SKIPPED THIS STAGE]
*         Output: i&k_9809.dta
* do "${scripts}/i&k9809_202509.do"

* Step 3: Clean ASIF panel (filter, winsorise, deflate, create deciles)
*         Output: ${data}/ASIF0109.dta
* do "${scripts}/clean_ASIF_202509.do"

* Step 4: Clean industry pollution intensity data
*         Output: ${data}/pollution.dta
* do "${scripts}/clean_pollution.do"

* =================================================================
* Step 5: MAIN ANALYSIS — DDD + Event Study (active)
* =================================================================
* Inputs:  ${data}/ASIF0109.dta, ${data}/Target_11FYP.dta, ${data}/pollution.dta
* Outputs: ${output}/baseline/*.xls (regression tables), *.tif (event-study graphs)

do "${scripts}/graph_stat_4 groups_level.do"

* =================================================================
log close
