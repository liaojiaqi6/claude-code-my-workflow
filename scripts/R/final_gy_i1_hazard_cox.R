# City-stratified Cox robustness for the final-GY I1 five-year exit endpoint.
# Author: Jiaqi Liao research workflow / Codex.
# Exact grouped evaluation of the unweighted Efron partial likelihood.

suppressPackageStartupMessages({
  library(data.table)
  library(Matrix)
  library(survival)
})
set.seed(20261119)
setDTthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

#' Construct the unchanged calendar-year risk sets using integer cell counts.
group_cox_rows <- function(d) {
  stopifnot(all(d$origin_year + 1L == d$year), all(d$event %in% 0:1),
    !anyDuplicated(d[, .(firm_id, year)]),
    all(d[, uniqueN(I1), by = cic2]$V1 == 1L),
    all(d[, uniqueN(SO2Target_10pp) == 1L & uniqueN(CODTarget_10pp) == 1L,
      by = city]$V1))
  cells <- d[, .(at_risk = .N, failures = sum(event)),
    by = .(city, year, cic2, I1, Post, SO2Target_10pp, CODTarget_10pp)]
  setorder(cells, city, year, cic2)
  stopifnot(sum(cells$at_risk) == nrow(d), sum(cells$failures) == sum(d$event),
    !anyDuplicated(cells[, .(city, year, cic2)]))
  cells[, set_id := rleid(city, year)]
  stopifnot(all(cells[, sum(failures), by = set_id]$V1 > 0L))
  cells
}

#' Flag city-industry risk cells that can vanish under a diverging local effect.
local_monotone_cells <- function(cells) {
  cells[, {
    local <- match(cic2, unique(cic2))
    n <- max(local)
    reachable <- diag(TRUE, n)
    for (rows in split(seq_along(local), set_id)) {
      reachable[local[rows[failures[rows] > 0]], local[rows]] <- TRUE
    }
    for (k in seq_len(n)) {
      reachable <- reachable | outer(reachable[, k], reachable[k, ], `&`)
    }
    flag <- logical(.N)
    for (rows in split(seq_along(local), set_id)) {
      event_industry <- local[rows[which(failures[rows] > 0)[1L]]]
      flag[rows] <- !reachable[local[rows], event_industry]
    }
    .(monotone = flag, level = rowSums(reachable)[local])
  }, by = city][, .(monotone, level)]
}

#' Choose one time-constant city-industry reference per co-risk component.
local_references <- function(cells) {
  cells[, .(reference = {
    industry_id <- match(cic2, unique(cic2))
    component <- seq_len(max(industry_id))
    for (available in split(industry_id, set_id)) {
      connected <- unique(component[available])
      component[component %in% connected] <- min(connected)
    }
    industry_id %in% unique(component)
  }), by = city]$reference
}

#' Cache the Efron fractions and within-risk-set information matrix indices.
make_efron_index <- function(cells) {
  set <- cells$set_id
  ix <- split(seq_len(nrow(cells)), set)
  events <- as.integer(rowsum(cells$failures, set, reorder = FALSE))
  numerator_sets <- rep(seq_along(events), events)
  pairs <- do.call(rbind, lapply(ix, function(k) {
    cbind(i = unlist(lapply(seq_along(k), function(j) k[seq_len(j)]), use.names = FALSE),
      j = rep(k, seq_along(k)))
  }))
  list(set = set, events = events, numerator_sets = numerator_sets,
    fractions = (sequence(events) - 1L) / events[numerator_sets],
    left = pairs[, "i"], right = pairs[, "j"])
}

#' Evaluate unweighted Efron likelihood, score and observed information.
evaluate_efron <- function(beta, design, cells, ix, derivatives = TRUE) {
  eta <- as.numeric(design %*% beta)
  shift <- as.numeric(tapply(eta, ix$set, max))
  centered <- eta - shift[ix$set]
  z <- exp(centered)
  nonfailed <- z * (cells$at_risk - cells$failures)
  failed <- z * cells$failures
  nonfailed_total <- as.numeric(rowsum(nonfailed, ix$set, reorder = FALSE))
  failed_total <- as.numeric(rowsum(failed, ix$set, reorder = FALSE))
  set <- ix$numerator_sets
  fraction <- ix$fractions
  denom <- nonfailed_total[set] + (1 - fraction) * failed_total[set]
  if (any(!is.finite(denom) | denom <= 0)) return(list(value = -Inf))
  value <- sum(cells$failures * centered) - sum(log(denom))
  if (!derivatives) return(list(value = value))

  moments <- function(x) as.numeric(rowsum(x, set, reorder = FALSE))[ix$set]
  inv <- 1 / denom
  expected <- nonfailed * moments(inv) + failed * moments((1 - fraction) * inv)
  row_score <- cells$failures - expected

  # Sum diag(p_l) - p_l p_l' over all Efron denominators without expanding firms.
  off <- ix$left != ix$right
  i <- ix$left[off]
  j <- ix$right[off]
  pair_weight <- moments(inv^2)[i] * nonfailed[i] * nonfailed[j] +
    moments((1 - fraction) * inv^2)[i] *
      (nonfailed[i] * failed[j] + failed[i] * nonfailed[j]) +
    moments(((1 - fraction) * inv)^2)[i] * failed[i] * failed[j]
  pairs <- sparseMatrix(i = i, j = j, x = pair_weight, symmetric = TRUE,
    dims = rep(nrow(cells), 2L))
  w <- Diagonal(x = rowSums(pairs)) - pairs
  list(value = value, row_score = row_score, gradient = as.numeric(crossprod(design, row_score)),
    information = forceSymmetric(crossprod(design, w %*% design)))
}

#' Normalize nuisance columns using the partial-likelihood information at zero.
cox_design <- function(cells, dynamic, ix) {
  build <- make_i1_design(cells, hazard_paths, dynamic)
  terms <- build$term_map$term
  center <- function(x) as.integer(interaction(x[[1L]], x[[2L]], drop = TRUE))
  ci <- center(list(cells$city, cells$cic2))
  iy <- center(list(cells$cic2, cells$year))
  refs <- local_references(cells)
  stopifnot(length(refs) == nrow(cells), !any(ci[refs] %in% ci[!refs]))
  local <- sparseMatrix(i = which(!refs), j = match(ci[!refs], unique(ci[!refs])), x = 1,
    dims = c(nrow(cells), uniqueN(ci[!refs])))
  national <- sparseMatrix(i = seq_len(nrow(cells)), j = iy, x = 1,
    dims = c(nrow(cells), max(iy)))
  tx <- Matrix(as.matrix(build$data[, ..terms]), sparse = TRUE)
  colnames(local) <- paste0("ci_", seq_len(ncol(local)))
  colnames(national) <- paste0("iy_", seq_len(ncol(national)))
  design <- cbind(local, national, tx)
  p <- ncol(local)
  q <- ncol(national)
  info <- evaluate_efron(numeric(ncol(design)), design, cells, ix)$information
  a <- Cholesky(info[seq_len(p), seq_len(p)], LDL = FALSE, perm = TRUE)
  shared <- p + seq_len(q + ncol(tx))
  cross <- as.matrix(info[seq_len(p), shared])
  profile <- as.matrix(info[shared, shared]) - crossprod(cross, as.matrix(solve(a, cross)))
  profile <- (profile + t(profile)) / 2
  scales <- sqrt(pmax(diag(profile), max(diag(profile)) * 1e-11))
  scaled <- profile / tcrossprod(scales)
  nuisance <- qr(scaled[seq_len(q), seq_len(q), drop = FALSE], tol = 1e-8)
  indices <- sort(nuisance$pivot[seq_len(nuisance$rank)])
  estimable <- c(indices, q + seq_len(ncol(tx)))
  block <- scaled[estimable, estimable, drop = FALSE]
  condition <- rcond(block)
  stopifnot(is.finite(condition), condition > 1e-10, all(is.finite(chol(block))))
  design <- design[, c(seq_len(p), shared[estimable]), drop = FALSE]
  stopifnot(identical(tail(colnames(design), length(terms)), terms))
  local_keys <- unique(data.table(city = cells$city[!refs], cic2 = cells$cic2[!refs],
    term = colnames(local)[match(ci[!refs], unique(ci[!refs]))]))
  year_keys <- unique(data.table(cic2 = cells$cic2, year = cells$year,
    term = colnames(national)[iy]))[term %in% colnames(design)]
  list(matrix = design, term_map = build$term_map, local_keys = local_keys,
    year_keys = year_keys, local_effects = p,
    industry_year_effects = length(indices), nuisance_aliases = q - length(indices),
    profiled_rcond = condition)
}

#' Verify the finite-contrast partial likelihood on the original risk sets.
verify_monotone_limit <- function(fit, all_cells, boundary, dynamic) {
  build <- make_i1_design(all_cells, hazard_paths, dynamic)
  terms <- build$term_map$term
  contributions <- copy(all_cells)[, `:=`(ci_effect = 0, iy_effect = 0)]
  local <- copy(fit$design$local_keys)[, value := fit$beta[term]]
  annual <- copy(fit$design$year_keys)[, value := fit$beta[term]]
  contributions[local, on = .(city, cic2), ci_effect := i.value]
  contributions[annual, on = .(cic2, year), iy_effect := i.value]
  finite_eta <- as.numeric(as.matrix(build$data[, ..terms]) %*% fit$beta[terms]) +
    contributions$ci_effect + contributions$iy_effect
  stopifnot(isTRUE(all.equal(finite_eta[!boundary$monotone],
    as.numeric(fit$design$matrix %*% fit$beta), tolerance = 1e-9)))
  ix <- make_efron_index(all_cells)
  slope <- subtract_set_reference(boundary$level, ix$set)
  stopifnot(identical(slope < 0, boundary$monotone))
  shift <- c(0, 4, 12, 40)
  likelihood <- vapply(shift, function(k) {
    evaluate_efron(1, Matrix(finite_eta + k * slope, ncol = 1L), all_cells, ix,
      derivatives = FALSE)$value
  }, numeric(1L))
  limit <- fit$loglik[2L]
  stopifnot(all(diff(likelihood) >= -1e-8), abs(tail(likelihood, 1L) - limit) < 1e-8)
  data.table(dynamic = dynamic, offset = shift, log_partial_likelihood = likelihood,
    limit_log_partial_likelihood = limit, gap_to_limit = limit - likelihood)
}

#' Subtract the maximum direction in each risk set.
subtract_set_reference <- function(direction, set) {
  direction - as.numeric(tapply(direction, set, max))[set]
}

#' Fit the grouped Cox model by sparse Newton steps and city-clustered scores.
fit_grouped_cox <- function(cells, dynamic, derivative_check = FALSE) {
  ix <- make_efron_index(cells)
  design <- cox_design(cells, dynamic, ix)
  x <- design$matrix
  terms <- design$term_map$term
  beta <- setNames(numeric(ncol(x)), colnames(x))
  current <- evaluate_efron(beta, x, cells, ix)
  if (derivative_check) {
    h <- 1e-5
    p <- seq_along(beta)
    direction <- cos(p) / sqrt(length(p))
    forward <- evaluate_efron(beta + h * direction, x, cells, ix)
    backward <- evaluate_efron(beta - h * direction, x, cells, ix)
    stopifnot(isTRUE(all.equal(sum(current$gradient * direction),
      (forward$value - backward$value) / (2 * h), tolerance = 1e-6)),
      isTRUE(all.equal(-as.numeric(current$information %*% direction),
        (forward$gradient - backward$gradient) / (2 * h), tolerance = 1e-6)))
  }
  null_loglik <- current$value
  converged <- FALSE
  for (iteration in seq_len(100L)) {
    factor <- tryCatch(Cholesky(current$information, LDL = FALSE, perm = TRUE),
      error = function(e) stop(sprintf("Cox Hessian failed at iteration %d (largest coefficient %.3g): %s",
        iteration, max(abs(beta)), conditionMessage(e)), call. = FALSE))
    step <- as.numeric(solve(factor, current$gradient))
    decrement <- sum(current$gradient * step)
    stopifnot(all(is.finite(step)), is.finite(decrement), decrement >= 0)
    if (max(abs(step)) < 2e-7 && max(abs(current$gradient)) < 1e-5) {
      converged <- TRUE
      break
    }
    # Sparse risk sets can propose very large changes early in Newton iteration.
    # Bound changes in the log hazard contrasts that enter the likelihood.
    risk_step <- as.numeric(x %*% step)
    span <- vapply(split(risk_step, ix$set), function(z) diff(range(z)), numeric(1L))
    shrink <- min(1, 2 / max(span))
    repeat {
      trial <- beta + shrink * step
      proposed <- evaluate_efron(trial, x, cells, ix, derivatives = FALSE)$value
      if (is.finite(proposed) && proposed >= current$value + 1e-4 * shrink * decrement) break
      shrink <- shrink / 2
      if (shrink < 2^-20) {
        stop(sprintf(paste("Grouped Efron line search failed at iteration %d",
          "(score %.3g, step %.3g, predicted gain %.3g, largest coefficient %.3g)."),
          iteration, max(abs(current$gradient)), max(abs(step)), decrement, max(abs(beta))))
      }
    }
    beta <- trial
    current <- evaluate_efron(beta, x, cells, ix)
  }
  if (!converged) stop("Grouped Efron failed the finite-coefficient convergence check.")
  stopifnot(all(is.finite(beta)), max(abs(beta)) < 35)
  targets <- match(terms, names(beta))
  target_identity <- sparseMatrix(i = targets, j = seq_along(targets), x = 1,
    dims = c(ncol(x), length(targets)))
  inv_targets <- as.matrix(solve(factor, target_identity))
  city_id <- match(cells$city, unique(cells$city))
  city_sum <- sparseMatrix(i = city_id, j = seq_len(nrow(cells)), x = current$row_score,
    dims = c(uniqueN(cells$city), nrow(cells)))
  projected_scores <- as.matrix(city_sum %*% x %*% inv_targets)
  robust <- crossprod(projected_scores)
  dimnames(robust) <- list(terms, terms)
  fit <- list(beta = beta, vcov = robust, loglik = c(null_loglik, current$value),
    iterations = iteration, max_gradient = max(abs(current$gradient)),
    max_nuisance = max(abs(beta[-targets])), design = design, projected_scores = projected_scores)
  fit
}

#' Check equality to ordinary unweighted coxph, including city-robust variance.
verify_ordinary_cox <- function(d, dynamic, name) {
  cells <- group_cox_rows(d)
  grouped <- fit_grouped_cox(cells, dynamic, derivative_check = TRUE)
  idx <- match(paste(d$city, d$year, d$cic2), paste(cells$city, cells$year, cells$cic2))
  stopifnot(!anyNA(idx))
  y <- data.frame(start = d$origin_year, stop = d$year, event = d$event, city = d$city)
  x <- grouped$design$matrix
  check <- cbind(y, as.data.frame(as.matrix(x[idx, , drop = FALSE])))
  formula <- reformulate(c(colnames(x), "strata(city)"), "Surv(start, stop, event)")
  reference <- coxph(formula, data = check, ties = "efron", cluster = city,
    singular.ok = FALSE, control = coxph.control(eps = 1e-11, iter.max = 70L))
  terms <- grouped$design$term_map$term
  beta_error <- max(abs((coef(reference) - grouped$beta)))
  v_error <- max(abs(vcov(reference)[terms, terms] - grouped$vcov))
  ll_error <- max(abs(reference$loglik - grouped$loglik))
  stopifnot(identical(names(coef(reference)), names(grouped$beta)),
    beta_error < 2e-5, v_error < 2e-5, ll_error < 1e-6)
  data.table(fixture = name, dynamic = dynamic, n = nrow(d), failures = sum(d$event),
    max_coefficient_error = beta_error, max_robust_covariance_error = v_error,
    max_loglik_error = ll_error)
}

# Run this stage only after the published complementary log-log seal passes.
run_cox_stage <- function() {
clog <- file.path(hazard_root, "cloglog")
clog_manifest <- verify_hazard_stage(clog)
root <- file.path(hazard_root, "cox")
stopifnot(!dir.exists(root))
work <- tempfile(".cox_", tmpdir = hazard_root)
dir.create(work)
code <- c("scripts/R/final_gy_i1_hazard_cox.R", "scripts/R/final_gy_i1_hazard_helpers.R",
  "scripts/R/i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(code)
d <- readRDS(file.path(clog, "estimation_panel.rds"))
clog_fits <- readRDS(file.path(clog, "models.rds"))
stopifnot(identical(d$transition_id, clog_fits$static$cloglog$transition_ids),
  identical(d$transition_id, clog_fits$event$cloglog$transition_ids))

message("Checking grouped Efron against ordinary Cox on tied annual fixtures.")
fixture <- CJ(city = 1:14, cic2 = 1:5, year = 2002:2009, replicate = 1:16)
policy <- data.table(city = 1:14, so2 = runif(14L, -1, 3), cod = runif(14L, -1, 2))
fixture[policy, on = "city", `:=`(SO2Target_10pp = i.so2, CODTarget_10pp = i.cod)]
fixture[, `:=`(I1 = c("S", "C", "B", "N", "N")[cic2],
  origin_year = year - 1L, Post = as.integer(year >= 2006L),
  transition_id = .I, firm_id = .I)]
fixture[, event := as.integer(replicate <= sample(2:7, 1L)), by = .(city, cic2, year)]
verification <- rbindlist(list(
  verify_ordinary_cox(fixture, FALSE, "Synthetic tied intervals"),
  verify_ordinary_cox(fixture, TRUE, "Synthetic tied intervals")
))
print(verification)
all_cells <- group_cox_rows(d)
boundary <- local_monotone_cells(all_cells)
monotone <- boundary$monotone
excluded_cells <- all_cells[monotone]
cells <- all_cells[!monotone]
limit_panel <- d[!excluded_cells, on = .(city, year, cic2)]
message("Local monotone likelihood: ", sum(monotone), " cells, ",
  sum(excluded_cells$at_risk), " transitions and ", sum(excluded_cells$failures), " exits.")
set_support <- all_cells[, .(at_risk = sum(at_risk), events = sum(failures),
  industries = .N), by = .(city, year)]
limit_support <- cells[, .(limit_at_risk = sum(at_risk), limit_industries = .N), by = .(city, year)]
set_support[limit_support, on = .(city, year),
  `:=`(limit_at_risk = i.limit_at_risk, limit_industries = i.limit_industries)]
stopifnot(all(excluded_cells$failures == 0), all(set_support$limit_at_risk >= set_support$events),
  !anyNA(set_support), sum(set_support$events > 1L) > 0L, sum(cells$failures) == sum(d$event),
  nrow(limit_panel) == nrow(d) - sum(excluded_cells$at_risk),
  setequal(limit_panel$city, d$city))

records <- lapply(c(FALSE, TRUE), function(dynamic) {
  message("Fitting city-stratified grouped Efron Cox, dynamic = ", dynamic)
  fit <- fit_grouped_cox(cells, dynamic)
  map <- fit$design$term_map
  record <- hazard_record(limit_panel, map, fit$beta[map$term], fit$vcov,
    "City-stratified Cox (limit)", dynamic)
  record$diagnostics_limit <- verify_monotone_limit(fit, all_cells, boundary, dynamic)
  corrections <- c("iterations", "max_gradient", "max_nuisance", "loglik")
  record$diagnostics <- c(fit[corrections], fit$design[c("local_effects",
    "industry_year_effects", "nuisance_aliases", "profiled_rcond")])
  record$nuisance <- fit$beta[!names(fit$beta) %in% map$term]
  record$projected_city_scores <- fit$projected_scores
  record
})
names(records) <- c("static", "event")
stopifnot(identical(records$static$transition_ids, limit_panel$transition_id),
  identical(records$event$transition_ids, limit_panel$transition_id))
print(records$event$tests)
saveRDS(records, file.path(work, "models.rds"))
saveRDS(all_cells, file.path(work, "grouped_risk_cells.rds"))
saveRDS(d[excluded_cells, on = .(city, year, cic2), .(transition_id, firm_id, city, year, cic2)],
  file.path(work, "zero_weight_rows.rds"))
fwrite(excluded_cells, file.path(work, "zero_weight_risk_cells.csv"))
fwrite(rbindlist(lapply(records, `[[`, "diagnostics_limit")), file.path(work, "limit_validation.csv"))
saveRDS(set_support, file.path(work, "risk_sets.rds"))
saveRDS(verification, file.path(work, "efron_validation.rds"))
fwrite(verification, file.path(work, "efron_validation.csv"))
fwrite(set_support, file.path(work, "risk_sets.csv"))
stopifnot(identical(clog_manifest, verify_hazard_stage(clog)),
  identical(code_md5, tools::md5sum(code)))
seal_hazard_stage(work, root, list(passed = TRUE, code_md5 = code_md5,
  cloglog_manifest_md5 = tools::md5sum(file.path(clog, "manifest.rds")),
  session = sessionInfo()))
message("Published verified city-stratified Cox estimates.")
}

if (sys.nframe() == 0L) run_cox_stage()
