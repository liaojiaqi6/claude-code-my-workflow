---
paths:
  - "**/*.do"
  - "scripts/Stata/**"
---

# Stata Code Standards

**Standard:** Senior empirical economist / RA quality — reproducible, readable, journal-defensible.

---

## 1. Master Do-File Pattern

**All analysis is launched from a single entry point: `scripts/Stata/00_master.do`**

```stata
* ===========================================================================
* 00_master.do — Environmental Regulations and Firm Behavior
* Author: [Your name]
* Last modified: YYYY-MM-DD
* ===========================================================================
* Calls all numbered scripts in order.
* Run this file to reproduce all results from scratch.
* ===========================================================================

clear all
set more off
set seed 20240101          // YYYYMMDD format
cap log close
log using "logs/master_log.smcl", replace

* --- Global paths (relative to repo root) ---
global root    "."
global data    "${root}/Data"
global scripts "${root}/scripts/Stata"
global output  "${root}/Paper/tables"
global figures "${root}/Figures"

* --- Run scripts in order ---
do "${scripts}/01_clean.do"
do "${scripts}/02_merge.do"
do "${scripts}/03_descriptive.do"
do "${scripts}/04_main_regressions.do"
do "${scripts}/05_robustness.do"
do "${scripts}/06_figures_data.do"   // saves .rds for R figure scripts

log close
```

---

## 2. Individual Script Header

Every `.do` file starts with:

```stata
* ===========================================================================
* NN_description.do — [Brief description]
* Called by: 00_master.do
* Inputs:  ${data}/[input files]
* Outputs: ${output}/[output files]
* ===========================================================================

* (inherit globals from master — do NOT redefine paths here)
```

---

## 3. Reproducibility Requirements

- `clear all` at top of master only (not in sub-scripts — use `preserve`/`restore`)
- `set seed` once in master (YYYYMMDD format)
- `cap log close` before `log using`
- All paths via globals set in master — **no hardcoded absolute paths** in sub-scripts
- `version 17` (or your Stata version) in master for forward-compatibility

---

## 4. Variable Naming and Labeling

```stata
* --- Label variables immediately after creating them ---
gen ln_revenue = log(revenue)
label variable ln_revenue "Log total revenue (RMB, deflated)"

* --- Label values for categorical variables ---
label define treat_lbl 0 "Control" 1 "Treated"
label values treated treat_lbl

* --- Document data sources in notes ---
notes revenue: Source: Annual Survey of Industrial Production (ASIP), NBS
```

- `snake_case` for all variable names
- Units always in label (RMB, yuan, tonnes, employees)
- Deflation method documented in label or note

---

## 5. Regression Pattern (DDD)

```stata
* --- Standard DDD with reghdfe ---
reghdfe outcome ///
    c.treated##c.high_pollution##c.post ///
    controls, ///
    absorb(firmid year industry#year) ///
    vce(cluster firmid)

* --- Store and export ---
eststo m1
esttab m1 using "${output}/table_ddd.tex", ///
    replace label booktabs ///
    keep(*treated*high_pollution*post*) ///
    stats(N r2_a, labels("Observations" "Adj. R²")) ///
    title("Triple Difference Estimates") ///
    nonotes addnotes("Standard errors clustered at firm level." ///
                     "Fixed effects: firm, year, industry×year.")
```

- Always use `reghdfe` for multi-way FE (never `areg` or `xtreg` for high-dimensional FE)
- Always cluster at the appropriate level (usually firm)
- Always include `absorb()` details in table notes via `addnotes()`
- Use `///` line continuation for readability

---

## 6. Event Study Pattern

```stata
* --- Create relative time variable ---
gen event_time = year - policy_year
replace event_time = -5 if event_time < -5   // bin left endpoint
replace event_time = 5  if event_time > 5    // bin right endpoint
label variable event_time "Years relative to regulation (t=-1 omitted)"

* --- Event study regression ---
forvalues t = -5/5 {
    if `t' != -1 {                             // omit t=-1 as baseline
        gen event_`t' = (event_time == `t') * treated
    }
}

reghdfe outcome event_-5 event_-4 event_-3 event_-2 ///
                event_0 event_1 event_2 event_3 event_4 event_5 ///
    controls, absorb(firmid year) vce(cluster firmid)
```

---

## 7. Data Integrity

```stata
* --- Assert before merging ---
isid firmid year                    // check unique identifier
assert !missing(firmid)

* --- Document merge results ---
merge 1:1 firmid year using "${data}/pollution.dta"
tab _merge
assert _merge != 2                  // no unmatched master obs
drop _merge

* --- Winsorize with documentation ---
winsor2 revenue, cuts(1 99) suffix(_w)
label variable revenue_w "Revenue, winsorized 1-99%"
```

---

## 8. Preserve/Restore Pattern

```stata
* --- Use preserve/restore instead of saving temp files ---
preserve
    keep if industry == "manufacturing"
    reghdfe outcome treated, absorb(firmid year) vce(cluster firmid)
    eststo m_manuf
restore
```

---

## 9. Capture for Non-Critical Operations

```stata
* --- Use capture only for operations that may legitimately fail ---
cap drop temp_var               // drop if exists
cap mkdir "${output}"           // create dir if not exists

* --- NEVER use capture to silence real errors ---
* BAD:  cap reghdfe outcome treated ...
* GOOD: reghdfe outcome treated ...
```

---

## 10. Code Quality Checklist

```
[ ] 00_master.do is the single entry point
[ ] All paths defined as globals in master only
[ ] set seed once at master top (YYYYMMDD)
[ ] cap log close before log using
[ ] All variables labeled with units
[ ] reghdfe used for multi-way FE
[ ] Clustering level consistent with paper
[ ] Merge results documented (tab _merge)
[ ] Winsorization documented in variable label
[ ] No hardcoded absolute paths in sub-scripts
[ ] preserve/restore instead of temp datasets
[ ] Table output matches paper specification exactly
```
