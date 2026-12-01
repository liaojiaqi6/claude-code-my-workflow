# Final-GY I1 exit hazard helpers for sample contracts, design and inference.
# Author: Jiaqi Liao research workflow / Codex.

source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

hazard_root <- "output/exit_final_GY_I1_hazards_20261119"
archived_root <- "output/exit_final_GY_20261119"
hazard_paths <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L), group = rep(c("S", "C", "B"), 2L)
)
hazard_fe <- "city^year + cic2^year + city^cic2"

#' Validate the exact published artifacts that supply starting rows and estimates.
read_archived_i1_exit <- function() {
  gate <- file.path(archived_root, "gate", "manifest.rds")
  models <- file.path(archived_root, "results", "manifest.rds")
  g <- readRDS(gate)
  m <- readRDS(models)
  stopifnot(isTRUE(g$passed), isTRUE(m$passed), identical(m$gate_md5, tools::md5sum(gate)))
  transition_file <- file.path(archived_root, "gate", "transitions.rds")
  model_files <- c("estimation_row_membership.rds", "tables/samples.rds",
    "tables/coefficients.rds", "tables/tests.rds")
  files <- c(transition_file, file.path(archived_root, "results", model_files))
  checks <- tools::md5sum(files)
  stopifnot(identical(unname(checks),
    unname(c(g$artifacts[transition_file], m$artifacts[model_files]))))
  t <- readRDS(files[1L])
  ids <- readRDS(files[2L])$admin_exit_w5
  d <- t[ids, .(transition_id, firm_id, origin_year, year, city, cic2, I1, Post,
    SO2Target_10pp = SO2, CODTarget_10pp = COD, event = admin_exit_w5)]
  stopifnot(identical(d$transition_id, ids), nrow(d) == 1210914L,
    uniqueN(d$firm_id) == 271737L, uniqueN(d$city) == 305L, sum(d$event) == 15678L,
    !anyNA(d), !anyDuplicated(d[, .(firm_id, year)]), all(d$event %in% 0:1),
    all(d$year == d$origin_year + 1L), all(d$Post == as.integer(d$year >= 2006L)),
    setequal(d$year, 2002:2009), setequal(d$I1, c("S", "C", "B", "N")))
  exit_rows <- d[event == 1L, .(firm_id, terminal = year)]
  stopifnot(!anyDuplicated(exit_rows$firm_id),
    nrow(d[exit_rows, on = "firm_id"][year > terminal]) == 0L)
  list(data = d,
    benchmark_samples = readRDS(files[3L])[definition == "I1" & outcome == "admin_exit_w5"],
    benchmark_coefficients =
      readRDS(files[4L])[definition == "I1" & outcome == "admin_exit_w5"],
    benchmark_tests = readRDS(files[5L])[definition == "I1" & outcome == "admin_exit_w5"],
    input_md5 = c(tools::md5sum(c(gate, models)), checks))
}

#' Remove fixed-effect levels whose binomial intercept diverges, recursively.
#' @param d Binary-outcome starting rows.
#' @return Retained indices and one mutually exclusive reason per removed row.
prune_hazard_fe <- function(d) {
  # Group codes must align with the original row order.
  codes <- list(
    city_year = as.integer(interaction(d$city, d$year, drop = TRUE)),
    industry_year = as.integer(interaction(d$cic2, d$year, drop = TRUE)),
    city_industry = as.integer(interaction(d$city, d$cic2, drop = TRUE))
  )
  levels <- vapply(codes, max, integer(1))
  active <- seq_len(nrow(d))
  removed <- list()
  repeat {
    cause <- rep(NA_character_, length(active))
    for (name in names(codes)) {
      z <- codes[[name]][active]
      events <- tabulate(z[d$event[active] == 1L], nbins = levels[[name]])[z]
      counts <- tabulate(z, nbins = levels[[name]])[z]
      take <- is.na(cause) & (events == 0L | events == counts)
      cause[take] <- paste0(name, ifelse(events[take] == 0L, "_zero", "_all_exit"))
    }
    hit <- !is.na(cause)
    if (!any(hit)) break
    removed[[length(removed) + 1L]] <- d[active[hit], .(
      transition_id, firm_id, city, cic2, year, I1, event
    )][, `:=`(iteration = length(removed) + 1L, reason = cause[hit])]
    active <- active[!hit]
    stopifnot(length(active) > 0L)
  }
  list(used = active, removed = rbindlist(removed))
}

#' Apply the same model-form inference and exact lead blocks to either hazard fit.
hazard_record <- function(d, term_map, beta, variance, estimator, dynamic, warnings = character()) {
  term <- term_map$term
  stopifnot(identical(names(beta), term), identical(rownames(variance), term),
    identical(colnames(variance), term), all(is.finite(beta)), all(is.finite(variance)),
    all(diag(variance) > 0))
  clusters <- uniqueN(d$city)
  df <- clusters - 1L
  se <- sqrt(diag(variance))
  critical <- qt(0.975, df)
  coef <- copy(term_map)[, `:=`(
    estimate = unname(beta), std_error = unname(se),
    conf_low = unname(beta - critical * se), conf_high = unname(beta + critical * se),
    p_value = unname(2 * pt(-abs(beta / se), df)),
    estimator = estimator, dynamic = dynamic
  )]
  if (estimator != "OLS (hazard rows)") {
    coef[, `:=`(hazard_ratio = exp(estimate), hr_low = exp(conf_low), hr_high = exp(conf_high))]
  }
  tests <- data.table()
  if (dynamic) {
    m <- term_map[year %in% 2002:2004]
    blocks <- c(list(pre_all = m$term, pre_SO2 = m[pollutant == "SO2", term],
      pre_COD = m[pollutant == "COD", term]),
      setNames(lapply(hazard_paths$path, function(p) m[path == p, term]),
        paste0("pre_path_", hazard_paths$path)))
    stopifnot(identical(lengths(blocks), setNames(c(18L, 9L, 9L, rep(3L, 6L)), names(blocks))))
    tests <- rbindlist(lapply(names(blocks), function(name) {
      selected <- blocks[[name]]
      v <- variance[selected, selected, drop = FALSE]
      scaled <- cov2cor(v)
      rank <- qr(scaled, tol = 1e-9)$rank
      statistic <- NA_real_
      if (rank == length(selected) && df >= rank) {
        whitened <- forwardsolve(t(chol(scaled)), beta[selected] / sqrt(diag(v)))
        statistic <- sum(whitened^2) / length(selected)
      }
      data.table(test = name, df_num = length(selected), df_denom = df, covariance_rank = rank,
        f_statistic = statistic, p_value = pf(statistic, length(selected), df, lower.tail = FALSE))
    }))
    tests[, family := fcase(test == "pre_all", "omnibus",
      test %chin% c("pre_SO2", "pre_COD"), "pollutant", default = "path")]
    tests[, p_holm := if (.BY$family == "omnibus") NA_real_ else p.adjust(p_value, "holm"),
      by = family]
    tests[, estimator := estimator]
  }
  summary <- data.table(estimator = estimator, dynamic = dynamic, transitions = nrow(d),
    firms = uniqueN(d$firm_id), cities = clusters, events = sum(d$event))
  list(coefficients = coef, tests = tests, summary = summary, covariance = variance,
    transition_ids = d$transition_id, warnings = warnings)
}

#' Seal a stage and publish into its own fresh directory.
seal_hazard_stage <- function(work, final, metadata) {
  stopifnot(!dir.exists(final))
  files <- list.files(work, recursive = TRUE)
  metadata$artifacts <- setNames(unname(tools::md5sum(file.path(work, files))), files)
  stopifnot(length(files) > 0L, !anyNA(metadata$artifacts))
  saveRDS(metadata, file.path(work, "manifest.rds"))
  stopifnot(file.rename(work, final),
    identical(unname(metadata$artifacts),
      unname(tools::md5sum(file.path(final, names(metadata$artifacts))))))
}

#' Read a completed stage after checking every sealed file.
verify_hazard_stage <- function(root) {
  m <- readRDS(file.path(root, "manifest.rds"))
  stopifnot(isTRUE(m$passed),
    identical(unname(m$artifacts), unname(tools::md5sum(file.path(root, names(m$artifacts))))),
    identical(m$code_md5, tools::md5sum(names(m$code_md5))))
  m
}
