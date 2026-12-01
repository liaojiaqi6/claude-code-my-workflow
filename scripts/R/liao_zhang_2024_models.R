# Liao and Zhang (2024) employment reconstruction and joint-target comparison
# Environmental Regulations and Firm Behavior, Renmin University of China
# Run from the repository root after building the final-GY panel and industry flags.
# All regressions use the published FE structure and province-industry clustered SEs.
# Inputs and outputs are relative to the repository root. An optional argument selects
# a fresh result directory for a replay. A completed earlier run is preserved.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(fixest)
library(digest)
library(jsonlite)
set.seed(20261127)
setFixest_nthreads(4)
setDTthreads(4)

run_dir <- "output/liao_zhang_2024_employment_run"
data_path <- file.path(run_dir, "sample", "estimation_panel.rds")
exposure_path <- file.path(run_dir, "exposure", "industry_exposure.csv")
policy_path <- "output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv"
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
destination <- if (length(args)) args[1L] else file.path(run_dir, "models")
if (file.exists(destination)) stop("Select a fresh output directory for the model replay")
dir.create(dirname(destination), recursive = TRUE, showWarnings = FALSE)
input_paths <- c(data_path, exposure_path, policy_path)
input_hashes <- unname(tools::sha256sum(input_paths))
sample_receipt <- read_json(file.path(run_dir, "sample", "sample_receipt.json"),
                            simplifyVector = TRUE)
stopifnot(identical(input_hashes[1L], sample_receipt$rds_sha256))

panel <- as.data.table(readRDS(data_path))
panel_fields <- c("firm_id", "year", "province", "industry", "employment", "log_employment",
                  "emp_decile", "output_decile", "age_decile")
stopifnot(all(panel_fields %in% names(panel)), !anyNA(panel[, ..panel_fields]),
          !anyDuplicated(panel, by = c("firm_id", "year")),
          all(is.finite(panel$log_employment)), all(panel$employment > 0),
          max(abs(log(panel$employment) - panel$log_employment)) < 1e-12,
          setequal(panel$year, 2001:2009))
setorder(panel, firm_id, year)
source_rows <- nrow(panel)
source_signature <- digest(as.data.frame(panel[, .(firm_id, year)]), algo = "sha256")
stopifnot(identical(source_signature, sample_receipt$key_sha256))

province_targets <- fread(policy_path, encoding = "UTF-8")
industry_flags <- fread(exposure_path)
stopifnot(nrow(province_targets) == 29L, !anyDuplicated(province_targets$province_code),
          nrow(industry_flags) == 30L, !anyDuplicated(industry_flags$ind2))
policy_index <- match(panel$province, province_targets$province_code)
industry_index <- match(panel$industry, industry_flags$ind2)
stopifnot(!anyNA(policy_index), !anyNA(industry_index))
panel[, so2_target := province_targets$so2_reduction_pp[policy_index]]
panel[, cod_target := province_targets$cod_reduction_pp[policy_index]]
panel[, post := as.integer(year >= 2006L)]
panel[, cluster_id := .GRP, by = .(province, industry)]
panel[, province_year := .GRP, by = .(province, year)]
panel[, industry_year := .GRP, by = .(industry, year)]
panel[, emp_decile_year := .GRP, by = .(emp_decile, year)]
panel[, output_decile_year := .GRP, by = .(output_decile, year)]
panel[, age_decile_year := .GRP, by = .(age_decile, year)]
fe_terms <- c("province_year", "industry_year", "cluster_id", "emp_decile_year",
              "output_decile_year", "age_decile_year")

fit_terms <- function(rows, specification, keep_within_x = FALSE) {
  formula <- as.formula(paste("log_employment ~", specification, "|", paste(fe_terms,
                                                                         collapse = " + ")))
  feols(formula, data = rows, vcov = ~cluster_id, fixef.rm = "singletons",
        fixef.tol = 1e-8, demeaned = keep_within_x, notes = FALSE,
        ssc = ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
                  G.adj = TRUE, G.df = "min", t.df = "min"))
}

linear_interval <- function(estimate, se, df) {
  critical <- qt(0.975, df)
  data.table(estimate = as.numeric(estimate), se = as.numeric(se),
             lower = as.numeric(estimate - critical * se),
             upper = as.numeric(estimate + critical * se),
             p_value = as.numeric(2 * pt(-abs(estimate / se), df)))
}

wald_test <- function(beta, covariance, restrictions, df) {
  values <- drop(restrictions %*% beta)
  variance <- restrictions %*% covariance %*% t(restrictions)
  stopifnot(qr(variance)$rank == nrow(variance))
  f_stat <- drop(crossprod(values, solve(variance, values))) / length(values)
  data.table(statistic = f_stat, df_num = length(values), df_den = df,
             p_value = pf(f_stat, length(values), df, lower.tail = FALSE))
}

static_models <- list(
  so2_only = "so2_high", additive = c("so2_high", "cod_high"),
  restricted4 = c("so2_S", "so2_B", "cod_C", "cod_B"),
  full6 = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B")
)
event_years <- setdiff(2001:2009, 2005)
event_terms <- paste0("year::", event_years, ":so2_exposure")
collect <- list()
covariances <- list()
shared_signature <- NULL

for (cutoff in c(7L, 8L)) {
  so2_flag <- industry_flags[[paste0("so2_high", cutoff)]]
  cod_flag <- industry_flags[[paste0("cod_high", cutoff)]]
  groups <- industry_flags[[paste0("group", cutoff)]]
  stopifnot(all(so2_flag %in% 0:1), all(cod_flag %in% 0:1), sum(so2_flag) == cutoff,
            sum(cod_flag) == cutoff, identical(as.character(groups),
            c("N", "S", "C", "B")[1L + so2_flag + 2L * cod_flag]))
  panel[, group := groups[industry_index]]
  panel[, so2_exposure := so2_target * so2_flag[industry_index]]
  panel[, so2_high := so2_exposure * post]
  panel[, cod_high := cod_target * cod_flag[industry_index] * post]
  for (g in c("S", "C", "B")) {
    panel[, (paste0("so2_", g)) := so2_target * (group == g) * post]
    panel[, (paste0("cod_", g)) := cod_target * (group == g) * post]
  }
  stopifnot(!anyNA(panel[, c("so2_high", "cod_high", unlist(static_models["full6"])),
                          with = FALSE]))
  common_complete_rows <- nrow(panel)
  message("Checking the native SO2 estimation sample, top ", cutoff)
  native_fit <- fit_terms(panel, "so2_high")
  retained <- obs(native_fit)
  rows <- panel[retained]
  n <- nrow(rows)
  firms <- uniqueN(rows$firm_id)
  clusters <- uniqueN(rows$cluster_id)
  df <- clusters - 1L
  signature <- digest(as.data.frame(rows[, .(firm_id, year)]), algo = "sha256")
  if (!is.null(shared_signature)) stopifnot(identical(shared_signature, signature))
  shared_signature <- signature
  native_result <- c(estimate = unname(coef(native_fit)), se = unname(se(native_fit)))
  rm(native_fit)

  support <- rows[, .(firm_years = .N, firms = uniqueN(firm_id), industries = uniqueN(industry),
                      provinces = uniqueN(province), pre_rows = sum(post == 0),
                      post_rows = sum(post == 1), base2005_rows = sum(year == 2005),
                      distinct_so2_targets = uniqueN(so2_target),
                      distinct_cod_targets = uniqueN(cod_target),
                      so2_min = min(so2_target), so2_max = max(so2_target),
                      cod_min = min(cod_target), cod_max = max(cod_target)), by = group]
  stopifnot(setequal(support$group, c("N", "S", "C", "B")),
            all(support$pre_rows > 0 & support$post_rows > 0 & support$base2005_rows > 0),
            all(support$distinct_so2_targets > 1 & support$distinct_cod_targets > 1))
  high_rows <- support[group %in% c("S", "B"), sum(base2005_rows)]
  weight_s <- support[group == "S", base2005_rows] / high_rows
  weight_b <- support[group == "B", base2005_rows] / high_rows
  stopifnot(abs(weight_s + weight_b - 1) < 1e-12)

  stats <- list()
  tests <- list()
  contrasts <- list()
  receipts <- list()
  for (model in c(names(static_models), "event")) {
    dynamic <- model == "event"
    model_terms <- if (dynamic) event_terms else static_models[[model]]
    specification <- if (dynamic) "i(year, so2_exposure, ref = 2005)" else {
      paste(model_terms, collapse = " + ")
    }
    message("Fitting top ", cutoff, ", ", model, ", ", n, " rows, ", clusters, " clusters")
    fit <- fit_terms(rows, specification, keep_within_x = model == "additive")
    stopifnot(identical(obs(fit), seq_len(n)), setequal(names(coef(fit)), model_terms),
              !length(fit$collin.var), degrees_freedom(fit, "t") == df)
    beta <- coef(fit)[model_terms]
    covariance <- vcov(fit)[model_terms, model_terms, drop = FALSE]
    unit <- diag(length(model_terms))
    dimnames(unit) <- list(model_terms, model_terms)
    results <- linear_interval(beta, sqrt(diag(covariance)), df)
    stopifnot(max(abs(results$p_value - coeftable(fit)[model_terms, 4])) < 1e-10)
    results[, `:=`(cutoff = cutoff, firm_years = n, firms = firms, clusters = clusters,
                   r2 = as.numeric(r2(fit, "r2")))]
    covariances[[paste(cutoff, model, sep = "_")]] <- list(beta = beta, vcov = covariance,
                                                          row_sha256 = signature, df = df)
    receipts[[model]] <- data.table(
      cutoff = cutoff, model = model, source_rows = source_rows,
      common_complete_rows = common_complete_rows, singletons = common_complete_rows - n,
      firm_years = n, firms = firms, clusters = clusters, row_sha256 = signature,
      native_so2_matches_common = TRUE, source_row_sha256 = source_signature
    )
    if (dynamic) {
      results[, `:=`(year = event_years, reference = FALSE)]
      omitted <- copy(results[1L])
      omitted[, `:=`(year = 2005L, reference = TRUE, estimate = 0, se = NA_real_,
                     lower = NA_real_, upper = NA_real_, p_value = NA_real_)]
      event <- rbind(results, omitted)[order(year)]
      tests[[model]] <- cbind(data.table(cutoff = cutoff, model = model, test = "pre_2001_2004"),
                              wald_test(beta, covariance, unit[event_years < 2005, ], df))
    } else {
      results[, `:=`(model = model, term = model_terms)]
      stats[[model]] <- results
      weights <- numeric(length(model_terms))
      names(weights) <- model_terms
      if (model %in% c("so2_only", "additive")) {
        weights["so2_high"] <- 10
      } else {
        weights[c("so2_S", "so2_B")] <- 10 * c(weight_s, weight_b)
      }
      contrast <- linear_interval(crossprod(weights, beta),
                                  sqrt(drop(crossprod(weights, covariance %*% weights))), df)
      contrast[, `:=`(cutoff = cutoff, model = model, weight_S = weight_s, weight_B = weight_b,
                      percent = 100 * expm1(estimate), percent_lower = 100 * expm1(lower),
                      percent_upper = 100 * expm1(upper))]
      contrasts[[model]] <- contrast
      if (model == "so2_only") {
        stopifnot(isTRUE(all.equal(unname(native_result), c(results$estimate, results$se),
                                   tolerance = 1e-8)))
      }
      if (model == "additive") {
        # On fixed regressors and identical rows, the coefficient change is a linear
        # contrast of the joint COD coefficient. The residualized design fixes its weight.
        x <- fit$X_demeaned
        auxiliary_slope <- drop(crossprod(x[, "so2_high"], x[, "cod_high"]) /
                                  crossprod(x[, "so2_high"]))
        change <- linear_interval(-auxiliary_slope * beta["cod_high"],
                                  abs(auxiliary_slope) * sqrt(covariance["cod_high", "cod_high"]), df)
        stopifnot(abs(change$estimate -
                        (beta["so2_high"] - stats$so2_only$estimate)) < 1e-7)
        change[, `:=`(cutoff = cutoff, residualized_auxiliary_slope = auxiliary_slope)]
        rm(x)
      }
      if (model %in% c("restricted4", "full6")) {
        equality <- model == "restricted4"
        restriction <- if (equality) rbind(unit["so2_B", ] - unit["so2_S", ],
                                            unit["cod_B", ] - unit["cod_C", ]) else {
          unit[c("so2_C", "cod_S"), ]
        }
        test_name <- if (equality) "equal_own_slopes" else "zero_cross_slopes"
        tests[[model]] <- cbind(data.table(cutoff = cutoff, model = model, test = test_name),
                                wald_test(beta, covariance, restriction, df))
      }
    }
    rm(fit)
  }
  stopifnot(all(diff(vapply(stats, function(x) x$r2[1L], numeric(1))) >= -1e-11))
  collect[[as.character(cutoff)]] <- list(
    static = rbindlist(stats), event = event, tests = rbindlist(tests),
    contrasts = rbindlist(contrasts), support = support[, cutoff := cutoff],
    sample_identity = rbindlist(receipts), change = change
  )
  rm(rows)
  invisible(gc())
}

stopifnot(identical(input_hashes, unname(tools::sha256sum(input_paths))))
out_dir <- tempfile(".models-", tmpdir = dirname(destination))
stopifnot(dir.create(out_dir))
for (table_name in names(collect[[1L]])) {
  table <- rbindlist(lapply(collect, `[[`, table_name))
  fwrite(table, file.path(out_dir, paste0(table_name, ".csv")))
}
saveRDS(covariances, file.path(out_dir, "coefficients_covariances.rds"), version = 3)
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
fwrite(data.table(path = input_paths, sha256 = input_hashes),
       file.path(out_dir, "input_sha256.csv"))
stopifnot(!file.exists(destination), file.rename(out_dir, destination))
message("Verified all models on common firm-year keys. SHA-256 ", shared_signature)
