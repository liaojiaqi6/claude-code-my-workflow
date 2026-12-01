# Shi and Xu (2018) Table 2, column 2: the order of taking logs and averaging.
# Run after the principal fits, native Stata check and export_log_order panel.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_table2_20261129"
destination <- file.path(run, "log_order_models")
stopifnot(!file.exists(destination))
inputs <- file.path(run, c("models/cells_design.csv", "models/sample_identity.csv",
                          "models/estimates.csv", "stata/native.csv", "export_log_order/values.csv"))
before <- tools::sha256sum(inputs)
cells <- fread(inputs[1L])
identities <- fread(inputs[2L])
primary <- fread(inputs[3L])
native <- fread(inputs[4L])
alternate <- fread(inputs[5L])
keys <- c("province","industry","year")
weighted_keys <- c(keys, "weight")
setorderv(cells, keys)
setorderv(alternate, keys)
cells[, province_year := .GRP, by = .(province, year)]
cells[, industry_year := .GRP, by = .(industry, year)]
cells[, province_industry := .GRP, by = .(province, industry)]
intensive <- cells[exporters > 0L]
stopifnot(identical(intensive[, c(weighted_keys, "exporters"), with = FALSE],
                    alternate[, c(weighted_keys, "exporters"), with = FALSE]),
          max(abs(intensive$ln_mean_exports - alternate$log_mean_real_exports)) < 1e-9,
          all(is.finite(alternate$mean_log_real_exports)),
          all(alternate$mean_log_real_exports <= intensive$ln_mean_exports + 1e-9))
intensive <- merge(intensive, alternate[, c(keys, "mean_log_real_exports"), with = FALSE],
                   by = keys, all.x = TRUE)
reference <- identities[outcome == "ln_mean_exports" & zero_rule == "log_zero"]
principal_hash <- function(d, fields) {
  digest(as.data.frame(d[, ..fields]), algo = "sha256")
}
stopifnot(nrow(reference) == 1L,
          principal_hash(intensive, weighted_keys) == reference$weighted_key_sha256,
          principal_hash(intensive, keys) == reference$key_sha256)
norm <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE, G.adj = TRUE)
exact <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = TRUE, G.adj = TRUE)
fit <- function(d, y, x, controls) {
  right <- paste(x, collapse = " + ")
  f <- as.formula(paste(y, "~", right, "| province_year + industry_year + province_industry"))
  feols(f, d, weights = ~weight, vcov = ~province_industry, ssc = controls,
        fixef.rm = "none", fixef.tol = 1e-9, demeaned = TRUE, notes = FALSE)
}
so2 <- "x_so2_log_zero"
cod <- "x_cod_log_zero"
both <- fit(intensive, "mean_log_real_exports", c(so2, cod), norm)
single <- fit(intensive, "mean_log_real_exports", so2, norm)
stopifnot(identical(obs(single), seq_len(nrow(intensive))), identical(obs(single), obs(both)),
          identical(as.numeric(single$weights), as.numeric(intensive$weight)),
          identical(as.numeric(both$weights), as.numeric(intensive$weight)))
g <- uniqueN(intensive$province_industry)
summarize <- function(model, label) {
  co <- coeftable(model)
  bound <- qt(.975, g - 1L) * co[, 2L]
  data.table(model = label, term = sub("^x_(.*)_log_zero$", "\\1", rownames(co)),
             estimate = co[, 1L], se = co[, 2L], p = co[, 4L],
             ci_low = co[, 1L] - bound, ci_high = co[, 1L] + bound,
             r2 = as.numeric(r2(model, "r2")), n_cells = nobs(model),
             n_clusters = g, weight_total = sum(intensive$weight))
}
estimates <- rbind(summarize(single, "so2_only"), summarize(both, "joint"))
x <- both$X_demeaned
lambda <- sum(intensive$weight * x[, so2] * x[, cod]) / sum(intensive$weight * x[, so2]^2)
delta <- as.numeric(coef(both)[so2] - coef(single)[so2])
stopifnot(abs(delta + lambda * coef(both)[cod]) < 1e-9)
se_change <- abs(lambda) * sqrt(vcov(both)[cod, cod])
margin <- qt(.975, g - 1L) * se_change
change <- data.table(delta = delta, se = se_change, ci_low = delta - margin,
                     ci_high = delta + margin, p = 2 * pt(-abs(delta/se_change), g - 1L),
                     weighted_key_sha256 = reference$weighted_key_sha256)

# Recover Stata's effective parameter count from the ratio of the two CR1 SEs.
# Both engines have correction (N-1)/(N-K) * G/(G-1). K.exact is a separate
# fixest option, so test it rather than presuming that it equals reghdfe.
checks <- list()
for (outcome_name in unique(primary$outcome)) {
  for (rule in unique(primary$zero_rule)) {
    d <- cells[is.finite(get(outcome_name))]
    if (rule == "positive_only") d <- d[so2_target > 0 & cod_target > 0]
    suffix <- if (rule == "log1p") "log1p" else "log_zero"
    for (model_name in c("so2_only", "joint")) {
      terms <- if (model_name == "joint") c("so2", "cod") else "so2"
      xnames <- paste0("x_", terms, "_", suffix)
      f <- fit(d, outcome_name, xnames, norm)
      first <- primary[outcome == outcome_name & model == model_name & zero_rule == rule][match(terms, term)]
      second <- native[outcome == outcome_name & model == model_name & zero_rule == rule][match(terms, term)]
      n <- nobs(f)
      k <- degrees_freedom(f, "k", vcov = ~province_industry, ssc = norm)
      k_exact <- degrees_freedom(f, "k", vcov = ~province_industry, ssc = exact)
      exact_se <- sqrt(diag(vcov(f, vcov = ~province_industry, ssc = exact)))
      fitted_se <- sqrt(diag(vcov(f)))
      stopifnot(all(abs(fitted_se - first$se) < 1e-10))
      implied <- n - (n - k) * (first$se / second$se)^2
      stopifnot(all(abs(implied - round(implied)) < .002),
                length(unique(round(implied))) == 1L)
      k_stata <- round(implied)
      scaled <- fitted_se * sqrt((n - k) / (n - k_stata))
      stopifnot(max(abs(scaled - second$se)) < 1e-8)
      checks[[length(checks)+1L]] <- data.table(outcome = outcome_name, zero_rule = rule,
        model = model_name, term = terms, k_default = k, k_exact = k_exact,
        k_implied_stata = k_stata, se_default = fitted_se, se_exact = exact_se,
        se_stata = second$se, se_rescaled = scaled)
    }
  }
}
check <- rbindlist(checks)
stopifnot(identical(before, tools::sha256sum(inputs)))
out <- tempfile(".log-order-models-", tmpdir = run)
stopifnot(dir.create(out))
fwrite(estimates, file.path(out, "estimates.csv"))
fwrite(change, file.path(out, "change.csv"))
fwrite(check, file.path(out, "df_corrections.csv"))
fwrite(data.table(input = basename(inputs), sha256 = unname(before)),
       file.path(out, "input_hashes.csv"))
stopifnot(!file.exists(destination), file.rename(out, destination))
