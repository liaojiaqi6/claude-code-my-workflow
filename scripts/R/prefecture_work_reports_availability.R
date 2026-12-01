# Availability of prefecture work reports and overlap with independently observed land outcomes.
# Environmental Regulations and Firm Behavior project, Renmin University of China.
# Run from the project root after scripts/work_reports/audit_reports.py.
# The dependent variable is a city's share of candidate reports, including verified recoveries.
# Exports report_land_panel.csv, availability_slopes.csv and availability_models.rds.
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(20261127)
out <- file.path("output", "prefecture_work_reports")
land_dir <- file.path("output", "prefecture_land_yearbooks", "analysis")
panel <- fread(file.path(out, "target_city_years.csv"), encoding = "UTF-8")
city_year <- c("city_code_2005", "year")
stopifnot(!anyDuplicated(panel, by = city_year), is.logical(panel$available),
          !anyNA(panel$available),
          all(panel[, identical(sort(year), 2002:2010), by = city_code_2005]$V1),
          all(panel[, uniqueN(.SD), by = city_code_2005,
                    .SDcols = c("province", "so2_target", "cod_target")]$V1 == 1L),
          all(is.finite(panel$so2_target)), all(is.finite(panel$cod_target)))

henan <- fread(file.path(land_dir, "matched_henan_yearbook.csv"), encoding = "UTF-8")
fiscal <- fread(file.path(land_dir, "matched_fiscal_ratio.csv"), encoding = "UTF-8")
stopifnot(!anyDuplicated(henan, by = city_year), !anyDuplicated(fiscal, by = city_year))
joined <- merge(panel, henan[, .(city_code_2005, year, grants_n, grant_area_ha,
                                 grant_amount_10k_yuan, amount_label, table_number, source_url)],
                by = city_year, all.x = TRUE)
joined <- merge(joined, fiscal[, .(city_code_2005, year, ratio_pp, ratio_status)],
                by = city_year, all.x = TRUE)
stopifnot(nrow(joined) == nrow(panel), all(joined[henan_land == TRUE, !is.na(grants_n)]))
fwrite(joined, file.path(out, "report_land_panel.csv"), bom = TRUE)

periods <- list(pre = 2003:2005, post = 2007:2010)
models <- list()
results <- list()
for (period in names(periods)) {
  years <- periods[[period]]
  by_city <- panel[year %in% years, .(coverage_pp = 100 * mean(available)),
                   by = .(city_code_2005, province, so2_target, cod_target)]
  # A province with one target city supplies no within-province comparison.
  by_city[, province_n := .N, by = province]
  sample <- by_city[province_n >= 2L]
  sample[, `:=`(so2_dose = so2_target / 10, cod_dose = cod_target / 10)]
  model <- feols(coverage_pp ~ so2_dose + cod_dose | province, data = sample, vcov = ~province)
  ci <- confint(model, level = 0.95)
  stopifnot(nobs(model) == nrow(sample), identical(names(coef(model)), rownames(ci)),
            identical(names(coef(model)), c("so2_dose", "cod_dose")))
  models[[period]] <- model
  results[[period]] <- data.table(period, target = names(coef(model)), estimate = unname(coef(model)),
                                 ci_low = ci[, 1], ci_high = ci[, 2], cities = nobs(model),
                                 provinces = uniqueN(sample$province))
}
coefs <- rbindlist(results)
fwrite(coefs, file.path(out, "availability_slopes.csv"), bom = TRUE)
saveRDS(list(models = models, results = coefs, years = periods),
        file.path(out, "availability_models.rds"))
