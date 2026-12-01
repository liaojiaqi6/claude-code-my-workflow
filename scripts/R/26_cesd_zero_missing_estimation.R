# Estimation companion for CESD pollutant-specific zeros-as-missing steps.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: verified restricted panel and design from script 25.
# Outputs: fingerprinted model records, exact samples, inference and results bundle.

# 1. Provenance and inference helpers ------------------------------------------
preparation <- readRDS(file.path(out_dir, "preparation.rds"))
stopifnot(identical(preparation$input_hashes,
  tools::md5sum(names(preparation$input_hashes))),
  identical(preparation$original_source_hashes,
    tools::md5sum(names(preparation$original_source_hashes))),
  identical(preparation$preparation_code,
    tools::md5sum("scripts/R/26_cesd_zero_missing_steps.R")),
  identical(preparation$panel_hash,
    tools::md5sum(file.path(out_dir, "analysis_panel.rds"))))
tables <- preparation$tables
panel <- as.data.table(readRDS(file.path(out_dir, "analysis_panel.rds")))
# Keep only model inputs in working copies; all original columns remain in the saved panel.
panel <- panel[, c("source_row", "firm_CESD", "year", "Post", "city", "cic2",
  "SO2Target", "CODTarget", definitions, outcomes$outcome), with = FALSE]
provenance <- list(inputs = preparation$input_hashes,
  panel = tools::md5sum(file.path(out_dir, "analysis_panel.rds")),
  code = tools::md5sum(c("scripts/R/26_cesd_zero_missing_steps.R",
    "scripts/R/26_cesd_zero_missing_estimation.R")),
  fixest = as.character(packageVersion("fixest")))

#' Test explicit zero-valued linear restrictions using the full clustered covariance.
#' @param coefficients Named coefficient vector.
#' @param covariance Coefficient covariance matrix.
#' @param restriction Named restriction matrix.
#' @param clusters Actual city-cluster count.
#' @return One-row finite-cluster F test.
test_restrictions <- function(coefficients, covariance, restriction, clusters) {
  stopifnot(identical(colnames(restriction), names(coefficients)), clusters > 1L)
  difference <- restriction %*% coefficients
  variance <- restriction %*% covariance %*% t(restriction)
  q <- nrow(restriction)
  stopifnot(qr(variance)$rank == q)
  statistic <- as.numeric(crossprod(difference, solve(variance, difference))) / q
  data.table(f_statistic = statistic, df_num = q, df_denom = clusters - 1L,
    p_value = pf(statistic, q, clusters - 1L, lower.tail = FALSE))
}

#' Construct the predeclared restrictions for the full six-term model.
#' @param terms Coefficients in fitted order.
#' @return Named list of zero-null restriction matrices.
make_restrictions <- function(terms) {
  identity <- diag(length(terms))
  dimnames(identity) <- list(terms, terms)
  cross <- identity[c("so2_C", "cod_S"), , drop = FALSE]
  equal <- rbind(identity["so2_B", ] - identity["so2_S", ],
    identity["cod_B", ] - identity["cod_C", ])
  list(all_SO2_zero = identity[c("so2_S", "so2_C", "so2_B"), , drop = FALSE],
    all_COD_zero = identity[c("cod_S", "cod_C", "cod_B"), , drop = FALSE],
    cross_exposure_zero = cross, both_equals_exclusive = equal,
    broad_two_term_restrictions = rbind(cross, equal))
}

#' Remove execution-frame captures without changing numerical fitted results.
#' @param object A fit component; formula environments need no external variables here.
#' @return Equivalent component with formulas bound only to base R.
strip_formula_environments <- function(object) {
  if (inherits(object, "formula")) {
    environment(object) <- baseenv()
  } else if (is.list(object)) {
    for (name in names(object)) object[[name]] <- strip_formula_environments(object[[name]])
  }
  object
}

#' Estimate or safely restore one model, recording actual estimation membership.
#' @param data Eligible finite-outcome observations, in source-row order.
#' @param terms Ordered regressors.
#' @param definition Industry definition label.
#' @param outcome Dependent variable name.
#' @param specification Model specification label.
#' @param estimator PPML or OLS.
#' @param step Research step number.
#' @param dynamic Whether this is the full-joint event study.
#' @return Model record, including saved fit, coefficients, support and provenance.
estimate_model <- function(data, terms, definition, outcome, specification,
                           estimator, step, dynamic = FALSE) {
  model_id <- paste(definition, outcome, specification, sep = "_")
  formula <- as.formula(paste(outcome, "~", paste(terms, collapse = " + "), "|", fe_string),
    env = baseenv())
  signature <- list(provenance = provenance, model_id = model_id,
    formula = deparse(formula), estimator = estimator, ssc = small_sample,
    target_scale = target_scale, policy_year = policy_year, reference_year = reference_year,
    source_rows = data$source_row)
  cached_file <- file.path(out_dir, "models", paste0(model_id, ".rds"))
  if ("--resume" %in% arguments && file.exists(cached_file)) {
    record <- readRDS(cached_file)
    if (!identical(record$signature, signature))
      stop("Cached model provenance differs: ", model_id, "; rerun without --resume.")
    return(record)
  }
  stopifnot(all(is.finite(data[[outcome]])),
    all(is.finite(as.matrix(data[, ..terms]))))
  if (estimator == "PPML") stopifnot(all(data[[outcome]] >= 0))
  fit_warnings <- character()
  fit <- withCallingHandlers({
    if (estimator == "PPML") fepois(formula, data = data, vcov = ~city,
      ssc = small_sample, glm.iter = 200, glm.tol = 1e-8, notes = FALSE,
      data.save = FALSE, mem.clean = FALSE) else
      feols(formula, data = data, vcov = ~city, ssc = small_sample,
        notes = FALSE, data.save = FALSE, mem.clean = FALSE)
  }, warning = function(w) {
    fit_warnings <<- c(fit_warnings, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  stopifnot(identical(names(coef(fit)), terms), all(is.finite(coef(fit))),
    all(is.finite(se(fit))), all(se(fit) > 0))
  if (estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
  actual <- data[obs(fit)]
  stopifnot(nrow(actual) == nobs(fit), !anyDuplicated(actual$source_row),
    setequal(unique(actual$group), unique(data$group)))
  clusters <- uniqueN(actual$city)
  estimates <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(estimates, c("term", "estimate", "std_error", "statistic", "p_value"))
  ci <- confint(fit)
  is_ppml <- estimator == "PPML"
  outcome_sd <- sd(actual[[outcome]])
  estimates[, `:=`(conf_low = ci[term, 1], conf_high = ci[term, 2],
    model_id = model_id, definition = definition, outcome = outcome,
    specification = specification, estimator = estimator, step = step, dynamic = dynamic)]
  estimates[, `:=`(pct_change = if (is_ppml) 100 * expm1(estimate) else NA_real_,
    pct_low = if (is_ppml) 100 * expm1(conf_low) else NA_real_,
    pct_high = if (is_ppml) 100 * expm1(conf_high) else NA_real_,
    standardized_effect = if (!is_ppml) estimate / outcome_sd else NA_real_)]
  gram <- fit$hessian
  normalized <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
  eigenvalues <- eigen(normalized, symmetric = TRUE, only.values = TRUE)$values
  stopifnot(all(is.finite(eigenvalues)), min(eigenvalues) > 1e-10)
  period_support <- actual[, .(pre = any(year < policy_year),
    post = any(year >= policy_year)), by = firm_CESD]
  model <- data.table(model_id = model_id, definition = definition, outcome = outcome,
    specification = specification, estimator = estimator, step = step, dynamic = dynamic,
    eligible_rows = nrow(data), nobs = nobs(fit), fe_removed_rows = nrow(data) - nobs(fit),
    firms = uniqueN(actual$firm_CESD), cities = clusters,
    firms_with_both_periods = sum(period_support$pre & period_support$post),
    pre_rows = sum(actual$year < policy_year), post_rows = sum(actual$year >= policy_year),
    first_year = min(actual$year), last_year = max(actual$year),
    zero_outcome_rows = sum(actual[[outcome]] == 0), terms = length(terms),
    rank = qr(normalized)$rank, condition = sqrt(max(eigenvalues) / min(eigenvalues)))
  support <- actual[, .(rows = .N, firms = uniqueN(firm_CESD), cities = uniqueN(city),
    pre_rows = sum(Post == 0L), post_rows = sum(Post == 1L)), by = group][,
      model_id := model_id]
  restrictions <- if (specification == "Full_six") make_restrictions(terms) else list()
  if (dynamic) {
    lead_terms <- terms[as.integer(sub(".*_y", "", terms)) < reference_year]
    identity <- diag(length(terms))
    dimnames(identity) <- list(terms, terms)
    restrictions <- list(overall_pretrend = identity[lead_terms, , drop = FALSE])
  }
  wald <- rbindlist(lapply(names(restrictions), function(test) {
    test_restrictions(coef(fit), vcov(fit), restrictions[[test]], clusters)[,
      `:=`(model_id = model_id, definition = definition, outcome = outcome, test = test)]
  }), fill = TRUE)
  # Save fixest's compact summary: coefficients/covariance stay intact; exact row
  # identities live separately because obs() is unavailable on a lean fixest object.
  saved_coefficients <- coef(fit)
  saved_covariance <- vcov(fit)
  stopifnot(identical(actual$source_row, data[obs(fit), source_row]))
  fit <- summary(fit, lean = TRUE)
  # A function-local call_env would serialize the entire data/record execution frame.
  fit <- strip_formula_environments(fit)
  fit$call_env <- baseenv()
  stopifnot(identical(coef(fit), saved_coefficients),
    identical(vcov(fit), saved_covariance), nobs(fit) == nrow(actual),
    isTRUE(all.equal(unname(coef(fit)[estimates$term]), estimates$estimate)))
  record <- list(signature = signature, fit = fit, coefficients = estimates,
    model = model, support = support, sample_rows = actual$source_row,
    covariance = vcov(fit), wald = wald, warnings = fit_warnings,
    storage = "Lean fixest summary; use sample_rows for exact observed membership")
  saveRDS(record, cached_file)
  record
}

# 2. Complete all predeclared models ------------------------------------------
records <- list()
message("Estimating 312 static models and four full-joint emission event studies.")
for (definition in definitions) {
  data <- copy(panel)
  data[, group := get(definition)]
  for (index in seq_len(nrow(paths))) data[, (paths$term[index]) :=
    get(paste0(paths$pollutant[index], "Target")) / target_scale * Post *
    as.integer(group == paths$group[index])]
  data[, `:=`(so2_broad = so2_S + so2_B, cod_broad = cod_C + cod_B)]
  for (outcome in outcomes$outcome) {
    estimator <- outcomes$estimator[match(outcome, outcomes$outcome)]
    finite_data <- data[is.finite(get(outcome))]
    for (specification in names(specs)) {
      spec <- specs[[specification]]
      selected <- finite_data[group %in% spec$groups]
      record <- estimate_model(selected, spec$terms, definition, outcome,
        specification, estimator, spec$step)
      id <- record$model$model_id
      # All full-population model changes must use identical actual rows.
      if (identical(spec$groups, all_groups) && specification != "SO2_broad") {
        comparison <- paste(definition, outcome, "SO2_broad", sep = "_")
        stopifnot(identical(record$sample_rows, records[[comparison]]$sample_rows))
      }
      if (endsWith(specification, "_joint")) {
        comparison <- paste(definition, outcome, sub("_joint$", "", specification), sep = "_")
        stopifnot(identical(record$sample_rows, records[[comparison]]$sample_rows))
      }
      record$fit <- NULL
      record$signature <- NULL
      records[[id]] <- record
    }
    fwrite(rbindlist(lapply(records, `[[`, "model")),
      file.path(out_dir, "tables", "progress.csv"))
    invisible(gc())
  }
  # Event regressors are target x group x year, without a Post multiplier.
  event_map <- paths[rep(seq_len(.N), each = length(analysis_years) - 1L)]
  event_map[, year := rep(setdiff(analysis_years, reference_year), times = nrow(paths))]
  event_map[, term := paste0(term, "_y", year)]
  for (index in seq_len(nrow(event_map))) data[, (event_map$term[index]) :=
    get(paste0(event_map$pollutant[index], "Target")) / target_scale *
    as.integer(group == event_map$group[index]) * as.integer(year == event_map$year[index])]
  for (outcome in c("cod_tons", "so2_tons")) {
    record <- estimate_model(data[is.finite(get(outcome))], event_map$term, definition,
      outcome, "Full_event", "PPML", 3L, dynamic = TRUE)
    comparison <- paste(definition, outcome, "Full_six", sep = "_")
    stopifnot(identical(record$sample_rows, records[[comparison]]$sample_rows))
    record$coefficients <- merge(record$coefficients, event_map, by = "term", all.x = TRUE)
    record$fit <- NULL
    record$signature <- NULL
    records[[record$model$model_id]] <- record
  }
  fwrite(rbindlist(lapply(records, `[[`, "model")),
    file.path(out_dir, "tables", "progress.csv"))
  rm(data, finite_data, selected, record)
  invisible(gc())
}

# 3. Save complete inference and exact membership ------------------------------
export_table("coefficients", rbindlist(lapply(records, `[[`, "coefficients"), fill = TRUE))
export_table("model_samples", rbindlist(lapply(records, `[[`, "model")))
export_table("estimated_group_support", rbindlist(lapply(records, `[[`, "support")))
wald <- rbindlist(lapply(records, `[[`, "wald"), fill = TRUE)
wald[, p_holm := p.adjust(p_value, "holm"), by = test]
export_table("wald_tests", wald[test != "overall_pretrend"])
export_table("primary_pretrends", wald[test == "overall_pretrend"])
full <- copy(tables$coefficients[specification == "Full_six"])
full[, family := fifelse(outcome %in% c("cod_tons", "so2_tons"),
  "Primary full-joint emission slopes (24)", "Secondary full-joint outcome slopes (120)")]
full[, p_holm := p.adjust(p_value, "holm"), by = family]
export_table("full_joint_coefficients", full)
export_table("model_warnings", rbindlist(lapply(names(records), function(id) {
  data.table(model_id = rep(id, length(records[[id]]$warnings)), warning = records[[id]]$warnings)
})))
stopifnot(nrow(tables$model_samples) == length(definitions) * nrow(outcomes) * length(specs) + 4L,
  tables$model_samples[dynamic == FALSE, .N] == 312L,
  tables$model_samples[dynamic == TRUE, .N] == 4L,
  full[outcome %in% c("cod_tons", "so2_tons"), .N] == 24L,
  full[!outcome %in% c("cod_tons", "so2_tons"), .N] == 120L,
  all(tables$model_samples$rank == tables$model_samples$terms),
  identical(provenance$inputs, tools::md5sum(names(provenance$inputs))),
  identical(preparation$panel_hash, tools::md5sum(file.path(out_dir, "analysis_panel.rds"))),
  identical(provenance$code, tools::md5sum(names(provenance$code))))
sample_rows <- lapply(records, `[[`, "sample_rows")
saveRDS(sample_rows, file.path(out_dir, "estimation_samples.rds"))
saveRDS(list(tables = tables, covariances = lapply(records, `[[`, "covariance"),
  definitions = definitions, outcomes = outcomes, specs = specs, paths = paths,
  target_scale = target_scale, fixed_effects = fe_string, small_sample = small_sample,
  analysis_years = analysis_years, policy_year = policy_year, reference_year = reference_year,
  input_hashes = preparation$input_hashes, provenance = provenance,
  original_source_hashes = preparation$original_source_hashes,
  session_info = sessionInfo()), file.path(out_dir, "results.rds"))
rm(records, panel, sample_rows)
invisible(gc())
