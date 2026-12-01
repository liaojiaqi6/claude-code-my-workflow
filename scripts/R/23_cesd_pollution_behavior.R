# CESD pollution outcomes under simultaneous city SO2 and COD targets.
# Author: project research workflow / Codex; date: 2026-10-22.
# Purpose: exploratory pollution behavior, preserving the six-term joint design.
# Inputs: CESD0110_raw.dta, Target_11FYP.dta, pollution.dta; project geography maps.
# Outputs: output/cesd_pollution_behavior/ (raw files and ASIF outputs unchanged).
# Options: --prepare-only; --models-only; --resume (reuse completed fits); --report-only.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(20261022)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4)
setFixest_nthreads(4)
out_dir <- file.path("output", "cesd_pollution_behavior")
invisible(lapply(file.path(out_dir, c("tables", "models", "figures")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
arguments <- commandArgs(trailingOnly = TRUE)
inputs <- c("Data/CESD0110_raw.dta", "Data/Target_11FYP.dta", "Data/pollution.dta")
mapping_files <- c("scripts/R/01_sample_prep.R", "scripts/R/geography_liuzhou_crosswalk.R")
analysis_years <- 2001:2009
definitions <- c("I1", "I3")
policy_year <- 2006L
reference_year <- 2005L
target_scale <- 10
fe_string <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
                    G.adj = TRUE, G.df = "min", t.df = "min")
paths <- data.table(term = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3), group = rep(c("S", "C", "B"), 2))

#' Save an aggregate table and retain it for the report bundle.
#' @param name Filename stem.
#' @param value Tabular object (no firm identifiers).
#' @return NULL invisibly.
export_table <- function(name, value) {
  tables[[name]] <<- as.data.table(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(NULL)
}

#' Read only literal mapping assignments from existing preparation code.
#' @param file Existing project script, not executed as a pipeline.
#' @param name Assignment name (city_recode or name_recode).
#' @return Named city map.
read_project_map <- function(file, name) {
  matches <- list()
  walk_expression <- function(node) {
    if (!is.call(node) && !is.expression(node)) return(invisible(NULL))
    if (is.call(node) && identical(node[[1]], as.name("<-")) &&
        identical(node[[2]], as.name(name))) matches[[length(matches) + 1L]] <<- node[[3]]
    for (child in as.list(node)) {
      if (missing(child)) next
      if (is.call(child) || is.expression(child)) walk_expression(child)
    }
    invisible(NULL)
  }
  walk_expression(parse(file, encoding = "UTF-8"))
  stopifnot(length(matches) == 1L,
    as.character(matches[[1]][[1]]) %in% c("c", "list"))
  unlist(eval(matches[[1]], envir = baseenv()))
}

#' Count an explicit sample stage.
#' @param data CESD rows.
#' @param stage Sample restriction label.
#' @return One-row audit table.
count_stage <- function(data, stage) {
  data.table(stage = stage, rows = nrow(data), firms = uniqueN(data$firm_CESD),
    cities = uniqueN(data$city[!is.na(data$city)]))
}

#' Summarize a finite nonnegative measurement by year.
#' @param x Numeric values; invalid observations are NA.
#' @return Named list of descriptive statistics.
summarize_measurement <- function(x) {
  x <- x[is.finite(x)]
  list(observed = length(x), zero = sum(x == 0),
    mean = if (length(x)) mean(x) else NA_real_,
    median = if (length(x)) median(x) else NA_real_,
    p99 = if (length(x)) as.numeric(quantile(x, .99)) else NA_real_,
    total = if (length(x)) sum(x) else NA_real_)
}

# 1. Build a distinct CESD panel; do not treat its IDs as ASIF IDs ---------------
if (!any(c("--models-only", "--report-only") %in% arguments)) {
  message("Preparing the CESD manufacturing stayer panel and validating city-target joins.")
  input_hashes <- tools::md5sum(c(inputs, mapping_files))
  tables <- list()
  panel <- as.data.table(zap_labels(read_dta(inputs[1])))
  panel[, `:=`(source_row = .I, cic2 = as.integer(cic2_code),
    city = as.integer(substr(region6, 1, 4)))]
  export_table("raw_annual_coverage", panel[, .(rows = .N, firms = uniqueN(firm_CESD)),
    by = year][order(year)])
  panel <- panel[year %in% analysis_years]
  stopifnot(!anyNA(panel$firm_CESD), all(nzchar(trimws(panel$firm_CESD))),
            !anyDuplicated(panel[, .(firm_CESD, year)]))
  flow <- list(count_stage(panel, "CESD 2001-2009: all sectors"))
  city_map <- read_project_map(mapping_files[1], "city_recode")
  name_map <- read_project_map(mapping_files[1], "name_recode")
  panel[city %in% c(1101L, 1102L), city := 1100L]
  panel[city %in% c(1201L, 1202L), city := 1200L]
  panel[city %in% c(3101L, 3102L), city := 3100L]
  panel[city %in% c(5001L, 5002L, 5003L), city := 5000L]
  panel[as.character(city) %in% names(city_map), city := city_map[as.character(city)]]
  source(mapping_files[2], local = TRUE, encoding = "UTF-8")
  county_map <- get_liuzhou_crosswalk()
  panel[substr(region6, 1, 4) == "4522",
    city := county_map$city_2005[match(region6, county_map$region_6)]]
  panel[is.na(city) & city_name %in% names(name_map), city := name_map[city_name]]
  panel[region6 %in% c("640321", "640322", "640421"), city := 6405L]
  for (province in c(11L, 12L, 31L, 50L)) panel[prov == province, city := province * 100L]
  panel[, invalid_assignment := is.na(city) | is.na(prov) | is.na(cic2) |
    city %/% 100L != prov | city %in% c(4290L, 4690L, 4523L, 5302L)]
  export_table("unresolved_geography", panel[invalid_assignment == TRUE,
    .(rows = .N), by = .(region6, city_name, prov, city)][order(-rows)])
  firm_flags <- panel[, .(invalid_assignment = any(invalid_assignment),
    industry_switch = uniqueN(cic2) > 1L, city_switch = uniqueN(city) > 1L),
    by = firm_CESD]
  export_table("assignment_switch_audit", firm_flags[, .(firms = .N),
    by = .(invalid_assignment, industry_switch, city_switch)])
  panel <- merge(panel, firm_flags[, .(firm_CESD, eligible_firm =
    !invalid_assignment & !industry_switch & !city_switch)], by = "firm_CESD")
  panel <- panel[eligible_firm == TRUE]
  flow[[2]] <- count_stage(panel, "Exclude whole firms with unresolved assignment or observed switches")
  industry <- as.data.table(zap_labels(read_dta(inputs[3])))
  stopifnot(!anyDuplicated(industry$cic2), all(industry$year == 2005))
  industry[, I1 := fcase(SO2_output_4 == 4 & COD_output_4 == 4, "B",
    SO2_output_4 == 4, "S", COD_output_4 == 4, "C", default = "N")]
  industry[, I3 := fcase(SO2_emis_4 == 4 & COD_emis_4 == 4, "B",
    SO2_emis_4 == 4, "S", COD_emis_4 == 4, "C", default = "N")]
  export_table("industry_definitions", industry[, .(cic2, cic2_name, I1, I3)])
  panel <- merge(panel, industry[, .(cic2, I1, I3)], by = "cic2")
  flow[[3]] <- count_stage(panel, "Known manufacturing industry classification")
  targets <- as.data.table(zap_labels(read_dta(inputs[2])))
  stopifnot(!anyDuplicated(targets$city))
  targets <- targets[, .(city, SO2Target = SO2_Target, CODTarget = COD_Target)]
  panel <- merge(panel, targets, by = "city", all.x = TRUE)
  export_table("unmatched_targets", panel[!is.finite(SO2Target) | !is.finite(CODTarget),
    .(rows = .N, firms = uniqueN(firm_CESD)), by = .(city, city_name)][order(-rows)])
  panel <- panel[is.finite(SO2Target) & is.finite(CODTarget)]
  flow[[4]] <- count_stage(panel, "Both continuous city targets observed")
  periods <- panel[, .(has_pre = any(year < policy_year),
    has_post = any(year >= policy_year), observed_years = uniqueN(year)), by = firm_CESD]
  export_table("firm_period_support", periods[, .(firms = .N),
    by = .(has_pre, has_post, observed_years)])
  panel <- merge(panel, periods, by = "firm_CESD")
  panel <- panel[has_pre & has_post]
  panel[, Post := as.integer(year >= policy_year)]
  flow[[5]] <- count_stage(panel, "Observed in at least one pre and one post year")
  export_table("sample_flow", rbindlist(flow))
  setorder(panel, source_row)
  stopifnot(!anyDuplicated(panel$source_row), all(panel$city %/% 100L == panel$prov),
    all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_CESD]$V1))

  # Missing/negative measurements stay missing; no outlier trimming or zero imputation.
  raw_measures <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov",
    "so2_remov", "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis",
    "water_use", "ww_cap", "desulfur_num", "desulfur_cap", "cod_remov_new")
  export_table("outcome_invalid_values", rbindlist(lapply(raw_measures, function(variable) {
    panel[, .(rows = .N, missing = sum(!is.finite(get(variable))),
      negative = sum(get(variable) < 0, na.rm = TRUE)), by = year][, variable := variable]
  })))
  for (variable in raw_measures) panel[!is.finite(get(variable)) | get(variable) < 0,
    (variable) := NA_real_]
  for (pollutant in c("cod", "so2")) {
    emitted <- panel[[paste0(pollutant, "_emis")]]
    removed <- panel[[paste0(pollutant, "_remov")]]
    generated <- panel[[paste0(pollutant, "_gen")]]
    panel[, (paste0(pollutant, "_tons")) := emitted / 1000]
    panel[, (paste0(pollutant, "_gen_tons")) := generated / 1000]
    panel[, (paste0("ln_", pollutant)) := log(fifelse(emitted > 0, emitted, NA_real_))]
    panel[, (paste0(pollutant, "_intensity")) := fifelse(output_CESD > 0,
      emitted / output_CESD, NA_real_)]
    panel[, (paste0("ln_", pollutant, "_intensity")) :=
      log(fifelse(emitted > 0 & output_CESD > 0, emitted / output_CESD, NA_real_))]
    valid_share <- is.finite(emitted) & is.finite(removed) & is.finite(generated) &
      generated > 0 & abs(generated - emitted - removed) <=
      .01 * pmax(generated, emitted + removed, 1) & removed <= generated
    panel[, (paste0(pollutant, "_removal_share")) :=
      fifelse(valid_share, removed / generated, NA_real_)]
  }
  panel[, `:=`(ww_facility = as.numeric(ww_num > 0),
    exhaust_facility = as.numeric(exhaust_num > 0))]
  descriptive_variables <- c("cod_tons", "so2_tons", "cod_gen_tons", "so2_gen_tons",
    "cod_intensity", "so2_intensity", "cod_removal_share", "so2_removal_share",
    "ww_facility", "exhaust_facility", "coal_use", "ww_emis", "water_use")
  export_table("annual_descriptives", rbindlist(lapply(c("Available stayer panel",
    "Balanced nine-year subset"), function(sample_label) {
    data <- if (sample_label == "Balanced nine-year subset")
      panel[observed_years == length(analysis_years)] else panel
    rbindlist(lapply(descriptive_variables, function(variable) {
      data[, summarize_measurement(get(variable)), by = year][,
        `:=`(variable = variable, sample = sample_label)]
    }))
  })))
  export_table("annual_panel_support", panel[, .(rows = .N, firms = uniqueN(firm_CESD),
    balanced_rows = sum(observed_years == length(analysis_years)), cities = uniqueN(city)),
    by = year][order(year)])
  export_table("group_year_support", rbindlist(lapply(definitions, function(definition) {
    panel[, .(rows = .N, firms = uniqueN(firm_CESD), cities = uniqueN(city)),
      by = .(year, group = get(definition))][, definition := definition]
  })))
  export_table("group_baseline_behavior", rbindlist(lapply(definitions, function(definition) {
    panel[year < policy_year, .(rows = .N, cod_positive = mean(cod_emis > 0, na.rm = TRUE),
      so2_positive = mean(so2_emis > 0, na.rm = TRUE),
      cod_mean_tons = mean(cod_tons, na.rm = TRUE),
      so2_mean_tons = mean(so2_tons, na.rm = TRUE)), by = .(group = get(definition))][,
        definition := definition]
  })))
  saveRDS(panel, file.path(out_dir, "cesd_stayer_panel.rds"))
  saveRDS(list(tables = tables, input_hashes = input_hashes, city_map = city_map,
    name_map = name_map, analysis_years = analysis_years), file.path(out_dir, "preparation.rds"))
  rm(panel)
  invisible(gc())
}
if ("--prepare-only" %in% arguments) quit(save = "no", status = 0)

# 2. Estimation and inference --------------------------------------------------
if (!"--report-only" %in% arguments) {
  message("Estimating six-term CESD models and joint emission event studies.")
  preparation <- readRDS(file.path(out_dir, "preparation.rds"))
  stopifnot(identical(preparation$input_hashes,
    tools::md5sum(names(preparation$input_hashes))))
  tables <- preparation$tables
  panel <- as.data.table(readRDS(file.path(out_dir, "cesd_stayer_panel.rds")))
  cache_provenance <- list(inputs = preparation$input_hashes,
    panel = tools::md5sum(file.path(out_dir, "cesd_stayer_panel.rds")),
    code = tools::md5sum(file.path("scripts", "R", "23_cesd_pollution_behavior.R")),
    fixest_version = as.character(packageVersion("fixest")))
  outcomes <- data.table(
    outcome = c("cod_tons", "so2_tons", "cod_gen_tons", "so2_gen_tons", "ln_cod",
      "ln_so2", "ln_cod_intensity", "ln_so2_intensity", "cod_removal_share",
      "so2_removal_share", "ww_facility", "exhaust_facility"),
    estimator = c(rep("PPML", 4), rep("OLS", 8)),
    label = c("COD emitted (tonnes; zeros retained)", "SO2 emitted (tonnes; zeros retained)",
      "COD generated (tonnes; zeros retained)", "SO2 generated (tonnes; zeros retained)",
      "Log COD emitted, positive observations", "Log SO2 emitted, positive observations",
      "Log COD / current-price output, positive observations",
      "Log SO2 / current-price output, positive observations",
      "COD removed / generated", "SO2 removed / generated",
      "Any wastewater-treatment facility", "Any exhaust-treatment facility (not SO2-specific)"))
  export_table("outcome_definitions", outcomes)
  coefficient_rows <- model_rows <- sample_rows <- covariances <- summaries <- list()
  previous_checkpoint <- if ("--resume" %in% arguments &&
    file.exists(file.path(out_dir, "checkpoint.rds")))
    readRDS(file.path(out_dir, "checkpoint.rds")) else NULL
  pretrend_rows <- event_rows <- warnings <- list()
  for (definition in definitions) {
    data <- copy(panel)
    data[, group := get(definition)]
    for (index in seq_len(nrow(paths))) {
      data[, (paths$term[index]) := get(paste0(paths$pollutant[index], "Target")) /
        target_scale * Post * as.integer(group == paths$group[index])]
    }
    for (outcome in outcomes$outcome) {
      estimator <- outcomes$estimator[match(outcome, outcomes$outcome)]
      is_ppml <- estimator == "PPML"
      for (dynamic in c(FALSE, if (outcome %in% c("cod_tons", "so2_tons")) TRUE)) {
        model_id <- paste(definition, outcome, if (dynamic) "event" else "static", sep = "_")
        estimation <- copy(data[is.finite(get(outcome))])
        term_map <- copy(paths)
        if (dynamic) {
          term_map <- paths[rep(seq_len(.N), each = length(analysis_years) - 1L)]
          term_map[, year := rep(setdiff(analysis_years, reference_year), times = nrow(paths))]
          term_map[, term := paste0(term, "_y", year)]
          for (index in seq_len(nrow(term_map))) estimation[, (term_map$term[index]) :=
            get(paste0(term_map$pollutant[index], "Target")) / target_scale *
            as.integer(group == term_map$group[index]) *
            as.integer(year == term_map$year[index])]
        }
        formula <- as.formula(paste(outcome, "~", paste(term_map$term, collapse = " + "),
                                    "|", fe_string))
        fit_warnings <- character()
        cached_file <- file.path(out_dir, "models", paste0(model_id, ".rds"))
        cache_signature <- list(provenance = cache_provenance, model_id = model_id,
          formula = deparse(formula), estimator = estimator, ssc = small_sample,
          target_scale = target_scale, policy_year = policy_year, reference_year = reference_year)
        if ("--resume" %in% arguments && file.exists(cached_file)) {
          fit <- readRDS(cached_file)
          if (!identical(attr(fit, "cesd_cache_signature"), cache_signature))
            stop("Cached fit provenance differs or is absent: ", model_id,
              ". Rerun --models-only without --resume; report-only remains available.")
          fit_warnings <- previous_checkpoint$warnings[[model_id]]
        } else fit <- withCallingHandlers({
          if (estimator == "PPML") fepois(formula, data = estimation, vcov = ~city,
            ssc = small_sample, glm.iter = 200, glm.tol = 1e-8, notes = FALSE,
            data.save = FALSE, mem.clean = TRUE) else
            feols(formula, data = estimation, vcov = ~city, ssc = small_sample,
              notes = FALSE, data.save = FALSE, mem.clean = TRUE)
        }, warning = function(w) {
          fit_warnings <<- c(fit_warnings, conditionMessage(w))
          invokeRestart("muffleWarning")
        })
        attr(fit, "cesd_cache_signature") <- cache_signature
        if (estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
        stopifnot(setequal(names(coef(fit)), term_map$term))
        actual <- estimation[obs(fit)]
        stopifnot(nrow(actual) == nobs(fit), !anyDuplicated(actual$source_row),
          setequal(unique(actual$group), c("N", "S", "C", "B")))
        clusters <- uniqueN(actual$city)
        coefficient <- as.data.table(coeftable(fit), keep.rownames = "term")
        setnames(coefficient, c("term", "estimate", "std_error", "statistic", "p_value"))
        intervals <- confint(fit)
        coefficient[, `:=`(conf_low = intervals[term, 1], conf_high = intervals[term, 2],
          definition = definition, outcome = outcome, estimator = estimator,
          model_id = model_id, dynamic = dynamic)]
        coefficient <- merge(coefficient, term_map, by = "term", all.x = TRUE)
        coefficient[, `:=`(pct_change = if (is_ppml) 100 * expm1(estimate)
          else NA_real_, pct_low = if (is_ppml) 100 * expm1(conf_low)
          else NA_real_, pct_high = if (is_ppml) 100 * expm1(conf_high)
          else NA_real_)]
        coefficient_rows[[model_id]] <- coefficient
        gram <- fit$hessian
        normalized <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
        eigenvalues <- eigen(normalized, symmetric = TRUE, only.values = TRUE)$values
        stopifnot(all(is.finite(eigenvalues)), min(eigenvalues) > 1e-10)
        model_rows[[model_id]] <- data.table(model_id = model_id, definition = definition,
          outcome = outcome, estimator = estimator, dynamic = dynamic,
          nobs = nobs(fit), firms = uniqueN(actual$firm_CESD), cities = clusters,
          first_year = min(actual$year), last_year = max(actual$year),
          eligible_rows = nrow(estimation), fe_removed_rows = nrow(estimation) - nobs(fit),
          zero_rows = sum(actual[[outcome]] == 0),
          pre_rows = sum(actual$year < policy_year), post_rows = sum(actual$year >= policy_year),
          outcome_sd = sd(actual[[outcome]]), terms = nrow(term_map),
          rank = qr(normalized)$rank, condition = sqrt(max(eigenvalues) / min(eigenvalues)))
        outcome_sd <- sd(actual[[outcome]])
        coefficient[, standardized_effect := if (!is_ppml)
          estimate / outcome_sd else NA_real_]
        coefficient_rows[[model_id]] <- coefficient
        sample_rows[[model_id]] <- actual$source_row
        covariances[[model_id]] <- vcov(fit)
        tidy <- data.frame(term = coefficient$term, estimate = coefficient$estimate,
          std.error = coefficient$std_error, statistic = coefficient$statistic,
          p.value = coefficient$p_value, conf.low = coefficient$conf_low,
          conf.high = coefficient$conf_high)
        summaries[[model_id]] <- structure(list(tidy = tidy,
          glance = data.frame(nobs = nobs(fit))), class = "modelsummary_list")
        warnings[[model_id]] <- fit_warnings
        if (dynamic) {
          pre_terms <- term_map[year < reference_year, term]
          b <- coef(fit)[pre_terms]
          v <- vcov(fit)[pre_terms, pre_terms, drop = FALSE]
          statistic <- as.numeric(crossprod(b, solve(v, b))) / length(b)
          pretrend_rows[[model_id]] <- data.table(model_id = model_id,
            definition = definition, outcome = outcome, restrictions = length(b),
            f_statistic = statistic, df_denom = clusters - 1L,
            p_value = pf(statistic, length(b), clusters - 1L, lower.tail = FALSE),
            static_rows_identical = identical(actual$source_row,
              sample_rows[[paste(definition, outcome, "static", sep = "_")]]))
        }
        saveRDS(fit, file.path(out_dir, "models", paste0(model_id, ".rds")))
        # Each completed fit is recoverable; no rerun of previous models for report edits.
        saveRDS(list(coefficients = coefficient_rows, models = model_rows,
          pretrends = pretrend_rows, warnings = warnings), file.path(out_dir, "checkpoint.rds"))
        rm(fit, actual, estimation)
      }
    }
    rm(data)
    invisible(gc())
  }
  export_table("coefficients", rbindlist(coefficient_rows, fill = TRUE))
  export_table("model_samples", rbindlist(model_rows))
  pretrends <- rbindlist(pretrend_rows)
  pretrends[, p_holm := p.adjust(p_value, method = "holm")]
  export_table("primary_pretrends", pretrends)
  export_table("model_warnings", rbindlist(lapply(names(warnings), function(id) {
    data.table(model_id = rep(id, length(warnings[[id]])), warning = warnings[[id]])
  })))
  saveRDS(sample_rows, file.path(out_dir, "estimation_samples.rds"))
  saveRDS(list(tables = tables, covariances = covariances, model_summaries = summaries,
    input_hashes = preparation$input_hashes, outcomes = outcomes, definitions = definitions,
    paths = paths, target_scale = target_scale, fixed_effects = fe_string,
    small_sample = small_sample, analysis_years = analysis_years,
    policy_year = policy_year, reference_year = reference_year), file.path(out_dir, "results.rds"))
  writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
}

# 3. Reports use only saved estimates ------------------------------------------
source(file.path("scripts", "R", "23_cesd_pollution_report.R"), local = TRUE)
