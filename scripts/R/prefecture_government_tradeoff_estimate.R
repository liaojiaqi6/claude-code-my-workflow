# ============================================================
# Prefecture government environmental/economic tradeoff estimates
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Estimate how jointly assigned 11th FYP SO2/COD target doses changed
#          environmental effort and the industrial tax base, and test whether
#          responses varied with predetermined economic pressure.
# Inputs: Data/city_socioecon_2001_2010.dta
#         output/prefecture_so2_cod/preflight/analysis_panel.rds
#         output/prefecture_so2_cod/preflight/tables/*.csv
# Outputs: output/prefecture_so2_cod/tradeoff_current_v2/{models,tables,figures}
# ============================================================

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
  library(haven)
  library(modelsummary)
  library(openssl)
})

set.seed(42)
options(stringsAsFactors = FALSE)

preflight_dir <- file.path("output", "prefecture_so2_cod", "preflight")
existing_estimate_dir <- file.path("output", "prefecture_so2_cod", "estimates")
output_dir <- file.path("output", "prefecture_so2_cod", "tradeoff_current_v2")
model_dir <- file.path(output_dir, "models")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
invisible(lapply(c(output_dir, model_dir, table_dir, figure_dir), dir.create,
  recursive = TRUE, showWarnings = FALSE
))

panel_path <- file.path(preflight_dir, "analysis_panel.rds")
decision_path <- file.path(preflight_dir, "tables", "preflight_decision.csv")
leverage_path <- file.path(preflight_dir, "tables", "city_target_leverage.csv")
raw_path <- file.path("Data", "city_socioecon_2001_2010.dta")
existing_static_path <- file.path(
  existing_estimate_dir, "tables", "static_coefficients.csv"
)
stopifnot(all(file.exists(c(
  panel_path, decision_path, leverage_path, raw_path, existing_static_path
))))

decision <- fread(decision_path)
stopifnot(
  nrow(decision) == 1L,
  decision$decision == "CONDITIONAL",
  decision$support_gate == "PASS",
  decision$provisional_estimation_authorized == TRUE
)

tables <- list()
models <- list()

export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(table_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) +
    theme(
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      plot.title = element_text(face = "bold", color = "#2c3e50"),
      strip.text = element_text(face = "bold")
    )
}

z_score <- function(x) {
  scale_value <- sd(x, na.rm = TRUE)
  if (!is.finite(scale_value) || scale_value == 0) return(rep(NA_real_, length(x)))
  (x - mean(x, na.rm = TRUE)) / scale_value
}

# 1. Load the validated design and add response variables ----
panel <- as.data.table(readRDS(panel_path))
leverage <- fread(leverage_path)
stopifnot(
  nrow(panel) == 2870L,
  !anyDuplicated(panel[, .(city_code_raw, year)]),
  identical(sort(unique(panel$year)), 2001:2010)
)

source_variables <- c(
  environmental_investment =
    "\u73af\u5883\u6c61\u67d3\u6cbb\u7406\u6295\u8d44\u989d_\u5168\u5e02_\u4e07\u5143",
  wastewater_treatment_rate =
    "\u6c61\u6c34\u5904\u7406\u5382\u96c6\u4e2d\u5904\u7406\u7387_\u5168\u5e02_\u767e\u5206\u6bd4",
  industrial_vat =
    "\u89c4\u6a21\u4ee5\u4e0a\u5de5\u4e1a\u4f01\u4e1a\u672c\u5e74\u5e94\u4ea4\u589e\u503c\u7a0e_\u5168\u5e02_\u4e07\u5143",
  industrial_profits_taxes =
    "\u5229\u7a0e\u603b\u989d_\u5168\u5e02_\u4e07\u5143"
)

raw <- as.data.table(read_dta(raw_path))
schema_audit <- data.table(
  analysis_name = names(source_variables),
  source_name = unname(source_variables),
  present = unname(source_variables) %in% names(raw)
)
export_table("schema_audit", schema_audit)
stopifnot(all(schema_audit$present), all(c("city_code", "year") %in% names(raw)))

response <- raw[, c("city_code", "year", unname(source_variables)), with = FALSE]
setnames(response, unname(source_variables), names(source_variables))
response[, `:=`(
  city_code_raw = as.integer(city_code),
  year = as.integer(year)
)]
response[, city_code := NULL]
stopifnot(!anyDuplicated(response[, .(city_code_raw, year)]))

panel <- merge(
  panel, response,
  by = c("city_code_raw", "year"), all.x = TRUE, sort = FALSE
)
setorder(panel, city_code_2005, year)
stopifnot(nrow(panel) == 2870L, !anyDuplicated(panel[, .(city_code_2005, year)]))

baseline_values <- panel[year == 2005L, .(
  city_code_2005,
  baseline_gdp_current = gdp_current
)]
stopifnot(!anyDuplicated(baseline_values$city_code_2005))

# Construct tax-base pressure strictly from 2001-2004 values. This predates the
# policy year and avoids using the 2005 level of the same outcome as moderator.
pre_assignment_vat <- panel[
  year <= 2004L & is.finite(industrial_vat) &
    is.finite(gdp_current) & gdp_current > 0,
  .(
    pre_assignment_vat_gdp_mean = mean(
      100 * industrial_vat / gdp_current,
      na.rm = TRUE
    ),
    pre_assignment_vat_years = .N
  ),
  by = city_code_2005
]
vat_bounds <- quantile(
  pre_assignment_vat$pre_assignment_vat_gdp_mean,
  c(0.01, 0.99), na.rm = TRUE, names = FALSE
)
pre_assignment_vat[, pre_assignment_vat_gdp_winsor := pmin(
  pmax(pre_assignment_vat_gdp_mean, vat_bounds[1]), vat_bounds[2]
)]
pre_assignment_vat[, z_pre_assignment_vat_gdp :=
  z_score(pre_assignment_vat_gdp_winsor)]

secondary_pressure <- unique(panel[, .(
  city_code_2005, baseline_secondary_share
)])
stopifnot(!anyDuplicated(secondary_pressure$city_code_2005))
secondary_pressure[, z_baseline_secondary_share :=
  z_score(baseline_secondary_share)]

panel <- merge(panel, baseline_values[, .(
  city_code_2005, baseline_gdp_current
)], by = "city_code_2005", all.x = TRUE, sort = FALSE)
panel <- merge(panel, pre_assignment_vat[, .(
  city_code_2005, pre_assignment_vat_gdp_mean,
  pre_assignment_vat_gdp_winsor, pre_assignment_vat_years,
  z_pre_assignment_vat_gdp
)], by = "city_code_2005", all.x = TRUE, sort = FALSE)
panel <- merge(panel, secondary_pressure[, .(
  city_code_2005, z_baseline_secondary_share
)], by = "city_code_2005", all.x = TRUE, sort = FALSE)
setorder(panel, city_code_2005, year)

stopifnot(panel[is.finite(baseline_gdp_current), all(baseline_gdp_current > 0)])
panel[, environmental_investment_baseline_gdp_pct :=
  100 * environmental_investment / baseline_gdp_current]
panel[, industrial_vat_baseline_gdp_pct :=
  100 * industrial_vat / baseline_gdp_current]
panel[, industrial_profits_taxes_baseline_gdp_pct :=
  100 * industrial_profits_taxes / baseline_gdp_current]
panel[, asinh_environmental_investment :=
  asinh(environmental_investment_baseline_gdp_pct)]
panel[, asinh_industrial_vat := asinh(industrial_vat_baseline_gdp_pct)]
panel[, asinh_industrial_profits_taxes :=
  asinh(industrial_profits_taxes_baseline_gdp_pct)]
panel[, wastewater_positive := fifelse(
  is.finite(wastewater_treatment_rate),
  as.integer(wastewater_treatment_rate > 0),
  NA_integer_
)]

outcome_dictionary <- data.table(
  outcome = c(
    "asinh_environmental_investment",
    "wastewater_treatment_rate",
    "asinh_industrial_vat",
    "asinh_industrial_profits_taxes"
  ),
  source_level = c(
    "environmental_investment",
    "wastewater_treatment_rate",
    "industrial_vat",
    "industrial_profits_taxes"
  ),
  label = c(
    "Environmental-control investment",
    "Centralized wastewater-treatment rate",
    "Industrial VAT payable",
    "Industrial profits and taxes"
  ),
  family = c(
    "Environmental effort", "Environmental effort",
    "Economic/tax base", "Economic/tax base"
  ),
  unit = c(
    "asinh(percent of 2005 GDP)", "percentage points",
    "asinh(percent of 2005 GDP)", "asinh(percent of 2005 GDP)"
  ),
  first_year = c(2002L, 2002L, 2001L, 2001L),
  last_year = c(2007L, 2010L, 2010L, 2010L),
  status = c(
    "early implementation only",
    "provisional pending 2003/2006 zero audit",
    "industrial tax-base proxy; not retained fiscal revenue",
    "industrial tax/profit-base proxy; not retained fiscal revenue"
  )
)
export_table("outcome_dictionary", outcome_dictionary)

# 2. Coverage and transformation diagnostics ----
coverage_rows <- lapply(seq_len(nrow(outcome_dictionary)), function(i) {
  outcome <- outcome_dictionary$outcome[i]
  level <- outcome_dictionary$source_level[i]
  panel[
    year >= outcome_dictionary$first_year[i] &
      year <= outcome_dictionary$last_year[i],
    .(
      rows = .N,
      cities = uniqueN(city_code_2005),
      observed_level = sum(is.finite(get(level))),
      observed_outcome = sum(is.finite(get(outcome))),
      zeros = sum(get(level) == 0, na.rm = TRUE),
      negatives = sum(get(level) < 0, na.rm = TRUE),
      mean_level = mean(get(level), na.rm = TRUE),
      median_level = median(get(level), na.rm = TRUE),
      p95_level = quantile(get(level), 0.95, na.rm = TRUE, names = FALSE)
    ),
    by = year
  ][, `:=`(outcome = outcome, source_level = level)]
})
coverage_by_year <- rbindlist(coverage_rows, fill = TRUE)
setcolorder(coverage_by_year, c("outcome", "source_level", "year"))
export_table("coverage_by_year", coverage_by_year)

baseline_pressure_summary <- rbindlist(list(
  pre_assignment_vat[, .(
    pressure = "pre_assignment_vat_gdp_winsor",
    cities = sum(is.finite(pre_assignment_vat_gdp_winsor)),
    mean = mean(pre_assignment_vat_gdp_winsor, na.rm = TRUE),
    sd = sd(pre_assignment_vat_gdp_winsor, na.rm = TRUE),
    p5 = quantile(pre_assignment_vat_gdp_winsor, 0.05, na.rm = TRUE),
    median = median(pre_assignment_vat_gdp_winsor, na.rm = TRUE),
    p95 = quantile(pre_assignment_vat_gdp_winsor, 0.95, na.rm = TRUE)
  )],
  secondary_pressure[, .(
    pressure = "baseline_secondary_share",
    cities = sum(is.finite(baseline_secondary_share)),
    mean = mean(baseline_secondary_share, na.rm = TRUE),
    sd = sd(baseline_secondary_share, na.rm = TRUE),
    p5 = quantile(baseline_secondary_share, 0.05, na.rm = TRUE),
    median = median(baseline_secondary_share, na.rm = TRUE),
    p95 = quantile(baseline_secondary_share, 0.95, na.rm = TRUE)
  )]
), fill = TRUE)
export_table("baseline_pressure_summary", baseline_pressure_summary)

export_table("measurement_warnings", data.table(
  issue = c(
    "environmental investment window",
    "wastewater zero pattern",
    "tax variable interpretation",
    "monetary transformation",
    "causal interpretation"
  ),
  status = c("OPEN", "OPEN", "DEFINED", "DEFINED", "CONDITIONAL"),
  action = c(
    "Interpret 2006-2007 as early implementation, not the full plan.",
    "Audit concentrated zeros in 2003 and 2006 before substantive interpretation.",
    "Treat VAT and profits-and-taxes as industrial tax-base proxies, not local retained revenue.",
    "Scale annual nominal amounts by fixed 2005 GDP; province-year FE absorb common provincial inflation.",
    "Existing outcome leads fail in parts of the design; all new estimates are provisional until lead diagnostics pass."
  )
))

# 3. Estimation samples ----
panel[, core_covariates :=
  complete_targets & baseline_complete &
  is.finite(so2_dose) & is.finite(cod_dose)]

sample_data <- list()
sample_data_unbalanced <- list()
sample_rows <- list()
support_diagnostics <- list()
target_city_universe <- unique(panel[core_covariates == TRUE, .(
  city_code_2005, province, boundary_flag, so2_dose, cod_dose
)])
target_city_universe[, so2_decile := pmin(
  10L, pmax(1L, ceiling(10 * frank(so2_dose, ties.method = "average") / .N))
)]
target_city_universe[, cod_decile := pmin(
  10L, pmax(1L, ceiling(10 * frank(cod_dose, ties.method = "average") / .N))
)]
for (i in seq_len(nrow(outcome_dictionary))) {
  outcome <- outcome_dictionary$outcome[i]
  d_unbalanced <- panel[
    core_covariates == TRUE &
      year >= outcome_dictionary$first_year[i] &
      year <= outcome_dictionary$last_year[i] &
      is.finite(get(outcome))
  ]
  support <- d_unbalanced[, .(
    n_pre = sum(year <= 2005L),
    n_post = sum(year >= 2006L)
  ), by = city_code_2005]
  support_full <- merge(
    target_city_universe, support,
    by = "city_code_2005", all.x = TRUE, sort = FALSE
  )
  support_full[is.na(n_pre), `:=`(n_pre = 0L, n_post = 0L)]
  support_full[, `:=`(
    outcome = outcome,
    balanced_support = n_pre >= 2L & n_post >= 2L
  )]
  support_diagnostics[[outcome]] <- support_full
  eligible_cities <- support[n_pre >= 2L & n_post >= 2L, city_code_2005]
  d <- d_unbalanced[city_code_2005 %in% eligible_cities]
  stopifnot(
    !anyDuplicated(d[, .(city_code_2005, year)]),
    d[, all(sum(year <= 2005L) >= 2L & sum(year >= 2006L) >= 2L),
      by = city_code_2005
    ][, V1]
  )
  sample_data[[outcome]] <- d
  sample_data_unbalanced[[outcome]] <- d_unbalanced
  sample_rows[[outcome]] <- data.table(
    outcome,
    observations = nrow(d),
    cities = uniqueN(d$city_code_2005),
    provinces = uniqueN(d$province),
    pre_observations = d[year <= 2005L, .N],
    post_observations = d[year >= 2006L, .N],
    unbalanced_observations = nrow(d_unbalanced),
    unbalanced_cities = uniqueN(d_unbalanced$city_code_2005),
    cities_with_two_pre_two_post = length(eligible_cities),
    first_year = min(d$year),
    last_year = max(d$year)
  )
}
sample_summary <- rbindlist(sample_rows)
export_table("estimation_samples", sample_summary)
export_table("city_outcome_support", rbindlist(support_diagnostics, fill = TRUE))

# 4. Common model helpers ----
fixed_effects <- "city_code_2005 + province^year"
control_terms <- paste(
  "i(year, baseline_log_gdp_per_capita, ref = 2005)",
  "+ i(year, baseline_secondary_share, ref = 2005)"
)
static_rhs <- paste(
  "so2_dose:post_11fyp + cod_dose:post_11fyp +", control_terms
)

fit_model <- function(data, outcome, rhs) {
  formula <- as.formula(paste0(outcome, " ~ ", rhs, " | ", fixed_effects))
  feols(
    formula, data = data, cluster = ~city_code_2005,
    warn = TRUE, notes = FALSE
  )
}

tidy_coeftable <- function(model, vcov_formula) {
  result <- as.data.table(coeftable(model, vcov = vcov_formula),
    keep.rownames = "term"
  )
  setnames(result,
    old = c("Estimate", "Std. Error", "t value", "Pr(>|t|)"),
    new = c("estimate", "std_error", "statistic", "p_value")
  )
  result
}

extract_static <- function(model, vcov_formula, inference, cluster_count, metadata) {
  result <- tidy_coeftable(model, vcov_formula)
  result <- result[grepl("(so2_dose|cod_dose).*post_11fyp|post_11fyp.*(so2_dose|cod_dose)", term)]
  result <- result[!grepl("z_baseline", term)]
  result[, `:=`(
    target = fifelse(grepl("so2", term), "SO2", "COD"),
    conf_low = estimate - qt(0.975, cluster_count - 1L) * std_error,
    conf_high = estimate + qt(0.975, cluster_count - 1L) * std_error,
    inference = inference,
    clusters = cluster_count,
    ci_method = "cluster_t_G_minus_1"
  )]
  for (name in names(metadata)) result[, (name) := metadata[[name]]]
  result[]
}

joint_wald <- function(model, terms, vcov_formula, cluster_count, target) {
  keep <- intersect(terms, names(coef(model)))
  if (length(keep) == 0L) {
    return(data.table(
      target, restrictions = 0L, statistic = NA_real_,
      numerator_df = NA_integer_, denominator_df = cluster_count - 1L,
      p_value = NA_real_, test_method = "no_estimable_leads"
    ))
  }
  variance <- vcov(model, vcov = vcov_formula)[keep, keep, drop = FALSE]
  inverse <- tryCatch(solve(variance), error = function(e) MASS::ginv(variance))
  wald_chisq <- as.numeric(t(coef(model)[keep]) %*% inverse %*% coef(model)[keep])
  statistic <- wald_chisq / length(keep)
  data.table(
    target,
    restrictions = length(keep),
    statistic,
    numerator_df = length(keep),
    denominator_df = cluster_count - 1L,
    p_value = pf(statistic, length(keep), cluster_count - 1L, lower.tail = FALSE),
    test_method = "cluster_F_G_minus_1"
  )
}

inference_specs <- list(
  cluster_city = list(vcov = ~city_code_2005, cluster = "city_code_2005"),
  cluster_province = list(vcov = ~province, cluster = "province")
)

top_leverage_city <- leverage[
  sample == "target_matched"
][order(-leverage_share), city_code_2005][1]
stopifnot(length(top_leverage_city) == 1L, is.finite(top_leverage_city))

# 5. Static and event-study estimates ----
static_coefficients <- list()
event_coefficients <- list()
pretrend_tests <- list()

for (outcome in outcome_dictionary$outcome) {
  full_data <- sample_data[[outcome]]
  variants <- list(
    balanced_support_provisional = full_data,
    balanced_boundary_flags_excluded = full_data[boundary_flag == FALSE],
    balanced_top_target_leverage_city_excluded =
      full_data[city_code_2005 != top_leverage_city],
    unbalanced_observed_sensitivity = sample_data_unbalanced[[outcome]]
  )

  for (variant in names(variants)) {
    d <- variants[[variant]]
    static_name <- paste("static", outcome, variant, sep = "__")
    static_model <- fit_model(d, outcome, static_rhs)
    models[[static_name]] <- static_model
    saveRDS(static_model, file.path(model_dir, paste0(static_name, ".rds")))

    metadata <- list(
      model = static_name,
      outcome = outcome,
      sample = variant,
      observations = nobs(static_model),
      cities = uniqueN(d$city_code_2005)
    )
    for (inference in names(inference_specs)) {
      spec <- inference_specs[[inference]]
      cluster_count <- uniqueN(d[[spec$cluster]])
      key <- paste(static_name, inference, sep = "__")
      static_coefficients[[key]] <- extract_static(
        static_model, spec$vcov, inference, cluster_count, metadata
      )
    }

    event_formula <- as.formula(paste0(
      outcome,
      " ~ i(year, so2_dose, ref = 2005) + ",
      "i(year, cod_dose, ref = 2005) + ",
      control_terms,
      " | ", fixed_effects
    ))
    event_name <- paste("event", outcome, variant, sep = "__")
    event_model <- feols(
      event_formula, data = d, cluster = ~city_code_2005,
      warn = TRUE, notes = FALSE
    )
    models[[event_name]] <- event_model
    saveRDS(event_model, file.path(model_dir, paste0(event_name, ".rds")))

    coefficient_names <- names(coef(event_model))
    so2_leads <- coefficient_names[grepl("year::200[1-4]:so2_dose", coefficient_names)]
    cod_leads <- coefficient_names[grepl("year::200[1-4]:cod_dose", coefficient_names)]

    for (inference in names(inference_specs)) {
      spec <- inference_specs[[inference]]
      cluster_count <- uniqueN(d[[spec$cluster]])
      coefficient_table <- tidy_coeftable(event_model, spec$vcov)
      coefficient_table <- coefficient_table[
        grepl("year::[0-9]{4}:(so2_dose|cod_dose)", term)
      ]
      critical_value <- qt(0.975, cluster_count - 1L)
      coefficient_table[, `:=`(
        outcome = outcome,
        sample = variant,
        inference = inference,
        clusters = cluster_count,
        year = as.integer(sub("year::([0-9]{4}):.*", "\\1", term)),
        target = fifelse(grepl("so2_dose", term), "SO2", "COD"),
        conf_low = estimate - critical_value * std_error,
        conf_high = estimate + critical_value * std_error,
        observations = nobs(event_model),
        cities = uniqueN(d$city_code_2005)
      )]
      reference <- data.table(
        term = c("reference_2005_so2", "reference_2005_cod"),
        estimate = 0, std_error = 0, statistic = NA_real_, p_value = NA_real_,
        outcome = outcome, sample = variant, inference = inference,
        clusters = cluster_count, year = 2005L, target = c("SO2", "COD"),
        conf_low = 0, conf_high = 0,
        observations = nobs(event_model), cities = uniqueN(d$city_code_2005)
      )
      key <- paste(event_name, inference, sep = "__")
      event_coefficients[[key]] <- rbind(coefficient_table, reference, fill = TRUE)

      tests <- rbindlist(list(
        joint_wald(event_model, so2_leads, spec$vcov, cluster_count, "SO2"),
        joint_wald(event_model, cod_leads, spec$vcov, cluster_count, "COD"),
        joint_wald(
          event_model, c(so2_leads, cod_leads), spec$vcov,
          cluster_count, "SO2+COD"
        )
      ))
      tests[, `:=`(
        outcome = outcome,
        sample = variant,
        inference = inference,
        clusters = cluster_count
      )]
      pretrend_tests[[key]] <- tests
    }
  }
}

static_coefficients <- rbindlist(static_coefficients, fill = TRUE)
event_coefficients <- rbindlist(event_coefficients, fill = TRUE)
pretrend_tests <- rbindlist(pretrend_tests, fill = TRUE)

pre_policy_sd <- rbindlist(lapply(outcome_dictionary$outcome, function(outcome) {
  d <- sample_data[[outcome]][year <= 2005L]
  data.table(outcome, pre_policy_outcome_sd = sd(d[[outcome]], na.rm = TRUE))
}))
static_coefficients <- merge(
  static_coefficients, pre_policy_sd, by = "outcome", all.x = TRUE
)
static_coefficients[, standardized_estimate := estimate / pre_policy_outcome_sd]
static_coefficients[, `:=`(
  standardized_conf_low = conf_low / pre_policy_outcome_sd,
  standardized_conf_high = conf_high / pre_policy_outcome_sd
)]
static_coefficients[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(sample, inference)
]
export_table("static_coefficients", static_coefficients)
export_table("event_coefficients", event_coefficients)
export_table("pretrend_tests", pretrend_tests)

# 6. Predetermined economic-pressure heterogeneity ----
pressure_dictionary <- data.table(
  pressure = c(
    "z_baseline_secondary_share",
    "z_pre_assignment_vat_gdp"
  ),
  label = c(
    "Baseline secondary-sector dependence (SD)",
    "Pre-assignment industrial VAT/GDP dependence (SD)"
  ),
  interpretation = c(
    "One-SD higher 2005 secondary-sector GDP share.",
    paste(
      "One-SD higher winsorized mean industrial VAT/GDP during 2001-2004;",
      "exploratory because it remains related to the tax-base outcomes."
    )
  )
)
export_table("pressure_dictionary", pressure_dictionary)

heterogeneity_coefficients <- list()
heterogeneity_event_coefficients <- list()
heterogeneity_pretrend_tests <- list()
for (outcome in outcome_dictionary$outcome) {
  for (pressure in pressure_dictionary$pressure) {
    full_data <- sample_data[[outcome]][is.finite(get(pressure))]
    variants <- list(
      balanced_support_provisional = full_data,
      balanced_boundary_flags_excluded = full_data[boundary_flag == FALSE],
      balanced_top_target_leverage_city_excluded =
        full_data[city_code_2005 != top_leverage_city]
    )
    for (variant in names(variants)) {
      d <- variants[[variant]]
      pressure_year_term <- paste0("i(year, ", pressure, ", ref = 2005)")
      secondary_control <- if (pressure == "z_baseline_secondary_share") {
        ""
      } else {
        "+ i(year, baseline_secondary_share, ref = 2005)"
      }
      heterogeneity_rhs <- paste(
        "so2_dose:post_11fyp + cod_dose:post_11fyp",
        paste0("+ so2_dose:post_11fyp:", pressure),
        paste0("+ cod_dose:post_11fyp:", pressure),
        "+ i(year, baseline_log_gdp_per_capita, ref = 2005)",
        secondary_control,
        "+", pressure_year_term
      )
      model_name <- paste(
        "heterogeneity", outcome, pressure, variant, sep = "__"
      )
      model <- fit_model(d, outcome, heterogeneity_rhs)
      models[[model_name]] <- model
      saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))

      for (inference in names(inference_specs)) {
        spec <- inference_specs[[inference]]
        cluster_count <- uniqueN(d[[spec$cluster]])
        coefficient_table <- tidy_coeftable(model, spec$vcov)
        coefficient_table <- coefficient_table[
          grepl("(so2_dose|cod_dose)", term) &
            grepl("post_11fyp", term) &
            grepl(pressure, term, fixed = TRUE)
        ]
        coefficient_table[, `:=`(
          model = model_name,
          outcome = outcome,
          pressure = pressure,
          sample = variant,
          target = fifelse(grepl("so2", term), "SO2", "COD"),
          inference = inference,
          clusters = cluster_count,
          conf_low = estimate - qt(0.975, cluster_count - 1L) * std_error,
          conf_high = estimate + qt(0.975, cluster_count - 1L) * std_error,
          observations = nobs(model),
          cities = uniqueN(d$city_code_2005)
        )]
        key <- paste(model_name, inference, sep = "__")
        heterogeneity_coefficients[[key]] <- coefficient_table
      }

      d_event <- copy(d)
      d_event[, `:=`(
        so2_pressure = so2_dose * get(pressure),
        cod_pressure = cod_dose * get(pressure)
      )]
      heterogeneity_event_formula <- as.formula(paste0(
        outcome,
        " ~ i(year, so2_dose, ref = 2005) + ",
        "i(year, cod_dose, ref = 2005) + ",
        "i(year, so2_pressure, ref = 2005) + ",
        "i(year, cod_pressure, ref = 2005) + ",
        "i(year, baseline_log_gdp_per_capita, ref = 2005) ",
        secondary_control, " + ", pressure_year_term,
        " | ", fixed_effects
      ))
      event_name <- paste(
        "heterogeneity_event", outcome, pressure, variant, sep = "__"
      )
      event_model <- feols(
        heterogeneity_event_formula,
        data = d_event, cluster = ~city_code_2005,
        warn = TRUE, notes = FALSE
      )
      models[[event_name]] <- event_model
      saveRDS(event_model, file.path(model_dir, paste0(event_name, ".rds")))

      event_names <- names(coef(event_model))
      so2_pressure_leads <- event_names[
        grepl("year::200[1-4]:so2_pressure", event_names)
      ]
      cod_pressure_leads <- event_names[
        grepl("year::200[1-4]:cod_pressure", event_names)
      ]
      for (inference in names(inference_specs)) {
        spec <- inference_specs[[inference]]
        cluster_count <- uniqueN(d_event[[spec$cluster]])
        coefficient_table <- tidy_coeftable(event_model, spec$vcov)
        coefficient_table <- coefficient_table[
          grepl("year::[0-9]{4}:(so2_pressure|cod_pressure)", term)
        ]
        critical_value <- qt(0.975, cluster_count - 1L)
        coefficient_table[, `:=`(
          outcome = outcome,
          pressure = pressure,
          sample = variant,
          inference = inference,
          clusters = cluster_count,
          year = as.integer(sub("year::([0-9]{4}):.*", "\\1", term)),
          target = fifelse(grepl("so2_pressure", term), "SO2", "COD"),
          conf_low = estimate - critical_value * std_error,
          conf_high = estimate + critical_value * std_error,
          observations = nobs(event_model),
          cities = uniqueN(d_event$city_code_2005)
        )]
        reference <- data.table(
          term = c("reference_2005_so2_pressure", "reference_2005_cod_pressure"),
          estimate = 0, std_error = 0, statistic = NA_real_, p_value = NA_real_,
          outcome = outcome, pressure = pressure, sample = variant,
          inference = inference, clusters = cluster_count, year = 2005L,
          target = c("SO2", "COD"), conf_low = 0, conf_high = 0,
          observations = nobs(event_model), cities = uniqueN(d_event$city_code_2005)
        )
        key <- paste(event_name, inference, sep = "__")
        heterogeneity_event_coefficients[[key]] <- rbind(
          coefficient_table, reference, fill = TRUE
        )
        tests <- rbindlist(list(
          joint_wald(
            event_model, so2_pressure_leads, spec$vcov, cluster_count, "SO2"
          ),
          joint_wald(
            event_model, cod_pressure_leads, spec$vcov, cluster_count, "COD"
          ),
          joint_wald(
            event_model, c(so2_pressure_leads, cod_pressure_leads),
            spec$vcov, cluster_count, "SO2+COD"
          )
        ))
        tests[, `:=`(
          outcome = outcome,
          pressure = pressure,
          sample = variant,
          inference = inference,
          clusters = cluster_count
        )]
        heterogeneity_pretrend_tests[[key]] <- tests
      }
    }
  }
}
heterogeneity_coefficients <- rbindlist(heterogeneity_coefficients, fill = TRUE)
heterogeneity_event_coefficients <- rbindlist(
  heterogeneity_event_coefficients, fill = TRUE
)
heterogeneity_pretrend_tests <- rbindlist(
  heterogeneity_pretrend_tests, fill = TRUE
)
heterogeneity_coefficients[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(sample, inference)
]
export_table("heterogeneity_coefficients", heterogeneity_coefficients)
export_table("heterogeneity_event_coefficients", heterogeneity_event_coefficients)
export_table("heterogeneity_pretrend_tests", heterogeneity_pretrend_tests)

# 7. Wastewater measurement sensitivities ----
# These do not resolve the source-level coding issue. They show how much the
# static result changes under three prespecified treatments of suspicious zeros.
balanced_support <- function(data, outcome) {
  observed <- data[is.finite(get(outcome))]
  support <- observed[, .(
    n_pre = sum(year <= 2005L),
    n_post = sum(year >= 2006L)
  ), by = city_code_2005]
  eligible <- support[n_pre >= 2L & n_post >= 2L, city_code_2005]
  observed[city_code_2005 %in% eligible]
}

wastewater_base <- copy(panel[
  core_covariates == TRUE & year >= 2002L & year <= 2010L
])
wastewater_base[, wastewater_zero_missing := wastewater_treatment_rate]
wastewater_base[
  year %in% c(2003L, 2006L) & wastewater_treatment_rate == 0,
  wastewater_zero_missing := NA_real_
]

wastewater_sensitivity_data <- list(
  suspect_zeros_missing = balanced_support(
    wastewater_base, "wastewater_zero_missing"
  ),
  years_2003_2006_excluded = balanced_support(
    wastewater_base[!year %in% c(2003L, 2006L)],
    "wastewater_treatment_rate"
  ),
  positive_rate_lpm = balanced_support(
    wastewater_base, "wastewater_positive"
  )
)
wastewater_sensitivity_outcomes <- c(
  suspect_zeros_missing = "wastewater_zero_missing",
  years_2003_2006_excluded = "wastewater_treatment_rate",
  positive_rate_lpm = "wastewater_positive"
)
wastewater_sensitivity_coefficients <- list()
for (sensitivity in names(wastewater_sensitivity_data)) {
  d <- wastewater_sensitivity_data[[sensitivity]]
  outcome <- wastewater_sensitivity_outcomes[[sensitivity]]
  model_name <- paste("wastewater_sensitivity", sensitivity, sep = "__")
  model <- fit_model(d, outcome, static_rhs)
  models[[model_name]] <- model
  saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))
  metadata <- list(
    model = model_name,
    outcome = outcome,
    sensitivity = sensitivity,
    sample = "balanced_support_provisional",
    observations = nobs(model),
    cities = uniqueN(d$city_code_2005)
  )
  for (inference in names(inference_specs)) {
    spec <- inference_specs[[inference]]
    cluster_count <- uniqueN(d[[spec$cluster]])
    key <- paste(model_name, inference, sep = "__")
    wastewater_sensitivity_coefficients[[key]] <- extract_static(
      model, spec$vcov, inference, cluster_count, metadata
    )
  }
}
wastewater_sensitivity_coefficients <- rbindlist(
  wastewater_sensitivity_coefficients, fill = TRUE
)
wastewater_sensitivity_coefficients[, p_value_holm :=
  p.adjust(p_value, method = "holm"), by = inference
]
export_table(
  "wastewater_sensitivity_coefficients",
  wastewater_sensitivity_coefficients
)

# Scientific gates are distinct from mechanical output verification.
main_joint_leads <- pretrend_tests[
  sample == "balanced_support_provisional" & target == "SO2+COD"
]
heterogeneity_joint_leads <- heterogeneity_pretrend_tests[
  sample == "balanced_support_provisional" & target == "SO2+COD"
]
measurement_gate_pass <- FALSE
main_lead_gate_pass <- nrow(main_joint_leads) > 0L &&
  all(main_joint_leads$p_value >= 0.05)
heterogeneity_lead_gate_pass <- nrow(heterogeneity_joint_leads) > 0L &&
  all(heterogeneity_joint_leads$p_value >= 0.05)
small_cluster_gate_pass <- FALSE
causal_publication_authorized <- all(c(
  measurement_gate_pass,
  main_lead_gate_pass,
  heterogeneity_lead_gate_pass,
  small_cluster_gate_pass
))

scientific_gates <- data.table(
  gate = c(
    "measurement_gate",
    "main_lead_gate",
    "heterogeneity_lead_gate",
    "small_cluster_inference_gate",
    "causal_publication_authorized"
  ),
  status = c(
    if (measurement_gate_pass) "PASS" else "FAIL",
    if (main_lead_gate_pass) "PASS" else "FAIL",
    if (heterogeneity_lead_gate_pass) "PASS" else "FAIL",
    if (small_cluster_gate_pass) "PASS" else "NOT_RUN",
    if (causal_publication_authorized) "YES" else "NO"
  ),
  passed = c(
    measurement_gate_pass,
    main_lead_gate_pass,
    heterogeneity_lead_gate_pass,
    small_cluster_gate_pass,
    causal_publication_authorized
  ),
  evidence = c(
    paste(
      "Wastewater source audit remains open; 2003/2006 zero spikes are",
      "unresolved despite three sensitivity specifications."
    ),
    paste0(
      sum(main_joint_leads$p_value < 0.05), "/", nrow(main_joint_leads),
      " primary joint lead tests reject at 5%."
    ),
    paste0(
      sum(heterogeneity_joint_leads$p_value < 0.05), "/",
      nrow(heterogeneity_joint_leads),
      " heterogeneous joint lead tests reject at 5%."
    ),
    "Wild-cluster bootstrap inference at the province level has not been run.",
    "Authorization requires every preceding scientific gate to pass."
  )
)
export_table("scientific_gates", scientific_gates)

# 8. Tables and figures ----
coefficient_map <- c(
  "post_11fyp:so2_dose" = "SO2 target x Post",
  "so2_dose:post_11fyp" = "SO2 target x Post",
  "post_11fyp:cod_dose" = "COD target x Post",
  "cod_dose:post_11fyp" = "COD target x Post"
)
main_models <- models[paste(
  "static", outcome_dictionary$outcome,
  "balanced_support_provisional", sep = "__"
)]
names(main_models) <- paste0(
  outcome_dictionary$label, " (",
  outcome_dictionary$first_year, "-", outcome_dictionary$last_year, ")"
)
for (extension in c("html", "tex")) {
  table_path <- file.path(table_dir, paste0("main_joint_static.", extension))
  if (file.exists(table_path)) stopifnot(file.remove(table_path))
  modelsummary(
    main_models,
    output = table_path,
    coef_map = coefficient_map,
    vcov = ~city_code_2005,
    stars = TRUE,
    gof_omit = "IC|Log|F|RMSE|Std.Errors",
    title = "Provisional environmental-effort and industrial-tax-base associations",
    notes = paste(
      "Balanced-support samples; city-clustered inference.",
      "No causal interpretation until lead and measurement gates pass."
    )
  )
}

plot_dictionary <- outcome_dictionary[, .(
  outcome,
  label = paste0(label, " (", first_year, "-", last_year, ")"),
  family
)]
response_plot_data <- static_coefficients[
  sample == "balanced_support_provisional" & inference == "cluster_city"
]
response_plot_data <- merge(
  response_plot_data, plot_dictionary, by = "outcome", all.x = TRUE
)

existing_static <- fread(existing_static_path)
existing_gdp <- existing_static[
  outcome == "gdp_growth" & specification == "joint" &
    sample == "full_provisional" & inference == "cluster_city",
  .(
    outcome = "gdp_growth",
    target,
    standardized_estimate,
    standardized_conf_low = conf_low / pre_policy_outcome_sd,
    standardized_conf_high = conf_high / pre_policy_outcome_sd,
    label = "Real GDP growth (2002-2010; prior model)",
    family = "Economic/tax base"
  )
]
response_plot_data <- rbindlist(list(
  response_plot_data[, .(
    outcome, target, standardized_estimate,
    standardized_conf_low, standardized_conf_high, label, family
  )],
  existing_gdp
), fill = TRUE)

response_plot <- ggplot(response_plot_data, aes(
  x = standardized_estimate, y = reorder(label, standardized_estimate),
  color = target
)) +
  geom_vline(xintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_errorbar(
    aes(xmin = standardized_conf_low, xmax = standardized_conf_high),
    orientation = "y", width = 0.18, position = position_dodge(width = 0.45)
  ) +
  geom_point(size = 2.4, position = position_dodge(width = 0.45)) +
  facet_grid(family ~ ., scales = "free_y", space = "free_y") +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  theme_project() +
  labs(
    title = "Current-data provisional association vector",
    subtitle = paste0(
      "Effect of a 10 percentage-point tighter target;\n",
      "standardized by the pre-policy outcome SD"
    ),
    x = "Standard-deviation change",
    y = NULL,
    caption = paste(
      "Windows and samples differ; city-clustered intervals.",
      "No causal interpretation: lead and measurement gates remain open."
    )
  )
for (extension in c("png", "pdf")) {
  ggsave(
    file.path(figure_dir, paste0("current_response_vector.", extension)),
    response_plot, width = 10.5, height = 7.5, dpi = 180, bg = "transparent"
  )
}
saveRDS(response_plot, file.path(figure_dir, "current_response_vector.rds"))

event_plot_data <- event_coefficients[
  sample == "balanced_support_provisional" & inference == "cluster_city"
]
event_plot_data <- merge(
  event_plot_data,
  outcome_dictionary[, .(
    outcome,
    outcome_label = paste0(label, " (", first_year, "-", last_year, ")")
  )],
  by = "outcome", all.x = TRUE
)
event_plot <- ggplot(event_plot_data, aes(
  x = year, y = estimate, color = target, fill = target
)) +
  geom_hline(yintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_vline(xintercept = 2005.5, color = "#7f8c8d", linetype = "dashed") +
  geom_ribbon(aes(ymin = conf_low, ymax = conf_high),
    alpha = 0.12, color = NA
  ) +
  geom_line(linewidth = 0.7) +
  geom_point(size = 1.7) +
  facet_wrap(~outcome_label, scales = "free_y", ncol = 2) +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  scale_fill_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  scale_x_continuous(breaks = 2001:2010) +
  theme_project() +
  labs(
    title = "Provisional environmental-effort and tax-base event studies",
    subtitle = "Joint continuous targets; 2005 reference; city-clustered 95% intervals",
    x = NULL,
    y = "Effect per 10 percentage-point tighter target",
    caption = "Different panels have different coverage windows; estimates are provisional."
  )
for (extension in c("png", "pdf")) {
  ggsave(
    file.path(figure_dir, paste0("current_outcome_event_studies.", extension)),
    event_plot, width = 12, height = 9.5, dpi = 180, bg = "transparent"
  )
}
saveRDS(event_plot, file.path(figure_dir, "current_outcome_event_studies.rds"))

# 9. Serialization and provenance ----
saveRDS(models, file.path(model_dir, "all_models.rds"))
saveRDS(panel, file.path(output_dir, "tradeoff_analysis_panel.rds"))
saveRDS(list(
  tables = tables,
  outcome_dictionary = outcome_dictionary,
  pressure_dictionary = pressure_dictionary,
  model_names = names(models),
  top_target_leverage_city = top_leverage_city
), file.path(output_dir, "tradeoff_estimate_bundle.rds"))

manifest_paths <- c(
  raw_path,
  panel_path,
  decision_path,
  leverage_path,
  existing_static_path,
  file.path("scripts", "R", "prefecture_government_tradeoff_estimate.R")
)
manifest_info <- file.info(manifest_paths)
run_manifest <- data.table(
  path = manifest_paths,
  bytes = manifest_info$size,
  modified = format(manifest_info$mtime, "%Y-%m-%dT%H:%M:%S%z"),
  sha256 = vapply(manifest_paths, function(path) {
    connection <- file(path, open = "rb")
    on.exit(close(connection))
    as.character(openssl::sha256(connection))
  }, character(1))
)
export_table("run_manifest", run_manifest)
export_table("model_inventory", data.table(
  model = names(models),
  file = paste0(names(models), ".rds")
))
writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

message(
  "Current-data tradeoff estimation complete: ", length(models),
  " models; all results remain provisional pending lead and measurement audits."
)
