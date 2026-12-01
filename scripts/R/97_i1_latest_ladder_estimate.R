# ============================================================
# Latest-ASIF I1 industry-ladder and restricted-four extension
# Author: Jiaqi Liao / project research workflow
# Purpose: Estimate approved ASIF/CESD ladder and four-term models.
# Inputs: Verified Gate 2 panels and sealed 114-model I1 release.
# Outputs: Atomic 194-model extension with samples, tests and comparisons.
# Options: --resume reuses model files with identical signatures.
# ============================================================

set.seed(20261111)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
})
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

arguments <- commandArgs(trailingOnly = TRUE)
resume <- "--resume" %in% arguments
data_root <- "Data/derived/i1_latest_asif_20261110"
base_root <- "output/i1_latest_20261110/results"
output_parent <- "output/i1_latest_20261110"
work_root <- file.path(output_parent, ".ladder_events_windows_work")
final_root <- file.path(output_parent, "ladder_events_windows")
if (dir.exists(final_root)) stop("Final ladder extension already exists.")
if (dir.exists(work_root) && !resume) {
  stop("Ladder work directory exists; rerun with --resume or archive it.")
}
dir.create(file.path(work_root, "models"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(work_root, "tables"), recursive = TRUE, showWarnings = FALSE)

# Verify both immutable upstream releases before allocating analysis panels.
verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/92_i1_latest_gate2_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)
verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/94_i1_latest_regression_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)
invisible(gc())

base_manifest <- readRDS(file.path(base_root, "manifest.rds"))
base_plan <- readRDS(file.path(base_root, "tables", "model_plan.rds"))
base_metadata <- readRDS(file.path(base_root, "tables", "metadata.rds"))
base_samples <- readRDS(file.path(base_root, "estimation_samples.rds"))
fixed_effects <- base_manifest$fixed_effects
small_sample <- base_manifest$small_sample

code_paths <- c(
  "scripts/R/97_i1_latest_ladder_estimate.R",
  "scripts/R/98_i1_latest_ladder_verify.R",
  "scripts/R/i1_latest_regression_helpers.R",
  "scripts/R/i1_latest_helpers.R"
)
input_paths <- c(
  asif = file.path(data_root, "asif_preferred_panel.rds"),
  cesd_base = "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds",
  cesd_zero = "Data/derived/industry_2002_20261024/cesd_zero_missing_panel.rds",
  gate_manifest = file.path(data_root, "manifest.rds"),
  base_manifest = file.path(base_root, "manifest.rds"),
  base_plan = file.path(base_root, "tables", "model_plan.rds"),
  base_metadata = file.path(base_root, "tables", "metadata.rds"),
  base_coefficients = file.path(base_root, "tables", "coefficients.rds"),
  base_tests = file.path(base_root, "tables", "tests.rds"),
  base_samples = file.path(base_root, "estimation_samples.rds"),
  exit_risk = file.path(data_root, "exit_risk_panel.rds"),
  exit_rows = file.path(data_root, "exit_estimation_rows.rds"),
  exit_support = "output/i1_latest_20261110/gate2/exit_window_support.rds"
)
code_md5 <- tools::md5sum(code_paths)
input_md5 <- tools::md5sum(input_paths)
source_signature <- list(
  code_md5 = code_md5,
  input_md5 = input_md5,
  runtime = list(
    r = R.version.string,
    platform = R.version$platform,
    data_table = as.character(packageVersion("data.table")),
    digest = as.character(packageVersion("digest")),
    fixest = as.character(packageVersion("fixest"))
  )
)

paths_six <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L),
  group = rep(c("S", "C", "B"), 2L)
)
paths_four <- paths_six[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]
all_groups <- c("S", "C", "B", "N")
binary_specs <- data.table(
  ladder_stage = rep(c("broad", "drop_other", "exclusive"), each = 2L),
  pollutant = rep(c("SO2", "COD"), 3L),
  groups = c(
    "S+B+C+N", "C+B+S+N", "S+B+N", "C+B+N", "S+N", "C+N"
  ),
  focal_groups = c("S+B", "C+B", "S+B", "C+B", "S", "C")
)

asif_outcomes <- c(
  "ln_employment", "ln_real_output", "ln_real_sales", "asinh_real_profit",
  "asinh_real_va", "ln_real_fixed_capital", "asinh_real_investment",
  "investment_rate_change_w005", "investment_rate_change_raw"
)
cesd_outcomes <- c(
  "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share",
  "so2_removal_share", "ww_facility", "exhaust_facility"
)
cesd_zero_outcomes <- c(
  "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity"
)
cesd_ppml_outcomes <- c("cod_tons", "so2_tons")

#' Construct the exact prespecified model schedule for one analysis block.
#' @param dataset Dataset label.
#' @param sample Sample label.
#' @param outcomes Outcome names.
#' @param estimator OLS or PPML.
#' @param include_event Whether to include restricted-four event studies.
#' @return Model-plan data.table.
make_plan_block <- function(dataset, sample, outcomes, estimator, include_event) {
  ladder <- binary_specs[rep(seq_len(.N), times = length(outcomes))]
  ladder[, outcome := rep(outcomes, each = nrow(binary_specs))]
  ladder[, `:=`(
    dataset = dataset,
    sample = sample,
    estimator = estimator,
    model_type = "Ladder",
    path_model = NA_character_,
    dynamic = FALSE
  )]
  four <- CJ(
    outcome = outcomes,
    dynamic = if (include_event) c(FALSE, TRUE) else FALSE,
    sorted = FALSE
  )
  four[, `:=`(
    dataset = dataset,
    sample = sample,
    estimator = estimator,
    model_type = "Joint",
    path_model = "Four",
    ladder_stage = "joint",
    pollutant = "joint",
    groups = paste(all_groups, collapse = "+"),
    focal_groups = NA_character_
  )]
  result <- rbindlist(list(ladder, four), fill = TRUE, use.names = TRUE)
  setcolorder(result, c(
    "dataset", "sample", "outcome", "estimator", "model_type",
    "path_model", "ladder_stage", "pollutant", "groups", "focal_groups",
    "dynamic"
  ))
  result
}

model_plan <- rbindlist(list(
  make_plan_block("ASIF", "preferred", asif_outcomes, "OLS", TRUE),
  make_plan_block("CESD", "base", cesd_outcomes, "OLS", TRUE),
  make_plan_block("CESD", "zero_to_missing", cesd_zero_outcomes, "OLS", FALSE),
  make_plan_block("CESD", "base", cesd_ppml_outcomes, "PPML", FALSE)
), fill = TRUE)
model_plan[, model_id := paste(
  "LADDER",
  dataset,
  sample,
  outcome,
  estimator,
  fifelse(model_type == "Ladder", ladder_stage, path_model),
  pollutant,
  fifelse(dynamic, "event", "static"),
  sep = "__"
)]
model_plan[, full_reference_id := fifelse(
  model_type == "Joint",
  paste(
    dataset,
    sample,
    outcome,
    estimator,
    "Six",
    fifelse(dynamic, "event", "static"),
    sep = "__"
  ),
  NA_character_
)]
stopifnot(
  nrow(model_plan) == 194L,
  !anyDuplicated(model_plan$model_id),
  model_plan[dataset == "ASIF", .N] == 72L,
  model_plan[dataset == "CESD" & sample == "base" & estimator == "OLS", .N] == 80L,
  model_plan[dataset == "CESD" & sample == "zero_to_missing", .N] == 28L,
  model_plan[dataset == "CESD" & estimator == "PPML", .N] == 14L,
  all(model_plan[model_type == "Joint", full_reference_id %chin% base_plan$model_id])
)

#' Split a plus-delimited I1 group declaration.
#' @param value Group declaration.
#' @return Character vector of group labels.
split_groups <- function(value) strsplit(value, "+", fixed = TRUE)[[1L]]

#' Diagnose the standardized residualized treatment design from a fixest Hessian.
#' @param fit Fitted fixest model.
#' @param terms Ordered treatment-regressor names.
#' @return One-row rank and conditioning diagnostic.
diagnose_design <- function(fit, terms) {
  gram <- fit$hessian
  stopifnot(nrow(gram) == length(terms), ncol(gram) == length(terms))
  if (is.null(rownames(gram)) || is.null(colnames(gram))) {
    dimnames(gram) <- list(terms, terms)
  } else {
    stopifnot(setequal(rownames(gram), terms), setequal(colnames(gram), terms))
    gram <- gram[terms, terms, drop = FALSE]
  }
  stopifnot(
    all(diag(gram) > 0)
  )
  correlation <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
  eigenvalues <- eigen(correlation, symmetric = TRUE, only.values = TRUE)$values
  tolerance <- max(eigenvalues) * max(length(terms), 1L) * .Machine$double.eps
  design_rank <- sum(eigenvalues > tolerance)
  stopifnot(design_rank == length(terms), min(eigenvalues) > 0)
  data.table(
    design_columns = length(terms),
    design_rank = design_rank,
    smallest_singular_value = sqrt(min(eigenvalues)),
    condition_number = sqrt(max(eigenvalues) / min(eigenvalues)),
    max_abs_residualized_correlation = if (length(terms) == 1L) {
      0
    } else {
      max(abs(correlation[upper.tri(correlation)]))
    }
  )
}

#' Fit one restricted-four extension model with full diagnostics.
#' @param data Eligible analysis rows.
#' @param plan_row One-row model plan.
#' @param row_id Stable observation identifier.
#' @param firm_id Stable firm identifier.
#' @return Compact auditable model record.
fit_joint_extension <- function(data, plan_row, row_id, firm_id) {
  design <- make_i1_design(data, paths_four, plan_row$dynamic)
  terms <- design$term_map$term
  formula <- as.formula(
    paste(plan_row$outcome, "~", paste(terms, collapse = " + "), "|", fixed_effects),
    env = baseenv()
  )
  warnings <- character()
  fit <- withCallingHandlers({
    if (plan_row$estimator == "PPML") {
      fepois(
        formula,
        data = design$data,
        vcov = ~city,
        ssc = small_sample,
        fixef.rm = "perfect_fit",
        glm.iter = 200,
        glm.tol = 1e-8,
        notes = FALSE,
        data.save = FALSE,
        mem.clean = TRUE
      )
    } else {
      feols(
        formula,
        data = design$data,
        vcov = ~city,
        ssc = small_sample,
        fixef.rm = "singletons",
        fixef.tol = 1e-8,
        fixef.iter = 10000,
        notes = FALSE,
        data.save = FALSE,
        mem.clean = TRUE
      )
    }
  }, warning = function(condition) {
    warnings <<- c(warnings, conditionMessage(condition))
    invokeRestart("muffleWarning")
  })
  stopifnot(
    identical(names(coef(fit)), terms),
    is.null(fit$collin.var),
    all(is.finite(coef(fit))),
    all(is.finite(se(fit))),
    all(se(fit) > 0)
  )
  if (plan_row$estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
  used <- obs(fit)
  stopifnot(length(used) == nobs(fit))
  covariance <- vcov(fit)
  coefficient <- coef(fit)
  table <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(table, c("term", "estimate", "std_error", "statistic", "p_value"))
  interval <- confint(fit)
  table[, `:=`(
    conf_low = interval[term, 1L],
    conf_high = interval[term, 2L]
  )]
  table <- merge(design$term_map, table, by = "term", sort = FALSE)
  clusters <- uniqueN(design$data$city[used])
  preterms <- if (plan_row$dynamic) {
    design$term_map[year < 2005L, term]
  } else {
    character()
  }
  test_sets <- list(
    pre_all = preterms,
    pre_SO2 = if (plan_row$dynamic) {
      design$term_map[year < 2005L & pollutant == "SO2", term]
    } else {
      character()
    },
    pre_COD = if (plan_row$dynamic) {
      design$term_map[year < 2005L & pollutant == "COD", term]
    } else {
      character()
    },
    cross_paths_zero = character()
  )
  if (plan_row$dynamic) {
    for (path_name in unique(design$term_map$path)) {
      test_sets[[paste0("pre_path_", path_name)]] <-
        design$term_map[year < 2005L & path == path_name, term]
    }
  }
  tests <- rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient,
      covariance,
      test_sets[[test_name]],
      clusters
    )[, `:=`(
      test = test_name,
      family_type = fcase(
        test_name == "pre_all", "all_leads",
        test_name %chin% c("pre_SO2", "pre_COD"), "pollutant_leads",
        startsWith(test_name, "pre_path_"), "path_leads",
        default = "cross_paths"
      )
    )]
  }))
  design_diagnostic <- diagnose_design(fit, terms)
  rows_removed <- nrow(data) - nobs(fit)
  metadata <- data.table(
    model_id = plan_row$model_id,
    outcome = plan_row$outcome,
    estimator = plan_row$estimator,
    dynamic = plan_row$dynamic,
    terms = length(terms),
    eligible_rows = nrow(data),
    nobs = nobs(fit),
    firms = uniqueN(design$data[[firm_id]][used]),
    cities = clusters,
    industries = uniqueN(design$data$cic2[used]),
    first_year = min(design$data$year[used]),
    last_year = max(design$data$year[used]),
    reference_year = if (plan_row$dynamic) 2005L else NA_integer_,
    event_years = if (plan_row$dynamic) {
      paste(sort(unique(design$data$year[used])), collapse = ",")
    } else {
      NA_character_
    },
    pre_rows = sum(design$data$year[used] < 2006L),
    post_rows = sum(design$data$year[used] >= 2006L),
    fixed_effect_rows_removed = rows_removed,
    perfect_fit_rows_removed = if (plan_row$estimator == "PPML") rows_removed else 0L,
    within_r2 = if (plan_row$estimator == "OLS") {
      as.numeric(fitstat(fit, "wr2")$wr2)
    } else {
      NA_real_
    }
  )
  result <- list(
    metadata = metadata,
    coefficients = table,
    covariance = covariance,
    tests = tests,
    design = design_diagnostic,
    sample_rows = design$data[[row_id]][used],
    term_map = design$term_map,
    warnings = warnings
  )
  rm(fit, design)
  invisible(gc())
  result
}

#' Fit a pooled binary ladder comparison.
#' @param data Analysis panel.
#' @param plan_row One-row model plan.
#' @param row_id Stable observation identifier.
#' @param firm_id Stable firm identifier.
#' @return Compact auditable model record.
fit_ladder_binary <- function(data, plan_row, row_id, firm_id) {
  outcome <- plan_row$outcome
  groups <- split_groups(plan_row$groups)
  focal_groups <- split_groups(plan_row$focal_groups)
  required <- unique(c(
    outcome, "SO2Target_10pp", "CODTarget_10pp", "I1", "year", "Post",
    "city", "cic2", row_id, firm_id
  ))
  estimation_data <- data[
    I1 %chin% groups & is.finite(get(outcome)),
    ..required
  ]
  if (plan_row$estimator == "PPML") {
    estimation_data <- estimation_data[get(outcome) >= 0]
  }
  target <- paste0(plan_row$pollutant, "Target_10pp")
  estimation_data[, ladder_effect :=
    get(target) * Post * as.integer(I1 %chin% focal_groups)]
  formula <- as.formula(
    paste(outcome, "~ ladder_effect |", fixed_effects),
    env = baseenv()
  )
  warnings <- character()
  fit <- withCallingHandlers({
    if (plan_row$estimator == "PPML") {
      fepois(
        formula,
        data = estimation_data,
        vcov = ~city,
        ssc = small_sample,
        fixef.rm = "perfect_fit",
        glm.iter = 200,
        glm.tol = 1e-8,
        notes = FALSE,
        data.save = FALSE,
        mem.clean = TRUE
      )
    } else {
      feols(
        formula,
        data = estimation_data,
        vcov = ~city,
        ssc = small_sample,
        fixef.rm = "singletons",
        fixef.tol = 1e-8,
        fixef.iter = 10000,
        notes = FALSE,
        data.save = FALSE,
        mem.clean = TRUE
      )
    }
  }, warning = function(condition) {
    warnings <<- c(warnings, conditionMessage(condition))
    invokeRestart("muffleWarning")
  })
  stopifnot(
    identical(names(coef(fit)), "ladder_effect"),
    is.null(fit$collin.var),
    all(is.finite(coef(fit))),
    all(is.finite(se(fit))),
    all(se(fit) > 0)
  )
  if (plan_row$estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
  used <- obs(fit)
  stopifnot(length(used) == nobs(fit))
  table <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(table, c("term", "estimate", "std_error", "statistic", "p_value"))
  interval <- confint(fit)
  table[, `:=`(
    conf_low = interval[term, 1L],
    conf_high = interval[term, 2L],
    path = paste0(tolower(plan_row$pollutant), "_pooled"),
    pollutant = plan_row$pollutant,
    group = plan_row$focal_groups,
    year = NA_integer_
  )]
  actual_groups <- sort(unique(estimation_data$I1[used]))
  stopifnot(setequal(actual_groups, groups))
  metadata <- data.table(
    model_id = plan_row$model_id,
    outcome = outcome,
    estimator = plan_row$estimator,
    dynamic = FALSE,
    terms = 1L,
    eligible_rows = nrow(estimation_data),
    nobs = nobs(fit),
    firms = uniqueN(estimation_data[[firm_id]][used]),
    cities = uniqueN(estimation_data$city[used]),
    industries = uniqueN(estimation_data$cic2[used]),
    first_year = min(estimation_data$year[used]),
    last_year = max(estimation_data$year[used]),
    reference_year = NA_integer_,
    event_years = NA_character_,
    pre_rows = sum(estimation_data$year[used] < 2006L),
    post_rows = sum(estimation_data$year[used] >= 2006L),
    fixed_effect_rows_removed = nrow(estimation_data) - nobs(fit),
    perfect_fit_rows_removed = if (plan_row$estimator == "PPML") {
      nrow(estimation_data) - nobs(fit)
    } else {
      0L
    },
    within_r2 = if (plan_row$estimator == "OLS") {
      as.numeric(fitstat(fit, "wr2")$wr2)
    } else {
      NA_real_
    },
    groups_expected = paste(sort(groups), collapse = "+"),
    groups_observed = paste(actual_groups, collapse = "+")
  )
  result <- list(
    metadata = metadata,
    coefficients = table,
    covariance = vcov(fit),
    tests = data.table(),
    design = diagnose_design(fit, "ladder_effect"),
    sample_rows = estimation_data[[row_id]][used],
    term_map = table[, .(term, path, pollutant, group, year)],
    warnings = warnings
  )
  rm(fit, estimation_data)
  invisible(gc())
  result
}

#' Estimate or reload one prespecified extension model.
#' @param data Analysis panel.
#' @param plan_row One-row model plan.
#' @param row_id Stable observation identifier.
#' @param firm_id Stable firm identifier.
#' @return Compact model record.
run_extension_model <- function(data, plan_row, row_id, firm_id) {
  file <- file.path(work_root, "models", paste0(plan_row$model_id, ".rds"))
  groups <- split_groups(plan_row$groups)
  candidate_rows <- data[
    I1 %chin% groups & is.finite(get(plan_row$outcome)),
    get(row_id)
  ]
  if (plan_row$estimator == "PPML") {
    candidate_rows <- data[
      I1 %chin% groups & is.finite(get(plan_row$outcome)) & get(plan_row$outcome) >= 0,
      get(row_id)
    ]
  }
  signature <- list(
    source_signature = source_signature,
    plan = as.data.frame(plan_row),
    candidate_rows = length(candidate_rows),
    candidate_rows_md5 = digest(candidate_rows, algo = "md5"),
    fixed_effects = fixed_effects
  )
  if (resume && file.exists(file)) {
    payload <- readRDS(file)
    stopifnot(identical(payload$signature, signature))
    record <- payload$record
  } else {
    if (plan_row$model_type == "Ladder") {
      record <- fit_ladder_binary(data, plan_row, row_id, firm_id)
    } else {
      required <- unique(c(
        plan_row$outcome, "SO2Target_10pp", "CODTarget_10pp", "I1", "year",
        "Post", "city", "cic2", row_id, firm_id
      ))
      eligible <- data[
        is.finite(get(plan_row$outcome)),
        ..required
      ]
      if (plan_row$estimator == "PPML") {
        eligible <- eligible[get(plan_row$outcome) >= 0]
      }
      record <- fit_joint_extension(eligible, plan_row, row_id, firm_id)
      record$metadata[, `:=`(
        groups_expected = paste(sort(all_groups), collapse = "+"),
        groups_observed = paste(sort(unique(eligible$I1)), collapse = "+")
      )]
      rm(eligible)
    }
    record$metadata[, `:=`(
      dataset = plan_row$dataset,
      sample = plan_row$sample,
      model_type = plan_row$model_type,
      path_model = plan_row$path_model,
      ladder_stage = plan_row$ladder_stage,
      pollutant_arm = plan_row$pollutant
    )]
    record$design[, `:=`(
      model_id = plan_row$model_id,
      dataset = plan_row$dataset,
      sample = plan_row$sample,
      outcome = plan_row$outcome,
      estimator = plan_row$estimator,
      model_type = plan_row$model_type,
      dynamic = plan_row$dynamic
    )]
    if (nrow(record$coefficients)) {
      record$coefficients[, `:=`(
        model_id = plan_row$model_id,
        dataset = plan_row$dataset,
        sample = plan_row$sample,
        outcome = plan_row$outcome,
        estimator = plan_row$estimator,
        model_type = plan_row$model_type,
        path_model = plan_row$path_model,
        ladder_stage = plan_row$ladder_stage,
        pollutant_arm = plan_row$pollutant,
        dynamic = plan_row$dynamic
      )]
    }
    if (nrow(record$tests)) {
      record$tests[, `:=`(
        model_id = plan_row$model_id,
        dataset = plan_row$dataset,
        sample = plan_row$sample,
        outcome = plan_row$outcome,
        estimator = plan_row$estimator,
        model_type = plan_row$model_type,
        path_model = plan_row$path_model,
        ladder_stage = plan_row$ladder_stage,
        pollutant_arm = plan_row$pollutant,
        dynamic = plan_row$dynamic
      )]
    }
    payload <- list(signature = signature, record = record)
    temporary_file <- tempfile(".model_", tmpdir = dirname(file), fileext = ".rds")
    saveRDS(payload, temporary_file)
    readback <- readRDS(temporary_file)
    stopifnot(identical(readback$signature, signature))
    if (!file.rename(temporary_file, file)) {
      unlink(temporary_file)
      stop("Failed to atomically publish extension model: ", plan_row$model_id)
    }
  }
  model_files <<- c(model_files, file)
  record
}

#' Prepare the preferred ASIF outcomes exactly as in the sealed release.
#' @return Analysis data.table and investment-rate bounds.
prepare_asif <- function() {
  value <- as.data.table(readRDS(input_paths[["asif"]]))
  value[, Post := as.integer(year >= 2006L)]
  rate_bounds <- quantile(
    value[is.finite(investment_rate_change), investment_rate_change],
    c(0.005, 0.995),
    names = FALSE
  )
  value[, `:=`(
    ln_employment = NA_real_,
    ln_real_output = NA_real_,
    ln_real_sales = NA_real_,
    asinh_real_profit = asinh(rprofit),
    asinh_real_va = asinh(rva),
    ln_real_fixed_capital = NA_real_,
    asinh_real_investment = asinh(real_fixed_asset_change),
    investment_rate_change_w005 = fifelse(
      is.finite(investment_rate_change),
      pmax(rate_bounds[1L], pmin(rate_bounds[2L], investment_rate_change)),
      NA_real_
    ),
    investment_rate_change_raw = investment_rate_change
  )]
  value[employment > 0, ln_employment := log(employment)]
  value[routput > 0, ln_real_output := log(routput)]
  value[rsales > 0, ln_real_sales := log(rsales)]
  value[rfixed > 0, ln_real_fixed_capital := log(rfixed)]
  list(data = value, rate_bounds = rate_bounds)
}

#' Prepare CESD target scaling and generated-pollution outcomes.
#' @param path CESD panel path.
#' @return Analysis data.table.
prepare_cesd <- function(path) {
  value <- as.data.table(readRDS(path))
  value[, `:=`(
    SO2Target_10pp = SO2Target / 10,
    CODTarget_10pp = CODTarget / 10,
    Post = as.integer(year >= 2006L),
    asinh_cod_generation = asinh(cod_gen_tons),
    asinh_so2_generation = asinh(so2_gen_tons)
  )]
  value
}

records <- list()
model_files <- character()

asif_prepared <- prepare_asif()
asif <- asif_prepared$data
message("Estimating 72 preferred-ASIF ladder and restricted-four models.")
for (index in model_plan[dataset == "ASIF", which = TRUE]) {
  row <- model_plan[index]
  records[[row$model_id]] <- run_extension_model(asif, row, "record_id", "firm_id")
}
rate_bounds <- asif_prepared$rate_bounds
rm(asif, asif_prepared)
invisible(gc())

cesd <- prepare_cesd(input_paths[["cesd_base"]])
message("Estimating 94 base-CESD ladder and restricted-four models.")
for (index in model_plan[dataset == "CESD" & sample == "base", which = TRUE]) {
  row <- model_plan[index]
  records[[row$model_id]] <- run_extension_model(cesd, row, "source_row", "firm_id")
}
rm(cesd)
invisible(gc())

cesd_zero <- prepare_cesd(input_paths[["cesd_zero"]])
message("Estimating 28 zero-to-missing CESD ladder models.")
for (index in model_plan[dataset == "CESD" & sample == "zero_to_missing", which = TRUE]) {
  row <- model_plan[index]
  records[[row$model_id]] <- run_extension_model(
    cesd_zero,
    row,
    "source_row",
    "firm_id"
  )
}
rm(cesd_zero)
invisible(gc())

metadata <- rbindlist(lapply(records, `[[`, "metadata"), fill = TRUE)
coefficients <- rbindlist(lapply(records, `[[`, "coefficients"), fill = TRUE)
tests <- rbindlist(lapply(records, `[[`, "tests"), fill = TRUE)
design_diagnostics <- rbindlist(lapply(records, `[[`, "design"), fill = TRUE)
warning_rows <- rbindlist(lapply(names(records), function(model_id) {
  values <- records[[model_id]]$warnings
  if (!length(values)) return(NULL)
  data.table(model_id = model_id, warning = values)
}), fill = TRUE)

coefficients[, family_id := paste(
  "coefficient",
  dataset,
  sample,
  estimator,
  model_type,
  fifelse(dynamic, "event", "static"),
  sep = "__"
)]
coefficients[, `:=`(
  family_size = .N,
  p_holm = p.adjust(p_value, "holm")
), by = family_id]
if (nrow(tests)) {
  tests[, family_id := paste(
    "test",
    dataset,
    sample,
    estimator,
    model_type,
    fifelse(dynamic, "event", "static"),
    family_type,
    sep = "__"
  )]
  tests[, `:=`(
    family_size = sum(!is.na(p_value)),
    p_holm = p.adjust(p_value, "holm")
  ), by = family_id]
}

# Full-six/four row contracts and retained-path comparisons.
sample_contracts <- rbindlist(lapply(
  model_plan[model_type == "Joint", model_id],
  function(extension_model_id) {
    plan_row <- model_plan[model_id == extension_model_id]
    full_rows <- base_samples[[plan_row$full_reference_id]]
    four_rows <- records[[extension_model_id]]$sample_rows
    full_metadata <- base_metadata[model_id == plan_row$full_reference_id]
    four_metadata <- metadata[model_id == extension_model_id]
    stopifnot(nrow(full_metadata) == 1L, nrow(four_metadata) == 1L)
    data.table(
      model_id = extension_model_id,
      full_reference_id = plan_row$full_reference_id,
      estimator = plan_row$estimator,
      full_rows = length(full_rows),
      four_rows = length(four_rows),
      identical_order = identical(full_rows, four_rows),
      same_set = length(full_rows) == length(four_rows) && setequal(full_rows, four_rows),
      full_rows_removed = full_metadata$fixed_effect_rows_removed,
      four_rows_removed = four_metadata$fixed_effect_rows_removed,
      perfect_fit_row_difference = if (plan_row$estimator == "PPML") {
        four_metadata$fixed_effect_rows_removed - full_metadata$fixed_effect_rows_removed
      } else {
        0L
      }
    )
  }
))
stopifnot(all(sample_contracts[estimator == "OLS", identical_order & same_set]))

#' Wald test for a general linear restriction matrix.
#' @param coefficient Named coefficient vector.
#' @param covariance Named covariance matrix.
#' @param restriction Restriction matrix with coefficient columns.
#' @param clusters City clusters.
#' @return One-row finite-cluster Wald F result.
test_linear_restriction <- function(coefficient, covariance, restriction, clusters) {
  stopifnot(
    identical(colnames(restriction), names(coefficient)),
    clusters > nrow(restriction)
  )
  difference <- restriction %*% coefficient
  variance <- restriction %*% covariance %*% t(restriction)
  stopifnot(qr(variance)$rank == nrow(restriction))
  statistic <- as.numeric(crossprod(difference, solve(variance, difference))) /
    nrow(restriction)
  data.table(
    f_statistic = statistic,
    df_num = nrow(restriction),
    df_denom = clusters - 1L,
    p_value = pf(statistic, nrow(restriction), clusters - 1L, lower.tail = FALSE)
  )
}

comparison_rows <- list()
restriction_rows <- list()
full_reference_files <- character()
for (index in model_plan[model_type == "Joint", which = TRUE]) {
  plan_row <- model_plan[index]
  full_file <- file.path(base_root, "models", paste0(plan_row$full_reference_id, ".rds"))
  full_reference_files <- c(full_reference_files, full_file)
  full_record <- readRDS(full_file)$record
  four_record <- records[[plan_row$model_id]]
  retained <- merge(
    full_record$coefficients[, .(
      term, path, pollutant, group, year,
      full_estimate = estimate,
      full_std_error = std_error,
      full_p_value = p_value
    )],
    four_record$coefficients[, .(
      term, path, pollutant, group, year,
      four_estimate = estimate,
      four_std_error = std_error,
      four_p_value = p_value
    )],
    by = c("term", "path", "pollutant", "group", "year"),
    sort = FALSE
  )
  stopifnot(
    nrow(retained) == nrow(four_record$coefficients),
    !anyDuplicated(retained[, .(term, path, year)]),
    setequal(retained$term, four_record$coefficients$term)
  )
  retained[, `:=`(
    model_id = plan_row$model_id,
    full_reference_id = plan_row$full_reference_id,
    dataset = plan_row$dataset,
    sample = plan_row$sample,
    outcome = plan_row$outcome,
    estimator = plan_row$estimator,
    dynamic = plan_row$dynamic,
    estimate_change = four_estimate - full_estimate
  )]
  comparison_rows[[plan_row$model_id]] <- retained

  coefficient <- setNames(
    full_record$coefficients$estimate,
    full_record$coefficients$term
  )
  covariance <- full_record$covariance[names(coefficient), names(coefficient), drop = FALSE]
  identity_matrix <- diag(length(coefficient))
  dimnames(identity_matrix) <- list(names(coefficient), names(coefficient))
  omitted_terms <- full_record$term_map[
    path %chin% c("so2_C", "cod_S"), term
  ]
  omitted_matrix <- identity_matrix[omitted_terms, , drop = FALSE]
  retained_terms <- full_record$term_map[
    path %chin% c("so2_S", "so2_B", "cod_C", "cod_B"), term
  ]
  retained_matrix <- identity_matrix[retained_terms, , drop = FALSE]
  equality_rows <- list()
  event_years <- sort(unique(full_record$term_map$year))
  if (plan_row$dynamic) {
    event_years <- event_years[is.finite(event_years)]
    for (event_year in event_years) {
      so2_b <- paste0("so2_B_y", event_year)
      so2_s <- paste0("so2_S_y", event_year)
      cod_b <- paste0("cod_B_y", event_year)
      cod_c <- paste0("cod_C_y", event_year)
      equality_rows[[paste0("SO2_", event_year)]] <-
        identity_matrix[so2_b, ] - identity_matrix[so2_s, ]
      equality_rows[[paste0("COD_", event_year)]] <-
        identity_matrix[cod_b, ] - identity_matrix[cod_c, ]
    }
  } else {
    equality_rows <- list(
      SO2 = identity_matrix["so2_B", ] - identity_matrix["so2_S", ],
      COD = identity_matrix["cod_B", ] - identity_matrix["cod_C", ]
    )
  }
  equality_matrix <- do.call(rbind, equality_rows)
  clusters <- full_record$metadata$cities
  restriction_rows[[paste0(plan_row$model_id, "__omitted")]] <-
    test_linear_restriction(
      coefficient,
      covariance,
      omitted_matrix,
      clusters
    )[, `:=`(
      model_id = plan_row$model_id,
      full_reference_id = plan_row$full_reference_id,
      test = "omitted_cross_paths_zero",
      restrictions = nrow(omitted_matrix)
    )]
  restriction_rows[[paste0(plan_row$model_id, "__equal")]] <-
    test_linear_restriction(
      coefficient,
      covariance,
      equality_matrix,
      clusters
    )[, `:=`(
      model_id = plan_row$model_id,
      full_reference_id = plan_row$full_reference_id,
      test = "both_equals_exclusive",
      restrictions = nrow(equality_matrix)
    )]
  restriction_rows[[paste0(plan_row$model_id, "__retained")]] <-
    test_linear_restriction(
      coefficient,
      covariance,
      retained_matrix,
      clusters
    )[, `:=`(
      model_id = plan_row$model_id,
      full_reference_id = plan_row$full_reference_id,
      test = "retained_paths_zero",
      restrictions = nrow(retained_matrix)
    )]
}
retained_comparisons <- rbindlist(comparison_rows, fill = TRUE)
restriction_tests <- rbindlist(restriction_rows, fill = TRUE)
restriction_tests <- merge(
  restriction_tests,
  model_plan[, .(
    model_id, dataset, sample, outcome, estimator, dynamic
  )],
  by = "model_id",
  all.x = TRUE,
  sort = FALSE
)
restriction_tests[, family_id := paste(
  "restriction",
  dataset,
  sample,
  estimator,
  fifelse(dynamic, "event", "static"),
  test,
  sep = "__"
)]
restriction_tests[, `:=`(
  family_size = .N,
  p_holm = p.adjust(p_value, "holm")
), by = family_id]

transformations <- data.table(
  outcome = c("investment_rate_change_w005", "investment_rate_change_raw"),
  transformation = c("winsorized_0.5_99.5_percent", "unwinsorized"),
  lower_bound = c(rate_bounds[1L], NA_real_),
  upper_bound = c(rate_bounds[2L], NA_real_)
)
sample_rows <- lapply(records, `[[`, "sample_rows")
stopifnot(
  nrow(metadata) == 194L,
  length(records) == 194L,
  length(sample_rows) == 194L,
  !anyDuplicated(metadata$model_id),
  setequal(metadata$model_id, model_plan$model_id),
  setequal(names(sample_rows), model_plan$model_id),
  all(metadata$cities >= 2L),
  nrow(coefficients) == 806L,
  nrow(tests) == 252L,
  nrow(design_diagnostics) == 194L,
  all(design_diagnostics$design_rank == design_diagnostics$design_columns),
  all(is.finite(design_diagnostics$smallest_singular_value)),
  all(design_diagnostics$smallest_singular_value > 0),
  all(is.finite(design_diagnostics$condition_number)),
  nrow(sample_contracts) == 44L,
  uniqueN(sample_contracts$model_id) == 44L,
  nrow(retained_comparisons) == 656L,
  uniqueN(retained_comparisons$model_id) == 44L,
  nrow(restriction_tests) == 132L,
  uniqueN(restriction_tests$model_id) == 44L,
  all(model_plan[model_type == "Joint", model_id] %chin% sample_contracts$model_id),
  all(model_plan[model_type == "Joint", model_id] %chin% retained_comparisons$model_id),
  all(model_plan[model_type == "Joint", model_id] %chin% restriction_tests$model_id),
  nrow(warning_rows) == 0L,
  identical(code_md5, tools::md5sum(code_paths)),
  identical(input_md5, tools::md5sum(input_paths))
)

tables <- list(
  model_plan = model_plan,
  metadata = metadata,
  coefficients = coefficients,
  tests = tests,
  design_diagnostics = design_diagnostics,
  sample_contracts = sample_contracts,
  retained_comparisons = retained_comparisons,
  restriction_tests = restriction_tests,
  transformations = transformations
)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(sample_rows, file.path(work_root, "estimation_samples.rds"))

model_files <- unique(model_files)
expected_model_files <- paste0(model_plan$model_id, ".rds")
stopifnot(
  length(model_files) == 194L,
  identical(sort(basename(model_files)), sort(expected_model_files)),
  identical(
    sort(list.files(file.path(work_root, "models"), pattern = "[.]rds$")),
    sort(expected_model_files)
  )
)
model_md5 <- tools::md5sum(model_files)
names(model_md5) <- basename(model_files)
table_paths <- file.path(work_root, "tables", paste0(names(tables), ".rds"))
table_md5 <- tools::md5sum(table_paths)
names(table_md5) <- basename(table_paths)
table_csv_paths <- file.path(work_root, "tables", paste0(names(tables), ".csv"))
table_csv_md5 <- tools::md5sum(table_csv_paths)
names(table_csv_md5) <- basename(table_csv_paths)
full_reference_files <- unique(full_reference_files)
full_reference_md5 <- tools::md5sum(full_reference_files)
names(full_reference_md5) <- basename(full_reference_files)

manifest <- list(
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  definition = "I1",
  target_scale = base_manifest$target_scale,
  fixed_effects = fixed_effects,
  clustering = "city",
  small_sample = small_sample,
  code_md5 = code_md5,
  input_md5 = input_md5,
  runtime = source_signature$runtime,
  model_md5 = model_md5,
  table_md5 = table_md5,
  table_csv_md5 = table_csv_md5,
  full_reference_md5 = full_reference_md5,
  model_count = nrow(metadata),
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
stopifnot(!dir.exists(final_root))
if (!file.rename(work_root, final_root)) stop("Failed to publish ladder extension.")

verification_environment <- new.env(parent = globalenv())
verification_error <- tryCatch({
  sys.source(
    "scripts/R/98_i1_latest_ladder_verify.R",
    envir = verification_environment,
    keep.source = FALSE
  )
  NULL
}, error = function(condition) condition)
rm(verification_environment)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Ladder verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}
message("Published 194 verified I1 ladder/event extension models to ", final_root, ".")
