# Joint event-study/pretrend tests for the six target-by-industry paths.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: script-19 stayer sample; script-20 joint model bundle and row membership.
# Outputs: output/joint_event_pretrends/; no earlier inputs/results overwritten.
# Run from repository root; --report-only regenerates exports without estimation.
# Plan: quality_reports/plans/2026-10-21_joint_event_pretrends.md.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "joint_event_pretrends")
invisible(lapply(file.path(out_dir, c("models", "tables", "figures")), dir.create,
                 recursive = TRUE, showWarnings = FALSE))
report_only <- "--report-only" %in% commandArgs(trailingOnly = TRUE)

#' Save aggregate output in CSV and the reproducibility bundle.
#' @param name Filename stem.
#' @param value Data-frame-like object, excluding firm identifiers.
#' @return Exported table, invisibly.
export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

#' Joint zero test using a fitted city-clustered covariance submatrix.
#' @param coefficient Named coefficient vector.
#' @param covariance Covariance matrix in the same order.
#' @param selected Exact coefficient names under the zero null.
#' @param clusters Number of actual city clusters.
#' @return One-row table with F statistic, degrees of freedom and p-value.
test_zero <- function(coefficient, covariance, selected, clusters) {
  stopifnot(length(selected) > 0L, !anyDuplicated(selected),
            all(selected %in% names(coefficient)), clusters > length(selected))
  difference <- coefficient[selected]
  restricted <- covariance[selected, selected, drop = FALSE]
  normalized <- restricted / outer(sqrt(diag(restricted)), sqrt(diag(restricted)))
  stopifnot(all(is.finite(normalized)), qr(normalized)$rank == length(selected),
            min(eigen(normalized, symmetric = TRUE, only.values = TRUE)$values) > 0)
  statistic <- as.numeric(crossprod(difference, solve(restricted, difference))) /
    length(selected)
  data.table(f_statistic = statistic, df_num = length(selected), df_denom = clusters - 1L,
             p_value = pf(statistic, length(selected), clusters - 1L, lower.tail = FALSE))
}

if (!report_only) {
  # 1. Keep source provenance and exact static-model sample contracts -------------
  message("Verifying unchanged joint-model inputs and event-study design.")
  input_files <- c(file.path("output", "stable_firm_benchmarks", "stayer_sample.rds"),
    file.path("output", "industry_ladder_joint", "results.rds"),
    file.path("output", "industry_ladder_joint", "estimation_samples.rds"))
  input_hashes <- tools::md5sum(input_files)
  previous <- readRDS(input_files[2])
  stopifnot(identical(previous$source_hashes,
                      tools::md5sum(names(previous$source_hashes))),
            identical(previous$input_hashes, tools::md5sum(names(previous$input_hashes))))
  static_membership <- readRDS(input_files[3])
  stopifnot(identical(static_membership$source_md5, previous$source_hashes[1]))
  static_samples <- static_membership$sample_rows
  static_samples <- static_samples[endsWith(names(static_samples), "_Full_six")]
  rm(static_membership)
  panel <- as.data.table(readRDS(input_files[1]))
  setorder(panel, source_row)
  stopifnot(!anyDuplicated(panel$source_row),
            !anyDuplicated(panel[, .(firm_id, year)]),
            all(panel$exclusion == "No observed switch"),
            all(is.finite(panel$SO2Target)), all(is.finite(panel$CODTarget)))
  definitions <- previous$definitions
  outcomes <- previous$outcomes
  outcome_labels <- previous$outcome_labels
  target_scale <- previous$target_scale
  fe_string <- previous$fixed_effects
  small_sample <- previous$ssc
  reference_year <- 2005L
  policy_year <- 2006L
  pre_years <- 2001:2004
  paths <- data.table(path_id = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
    pollutant = rep(c("SO2", "COD"), each = 3L), group = rep(c("S", "C", "B"), 2L))
  tables <- list()
  export_table("industry_definitions", previous$tables$industry_definitions)
  export_table("outcome_year_coverage", previous$tables$outcome_year_coverage)
  coefficient_rows <- test_rows <- sample_audits <- year_audits <- rank_audits <- list()
  model_paths <- sample_rows <- model_summaries <- covariance_matrices <- term_maps <- list()
  invisible(gc())

  # 2. Estimate six dynamic paths jointly, omitting 2005 for all of them ----------
  message("Estimating ten joint event studies with 2005 as the omitted reference.")
  for (definition in definitions) {
    for (outcome in outcomes) {
      event_data <- copy(panel[is.finite(get(outcome))])
      event_data[, group := get(definition)]
      observed_years <- sort(unique(event_data$year))
      stopifnot(reference_year %in% observed_years, all(pre_years %in% observed_years),
                all(event_data$group %in% c("S", "C", "B", "N")))
      event_years <- setdiff(observed_years, reference_year)
      term_map <- rbindlist(lapply(seq_len(nrow(paths)), function(index) {
        paths[rep(index, length(event_years))][, year := event_years]
      }))
      term_map[, term := paste0(path_id, "_y", year)]
      for (index in seq_len(nrow(term_map))) {
        event_year <- term_map$year[index]
        event_group <- term_map$group[index]
        target_column <- paste0(term_map$pollutant[index], "Target")
        # No Post multiplier: otherwise the pre-period regressors would be zero.
        event_data[, (term_map$term[index]) := (get(target_column) / target_scale) *
          as.integer(group == event_group) * as.integer(year == event_year)]
      }
      terms <- term_map$term
      model_id <- paste(definition, outcome, sep = "_")
      formula <- as.formula(paste(outcome, "~", paste(terms, collapse = " + "),
                                  "|", fe_string))
      fit <- feols(formula, data = event_data, vcov = ~city, ssc = small_sample,
        fixef.rm = "singletons", fixef.tol = 1e-8, fixef.iter = 10000,
        nthreads = 4, data.save = FALSE, mem.clean = TRUE, notes = FALSE)
      stopifnot(identical(names(coef(fit)), terms), is.null(fit$collin.var),
                all(is.finite(coef(fit))), all(is.finite(se(fit))))
      used <- as.integer(obs(fit))
      actual <- event_data[used, .(source_row, firm_id, city, cic2, year, group)]
      used_ids <- actual$source_row
      static_id <- paste0(model_id, "_Full_six")
      stopifnot(identical(used_ids, static_samples[[static_id]]),
                length(used_ids) == nobs(fit), !anyDuplicated(used_ids))
      clusters <- uniqueN(actual$city)
      coefficients <- as.data.table(coeftable(fit), keep.rownames = "term")
      setnames(coefficients, c("term", "estimate", "std_error", "statistic", "p_value"))
      intervals <- confint(fit, level = 0.95)
      coefficients[, `:=`(conf_low = intervals[term, 1], conf_high = intervals[term, 2])]
      coefficients <- merge(term_map, coefficients, by = "term", sort = FALSE)
      coefficients[, `:=`(model_id = model_id, definition = definition, outcome = outcome)]
      stopifnot(nrow(coefficients) == length(terms), all(is.finite(coefficients$conf_low)),
                all(is.finite(coefficients$conf_high)),
                coefficients[year < reference_year, .N] == 24L,
                !any(coefficients$year == reference_year))
      coefficient_rows[[model_id]] <- coefficients
      covariance <- vcov(fit)
      stopifnot(identical(colnames(covariance), terms))
      pre_map <- term_map[year %in% pre_years]
      selections <- c(list(overall = pre_map$term),
        setNames(lapply(c("SO2", "COD"), function(arm) pre_map[pollutant == arm, term]),
                 c("SO2_all_groups", "COD_all_groups")),
        setNames(lapply(paths$path_id, function(path) pre_map[path_id == path, term]),
                 paths$path_id))
      tests <- rbindlist(lapply(names(selections), function(test_name) {
        test_zero(coef(fit), covariance, selections[[test_name]], clusters)[,
          `:=`(test = test_name, model_id = model_id, definition = definition, outcome = outcome)]
      }))
      tests[, family := fifelse(test == "overall", "overall_10",
        fifelse(test %in% c("SO2_all_groups", "COD_all_groups"), "pollutant_20", "path_60"))]
      test_rows[[model_id]] <- tests
      sample_audits[[model_id]] <- data.table(model_id = model_id, definition = definition,
        outcome = outcome, nobs = nobs(fit), firms = uniqueN(actual$firm_id),
        cities = clusters, industries = uniqueN(actual$cic2), terms = length(terms),
        first_year = min(actual$year), last_year = max(actual$year),
        pre_rows = sum(actual$year < policy_year), post_rows = sum(actual$year >= policy_year),
        singleton_rows_removed = nrow(event_data) - nobs(fit),
        within_r2 = as.numeric(fitstat(fit, "wr2")$wr2), identical_static_rows = TRUE)
      year_audits[[model_id]] <- actual[, .(nobs = .N, firms = uniqueN(firm_id),
        cities = uniqueN(city), industries = uniqueN(cic2)), by = .(year, group)][,
          model_id := model_id]
      gram <- fit$hessian
      correlation <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
      eigenvalues <- eigen(correlation, symmetric = TRUE, only.values = TRUE)$values
      stopifnot(min(eigenvalues) > 1e-10, qr(correlation)$rank == length(terms))
      rank_audits[[model_id]] <- data.table(model_id = model_id, terms = length(terms),
        rank = qr(correlation)$rank, min_eigenvalue = min(eigenvalues),
        standardized_design_condition = sqrt(max(eigenvalues) / min(eigenvalues)))
      # Compact summaries/covariances let reports and tests avoid reloading large fits.
      coefficient_table <- coeftable(fit)
      model_summaries[[model_id]] <- structure(list(tidy = data.frame(term = terms,
        estimate = coefficient_table[, 1], std.error = coefficient_table[, 2],
        statistic = coefficient_table[, 3], p.value = coefficient_table[, 4],
        conf.low = intervals[, 1], conf.high = intervals[, 2]),
        glance = data.frame(nobs = nobs(fit),
                            r2.within = as.numeric(fitstat(fit, "wr2")$wr2))),
        class = "modelsummary_list")
      covariance_matrices[[model_id]] <- covariance
      term_maps[[model_id]] <- term_map
      sample_rows[[model_id]] <- used_ids
      model_path <- file.path(out_dir, "models", paste0(model_id, ".rds"))
      saveRDS(fit, model_path)
      model_paths[[model_id]] <- model_path
      rm(fit, event_data, actual)
      invisible(gc())
    }
  }
  coefficients <- rbindlist(coefficient_rows)
  tests <- rbindlist(test_rows)
  tests[, p_holm := p.adjust(p_value, method = "holm"), by = family]
  export_table("event_coefficients", coefficients)
  export_table("pretrend_tests", tests)
  export_table("model_samples", rbindlist(sample_audits))
  export_table("group_year_support", rbindlist(year_audits))
  export_table("residualized_design", rbindlist(rank_audits))
  export_table("preperiod_magnitudes", coefficients[year %in% pre_years, {
    largest <- which.max(abs(estimate))
    .(largest_abs_lead = abs(estimate[largest]), year_of_largest = year[largest],
      signed_lead = estimate[largest], conf_low = conf_low[largest],
      conf_high = conf_high[largest], max_ci_width = max(conf_high - conf_low))
  }, by = .(definition, outcome, path_id)])
  stopifnot(length(model_paths) == 10L, nrow(coefficients) == 456L, nrow(tests) == 90L,
            tests[family == "overall_10", .N] == 10L,
            tests[family == "pollutant_20", .N] == 20L,
            tests[family == "path_60", .N] == 60L,
            identical(input_hashes, tools::md5sum(input_files)),
            identical(previous$source_hashes, tools::md5sum(names(previous$source_hashes))))
  saveRDS(list(source_file = names(previous$source_hashes)[1],
    source_md5 = previous$source_hashes[1], sample_rows = sample_rows),
    file.path(out_dir, "estimation_samples.rds"))
  bundle <- list(tables = tables, model_paths = model_paths, model_summaries = model_summaries,
    covariance_matrices = covariance_matrices, term_maps = term_maps, paths = paths,
    outcomes = outcomes, definitions = definitions, outcome_labels = outcome_labels,
    target_scale = target_scale, reference_year = reference_year, policy_year = policy_year,
    pre_years = pre_years, fixed_effects = fe_string, ssc = small_sample, clustering = "city",
    input_hashes = input_hashes, source_hashes = previous$source_hashes,
    session_info = sessionInfo())
  saveRDS(bundle, file.path(out_dir, "results.rds"))
  writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
  rm(panel, static_samples, sample_rows)
  invisible(gc())
}

# 3. Render from the compact saved bundle ---------------------------------------
message("Exporting event-study plots and pretrend-test tables.")
source(file.path("scripts", "R", "21_joint_event_report.R"), local = TRUE)
message("Completed joint event studies and pretrend tests: ", out_dir)
