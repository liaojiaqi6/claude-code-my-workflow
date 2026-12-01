# Helpers for the versioned latest-ASIF I1 regression release.
# Functions only: this file performs no I/O when sourced.

#' Joint zero test using the full city-clustered covariance matrix.
#' @param coefficient Named coefficient vector.
#' @param covariance Named covariance matrix.
#' @param selected Exact coefficients under the null.
#' @param clusters Number of city clusters.
#' @return One-row data.table with a finite-cluster Wald F test.
test_i1_zero <- function(coefficient, covariance, selected, clusters) {
  selected <- intersect(selected, names(coefficient))
  if (!length(selected)) {
    return(data.table::data.table(
      f_statistic = NA_real_,
      df_num = 0L,
      df_denom = clusters - 1L,
      p_value = NA_real_
    ))
  }
  estimate <- coefficient[selected]
  variance <- covariance[selected, selected, drop = FALSE]
  stopifnot(
    clusters > length(selected),
    !anyNA(estimate),
    qr(variance)$rank == length(selected)
  )
  statistic <- as.numeric(crossprod(estimate, solve(variance, estimate))) /
    length(selected)
  data.table::data.table(
    f_statistic = statistic,
    df_num = length(selected),
    df_denom = clusters - 1L,
    p_value = stats::pf(
      statistic,
      length(selected),
      clusters - 1L,
      lower.tail = FALSE
    )
  )
}

#' Create static or event-study I1 interaction columns.
#' @param data Estimation data.table with group and 10pp targets.
#' @param paths Treatment-path dictionary.
#' @param dynamic Whether to create year-specific interactions.
#' @param reference_year Omitted event-study year.
#' @return List containing modified data and exact term map.
make_i1_design <- function(data, paths, dynamic, reference_year = 2005L) {
  value <- data.table::copy(data)
  if (dynamic) {
    stopifnot(reference_year %in% value$year)
    years <- setdiff(sort(unique(value$year)), reference_year)
    term_map <- paths[rep(seq_len(.N), each = length(years))]
    term_map[, year := rep(years, times = nrow(paths))]
    term_map[, term := paste0(path, "_y", year)]
  } else {
    term_map <- data.table::copy(paths)
    term_map[, `:=`(year = NA_integer_, term = path)]
  }
  for (index in seq_len(nrow(term_map))) {
    target <- paste0(term_map$pollutant[index], "Target_10pp")
    group_name <- term_map$group[index]
    time_value <- if (dynamic) {
      as.integer(value$year == term_map$year[index])
    } else {
      value$Post
    }
    value[, (term_map$term[index]) :=
      get(target) * as.integer(I1 == group_name) * time_value]
  }
  list(data = value, term_map = term_map)
}

#' Fit one fixed-effect I1 model and return a compact auditable record.
#' @param data Eligible estimation rows.
#' @param outcome Outcome column.
#' @param paths Treatment-path dictionary.
#' @param dynamic Whether this is an event-study model.
#' @param model_id Stable model identifier.
#' @param row_id Stable row-ID column.
#' @param firm_id Firm-ID column.
#' @param estimator Either OLS or PPML.
#' @param fixed_effects fixest fixed-effect string.
#' @param small_sample fixest small-sample configuration.
#' @return Compact model record without the full fitted data.
fit_i1_model <- function(
    data,
    outcome,
    paths,
    dynamic,
    model_id,
    row_id,
    firm_id,
    estimator,
    fixed_effects,
    small_sample) {
  required_columns <- unique(c(
    outcome,
    "SO2Target_10pp",
    "CODTarget_10pp",
    "I1",
    "year",
    "Post",
    "city",
    "cic2",
    row_id,
    firm_id
  ))
  stopifnot(all(required_columns %in% names(data)))
  estimation_data <- data[, ..required_columns]
  design <- make_i1_design(estimation_data, paths, dynamic)
  terms <- design$term_map$term
  formula <- stats::as.formula(paste(
    outcome,
    "~",
    paste(terms, collapse = " + "),
    "|",
    fixed_effects
  ), env = baseenv())
  warnings <- character()
  fit <- withCallingHandlers({
    if (estimator == "PPML") {
      fixest::fepois(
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
      fixest::feols(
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
    identical(names(stats::coef(fit)), terms),
    is.null(fit$collin.var),
    all(is.finite(stats::coef(fit))),
    all(is.finite(fixest::se(fit))),
    all(fixest::se(fit) > 0)
  )
  if (estimator == "PPML") stopifnot(isTRUE(fit$convStatus))
  used <- fixest::obs(fit)
  stopifnot(length(used) == nobs(fit))
  covariance <- stats::vcov(fit)
  coefficient <- stats::coef(fit)
  table <- data.table::as.data.table(fixest::coeftable(fit), keep.rownames = "term")
  data.table::setnames(
    table,
    c("term", "estimate", "std_error", "statistic", "p_value")
  )
  interval <- stats::confint(fit)
  table[, `:=`(
    conf_low = interval[term, 1L],
    conf_high = interval[term, 2L]
  )]
  table <- merge(design$term_map, table, by = "term", sort = FALSE)
  clusters <- data.table::uniqueN(design$data$city[used])
  preterms <- if (dynamic) design$term_map[year < 2005L, term] else character()
  cross_terms <- design$term_map[path %chin% c("so2_C", "cod_S"), term]
  test_sets <- list(
    pre_all = preterms,
    pre_SO2 = if (dynamic) {
      design$term_map[year < 2005L & pollutant == "SO2", term]
    } else {
      character()
    },
    pre_COD = if (dynamic) {
      design$term_map[year < 2005L & pollutant == "COD", term]
    } else {
      character()
    },
    cross_paths_zero = cross_terms
  )
  if (dynamic) {
    for (path_name in unique(design$term_map$path)) {
      test_sets[[paste0("pre_path_", path_name)]] <-
        design$term_map[year < 2005L & path == path_name, term]
    }
  }
  tests <- data.table::rbindlist(lapply(names(test_sets), function(test_name) {
    test_i1_zero(
      coefficient,
      covariance,
      test_sets[[test_name]],
      clusters
    )[, `:=`(
      test = test_name,
      family_type = data.table::fcase(
        test_name == "pre_all", "all_leads",
        test_name %chin% c("pre_SO2", "pre_COD"), "pollutant_leads",
        startsWith(test_name, "pre_path_"), "path_leads",
        default = "cross_paths"
      )
    )]
  }))
  metadata <- data.table::data.table(
    model_id = model_id,
    outcome = outcome,
    estimator = estimator,
    dynamic = dynamic,
    terms = length(terms),
    eligible_rows = nrow(data),
    nobs = nobs(fit),
    firms = data.table::uniqueN(design$data[[firm_id]][used]),
    cities = clusters,
    industries = data.table::uniqueN(design$data$cic2[used]),
    first_year = min(design$data$year[used]),
    last_year = max(design$data$year[used]),
    reference_year = if (dynamic) 2005L else NA_integer_,
    event_years = if (dynamic) {
      paste(sort(unique(design$data$year[used])), collapse = ",")
    } else {
      NA_character_
    },
    pre_rows = sum(design$data$year[used] < 2006L),
    post_rows = sum(design$data$year[used] >= 2006L),
    fixed_effect_rows_removed = nrow(data) - nobs(fit),
    within_r2 = if (estimator == "OLS") {
      as.numeric(fixest::fitstat(fit, "wr2")$wr2)
    } else {
      NA_real_
    }
  )
  result <- list(
    metadata = metadata,
    coefficients = table,
    covariance = covariance,
    tests = tests,
    sample_rows = design$data[[row_id]][used],
    term_map = design$term_map,
    warnings = warnings
  )
  rm(fit, design, estimation_data)
  invisible(gc())
  result
}
