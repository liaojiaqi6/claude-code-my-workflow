# Fan et al. (2025) replication and joint-target comparison
# Environmental Regulations and Firm Behavior, Renmin University of China
# Inputs: the Borealis v1.1 panel, verified native benchmarks, and the supplied D1 image
# Outputs: verified benchmark checks, common-sample estimates, and supporting diagnostics
# Usage: Rscript scripts/R/fan_cje_2025_joint.R <replication directory> <D1 image>

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(fixest)

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 2L)
run_dir <- normalizePath(args[1L], winslash = "/", mustWork = TRUE)
d1_image <- normalizePath(args[2L], winslash = "/", mustWork = TRUE)
benchmarks <- file.path(run_dir, "benchmarks")
out_dir <- file.path(run_dir, "joint")
dir.create(out_dir, showWarnings = FALSE)
setFixest_nthreads(2)

# Transcribed independently from the supplied screenshot. The hash identifies that reference.
image_sha <- "35293a50bf515f32ff2e7e8a7d2540e3d5d8ba98dc1012cf23856839abaa203f"
stopifnot(identical(unname(tools::sha256sum(d1_image)), image_sha))
d1_reference <- data.table(
  column = 1:4, published_estimate = c(-0.033, -0.035, -0.030, -0.031),
  published_se = c(0.011, 0.010, 0.012, 0.011), published_n = 300617L,
  published_r2 = c(0.818, 0.818, 0.820, 0.821), published_stars = c("***", "***", "**", "***"),
  firm_fe = TRUE, separate_year_fe = c(TRUE, FALSE, FALSE, FALSE),
  industry_year_fe = c(FALSE, FALSE, TRUE, TRUE), region_year_fe = c(FALSE, TRUE, FALSE, TRUE)
)
d1 <- fread(file.path(benchmarks, "appendix_table_d1.csv"))
stopifnot(identical(d1$column, d1_reference$column))
d1 <- cbind(d1, d1_reference[, !("column")])
d1[, stars := as.character(cut(p_value, breaks = c(-Inf, 0.01, 0.05, 0.10, Inf),
                                 labels = c("***", "**", "*", ""), right = FALSE))]
d1[, match := round(estimate, 3) == published_estimate & round(se, 3) == published_se &
      firm_years == published_n & round(adjusted_r2, 3) == published_r2 & stars == published_stars]
fwrite(d1, file.path(out_dir, "appendix_d1_verification.csv"))
stopifnot(isTRUE(all(d1$match)))

gate <- fread(file.path(benchmarks, "benchmark_checks.csv"))
stopifnot(
  identical(gate$benchmark, c("Table 1(4)", "Figure 2", "Appendix Table D1")),
  all(gate$status[1:2] == "Passed")
)
gate[benchmark == "Appendix Table D1", c("status", "verification") :=
       list("Passed", "All four columns match the supplied table at published precision")]
fwrite(gate, file.path(out_dir, "benchmark_checks.csv"))
stopifnot(file.copy(d1_image, file.path(out_dir, "appendix_d1_source.png"), overwrite = TRUE))
message("All three publication benchmarks passed. Starting the joint-target comparison.")

data_path <- file.path(run_dir, "sources", "firm_reg.dta")
data_sha <- "3dd90e2fc93aec7ad7bac6c317fb3a340c4011f2322a0d5a81467857fe4f0bd3"
stopifnot(identical(unname(tools::sha256sum(data_path)), data_sha))
panel <- as.data.table(haven::read_dta(data_path, col_select = c(
  firm_id, city_id, year, rc, rcso2, post, cic4_id, region_id, lncod, lnso2, lnoutput, lncodin
)))
required <- setdiff(names(panel), "lnso2")
stopifnot(
  all(vapply(panel[, ..required], function(x) all(is.finite(x)), logical(1))),
  !anyDuplicated(panel, by = c("firm_id", "year")),
  all(panel$post == (panel$year >= 2006)),
  all(is.finite(panel$lnso2) | is.na(panel$lnso2)),
  all(panel$lncod == panel$lnoutput + panel$lncodin)
)
setorder(panel, firm_id, year)
city_targets <- unique(panel[, .(city_id, rc, rcso2)])
stopifnot(!anyDuplicated(city_targets$city_id),
          nrow(unique(panel[, .(firm_id, city_id)])) == uniqueN(panel$firm_id))

panel[, industry_year := interaction(cic4_id, year, drop = TRUE)]
panel[, region_year := interaction(region_id, year, drop = TRUE)]
panel[, c("cod_post", "so2_post") := list(rc * post, rcso2 * post)]
fixed_effects <- c("firm_id", "industry_year", "region_year")
fe_formula <- paste(fixed_effects, collapse = " + ")
reference_year <- 2005L
years <- sort(as.integer(unique(panel$year)))
event_years <- setdiff(years, reference_year)
lead_years <- years[years < reference_year]
stopifnot(identical(years, 2001:2010))

keys <- data.table(target = c("COD", "SO2"), dose = c("rc", "rcso2"),
                   static = c("cod_post", "so2_post"))
models <- list(cod_only = "COD", so2_only = "SO2", joint = keys$target)
outcomes <- c(cod = "lncod", so2 = "lnso2", output = "lnoutput", intensity = "lncodin")
target_sd <- city_targets[, c(COD = sd(rc), SO2 = sd(rcso2))]
city_correlation <- city_targets[, cor(rc, rcso2)]

# Remove fixed-effect singleton rows recursively before fitting any comparison.
freeze_support <- function(data) {
  repeat {
    supported <- Reduce(function(x, y) x & y, lapply(fixed_effects, function(effect) {
      group <- match(data[[effect]], unique(data[[effect]]))
      tabulate(group)[group] > 1L
    }))
    if (all(supported)) return(data)
    data <- data[supported]
  }
}
complete_so2 <- panel[!is.na(lnso2)]
samples <- list(full = freeze_support(panel), common = freeze_support(complete_so2))
sample_outcomes <- list(full = c("cod", "output", "intensity"), common = names(outcomes))
sample_flow <- rbindlist(lapply(names(samples), function(name) {
  data <- samples[[name]]
  before <- if (name == "full") nrow(panel) else nrow(complete_so2)
  data.table(
    sample = name, deposited_rows = nrow(panel), complete_rows = before,
    singletons = before - nrow(data), firm_years = nrow(data),
    firms = uniqueN(data$firm_id), cities = uniqueN(data$city_id),
    row_sha256 = digest::digest(list(data$firm_id, data$year), algo = "sha256")
  )
}))
t1 <- fread(file.path(benchmarks, "table1_col4.csv"))
stopifnot(
  sample_flow[sample == "full", firm_years] == t1$firm_years,
  sample_flow[sample == "common", firm_years] == d1[column == 4L, firm_years],
  sample_flow[sample == "common", singletons] == d1[column == 4L, singletons]
)
print(sample_flow[, !"row_sha256"])

fit_model <- function(data, lhs, rhs, expected) {
  formula <- as.formula(paste(lhs, "~", rhs, "|", fe_formula))
  fit <- feols(formula, data = data, cluster = ~city_id, fixef.rm = "singletons", notes = FALSE)
  stopifnot(identical(obs(fit), seq_len(nrow(data))), setequal(names(coef(fit)), expected))
  fit
}

extract_terms <- function(fit, terms, cluster_df, critical) {
  estimate <- unname(coef(fit)[terms])
  error <- unname(se(fit)[terms])
  data.table(estimate = estimate, se = error, lower = estimate - critical * error,
             upper = estimate + critical * error,
             p_value = 2 * pt(abs(estimate / error), cluster_df, lower.tail = FALSE))
}

wald_test <- function(fit, terms, cluster_df) {
  beta <- coef(fit)[terms]
  covariance <- vcov(fit)[terms, terms, drop = FALSE]
  numerator_df <- length(beta)
  f <- drop(crossprod(beta, solve(covariance, beta))) / numerator_df
  data.table(f = f, numerator_df = numerator_df, denominator_df = cluster_df,
             p_value = pf(f, numerator_df, cluster_df, lower.tail = FALSE))
}

estimate_outcome <- function(sample, outcome, data, model) {
  selected <- keys[match(models[[model]], target)]
  cluster_df <- uniqueN(data$city_id) - 1L
  static_fit <- fit_model(data, outcomes[[outcome]], paste(selected$static, collapse = " + "),
                          selected$static)
  static <- cbind(
    data.table(sample = sample, outcome = outcome, model = model, target = selected$target),
    extract_terms(static_fit, selected$static, cluster_df, qt(0.975, cluster_df))
  )
  static[, c("firm_years", "cities", "adj_r2") :=
           list(nrow(data), cluster_df + 1L, unname(as.numeric(r2(static_fit, "ar2"))))]
  static[, sd_percent := 100 * expm1(estimate * unname(target_sd[target]))]
  stored <- list(static = list(beta = coef(static_fit), vcov = vcov(static_fit)))
  if (outcome == "intensity") return(list(static = static, covariance = stored))

  specification <- paste(sprintf("i(year, %s, ref = %d)", selected$dose, reference_year),
                         collapse = " + ")
  event_terms <- CJ(target = selected$target, year = event_years)
  event_terms[, term := sprintf("year::%d:%s", year, keys$dose[match(target, keys$target)])]
  event_fit <- fit_model(data, outcomes[[outcome]], specification, event_terms$term)
  event <- cbind(event_terms[, .(target, year)], extract_terms(event_fit, event_terms$term, cluster_df, 1.96))
  zero <- data.table(target = selected$target, year = reference_year, estimate = 0, se = 0,
                     lower = 0, upper = 0, p_value = NA_real_)
  event <- rbind(event, zero)
  event[, c("sample", "outcome", "model") := list(sample, outcome, model)]
  leads <- rbindlist(lapply(selected$target, function(pollutant) {
    terms <- event_terms[target == pollutant & year %in% lead_years, term]
    cbind(data.table(target = pollutant), wald_test(event_fit, terms, cluster_df))
  }))
  if (model == "joint") {
    leads <- rbind(leads, cbind(data.table(target = "both"),
                               wald_test(event_fit, event_terms[year %in% lead_years, term], cluster_df)))
  }
  leads[, c("sample", "outcome", "model") := list(sample, outcome, model)]
  stored$event <- list(beta = coef(event_fit), vcov = vcov(event_fit))
  list(static = static, event = event, leads = leads, covariance = stored)
}

results <- list()
design <- list()
for (sample in names(samples)) {
  data <- samples[[sample]]
  within <- demean(as.matrix(data[, .(cod_post, so2_post)]),
                   f = lapply(fixed_effects, function(effect) data[[effect]]),
                   tol = 1e-9, nthreads = 2)
  cross <- crossprod(within)
  rho <- cov2cor(cross)[1, 2]
  stopifnot(qr(within)$rank == ncol(within), all(diag(cross) > 0))
  design[[sample]] <- data.table(
    sample = sample, city_correlation = city_correlation, within_correlation = rho,
    vif = 1 / (1 - rho^2), cod_sd = target_sd[["COD"]], so2_sd = target_sd[["SO2"]],
    so2_on_cod = cross[1, 2] / cross[1, 1], cod_on_so2 = cross[1, 2] / cross[2, 2]
  )
  for (outcome in sample_outcomes[[sample]]) {
    for (model in names(models)) {
      key <- paste(sample, outcome, model, sep = "/")
      results[[key]] <- estimate_outcome(sample, outcome, data, model)
    }
  }
}

static <- rbindlist(lapply(results, "[[", "static"))
event <- rbindlist(lapply(results, "[[", "event"))
leads <- rbindlist(lapply(results, "[[", "leads"))
design <- rbindlist(design)

# Independently anchor the single-target fits on the comparison rows to the prior benchmarks.
cod_bench <- static[sample == "full" & outcome == "cod" & model == "cod_only"]
so2_bench <- static[sample == "common" & outcome == "so2" & model == "so2_only"]
native_event <- fread(file.path(benchmarks, "figure2.csv"))
current_event <- event[sample == "full" & outcome == "cod" & model == "cod_only"][order(year)]
stopifnot(
  abs(cod_bench$estimate - t1$estimate) < 1e-6, abs(cod_bench$se - t1$se) < 1e-5,
  abs(so2_bench$estimate - d1[column == 4L, estimate]) < 1e-6,
  abs(so2_bench$se - d1[column == 4L, se]) < 1e-5,
  identical(current_event$year, native_event$year),
  max(abs(current_event$estimate - native_event$estimate)) < 1e-6,
  max(abs(current_event$upper - native_event$upper), abs(current_event$lower - native_event$lower)) < 1e-5
)

# For an identical design, joint minus single equals minus the omitted slope times
# its partial projection on the included target. This supplies paired clustered uncertainty.
single <- static[model != "joint", .(sample, outcome, target, single = estimate, single_se = se,
                                    single_lower = lower, single_upper = upper, single_p = p_value)]
joint <- static[model == "joint", .(sample, outcome, target, joint = estimate, joint_se = se,
                                   joint_lower = lower, joint_upper = upper, joint_p = p_value,
                                   firm_years, cities, sd_percent)]
other <- copy(joint)[, target := fifelse(target == "COD", "SO2", "COD")]
other <- other[, .(sample, outcome, target, other_coef = joint, other_se = joint_se)]
changes <- merge(merge(single, joint), other)
changes <- merge(changes, design[, .(sample, so2_on_cod, cod_on_so2)], by = "sample")
changes[, projection := fifelse(target == "COD", so2_on_cod, cod_on_so2)]
changes[, c("change", "predicted_change", "change_se") :=
          list(joint - single, -projection * other_coef, abs(projection) * other_se)]
stopifnot(max(abs(changes$change - changes$predicted_change)) < 1e-7)
changes[, half_width := qt(0.975, cities - 1L) * change_se]
changes[, c("change_lower", "change_upper") := list(change - half_width, change + half_width)]

decomposition <- dcast(static[outcome %in% c("cod", "output", "intensity")],
                       sample + model + target ~ outcome, value.var = "estimate")
stopifnot(max(abs(decomposition$cod - decomposition$output - decomposition$intensity)) < 1e-8)
decomposition[, c("output_share", "intensity_share") := list(output / cod, intensity / cod)]

artifacts <- list(sample_flow = sample_flow, static = static, event_study = event,
                  lead_tests = leads, static_changes = changes, design = design,
                  decomposition = decomposition)
for (name in names(artifacts)) {
  fwrite(artifacts[[name]], file.path(out_dir, paste0(name, ".csv")))
}
metadata <- list(panel_sha256 = data_sha, d1_sha256 = image_sha, fixest = as.character(packageVersion("fixest")),
                 r = as.character(getRversion()), reference = reference_year, years = years)
saveRDS(list(results = artifacts, covariance = lapply(results, "[[", "covariance"), metadata = metadata),
        file.path(out_dir, "estimates.rds"))
message("Verified sample equality and wrote common-sample comparisons to ", out_dir)
