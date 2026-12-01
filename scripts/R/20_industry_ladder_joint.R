# Industry-comparison ladder and full six-term joint DDD.
# Author: project research workflow / Codex; date: 2026-10-21.
# Purpose: vary industry comparisons transparently, then separate all group slopes.
# Inputs: script-19 saved stayer sample, results and exact estimated-row membership.
# Outputs: output/industry_ladder_joint/; earlier files are read-only.
# Run from repository root. Add --report-only to rebuild exports from saved fits.
# Design: quality_reports/plans/2026-10-21_industry_ladder_joint_six.md.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "industry_ladder_joint")
invisible(lapply(file.path(out_dir, c("tables", "models", "figures")), dir.create,
                 recursive = TRUE, showWarnings = FALSE))
report_only <- "--report-only" %in% commandArgs(trailingOnly = TRUE)

#' Export an audit and retain it in the saved bundle.
#' @param name Filename stem.
#' @param value Data-frame-like aggregate, without firm identifiers.
#' @return The exported data.table, invisibly.
export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

#' Test linear restrictions with the fitted city-clustered covariance.
#' @param fit fixest fitted object.
#' @param restriction_matrix Named linear restriction matrix with zero null values.
#' @param clusters Actual number of city clusters.
#' @return One-row table with finite-cluster F inference.
test_restrictions <- function(fit, restriction_matrix, clusters) {
  coefficients <- coef(fit)
  stopifnot(identical(colnames(restriction_matrix), names(coefficients)), clusters > 1L)
  difference <- restriction_matrix %*% coefficients
  restricted_vcov <- restriction_matrix %*% vcov(fit) %*% t(restriction_matrix)
  restrictions <- nrow(restriction_matrix)
  stopifnot(qr(restricted_vcov)$rank == restrictions)
  statistic <- as.numeric(crossprod(difference, solve(restricted_vcov, difference))) /
    restrictions
  data.table(f_statistic = statistic, df_num = restrictions, df_denom = clusters - 1L,
             p_value = pf(statistic, restrictions, clusters - 1L, lower.tail = FALSE))
}

#' Prepare the predeclared restrictions in the full-model coefficient order.
#' @param terms Six named target-by-group regressors.
#' @return Named list of restriction matrices.
make_restrictions <- function(terms) {
  identity <- diag(length(terms))
  dimnames(identity) <- list(terms, terms)
  cross <- identity[c("so2_C", "cod_S"), , drop = FALSE]
  equal <- rbind(identity["so2_B", ] - identity["so2_S", ],
                 identity["cod_B", ] - identity["cod_C", ])
  rownames(equal) <- c("SO2_B_equals_S", "COD_B_equals_C")
  list(all_SO2_zero = identity[paste0("so2_", c("S", "C", "B")), , drop = FALSE],
       all_COD_zero = identity[paste0("cod_", c("S", "C", "B")), , drop = FALSE],
       cross_exposure_zero = cross, both_equals_exclusive = equal,
       broad_two_term_restrictions = rbind(cross, equal))
}

if (!report_only) {
  # 1. Reuse the fixed input universe -------------------------------------------
  message("Verifying the saved stayer sample and predeclared comparison ladder.")
  previous_dir <- file.path("output", "stable_firm_benchmarks")
  input_files <- file.path(previous_dir,
    c("stayer_sample.rds", "results.rds", "estimation_samples.rds"))
  input_hashes <- tools::md5sum(input_files)
  previous <- readRDS(input_files[2])
  stopifnot(identical(previous$input_hashes,
                      tools::md5sum(names(previous$input_hashes))))
  prior_samples <- readRDS(input_files[3])
  panel <- as.data.table(readRDS(input_files[1]))
  setorder(panel, source_row)
  stopifnot(!anyDuplicated(panel$source_row),
            !anyDuplicated(panel[, .(firm_id, year)]),
            all(panel$exclusion == "No observed switch"),
            all(is.finite(panel$SO2Target)), all(is.finite(panel$CODTarget)),
            all(panel$Post == as.integer(panel$year >= 2006)),
            panel[, all(uniqueN(city) == 1L & uniqueN(cic2) == 1L), by = firm_id]$V1,
            identical(prior_samples$source_md5, previous$input_hashes[1]))
  outcomes <- previous$outcomes
  definitions <- previous$definitions
  target_scale <- previous$target_scale
  fe_string <- previous$fixed_effects
  small_sample <- previous$ssc
  outcome_labels <- c(lnemp = "Log employment", lnoutput = "Log real output",
    lnsales = "Log real sales", rprofit = "Real operating profit", rva = "Real value added")
  full_terms <- c(paste0("so2_", c("S", "C", "B")),
                   paste0("cod_", c("S", "C", "B")))
  restriction_matrices <- make_restrictions(full_terms)
  specs <- list(
    SO2_drop_C = list(groups = c("S", "B", "N"), terms = "d_so2"),
    SO2_exclusive = list(groups = c("S", "N"), terms = "d_so2"),
    SO2_exclusive_joint = list(groups = c("S", "N"), terms = c("d_so2", "d_cod")),
    COD_drop_S = list(groups = c("C", "B", "N"), terms = "d_cod"),
    COD_exclusive = list(groups = c("C", "N"), terms = "d_cod"),
    COD_exclusive_joint = list(groups = c("C", "N"), terms = c("d_so2", "d_cod")),
    Full_SO2_three = list(groups = c("S", "C", "B", "N"), terms = full_terms[1:3]),
    Full_COD_three = list(groups = c("S", "C", "B", "N"), terms = full_terms[4:6]),
    Full_six = list(groups = c("S", "C", "B", "N"), terms = full_terms))
  tables <- list()
  export_table("industry_definitions", previous$tables$industry_definitions)
  export_table("input_sample_flow", previous$tables$sample_flow)
  export_table("outcome_year_coverage", previous$tables$outcome_year_coverage)
  export_table("specification_manifest", rbindlist(lapply(names(specs), function(name) {
    data.table(specification = name, groups = paste(specs[[name]]$groups, collapse = "+"),
               regressors = paste(specs[[name]]$terms, collapse = "+"))
  })))
  coefficient_rows <- model_rows <- support_rows <- rank_rows <- wald_rows <- list()
  sample_rows <- model_paths <- list()

  # 2. Estimate only the predeclared nine models per definition/outcome -----------
  message("Estimating 90 restricted-comparison and group-specific models.")
  for (definition in definitions) {
    panel[, group := get(definition)]
    stopifnot(all(panel$group %in% c("S", "C", "B", "N")))
    for (group_name in c("S", "C", "B")) {
      panel[, (paste0("so2_", group_name)) :=
        (SO2Target / target_scale) * Post * as.integer(group == group_name)]
      panel[, (paste0("cod_", group_name)) :=
        (CODTarget / target_scale) * Post * as.integer(group == group_name)]
    }
    for (outcome in outcomes) {
      finite_data <- panel[is.finite(get(outcome))]
      for (specification in names(specs)) {
        selected_spec <- specs[[specification]]
        estimation_data <- copy(finite_data[group %in% selected_spec$groups])
        if (startsWith(specification, "SO2_")) {
          # On S+N the second interaction is COD x S, not COD x COD-high (zero).
          estimation_data[, focal := as.integer(group %in% c("S", "B"))]
        } else if (startsWith(specification, "COD_")) {
          estimation_data[, focal := as.integer(group %in% c("C", "B"))]
        }
        if (!startsWith(specification, "Full_")) {
          estimation_data[, d_so2 := (SO2Target / target_scale) * Post * focal]
          estimation_data[, d_cod := (CODTarget / target_scale) * Post * focal]
        }
        terms <- selected_spec$terms
        stopifnot(nrow(estimation_data) > 0L,
                  all(is.finite(as.matrix(estimation_data[, ..terms]))))
        model_id <- paste(definition, outcome, specification, sep = "_")
        formula <- as.formula(paste(outcome, "~", paste(terms, collapse = " + "),
                                    "|", fe_string))
        fit <- feols(formula, data = estimation_data, vcov = ~city, ssc = small_sample,
          fixef.rm = "singletons", fixef.tol = 1e-8, fixef.iter = 10000,
          nthreads = 4, data.save = FALSE, mem.clean = TRUE, notes = FALSE)
        stopifnot(identical(names(coef(fit)), terms), is.null(fit$collin.var),
                  all(is.finite(coef(fit))), all(is.finite(se(fit))))
        actual <- estimation_data[as.integer(obs(fit))]
        used_ids <- actual$source_row
        stopifnot(length(used_ids) == nobs(fit), !anyDuplicated(used_ids),
                  setequal(unique(actual$group), selected_spec$groups))
        if (startsWith(specification, "Full_")) {
          prior_id <- paste(definition, outcome, "Both_targets", sep = "_")
          stopifnot(identical(used_ids, prior_samples$sample_rows[[prior_id]]))
        } else if (endsWith(specification, "_joint")) {
          single_id <- paste(definition, outcome, sub("_joint$", "", specification), sep = "_")
          stopifnot(identical(used_ids, sample_rows[[single_id]]))
        }
        estimates <- as.data.table(coeftable(fit), keep.rownames = "term")
        setnames(estimates, c("term", "estimate", "std_error", "statistic", "p_value"))
        intervals <- confint(fit, level = 0.95)
        estimates[, `:=`(conf_low = intervals[term, 1], conf_high = intervals[term, 2],
          definition = definition, outcome = outcome, specification = specification,
          model_id = model_id)]
        stopifnot(all(is.finite(estimates$conf_low)), all(is.finite(estimates$conf_high)))
        coefficient_rows[[model_id]] <- estimates
        clusters <- uniqueN(actual$city)
        model_rows[[model_id]] <- data.table(model_id = model_id, definition = definition,
          outcome = outcome, specification = specification, nobs = nobs(fit),
          firms = uniqueN(actual$firm_id), cities = clusters, industries = uniqueN(actual$cic2),
          first_year = min(actual$year), last_year = max(actual$year),
          pre_rows = sum(actual$Post == 0L), post_rows = sum(actual$Post == 1L),
          nonfinite_outcome_rows = panel[group %in% selected_spec$groups, .N] -
            nrow(estimation_data), singleton_rows_removed = nrow(estimation_data) - nobs(fit),
          within_r2 = as.numeric(fitstat(fit, "wr2")$wr2))
        support_rows[[model_id]] <- actual[, .(firm_years = .N, firms = uniqueN(firm_id),
          cities = uniqueN(city), industries = uniqueN(cic2), pre_rows = sum(Post == 0L),
          post_rows = sum(Post == 1L)), by = group][, model_id := model_id]
        # Standardized Hessian measures conditioning after absorbing the fixed effects.
        gram <- fit$hessian
        stopifnot(nrow(gram) == length(terms), all(diag(gram) > 0))
        correlation <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
        eigenvalues <- eigen(correlation, symmetric = TRUE, only.values = TRUE)$values
        stopifnot(min(eigenvalues) > 1e-10)
        rank_rows[[model_id]] <- data.table(model_id = model_id, terms = length(terms),
          rank = qr(correlation)$rank, min_eigenvalue = min(eigenvalues),
          standardized_design_condition = sqrt(max(eigenvalues) / min(eigenvalues)),
          max_abs_residualized_correlation = if (length(terms) == 1L) 0 else
            max(abs(correlation[upper.tri(correlation)])))
        if (specification == "Full_six") {
          wald_rows[[model_id]] <- rbindlist(lapply(names(restriction_matrices), function(test) {
            test_restrictions(fit, restriction_matrices[[test]], clusters)[,
              `:=`(model_id = model_id, definition = definition, outcome = outcome, test = test)]
          }))
        }
        sample_rows[[model_id]] <- used_ids
        model_path <- file.path(out_dir, "models", paste0(model_id, ".rds"))
        saveRDS(fit, model_path)
        model_paths[[model_id]] <- model_path
        rm(fit, actual, estimation_data)
      }
      rm(finite_data)
      invisible(gc())
    }
  }
  export_table("coefficients", rbindlist(coefficient_rows))
  export_table("model_samples", rbindlist(model_rows))
  export_table("estimated_group_support", rbindlist(support_rows))
  export_table("residualized_design", rbindlist(rank_rows))
  export_table("wald_tests", rbindlist(wald_rows))
  stopifnot(nrow(tables$model_samples) == 90L, nrow(tables$coefficients) == 200L,
            nrow(tables$wald_tests) == 50L,
            all(tables$residualized_design$rank == tables$residualized_design$terms),
            identical(input_hashes, tools::md5sum(input_files)),
            identical(previous$input_hashes, tools::md5sum(names(previous$input_hashes))))
  saveRDS(list(source_file = names(previous$input_hashes)[1],
    source_md5 = previous$input_hashes[1], sample_rows = sample_rows),
    file.path(out_dir, "estimation_samples.rds"))
  bundle <- list(tables = tables, model_paths = model_paths, specifications = specs,
    outcomes = outcomes, outcome_labels = outcome_labels, definitions = definitions,
    target_scale = target_scale, fixed_effects = fe_string, ssc = small_sample,
    clustering = "city", restriction_matrices = restriction_matrices,
    input_hashes = input_hashes, source_hashes = previous$input_hashes,
    previous_results_path = input_files[2], session_info = sessionInfo())
  saveRDS(bundle, file.path(out_dir, "results.rds"))
  writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
  rm(panel, prior_samples, sample_rows, coefficient_rows)
  invisible(gc())
}

# 3. Reporting is separate so formatting changes do not reestimate models --------
message("Exporting comparison tables, figures and the overview report.")
source(file.path("scripts", "R", "20_industry_ladder_report.R"), local = TRUE)
message("Completed industry ladder and six-term joint model: ", out_dir)
