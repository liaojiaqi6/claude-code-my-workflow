# Estimate imposed four-term models; retain six-term benchmarks read-only.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: dataset_name and fixed design from the script-27 driver.
# Outputs: one dataset's model records, coefficient comparisons and inference.

# 1. Validate the fixed inputs and legacy actual-row contracts -----------------
out_dir <- file.path(root_dir, dataset_name)
invisible(lapply(file.path(out_dir, c("models", "tables")), dir.create,
  recursive = TRUE, showWarnings = FALSE))
if (dataset_name == "CESD") {
  cfg <- list(dataset = dataset_name, panel = "output/cesd_zero_missing_steps/analysis_panel.rds",
    static = "output/cesd_zero_missing_steps/results.rds",
    event = "output/cesd_zero_missing_steps/results.rds", firm_column = "firm_CESD")
  prior <- readRDS(cfg$static)
  prior_event <- prior
  outcomes <- copy(prior$outcomes)
  event_outcomes <- c("cod_tons", "so2_tons")
  source_hashes <- c(prior$input_hashes, prior$original_source_hashes,
    prior$provenance$panel, prior$provenance$code)
  static_samples <- event_samples <- NULL
  benchmark_files <- file.path("output/cesd_zero_missing_steps/models",
    c(outer(definitions, paste0(outcomes$outcome, "_Full_six"), paste, sep = "_"),
      outer(definitions, paste0(event_outcomes, "_Full_event"), paste, sep = "_")))
  benchmark_files <- paste0(benchmark_files, ".rds")
  stopifnot(identical(prior$small_sample, small_sample), nrow(outcomes) == 12L)
} else {
  cfg <- list(dataset = dataset_name, panel = "output/stable_firm_benchmarks/stayer_sample.rds",
    static = "output/industry_ladder_joint/results.rds",
    event = "output/joint_event_pretrends/results.rds", firm_column = "firm_id",
    static_samples = "output/industry_ladder_joint/estimation_samples.rds",
    event_samples = "output/joint_event_pretrends/estimation_samples.rds")
  prior <- readRDS(cfg$static)
  prior_event <- readRDS(cfg$event)
  outcomes <- data.table(outcome = prior$outcomes, estimator = "OLS",
    label = unname(prior$outcome_labels[prior$outcomes]))
  event_outcomes <- outcomes$outcome
  source_hashes <- c(prior$input_hashes, prior$source_hashes,
    prior_event$input_hashes, prior_event$source_hashes)
  static_samples <- readRDS(cfg$static_samples)$sample_rows
  static_samples <- static_samples[endsWith(names(static_samples), "_Full_six")]
  event_samples <- readRDS(cfg$event_samples)$sample_rows
  benchmark_files <- unlist(prior$model_paths[endsWith(names(prior$model_paths), "_Full_six")])
  stopifnot(identical(prior$ssc, small_sample), identical(prior_event$ssc, small_sample),
    nrow(outcomes) == 5L, prior_event$reference_year == reference_year)
}
hash_groups <- split(unname(source_hashes), names(source_hashes))
stopifnot(all(vapply(hash_groups, function(hashes) {
  !anyNA(hashes) && length(unique(hashes)) == 1L
}, logical(1))))
source_hashes <- source_hashes[!duplicated(names(source_hashes))]
stopifnot(identical(source_hashes, tools::md5sum(names(source_hashes))),
  identical(prior$definitions, definitions), identical(prior_event$definitions, definitions),
  prior$target_scale == target_scale, prior_event$target_scale == target_scale,
  identical(prior$fixed_effects, fe_string), identical(prior_event$fixed_effects, fe_string))
input_files <- unique(c(cfg$panel, cfg$static, cfg$event, cfg$static_samples,
  cfg$event_samples, unname(benchmark_files)))
provenance <- list(inputs = tools::md5sum(input_files), source_hashes = source_hashes,
  code = tools::md5sum(c("scripts/R/27_four_term_comparison.R",
    "scripts/R/27_four_term_estimation.R")), fixest = as.character(packageVersion("fixest")))
panel <- as.data.table(readRDS(cfg$panel))
setorder(panel, source_row)
panel[, firm_key := get(cfg$firm_column)]
panel <- panel[, unique(c("source_row", "firm_key", "year", "Post", "city", "cic2",
  "SO2Target", "CODTarget", definitions, outcomes$outcome)), with = FALSE]
stopifnot(!anyDuplicated(panel$source_row), !anyDuplicated(panel[, .(firm_key, year)]),
  all(is.finite(panel$SO2Target)), all(is.finite(panel$CODTarget)),
  all(panel$Post == as.integer(panel$year >= policy_year)),
  all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_key]$V1))
base_support <- panel[, .(rows = .N, firms = uniqueN(firm_key), cities = uniqueN(city),
  first_year = min(year), last_year = max(year))]
if (dataset_name == "CESD") stopifnot(base_support$rows == 318926L,
  all(panel$cod_tons[is.finite(panel$cod_tons)] > 0),
  all(panel$so2_tons[is.finite(panel$so2_tons)] > 0)) else
    stopifnot(base_support$rows == 839292L)

#' Joint zero test using the full fitted city-clustered covariance.
#' @param coefficient Named coefficient vector.
#' @param covariance Covariance matrix with named rows and columns.
#' @param selected Exact coefficients under the null.
#' @param clusters Actual city count.
#' @return One-row finite-cluster Wald F test.
test_zero <- function(coefficient, covariance, selected, clusters) {
  b <- coefficient[selected]
  v <- covariance[selected, selected, drop = FALSE]
  stopifnot(length(selected) > 0L, !anyNA(b), clusters > length(selected),
    qr(v / outer(sqrt(diag(v)), sqrt(diag(v))))$rank == length(selected))
  statistic <- as.numeric(crossprod(b, solve(v, b))) / length(selected)
  data.table(f_statistic = statistic, df_num = length(selected), df_denom = clusters - 1L,
    p_value = pf(statistic, length(selected), clusters - 1L, lower.tail = FALSE))
}

#' Remove captured execution frames from saved compact fitted objects.
#' @param object A fixest component.
#' @return Equivalent component with formula environments bound to base R.
strip_environments <- function(object) {
  if (inherits(object, "formula")) environment(object) <- baseenv() else
    if (is.list(object)) for (name in names(object))
      object[[name]] <- strip_environments(object[[name]])
  object
}

#' Read a six-term benchmark without refitting it or changing its sample.
#' @param definition_name I1 or I3.
#' @param outcome_name Outcome column.
#' @param dynamic Whether to read the event-study benchmark.
#' @return Coefficients, covariance, exact rows, and actual-sample metadata.
read_benchmark <- function(definition_name, outcome_name, dynamic) {
  if (dataset_name == "CESD") {
    id <- paste(definition_name, outcome_name, if (dynamic) "Full_event" else "Full_six",
      sep = "_")
    record <- readRDS(file.path("output/cesd_zero_missing_steps/models", paste0(id, ".rds")))
    result <- list(coefficients = copy(record$coefficients), covariance = record$covariance,
      sample_rows = record$sample_rows, metadata = copy(record$model))
  } else if (dynamic) {
    id <- paste(definition_name, outcome_name, sep = "_")
    result <- list(coefficients = copy(prior_event$tables$event_coefficients[model_id == id]),
      covariance = prior_event$covariance_matrices[[id]], sample_rows = event_samples[[id]],
      metadata = copy(prior_event$tables$model_samples[model_id == id]))
  } else {
    id <- paste(definition_name, outcome_name, "Full_six", sep = "_")
    old_fit <- readRDS(prior$model_paths[[id]])
    result <- list(coefficients = copy(prior$tables$coefficients[model_id == id]),
      covariance = vcov(old_fit), sample_rows = static_samples[[id]],
      metadata = copy(prior$tables$model_samples[model_id == id]))
    stopifnot(isTRUE(all.equal(result$coefficients$estimate,
      unname(coef(old_fit)[result$coefficients$term]))), nobs(old_fit) == length(result$sample_rows))
  }
  stopifnot(nrow(result$metadata) == 1L, length(result$sample_rows) == result$metadata$nobs,
    setequal(result$coefficients$term, rownames(result$covariance)))
  result$coefficient <- setNames(result$coefficients$estimate, result$coefficients$term)
  result
}

# 2. Fit each four-term restriction on the original eligible rows ---------------
records <- list()
message("Estimating four-term static and event comparisons for ", dataset_name, ".")
for (definition_name in definitions) for (outcome_name in outcomes$outcome) {
  estimator <- outcomes$estimator[match(outcome_name, outcomes$outcome)]
  for (dynamic in c(FALSE, if (outcome_name %in% event_outcomes) TRUE)) {
    selected <- copy(panel[is.finite(get(outcome_name))])
    selected[, group := get(definition_name)]
    term_map <- copy(paths[path %in% four_terms])
    if (dynamic) {
      years <- setdiff(sort(unique(selected$year)), reference_year)
      term_map <- term_map[rep(seq_len(.N), each = length(years))]
      term_map[, year := rep(years, times = length(four_terms))]
      term_map[, term := paste0(path, "_y", year)]
    } else term_map[, term := path]
    for (index in seq_len(nrow(term_map))) {
      target_column <- paste0(term_map$pollutant[index], "Target")
      group_name <- term_map$group[index]
      time_indicator <- if (dynamic) as.integer(selected$year == term_map$year[index]) else
        selected$Post
      selected[, (term_map$term[index]) := get(target_column) / target_scale *
        as.integer(group == group_name) * time_indicator]
    }
    terms <- term_map$term
    id <- paste(dataset_name, definition_name, outcome_name,
      if (dynamic) "Four_event" else "Four_static", sep = "_")
    benchmark <- read_benchmark(definition_name, outcome_name, dynamic)
    formula <- as.formula(paste(outcome_name, "~", paste(terms, collapse = " + "),
      "|", fe_string), env = baseenv())
    signature <- list(provenance = provenance, id = id, formula = deparse(formula),
      estimator = estimator, ssc = small_sample, eligible_rows = selected$source_row,
      benchmark_rows = benchmark$sample_rows, target_scale = target_scale,
      policy_year = policy_year, reference_year = reference_year)
    cached_file <- file.path(out_dir, "models", paste0(id, ".rds"))
    if ("--resume" %in% arguments && file.exists(cached_file)) {
      record <- readRDS(cached_file)
      stopifnot(identical(record$signature, signature))
    } else {
      warnings <- character()
      fit <- withCallingHandlers({
        if (estimator == "PPML") fepois(formula, data = selected, vcov = ~city,
          ssc = small_sample, glm.iter = 200, glm.tol = 1e-8, notes = FALSE,
          data.save = FALSE, mem.clean = FALSE) else if (dataset_name == "ASIF")
            feols(formula, data = selected, vcov = ~city, ssc = small_sample,
              fixef.rm = "singletons", fixef.tol = 1e-8, fixef.iter = 10000,
              data.save = FALSE, mem.clean = FALSE, notes = FALSE) else
                feols(formula, data = selected, vcov = ~city, ssc = small_sample,
                  data.save = FALSE, mem.clean = FALSE, notes = FALSE)
      }, warning = function(w) {
        warnings <<- c(warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      })
      stopifnot(identical(names(coef(fit)), terms), all(is.finite(coef(fit))),
        all(is.finite(se(fit))), all(se(fit) > 0))
      if (estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
      actual <- selected[obs(fit)]
      stopifnot(identical(actual$source_row, benchmark$sample_rows),
        nrow(actual) == nobs(fit), setequal(actual$group, c("S", "C", "B", "N")))
      gram <- fit$hessian
      normalized <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
      eigenvalues <- eigen(normalized, symmetric = TRUE, only.values = TRUE)$values
      stopifnot(min(eigenvalues) > 1e-10, qr(normalized)$rank == length(terms))
      b <- as.data.table(coeftable(fit), keep.rownames = "term")
      setnames(b, c("term", "estimate", "std_error", "statistic", "p_value"))
      ci <- confint(fit)
      b[, `:=`(conf_low = ci[term, 1], conf_high = ci[term, 2])]
      metadata <- data.table(model_id = id, dataset = dataset_name, definition = definition_name,
        outcome = outcome_name, estimator = estimator, dynamic = dynamic,
        eligible_rows = nrow(selected), nobs = nobs(fit), firms = uniqueN(actual$firm_key),
        cities = uniqueN(actual$city), pre_rows = sum(actual$year < policy_year),
        post_rows = sum(actual$year >= policy_year), first_year = min(actual$year),
        last_year = max(actual$year), fe_removed_rows = nrow(selected) - nobs(fit),
        terms = length(terms), rank = qr(normalized)$rank,
        condition = sqrt(max(eigenvalues) / min(eigenvalues)),
        within_r2 = if (estimator == "OLS") as.numeric(fitstat(fit, "wr2")$wr2) else NA_real_)
      covariance <- vcov(fit)
      cluster_count <- metadata$cities
      cross_terms <- benchmark$coefficients$term[
        sub("_y[0-9]+$", "", benchmark$coefficients$term) %in% c("so2_C", "cod_S")]
      restriction <- test_zero(benchmark$coefficient, benchmark$covariance,
        cross_terms, cluster_count)
      restriction[, test := if (dynamic) "Dynamic_cross_zero" else "Static_cross_zero"]
      pretrends <- NULL
      if (dynamic) {
        leads_four <- term_map[year < reference_year, term]
        leads_six <- benchmark$coefficients$term[
          as.integer(sub(".*_y", "", benchmark$coefficients$term)) < reference_year]
        stopifnot(length(leads_four) == 16L, length(leads_six) == 24L)
        pretrends <- rbindlist(list(
          test_zero(coef(fit), covariance, leads_four, cluster_count)[, test := "Four_all_16"],
          test_zero(benchmark$coefficient, benchmark$covariance, leads_six,
            cluster_count)[, test := "Six_all_24"],
          test_zero(benchmark$coefficient, benchmark$covariance, leads_four,
            cluster_count)[, test := "Six_retained_16"]))
      }
      coefficient <- coef(fit)
      fit <- strip_environments(summary(fit, lean = TRUE))
      fit$call_env <- baseenv()
      stopifnot(identical(coef(fit), coefficient), identical(vcov(fit), covariance))
      record <- list(signature = signature, fit = fit, metadata = metadata, coefficients = b,
        covariance = covariance, sample_rows = actual$source_row, benchmark = benchmark,
        term_map = term_map, restriction = restriction, pretrends = pretrends,
        warnings = warnings, outcome_sd = sd(actual[[outcome_name]]))
      saveRDS(record, cached_file)
    }
    record$fit <- NULL
    record$signature <- NULL
    records[[id]] <- record
    fwrite(rbindlist(lapply(records, `[[`, "metadata")), file.path(out_dir, "tables", "progress.csv"))
    rm(selected, benchmark, record)
    invisible(gc())
  }
}

# 3. Persist compact comparisons, exact samples and declared inference families -
tables <- list(base_support = base_support, outcome_definitions = outcomes)
tables$model_samples <- rbindlist(lapply(records, `[[`, "metadata"))
tables$coefficients <- rbindlist(lapply(records, function(record) {
  rbindlist(lapply(c("Four", "Six"), function(model_type) {
    b <- copy(if (model_type == "Four") record$coefficients else record$benchmark$coefficients)
    b <- b[, .(term, estimate, std_error, statistic, p_value, conf_low, conf_high)]
    b[, `:=`(model_id = record$metadata$model_id, dataset = dataset_name,
      definition = record$metadata$definition, outcome = record$metadata$outcome,
      dynamic = record$metadata$dynamic, estimator = record$metadata$estimator,
      model_type = model_type, outcome_sd = record$outcome_sd)]
    b[, `:=`(path = sub("_y[0-9]+$", "", term),
      year = if (record$metadata$dynamic) as.integer(sub(".*_y", "", term)) else NA_integer_)]
    b[, `:=`(pct_change = if (record$metadata$estimator == "PPML") 100 * expm1(estimate)
      else NA_real_, standardized_effect = if (record$metadata$estimator == "OLS")
        estimate / outcome_sd else NA_real_)]
    b
  }))
}))
tables$static_coefficients <- copy(tables$coefficients[dynamic == FALSE])
tables$static_coefficients[, family := if (dataset_name == "ASIF") "ASIF_all" else
  fifelse(outcome %in% c("cod_tons", "so2_tons"), "CESD_primary", "CESD_secondary")]
tables$static_coefficients[, p_holm := p.adjust(p_value, "holm"), by = .(model_type, family)]
for (name in c("restriction", "pretrends")) {
  value <- rbindlist(lapply(records, function(record) {
    x <- copy(record[[name]])
    if (is.null(x)) return(NULL)
    x[, `:=`(model_id = record$metadata$model_id, dataset = dataset_name,
      definition = record$metadata$definition, outcome = record$metadata$outcome)]
    x
  }))
  value[, p_holm := p.adjust(p_value, "holm"), by = test]
  tables[[name]] <- value
}
tables$warnings <- rbindlist(lapply(names(records), function(id) data.table(
  model_id = rep(id, length(records[[id]]$warnings)), warning = records[[id]]$warnings)))
stopifnot(nrow(tables$model_samples) == if (dataset_name == "CESD") 28L else 20L,
  nrow(tables$warnings) == 0L,
  identical(provenance$inputs, tools::md5sum(names(provenance$inputs))),
  identical(provenance$source_hashes, tools::md5sum(names(provenance$source_hashes))),
  identical(provenance$code, tools::md5sum(names(provenance$code))))
for (name in names(tables)) fwrite(tables[[name]],
  file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
saveRDS(lapply(records, `[[`, "sample_rows"), file.path(out_dir, "estimation_samples.rds"))
saveRDS(list(tables = tables, cfg = cfg, outcomes = outcomes, definitions = definitions,
  four_terms = four_terms, six_terms = six_terms, paths = paths, target_scale = target_scale,
  fixed_effects = fe_string, ssc = small_sample, policy_year = policy_year,
  reference_year = reference_year, provenance = provenance,
  covariances = lapply(records, `[[`, "covariance"),
  benchmark_covariances = lapply(records, function(record) record$benchmark$covariance),
  session_info = sessionInfo()), file.path(out_dir, "results.rds"))
# The report accepts a dataset only when all final artifacts match this last-written manifest.
final_files <- c(file.path(out_dir, c("results.rds", "estimation_samples.rds")),
  file.path(out_dir, "tables", paste0(names(tables), ".csv")))
saveRDS(list(provenance = provenance, outputs = tools::md5sum(final_files)),
  file.path(out_dir, "completion.rds"))
rm(panel, records, static_samples, event_samples)
invisible(gc())
