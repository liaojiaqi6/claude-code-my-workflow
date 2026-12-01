# Reconstruct Shi and Xu (2018), Table 2, and add the analogous COD exposure.
# Run from the project root: Rscript scripts/R/shi_xu_2018_models.R [run directory]
# Input values are at the province-industry-year level. Each pair of fits shares
# one response, one set of firm-count analytical weights, and the same cell keys.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(jsonlite)
})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_table2_20261129"
destination <- file.path(run, "models")
stopifnot(!file.exists(destination))
paths <- c(cells = file.path(run, "panel/cells.csv"),
           named_cells = file.path(run, "panel/named_cells.csv"),
           industry = file.path(run, "exposure/industry.csv"),
           province = file.path(run, "exposure/provinces.csv"))
input_sha <- unname(tools::sha256sum(paths))
industry <- fread(paths["industry"], select = c("industry", "exposure_cic2", "so2_emissions", "cod_emissions"))
province <- fread(paths["province"], select = c("province", "so2_target", "cod_target"))
stopifnot(!anyDuplicated(industry$industry), !anyDuplicated(industry$exposure_cic2),
          !anyDuplicated(province$province),
          nrow(province) == 31L, nrow(industry) == 30L,
          all(is.finite(province$so2_target) & province$so2_target >= 0),
          all(is.finite(province$cod_target) & province$cod_target >= 0),
          sum(province$so2_target == 0) == 5L, sum(province$cod_target == 0) == 4L,
          all(is.finite(industry$so2_emissions) & industry$so2_emissions > 0),
          all(is.finite(industry$cod_emissions) & industry$cod_emissions > 0))
prepare_design <- function(path, industry_key) {
  cells <- fread(path)
  stopifnot(!anyDuplicated(cells, by = c("province", "industry", "year")))
  lookup <- industry[, .(industry = get(industry_key), so2_emissions, cod_emissions)]
  design <- merge(cells, lookup, by = "industry", all.x = TRUE)
  design <- merge(design, province, by = "province", all.x = TRUE)
  setorder(design, province, industry, year)
  stopifnot(nrow(design) == nrow(cells), setequal(design$year, 2002:2009),
            !anyNA(design[, .(province, industry, year, weight, exporters, exporter_share,
                             so2_emissions, cod_emissions, so2_target, cod_target)]),
            all(design$weight > 0 & design$weight == round(design$weight)),
            all(design$exporters >= 0 & design$exporters <= design$weight),
            max(abs(design$exporters / design$weight - design$exporter_share)) < 1e-10,
            all(is.na(design[exporters == 0]$log_mean_real_exports)),
            all(is.finite(design[exporters > 0]$log_mean_real_exports)),
            max(abs(design[exporters > 0, log(mean_real_exports) - log_mean_real_exports])) < 1e-9)
  setnames(design, "log_mean_real_exports", "ln_mean_exports")
  design[, post := as.integer(year >= 2006L)]
  for (pollutant in c("so2", "cod")) {
    target <- design[[paste0(pollutant, "_target")]]
    emissions <- design[[paste0(pollutant, "_emissions")]]
    # Assigning 0 to log(0) is a reconstruction assumption. This convention
    # distinguishes the positive-target logarithm from the log(1+target) check.
    log_zero <- log(fifelse(target == 0, 1, target))
    set(design, j = paste0("x_", pollutant, "_log_zero"), value = log_zero * design$post * log(emissions))
    set(design, j = paste0("x_", pollutant, "_log1p"), value = log1p(target) * design$post * log(emissions))
  }
  design[, province_year := .GRP, by = .(province, year)]
  design[, industry_year := .GRP, by = .(industry, year)]
  design[, cluster_id := .GRP, by = .(province, industry)]
  design
}
primary <- prepare_design(paths["cells"], "industry")
named <- prepare_design(paths["named_cells"], "exposure_cic2")
correction <- ssc(K.adj = TRUE, K.fixef = "nonnested", G.adj = TRUE, G.df = "min", t.df = "min")
reference <- data.table(outcome = c("exporter_share", "ln_mean_exports"),
                        published_b = c(-.004, -.042), published_se = c(.001, .020),
                        published_n = c(7137L, 6039L), published_r2 = c(.984, .889))
rules <- c("log_zero", "log1p", "positive_only")
estimates <- list()
changes <- list()
identities <- list()
verification <- list()
moments <- list()
covariances <- list()
cell_keys <- c("province", "industry", "year")
key_hash <- function(d, fields) digest(as.data.frame(d[, ..fields]), algo = "sha256")

interval <- function(value, error, df) {
  half <- qt(.975, df) * error
  data.table(estimate = as.numeric(value), se = as.numeric(error),
             ci_low = as.numeric(value - half), ci_high = as.numeric(value + half),
             p = as.numeric(2 * pt(-abs(value / error), df)))
}
fit_weighted <- function(d, joint) {
  f <- if (joint) {
    y ~ so2 + cod | province_year + industry_year + cluster_id
  } else {
    y ~ so2 | province_year + industry_year + cluster_id
  }
  feols(f, d, weights = ~weight, vcov = ~cluster_id, ssc = correction,
        fixef.rm = "none", fixef.tol = 1e-9, demeaned = TRUE, notes = FALSE)
}
# Weighted within-normal equations and cluster scores independently verify the
# stored estimates. This checks use of the cell count as an analytical weight.
verify_fit <- function(fit, d, clusters) {
  x <- fit$X_demeaned
  y <- fit$y_demeaned
  w <- d$weight
  bread <- solve(crossprod(x, w * x))
  b <- drop(bread %*% crossprod(x, w * y))
  e <- drop(y - x %*% b)
  sums <- rowsum(x * (w * e), d$cluster_id, reorder = FALSE)
  n <- nrow(d)
  k <- degrees_freedom(fit, "k", vcov = ~cluster_id, ssc = correction)
  corrected <- (n - 1)/(n - k) * clusters/(clusters - 1) * bread %*% crossprod(sums) %*% bread
  db <- max(abs(b - coef(fit)))
  dv <- max(abs(corrected - vcov(fit)))
  stopifnot(db < 1e-8, dv < 1e-8 * max(1, abs(vcov(fit))))
  c(coef_error = db, covariance_error = dv)
}

for (case_name in c("primary", "named_2002", "all_firm_mean")) {
  design <- if (case_name == "named_2002") named else primary
  current_responses <- reference$outcome
  if (case_name == "all_firm_mean") {
    current_responses <- "ln_mean_exports"
    design <- copy(primary)
    design[exporters > 0, mean_real_exports := mean_real_exports * exporter_share]
    design[exporters > 0, ln_mean_exports := log(mean_real_exports)]
  }
  for (response in current_responses) {
    eligible <- design[is.finite(get(response))]
    stat_value <- if (response == "ln_mean_exports") eligible$mean_real_exports else eligible$exporter_share
    moments[[paste(case_name, response)]] <- data.table(
      case = case_name, outcome = response, variable = if (response == "ln_mean_exports") "mean_real_exports" else response,
      cells = nrow(eligible), weights = sum(eligible$weight),
      aweighted_mean = weighted.mean(stat_value, eligible$weight),
      published_mean = if (response == "ln_mean_exports") 17640.213 else .263)
    for (rule in if (case_name == "primary") rules else "log_zero") {
      d <- if (rule == "positive_only") {
        eligible[so2_target > 0 & cod_target > 0]
      } else {
        copy(eligible)
      }
      suffix <- if (rule == "log1p") "log1p" else "log_zero"
      d[, `:=`(y = get(response), so2 = get(paste0("x_so2_", suffix)),
               cod = get(paste0("x_cod_", suffix)))]
      clusters <- uniqueN(d$cluster_id)
      df <- clusters - 1L
      id <- paste(case_name, response, rule, sep = "_")
      fits <- list(so2_only = fit_weighted(d, FALSE), joint = fit_weighted(d, TRUE))
      for (which_model in names(fits)) {
        fit <- fits[[which_model]]
        stopifnot(identical(obs(fit), seq_len(nrow(d))), !length(fit$collin.var),
                  degrees_freedom(fit, "t") == df, identical(as.numeric(fit$weights), as.numeric(d$weight)))
        actual <- coef(fit)
        vc <- vcov(fit)
        bounds <- interval(actual, sqrt(diag(vc)), df)
        stopifnot(max(abs(bounds$p - coeftable(fit)[, 4])) < 1e-9)
        result_id <- paste(id, which_model, sep = "_")
        estimates[[result_id]] <- bounds[, `:=`(
          case = case_name, outcome = response, zero_rule = rule, model = which_model, term = names(actual),
          r2 = as.numeric(r2(fit, "r2")), n_cells = nrow(d), n_clusters = clusters,
          weight_total = sum(d$weight))]
        covariances[[result_id]] <- vc
        error <- verify_fit(fit, d, clusters)
        verification[[result_id]] <- data.table(case = case_name, outcome = response, zero_rule = rule,
          model = which_model, numeric_b_error = error[1], numeric_vcov_error = error[2])
      }
      # Conditional on this design, the change in the SO2 slope is minus the
      # joint COD slope times the weighted auxiliary slope of COD on SO2.
      b_s <- unname(coef(fits$so2_only)["so2"])
      b_j <- unname(coef(fits$joint)["so2"])
      b_cod <- unname(coef(fits$joint)["cod"])
      x <- fits$joint$X_demeaned
      lambda <- sum(d$weight*x[, "so2"]*x[, "cod"]) / sum(d$weight*x[, "so2"]^2)
      shift <- interval(-lambda * b_cod, abs(lambda) * sqrt(vcov(fits$joint)["cod","cod"]), df)
      stopifnot(abs(shift$estimate - (b_j - b_s)) < 1e-8)
      setnames(shift, "estimate", "delta")
      changes[[id]] <- shift[, `:=`(case = case_name, outcome = response, zero_rule = rule,
        single_so2 = b_s, joint_so2 = b_j, aux_slope = lambda)]
      identities[[id]] <- data.table(
        case = case_name, outcome = response, zero_rule = rule, n_cells = nrow(d), provinces = uniqueN(d$province),
        industries = uniqueN(d$industry), n_clusters = clusters, weight_total = sum(d$weight),
        exporters = sum(d$exporters), zero_so2_cells = sum(d$so2_target == 0),
        zero_cod_cells = sum(d$cod_target == 0), singleton_clusters = d[, .N, by = cluster_id][N == 1, .N],
        key_sha256 = key_hash(d, cell_keys), weighted_key_sha256 = key_hash(d, c(cell_keys, "weight")),
        single_joint_identical = identical(obs(fits$so2_only), obs(fits$joint)))
    }
  }
}
est <- rbindlist(estimates)
setcolorder(est, c("outcome","zero_rule","model","term"))
delta <- rbindlist(changes)
setcolorder(delta, c("outcome","zero_rule","single_so2","joint_so2","delta","se","ci_low","ci_high","p"))
identity <- rbindlist(identities)
stopifnot(all(identity$single_joint_identical),
          all(identity[case == "primary" & zero_rule != "positive_only",
                       uniqueN(weighted_key_sha256), by = outcome]$V1 == 1L),
          identity[case == "all_firm_mean", weighted_key_sha256] ==
            identity[case == "primary" & zero_rule == "log_zero" & outcome == "ln_mean_exports",
                     weighted_key_sha256])
benchmark <- merge(reference, est[case == "primary" & zero_rule == "log_zero" & model == "so2_only"],
                   by = "outcome")
benchmark[, `:=`(coefficient_matches = abs(estimate-published_b)<.0005,
                 se_matches = abs(se-published_se)<.0005, n_matches = n_cells==published_n,
                 r2_matches = abs(r2-published_r2)<.0005)]
benchmark[, all_match := coefficient_matches & se_matches & n_matches & r2_matches]
stopifnot(identical(input_sha, unname(tools::sha256sum(paths))))

out <- tempfile(".models-", tmpdir = run)
stopifnot(dir.create(out))
fields <- c(cell_keys, "weight", "exporters", "exporter_share", "mean_real_exports", "ln_mean_exports",
            "so2_target","cod_target","so2_emissions","cod_emissions","post","x_so2_log_zero",
            "x_cod_log_zero","x_so2_log1p","x_cod_log1p")
fwrite(primary[, ..fields], file.path(out, "cells_design.csv"))
fwrite(est[case == "primary"], file.path(out,"estimates.csv"))
fwrite(delta[case == "primary"], file.path(out,"changes.csv"))
fwrite(identity[case == "primary"], file.path(out,"sample_identity.csv"))
fwrite(benchmark, file.path(out,"benchmark.csv"))
m <- rbindlist(moments)
fwrite(m[case == "primary"], file.path(out,"moments.csv"))
fwrite(est[case != "primary"], file.path(out,"diagnostic_estimates.csv"))
fwrite(delta[case != "primary"], file.path(out,"diagnostic_changes.csv"))
fwrite(identity[case != "primary"], file.path(out,"diagnostic_identity.csv"))
fwrite(m[case != "primary"], file.path(out,"diagnostic_moments.csv"))
fwrite(rbindlist(verification), file.path(out,"numerical_checks.csv"))
saveRDS(covariances, file.path(out,"covariances.rds"))
write_json(list(states = "All one- and two-target fits complete; identical response cells and analytical weights in each pair.",
                outcome = "Exporter share and log of exporter-conditional mean real export deliveries (1998 prices).",
                zero_rules = c(log_zero = "ln(strictly positive reduction in percentage points); zero maps to zero.",
                               log1p = "ln(1+reduction in percentage points) for both targets.",
                               positive_only = "ln(reduction in percentage points); require BOTH SO2 and COD targets >0 for both fits."),
                fixed_effects = c("province-year","industry-year","province-industry"),
                cluster = "Province-industry; G-1 t degrees of freedom; CR1 with non-nested FE counted.",
                singleton_policy = "Keep all outcome-eligible cells, including singleton FE cells. Their within variation is zero.",
                weights = "Eligible firms per cell for both outcomes, including the export-value regression.",
                comparison_inference = "Conditional on targets, industry exposures, keys and weights, joint minus single SO2 equals -aux_slope*joint_COD.",
                inputs = as.list(setNames(input_sha, names(paths))),
                versions = c(R = as.character(getRversion()), fixest = as.character(packageVersion("fixest")))),
           file.path(out,"run_receipt.json"), pretty = TRUE, auto_unbox = TRUE)
stopifnot(!file.exists(destination), file.rename(out, destination))
