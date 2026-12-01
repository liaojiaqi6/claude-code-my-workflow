# Numerical and provenance checks for zeros-as-missing CESD steps 1–3.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: saved script-26 panel, model records, inference and report artifacts.
# Outputs: aggregate verification CSV/RDS; no model or input changes.

# 0. Setup --------------------------------------------------------------------
library(data.table)
library(fixest)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
out_dir <- "output/cesd_zero_missing_steps"
bundle <- readRDS(file.path(out_dir, "results.rds"))
panel <- as.data.table(readRDS(file.path(out_dir, "analysis_panel.rds")))
samples <- readRDS(file.path(out_dir, "estimation_samples.rds"))
preparation <- readRDS(file.path(out_dir, "preparation.rds"))
original <- as.data.table(readRDS("output/cesd_pollution_behavior/cesd_stayer_panel.rds"))
checks <- list()

#' Record a reproducibility assertion and stop on failure.
#' @param label Descriptive check label.
#' @param condition Logical scalar/vector; NA is failure.
#' @return NULL invisibly.
check_guard <- function(label, condition) {
  passed <- isTRUE(all(condition))
  checks[[length(checks) + 1L]] <<- data.table(check = label, passed = passed)
  if (!passed) stop("Zero-missing CESD guard failed: ", label)
  invisible(NULL)
}

# 1. Independently reconstruct pollutant-specific cell recoding -----------------
setorder(panel, source_row)
setorder(original, source_row)
check_guard("Exact original base-panel row identities",
  identical(panel$source_row, original$source_row))
check_guard("318926 base rows, 48048 firms and 305 cities",
  nrow(panel) == 318926L & uniqueN(panel$firm_CESD) == 48048L &
    uniqueN(panel$city) == 305L)
check_guard("Unique firm-year and source-row keys",
  !anyDuplicated(panel[, .(firm_CESD, year)]) & !anyDuplicated(panel$source_row))
check_guard("Original firms retain observed pre and post periods",
  panel[, any(year < 2006L) & any(year >= 2006L), by = firm_CESD]$V1)
changed_columns <- c("cod_emis", "so2_emis", "cod_tons", "so2_tons", "cod_intensity",
  "so2_intensity", "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity")
for (variable in setdiff(names(original), changed_columns))
  check_guard(paste("Unchanged source variable", variable),
    identical(panel[[variable]], original[[variable]]))
for (pollutant in c("cod", "so2")) {
  emission <- paste0(pollutant, "_emis")
  expected <- original[[emission]]
  zero <- is.finite(expected) & expected == 0
  expected[zero] <- NA_real_
  check_guard(paste(pollutant, "only originally zero values newly missing"),
    identical(panel[[emission]], expected))
  check_guard(paste(pollutant, "recoding flags exact"),
    identical(panel[[paste0(pollutant, "_zero_recoded")]], zero))
  check_guard(paste(pollutant, "tonnes recomputed"),
    identical(panel[[paste0(pollutant, "_tons")]], expected / 1000))
  expected_intensity <- rep(NA_real_, nrow(panel))
  available <- is.finite(expected) & is.finite(panel$output_CESD) & panel$output_CESD > 0
  expected_intensity[available] <- expected[available] / panel$output_CESD[available]
  check_guard(paste(pollutant, "intensity recomputed"),
    identical(as.numeric(panel[[paste0(pollutant, "_intensity")]]), expected_intensity))
  check_guard(paste(pollutant, "log emissions positive only"),
    identical(panel[[paste0("ln_", pollutant)]], log(expected)))
  check_guard(paste(pollutant, "log intensity positive only"),
    identical(as.numeric(panel[[paste0("ln_", pollutant, "_intensity")]]),
      log(expected_intensity)))
  # Explicit matching avoids a data.table column/local name collision.
  audit_index <- match(toupper(pollutant), bundle$tables$zero_recode_audit$pollutant)
  audit <- bundle$tables$zero_recode_audit[audit_index]
  check_guard(paste(pollutant, "audit counts"), audit$zeros_recoded == sum(zero) &
    audit$missing_after == sum(!is.finite(expected)) &
    audit$positive_readings == sum(is.finite(expected)))
}
check_guard("Valid COD retained alongside missing SO2",
  panel[is.finite(cod_emis) & !is.finite(so2_emis), .N] == 59992L)
check_guard("Valid SO2 retained alongside missing COD",
  panel[is.finite(so2_emis) & !is.finite(cod_emis), .N] == 72970L)
for (variable in bundle$outcomes$outcome) {
  available <- panel[is.finite(get(variable))]
  period <- available[, .(pre = any(year < 2006L), post = any(year >= 2006L)), by = firm_CESD]
  row <- bundle$tables$outcome_availability[outcome == variable]
  check_guard(paste(variable, "independent availability counts"),
    nrow(available) == row$eligible_rows & uniqueN(available$firm_CESD) == row$firms &
      sum(period$pre & period$post) == row$firms_with_both_periods)
}
for (hashes in list(bundle$input_hashes, bundle$original_source_hashes,
  preparation$panel_hash, preparation$preparation_code, bundle$provenance$code)) {
  check_guard(paste("Hashes unchanged:", paste(names(hashes), collapse = ";")),
    identical(hashes, tools::md5sum(names(hashes))))
}
check_guard("Original industry and city stayer restrictions",
  panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_CESD]$V1)
check_guard("Policy timing and target scaling unchanged", all(panel$Post ==
  as.integer(panel$year >= 2006L)) & bundle$target_scale == 10)
check_guard("All expected I1 group codes", all(panel$I1 == fcase(
  panel$cic2 %in% c(22, 26, 28), "B", panel$cic2 %in% c(25, 31, 32, 33), "S",
  panel$cic2 %in% c(13, 14, 15, 27), "C", default = "N")))
check_guard("All expected I3 group codes", all(panel$I3 == fcase(
  panel$cic2 %in% c(17, 22, 26, 32), "B", panel$cic2 %in% c(25, 31, 33), "S",
  panel$cic2 %in% c(13, 14, 15), "C", default = "N")))

# 2. Verify every recorded fit and sample --------------------------------------
models <- bundle$tables$model_samples
coefficients <- bundle$tables$coefficients
check_guard("312 static and four event fits", models[dynamic == FALSE, .N] == 312L &
  models[dynamic == TRUE, .N] == 4L)
check_guard("672 static and 192 event coefficients",
  coefficients[dynamic == FALSE, .N] == 672L & coefficients[dynamic == TRUE, .N] == 192L)
check_guard("No nonfinite estimates or standard errors", is.finite(coefficients$estimate) &
  is.finite(coefficients$std_error) & coefficients$std_error > 0)
check_guard("Full rank for every model", models$rank == models$terms)
check_guard("Four 24-lead pretrend tests", nrow(bundle$tables$primary_pretrends) == 4L &
  all(bundle$tables$primary_pretrends$df_num == 24L))
for (id in models$model_id) {
  model <- models[model_id == id]
  record <- readRDS(file.path(out_dir, "models", paste0(id, ".rds")))
  rows <- samples[[id]]
  actual <- panel[match(rows, source_row)]
  b <- coefficients[model_id == id]
  check_guard(paste(id, "membership"), !anyNA(actual$source_row) & !anyDuplicated(rows) &
    length(rows) == model$nobs & identical(rows, record$sample_rows) & nobs(record$fit) == model$nobs)
  check_guard(paste(id, "finite outcomes and support"), all(is.finite(actual[[model$outcome]])) &
    uniqueN(actual$city) == model$cities & uniqueN(actual$firm_CESD) == model$firms &
    sum(actual$Post == 0L) == model$pre_rows & sum(actual$Post == 1L) == model$post_rows)
  both_periods <- actual[, any(year < 2006L) & any(year >= 2006L), by = firm_CESD]$V1
  check_guard(paste(id, "actual pre/post-support count"),
    sum(both_periods) == model$firms_with_both_periods)
  if (model$outcome %in% c("cod_tons", "so2_tons")) {
    check_guard(paste(id, "emission zeros absent"), all(actual[[model$outcome]] > 0))
    if (model$specification == "Full_six") {
      opposite <- if (model$outcome == "cod_tons") "so2_tons" else "cod_tons"
      check_guard(paste(id, "opposite-pollutant missing rows retained"),
        any(!is.finite(actual[[opposite]])))
      check_guard(paste(id, "no additional complete-prepost filter"),
        sum(both_periods) < length(both_periods))
    }
  }
  check_guard(paste(id, "fit provenance"), identical(record$signature$provenance,
    bundle$provenance))
  check_guard(paste(id, "coefficients and covariance"), isTRUE(all.equal(b$estimate,
    unname(coef(record$fit)[b$term]))) & isTRUE(all.equal(b$std_error,
    unname(sqrt(diag(bundle$covariances[[id]]))[b$term]))))
  check_guard(paste(id, "reloaded compact-fit covariance round trip"),
    identical(vcov(record$fit), record$covariance) &
      identical(record$covariance, bundle$covariances[[id]]))
  check_guard(paste(id, "confidence intervals contain estimates"),
    b$conf_low <= b$estimate & b$estimate <= b$conf_high)
  if (model$estimator == "PPML") {
    check_guard(paste(id, "PPML converged and outcomes nonnegative"),
      isTRUE(record$fit$convStatus) & all(actual[[model$outcome]] >= 0))
    check_guard(paste(id, "PPML percent conversion"),
      max(abs(b$pct_change - 100 * expm1(b$estimate))) < 1e-10)
  }
  if (!model$dynamic) {
    spec <- bundle$specs[[model$specification]]
    check_guard(paste(id, "intended groups and regressors"),
      setequal(actual[[model$definition]], spec$groups) & setequal(b$term, spec$terms))
    comparison_spec <- if (identical(spec$groups, c("S", "C", "B", "N"))) "SO2_broad" else
      if (endsWith(model$specification, "_joint")) sub("_joint$", "", model$specification) else NA
    if (!is.na(comparison_spec)) {
      comparison_id <- paste(model$definition, model$outcome, comparison_spec, sep = "_")
      check_guard(paste(id, "nested actual rows identical"), identical(rows, samples[[comparison_id]]))
    }
  } else {
    comparison_id <- paste(model$definition, model$outcome, "Full_six", sep = "_")
    check_guard(paste(id, "event/static actual rows identical"),
      identical(rows, samples[[comparison_id]]))
    check_guard(paste(id, "event reference and full year coverage"),
      setequal(b$year, setdiff(2001:2009, 2005L)) & nrow(b[year < 2005]) == 24L)
  }
  rm(record)
}

# 3. Unchanged outcomes reproduce the original CESD full-joint estimates --------
prior <- readRDS("output/cesd_pollution_behavior/results.rds")
prior_samples <- readRDS("output/cesd_pollution_behavior/estimation_samples.rds")
unchanged_outcomes <- setdiff(bundle$outcomes$outcome, c("cod_tons", "so2_tons"))
replication <- list()
for (definition in bundle$definitions) for (outcome in unchanged_outcomes) {
  id <- paste(definition, outcome, "Full_six", sep = "_")
  prior_id <- paste(definition, outcome, "static", sep = "_")
  new_b <- coefficients[model_id == id]
  old_b <- prior$tables$coefficients[model_id == prior_id]
  check_guard(paste(id, "unchanged-outcome original actual rows"),
    identical(samples[[id]], prior_samples[[prior_id]]))
  check_guard(paste(id, "unchanged-outcome original coefficients"),
    nrow(old_b) == 6L & isTRUE(all.equal(new_b$estimate,
      old_b$estimate[match(new_b$term, old_b$term)], tolerance = 1e-7)))
  old_v <- prior$covariances[[prior_id]]
  new_v <- bundle$covariances[[id]]
  check_guard(paste(id, "unchanged-outcome original covariance"),
    isTRUE(all.equal(new_v, old_v, tolerance = 1e-7)))
  replication[[id]] <- data.table(model_id = id,
    max_coefficient_difference = max(abs(new_b$estimate -
      old_b$estimate[match(new_b$term, old_b$term)])),
    max_covariance_difference = max(abs(new_v - old_v)))
}
replication <- rbindlist(replication)
fwrite(replication, file.path(out_dir, "tables", "unchanged_outcome_replication.csv"))
saveRDS(replication, file.path(out_dir, "unchanged_outcome_replication.rds"))

# 4. Independently recalculate Wald tests via Cholesky whitening ----------------
wald <- rbindlist(list(bundle$tables$wald_tests, bundle$tables$primary_pretrends))
for (index in seq_len(nrow(wald))) {
  row <- wald[index]
  b <- coefficients[model_id == row$model_id]
  covariance <- bundle$covariances[[row$model_id]]
  terms <- rownames(covariance)
  identity <- diag(length(terms))
  dimnames(identity) <- list(terms, terms)
  cross <- if (row$test != "overall_pretrend") identity[c("so2_C", "cod_S"), , drop = FALSE]
  equal <- if (row$test != "overall_pretrend") rbind(
    identity["so2_B", ] - identity["so2_S", ], identity["cod_B", ] - identity["cod_C", ])
  restriction <- switch(row$test,
    all_SO2_zero = identity[c("so2_S", "so2_C", "so2_B"), , drop = FALSE],
    all_COD_zero = identity[c("cod_S", "cod_C", "cod_B"), , drop = FALSE],
    cross_exposure_zero = cross, both_equals_exclusive = equal,
    broad_two_term_restrictions = rbind(cross, equal),
    overall_pretrend = identity[b[year < 2005, term], , drop = FALSE])
  estimate <- b$estimate[match(terms, b$term)]
  difference <- restriction %*% estimate
  restricted_vcov <- restriction %*% covariance %*% t(restriction)
  whitened <- forwardsolve(t(chol(restricted_vcov)), difference)
  f_statistic <- sum(whitened ^ 2) / nrow(restriction)
  check_guard(paste(row$model_id, row$test, "independent Wald check"),
    abs(f_statistic - row$f_statistic) < 1e-7 &
      abs(pf(f_statistic, row$df_num, row$df_denom, lower.tail = FALSE) - row$p_value) < 1e-10)
}
for (test_name in unique(wald$test)) {
  selected <- wald[test == test_name]
  check_guard(paste(test_name, "Holm family"),
    isTRUE(all.equal(selected$p_holm, p.adjust(selected$p_value, "holm"))))
}
full <- bundle$tables$full_joint_coefficients
check_guard("Primary/secondary Holm family sizes", identical(sort(as.integer(table(full$family))),
  c(24L, 120L)))
for (family_name in unique(full$family)) {
  selected <- full[family == family_name]
  check_guard(paste(family_name, "Holm correction"),
    isTRUE(all.equal(selected$p_holm, p.adjust(selected$p_value, "holm"))))
}
check_guard("Expected report and figures exist", all(file.exists(file.path(out_dir,
  c("overview.html", "figures/industry_ladder.png", "figures/full_joint_emissions.png",
    "figures/cod_tons_event.png", "figures/so2_tons_event.png")))))
check_guard("28 publication tables in each format",
  length(list.files(file.path(out_dir, "tables"), pattern = "[.]html$")) == 28L &
  length(list.files(file.path(out_dir, "tables"), pattern = "[.]tex$")) == 28L)
html <- paste(readLines(file.path(out_dir, "overview.html"), warn = FALSE), collapse = "\n")
links <- regmatches(html, gregexpr("(?<=href=')[^']+|(?<=src=')[^']+", html, perl = TRUE))[[1]]
check_guard("All report-linked tables and figures exist",
  length(links) > 0L & all(file.exists(file.path(out_dir, links))))
check_guard("Report discloses actual-sample and outcome-selection limits",
  grepl("Actual regression samples differ", html, fixed = TRUE) &
    grepl("may introduce selection bias", html, fixed = TRUE) &
    grepl("No additional outcome-specific pre/post restriction", html, fixed = TRUE) &
    grepl("Generation, prevalidated removed/generated shares", html, fixed = TRUE))
check_guard("No estimation warnings", nrow(bundle$tables$model_warnings) == 0L)
result <- rbindlist(checks)
fwrite(result, file.path(out_dir, "tables", "verification_checks.csv"))
saveRDS(result, file.path(out_dir, "verification_checks.rds"))
message("Passed ", nrow(result), " zero-missing CESD verification checks.")
