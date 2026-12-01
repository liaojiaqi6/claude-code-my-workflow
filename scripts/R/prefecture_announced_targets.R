# Annual economic growth targets in prefectural government work reports
# Author: Environmental Regulations and Firm Behavior project
# Input: one row per target-assigned city and programme year in coded_panel.csv.
# Outputs: province-clustered static and event estimates, diagnostics, fitted models.
# Run from the repository root. Optional arguments override input CSV and output directory.
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(42)
setFixest_nthreads(1)

args <- commandArgs(trailingOnly = TRUE)
out <- file.path("output", "prefecture_work_reports", "target_coding")
input <- if (length(args)) args[[1]] else file.path(out, "coded_panel.csv")
if (length(args) >= 2L) out <- args[[2]]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
study_years <- c(2003:2005, 2007:2010)
ref_year <- 2005L
outcomes <- c("gdp", "fiscal_local", "fiscal_budget", "fiscal_total", "fiscal_generic")
doses <- c("so2_dose", "cod_dose")
local_series <- c("fiscal_local", "fiscal_budget")
panel <- fread(input, encoding = "UTF-8", na.strings = c("NA", ""))
stopifnot(all(c("city_code_2005", "province_code", "year", "available",
                doses, outcomes) %in% names(panel)))
panel <- panel[year %in% study_years]
panel[, city_code_2005 := as.integer(city_code_2005)]
panel[, province_code := as.integer(province_code)]
panel[, available := as.integer(available)]
parse_target <- function(x) {
  value <- suppressWarnings(as.numeric(x))
  stopifnot(all(is.na(x) | is.finite(value)))
  value
}
panel[, (outcomes) := lapply(.SD, parse_target), .SDcols = outcomes]
rule_fields <- paste0(c("gdp", local_series), "_rule")
have_rules <- all(c(rule_fields, "source_type") %in% names(panel))
if (have_rules) panel[, (rule_fields) := lapply(.SD, parse_target), .SDcols = rule_fields]
stopifnot(!anyNA(panel[, c("city_code_2005", "province_code", doses), with = FALSE]),
          all(panel$available %in% 0:1),
          all(panel[, identical(sort(year), study_years), by = city_code_2005]$V1),
          panel[, uniqueN(.SD), by = city_code_2005, .SDcols = c("province_code", doses)][, all(V1 == 1L)])

# Compare the exposure scale and complete roster to the existing prefecture analysis.
roster <- fread(file.path("output", "prefecture_so2_cod", "preflight", "tables", "city_samples.csv"))
verified <- merge(unique(panel[, .(city_code_2005, province_code, so2_dose, cod_dose)]),
                  roster[complete_targets == TRUE, .(city_code_2005, province, so2_dose, cod_dose)],
                  by = "city_code_2005", all = TRUE, suffixes = c("", "_roster"))
stopifnot(nrow(verified) == nrow(roster[complete_targets == TRUE]), !anyNA(verified),
          all(verified$province_code == verified$province),
          isTRUE(all.equal(verified$so2_dose, verified$so2_dose_roster)),
          isTRUE(all.equal(verified$cod_dose, verified$cod_dose_roster)))
# Negative signed assignments allowed emissions to grow from the baseline. Fix cutoffs
# on the entire eligible roster before seeing which cities have a coded report outcome.
cutoffs <- verified[, lapply(.SD, quantile, probs = c(.1, .9)), .SDcols = doses]
panel[, middle_targets := between(so2_dose, cutoffs$so2_dose[1], cutoffs$so2_dose[2]) &
                          between(cod_dose, cutoffs$cod_dose[1], cutoffs$cod_dose[2])]
baseline <- as.data.table(readRDS(file.path("output", "prefecture_so2_cod", "preflight",
                                          "analysis_panel.rds")))
baseline <- unique(baseline[, .(city_code_2005, baseline_secondary_share,
                                baseline_log_gdp_per_capita)])
stopifnot(!anyDuplicated(baseline$city_code_2005))
panel <- merge(panel, baseline, by = "city_code_2005", all.x = TRUE)
panel[, report_balanced := all(available == 1L), by = city_code_2005]
panel[, post := as.integer(year > ref_year)]
panel[, gdp_coded := 100 * is.finite(gdp)]
panel[, fiscal_coded := 100 * (is.finite(fiscal_local) | is.finite(fiscal_budget))]
panel[, report_available := 100 * available]
stopifnot(all(is.na(panel[available == 0L, ..outcomes])))

#' Construct a series-preserving panel. Every programme year receives total weight one.
make_long <- function(name, rules_only = FALSE) {
  labels <- if (name == "fiscal_consistent") local_series else name
  ids <- c("city_code_2005", "province_code", "year", "post", doses, "report_balanced", "middle_targets",
           "baseline_secondary_share", "baseline_log_gdp_per_capita")
  input_panel <- panel
  if (rules_only) {
    input_panel <- panel[is.na(source_type) | source_type != "dated abstract"]
    input_panel[, (labels) := .SD, .SDcols = paste0(labels, "_rule")]
  }
  d <- melt(input_panel, id.vars = ids, measure.vars = labels, variable.name = "series",
            value.name = "value", variable.factor = FALSE)
  d <- d[is.finite(value)]
  d[, city_series := .GRP, by = .(city_code_2005, series)]
  d[, coded_years := uniqueN(year), by = city_series]
  d
}

#' Retain only like-labelled city series with observations on both sides and
#' province-years with more than one city. Iteration handles cascading losses.
prepare <- function(d, spec) {
  d <- copy(d)
  if (spec == "candidate_balanced") d <- d[report_balanced == TRUE]
  if (spec == "middle_targets") d <- d[middle_targets == TRUE]
  if (spec == "coded_balanced") d <- d[coded_years == length(study_years)]
  if (spec == "baseline_adjusted") {
    d <- d[is.finite(baseline_secondary_share) & is.finite(baseline_log_gdp_per_capita)]
  }
  repeat {
    old_n <- nrow(d)
    if (old_n == 0L) break
    min_years <- if (spec == "two_coded_each") 2L else 1L
    d[, two_sided := sum(post == 0L) >= min_years & sum(post == 1L) >= min_years, by = city_series]
    d <- d[two_sided == TRUE]
    d[, peers := uniqueN(city_code_2005), by = .(province_code, year)]
    d <- d[peers >= 2L]
    if (uniqueN(d$series) > 1L) {
      d[, series_peers := uniqueN(city_code_2005), by = .(series, year)]
      d <- d[series_peers >= 2L]
    }
    if (spec == "coded_balanced") {
      d[, complete := uniqueN(year) == length(study_years), by = city_series]
      d <- d[complete == TRUE]
    }
    if (nrow(d) == old_n) break
  }
  if (nrow(d)) {
    d[, weight := 1 / .N, by = .(city_code_2005, year)]
    stopifnot(all(d[, sum(weight) == 1, by = .(city_code_2005, year)]$V1))
  }
  d
}

#' Annual and pooled dose effects are conditional on the other pollutant.
make_formula <- function(d, event, adjusted) {
  rhs <- if (event) {
    "i(year, so2_dose, ref = 2005) + i(year, cod_dose, ref = 2005)"
  } else {
    "post:so2_dose + post:cod_dose"
  }
  if (adjusted) {
    rhs <- paste(rhs, "+ i(year, baseline_secondary_share, ref = 2005)",
                 "+ i(year, baseline_log_gdp_per_capita, ref = 2005)")
  }
  fixed <- "city_series + province_code^year"
  if (uniqueN(d$series) > 1L) fixed <- paste(fixed, "+ series^year")
  as.formula(paste("value ~", rhs, "|", fixed))
}
fit_model <- function(f, d, save_within = FALSE) {
  feols(f, data = d, weights = ~weight, vcov = ~province_code,
        ssc = ssc(t.df = "min"), demeaned = save_within, notes = FALSE, warn = FALSE)
}

#' Share of the identifying variation in each dose contributed by each province.
#' Partial out both the fixed effects and the other pollutant, retaining regression weights.
exposure_support <- function(m, d, name) {
  x <- m$X_demeaned
  stopifnot(ncol(x) == 2L)
  rbindlist(lapply(seq_len(ncol(x)), function(j) {
    residual <- lm.wfit(x[, -j, drop = FALSE], x[, j], w = d$weight)$residuals
    by_province <- data.table(province = d$province_code, variation = d$weight * residual^2)
    by_province <- by_province[, .(variation = sum(variation)), by = province]
    by_province[, share := variation / sum(variation)]
    by_province[, `:=`(outcome = name, pollutant = if (grepl("so2", colnames(x)[j])) "SO2" else "COD")]
    by_province[order(-share)]
  }))
}

#' Delete one entire province and refit the pooled model. The jackknife SE reflects
#' sensitivity to unequal cluster size and leverage. Each omitted fit must identify both doses.
jackknife <- function(f, d, main_terms) {
  provinces <- sort(unique(d$province_code))
  estimates <- lapply(provinces, function(province) {
    fit <- tryCatch(fit_model(f, d[province_code != province]), error = function(e) NULL)
    if (is.null(fit)) return(rep(NA_real_, length(main_terms)))
    unname(coef(fit)[main_terms])
  })
  b <- do.call(rbind, estimates)
  g <- nrow(b)
  se <- sqrt((g - 1) / g * colSums(sweep(b, 2, colMeans(b))^2))
  deletes <- data.table(omitted_province = rep(provinces, ncol(b)),
                        term = rep(main_terms, each = g), estimate = as.vector(b))
  list(se = se, deletes = deletes)
}

#' Use a cluster F reference with G-1 denominator degrees of freedom for pre-period tests.
joint_f <- function(m, terms, g) {
  q <- length(terms)
  b <- coef(m)[terms]
  if (anyNA(b) || g <= q) return(c(statistic = NA_real_, p = NA_real_))
  V <- vcov(m)[terms, terms, drop = FALSE]
  if (qr(V)$rank < q) return(c(statistic = NA_real_, p = NA_real_))
  stat <- as.numeric(crossprod(b, solve(V, b)) / q)
  c(statistic = stat, p = pf(stat, q, g - 1L, lower.tail = FALSE))
}

fits <- list()
coef_rows <- list()
test_rows <- list()
samples <- list()
year_stats <- list()
leverage <- list()
deleted <- list()
selections <- c("gdp_coded", "fiscal_coded", "report_available")
primary <- c("gdp", "fiscal_consistent")
dosage_terms <- "so2_dose|cod_dose"
for (name in c(primary, setdiff(outcomes, "gdp"), selections)) {
  long <- make_long(name)
  year_stats[[name]] <- long[, .(rows = .N, cities = uniqueN(city_code_2005),
                                  mean = mean(value), median = median(value),
                                  min = min(value), max = max(value)),
                              by = .(series, year)][, outcome := name]
  specs <- if (name %in% primary) {
    c("main", "two_coded_each", "candidate_balanced", "coded_balanced", "middle_targets",
      "baseline_adjusted", if (have_rules) "rules_only")
  } else "main"
  for (spec in specs) {
    key <- paste(name, spec, sep = "__")
    d <- prepare(if (spec == "rules_only") make_long(name, rules_only = TRUE) else long, spec)
    samples[[key]] <- data.table(outcome = name, sample = spec,
                                 rows = nrow(d), city_years = uniqueN(d, by = c("city_code_2005", "year")),
                                 cities = uniqueN(d$city_code_2005), provinces = uniqueN(d$province_code),
                                 status = "estimated")
    if (nrow(d) == 0L || uniqueN(d$province_code) < 3L || uniqueN(d$post) < 2L) {
      samples[[key]][, status := "insufficient support"]
      next
    }
    for (event in c(FALSE, TRUE)) {
      type <- if (event) "event" else "pooled"
      model_id <- paste(key, type, sep = "__")
      if (event && (!spec %in% c("main", "rules_only") || !ref_year %in% d$year)) next
      f <- make_formula(d, event, spec == "baseline_adjusted")
      main_pooled <- !event && spec == "main" && name %in% primary
      m <- tryCatch(fit_model(f, d, save_within = main_pooled), error = function(e) e)
      if (inherits(m, "error")) {
        samples[[key]][, status := paste(type, conditionMessage(m))]
        next
      }
      fits[[model_id]] <- m
      used <- d[obs(m)]
      stopifnot(nrow(used) == nrow(d))
      g <- uniqueN(used$province_code)
      tab <- as.data.table(coeftable(m), keep.rownames = "term")
      setnames(tab, c("term", "estimate", "se", "statistic", "p"))
      tab <- tab[grepl(dosage_terms, term)]
      expected <- if (event) 2L * (uniqueN(d$year) - 1L) else 2L
      if (nrow(tab) < expected) {
        samples[[key]][, status := paste(status, "with unidentified", type, "coefficient(s)")]
      }
      if (!nrow(tab)) next
      scale <- qt(0.975, g - 1)
      tab[, `:=`(ci_low = estimate - scale * se, ci_high = estimate + scale * se,
                 p = 2 * pt(abs(estimate / se), g - 1, lower.tail = FALSE))]
      tab[, pollutant := fifelse(grepl("so2_dose", term), "SO2", "COD")]
      tab[, event_year := if (event) as.integer(sub("^year::([0-9]+):.*", "\\1", term)) else NA_integer_]
      tab[, `:=`(outcome = name, sample = spec, model = type, n = nobs(m),
                 city_years = uniqueN(used, by = c("city_code_2005", "year")),
                 cities = uniqueN(used$city_code_2005), provinces = g, df = g - 1L,
                 r_squared = as.numeric(r2(m, "r2")), jk_se = NA_real_)]
      if (main_pooled) {
        jk <- jackknife(f, used, tab$term)
        tab[, jk_se := jk$se]
        deleted[[name]] <- jk$deletes[, outcome := name]
        leverage[[name]] <- exposure_support(m, used, name)
      }
      tab[, `:=`(jk_low = estimate - scale * jk_se, jk_high = estimate + scale * jk_se,
                 jk_p = 2 * pt(abs(estimate / jk_se), df, lower.tail = FALSE))]
      coef_rows[[model_id]] <- tab
      if (!event) next
      tests <- lapply(c("SO2", "COD", "both"), function(pollutant) {
        target <- switch(pollutant, SO2 = doses[1], COD = doses[2], both = doses)
        pre_terms <- as.vector(outer(paste0("year::", study_years[study_years < ref_year], ":"),
                                     target, paste0))
        stats <- joint_f(m, pre_terms, g)
        data.table(outcome = name, sample = spec, pollutant = pollutant, restrictions = length(pre_terms),
                   df = g - 1L, statistic = stats[["statistic"]], p = stats[["p"]])
      })
      test_rows[[key]] <- rbindlist(tests)
    }
  }
}
betas <- rbindlist(coef_rows)
tests <- rbindlist(test_rows)
models <- rbindlist(samples)
means <- rbindlist(year_stats)
province_support <- rbindlist(leverage)
delete_one <- rbindlist(deleted)
stopifnot(all(primary %in% betas[model == "pooled" & sample == "main", outcome]),
          all(betas[!is.na(event_year), event_year %in% setdiff(study_years, ref_year)]),
          all(betas[model == "pooled" & sample == "main" & outcome %in% primary,
                    uniqueN(pollutant), by = outcome]$V1 == 2L))
fwrite(betas, file.path(out, "estimates_coefficients.csv"))
fwrite(tests, file.path(out, "estimates_pretrends.csv"))
fwrite(models, file.path(out, "model_support.csv"))
fwrite(means, file.path(out, "model_outcome_by_year.csv"))
fwrite(province_support, file.path(out, "model_province_dose_support.csv"))
fwrite(delete_one, file.path(out, "model_province_omissions.csv"))
saveRDS(list(models = fits, coefficients = betas, tests = tests, support = models,
             annual = means, province_support = province_support, province_omissions = delete_one, years = study_years,
             input_md5 = unname(tools::md5sum(input)),
             session = sessionInfo()), file.path(out, "model_bundle.rds"))
print(betas[model == "pooled" & sample == "main" & outcome %in% primary,
            .(outcome, pollutant, estimate, ci_low, ci_high, p, jk_p, city_years, cities, provinces)])
