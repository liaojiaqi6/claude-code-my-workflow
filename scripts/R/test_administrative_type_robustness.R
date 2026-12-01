# Scoped unit and output-contract tests for administrative-type robustness.
# Author: project research workflow / Codex; date: 2026-10-26.
# No estimation or source-panel writes; --results checks a completed run.
library(data.table)
library(fixest)
set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
expressions <- c(parse("scripts/R/39_administrative_type_robustness.R"),
  parse("scripts/R/39_administrative_type_verify.R"))
for (expression in expressions) {
  if (is.call(expression) && identical(expression[[1]], as.name("<-")) &&
      is.symbol(expression[[2]]) && as.character(expression[[2]]) %in%
        c("test_zero", "strip_environments", "estimate_model", "assert_converged")) {
    eval(expression)
  }
}
tests <- data.table(test = character(), passed = logical())

#' Assert a test and record its outcome.
#' @param name Test identifier.
#' @param value Logical assertion.
#' @return NULL invisibly.
check <- function(name, value) {
  stopifnot(isTRUE(value))
  tests <<- rbind(tests, data.table(test = name, passed = TRUE))
  invisible(NULL)
}

#' Verify a deliberately invalid input is rejected.
#' @param code Unevaluated expression.
#' @return TRUE if evaluation raises an error.
rejects <- function(code) inherits(try(force(code), silent = TRUE), "try-error")

record <- list(model = data.table(model_id = "synthetic", dataset = "fixture",
  sample = "Full", definition = "I1", outcome = "y", dynamic = TRUE, cities = 30L),
  coefficients = data.table(term = c("a", "b", "c"), estimate = c(2, 1, 0)),
  covariance = diag(3))
dimnames(record$covariance) <- list(c("a", "b", "c"), c("a", "b", "c"))
test <- test_zero(record, c("a", "b"), "known", "fixture")
check("Known Wald F", identical(test$f_statistic, 2.5))
check("Finite-cluster denominator", test$df_num == 2 && test$df_denom == 29)
check("Known upper-tail p", identical(test$p_value, pf(2.5, 2, 29, lower.tail = FALSE)))
check("Zero null p=1", test_zero(record, "c", "zero", "fixture")$p_value == 1)
check("Missing coefficient rejected", rejects(test_zero(record, "d", "x", "fixture")))
check("Duplicate restriction rejected",
  rejects(test_zero(record, c("a", "a"), "x", "fixture")))
singular <- record
singular$covariance[,] <- 1
check("Rank deficient covariance rejected",
  rejects(test_zero(singular, c("a", "b"), "x", "fixture")))
few_clusters <- record
few_clusters$model <- copy(record$model)
few_clusters$model[, cities := 2L]
check("Too few clusters rejected",
  rejects(test_zero(few_clusters, c("a", "b"), "x", "fixture")))
signature <- list(design = list(paths = as.data.frame(data.table(path = c("S", "C", "B"))),
  outcomes = data.frame(outcome = "y"), small_sample = ssc()))
check("Signature survives serialization",
  identical(signature, unserialize(serialize(signature, NULL))))
formula <- local({ private_marker <- 1; y ~ x })
clean <- strip_environments(list(formula = formula, nested = list(env = new.env())))
check("Formula environment stripped", identical(environment(clean$formula), baseenv()))
check("Nested environment stripped", identical(clean$nested$env, baseenv()))

# Exercise the actual fitting/cache helper on a small synthetic four-group panel.
private_dir <- tempfile("admin_type_fixture_")
dir.create(file.path(private_dir, "models"), recursive = TRUE)
arguments <- character()
fixed_effects <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")
solvers <- list(ASIF = list(fixef.rm = "singletons", fixef.tol = 1e-8,
  fixef.iter = 10000L, nthreads = 1L))
municipalities <- c(1100L, 1200L, 3100L, 5000L)
fixture <- CJ(city = c(municipalities, 1301:1328), cic2 = 13:16, year = 2001:2009)
targets <- data.table(city = unique(fixture$city), so2 = rnorm(32), cod = rnorm(32))
fixture <- merge(fixture, targets, by = "city")
fixture[, `:=`(firm_id = paste(city, cic2), source_row = .I, Post = as.integer(year >= 2006),
  group = c("S", "C", "B", "N")[cic2 - 12L], y = rnorm(.N))]
fixture_terms <- character()
event_terms <- character()
for (pollutant in c("so2", "cod")) for (g in c("S", "C", "B")) {
  term <- paste0(pollutant, "_", g)
  fixture_terms <- c(fixture_terms, term)
  fixture[, (term) := get(pollutant) * Post * as.integer(group == g)]
  for (event_year in setdiff(2001:2009, 2005)) {
    event_term <- paste0(term, "_y", event_year)
    event_terms <- c(event_terms, event_term)
    fixture[, (event_term) := get(pollutant) * as.integer(year == event_year) *
      as.integer(group == g)]
  }
}
static_fixture <- estimate_model(fixture, fixture_terms, "ASIF", "Full", "I1", "y")
event_fixture <- estimate_model(fixture, event_terms, "ASIF", "Full", "I1", "y", TRUE)
check("Synthetic static/event identical rows",
  identical(static_fixture$sample_rows, event_fixture$sample_rows))
check("Static/event year extraction", all(is.na(static_fixture$coefficients$year)) &&
  setequal(event_fixture$coefficients$year, setdiff(2001:2009, 2005)))
check("48 dynamic coefficients identified", nrow(event_fixture$coefficients) == 48)
arguments <- "--resume"
cached <- estimate_model(fixture, fixture_terms, "ASIF", "Full", "I1", "y")
check("Actual fit cache signature roundtrip",
  identical(cached$signature, static_fixture$signature))
check("No literal data retained in saved fit call",
  identical(cached$fit$call$data, as.name("estimation_data")))
check("Compact synthetic fit", as.numeric(object.size(cached$fit)) < 100000)
for (fixture_record in list(static_fixture, event_fixture)) {
  check(paste("Serialized record size", fixture_record$model$model_id),
    length(serialize(fixture_record, NULL)) < 1000000L)
}
original_signature <- signature
signature$design$changed <- TRUE
check("Changed run signature rejected",
  rejects(estimate_model(fixture, fixture_terms, "ASIF", "Full", "I1", "y")))
signature <- original_signature
check("Converged fixture accepted", assert_converged(static_fixture)$convergence_verified)
bad_convergence <- static_fixture
bad_convergence$fit$convStatus <- FALSE
check("Nonconverged cached fit rejected at output gate", rejects(assert_converged(bad_convergence)))
bad_iterations <- event_fixture
bad_iterations$fit$iterations[1] <- bad_iterations$fit$fixef.iter
check("Iteration-limit fit rejected", rejects(assert_converged(bad_iterations)))
bad_warning <- event_fixture
bad_warning$warnings <- "Demeaning algorithm: convergence failed"
check("Warning-bearing fit rejected", rejects(assert_converged(bad_warning)))

if ("--results" %in% commandArgs(trailingOnly = TRUE)) {
  root <- "output/administrative_type_robustness_20261026"
  bundle <- readRDS(file.path(root, "results.rds"))
  tab <- bundle$tables
  check("Completed bundle", isTRUE(bundle$complete))
  check("Estimator code unchanged", identical(bundle$signature$code,
    tools::md5sum(names(bundle$signature$code))))
  check("Inputs unchanged", identical(bundle$signature$inputs,
    tools::md5sum(names(bundle$signature$inputs))))
  current_hashes <- unname(tools::md5sum(tab$preservation$file))
  check("Historical preservation", nrow(tab$preservation) > 0L && !anyNA(current_hashes) &&
    identical(tab$preservation$md5_before, current_hashes))
  expected_exclusions <- c(1522, 1525, 1529, 2224, 2327, 4228, 4331, 5132, 5133,
    5134, 5222, 5223, 5224, 5226, 5227, 5323, 5325, 5326, 5328, 5329, 5331, 6523, 6531)
  check("Exact 23 end-2005 exclusions",
    setequal(tab$excluded_jurisdictions$city, expected_exclusions))
  check("All 4 municipalities in both base panels", all(tab$sample_flow$municipalities == 4))
  check("120 fits, 360 static slopes", nrow(tab$model_samples) == 120L &&
    nrow(tab$static_coefficients) == 360L)
  check("Complete validation coverage", nrow(tab$validation) == 120L &&
    !anyDuplicated(tab$validation$model_id) &&
    setequal(tab$validation$model_id, tab$model_samples$model_id))
  restricted_ids <- tab$model_samples[sample == "Restricted", model_id]
  restricted_checks <- tab$validation[model_id %in% restricted_ids]
  check("Full/restricted sample nesting", nrow(restricted_checks) == 60L &&
    all(restricted_checks$restricted_exact_subset %in% TRUE))
  check("Static/event membership", all(tab$validation$static_event_rows_identical))
  check("All design ranks", all(tab$model_samples$terms == tab$model_samples$design_rank))
  check("No source row IDs exported", !any(vapply(tab, function(x)
    any(c("source_row", "firm_id", "firm_CESD", "sample_rows") %in% names(x)), logical(1))))
  check("Model cache hashes", identical(tab$model_index$md5,
    unname(tools::md5sum(tab$model_index$private_file))))
  joint <- tab$pretrend_tests[test == "all_leads"]
  check("24 restrictions in all 60 joint tests", nrow(joint) == 60L && all(joint$df_num == 24))
  for (dataset_name in c("ASIF", "CESD")) for (sample_name in c("Full", "Restricted")) {
    static <- tab$static_coefficients[dataset == dataset_name & sample == sample_name]
    check(paste("Static Holm", dataset_name, sample_name),
      isTRUE(all.equal(static$p_holm, p.adjust(static$p_value, "holm"))))
    event_tests <- tab$pretrend_tests[dataset == dataset_name & sample == sample_name]
    for (family_name in unique(event_tests$family)) {
      family <- event_tests[family == family_name]
      check(paste("Event Holm", dataset_name, sample_name, family_name),
        isTRUE(all.equal(family$p_holm, p.adjust(family$p_value, "holm"))))
    }
  }
  # Independently recompute all reported F tests from private saved covariances.
  all_tests <- rbindlist(list(tab$pretrend_tests, tab$static_tests))
  for (id in unique(all_tests$model_id)) {
    model_path <- tab$model_index[model_id == id, private_file]
    fit <- readRDS(model_path)
    selected_tests <- all_tests[model_id == id]
    for (i in seq_len(nrow(selected_tests))) {
      selected <- strsplit(selected_tests$tested_terms[i], ";", fixed = TRUE)[[1]]
      positions <- match(selected, fit$coefficients$term)
      beta <- fit$coefficients$estimate[positions]
      variance <- fit$covariance[positions, positions, drop = FALSE]
      # Cholesky whitening computes the same quadratic form without matrix inversion.
      whitened <- forwardsolve(t(chol(variance)), beta)
      f <- sum(whitened^2) / length(beta)
      p <- pf(f, length(beta), fit$model$cities - 1, lower.tail = FALSE)
      check(paste("Wald recomputation", id, selected_tests$test[i]),
        isTRUE(all.equal(f, selected_tests$f_statistic[i], tolerance = 1e-9)) &&
          isTRUE(all.equal(p, selected_tests$p_value[i], tolerance = 1e-9)))
    }
  }
  saveRDS(tests, file.path(root, "guard_tests.rds"))
  fwrite(tests, file.path(root, "tables", "guard_tests.csv"))
}
message(nrow(tests), "/", nrow(tests), " checks passed.")
