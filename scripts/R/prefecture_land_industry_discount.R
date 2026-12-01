# Seasonal check of the May 2009 industrial land price-floor adjustment.
# Run from the project root after building the prefecture land-industry cells.
# Compares COD-intensive food and beverage divisions (13–15) with
# pharmaceuticals (27), which is outside the agricultural-processing list.
# No input identifies actual project eligibility or an awarded discount.

suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(42)
setFixest_nthreads(2)

cells_dir <- file.path("output", "prefecture_land_industry", "cells")
results_dir <- file.path("output", "prefecture_land_industry", "discount")
dir.create(results_dir, recursive = TRUE, showWarnings = FALSE)
months <- fread(file.path(cells_dir, "city_industry_month_sparse.csv"))
coverage <- fread(file.path(cells_dir, "city_month_coverage.csv"))
targets <- fread(file.path("output", "land_use_target_screen_2001_2010",
                           "city_screen.csv"))[
  , .(city_code_2005, province, so2_dose = so2_target / 10, cod_dose = cod_target / 10)]

stopifnot(!anyDuplicated(targets$city_code_2005),
          !anyDuplicated(coverage, by = c("city_code_2005", "year", "month")),
          !anyDuplicated(months, by = c("city_code_2005", "year", "month", "industry")))

# Establish annual reporting support, then distinguish a monthly zero in one
# sector from a month with no recorded land activity anywhere in the city.
annual <- coverage[, .(mapped = sum(mapped_manufacturing)), by = .(city_code_2005, year)]
eligible <- annual[year %between% c(2007, 2010) & mapped > 0,
                   .N, by = city_code_2005][N == 4, city_code_2005]
window_months <- c(1:4, 9:12)
window_years <- 2008:2009
target_months <- coverage[city_code_2005 %in% eligible & year %in% window_years &
                         month %in% window_months & all_contracts > 0]
target_months[, late := as.integer(month >= 9)]
window_support <- target_months[, .(months_seen = .N, mapped = sum(mapped_manufacturing)),
                                by = .(city_code_2005, year, late)]
eligible <- window_support[months_seen == 4 & mapped > 0,
                           .N, by = city_code_2005][N == 4, city_code_2005]
cities <- targets[city_code_2005 %in% eligible & is.finite(so2_dose) & is.finite(cod_dose)]
cities[, cities_per_province := .N, by = province]
cities <- cities[cities_per_province >= 2]

# Equal-length windows leave May–August aside for rule publication, local
# implementation, and the time between a grant decision and its contract.
subset_months <- months[city_code_2005 %in% cities$city_code_2005 &
                        year %in% window_years & month %in% window_months &
                        industry %in% c(13L, 14L, 15L, 27L)]
subset_months[, `:=`(listed = as.integer(industry %in% 13:15), late = as.integer(month >= 9))]
bins <- subset_months[, .(
  counts = sum(paid_contracts),
  observed_area = sum(paid_area, na.rm = TRUE),
  missing_area_contracts = sum(paid_area_missing_n)
), by = .(city_code_2005, year, late, listed)]
panel <- merge(CJ(city_code_2005 = cities$city_code_2005, year = window_years,
                  late = 0:1, listed = 0:1), bins, all.x = TRUE)
panel[is.na(counts), `:=`(counts = 0L, observed_area = 0, missing_area_contracts = 0L)]
# A genuinely empty cell has zero area. Partial area in a positive cell is
# unknown for this outcome, and the associated count remains available.
panel[, area := fifelse(missing_area_contracts == 0, observed_area, NA_real_)]
panel <- merge(panel, cities, by = "city_code_2005")
panel[, `:=`(
  cod_timing = cod_dose * listed * late * (year == 2009),
  so2_timing = so2_dose * listed * late * (year == 2009)
)]
stopifnot(nrow(panel) == 8L * nrow(cities),
          !anyDuplicated(panel, by = c("city_code_2005", "year", "late", "listed")),
          all(panel[counts == 0, area == 0]))
coverage_summary <- panel[, .(cities = uniqueN(city_code_2005), provinces = uniqueN(province),
  contracts = sum(counts), cells = .N, positive_count_cells = sum(counts > 0),
  area_missing_cells = sum(is.na(area)), area_positive_known = sum(area > 0, na.rm = TRUE)),
  by = .(year, late, listed)]
fwrite(coverage_summary[order(year, late, listed)], file.path(results_dir, "window_coverage.csv"))

# City×group×season absorbs recurring city-specific classification seasonality.
# City×group×year absorbs each city's average group-specific change.
# City×year×season and province×group×year×season absorb the local changes
# common to groups and the province-specific timing of shocks to each group.
fits <- list()
estimates <- list()
leaves <- list()
for (outcome in c("counts", "area")) {
  # With the three city-specific pairwise effects a 2×2×2 table has one
  # free contrast. If there is a zero on both diagonals (four alternating
  # cells per diagonal), the observed margins force that contrast: this
  # jurisdiction contributes no information. A missing cell likewise
  # leaves at most seven responses for seven city-specific margins.
  fit_data <- copy(panel)
  fit_data[, parity := (year + listed + late) %% 2L]
  fit_data[, `:=`(
    full = all(is.finite(get(outcome))),
    even_positive = all(get(outcome)[parity == 0L] > 0),
    odd_positive = all(get(outcome)[parity == 1L] > 0)
  ), by = city_code_2005]
  fit_data <- fit_data[full & (even_positive | odd_positive)]
  fit_data[, province_support := uniqueN(city_code_2005) > 1L &&
             any(even_positive) && any(odd_positive), by = province]
  fit_data <- fit_data[province_support == TRUE]
  formula <- as.formula(paste(outcome, "~ cod_timing + so2_timing |",
    "city_code_2005^listed^year + city_code_2005^listed^late +",
    "city_code_2005^year^late + province^listed^year^late"))
  fit <- fepois(formula, data = fit_data, vcov = ~city_code_2005, data.save = TRUE,
                fixef.iter = 20000, glm.iter = 150, glm.tol = 1e-9)
  stopifnot(isTRUE(fit$convStatus), length(coef(fit)) == 2L)
  fits[[outcome]] <- fit
  used <- fit_data[fixest::obs(fit)]
  for (cluster in c("city_code_2005", "province")) {
    model_summary <- summary(fit, vcov = as.formula(paste("~", cluster)))
    ct <- coeftable(model_summary)
    clusters <- uniqueN(used[[cluster]])
    critical <- qt(0.975, clusters - 1L)
    low <- ct[, 1] - critical * ct[, 2]
    high <- ct[, 1] + critical * ct[, 2]
    estimates[[paste(outcome, cluster)]] <- data.table(
      outcome, cluster, pollutant = c("COD", "SO2"), log_estimate = ct[, 1],
      cluster_se = ct[, 2], log_ci_low = low, log_ci_high = high,
      p = 2 * pt(-abs(ct[, 1] / ct[, 2]), clusters - 1L),
      effect_pct = expm1(ct[, 1]) * 100, ci_low = expm1(low) * 100,
      ci_high = expm1(high) * 100, n = nobs(fit),
      cities = uniqueN(used$city_code_2005), provinces = uniqueN(used$province),
      clusters, common_screen_cities = nrow(cities)
    )
    stopifnot(identical(rownames(ct), c("cod_timing", "so2_timing")))

    for (unit in unique(used[[cluster]])) {
      remainder <- used[get(cluster) != unit]
      remainder[, supported := uniqueN(city_code_2005) >= 2L &&
                  any(even_positive) && any(odd_positive), by = province]
      remainder <- remainder[supported == TRUE]
      refit <- tryCatch(
        fepois(formula, data = remainder, vcov = "iid", ssc = ssc(K.adj = FALSE), fixef.iter = 20000,
               glm.iter = 150, glm.tol = 1e-9),
        error = function(e) e
      )
      converged <- inherits(refit, "fixest") && isTRUE(refit$convStatus) &&
        all(c("cod_timing", "so2_timing") %in% names(coef(refit))) &&
        all(is.finite(coef(refit)))
      leaves[[paste(outcome, cluster, unit)]] <- data.table(
        outcome, deleted_level = cluster, omitted = unit,
        cities = uniqueN(remainder$city_code_2005), provinces = uniqueN(remainder$province),
        converged, cod_log = if (converged) coef(refit)[["cod_timing"]] else NA_real_,
        so2_log = if (converged) coef(refit)[["so2_timing"]] else NA_real_
      )
    }
  }
}
result <- rbindlist(estimates)
influence <- rbindlist(leaves)
influence[, `:=`(cod_pct = 100 * expm1(cod_log), so2_pct = 100 * expm1(so2_log))]
fwrite(result, file.path(results_dir, "discount_timing_estimates.csv"))
fwrite(influence, file.path(results_dir, "discount_timing_influence.csv"))
fwrite(panel, file.path(results_dir, "discount_timing_cells.csv"))
saveRDS(list(models = fits, panel = panel, coverage = coverage_summary, estimates = result,
             influence = influence),
        file.path(results_dir, "discount_timing.rds"))
print(result[cluster == "city_code_2005", .(outcome, pollutant, effect_pct,
                                            ci_low, ci_high, cities, provinces, n, p)])
