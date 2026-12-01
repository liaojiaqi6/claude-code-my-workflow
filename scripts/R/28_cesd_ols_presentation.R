# CESD OLS presentation: static model ladder and complete joint event studies.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: verified script-26 panel and OLS records; original inputs stay read-only.
# Outputs: output/cesd_ols_presentation/{models,tables}, results.rds and audit files.
# Options: --prepare-only, --resume. Run from the repository root.

# 0. Setup and fixed design ---------------------------------------------------
library(data.table)
library(fixest)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
setFixest_nthreads(1L)
arguments <- commandArgs(trailingOnly = TRUE)
out_dir <- "output/cesd_ols_presentation"
invisible(lapply(file.path(out_dir, c("models", "tables")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
panel_file <- "output/cesd_zero_missing_steps/analysis_panel.rds"
prior_file <- "output/cesd_zero_missing_steps/results.rds"
prior <- readRDS(prior_file)
prep <- readRDS("output/cesd_zero_missing_steps/preparation.rds")
stopifnot(identical(prep$panel_hash, tools::md5sum(panel_file)),
  identical(prep$input_hashes, tools::md5sum(names(prep$input_hashes))),
  identical(prep$original_source_hashes, tools::md5sum(names(prep$original_source_hashes))),
  identical(prep$preparation_code, tools::md5sum("scripts/R/26_cesd_zero_missing_steps.R")),
  identical(prior$provenance$code, tools::md5sum(names(prior$provenance$code))))
definitions <- prior$definitions
analysis_years <- prior$analysis_years
policy_year <- prior$policy_year
reference_year <- prior$reference_year
target_scale <- prior$target_scale
fe_string <- prior$fixed_effects
small_sample <- prior$small_sample
paths <- copy(prior$paths)
six_terms <- paths$term
four_terms <- c("so2_S", "so2_B", "cod_C", "cod_B")
spec_names <- c("SO2_broad", "COD_broad", "Both_broad", "SO2_drop_C", "COD_drop_S",
  "SO2_exclusive", "COD_exclusive", "SO2_exclusive_joint", "COD_exclusive_joint", "Full_six")
specs <- prior$specs[spec_names]
specs$Full_four <- list(step = 3L, groups = c("S", "C", "B", "N"), terms = four_terms)
stopifnot(identical(definitions, c("I1", "I3")), target_scale == 10,
  policy_year == 2006L, reference_year == 2005L,
  identical(fe_string, "city^year + cic2^year + city^cic2"))
outcomes <- data.table(
  outcome = c("ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
    "ln_cod_generated", "ln_so2_generated", "cod_removal_share", "so2_removal_share",
    "ww_facility", "exhaust_facility"),
  label = c("Log COD emitted", "Log SO2 emitted", "Log COD intensity", "Log SO2 intensity",
    "Log COD generated", "Log SO2 generated", "COD removal share", "SO2 removal share",
    "Wastewater facility", "Exhaust facility"),
  domain = rep(c("emissions_intensity", "generation_removal", "facilities"), c(4, 4, 2)),
  estimator = "OLS", display_scale = c(rep(1, 6), rep(100, 4)),
  unit = c(rep("log points", 6), rep("percentage points", 4)))
existing_outcomes <- setdiff(outcomes$outcome, c("ln_cod_generated", "ln_so2_generated"))
legacy_files <- paste0("output/cesd_zero_missing_steps/models/",
  as.vector(outer(definitions, as.vector(outer(existing_outcomes, spec_names, paste,
    sep = "_")), paste, sep = "_")), ".rds")
protected_hashes <- tools::md5sum(c(panel_file, prior_file, legacy_files))
provenance <- list(inputs = protected_hashes,
  code = tools::md5sum("scripts/R/28_cesd_ols_presentation.R"),
  fixest = as.character(packageVersion("fixest")))

# 1. Outcome construction and diagnostics ------------------------------------
panel <- as.data.table(readRDS(panel_file))
setorder(panel, source_row)
for (pollutant in c("cod", "so2")) {
  generated <- panel[[paste0(pollutant, "_gen_tons")]]
  # Plain logs intentionally exclude nonpositive generation; never use log(1+y).
  panel[, (paste0("ln_", pollutant, "_generated")) :=
    log(fifelse(is.finite(generated) & generated > 0, generated, NA_real_))]
}
stopifnot(!anyDuplicated(panel$source_row),
  !anyDuplicated(panel[, .(firm_CESD, year)]), nrow(panel) == 318926L,
  all(panel$cod_tons[is.finite(panel$cod_tons)] > 0),
  all(panel$so2_tons[is.finite(panel$so2_tons)] > 0),
  all(panel$Post == as.integer(panel$year >= policy_year)),
  all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_CESD]$V1))
diagnostics <- rbindlist(lapply(outcomes$outcome, function(variable) {
  x <- panel[[variable]]
  finite <- is.finite(x)
  data.table(outcome = variable, base_rows = nrow(panel), available_rows = sum(finite),
    missing_rows = sum(!finite), zero_rows = sum(x[finite] == 0),
    firms = uniqueN(panel$firm_CESD[finite]), mean = mean(x[finite]), sd = sd(x[finite]),
    p01 = quantile(x[finite], .01), median = median(x[finite]), p99 = quantile(x[finite], .99))
}))
generation_audit <- rbindlist(lapply(c("cod", "so2"), function(pollutant) {
  x <- panel[[paste0(pollutant, "_gen_tons")]]
  data.table(pollutant, positive = sum(is.finite(x) & x > 0),
    zeros_excluded_from_log = sum(is.finite(x) & x == 0),
    negative_or_missing = sum(!is.finite(x) | x < 0))
}))
tables <- list(outcome_definitions = outcomes, diagnostics = diagnostics,
  generation_audit = generation_audit)
for (name in names(tables)) fwrite(tables[[name]], file.path(out_dir, "tables", paste0(name, ".csv")))
saveRDS(tables, file.path(out_dir, "diagnostics.rds"))
message("CESD OLS design fixed: ten outcomes; 2005 reference; unchanged target and sample rules.")
print(diagnostics[, .(outcome, available_rows, missing_rows, zero_rows)])
if ("--prepare-only" %in% arguments) quit(save = "no", status = 0)
panel <- panel[, unique(c("source_row", "firm_CESD", "year", "Post", "city", "cic2",
  "SO2Target", "CODTarget", definitions, outcomes$outcome)), with = FALSE]

# 2. Reusable estimation and inference helpers --------------------------------
#' Remove execution environments from saved compact fits.
#' @param object A fit or nested component.
#' @return Equivalent object with safe formula environments.
strip_environments <- function(object) {
  if (inherits(object, "formula")) environment(object) <- baseenv() else
    if (is.list(object)) for (name in names(object))
      object[[name]] <- strip_environments(object[[name]])
  object
}

#' Estimate one OLS model or reuse a fully verified static OLS record.
#' @param data Finite-outcome eligible rows, ordered by source_row.
#' @param terms Exact interaction terms.
#' @param definition I1 or I3.
#' @param outcome Outcome name.
#' @param specification Named model specification.
#' @param dynamic Whether year interactions replace Post interactions.
#' @return Compact model record, covariance and exact estimation rows.
estimate_model <- function(data, terms, definition, outcome, specification, dynamic = FALSE) {
  id <- paste(definition, outcome, specification, sep = "_")
  formula <- as.formula(paste(outcome, "~", paste(terms, collapse = "+"), "|", fe_string),
    env = baseenv())
  signature <- list(provenance = provenance, formula = deparse(formula), terms = terms,
    ssc = small_sample, source_rows = data$source_row, dynamic = dynamic)
  destination <- file.path(out_dir, "models", paste0(id, ".rds"))
  if ("--resume" %in% arguments && file.exists(destination)) {
    record <- readRDS(destination)
    stopifnot(identical(record$signature, signature))
    return(record)
  }
  reused <- !dynamic && outcome %in% existing_outcomes && specification != "Full_four"
  captured <- character()
  if (reused) {
    legacy <- readRDS(file.path("output/cesd_zero_missing_steps/models", paste0(id, ".rds")))
    stopifnot(legacy$model$estimator == "OLS", identical(legacy$signature$source_rows,
      data$source_row), identical(legacy$signature$ssc, small_sample),
      identical(legacy$signature$target_scale, target_scale),
      identical(names(coef(legacy$fit)), terms),
      identical(as.character(formula(legacy$fit)), as.character(formula)))
    fit <- legacy$fit
    sample_rows <- legacy$sample_rows
    captured <- legacy$warnings
  } else {
    fit <- withCallingHandlers(feols(formula, data = data, vcov = ~city,
      ssc = small_sample, notes = FALSE, data.save = FALSE, mem.clean = FALSE),
      warning = function(w) {
        captured <<- c(captured, conditionMessage(w))
        invokeRestart("muffleWarning")
      })
    sample_rows <- data$source_row[obs(fit)]
  }
  stopifnot(identical(names(coef(fit)), terms), all(is.finite(coef(fit))),
    all(is.finite(se(fit))), all(se(fit) > 0), length(sample_rows) == nobs(fit),
    !anyDuplicated(sample_rows), all(sample_rows %in% data$source_row))
  actual <- data[match(sample_rows, source_row)]
  co <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(co, c("term", "estimate", "std_error", "statistic", "p_value"))
  ci <- confint(fit)
  co[, `:=`(conf_low = ci[term, 1], conf_high = ci[term, 2], definition = definition,
    outcome = outcome, specification = specification, dynamic = dynamic,
    model_id = id, estimator = "OLS", standardized_effect = estimate / sd(actual[[outcome]]))]
  co[, path := sub("_y[0-9]+$", "", term)]
  if (dynamic) co[, year := as.integer(sub(".*_y", "", term))] else
    co[, year := NA_integer_]
  model <- data.table(model_id = id, definition = definition, outcome = outcome,
    specification = specification, dynamic = dynamic, reused_static = reused,
    nobs = nobs(fit), firms = uniqueN(actual$firm_CESD), cities = uniqueN(actual$city),
    eligible_rows = nrow(data), fe_removed_rows = nrow(data) - nobs(fit),
    first_year = min(actual$year), last_year = max(actual$year),
    pre_rows = sum(actual$year < policy_year), post_rows = sum(actual$year >= policy_year),
    within_r2 = as.numeric(fitstat(fit, "wr2")$wr2))
  covariance <- vcov(fit)
  fit <- strip_environments(summary(fit, lean = TRUE))
  fit$call_env <- baseenv()
  record <- list(signature = signature, coefficients = co, model = model,
    sample_rows = sample_rows, covariance = covariance, fit = fit, warnings = captured)
  saveRDS(record, destination)
  record
}

#' City-clustered finite-cluster Wald F test for linear restrictions.
#' @param record Model record.
#' @param restriction Matrix whose columns match coefficient order.
#' @param test A fixed hypothesis identifier.
#' @return One-row test with degrees of freedom and p-value.
test_restriction <- function(record, restriction, test) {
  b <- record$coefficients$estimate
  v <- record$covariance[record$coefficients$term, record$coefficients$term, drop = FALSE]
  delta <- restriction %*% b
  variance <- restriction %*% v %*% t(restriction)
  q <- nrow(restriction)
  scaled <- variance / outer(sqrt(diag(variance)), sqrt(diag(variance)))
  stopifnot(qr(scaled)$rank == q, record$model$cities > q)
  f <- as.numeric(crossprod(delta, solve(variance, delta))) / q
  data.table(definition = record$model$definition, outcome = record$model$outcome,
    test = test, f_statistic = f, df_num = q, df_denom = record$model$cities - 1L,
    p_value = pf(f, q, record$model$cities - 1L, lower.tail = FALSE))
}

# 3. Complete static and event models -----------------------------------------
records <- list()
validation <- list()
wald <- list()
for (definition_name in definitions) {
  data <- copy(panel)
  data[, group := get(definition_name)]
  for (i in seq_len(nrow(paths))) data[, (paths$term[i]) :=
    get(paste0(paths$pollutant[i], "Target")) / target_scale * Post *
      as.integer(group == paths$group[i])]
  data[, `:=`(so2_broad = so2_S + so2_B, cod_broad = cod_C + cod_B)]
  event_map <- paths[rep(seq_len(.N), each = length(analysis_years) - 1L)]
  event_map[, year := rep(setdiff(analysis_years, reference_year), times = nrow(paths))]
  event_map[, path := term]
  event_map[, term := paste0(path, "_y", year)]
  for (i in seq_len(nrow(event_map))) data[, (event_map$term[i]) :=
    get(paste0(event_map$pollutant[i], "Target")) / target_scale *
      as.integer(group == event_map$group[i]) * as.integer(year == event_map$year[i])]
  for (outcome_name in outcomes$outcome) {
    finite_data <- data[is.finite(get(outcome_name))]
    for (specification_name in names(specs)) {
      spec <- specs[[specification_name]]
      record <- estimate_model(finite_data[group %in% spec$groups], spec$terms,
        definition_name, outcome_name, specification_name)
      record$fit <- record$signature <- NULL
      records[[record$model$model_id]] <- record
    }
    prefix <- paste(definition_name, outcome_name, sep = "_")
    full <- records[[paste0(prefix, "_Full_six")]]
    for (specification_name in c("COD_broad", "Both_broad", "Full_six", "Full_four")) {
      stopifnot(identical(records[[paste0(prefix, "_SO2_broad")]]$sample_rows,
        records[[paste0(prefix, "_", specification_name)]]$sample_rows))
    }
    for (arm in c("SO2", "COD")) stopifnot(identical(
      records[[paste0(prefix, "_", arm, "_exclusive")]]$sample_rows,
      records[[paste0(prefix, "_", arm, "_exclusive_joint")]]$sample_rows))
    identity <- diag(length(six_terms))
    dimnames(identity) <- list(six_terms, six_terms)
    cross <- identity[c("so2_C", "cod_S"), , drop = FALSE]
    pooled <- rbind(cross, identity["so2_S", ] - identity["so2_B", ],
      identity["cod_C", ] - identity["cod_B", ])
    wald[[paste0(prefix, "_static")]] <- test_restriction(full, cross, "Static_cross_zero")
    wald[[paste0(prefix, "_pooled")]] <- test_restriction(full, pooled, "Pooled_restrictions")
    for (type in c("Six", "Four")) {
      terms <- event_map[path %in% if (type == "Six") six_terms else four_terms, term]
      record <- estimate_model(finite_data, terms, definition_name, outcome_name,
        if (type == "Six") "Full_event" else "Four_event", dynamic = TRUE)
      stopifnot(identical(record$sample_rows, full$sample_rows))
      identity <- diag(length(terms))
      dimnames(identity) <- list(terms, terms)
      lead <- record$coefficients$year < reference_year
      wald[[paste0(prefix, type, "_pre")]] <- test_restriction(record,
        identity[lead, , drop = FALSE], paste0(type, "_all_leads"))
      if (type == "Six") {
        retained <- record$coefficients$path %in% four_terms
        wald[[paste0(prefix, "_kept")]] <- test_restriction(record,
          identity[lead & retained, , drop = FALSE], "Six_retained_leads")
        wald[[paste0(prefix, "_dynamic")]] <- test_restriction(record,
          identity[!retained, , drop = FALSE], "Dynamic_cross_zero")
      }
      record$fit <- record$signature <- NULL
      records[[record$model$model_id]] <- record
    }
    validation[[prefix]] <- data.table(definition = definition_name, outcome = outcome_name,
      pooled_rows_identical = TRUE, exclusive_rows_identical = TRUE,
      six_four_rows_identical = TRUE, static_event_rows_identical = TRUE)
    fwrite(rbindlist(lapply(records, `[[`, "model")),
      file.path(out_dir, "tables", "progress.csv"))
    invisible(gc())
  }
  rm(data, finite_data)
  invisible(gc())
}

# 4. Complete inference, regression tables and input verification --------------
coefficients <- rbindlist(lapply(records, `[[`, "coefficients"))
model_samples <- rbindlist(lapply(records, `[[`, "model"))
tests <- rbindlist(wald)
tests[, p_holm := p.adjust(p_value, "holm"), by = test]
coefficients[, p_holm := NA_real_]
coefficients[specification %in% c("Full_six", "Full_four"),
  p_holm := p.adjust(p_value, "holm"), by = specification]
tables$coefficients <- coefficients
tables$model_samples <- model_samples
tables$wald_tests <- tests
tables$validation <- rbindlist(validation)
tables$warnings <- rbindlist(lapply(records, function(record) {
  data.table(model_id = rep(record$model$model_id, length(record$warnings)),
    warning = record$warnings)
}))
stopifnot(nrow(model_samples) == 260L, sum(model_samples$dynamic) == 40L,
  sum(model_samples$reused_static) == 160L,
  coefficients[specification == "Full_six", .N] == 120L,
  coefficients[specification == "Full_four", .N] == 80L,
  nrow(tests) == 120L, identical(protected_hashes, tools::md5sum(names(protected_hashes))))
for (name in names(tables)) fwrite(tables[[name]], file.path(out_dir, "tables", paste0(name, ".csv")))
saveRDS(list(tables = tables, outcomes = outcomes, specs = specs, definitions = definitions,
  paths = paths, fixed_effects = fe_string, small_sample = small_sample,
  target_scale = target_scale, policy_year = policy_year, reference_year = reference_year,
  provenance = provenance, model_paths = file.path(out_dir, "models", paste0(names(records), ".rds")),
  multiplicity = list(static_six = 120L, static_four = 80L, each_joint_test = 20L)),
  file.path(out_dir, "results.rds"))
saveRDS(sessionInfo(), file.path(out_dir, "session_info.rds"))
message("Completed: 160 verified static records reused; 100 OLS models fitted; old outputs unchanged.")
