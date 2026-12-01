# ============================================================
# Prefecture SO2/COD provisional outcome estimates
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Estimate static and event-study responses to jointly assigned
#          11th FYP SO2/COD target doses after the preflight support gate.
# Inputs: output/prefecture_so2_cod/preflight/analysis_panel.rds
#         output/prefecture_so2_cod/preflight/tables/*.csv
# Outputs: output/prefecture_so2_cod/estimates/{models,tables,figures}
# ============================================================

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
  library(modelsummary)
})

set.seed(42)
options(stringsAsFactors = FALSE)

preflight_dir <- file.path("output", "prefecture_so2_cod", "preflight")
output_dir <- file.path("output", "prefecture_so2_cod", "estimates")
model_dir <- file.path(output_dir, "models")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
invisible(lapply(c(output_dir, model_dir, table_dir, figure_dir), dir.create,
  recursive = TRUE, showWarnings = FALSE
))

analysis_path <- file.path(preflight_dir, "analysis_panel.rds")
decision_path <- file.path(preflight_dir, "tables", "preflight_decision.csv")
leverage_path <- file.path(preflight_dir, "tables", "city_target_leverage.csv")
stopifnot(file.exists(analysis_path), file.exists(decision_path), file.exists(leverage_path))

decision <- fread(decision_path)
stopifnot(
  nrow(decision) == 1L,
  decision$decision == "CONDITIONAL",
  decision$support_gate == "PASS",
  decision$provisional_estimation_authorized == TRUE
)

panel <- as.data.table(readRDS(analysis_path))
leverage <- fread(leverage_path)
stopifnot(
  !anyDuplicated(panel[, .(city_code_2005, year)]),
  identical(sort(unique(panel$year)), 2001:2010),
  all(panel$post_11fyp == as.integer(panel$year >= 2006L))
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

# 1. Estimation samples ----
outcome_dictionary <- data.table(
  outcome = c(
    "ln_real_gdp_index",
    "gdp_growth",
    "secondary_share",
    "tertiary_share",
    "secondary_employment_share",
    "tertiary_employment_share"
  ),
  label = c(
    "Log real GDP index",
    "Real GDP growth",
    "Secondary-sector GDP share",
    "Tertiary-sector GDP share",
    "Secondary-sector employment share",
    "Tertiary-sector employment share"
  ),
  unit = c(
    "log points",
    "percentage points per year",
    "percentage points",
    "percentage points",
    "percentage points",
    "percentage points"
  ),
  sample_rule = c(
    "complete_growth_chain_sensitivity",
    "observed_unbalanced",
    rep("observed_unbalanced", 4)
  ),
  interpretation = c(
    "Real activity index chained from reported comparable-price growth; full-chain sensitivity sample.",
    "Annual comparable-price growth; avoids selecting on complete post-policy chains.",
    rep(
      "Composition outcome only; cannot distinguish sector expansion from contraction elsewhere.",
      4
    )
  )
)
export_table("outcome_dictionary", outcome_dictionary)
export_table("composition_limitations", data.table(
  status = "OPEN",
  limitation = paste(
    "The supplied panel has sector GDP and employment shares but no consistent",
    "real sector value-added levels or total-employment counts. Share estimates",
    "are composition diagnostics, not evidence of absolute activity reallocation."
  )
))

panel[, core_covariates :=
  complete_targets & baseline_complete &
  is.finite(so2_dose) & is.finite(cod_dose)]

sample_rows <- list()
sample_data <- list()
missingness_rows <- list()

city_doses <- unique(panel[core_covariates == TRUE, .(
  city_code_2005, so2_dose, cod_dose
)])
city_doses[, so2_quartile := cut(
  so2_dose,
  breaks = unique(quantile(so2_dose, seq(0, 1, 0.25), type = 7)),
  include.lowest = TRUE,
  labels = FALSE
)]
city_doses[, cod_quartile := cut(
  cod_dose,
  breaks = unique(quantile(cod_dose, seq(0, 1, 0.25), type = 7)),
  include.lowest = TRUE,
  labels = FALSE
)]
panel <- merge(panel, city_doses, by = c("city_code_2005", "so2_dose", "cod_dose"),
  all.x = TRUE, sort = FALSE
)
for (i in seq_len(nrow(outcome_dictionary))) {
  outcome <- outcome_dictionary$outcome[i]
  sample_rule <- outcome_dictionary$sample_rule[i]
  eligible_year <- if (outcome == "gdp_growth") panel$year >= 2002L else rep(TRUE, nrow(panel))
  diagnostic_rows <- panel[core_covariates == TRUE & eligible_year]
  missingness_rows[[outcome]] <- diagnostic_rows[, .(
    rows = .N,
    cities = uniqueN(city_code_2005),
    observed_rows = sum(is.finite(get(outcome))),
    observed_share = mean(is.finite(get(outcome)))
  ), by = .(post_11fyp, so2_quartile, cod_quartile)]
  missingness_rows[[outcome]][, outcome := outcome]
  setcolorder(missingness_rows[[outcome]], "outcome")

  d <- diagnostic_rows[is.finite(get(outcome))]
  if (sample_rule == "complete_growth_chain_sensitivity") {
    d <- d[growth_chain_complete == TRUE]
  }
  stopifnot(
    !anyDuplicated(d[, .(city_code_2005, year)]),
    d[, all(.N >= 2L), by = city_code_2005][, V1]
  )
  sample_data[[outcome]] <- d
  sample_rows[[outcome]] <- data.table(
    outcome,
    observations = nrow(d),
    cities = uniqueN(d$city_code_2005),
    provinces = uniqueN(d$province),
    boundary_flagged_cities = uniqueN(d[boundary_flag == TRUE, city_code_2005]),
    minimum_years_per_city = d[, min(.N), by = city_code_2005][, min(V1)],
    maximum_years_per_city = d[, max(.N), by = city_code_2005][, max(V1)],
    sample_rule = sample_rule
  )
}
sample_summary <- rbindlist(sample_rows)
export_table("estimation_samples", sample_summary)
export_table("outcome_missingness_by_target_quartile", rbindlist(missingness_rows))

# 2. Static models ----
control_terms <- paste(
  "i(year, baseline_log_gdp_per_capita, ref = 2005)",
  "+ i(year, baseline_secondary_share, ref = 2005)"
)
fixed_effects <- "city_code_2005 + province^year"
static_specifications <- list(
  so2_only = paste("so2_dose:post_11fyp +", control_terms),
  cod_only = paste("cod_dose:post_11fyp +", control_terms),
  joint = paste("so2_dose:post_11fyp + cod_dose:post_11fyp +", control_terms),
  joint_no_controls = "so2_dose:post_11fyp + cod_dose:post_11fyp"
)

fit_static <- function(data, outcome, rhs) {
  formula <- as.formula(paste0(outcome, " ~ ", rhs, " | ", fixed_effects))
  feols(
    formula,
    data = data,
    cluster = ~city_code_2005,
    warn = TRUE,
    notes = FALSE
  )
}

extract_target_terms <- function(model, vcov_formula, inference, cluster_count, metadata) {
  result <- as.data.table(coeftable(model, vcov = vcov_formula), keep.rownames = "term")
  setnames(result,
    old = c("Estimate", "Std. Error", "t value", "Pr(>|t|)"),
    new = c("estimate", "std_error", "statistic", "p_value")
  )
  result <- result[term %in% c(
    "post_11fyp:so2_dose", "post_11fyp:cod_dose",
    "so2_dose:post_11fyp", "cod_dose:post_11fyp"
  )]
  result[, `:=`(
    target = fifelse(grepl("so2", term), "SO2", "COD"),
    conf_low = estimate - qt(0.975, df = cluster_count - 1L) * std_error,
    conf_high = estimate + qt(0.975, df = cluster_count - 1L) * std_error,
    inference = inference,
    clusters = cluster_count,
    ci_method = "cluster_t_G_minus_1"
  )]
  for (name in names(metadata)) result[, (name) := metadata[[name]]]
  result[]
}

static_coefficients <- list()
for (outcome in outcome_dictionary$outcome) {
  d <- sample_data[[outcome]]
  for (specification in names(static_specifications)) {
    model_name <- paste("static", outcome, specification, sep = "__")
    model <- fit_static(d, outcome, static_specifications[[specification]])
    models[[model_name]] <- model
    saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))
    metadata <- list(
      model = model_name,
      outcome = outcome,
      specification = specification,
      sample = "full_provisional",
      observations = nobs(model),
      cities = uniqueN(d$city_code_2005)
    )
    static_coefficients[[paste0(model_name, "__city")]] <-
      extract_target_terms(
        model, ~city_code_2005, "cluster_city",
        uniqueN(d$city_code_2005), metadata
      )
    static_coefficients[[paste0(model_name, "__province")]] <-
      extract_target_terms(
        model, ~province, "cluster_province",
        uniqueN(d$province), metadata
      )
  }
}
static_coefficients <- rbindlist(static_coefficients, fill = TRUE)

pre_policy_sd <- rbindlist(lapply(outcome_dictionary$outcome, function(outcome) {
  d <- sample_data[[outcome]][year <= 2005L]
  data.table(outcome, pre_policy_outcome_sd = sd(d[[outcome]], na.rm = TRUE))
}))
static_coefficients <- merge(static_coefficients, pre_policy_sd, by = "outcome", all.x = TRUE)
static_coefficients[, standardized_estimate := estimate / pre_policy_outcome_sd]
static_coefficients[, p_value_holm := NA_real_]
static_coefficients[
  specification == "joint",
  p_value_holm := p.adjust(p_value, method = "holm"),
  by = inference
]
export_table("static_coefficients", static_coefficients)

# Identical-row SO2-only, COD-only, and joint tables for each outcome.
coefficient_map <- c(
  "post_11fyp:so2_dose" = "SO2 target x Post",
  "so2_dose:post_11fyp" = "SO2 target x Post",
  "post_11fyp:cod_dose" = "COD target x Post",
  "cod_dose:post_11fyp" = "COD target x Post"
)
for (outcome in outcome_dictionary$outcome) {
  selected <- models[paste("static", outcome, c("so2_only", "cod_only", "joint"), sep = "__")]
  names(selected) <- c("SO2 only", "COD only", "Joint")
  title <- outcome_dictionary$label[outcome_dictionary$outcome == outcome]
  for (extension in c("html", "tex")) {
    table_path <- file.path(table_dir, paste0("static_", outcome, ".", extension))
    if (file.exists(table_path)) stopifnot(file.remove(table_path))
    modelsummary(
      selected,
      output = table_path,
      coef_map = coefficient_map,
      vcov = ~city_code_2005,
      stars = TRUE,
      gof_omit = "IC|Log|F|RMSE|Std.Errors",
      title = paste0(title, ": continuous target estimates")
    )
  }
}

# 3. Joint event studies ----
event_models <- list()
event_coefficients <- list()
pretrend_tests <- list()

joint_wald <- function(model, terms, vcov_formula, cluster_count, test_name, target) {
  coefficients <- coef(model)
  keep <- intersect(terms, names(coefficients))
  if (length(keep) == 0L) {
    return(data.table(
      test = test_name, target, restrictions = 0L,
      statistic = NA_real_, numerator_df = NA_integer_,
      denominator_df = cluster_count - 1L, p_value = NA_real_
    ))
  }
  variance <- vcov(model, vcov = vcov_formula)[keep, keep, drop = FALSE]
  inverse <- tryCatch(solve(variance), error = function(e) MASS::ginv(variance))
  wald_chisq <- as.numeric(t(coefficients[keep]) %*% inverse %*% coefficients[keep])
  statistic <- wald_chisq / length(keep)
  data.table(
    test = test_name,
    target,
    restrictions = length(keep),
    statistic,
    numerator_df = length(keep),
    denominator_df = cluster_count - 1L,
    p_value = pf(
      statistic,
      df1 = length(keep), df2 = cluster_count - 1L,
      lower.tail = FALSE
    ),
    test_method = "cluster_F_G_minus_1"
  )
}

inference_specs <- list(
  cluster_city = list(vcov = ~city_code_2005, cluster = "city_code_2005"),
  cluster_province = list(vcov = ~province, cluster = "province")
)

for (outcome in outcome_dictionary$outcome) {
  full_data <- sample_data[[outcome]]
  leverage_sample <- if (outcome == "ln_real_gdp_index") {
    "real_gdp_balanced"
  } else {
    "target_matched"
  }
  top_leverage_city <- leverage[
    sample == leverage_sample
  ][order(-leverage_share), city_code_2005][1]
  variants <- list(
    full_provisional = full_data,
    boundary_flags_excluded = full_data[boundary_flag == FALSE],
    top_leverage_city_excluded = full_data[city_code_2005 != top_leverage_city]
  )
  formula <- as.formula(paste0(
    outcome,
    " ~ i(year, so2_dose, ref = 2005) + ",
    "i(year, cod_dose, ref = 2005) + ",
    control_terms,
    " | ", fixed_effects
  ))
  for (variant in names(variants)) {
    d <- variants[[variant]]
    model_name <- paste("event", outcome, variant, sep = "__")
    model <- feols(
      formula,
      data = d,
      cluster = ~city_code_2005,
      warn = TRUE,
      notes = FALSE
    )
    models[[model_name]] <- model
    event_models[[model_name]] <- model
    saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))

    coefficient_names <- names(coef(model))
    so2_leads <- coefficient_names[
      grepl("year::200[1-4]:so2_dose", coefficient_names)
    ]
    cod_leads <- coefficient_names[
      grepl("year::200[1-4]:cod_dose", coefficient_names)
    ]

    for (inference in names(inference_specs)) {
      inference_spec <- inference_specs[[inference]]
      cluster_count <- uniqueN(d[[inference_spec$cluster]])
      coefficient_table <- as.data.table(
        coeftable(model, vcov = inference_spec$vcov),
        keep.rownames = "term"
      )
      setnames(coefficient_table,
        old = c("Estimate", "Std. Error", "t value", "Pr(>|t|)"),
        new = c("estimate", "std_error", "statistic", "p_value")
      )
      coefficient_table <- coefficient_table[
        grepl("year::[0-9]{4}:(so2_dose|cod_dose)", term)
      ]
      critical_value <- qt(0.975, df = cluster_count - 1L)
      coefficient_table[, `:=`(
        outcome = outcome,
        sample = variant,
        inference = inference,
        clusters = cluster_count,
        ci_method = "cluster_t_G_minus_1",
        year = as.integer(sub("year::([0-9]{4}):.*", "\\1", term)),
        target = fifelse(grepl("so2_dose", term), "SO2", "COD"),
        conf_low = estimate - critical_value * std_error,
        conf_high = estimate + critical_value * std_error,
        observations = nobs(model),
        cities = uniqueN(d$city_code_2005)
      )]
      reference_rows <- data.table(
        term = c("reference_2005_so2", "reference_2005_cod"),
        estimate = 0, std_error = 0, statistic = NA_real_, p_value = NA_real_,
        outcome = outcome, sample = variant, inference = inference,
        clusters = cluster_count, ci_method = "reference",
        year = 2005L, target = c("SO2", "COD"),
        conf_low = 0, conf_high = 0,
        observations = nobs(model), cities = uniqueN(d$city_code_2005)
      )
      event_key <- paste(outcome, variant, inference, sep = "__")
      event_coefficients[[event_key]] <- rbind(
        coefficient_table, reference_rows, fill = TRUE
      )

      tests <- rbindlist(list(
        joint_wald(
          model, so2_leads, inference_spec$vcov, cluster_count,
          "target-specific leads", "SO2"
        ),
        joint_wald(
          model, cod_leads, inference_spec$vcov, cluster_count,
          "target-specific leads", "COD"
        ),
        joint_wald(
          model, c(so2_leads, cod_leads), inference_spec$vcov, cluster_count,
          "joint leads", "SO2+COD"
        )
      ))
      tests[, `:=`(
        outcome = outcome,
        sample = variant,
        inference = inference,
        clusters = cluster_count,
        excluded_top_leverage_city = if (
          variant == "top_leverage_city_excluded"
        ) top_leverage_city else NA_integer_
      )]
      pretrend_tests[[event_key]] <- tests
    }
  }
}

event_coefficients <- rbindlist(event_coefficients, fill = TRUE)
pretrend_tests <- rbindlist(pretrend_tests, fill = TRUE)
export_table("event_coefficients", event_coefficients)
export_table("pretrend_tests", pretrend_tests)

save_event_plot <- function(plot_data, sample_name, filename_stem) {
  plot_data <- merge(
    plot_data,
    outcome_dictionary[, .(outcome, outcome_label = label)],
    by = "outcome", all.x = TRUE
  )
  plot <- ggplot(plot_data, aes(
    x = year, y = estimate, color = target, fill = target
  )) +
    geom_hline(yintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
    geom_vline(xintercept = 2005.5, color = "#7f8c8d", linetype = "dashed") +
    geom_ribbon(aes(ymin = conf_low, ymax = conf_high), alpha = 0.12, color = NA) +
    geom_line(linewidth = 0.7) +
    geom_point(size = 1.7) +
    facet_wrap(~outcome_label, scales = "free_y", ncol = 2) +
    scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
    scale_fill_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
    scale_x_continuous(breaks = 2001:2010) +
    theme_project() +
    labs(
      title = "Prefecture outcomes and continuous 11th FYP targets",
      subtitle = paste0(
        "Joint event studies; 2005 reference; city-clustered 95% intervals; ",
        sample_name
      ),
      x = NULL,
      y = "Effect per 10 percentage-point tighter target",
      caption = paste(
        "City and province-year fixed effects; baseline GDP per capita and",
        "secondary share interacted with year. Provisional estimates."
      )
    )
  for (extension in c("png", "pdf")) {
    ggsave(
      file.path(figure_dir, paste0(filename_stem, ".", extension)),
      plot, width = 12, height = 11, dpi = 180, bg = "transparent"
    )
  }
  saveRDS(plot, file.path(figure_dir, paste0(filename_stem, ".rds")))
  plot
}

event_plot <- save_event_plot(
  event_coefficients[
    sample == "full_provisional" & inference == "cluster_city"
  ],
  "full provisional sample", "joint_event_studies"
)
boundary_event_plot <- save_event_plot(
  event_coefficients[
    sample == "boundary_flags_excluded" & inference == "cluster_city"
  ],
  "boundary flags excluded", "joint_event_studies_boundary_clean"
)
leverage_event_plot <- save_event_plot(
  event_coefficients[
    sample == "top_leverage_city_excluded" & inference == "cluster_city"
  ],
  "top leverage city excluded", "joint_event_studies_no_top_leverage"
)

# 4. Boundary and leverage robustness ----
robustness_models <- list()
robustness_coefficients <- list()
for (outcome in outcome_dictionary$outcome) {
  full_data <- sample_data[[outcome]]
  leverage_sample <- if (outcome == "ln_real_gdp_index") {
    "real_gdp_balanced"
  } else {
    "target_matched"
  }
  top_leverage_city <- leverage[
    sample == leverage_sample
  ][order(-leverage_share), city_code_2005][1]
  variants <- list(
    full_provisional = full_data,
    boundary_flags_excluded = full_data[boundary_flag == FALSE],
    top_leverage_city_excluded = full_data[city_code_2005 != top_leverage_city]
  )
  for (variant in names(variants)) {
    d <- variants[[variant]]
    model_name <- paste("robustness", outcome, variant, sep = "__")
    model <- fit_static(d, outcome, static_specifications[["joint"]])
    robustness_models[[model_name]] <- model
    models[[model_name]] <- model
    saveRDS(model, file.path(model_dir, paste0(model_name, ".rds")))
    metadata <- list(
      model = model_name,
      outcome = outcome,
      specification = "joint",
      sample = variant,
      observations = nobs(model),
      cities = uniqueN(d$city_code_2005),
      excluded_top_leverage_city = if (variant == "top_leverage_city_excluded") {
        top_leverage_city
      } else {
        NA_integer_
      }
    )
    robustness_coefficients[[paste0(model_name, "__city")]] <-
      extract_target_terms(
        model, ~city_code_2005, "cluster_city",
        uniqueN(d$city_code_2005), metadata
      )
    robustness_coefficients[[paste0(model_name, "__province")]] <-
      extract_target_terms(
        model, ~province, "cluster_province",
        uniqueN(d$province), metadata
      )
  }
}
robustness_coefficients <- rbindlist(robustness_coefficients, fill = TRUE)
export_table("robustness_coefficients", robustness_coefficients)

# 5. Static coefficient figure and serialization ----
static_plot_data <- static_coefficients[
  inference == "cluster_city" & specification == "joint"
]
static_plot_data <- merge(
  static_plot_data,
  outcome_dictionary[, .(outcome, outcome_label = label)],
  by = "outcome", all.x = TRUE
)
static_plot <- ggplot(static_plot_data, aes(
  x = estimate, y = target, color = target
)) +
  geom_vline(xintercept = 0, color = "#7f8c8d", linewidth = 0.35) +
  geom_errorbar(
    aes(xmin = conf_low, xmax = conf_high),
    orientation = "y", width = 0.18
  ) +
  geom_point(size = 2.3) +
  facet_wrap(~outcome_label, scales = "free_x", ncol = 2) +
  scale_color_manual(values = c(SO2 = "#1a4f8a", COD = "#c0392b")) +
  theme_project() +
  labs(
    title = "Average 2006-2010 prefecture responses",
    subtitle = "Joint continuous-dose model; city-clustered 95% intervals",
    x = "Effect per 10 percentage-point tighter target",
    y = NULL,
    caption = "Provisional: fixed-boundary and source-provenance review remains open."
  )
for (extension in c("png", "pdf")) {
  ggsave(
    file.path(figure_dir, paste0("joint_static_coefficients.", extension)),
    static_plot, width = 11, height = 8, dpi = 180, bg = "transparent"
  )
}
saveRDS(static_plot, file.path(figure_dir, "joint_static_coefficients.rds"))

saveRDS(models, file.path(model_dir, "all_models.rds"))
saveRDS(list(
  tables = tables,
  outcome_dictionary = outcome_dictionary,
  sample_summary = sample_summary,
  model_names = names(models)
), file.path(output_dir, "estimate_bundle.rds"))
writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))

message(
  "Prefecture estimation complete: ", length(models),
  " models; results remain provisional pending source/boundary review."
)
