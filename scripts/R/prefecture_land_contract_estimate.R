# ============================================================
# Provisional prefecture land-contract estimates, 2007-2010
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Estimate within-plan associations between joint SO2/COD target doses,
#          completed land-supply outcomes, and pre-assignment industrial pressure.
# Inputs: output/prefecture_land_listing/audit/city_year_land_contracts.rds
#         output/prefecture_so2_cod/preflight/analysis_panel.rds
#         Data/city_socioecon_2001_2010.dta
# Outputs: output/prefecture_land_listing/estimates_2007_2010/
# Scientific boundary: Provisional associations only; no causal 2006 estimate.
# ============================================================

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
  library(haven)
  library(modelsummary)
  library(openssl)
  library(sandwich)
})

set.seed(42)
options(stringsAsFactors = FALSE)

config <- list(
  years = 2007:2010,
  reference_year = 2007L,
  pre_assignment_years = 2001:2004,
  wild_bootstrap_replications = 9999L,
  price_outcomes_allowed = FALSE,
  causal_authorization = "NO",
  interpretation = "provisional within-plan association"
)

land_path <- file.path(
  "output", "prefecture_land_listing", "audit",
  "city_year_land_contracts.rds"
)
audit_decision_path <- file.path(
  "output", "prefecture_land_listing", "audit", "tables",
  "audit_decision.csv"
)
socio_panel_path <- file.path(
  "output", "prefecture_so2_cod", "preflight", "analysis_panel.rds"
)
raw_socio_path <- file.path("Data", "city_socioecon_2001_2010.dta")
script_path <- file.path("scripts", "R", "prefecture_land_contract_estimate.R")

output_dir <- file.path(
  "output", "prefecture_land_listing", "estimates_2007_2010"
)
model_dir <- file.path(output_dir, "models")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
invisible(lapply(
  c(output_dir, model_dir, table_dir, figure_dir),
  dir.create, recursive = TRUE, showWarnings = FALSE
))

required_inputs <- c(
  land_path, audit_decision_path, socio_panel_path, raw_socio_path, script_path
)
stopifnot(all(file.exists(required_inputs)))

# Return a lower-case SHA-256 digest for one immutable input file.
sha256_file <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  as.character(openssl::sha256(connection))
}

# Return a mean-zero, unit-standard-deviation transformation.
z_score <- function(x) {
  scale_value <- sd(x, na.rm = TRUE)
  if (!is.finite(scale_value) || scale_value == 0) {
    return(rep(NA_real_, length(x)))
  }
  (x - mean(x, na.rm = TRUE)) / scale_value
}

# Write a data.table-compatible object to CSV and return it invisibly.
export_table <- function(name, value) {
  value <- as.data.table(value)
  fwrite(value, file.path(table_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

theme_project <- function(base_size = 13) {
  theme_minimal(base_size = base_size) +
    theme(
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      plot.title = element_text(face = "bold", color = "#2c3e50"),
      strip.text = element_text(face = "bold")
    )
}

# Convert a fixest coefficient table to a stable data.table schema.
tidy_fixest <- function(model, vcov_spec, cluster_name, cluster_count) {
  coefficient_table <- as.data.table(
    coeftable(model, vcov = vcov_spec), keep.rownames = "term"
  )
  setnames(
    coefficient_table,
    names(coefficient_table)[2:5],
    c("estimate", "std_error", "statistic", "p_value")
  )
  confidence <- confint(model, vcov = vcov_spec)
  coefficient_table[, `:=`(
    conf_low = confidence[term, 1],
    conf_high = confidence[term, 2],
    inference = cluster_name,
    clusters = cluster_count
  )]
  coefficient_table
}

# Fit one outcome with the estimator declared in the outcome dictionary.
fit_outcome <- function(data, outcome, estimator, formula, cluster_formula) {
  if (estimator == "ppml") {
    return(fepois(
      formula, data = data, cluster = cluster_formula,
      warn = TRUE, notes = FALSE
    ))
  }
  feols(
    formula, data = data, cluster = cluster_formula,
    warn = TRUE, notes = FALSE
  )
}

# Retain provinces with at least two cities so fixest does not silently remove
# singleton fixed-effect groups. Apply this separately to every sample variant.
retain_multi_city_provinces <- function(data) {
  province_support <- unique(data[, .(province, city_code4)])[,
    .(province_cities = .N), by = province
  ]
  data[province %in% province_support[province_cities >= 2L, province]]
}

# Compute a one-step Webb wild-cluster score-bootstrap p-value. This is a
# small-cluster sensitivity check with fixed studentization, not the primary
# analytic cluster-robust p-value.
wild_cluster_score_pvalues <- function(
  model, model_data, terms, cluster_variable = "province", replications = 9999L
) {
  stopifnot(nobs(model) == nrow(model_data))
  scores <- sandwich::estfun(model)
  bread_matrix <- sandwich::bread(model)
  stopifnot(nrow(scores) == nrow(model_data))
  cluster <- model_data[[cluster_variable]]
  cluster_scores <- rowsum(scores, cluster, reorder = FALSE)
  cluster_count <- nrow(cluster_scores)
  webb_support <- c(
    -sqrt(1.5), -1, -sqrt(0.5), sqrt(0.5), 1, sqrt(1.5)
  )
  weights <- matrix(
    sample(
      webb_support,
      cluster_count * replications,
      replace = TRUE
    ),
    nrow = cluster_count,
    ncol = replications
  )
  score_draws <- t(cluster_scores) %*% weights
  coefficient_draws <- bread_matrix %*% score_draws / nobs(model)
  analytic_table <- coeftable(model, vcov = as.formula(
    paste0("~", cluster_variable)
  ))
  available_terms <- intersect(terms, rownames(analytic_table))
  result <- data.table(
    term = terms,
    p_value_wild_score = NA_real_,
    wild_cluster_count = cluster_count,
    wild_replications = replications,
    wild_weights = "Webb six-point",
    wild_studentization = "fixed analytic cluster SE"
  )
  for (term in available_terms) {
    term_value <- term
    coefficient_index <- match(term, rownames(analytic_table))
    observed_t <- analytic_table[term, 1] / analytic_table[term, 2]
    bootstrap_t <- coefficient_draws[coefficient_index, ] /
      analytic_table[term, 2]
    result[term == term_value, p_value_wild_score :=
      (1 + sum(abs(bootstrap_t) >= abs(observed_t))) /
        (replications + 1)
    ]
  }
  result
}

# Transform log-link coefficients to percent changes and share coefficients to
# percentage points; raw estimates remain available in the same table.
add_display_effect <- function(table, estimator) {
  table <- copy(table)
  if (estimator == "ppml") {
    table[, `:=`(
      display_estimate = 100 * (exp(estimate) - 1),
      display_conf_low = 100 * (exp(conf_low) - 1),
      display_conf_high = 100 * (exp(conf_high) - 1),
      display_unit = "percent"
    )]
  } else {
    table[, `:=`(
      display_estimate = 100 * estimate,
      display_conf_low = 100 * conf_low,
      display_conf_high = 100 * conf_high,
      display_unit = "percentage points"
    )]
  }
  table
}

# 1. Load audited inputs and enforce the scientific boundary ----
audit_decision <- fread(audit_decision_path)
stopifnot(
  audit_decision[gate == "causal_estimation_authorized", status] == "NO",
  audit_decision[gate == "listing_interpretation", status] == "FAIL",
  audit_decision[gate == "target_geography", status] == "OPEN",
  !config$price_outcomes_allowed
)

land <- as.data.table(readRDS(land_path))
socio <- as.data.table(readRDS(socio_panel_path))
stopifnot(
  !anyDuplicated(land[, .(city_code4, year)]),
  !anyDuplicated(socio[, .(city_code_raw, year)]),
  identical(sort(unique(socio$year)), 2001:2010)
)

land <- land[
  target_match == TRUE & year %in% config$years &
    is.finite(so2_dose) & is.finite(cod_dose)
]
stopifnot(!anyDuplicated(land[, .(city_code4, year)]))

# 2. Construct pre-assignment pressure measures ----
pre_assignment <- socio[
  year %in% config$pre_assignment_years & complete_targets == TRUE,
  .(
    pre_secondary_years = sum(is.finite(secondary_share)),
    pre_secondary_share = if (sum(is.finite(secondary_share)) == 4L) {
      mean(secondary_share, na.rm = TRUE)
    } else {
      NA_real_
    },
    pre_gdp_pc_years = sum(
      is.finite(gdp_current) & is.finite(population) & population > 0
    ),
    pre_log_gdp_per_capita = if (sum(
      is.finite(gdp_current) & is.finite(population) & population > 0
    ) == 4L) {
      mean(log(gdp_current / population), na.rm = TRUE)
    } else {
      NA_real_
    }
  ),
  by = .(city_code_2005)
]

vat_source_name <- paste0(
  "\u89c4\u6a21\u4ee5\u4e0a\u5de5\u4e1a\u4f01\u4e1a\u672c\u5e74\u5e94\u4ea4",
  "\u589e\u503c\u7a0e_\u5168\u5e02_\u4e07\u5143"
)
raw_schema <- names(read_dta(raw_socio_path, n_max = 1))
stopifnot(all(c("city_code", "year", vat_source_name) %in% raw_schema))
vat_raw <- as.data.table(read_dta(
  raw_socio_path,
  col_select = tidyselect::all_of(c("city_code", "year", vat_source_name))
))
setnames(vat_raw, vat_source_name, "industrial_vat")
vat_raw[, `:=`(
  city_code_raw = as.integer(city_code),
  year = as.integer(year)
)]
vat_raw[, city_code := NULL]
stopifnot(!anyDuplicated(vat_raw[, .(city_code_raw, year)]))

vat_bridge <- socio[
  year %in% config$pre_assignment_years,
  .(city_code_raw, city_code_2005, year, gdp_current)
]
vat_bridge <- merge(
  vat_bridge, vat_raw,
  by = c("city_code_raw", "year"), all.x = TRUE, sort = FALSE
)
pre_vat <- vat_bridge[
  is.finite(industrial_vat) & is.finite(gdp_current) & gdp_current > 0,
  .(
    pre_vat_years = .N,
    pre_vat_gdp_share = mean(100 * industrial_vat / gdp_current)
  ),
  by = city_code_2005
]
vat_bounds <- quantile(
  pre_vat$pre_vat_gdp_share, c(0.01, 0.99),
  na.rm = TRUE, names = FALSE
)
pre_vat[, pre_vat_gdp_winsor := pmin(
  pmax(pre_vat_gdp_share, vat_bounds[1]), vat_bounds[2]
)]

pre_assignment <- merge(
  pre_assignment, pre_vat,
  by = "city_code_2005", all.x = TRUE, sort = FALSE
)

# 3. Construct the common analysis sample and outcomes ----
land <- merge(
  land, pre_assignment,
  by.x = "city_code4", by.y = "city_code_2005",
  all.x = TRUE, sort = FALSE
)

year_support <- land[, .(
  land_years = uniqueN(year),
  first_land_year = min(year),
  last_land_year = max(year)
), by = city_code4]
eligible_cities <- year_support[
  land_years == length(config$years) &
    first_land_year == min(config$years) &
    last_land_year == max(config$years),
  city_code4
]

analysis_panel <- land[
  city_code4 %in% eligible_cities &
    pre_secondary_years == 4L & pre_gdp_pc_years == 4L &
    is.finite(pre_secondary_share) & is.finite(pre_log_gdp_per_capita)
]
covariate_complete_panel <- copy(analysis_panel)
analysis_panel <- retain_multi_city_provinces(analysis_panel)
analysis_panel[, `:=`(
  z_pre_secondary = z_score(pre_secondary_share),
  z_pre_log_gdp_per_capita = z_score(pre_log_gdp_per_capita)
)]

# Standardize the exploratory VAT moderator only among the primary land sample.
analysis_panel[, vat_pressure_eligible :=
  pre_vat_years == 4L & is.finite(pre_vat_gdp_winsor)]
analysis_panel[, z_pre_vat_gdp := z_score(fifelse(
  vat_pressure_eligible, pre_vat_gdp_winsor, NA_real_
))]

analysis_panel[, `:=`(
  residential_commercial_area_share = fifelse(
    total_area > 0,
    (residential_area + commercial_area) / total_area,
    NA_real_
  ),
  administrative_allocation_area_share = allocation_area_share,
  fourth_quarter_share = fourth_quarter_contract_share
)]

setorder(analysis_panel, city_code4, year)
stopifnot(
  !anyDuplicated(analysis_panel[, .(city_code4, year)]),
  analysis_panel[, all(.N == length(config$years)), by = city_code4][, all(V1)],
  all(analysis_panel$year %in% config$years)
)

outcome_dictionary <- data.table(
  outcome = c(
    "contracts", "total_area", "industrial_area_share",
    "residential_commercial_area_share", "market_area_share",
    "agreement_area_share", "administrative_allocation_area_share",
    "fourth_quarter_share"
  ),
  label = c(
    "Completed contracts", "Recorded contract area",
    "Industrial area share", "Residential/commercial area share",
    "Tender/auction/listing area share", "Negotiated-transfer area share",
    "Administrative-allocation area share", "Fourth-quarter contract share"
  ),
  family = c(
    "Scale", "Scale", "Composition", "Composition",
    "Supply method", "Supply method", "Supply method", "Timing"
  ),
  estimator = c("ppml", "ppml", rep("ols", 6)),
  source_unit = c(
    "count", "undocumented source units", rep("fraction", 6)
  ),
  primary = TRUE
)
stopifnot(!any(grepl("price|revenue", outcome_dictionary$outcome, ignore.case = TRUE)))

outcome_summary <- rbindlist(lapply(
  seq_len(nrow(outcome_dictionary)),
  function(index) {
    outcome <- outcome_dictionary$outcome[index]
    analysis_panel[, .(
      observations = sum(is.finite(get(outcome))),
      cities = uniqueN(city_code4[is.finite(get(outcome))]),
      mean = mean(get(outcome), na.rm = TRUE),
      sd = sd(get(outcome), na.rm = TRUE),
      median = median(get(outcome), na.rm = TRUE),
      p05 = quantile(get(outcome), 0.05, na.rm = TRUE, names = FALSE),
      p95 = quantile(get(outcome), 0.95, na.rm = TRUE, names = FALSE)
    ), by = year][, `:=`(
      outcome = outcome,
      label = outcome_dictionary$label[index]
    )]
  }
), fill = TRUE)
setcolorder(outcome_summary, c("outcome", "label", "year"))

pressure_dictionary <- data.table(
  pressure = c("z_pre_secondary", "z_pre_vat_gdp"),
  label = c(
    "Secondary-sector dependence, 2001-2004 mean (SD)",
    "Industrial VAT/GDP dependence, 2001-2004 mean (SD)"
  ),
  status = c("primary moderator", "exploratory moderator")
)

sample_summary <- data.table(
  sample = c(
    "audited target-matched land panel",
    "covariate-complete common sample",
    "primary identifying sample"
  ),
  observations = c(
    nrow(land), nrow(covariate_complete_panel), nrow(analysis_panel)
  ),
  cities = c(
    uniqueN(land$city_code4),
    uniqueN(covariate_complete_panel$city_code4),
    uniqueN(analysis_panel$city_code4)
  ),
  provinces = c(
    uniqueN(land$province),
    uniqueN(covariate_complete_panel$province),
    uniqueN(analysis_panel$province)
  ),
  first_year = c(
    min(land$year), min(covariate_complete_panel$year), min(analysis_panel$year)
  ),
  last_year = c(
    max(land$year), max(covariate_complete_panel$year), max(analysis_panel$year)
  ),
  boundary_cities = c(
    uniqueN(land[boundary_flag == TRUE, city_code4]),
    uniqueN(covariate_complete_panel[boundary_flag == TRUE, city_code4]),
    uniqueN(analysis_panel[boundary_flag == TRUE, city_code4])
  )
)

pressure_summary <- unique(analysis_panel[, .(
  city_code4, pre_secondary_share, z_pre_secondary,
  pre_log_gdp_per_capita, z_pre_log_gdp_per_capita,
  pre_vat_years, pre_vat_gdp_share, pre_vat_gdp_winsor, z_pre_vat_gdp
)])[, .(
  measure = c(
    "pre_secondary_share", "pre_log_gdp_per_capita", "pre_vat_gdp_winsor"
  ),
  cities = c(
    sum(is.finite(pre_secondary_share)),
    sum(is.finite(pre_log_gdp_per_capita)),
    sum(is.finite(pre_vat_gdp_winsor))
  ),
  mean = c(
    mean(pre_secondary_share, na.rm = TRUE),
    mean(pre_log_gdp_per_capita, na.rm = TRUE),
    mean(pre_vat_gdp_winsor, na.rm = TRUE)
  ),
  sd = c(
    sd(pre_secondary_share, na.rm = TRUE),
    sd(pre_log_gdp_per_capita, na.rm = TRUE),
    sd(pre_vat_gdp_winsor, na.rm = TRUE)
  )
)]

# 4. Construct the cumulative 2007-2010 city cross-section ----
cumulative_panel <- analysis_panel[, .(
  province = province[1],
  boundary_flag = boundary_flag[1],
  so2_dose = so2_dose[1],
  cod_dose = cod_dose[1],
  z_pre_secondary = z_pre_secondary[1],
  z_pre_log_gdp_per_capita = z_pre_log_gdp_per_capita[1],
  pre_vat_years = pre_vat_years[1],
  vat_pressure_eligible = vat_pressure_eligible[1],
  z_pre_vat_gdp = z_pre_vat_gdp[1],
  contracts = sum(contracts),
  total_area = sum(total_area),
  industrial_area_share = fifelse(
    sum(total_area) > 0, sum(industrial_area) / sum(total_area), NA_real_
  ),
  residential_commercial_area_share =
    fifelse(
      sum(total_area) > 0,
      sum(residential_area + commercial_area) / sum(total_area),
      NA_real_
    ),
  market_area_share = fifelse(
    sum(total_area) > 0, sum(market_area) / sum(total_area), NA_real_
  ),
  agreement_area_share = fifelse(
    sum(total_area) > 0, sum(agreement_area) / sum(total_area), NA_real_
  ),
  administrative_allocation_area_share = fifelse(
    sum(total_area) > 0, sum(allocation_area) / sum(total_area), NA_real_
  ),
  fourth_quarter_share = fifelse(
    sum(contracts) > 0, sum(fourth_quarter_contracts) / sum(contracts), NA_real_
  )
), by = city_code4]
stopifnot(!anyDuplicated(cumulative_panel$city_code4))

boundary_panel <- retain_multi_city_provinces(
  analysis_panel[boundary_flag == FALSE]
)
boundary_cumulative_panel <- retain_multi_city_provinces(
  cumulative_panel[boundary_flag == FALSE]
)

selection_diagnostics <- rbindlist(list(
  unique(covariate_complete_panel[, .(
    city_code4, province, so2_dose, cod_dose, boundary_flag
  )])[, selection_status := fifelse(
    city_code4 %in% unique(analysis_panel$city_code4),
    "retained in primary identifying sample",
    "excluded: singleton province fixed-effect group"
  )]
), fill = TRUE)[, .(
  cities = uniqueN(city_code4),
  provinces = uniqueN(province),
  mean_so2_dose = mean(so2_dose),
  mean_cod_dose = mean(cod_dose),
  boundary_cities = uniqueN(city_code4[boundary_flag == TRUE])
), by = selection_status]

# 5. Estimate within-plan dynamic associations ----
models <- list()
model_registry <- list()
dynamic_coefficients <- list()

sample_variants <- list(
  primary_common_sample = analysis_panel,
  boundary_flags_excluded = boundary_panel
)

for (sample_name in names(sample_variants)) {
  model_data <- sample_variants[[sample_name]]
  for (index in seq_len(nrow(outcome_dictionary))) {
    outcome <- outcome_dictionary$outcome[index]
    estimator <- outcome_dictionary$estimator[index]
    formula <- as.formula(paste0(
      outcome,
      " ~ i(year, so2_dose, ref = ", config$reference_year, ") + ",
      "i(year, cod_dose, ref = ", config$reference_year, ") + ",
      "i(year, z_pre_secondary, ref = ", config$reference_year, ") + ",
      "i(year, z_pre_log_gdp_per_capita, ref = ", config$reference_year, ") ",
      "| city_code4 + province^year"
    ))
    model_name <- paste("dynamic", outcome, sample_name, sep = "__")
    model <- fit_outcome(
      model_data, outcome, estimator, formula, ~city_code4
    )
    stopifnot(nobs(model) == nrow(model_data))
    models[[model_name]] <- model
    saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))
    model_registry[[model_name]] <- data.table(
      model = model_name,
      design = "within_plan_dynamic",
      outcome = outcome,
      estimator = estimator,
      sample = sample_name,
      pressure = NA_character_,
      observations = nobs(model),
      cities = uniqueN(model_data$city_code4),
      provinces = uniqueN(model_data$province),
      formula = paste(deparse(formula), collapse = " ")
    )

    inference_specs <- list(
      city_cluster = list(vcov = ~city_code4, n = uniqueN(model_data$city_code4)),
      province_cluster = list(vcov = ~province, n = uniqueN(model_data$province))
    )
    for (inference_name in names(inference_specs)) {
      inference <- inference_specs[[inference_name]]
      coefficients <- tidy_fixest(
        model, inference$vcov, inference_name, inference$n
      )
      coefficients <- coefficients[
        grepl("year::(2008|2009|2010):(so2_dose|cod_dose)", term)
      ]
      coefficients[, `:=`(
        model = model_name,
        design = "within_plan_dynamic",
        sample = sample_name,
        outcome = outcome,
        outcome_label = outcome_dictionary$label[index],
        family = outcome_dictionary$family[index],
        estimator = estimator,
        year = as.integer(sub("year::([0-9]{4}):.*", "\\1", term)),
        target = fifelse(grepl("so2_dose", term), "SO2", "COD")
      )]
      coefficients <- add_display_effect(coefficients, estimator)
      if (inference_name == "province_cluster") {
        coefficients <- merge(
          coefficients,
          wild_cluster_score_pvalues(
            model, model_data, coefficients$term,
            replications = config$wild_bootstrap_replications
          ),
          by = "term", all.x = TRUE, sort = FALSE
        )
      }
      dynamic_coefficients[[paste(model_name, inference_name, sep = "__")]] <-
        coefficients
    }
  }
}
dynamic_coefficients <- rbindlist(dynamic_coefficients, fill = TRUE)
dynamic_coefficients[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(sample, inference)
]
dynamic_coefficients[inference == "province_cluster",
  p_value_wild_holm := p.adjust(p_value_wild_score, method = "holm"),
  by = sample
]

# 6. Estimate cumulative 2007-2010 associations ----
cumulative_coefficients <- list()
cumulative_variants <- list(
  primary_common_sample = cumulative_panel,
  boundary_flags_excluded = boundary_cumulative_panel
)

for (sample_name in names(cumulative_variants)) {
  model_data <- cumulative_variants[[sample_name]]
  for (index in seq_len(nrow(outcome_dictionary))) {
    outcome <- outcome_dictionary$outcome[index]
    estimator <- outcome_dictionary$estimator[index]
    formula <- as.formula(paste0(
      outcome,
      " ~ so2_dose + cod_dose + z_pre_secondary + ",
      "z_pre_log_gdp_per_capita | province"
    ))
    model_name <- paste("cumulative", outcome, sample_name, sep = "__")
    model <- fit_outcome(model_data, outcome, estimator, formula, ~province)
    stopifnot(nobs(model) == nrow(model_data))
    models[[model_name]] <- model
    saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))
    model_registry[[model_name]] <- data.table(
      model = model_name,
      design = "cumulative_cross_section",
      outcome = outcome,
      estimator = estimator,
      sample = sample_name,
      pressure = NA_character_,
      observations = nobs(model),
      cities = nrow(model_data),
      provinces = uniqueN(model_data$province),
      formula = paste(deparse(formula), collapse = " ")
    )

    inference_specs <- list(
      province_cluster = list(vcov = ~province, n = uniqueN(model_data$province)),
      heteroskedastic_robust = list(vcov = "hetero", n = NA_integer_)
    )
    for (inference_name in names(inference_specs)) {
      inference <- inference_specs[[inference_name]]
      coefficients <- tidy_fixest(
        model, inference$vcov, inference_name, inference$n
      )[term %in% c("so2_dose", "cod_dose")]
      coefficients[, `:=`(
        model = model_name,
        design = "cumulative_cross_section",
        sample = sample_name,
        outcome = outcome,
        outcome_label = outcome_dictionary$label[index],
        family = outcome_dictionary$family[index],
        estimator = estimator,
        target = fifelse(term == "so2_dose", "SO2", "COD")
      )]
      coefficients <- add_display_effect(coefficients, estimator)
      if (inference_name == "province_cluster") {
        coefficients <- merge(
          coefficients,
          wild_cluster_score_pvalues(
            model, model_data, coefficients$term,
            replications = config$wild_bootstrap_replications
          ),
          by = "term", all.x = TRUE, sort = FALSE
        )
      }
      cumulative_coefficients[[paste(model_name, inference_name, sep = "__")]] <-
        coefficients
    }
  }
}
cumulative_coefficients <- rbindlist(cumulative_coefficients, fill = TRUE)
cumulative_coefficients[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(sample, inference)
]
cumulative_coefficients[inference == "province_cluster",
  p_value_wild_holm := p.adjust(p_value_wild_score, method = "holm"),
  by = sample
]

# 7. Estimate economic-pressure heterogeneity ----
heterogeneity_dynamic <- list()
heterogeneity_cumulative <- list()

for (pressure_index in seq_len(nrow(pressure_dictionary))) {
  pressure <- pressure_dictionary$pressure[pressure_index]
  if (pressure == "z_pre_vat_gdp") {
    dynamic_data <- retain_multi_city_provinces(
      analysis_panel[vat_pressure_eligible == TRUE]
    )
    cumulative_data <- retain_multi_city_provinces(
      cumulative_panel[vat_pressure_eligible == TRUE]
    )
    stopifnot(
      all(dynamic_data$pre_vat_years == 4L),
      all(cumulative_data$pre_vat_years == 4L)
    )
  } else {
    dynamic_data <- analysis_panel[is.finite(get(pressure))]
    cumulative_data <- cumulative_panel[is.finite(get(pressure))]
  }
  dynamic_data[, `:=`(
    so2_pressure = so2_dose * get(pressure),
    cod_pressure = cod_dose * get(pressure)
  )]
  dynamic_secondary_adjustment <- if (pressure == "z_pre_secondary") {
    ""
  } else {
    paste0(
      "i(year, z_pre_secondary, ref = ", config$reference_year, ") + "
    )
  }
  cumulative_secondary_adjustment <- if (pressure == "z_pre_secondary") {
    ""
  } else {
    " + z_pre_secondary"
  }

  for (index in seq_len(nrow(outcome_dictionary))) {
    outcome <- outcome_dictionary$outcome[index]
    estimator <- outcome_dictionary$estimator[index]

    dynamic_formula <- as.formula(paste0(
      outcome,
      " ~ i(year, so2_dose, ref = ", config$reference_year, ") + ",
      "i(year, cod_dose, ref = ", config$reference_year, ") + ",
      "i(year, ", pressure, ", ref = ", config$reference_year, ") + ",
      "i(year, so2_pressure, ref = ", config$reference_year, ") + ",
      "i(year, cod_pressure, ref = ", config$reference_year, ") + ",
      dynamic_secondary_adjustment,
      "i(year, z_pre_log_gdp_per_capita, ref = ", config$reference_year, ") ",
      "| city_code4 + province^year"
    ))
    dynamic_name <- paste(
      "heterogeneity_dynamic", outcome, pressure, sep = "__"
    )
    dynamic_model <- fit_outcome(
      dynamic_data, outcome, estimator, dynamic_formula, ~city_code4
    )
    stopifnot(nobs(dynamic_model) == nrow(dynamic_data))
    models[[dynamic_name]] <- dynamic_model
    saveRDS(dynamic_model, file.path(model_dir, paste0(dynamic_name, ".rds")))
    model_registry[[dynamic_name]] <- data.table(
      model = dynamic_name,
      design = "within_plan_pressure_heterogeneity",
      outcome = outcome,
      estimator = estimator,
      sample = "primary_common_sample",
      pressure = pressure,
      observations = nobs(dynamic_model),
      cities = uniqueN(dynamic_data$city_code4),
      provinces = uniqueN(dynamic_data$province),
      formula = paste(deparse(dynamic_formula), collapse = " ")
    )

    inference_specs <- list(
      city_cluster = list(vcov = ~city_code4, n = uniqueN(dynamic_data$city_code4)),
      province_cluster = list(vcov = ~province, n = uniqueN(dynamic_data$province))
    )
    for (inference_name in names(inference_specs)) {
      inference <- inference_specs[[inference_name]]
      coefficients <- tidy_fixest(
        dynamic_model, inference$vcov, inference_name, inference$n
      )[
        grepl("year::(2008|2009|2010):(so2_pressure|cod_pressure)", term)
      ]
      coefficients[, `:=`(
        model = dynamic_name,
        design = "within_plan_pressure_heterogeneity",
        outcome = outcome,
        outcome_label = outcome_dictionary$label[index],
        family = outcome_dictionary$family[index],
        estimator = estimator,
        pressure = pressure,
        pressure_label = pressure_dictionary$label[pressure_index],
        pressure_status = pressure_dictionary$status[pressure_index],
        year = as.integer(sub("year::([0-9]{4}):.*", "\\1", term)),
        target = fifelse(grepl("so2_pressure", term), "SO2", "COD")
      )]
      coefficients <- add_display_effect(coefficients, estimator)
      if (inference_name == "province_cluster") {
        coefficients <- merge(
          coefficients,
          wild_cluster_score_pvalues(
            dynamic_model, dynamic_data, coefficients$term,
            replications = config$wild_bootstrap_replications
          ),
          by = "term", all.x = TRUE, sort = FALSE
        )
      }
      heterogeneity_dynamic[[paste(
        dynamic_name, inference_name, sep = "__"
      )]] <- coefficients
    }

    cumulative_formula <- as.formula(paste0(
      outcome,
      " ~ so2_dose + cod_dose + ", pressure,
      " + so2_dose:", pressure,
      " + cod_dose:", pressure,
      " + z_pre_log_gdp_per_capita",
      cumulative_secondary_adjustment,
      " | province"
    ))
    cumulative_name <- paste(
      "heterogeneity_cumulative", outcome, pressure, sep = "__"
    )
    cumulative_model <- fit_outcome(
      cumulative_data, outcome, estimator, cumulative_formula, ~province
    )
    stopifnot(nobs(cumulative_model) == nrow(cumulative_data))
    models[[cumulative_name]] <- cumulative_model
    saveRDS(
      cumulative_model,
      file.path(model_dir, paste0(cumulative_name, ".rds"))
    )
    model_registry[[cumulative_name]] <- data.table(
      model = cumulative_name,
      design = "cumulative_pressure_heterogeneity",
      outcome = outcome,
      estimator = estimator,
      sample = "primary_common_sample",
      pressure = pressure,
      observations = nobs(cumulative_model),
      cities = nrow(cumulative_data),
      provinces = uniqueN(cumulative_data$province),
      formula = paste(deparse(cumulative_formula), collapse = " ")
    )

    inference_specs <- list(
      province_cluster = list(vcov = ~province, n = uniqueN(cumulative_data$province)),
      heteroskedastic_robust = list(vcov = "hetero", n = NA_integer_)
    )
    for (inference_name in names(inference_specs)) {
      inference <- inference_specs[[inference_name]]
      coefficients <- tidy_fixest(
        cumulative_model, inference$vcov, inference_name, inference$n
      )[
        grepl("^(so2_dose|cod_dose):", term)
      ]
      coefficients[, `:=`(
        model = cumulative_name,
        design = "cumulative_pressure_heterogeneity",
        outcome = outcome,
        outcome_label = outcome_dictionary$label[index],
        family = outcome_dictionary$family[index],
        estimator = estimator,
        pressure = pressure,
        pressure_label = pressure_dictionary$label[pressure_index],
        pressure_status = pressure_dictionary$status[pressure_index],
        target = fifelse(grepl("^so2_dose", term), "SO2", "COD")
      )]
      coefficients <- add_display_effect(coefficients, estimator)
      if (inference_name == "province_cluster") {
        coefficients <- merge(
          coefficients,
          wild_cluster_score_pvalues(
            cumulative_model, cumulative_data, coefficients$term,
            replications = config$wild_bootstrap_replications
          ),
          by = "term", all.x = TRUE, sort = FALSE
        )
      }
      heterogeneity_cumulative[[paste(
        cumulative_name, inference_name, sep = "__"
      )]] <- coefficients
    }
  }
}

heterogeneity_dynamic <- rbindlist(heterogeneity_dynamic, fill = TRUE)
heterogeneity_dynamic[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(pressure, inference)
]
heterogeneity_dynamic[inference == "province_cluster",
  p_value_wild_holm := p.adjust(p_value_wild_score, method = "holm"),
  by = pressure
]
heterogeneity_cumulative <- rbindlist(heterogeneity_cumulative, fill = TRUE)
heterogeneity_cumulative[, p_value_holm := p.adjust(p_value, method = "holm"),
  by = .(pressure, inference)
]
heterogeneity_cumulative[inference == "province_cluster",
  p_value_wild_holm := p.adjust(p_value_wild_score, method = "holm"),
  by = pressure
]

# 8. Build headline summaries and publication figures ----
headline_dynamic <- dynamic_coefficients[
  sample == "primary_common_sample" & inference == "city_cluster"
]
headline_cumulative <- cumulative_coefficients[
  sample == "primary_common_sample" & inference == "province_cluster"
]
headline_heterogeneity <- heterogeneity_dynamic[
  pressure == "z_pre_secondary" & inference == "city_cluster"
]

dynamic_scale_plot <- ggplot(
  headline_dynamic[family == "Scale"],
  aes(year, display_estimate, color = target, group = target)
) +
  geom_hline(yintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_errorbar(aes(ymin = display_conf_low, ymax = display_conf_high),
    width = 0.10
  ) +
  geom_line(linewidth = 0.65) +
  geom_point(size = 1.8) +
  facet_wrap(~outcome_label, scales = "free_y") +
  scale_x_continuous(breaks = 2008:2010) +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  theme_project() +
  labs(
    title = "Within-plan land-supply scale associations",
    subtitle = "Relative to 2007; one-unit target dose equals 10 percentage points",
    x = "Contract year",
    y = "Estimated difference from 2007 (%)",
    caption = paste(
      "City and province-year fixed effects; city-clustered 95% intervals.",
      "Provisional associations, not policy effects."
    )
  )

dynamic_share_plot <- ggplot(
  headline_dynamic[family != "Scale"],
  aes(year, display_estimate, color = target, group = target)
) +
  geom_hline(yintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_errorbar(aes(ymin = display_conf_low, ymax = display_conf_high),
    width = 0.10
  ) +
  geom_line(linewidth = 0.65) +
  geom_point(size = 1.7) +
  facet_wrap(~outcome_label, scales = "free_y", ncol = 2) +
  scale_x_continuous(breaks = 2008:2010) +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  theme_project(base_size = 12) +
  labs(
    title = "Within-plan land-supply composition associations",
    subtitle = "Relative to 2007; one-unit target dose equals 10 percentage points",
    x = "Contract year",
    y = "Estimated difference from 2007 (percentage points)",
    caption = paste(
      "City and province-year fixed effects; city-clustered 95% intervals.",
      "Completed contracts only."
    )
  )

cumulative_plot <- ggplot(
  headline_cumulative,
  aes(display_estimate, outcome_label, color = target)
) +
  geom_vline(xintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_errorbar(aes(xmin = display_conf_low, xmax = display_conf_high),
    orientation = "y", width = 0.18,
    position = position_dodge(width = 0.5)
  ) +
  geom_point(position = position_dodge(width = 0.5), size = 1.8) +
  facet_grid(display_unit ~ ., scales = "free", space = "free_y") +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  theme_project(base_size = 12) +
  labs(
    title = "Cumulative 2007-2010 land-contract associations",
    subtitle = "Joint SO2/COD model with province fixed effects",
    x = "Estimated association per 10-percentage-point target dose",
    y = NULL,
    caption = paste(
      paste0(
        "Province-clustered 95% intervals; ",
        uniqueN(cumulative_panel$province), " clusters."
      ),
      "Scale panels show percent; composition panels show percentage points."
    )
  )

figures <- list(
  dynamic_scale = dynamic_scale_plot,
  dynamic_composition = dynamic_share_plot,
  cumulative_associations = cumulative_plot
)
for (figure_name in names(figures)) {
  figure <- figures[[figure_name]]
  figure_height <- if (figure_name == "dynamic_composition") {
    10
  } else if (figure_name == "cumulative_associations") {
    8
  } else {
    6.5
  }
  for (extension in c("png", "pdf")) {
    ggsave(
      file.path(figure_dir, paste0(figure_name, ".", extension)),
      figure, width = 10, height = figure_height,
      dpi = 180, bg = "transparent"
    )
  }
  saveRDS(figure, file.path(figure_dir, paste0(figure_name, ".rds")))
}

# Build the headline table from adjusted coefficient results rather than raw
# model p-values. No conventional significance stars are used.
headline_cumulative_table <- copy(headline_cumulative)[, .(
  Outcome = outcome_label,
  Target = target,
  `Estimate (95% CI)` = sprintf(
    "%.3f [%.3f, %.3f]",
    display_estimate, display_conf_low, display_conf_high
  ),
  `Holm-adjusted p` = sprintf("%.4f", p_value_holm),
  `Webb score-bootstrap p` = sprintf("%.4f", p_value_wild_score),
  `Webb + Holm p` = sprintf("%.4f", p_value_wild_holm),
  Unit = display_unit
)]
headline_note <- paste0(
  "Joint SO2/COD models with province fixed effects; ",
  uniqueN(cumulative_panel$province),
  " province clusters. Holm family: 16 focal coefficients. Webb six-point ",
  "one-step score bootstrap with fixed analytic studentization: ",
  format(config$wild_bootstrap_replications, big.mark = ","),
  " replications. Completed contracts only; provisional associations, not ",
  "causal policy effects."
)
headline_table_object <- modelsummary::datasummary_df(
  headline_cumulative_table,
  title = "Provisional adjusted cumulative 2007-2010 land-contract associations",
  notes = headline_note,
  output = "tinytable"
)
for (table_extension in c("html", "tex")) {
  tinytable::save_tt(
    headline_table_object,
    output = file.path(
      table_dir, paste0("cumulative_models.", table_extension)
    ),
    overwrite = TRUE
  )
}

# 9. Export tables, models, provenance, and decision ----
model_registry <- rbindlist(model_registry, fill = TRUE)
setorder(model_registry, design, outcome, sample, pressure)

result_decision <- data.table(
  dimension = c(
    "data_object", "time_design", "listing_universe", "price_outcomes",
    "geography", "causal_authorization"
  ),
  status = c(
    "PROVISIONAL", "WITHIN_PLAN_ONLY", "NOT_OBSERVED", "EXCLUDED",
    "OPEN", "NO"
  ),
  interpretation = c(
    "City-year aggregates remain provisional pending the open audit gates.",
    "2008-2010 coefficients are changes relative to 2007, already inside the plan.",
    "The source contains completed contracts, not all listing announcements.",
    "Price and revenue variables are excluded because source units are undocumented.",
    "Exact-code matches are used; historical code/name reconciliation remains open.",
    "All reported estimates are descriptive associations, not regulation effects."
  )
)

measurement_warnings <- data.table(
  issue = c(
    "left-censored pre-period", "completed-contract selection",
    "geography", "land categories", "area units", "multiple testing"
  ),
  status = c("BLOCKING", "BLOCKING", "OPEN", "OPEN", "OPEN", "ADDRESSED"),
  implication = c(
    "No 2006 DiD or total 11th-FYP effect is estimated.",
    "Results cannot distinguish listing choices from transaction success.",
    "Use exact-code matches only; do not extrapolate to unmatched or changed units.",
    "Purpose and supply classifications are provisional string dictionaries.",
    "PPML area coefficients are scale-free, but source area units remain undocumented.",
    "Holm corrections are reported within each prespecified design family."
  )
)

input_info <- file.info(required_inputs)
input_manifest <- data.table(
  input = names(required_inputs),
  path = required_inputs,
  bytes = input_info$size,
  modified = format(input_info$mtime, "%Y-%m-%dT%H:%M:%S%z"),
  sha256 = vapply(required_inputs, sha256_file, character(1))
)
input_manifest[, input := c(
  "land_city_year", "land_audit_decision", "socioeconomic_panel",
  "raw_socioeconomic", "estimation_script"
)]

export_table("input_manifest", input_manifest)
export_table("sample_summary", sample_summary)
export_table("selection_diagnostics", selection_diagnostics)
export_table("outcome_dictionary", outcome_dictionary)
export_table("outcome_summary_by_year", outcome_summary)
export_table("pressure_dictionary", pressure_dictionary)
export_table("pressure_summary", pressure_summary)
export_table("model_registry", model_registry)
export_table("dynamic_coefficients", dynamic_coefficients)
export_table("cumulative_coefficients", cumulative_coefficients)
export_table("heterogeneity_dynamic_coefficients", heterogeneity_dynamic)
export_table("heterogeneity_cumulative_coefficients", heterogeneity_cumulative)
export_table("headline_dynamic", headline_dynamic)
export_table("headline_cumulative", headline_cumulative)
export_table("headline_cumulative_adjusted_table", headline_cumulative_table)
export_table("headline_heterogeneity", headline_heterogeneity)
export_table("result_decision", result_decision)
export_table("measurement_warnings", measurement_warnings)

saveRDS(analysis_panel, file.path(output_dir, "analysis_panel.rds"))
saveRDS(cumulative_panel, file.path(output_dir, "cumulative_panel.rds"))
saveRDS(models, file.path(model_dir, "all_models.rds"))
saveRDS(list(
  dynamic = dynamic_coefficients,
  cumulative = cumulative_coefficients,
  heterogeneity_dynamic = heterogeneity_dynamic,
  heterogeneity_cumulative = heterogeneity_cumulative,
  headline_dynamic = headline_dynamic,
  headline_cumulative = headline_cumulative,
  headline_heterogeneity = headline_heterogeneity
), file.path(output_dir, "coefficient_bundle.rds"))

expected_model_files <- paste0(names(models), ".rds")
run_manifest <- list(
  config = config,
  inputs = input_manifest,
  analysis_rows = nrow(analysis_panel),
  analysis_cities = uniqueN(analysis_panel$city_code4),
  cumulative_rows = nrow(cumulative_panel),
  model_count = length(models),
  expected_model_files = sort(c(expected_model_files, "all_models.rds")),
  table_files = sort(list.files(table_dir)),
  figure_files = sort(list.files(figure_dir)),
  causal_authorization = "NO",
  completed_contracts_only = TRUE,
  price_outcomes_included = FALSE
)
saveRDS(run_manifest, file.path(output_dir, "run_manifest.rds"))
writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

message(
  "Provisional land estimates complete: ", nrow(analysis_panel),
  " city-years, ", uniqueN(analysis_panel$city_code4), " cities, ",
  length(models), " models; causal authorization: NO."
)
