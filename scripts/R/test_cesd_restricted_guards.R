# Numerical and provenance checks for restricted CESD steps 1–3.
# Author: project research workflow / Codex; date: 2026-10-22.
# Inputs: saved script-25 panel, model records, inference and report artifacts.
# Outputs: aggregate verification CSV/RDS; no model or input changes.

# 0. Setup --------------------------------------------------------------------
library(data.table)
library(fixest)
set.seed(42)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
out_dir <- "output/cesd_restricted_steps"
bundle <- readRDS(file.path(out_dir, "results.rds"))
panel <- as.data.table(readRDS(file.path(out_dir, "analysis_panel.rds")))
samples <- readRDS(file.path(out_dir, "estimation_samples.rds"))
preparation <- readRDS(file.path(out_dir, "preparation.rds"))
original <- as.data.table(readRDS("output/cesd_pollution_behavior/cesd_stayer_panel.rds"))
flags <- readRDS("output/cesd_observation_count/counts.rds")$existing_sample_flags
checks <- list()

#' Record a reproducibility assertion and stop on failure.
#' @param label Descriptive check label.
#' @param condition Logical scalar/vector; NA is failure.
#' @return NULL invisibly.
check_guard <- function(label, condition) {
  passed <- isTRUE(all(condition))
  checks[[length(checks) + 1L]] <<- data.table(check = label, passed = passed)
  if (!passed) stop("Restricted CESD guard failed: ", label)
  invisible(NULL)
}

# 1. Independently reconstruct the selected firm-year membership ---------------
selected <- flags[keep_literal == TRUE]
eligible <- selected[, .(eligible = any(year < 2006L) & any(year >= 2006L)), by = firm_CESD]
selected <- selected[firm_CESD %in% eligible[eligible == TRUE, firm_CESD]]
expected <- merge(original[, .(firm_CESD, year, source_row)],
  selected[, .(firm_CESD, year)], by = c("firm_CESD", "year"))
check_guard("Exact independently reconstructed row identities",
  setequal(panel$source_row, expected$source_row))
check_guard("153580 selected rows and 24815 firms",
  nrow(panel) == 153580L & uniqueN(panel$firm_CESD) == 24815L)
check_guard("Unique firm-year and source-row keys",
  !anyDuplicated(panel[, .(firm_CESD, year)]) & !anyDuplicated(panel$source_row))
check_guard("Every selected firm retains pre and post observations",
  panel[, any(year < 2006L) & any(year >= 2006L), by = firm_CESD]$V1)
check_guard("Literal requested rule, not an accidental positivity filter",
  all(panel$keep_literal) & sum(!panel$keep_positive) == 1L &
    all(is.na(panel[keep_positive == FALSE, so2_tons])) &
    all(is.na(panel[keep_positive == FALSE, ln_so2_intensity])))
check_guard("305 starting cities", uniqueN(panel$city) == 305L)
check_guard("Partial histories retained, not a whole-firm exclusion",
  original[firm_CESD %in% panel$firm_CESD, .N] > nrow(panel))
check_guard("Recomputed observed years match retained histories",
  panel[, all(observed_years == .N), by = firm_CESD]$V1)
matched <- original[match(panel$source_row, source_row)]
for (variable in c("city", "cic2", "I1", "I3", "SO2Target", "CODTarget",
  bundle$outcomes$outcome)) check_guard(paste("Unchanged source variable", variable),
    isTRUE(all.equal(panel[[variable]], matched[[variable]], check.attributes = FALSE)))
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

# 3. Independently recalculate Wald tests via Cholesky whitening ----------------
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
    grepl("may introduce selection bias", html, fixed = TRUE))
result <- rbindlist(checks)
fwrite(result, file.path(out_dir, "tables", "verification_checks.csv"))
saveRDS(result, file.path(out_dir, "verification_checks.rds"))
message("Passed ", nrow(result), " restricted-CESD verification checks.")
