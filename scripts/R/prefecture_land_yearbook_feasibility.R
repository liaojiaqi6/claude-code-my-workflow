# Prefecture land finance and 11th Five-Year Plan targets, 2001–2010
# Research feasibility analysis. Run from the repository root.
# Inputs: yearbook extracts and target/city files listed below.
# Outputs: matched panels, cross-source comparisons and diagnostic estimates.

suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(haven)
})
set.seed(42)
root <- file.path("output", "prefecture_land_yearbooks")
out <- file.path(root, "analysis")
dir.create(out, showWarnings = FALSE, recursive = TRUE)
target_dir <- file.path("output", "prefecture_so2_cod", "preflight", "tables")
targets <- fread(file.path(target_dir, "city_samples.csv"), encoding = "UTF-8")
targets <- targets[, .(city_code_2005, city_name, province, so2_dose, cod_dose,
                       complete_targets, boundary_flag)]
stopifnot(!anyDuplicated(targets$city_name), !anyDuplicated(targets$city_code_2005))
published <- fread(file.path(root, "national", "zeng_land_proxies_2003_2010.csv"),
                   encoding = "UTF-8")
id_pairs <- unique(published[, .(city, id)])
stopifnot(!anyDuplicated(published[, .(city, year)]),
          !anyDuplicated(id_pairs$city), !anyDuplicated(id_pairs$id),
          all(is.finite(published$lfd)),
          identical(sort(unique(published$year)), 2003:2010),
          all(published[, .N, by = city]$N == 8L))
city_keys <- merge(targets, unique(published[, .(city_name = city, study_id = id)]),
                   by = "city_name", all = TRUE)
city_keys[, ratio_status := fcase(
  is.na(study_id), "absent from published workbook",
  is.na(complete_targets) | !complete_targets, "lacks a complete project target pair",
  default = "matched")]
city_keys[ratio_status == "matched", cities_in_province := .N, by = province]
city_keys[ratio_status == "matched" & cities_in_province == 1L,
          ratio_status := "matched, singleton province"]
fwrite(city_keys, file.path(out, "city_crosswalk.csv"), bom = TRUE)

national <- merge(published[, .(city_name = city, year, lfd)],
                  city_keys[complete_targets == TRUE], by = "city_name")
national[, ratio_pp := 100 * lfd]

# Compare both fiscal columns exactly as labeled in the supplied Stata file.
# The source labels and the geographic coverage suggested by the amounts can differ.
budget_name <- "地方一般公共预算收入_全市_万元"
district_name <- "地方一般公共预算收入_市辖区_万元"
budget <- as.data.table(read_dta(file.path("Data", "city_socioecon_2001_2010.dta"),
  col_select = tidyselect::all_of(c("city_code", "year", budget_name, district_name))))
setnames(budget, c("city_code", budget_name, district_name),
         c("city_code_2005", "budget_labeled_whole", "budget_labeled_district"))
bridge <- fread(file.path(target_dir, "approved_city_bridges.csv"))
budget[bridge, on = .(city_code_2005 = city_code_raw), city_code_2005 := i.city_code_2005]
stopifnot(!anyDuplicated(budget[, .(city_code_2005, year)]))
national <- merge(national, budget, by = c("city_code_2005", "year"), all.x = TRUE)
henan_source <- fread(file.path(root, "henan", "henan_land_grants.csv"), encoding = "UTF-8")
henan <- merge(henan_source[geo_level == "prefecture"], targets[complete_targets == TRUE],
               by = c("city_code_2005", "city_name"))
stopifnot(!anyDuplicated(henan[, .(city_code_2005, year)]),
          nrow(henan) == nrow(henan_source[geo_level == "prefecture"]),
          all(henan[, .N, by = city_code_2005]$N == 10L),
          identical(sort(unique(henan$year)), 2001:2010))
tianshui <- fread(file.path(root, "local_benchmarks", "tianshui_2001_2010.csv"),
                  encoding = "UTF-8")
reference_amounts <- rbind(
  henan[, .(city_code_2005, year, published_amount = grant_amount_10k_yuan,
            geography = "Henan prefectures", amount_label)],
  tianshui[, .(city_code_2005, year, published_amount = fees_receivable_10k_yuan,
               geography = "Tianshui", amount_label = "应收出让金")]
)
overlap <- merge(national[, .(city_code_2005, city_name, year, lfd,
                              budget_labeled_whole, budget_labeled_district)], reference_amounts,
                 by = c("city_code_2005", "year"))
overlap <- melt(overlap, measure.vars = c("budget_labeled_whole", "budget_labeled_district"),
                variable.name = "denominator_field", value.name = "budget_10k_yuan")
overlap[, check_implied_amount := lfd * budget_10k_yuan]
overlap[is.finite(published_amount) & published_amount > 0,
        relative_gap := (check_implied_amount - published_amount) / published_amount]
gaps <- overlap[is.finite(relative_gap), .(n = .N,
  median_abs_gap_pct = 100 * median(abs(relative_gap)),
  max_abs_gap_pct = 100 * max(abs(relative_gap)),
  within_5_percent = sum(abs(relative_gap) <= .05)),
  by = .(geography, year, amount_label, denominator_field)]
fwrite(overlap, file.path(out, "amount_validation_rows.csv"), bom = TRUE)
fwrite(gaps, file.path(out, "amount_validation_by_year.csv"), bom = TRUE)
parcel <- as.data.table(readRDS(file.path("output", "prefecture_land_listing", "audit",
                                         "city_year_land_contracts.rds")))
hn_parcel <- parcel[as.integer(city_code4) %in% henan$city_code_2005 & year %in% 2001:2010,
                    .(observed_cities = uniqueN(city_code4), parcel_rows = sum(contracts),
                      recorded_paid_method = sum(market_contracts + agreement_contracts)),
                    by = year]
hn_cover <- merge(henan[, .(prefectures = .N, yearbook_paid_grants = sum(grants_n)), by = year],
                  hn_parcel, by = "year", all.x = TRUE)
# These zeros count records stored in this particular archive, independently of real supply.
setnafill(hn_cover, fill = 0, cols = c("observed_cities", "parcel_rows", "recorded_paid_method"))
fwrite(hn_cover, file.path(out, "henan_count_comparison.csv"))

# Each coefficient is per 10 percentage points of one assigned reduction target,
# conditional on the other. Select groups that contribute within-province variation.
national[, post := as.integer(year >= 2006L)]
henan[, post := as.integer(year >= 2006L)]
national_sample <- national[ratio_status == "matched"]
fwrite(national, file.path(out, "matched_fiscal_ratio.csv"), bom = TRUE)
fwrite(henan, file.path(out, "matched_henan_yearbook.csv"), bom = TRUE)
hunan <- fread(file.path(root, "industrial", "hunan_all_use_supply_2001_2010.csv"),
               encoding = "UTF-8")
setnames(hunan, "city_code4", "city_code_2005")
hunan_match <- merge(hunan, targets, by = c("city_code_2005", "city_name"), all.x = TRUE)
stopifnot(nrow(hunan_match) == nrow(hunan), !anyDuplicated(hunan_match[, .(city_code_2005, year)]))
fwrite(hunan_match, file.path(out, "hunan_all_use_coverage.csv"), bom = TRUE)
fits <- list()

#' Estimate a static comparison and an annual event study on identical rows.
diagnose <- function(d, outcome, cluster_key, label, adjusted = FALSE) {
  # The input outcomes are already scaled in the units reported in the tables.
  d <- d[is.finite(get(outcome))]
  support <- unique(d[, .(province, city_code_2005, so2_dose, cod_dose)])
  doses <- support[, .(s = so2_dose - mean(so2_dose),
                        c = cod_dose - mean(cod_dose)), by = province]
  stopifnot(qr(as.matrix(doses[, .(s, c)]))$rank == 2L, 2005L %in% d$year)
  cluster_formula <- reformulate(cluster_key)
  rhs <- c(pooled = "post:so2_dose + post:cod_dose",
           annual = "i(year, so2_dose, ref = 2005) + i(year, cod_dose, ref = 2005)")
  if (adjusted) {
    rhs[] <- paste(rhs, "+ i(year, baseline_log_gdp_per_capita, ref = 2005)",
                   "+ i(year, baseline_secondary_share, ref = 2005)")
  }
  model <- lapply(rhs, function(x) {
    f <- as.formula(paste(outcome, "~", x, "| city_code_2005 + province^year"))
    feols(f, data = d, vcov = cluster_formula, notes = FALSE)
  })
  stopifnot(all(vapply(model, nobs, integer(1)) == nrow(d)),
            all(vapply(model, function(x) is.null(x$collin.var), logical(1))))
  estimated <- rbindlist(lapply(names(model), function(spec) {
    m <- model[[spec]]
    b <- as.data.table(coeftable(m), keep.rownames = "term")
    setnames(b, c("term", "estimate", "se", "t", "p"))
    ci <- confint(m)
    b[, `:=`(ci_low = ci[term, 1L], ci_high = ci[term, 2L], spec = spec)]
    b
  }))
  estimated[, `:=`(sample = label, outcome = outcome, observations = nrow(d),
                  cities = uniqueN(d$city_code_2005), provinces = uniqueN(d$province),
                  cluster = cluster_key)]
  leads <- sort(unique(d[year < 2005L, year]))
  lead_pattern <- paste0("^year::(", paste(leads, collapse = "|"), "):")
  tests <- rbindlist(lapply(c("so2_dose", "cod_dose", "both"), function(term) {
    rx <- paste0(lead_pattern, if (term == "both") "(so2_dose|cod_dose)$" else term)
    n_leads <- sum(grepl(rx, names(coef(model$annual))))
    stopifnot(n_leads == length(leads) * if (term == "both") 2L else 1L)
    w <- wald(model$annual, keep = rx, print = FALSE)
    data.table(sample = label, outcome = outcome, target = term, restrictions = n_leads,
               statistic = w$stat, df1 = w$df1, df2 = w$df2, p = w$p)
  }))
  list(model = model, coefficients = estimated, tests = tests)
}

fits$national <- diagnose(national_sample, "ratio_pp", "province", "national")
# Check leverage from negative targets (allowed emission increases) separately.
city_doses <- unique(national_sample[, .(city_code_2005, so2_dose, cod_dose)])
city_support <- unique(national_sample[, .(city_code_2005, city_name, province,
                                           so2_dose, cod_dose)])
for (target in c("so2_dose", "cod_dose")) {
  other <- setdiff(c("so2_dose", "cod_dose"), target)
  partial <- resid(lm(reformulate(c("factor(province)", other), response = target),
                      data = city_support))
  city_support[, (paste0(target, "_partial_ss_share")) := partial^2 / sum(partial^2)]
}
fwrite(city_support, file.path(out, "target_support.csv"), bom = TRUE)
inside_middle <- function(x) {
  bounds <- quantile(x, c(.10, .90), names = FALSE)
  between(x, bounds[1L], bounds[2L])
}
middle_ids <- city_doses[inside_middle(so2_dose) & inside_middle(cod_dose), city_code_2005]
middle <- national_sample[city_code_2005 %in% middle_ids]
middle[, middle_cities := uniqueN(city_code_2005), by = province]
fits$middle <- diagnose(middle[middle_cities >= 2L], "ratio_pp", "province",
                        "national_joint_central_80pct")
stable <- national_sample[boundary_flag == FALSE]
stable[, stable_cities_in_province := uniqueN(city_code_2005), by = province]
fits$stable <- diagnose(stable[stable_cities_in_province >= 2L],
                       "ratio_pp", "province", "national_boundary_check")
baseline <- as.data.table(readRDS(file.path("output", "prefecture_so2_cod", "preflight",
                                          "analysis_panel.rds")))
baseline <- unique(baseline[, .(city_code_2005, baseline_log_gdp_per_capita,
                                baseline_secondary_share)])
stopifnot(!anyDuplicated(baseline$city_code_2005))
adjust <- merge(national_sample, na.omit(baseline), by = "city_code_2005")
adjust[, adj_cities := uniqueN(city_code_2005), by = province]
fits$adjusted <- diagnose(adjust[adj_cities >= 2L], "ratio_pp", "province",
                          "national_baseline_controls", adjusted = TRUE)
# The Henan source uses a grant-specific value column and separates rental income.
# Estimate its nominal series only when the printed Chinese column is consistent.
stopifnot(all(henan$grant_area_ha > 0, na.rm = TRUE))
henan[, log_grant_area := log(grant_area_ha)]
fits$henan_area <- diagnose(henan, "log_grant_area", "city_code_2005", "Henan")
if (identical(unique(henan$amount_label), "出让收入") &&
    all(is.finite(henan$grant_amount_10k_yuan) & henan$grant_amount_10k_yuan > 0)) {
  henan[, log_grant_amount := log(grant_amount_10k_yuan)]
  fits$henan_amount <- diagnose(henan, "log_grant_amount", "city_code_2005", "Henan")
}
coefficients <- rbindlist(lapply(fits, `[[`, "coefficients"))
pretests <- rbindlist(lapply(fits, `[[`, "tests"))
fwrite(coefficients, file.path(out, "coefficients.csv"))
fwrite(pretests, file.path(out, "pretrend_tests.csv"))
saveRDS(list(models = fits, crosswalk = city_keys, fiscal_ratios = national,
             henan = henan, overlap = overlap, coefficients = coefficients, pretests = pretests),
        file.path(out, "feasibility.rds"))
