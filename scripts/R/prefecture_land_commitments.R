# Land commitments in prefectural annual government work programmes
# Environmental Regulations and Firm Behavior project, Renmin University of China
# Run from the project root. Optional arguments give an input CSV and output folder.
# Defaults: output/prefecture_work_reports/land_pledges/coded_panel.csv and its parent folder.
# Writes estimates_*.csv, model_*.csv and model_bundle.rds for the HTML report.
# The outcome unit is percentage points of the probability a programme contains a pledge.
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(20261129)
setFixest_nthreads(1)

args <- commandArgs(trailingOnly = TRUE)
out <- file.path("output", "prefecture_work_reports", "land_pledges")
input <- if (length(args)) args[[1]] else file.path(out, "coded_panel.csv")
if (length(args) >= 2L) out <- args[[2]]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
years <- c(2003:2005, 2007:2010)
base_year <- 2005L
doses <- c("so2_dose", "cod_dose")
primary <- c("revenue", "industrial", "industrial_minus_revenue")
strict <- c("revenue", "industrial")
broad <- paste0(strict, "_broad")
plus <- paste0(strict, "_plus")
input_md5 <- unname(tools::md5sum(input))
panel <- fread(input, encoding = "UTF-8", na.strings = c("", "NA"))
keys <- c("city_code_2005", "province_code", "year")
stopifnot(all(c(keys, doses, "eligible", strict, broad) %in% names(panel)))
panel <- panel[year %in% years]
has_plus <- all(plus %in% names(panel))
has_cash <- "revenue_cash" %in% names(panel)
has_horizon <- "mixed_horizon" %in% names(panel)
rules <- paste0(strict,"_rule")
has_rules <- all(rules %in% names(panel))
as_binary <- function(x) {
  y <- suppressWarnings(as.integer(as.character(x)))
  if (is.logical(x)) y <- as.integer(x)
  stopifnot(all(is.na(x) | (!is.na(y) & as.character(x) %in% c("0","1","FALSE","TRUE"))))
  y
}
binary <- c("eligible", strict, broad, if (has_plus) plus, if (has_cash) "revenue_cash",
            if (has_rules) rules, if (has_horizon) "mixed_horizon")
panel[, (binary) := lapply(.SD, as_binary), .SDcols = binary]
panel[, (keys) := lapply(.SD, as.integer), .SDcols = keys]
stopifnot(!anyNA(panel[, c(keys, doses, "eligible"), with = FALSE]),
          !anyDuplicated(panel, by = c("city_code_2005", "year")),
          all(panel[, identical(sort(year), years), by = city_code_2005]$V1),
          all(panel[eligible == 1, !is.na(revenue) & !is.na(industrial) &
                                    !is.na(revenue_broad) & !is.na(industrial_broad)]),
          all(panel[eligible == 0, is.na(revenue) & is.na(industrial) &
                                    is.na(revenue_broad) & is.na(industrial_broad)]),
          all(panel[eligible == 1, revenue <= revenue_broad & industrial <= industrial_broad]))
if (has_plus) {
  stopifnot(all(panel[eligible == 1, revenue == revenue_plus & industrial == industrial_plus]),
            all(panel[eligible == 0, is.na(revenue_plus) | revenue_plus == 1]),
            all(panel[eligible == 0, is.na(industrial_plus) | industrial_plus == 1]))
}
if (has_cash) {
  stopifnot(all(panel[eligible == 0, is.na(revenue_cash)]),
            all(panel[eligible == 1, !is.na(revenue_cash) & revenue_cash <= revenue]))
}
if (has_horizon) stopifnot(all(panel[eligible == 1L, !is.na(mixed_horizon)]))

# Use the same signed exposure scale and fixed trimming thresholds as the growth study.
preflight <- file.path("output", "prefecture_so2_cod", "preflight")
roster <- fread(file.path(preflight, "tables", "city_samples.csv"))
assigned <- roster[complete_targets == TRUE, .(city_code_2005, province, so2_dose, cod_dose)]
verify <- merge(unique(panel[, c("city_code_2005", "province_code", doses), with = FALSE]),
                assigned, by = "city_code_2005", all = TRUE, suffixes = c("", "_roster"))
stopifnot(!anyNA(verify), nrow(verify) == nrow(assigned), all(verify$province == verify$province_code),
          isTRUE(all.equal(verify$so2_dose, verify$so2_dose_roster)),
          isTRUE(all.equal(verify$cod_dose, verify$cod_dose_roster)))
bounds <- assigned[, lapply(.SD, quantile, probs = c(.1, .9)), .SDcols = doses]
panel[, central := between(so2_dose, bounds$so2_dose[1], bounds$so2_dose[2]) &
                   between(cod_dose, bounds$cod_dose[1], bounds$cod_dose[2])]
baseline <- as.data.table(readRDS(file.path(preflight, "analysis_panel.rds")))
baseline <- unique(baseline[, .(city_code_2005, baseline_secondary_share, baseline_log_gdp_per_capita)])
geog <- fread(file.path(preflight, "tables", "city_geography_audit.csv"))
geog <- unique(geog[, .(city_code_2005, prior_geography = !retrospective_preformation_series)])
stopifnot(!anyDuplicated(baseline$city_code_2005), !anyDuplicated(geog$city_code_2005))
panel <- merge(panel, baseline, by = "city_code_2005", all.x = TRUE)
panel <- merge(panel, geog, by = "city_code_2005", all.x = TRUE)
stopifnot(!anyNA(panel$prior_geography))
panel[, post := as.integer(year > base_year)]

#' Apply city pre/post support and province-year comparison requirements to convergence.
get_sample <- function(name, spec) {
  d <- copy(panel)
  suffix <- switch(spec, broad = "_broad", positive_supplement = "_plus", rules_only = "_rule", "")
  revenue_col <- paste0("revenue", suffix)
  industrial_col <- paste0("industrial", suffix)
  d[, rev := get(revenue_col)]
  d[, ind := get(industrial_col)]
  d[, value := 100 * switch(name, revenue = rev, industrial = ind, revenue_cash = revenue_cash,
                            industrial_minus_revenue = ind - rev, eligibility = eligible)]
  d <- d[is.finite(value)]
  if (spec == "rules_only") d <- d[eligible == 1L]
  if (spec == "clear_horizon") d <- d[mixed_horizon == 0L]
  if (spec == "middle_targets") d <- d[central == TRUE]
  if (spec == "existing_geography") d <- d[prior_geography == TRUE]
  if (spec == "baseline_adjusted") {
    d <- d[is.finite(baseline_secondary_share) & is.finite(baseline_log_gdp_per_capita)]
  }
  min_pre <- switch(spec, two_each = 2L, balanced = 3L, 1L)
  min_post <- switch(spec, two_each = 2L, balanced = 4L, 1L)
  repeat {
    n <- nrow(d)
    if (n == 0L) break
    d[, supported := sum(post == 0L) >= min_pre & sum(post == 1L) >= min_post, by = city_code_2005]
    d <- d[supported == TRUE]
    d[, peers := .N, by = .(province_code, year)]
    d <- d[peers >= 2L]
    if (nrow(d) == n) break
  }
  d
}

#' Count positive programme-years, different cities and provinces with positive evidence,
#' and cities that change their announced commitment. The paired contrast is signed.
describe_sample <- function(d) {
  positive <- d[value > 0]
  data.table(city_years = nrow(d), cities = uniqueN(d$city_code_2005), provinces = uniqueN(d$province_code),
             positives = nrow(positive), positive_cities = uniqueN(positive$city_code_2005),
             positive_provinces = uniqueN(positive$province_code),
             negative_values = sum(d$value < 0), switchers = sum(d[, uniqueN(value) > 1, by = city_code_2005]$V1),
             pre_rate = mean(d[post == 0, value]), post_rate = mean(d[post == 1, value]))
}

formula_for <- function(event = FALSE, adjusted = FALSE) {
  by_year <- function(fields) sprintf("i(year, %s, ref = %d)", fields, base_year)
  terms <- if (event) by_year(doses) else paste0("post:", doses)
  if (adjusted) terms <- c(terms, by_year(c("baseline_secondary_share", "baseline_log_gdp_per_capita")))
  rhs <- paste(terms, collapse = " + ")
  as.formula(paste("value ~", rhs, "| city_code_2005 + province_code^year"))
}
fit <- function(f, d, within = FALSE) {
  feols(f, d, vcov = ~province_code, ssc = ssc(t.df = "min"), notes = FALSE, demeaned = within)
}

#' Refit after each province omission. A remaining constant dependent variable has
#' both slopes exactly zero whenever the design is identified (check rank separately).
delete_provinces <- function(f, d, expected) {
  rbindlist(lapply(sort(unique(d$province_code)), function(id) {
    sub <- d[province_code != id]
    if (uniqueN(sub$value) < 2L) {
      sub <- copy(sub)
      sub[, value := post * so2_dose]
      check <- tryCatch(fit(f, sub), error = function(e) NULL)
      b <- if (all(expected %in% names(coef(check)))) setNames(c(0, 0), expected) else NULL
    } else {
      b <- tryCatch(coef(fit(f, sub)), error = function(e) NULL)
    }
    data.table(omitted_province = id, term = expected,
               estimate = if (is.null(b)) NA_real_ else unname(b[expected]))
  }))
}

#' Residualize each pollution dose on the other after fixed effects, then tabulate
#' its identifying sum of squares by province on the actual pooled regression sample.
decompose_estimate <- function(m,d) {
  x <- m$X_demeaned
  stopifnot(ncol(x) == 2L)
  rbindlist(lapply(1:2, function(j) {
    u <- lm.fit(x[, -j, drop = FALSE], x[, j])$residuals
    ss <- sum(u^2)
    rows <- data.table(city_code_2005 = d$city_code_2005, province = d$province_code, year = d$year,
                       ss = u^2, share = u^2/ss, contribution = u * d$value / ss,
                       pollutant = if (grepl("so2", colnames(x)[j])) "SO2" else "COD")
    stopifnot(abs(sum(rows$contribution) - coef(m)[colnames(x)[j]]) < 1e-7)
    rows
  }))
}

#' Joint F tests use the province-clustered coefficient covariance. A missing
#' restriction or singular covariance yields an unavailable test.
test_leads <- function(m,g) {
  rbindlist(lapply(c("SO2", "COD", "both"), function(k) {
    target <- switch(k, SO2 = doses[1], COD = doses[2], both = doses)
    terms <- as.vector(outer(paste0("year::", years[years < base_year], ":"), target, paste0))
    b <- coef(m)[terms]
    q <- length(b)
    F_stat <- NA_real_
    if (!anyNA(b) && g > q) {
      V <- vcov(m)[terms, terms, drop = FALSE]
      if (all(is.finite(V)) && qr(V)$rank == q) F_stat <- as.numeric(crossprod(b,solve(V,b)) / q)
    }
    data.table(pollutant = k, restrictions = q, df = g - 1, statistic = F_stat,
               p = pf(F_stat, q, g - 1L, lower.tail = FALSE))
  }))
}

specs <- c("main", "broad", "two_each", "balanced", "middle_targets", "existing_geography",
           "baseline_adjusted", if (has_rules) "rules_only", if (has_plus) "positive_supplement",
           if (has_horizon) "clear_horizon")
models <- coefficients <- lead_tests <- supports <- leverage <- omissions <- yearly <- list()
city_scores <- list()
influential_cities <- list()
for (name in c(primary, if (has_cash) "revenue_cash", "eligibility")) {
  for (spec in if (name %in% primary) specs else "main") {
    id <- paste(name, spec, sep = "__")
    d <- get_sample(name, spec)
    info <- describe_sample(d)
    info[, `:=`(outcome = name, sample = spec, status = "estimated")]
    supports[[id]] <- info
    if (spec %in% c("main", "broad")) {
      yearly[[id]] <- d[, .(city_years = .N, positives = sum(value > 0), negatives = sum(value < 0),
                            mean_pp = mean(value), both_motives = sum(rev == 1 & ind == 1, na.rm = TRUE)),
                        by = year][, `:=`(outcome = name, sample = spec)]
    }
    if (info$provinces < 3 || uniqueN(d$value) < 2L || info$switchers == 0L) {
      info[, status := "insufficient variation"]
      next
    }
    for (event in if (spec %in% c("main","broad")) c(FALSE,TRUE) else FALSE) {
      type <- if (event) "event" else "pooled"
      model_id <- paste(id,type,sep="__")
      f <- formula_for(event, spec == "baseline_adjusted")
      influence <- !event && spec == "main" && name != "eligibility"
      m <- tryCatch(fit(f,d,influence), error = function(e) e)
      if (inherits(m,"error")) {
        info[, status := paste(status, type, conditionMessage(m))]
        next
      }
      stopifnot(nobs(m) == nrow(d), identical(obs(m), seq_len(nrow(d))))
      models[[model_id]] <- m
      tab <- as.data.table(coeftable(m), keep.rownames = "term")
      setnames(tab, c("term", "estimate", "se", "statistic", "p"))
      tab <- tab[grepl("so2_dose|cod_dose",term)]
      expected <- if (event) 2L * (uniqueN(d$year) - 1L) else 2L
      if (nrow(tab) != expected) info[, status := paste(status, "with unidentified", type, "coefficient(s)")]
      if (!nrow(tab)) next
      g <- info$provinces
      crit <- qt(.975,g - 1L)
      tab[, `:=`(model = type, outcome = name, sample = spec, pollutant = fifelse(grepl("so2",term),"SO2","COD"),
                 event_year = NA_integer_, p = 2 * pt(abs(estimate/se),g-1L,lower.tail = FALSE),
                 ci_low = estimate - crit*se, ci_high = estimate + crit*se,
                 df = g-1L, jk_se = NA_real_, city_years = info$city_years,
                 cities = info$cities, provinces = g, r_squared = as.numeric(r2(m,"r2")))]
      if (event) {
        tab[, event_year := as.integer(sub("^year::([0-9]+):.*","\\1",term))]
        lead_tests[[id]] <- test_leads(m,g)[, `:=`(outcome = name,sample = spec)]
      }
      if (influence && nrow(tab) == 2L) {
        deletions <- delete_provinces(f,d,tab$term)
        jack <- deletions[, .(jk_se = sqrt((.N-1)/.N * sum((estimate-mean(estimate))^2))),by=term]
        tab[jack,on="term",jk_se := i.jk_se]
        omissions[[id]] <- deletions[,outcome := name]
        scores <- decompose_estimate(m,d)[,outcome := name]
        leverage[[id]] <- scores[, .(ss = sum(ss), share = sum(share)), by = .(outcome,pollutant,province)]
        city_scores[[id]] <- scores[, .(city_code_2005,province,year,outcome,pollutant,share,contribution)]
        # Post-estimation influence diagnostic: omit entire cities containing the three
        # largest absolute city-year contributions. Selection is explicit and data-driven.
        if (name == "industrial") {
          for (k in c("SO2","COD")) {
            ranked <- scores[pollutant == k][order(-abs(contribution),city_code_2005,year)]
            leaders <- unique(ranked[contribution != 0,city_code_2005])[1:3]
            if (anyNA(leaders)) next
            rest <- d[!city_code_2005 %in% leaders]
            # Reapply common support after dropping the cities.
            repeat {
              old_n <- nrow(rest)
              rest[, peers := .N, by = .(province_code,year)]
              rest <- rest[peers >= 2L]
              rest[, supported := uniqueN(post) == 2L, by = city_code_2005]
              rest <- rest[supported == TRUE]
              if (nrow(rest) == old_n) break
            }
            term <- if (k == "SO2") "post:so2_dose" else "post:cod_dose"
            if (uniqueN(rest$province_code) < 3L || uniqueN(rest$value) < 2L) next
            omit_fit <- tryCatch(fit(f,rest), error = function(e) NULL)
            if (is.null(omit_fit) || !term %in% names(coef(omit_fit))) next
            coef_table <- coeftable(omit_fit)
            critical <- qt(.975,uniqueN(rest$province_code)-1L)
            e <- coef_table[term,1]
            err <- coef_table[term,2]
            influential_cities[[k]] <- data.table(outcome=name, pollutant=k,
              excluded_city_codes=paste(leaders,collapse="|"), city_years=nrow(rest),
              cities=uniqueN(rest$city_code_2005), provinces=uniqueN(rest$province_code),
              estimate=e,se=err,ci_low=e-critical*err,ci_high=e+critical*err)
          }
        }
      }
      tab[, `:=`(jk_low = estimate - crit*jk_se, jk_high = estimate + crit*jk_se,
                 jk_p = 2 * pt(abs(estimate/jk_se), g-1L,lower.tail = FALSE))]
      coefficients[[model_id]] <- tab
    }
  }
}
outputs <- list(estimates_coefficients = rbindlist(coefficients), estimates_pretrends = rbindlist(lead_tests),
                model_support = rbindlist(supports), model_years = rbindlist(yearly),
                model_province_dose_support = rbindlist(leverage), model_province_omissions = rbindlist(omissions),
                model_city_year_contributions = rbindlist(city_scores),
                model_influential_city_omissions = rbindlist(influential_cities))
tab <- outputs$estimates_coefficients[model=="pooled" & sample=="main" & outcome %in% primary]
if (all(primary %in% tab$outcome)) {
  wide <- dcast(tab,pollutant ~ outcome,value.var="estimate")
  stopifnot(all(abs(wide$industrial - wide$revenue - wide$industrial_minus_revenue) < 1e-8))
}
stopifnot(identical(input_md5,unname(tools::md5sum(input))))
for (key in names(outputs)) fwrite(outputs[[key]],file.path(out,paste0(key,".csv")))
saveRDS(list(models = models, tables = outputs, years = years, trim_bounds = bounds,
             input_md5 = input_md5, session = sessionInfo()),file.path(out,"model_bundle.rds"))
print(tab[,.(outcome,pollutant,estimate,ci_low,ci_high,p,jk_p,city_years,cities,provinces)])
