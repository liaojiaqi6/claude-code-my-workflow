# Continuous I1 Cox robustness: exact grouped Efron likelihood, calendar time.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: signed preflight and five-year exit risk sets; frozen reference.
# Outputs: same-row raw/log Cox coefficient records and validation artifacts.

source("scripts/R/final_gy_i1_continuous_estimate.R", encoding = "UTF-8")
set.seed(20261126)

#' Build a full-rank nuisance basis with an exact within-risk-set alias check.
continuous_cox_design <- function(cells, dynamic, ix, ctx, scale, shape) {
  build <- make_continuous_design(cells, ctx, scale, shape, dynamic)
  terms <- build$term_map$term
  ci <- as.integer(interaction(cells$city, cells$cic2, drop = TRUE))
  iy <- as.integer(interaction(cells$cic2, cells$year, drop = TRUE))
  refs <- local_references(cells)
  stopifnot(!any(ci[refs] %in% ci[!refs]), any(!refs))
  local_index <- match(ci[!refs], unique(ci[!refs]))
  local <- sparseMatrix(i = which(!refs), j = local_index, x = 1,
    dims = c(nrow(cells), max(local_index)))
  annual <- sparseMatrix(i = seq_len(nrow(cells)), j = iy, x = 1,
    dims = c(nrow(cells), max(iy)))
  treatment <- as.matrix(build$data[, ..terms])
  s <- sqrt(colSums(treatment^2 * cells$at_risk) / sum(cells$at_risk))
  stopifnot(all(s > 0), all(is.finite(s)))
  treatment <- Matrix(sweep(treatment, 2L, s, "/"), sparse = TRUE)
  colnames(local) <- paste0("ci_", seq_len(ncol(local)))
  colnames(annual) <- paste0("iy_", seq_len(ncol(annual)))
  x <- cbind(local, annual, treatment)
  p <- ncol(local)
  q <- ncol(annual)
  local_ix <- seq_len(p)
  joint <- p + seq_len(q + ncol(treatment))

  # Profile out the city-industry block. The Schur complement reveals
  # aliases in the industry-year dummy basis, conditional on Efron risk sets.
  info <- evaluate_efron(numeric(ncol(x)), x, cells, ix)$information
  a <- Cholesky(info[local_ix, local_ix], LDL = FALSE, perm = TRUE)
  b <- as.matrix(info[local_ix, joint])
  profiled <- as.matrix(info[joint, joint]) - crossprod(b, as.matrix(solve(a, b)))
  profiled <- (profiled + t(profiled)) / 2
  norm <- sqrt(pmax(diag(profiled), max(diag(profiled)) * 1e-11))
  r <- profiled / tcrossprod(norm)
  pivot <- suppressWarnings(chol(r[seq_len(q), seq_len(q), drop = FALSE],
    pivot = TRUE, tol = 1e-8))
  keep <- sort(attr(pivot, "pivot")[seq_len(attr(pivot, "rank"))])
  omit <- setdiff(seq_len(q), keep)
  nuisance <- c(local_ix, p + keep)
  alias_error <- 0
  if (length(omit)) {
    n <- Cholesky(info[nuisance, nuisance], LDL = FALSE, perm = TRUE)
    b_alias <- solve(n, as.matrix(info[nuisance, p + omit, drop = FALSE]))
    residual <- as.matrix(annual[, omit, drop = FALSE] - x[, nuisance] %*% b_alias)
    reference <- match(cells$set_id, cells$set_id)
    alias_error <- max(abs(residual - residual[reference, , drop = FALSE]))
  }
  policy <- c(keep, q + seq_len(ncol(treatment)))
  reduced <- r[policy, policy, drop = FALSE]
  reciprocal_condition <- rcond(reduced)
  stopifnot(alias_error < 1e-7, is.finite(reciprocal_condition),
    reciprocal_condition > 1e-10, all(is.finite(chol(reduced))))
  x <- x[, c(local_ix, joint[policy])]
  stopifnot(identical(tail(colnames(x), length(terms)), terms))
  list(matrix = x, term_map = build$term_map, treatment_scale = s,
    nuisance_aliases = length(omit), alias_error = alias_error, rcond = reciprocal_condition)
}

#' Reuse the signed Efron solver, binding only this analysis's design function.
fit_with_continuous_cox <- function(cells, ctx, scale, shape, dynamic, derivative = FALSE) {
  fit_scoped <- fit_grouped_cox
  environment(fit_scoped) <- new.env(parent = environment(fit_grouped_cox))
  environment(fit_scoped)$cox_design <- function(cells, dynamic, ix) {
    continuous_cox_design(cells, dynamic, ix, ctx, scale, shape)
  }
  fit <- fit_scoped(cells, dynamic, derivative_check = derivative)
  terms <- fit$design$term_map$term
  s <- fit$design$treatment_scale[terms]
  stopifnot(length(s) == length(terms), !anyNA(s))
  fit$unscaled_beta <- fit$beta[terms] / s
  fit$unscaled_vcov <- fit$vcov / tcrossprod(s)
  fit
}

#' Compare both forms to the ordinary individual-row Efron model.
continuous_cox_fixture <- function(ctx) {
  d <- CJ(city = 1:19, cic2 = c(6L, 13:17, 22L, 31L, 44L, 45L),
    year = 2002:2009, replicate = 1:8)
  p <- data.table(city = 1:19, SO2Target_10pp = runif(19, -2, 4),
    CODTarget_10pp = runif(19, 0, 4))
  d[p, on = "city", `:=`(SO2Target_10pp = i.SO2Target_10pp, CODTarget_10pp = i.CODTarget_10pp)]
  d[, `:=`(I1 = ctx$ref$I1[match(cic2, ctx$ref$cic2)], origin_year = year - 1L,
    Post = as.integer(year >= policy_year), firm_id = .I)]
  d[, event := as.integer(replicate <= sample(2:6, 1L)), by = .(city, cic2, year)]
  cells <- group_cox_rows(d)
  idx <- match(paste(d$city, d$year, d$cic2), paste(cells$city, cells$year, cells$cic2))
  stopifnot(!anyNA(idx))
  checks <- list()
  for (scale in forms) for (dynamic in c(FALSE, TRUE)) {
    fit <- fit_with_continuous_cox(cells, ctx, scale, "joint6", dynamic, derivative = TRUE)
    x <- fit$design$matrix
    micro <- cbind(d[, .(start = origin_year, end = year, event, city)],
      as.data.frame(as.matrix(x[idx, , drop = FALSE])))
    formula <- reformulate(c(colnames(x), "strata(city)"), "Surv(start, end, event)")
    cmp <- coxph(formula, micro, ties = "efron", cluster = city, singular.ok = FALSE,
      control = coxph.control(eps = 1e-10, toler.chol = 1e-12, iter.max = 100L))
    terms <- fit$design$term_map$term
    s <- fit$design$treatment_scale[terms]
    beta_error <- max(abs(coef(cmp)[terms] / s - fit$unscaled_beta))
    vc_error <- max(abs(vcov(cmp)[terms, terms] / tcrossprod(s) - fit$unscaled_vcov))
    ll_error <- max(abs(cmp$loglik - fit$loglik))
    stopifnot(identical(names(coef(cmp)), names(fit$beta)), beta_error < 2e-6,
      vc_error < 2e-6, ll_error < 2e-7)
    checks[[length(checks) + 1L]] <- data.table(scale = scale, dynamic = dynamic,
      n = nrow(d), events = sum(d$event), beta_error = beta_error, vcov_error = vc_error,
      log_likelihood_error = ll_error)
  }
  rbindlist(checks)
}

#' Fit raw Cox models first, then the same log specifications on finite rows.
run_continuous_cox <- function() {
  ctx <- read_continuous_inputs()
  preflight <- file.path(continuous_root, "preflight")
  raw <- file.path(continuous_root, "raw")
  log <- file.path(continuous_root, "log")
  in_manifests <- file.path(c(preflight, raw, log), "manifest.rds")
  previous <- lapply(c(preflight, raw, log), read_continuous_stage)
  checks <- hash_sha(in_manifests)
  stopifnot(identical(previous[[2L]]$signature$preflight, checks[1L]),
    identical(previous[[3L]]$signature$preflight, checks[1L]),
    identical(previous[[3L]]$signature$raw, checks[2L]))
  code <- hash_sha(c(estimation_code, "scripts/R/final_gy_i1_continuous_cox.R"))
  for (m in previous) stopifnot(identical(m$signature$code, code[estimation_code]))
  pre <- readRDS(file.path(preflight, "preflight.rds"))
  plan <- pre$model_plan[estimator == "Cox"]
  stopifnot(uniqueN(plan$group_id) == 1L)
  id <- plan$group_id[1L]
  g <- readRDS(file.path(preflight, "groups", paste0(id, ".rds")))
  d <- g$micro
  stopifnot(identical(digest(d$row_id, algo = "sha256"), pre$membership[group_id == id, sha]))
  cells <- group_cox_rows(d)
  stopifnot(!any(local_monotone_cells(cells)$monotone))
  final <- file.path(continuous_root, "cox")
  work <- tempfile(".cox_", tmpdir = continuous_root)
  stopifnot(!file.exists(final), !file.exists(work))
  dir.create(work, recursive = TRUE)
  fixture <- continuous_cox_fixture(ctx)
  saveRDS(fixture, file.path(work, "efron_fixture.rds"))
  fwrite(fixture, file.path(work, "efron_fixture.csv"))
  rec <- list()
  for (scale in forms) for (i in seq_len(nrow(plan))) {
    job <- copy(plan[i])[, scale := scale]
    message("Cox: ", scale, "/", job$shape, "/", if (job$dynamic) "event" else "static")
    fit <- fit_with_continuous_cox(cells, ctx, scale, job$shape, job$dynamic)
    diag <- c(fit[c("iterations", "max_gradient", "max_nuisance", "loglik")],
      fit$design[c("nuisance_aliases", "alias_error", "rcond")])
    record <- continuous_record(job, d, fit$design$term_map,
      fit$unscaled_beta, fit$unscaled_vcov, diag)
    record$row_ids <- NULL
    rec[[paste(scale, job$job_id, sep = "__")]] <- record
  }
  tab <- continuous_tables(rec)
  risk <- cells[, .(at_risk = sum(at_risk), events = sum(failures), industries = .N),
    by = .(city, year)]
  stopifnot(sum(risk$at_risk) == nrow(d), sum(risk$events) == sum(d$event),
    nrow(tab$samples) == nrow(plan) * length(forms), all(is.finite(tab$coefficients$p_value)),
    identical(checks, hash_sha(in_manifests)), identical(code, hash_sha(names(code))))
  saveRDS(rec, file.path(work, "models.rds"))
  saveRDS(risk, file.path(work, "risk_sets.rds"))
  fwrite(risk, file.path(work, "risk_sets.csv"))
  saveRDS(tab, file.path(work, "tables.rds"))
  for (nm in names(tab)) fwrite(tab[[nm]], file.path(work, paste0(nm, ".csv")), bom = TRUE)
  publish_continuous(work, final, list(stage = "cox", code = code, input_manifests = checks,
    source_pins = ctx$source_pins, packages = c(survival = as.character(packageVersion("survival")),
      Matrix = as.character(packageVersion("Matrix")))), list(models = nrow(tab$samples)))
  message("Verified and published 12 continuous Cox fits.")
}

if (sys.nframe() == 0L) run_continuous_cox()
