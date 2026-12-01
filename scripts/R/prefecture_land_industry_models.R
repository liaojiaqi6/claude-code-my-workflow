# Joint prefectural pollution targets and completed industrial contracts, 2007–2010
# Run from the project root after building the manufacturing cell file.
# Input: city × GB2002 manufacturing division × year. Outputs: fitted PPML
# objects, clustered inference, planned contrasts, support and sample diagnostics.

library(data.table)
library(fixest)

set.seed(42)
setFixest_nthreads(2)
cell_path <- "output/prefecture_land_industry/cells/city_industry_year.csv"
group_path <- "output/industry_ladder_joint/tables/industry_definitions.csv"
out_dir <- "output/prefecture_land_industry/models"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
cells <- fread(cell_path)
codes <- fread(group_path, select = c("cic2", "I1"))
setnames(codes, "cic2", "industry")
group_names <- c(N = "neither", S = "so2_only", C = "cod_only", B = "both")
codes[, group := unname(group_names[I1])]
stopifnot(!anyDuplicated(codes$industry), !anyNA(codes$group),
          setequal(codes[group == "cod_only", industry], c(13, 14, 15, 27)),
          setequal(codes[group == "both", industry], c(22, 26, 28)),
          setequal(codes[group == "so2_only", industry], c(25, 31, 32, 33)),
          !anyDuplicated(cells, by = c("city_code_2005", "industry", "year")),
          setequal(unique(cells$industry), codes$industry),
          setequal(unique(cells$year), 2007:2010),
          all(is.finite(cells$so2_target)), all(is.finite(cells$cod_target)))
cells <- codes[cells, on = "industry"]
cells[, city := city_code_2005]
cells[, `:=`(so2_dose = so2_target / 10, cod_dose = cod_target / 10)]
city_years <- cells[, .(mapped_count = sum(contracts)), by = .(city, province, year)]
balanced <- city_years[mapped_count > 0, .N, by = .(city, province)][N == 4L]
balanced[, province_cities := .N, by = province]
eligible <- balanced[province_cities >= 2L, city]
base <- cells[city %in% eligible]
roster <- unique(base[, .(city, province, so2_target, cod_target)])
stopifnot(!anyDuplicated(roster$city))
trim_bounds <- roster[, .(so2_lo = quantile(so2_target, .1),
                           so2_hi = quantile(so2_target, .9),
                           cod_lo = quantile(cod_target, .1),
                           cod_hi = quantile(cod_target, .9))]
keep_trim <- roster[between(so2_target, trim_bounds$so2_lo, trim_bounds$so2_hi) &
                      between(cod_target, trim_bounds$cod_lo, trim_bounds$cod_hi)]
keep_trim[, province_cities := .N, by = province]
fwrite(trim_bounds, file.path(out_dir, "trim_bounds.csv"))

# Count feasible same-province shifts of both targets by 10 points within the
# two-dimensional convex hull of observed cities (a diagnostic, not a weight).
inside_hull_after_shift <- function(x, y) {
  hull <- chull(x, y)
  if (length(hull) < 3L) return(rep(FALSE, length(x)))
  from <- hull
  to <- c(hull[-1], hull[1])
  vapply(seq_along(x), function(i) {
    cross <- (x[to] - x[from]) * (y[i] + 10 - y[from]) -
      (y[to] - y[from]) * (x[i] + 10 - x[from])
    all(cross >= -1e-8) || all(cross <= 1e-8)
  }, logical(1))
}
roster[, joint_plus10_inside_province := inside_hull_after_shift(so2_target, cod_target),
       by = province]
roster[, `:=`(within_so2 = so2_target - mean(so2_target),
             within_cod = cod_target - mean(cod_target)), by = province]
fwrite(roster, file.path(out_dir, "target_support_cities.csv"))
target_support <- roster[, .(cities = .N, provinces = uniqueN(province),
  min_so2 = min(so2_target), max_so2 = max(so2_target),
  min_cod = min(cod_target), max_cod = max(cod_target),
  correlation = cor(so2_target, cod_target),
  within_province_correlation = cor(within_so2, within_cod),
  joint_plus10_supported_cities = sum(joint_plus10_inside_province))]
fwrite(target_support, file.path(out_dir, "target_support.csv"))

eligible_divisions <- c(13L, 14L, 15L, 17L, 18L, 19L, 20L)
specs <- c("main", "national_fe", "exclude_discount", "split_cod", "paid",
           "paper_uncorrected", "trim_targets", "split_cod_trim", "area_winsor")

make_data <- function(spec, outcome) {
  d <- copy(base)
  if (spec == "exclude_discount") d <- d[!industry %in% eligible_divisions]
  if (spec %in% c("trim_targets", "split_cod_trim")) {
    d <- d[city %in% keep_trim[province_cities >= 2, city]]
  }
  if (spec %in% c("split_cod", "split_cod_trim")) {
    d[group == "cod_only" & industry %in% c(13, 14, 15), group := "cod_listed"]
    d[group == "cod_only", group := "cod_other"]
  }
  column <- switch(spec, paid = paste0("paid_", outcome),
                   paper_uncorrected = paste0("paper_unfixed_", outcome),
                   area_winsor = "area_winsor", outcome)
  d[, y := get(column)]
  stopifnot(all(is.na(d$y) | (is.finite(d$y) & d$y >= 0)))
  d
}

term_name <- function(group, year, target) paste(target, group, year, sep = "_")
make_terms <- function(d) {
  groups <- setdiff(sort(unique(d$group)), "neither")
  terms <- CJ(group = groups, year = 2008:2010, target = c("SO2", "COD"))
  terms[, term := term_name(group, year, target)]
  for (i in seq_len(nrow(terms))) {
    t <- terms[i]
    dose <- if (t$target == "SO2") d$so2_dose else d$cod_dose
    set(d, j = t$term, value = dose * (d$year == t$year & d$group == t$group))
  }
  terms
}

# Return a t interval for a user-defined linear combination on the log scale.
linear_summary <- function(beta, V, weights, df) {
  active <- which(weights != 0)
  estimate <- sum(weights[active] * beta[active])
  variance <- drop(crossprod(weights[active], V[active, active, drop = FALSE] %*% weights[active]))
  stopifnot(is.finite(variance), variance > 0)
  se <- sqrt(variance)
  critical <- qt(0.975, df)
  data.table(estimate = estimate, std_error = se,
             effect_pct = 100 * expm1(estimate),
             ci_low_pct = 100 * expm1(estimate - critical * se),
             ci_high_pct = 100 * expm1(estimate + critical * se),
             p_value = 2 * pt(-abs(estimate / se), df = df))
}

calculate_inference <- function(model, terms, clustering) {
  vform <- as.formula(paste("~", clustering))
  V <- vcov(model, vcov = vform, attr = TRUE)
  df <- attr(V, "df.t")
  beta <- coef(model)
  stopifnot(identical(names(beta), colnames(V)), setequal(names(beta), terms$term))
  identity_weights <- diag(length(beta))
  rownames(identity_weights) <- names(beta)
  simple <- rbindlist(lapply(seq_len(nrow(terms)), function(i) {
    cbind(terms[i], linear_summary(beta, V, identity_weights[terms$term[i], ], df))
  }))

  results <- list()
  add <- function(label, group, year, target, names_terms, w) {
    weights <- drop(w %*% identity_weights[names_terms, , drop = FALSE])
    results[[length(results) + 1L]] <<- cbind(
      data.table(contrast = label, group = group, year = year, target = target),
      linear_summary(beta, V, weights, df))
  }
  tests <- list()
  test <- function(label, group, year, target, selected_terms) {
    covariance <- V[selected_terms, selected_terms, drop = FALSE]
    k <- length(selected_terms)
    stopifnot(qr(covariance)$rank == k)
    statistic <- drop(crossprod(beta[selected_terms], solve(covariance, beta[selected_terms]))) / k
    tests[[length(tests) + 1L]] <<- data.table(
      test = label, group = group, year = year, target = target,
      f_statistic = statistic, df_numerator = k, df_denominator = df,
      p_value = pf(statistic, k, df, lower.tail = FALSE))
  }
  for (g in unique(terms$group)) {
    for (t in c("SO2", "COD")) {
      add("2010_minus_2009", g, 2010L, t, term_name(g, 2009:2010, t), c(-1, 1))
      add("mean_2009_2010_minus_2008", g, NA_integer_, t,
          term_name(g, 2008:2010, t), c(-1, .5, .5))
      test("all_years_one_target", g, NA_integer_, t, term_name(g, 2008:2010, t))
    }
    for (yr in 2008:2010) {
      affected <- term_name(g, yr, c("SO2", "COD"))
      add("both_targets_plus_10pp", g, yr, "SO2_and_COD", affected, c(1, 1))
      test("both_targets_one_year", g, yr, "SO2_and_COD", affected)
    }
    test("both_targets_all_years", g, NA_integer_, "SO2_and_COD", terms[group == g, term])
  }
  if ("cod_listed" %in% terms$group) {
    for (yr in 2008:2010) {
      add("listed_13_15_minus_27", "cod_listed_minus_other", yr, "COD",
          term_name(c("cod_listed", "cod_other"), yr, "COD"), c(1, -1))
    }
    add("listed_minus_27_late_minus_2008", "cod_listed_minus_other", NA_integer_, "COD",
        c(term_name("cod_listed", 2008:2010, "COD"), term_name("cod_other", 2008:2010, "COD")),
        c(-1, .5, .5, 1, -.5, -.5))
  }
  list(coefficients = simple, contrasts = rbindlist(results), joint_tests = rbindlist(tests))
}

fits <- list()
inferences <- list()
samples <- list()
for (spec in specs) {
  outcomes <- if (spec == "area_winsor") "area" else c("contracts", "area")
  for (outcome in outcomes) {
    message("Fitting ", spec, " ", outcome)
    d <- make_data(spec, outcome)
    grid_n <- nrow(d)
    grid_cities <- uniqueN(d$city)
    grid_provinces <- uniqueN(d$province)
    d <- d[!is.na(y)]
    terms <- make_terms(d)
    fe <- if (spec == "national_fe") "industry^year" else "province^industry^year"
    formula <- as.formula(paste("y ~", paste(terms$term, collapse = " + "),
                                "| city^industry + city^year +", fe))
    model <- fepois(formula, data = d, vcov = ~city, glm.iter = 150,
                    fixef.iter = 20000, fixef.tol = 1e-7, notes = FALSE,
                    data.save = TRUE)
    stopifnot(isTRUE(model$convStatus), setequal(names(coef(model)), terms$term))
    used <- d[obs(model)]
    stopifnot(nrow(used) == nobs(model))
    key <- paste(spec, outcome, sep = "_")
    samples[[key]] <- data.table(
      spec = spec, outcome = outcome, grid_n = grid_n, grid_cities = grid_cities,
      grid_provinces = grid_provinces, missing_outcome_cells = grid_n - nrow(d),
      perfect_fit_or_singleton_dropped = nrow(d) - nobs(model), n = nobs(model),
      cities = uniqueN(used$city), provinces = uniqueN(used$province),
      city_industries = uniqueN(used, by = c("city", "industry")),
      city_years = uniqueN(used, by = c("city", "year")),
      industries = uniqueN(used$industry), zero_cells = sum(used$y == 0),
      outcome_sum_grid = sum(d$y), outcome_sum_used = sum(used$y),
      converged = model$convStatus, iterations = model$iterations)
    for (clustering in c("city", "province")) {
      statistics <- calculate_inference(model, terms, clustering)
      for (table in names(statistics)) {
        set(statistics[[table]], j = "spec", value = spec)
        set(statistics[[table]], j = "outcome", value = outcome)
        set(statistics[[table]], j = "cluster", value = clustering)
      }
      inferences[[paste(key, clustering)]] <- statistics
    }
    fits[[key]] <- model
  }
}

model_samples <- rbindlist(samples)
fwrite(model_samples, file.path(out_dir, "model_samples.csv"))
for (table in c("coefficients", "contrasts", "joint_tests")) {
  result <- rbindlist(lapply(inferences, `[[`, table))
  if (table == "coefficients") {
    # Pre-specified matching-pollutant families: 2 outcomes × 2 groups × 3 years.
    result[, p_holm_primary := NA_real_]
    result[spec == "main" & ((target == "SO2" & group == "so2_only") |
                              (target == "COD" & group == "cod_only")),
           p_holm_primary := p.adjust(p_value, "holm"), by = cluster]
  }
  setcolorder(result, c("spec", "outcome", "cluster", "group", "year", "target"))
  fwrite(result, file.path(out_dir, paste0(table, ".csv")))
}
fwrite(codes, file.path(out_dir, "industry_groups.csv"))
saveRDS(fits, file.path(out_dir, "fits.rds"), compress = "gzip")
capture.output(sessionInfo(), file = file.path(out_dir, "session_info.txt"))
message("Saved ", length(fits), " fitted models to ", out_dir)
