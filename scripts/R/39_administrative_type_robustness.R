# Six-term joint DDD robustness to end-2005 administrative type.
# Author: project research workflow / Codex; date: 2026-10-26.
# Inputs: verified industry-2002 / geography-2005 panels and legacy design bundles.
# Outputs: output/administrative_type_robustness_20261026 (aggregates only);
#   Data/derived/administrative_type_robustness_20261026 (private model records).
# Run from root: Rscript --vanilla scripts/R/39_administrative_type_robustness.R
# Options: --prepare-only; --resume (requires identical inputs, design and code).

# 0. Fixed design and provenance -----------------------------------------------
library(data.table)
library(fixest)
set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(2L)
arguments <- commandArgs(trailingOnly = TRUE)
stopifnot(all(arguments %in% c("--prepare-only", "--resume")))
out_dir <- "output/administrative_type_robustness_20261026"
private_dir <- "Data/derived/administrative_type_robustness_20261026"
script_file <- "scripts/R/39_administrative_type_robustness.R"
candidate_dir <- "Data/derived/industry_2002_20261024"
manifest_file <- file.path(candidate_dir, "manifest.rds")
verification_file <- "output/industry_harmonization/verification/verification.rds"
reference_file <- "output/geography_2005_audit/reference/mca_2005_codes.csv"
target_file <- "output/geography_2005_audit/preparation/target_register_verified.csv"
asif_design_file <- "output/industry_ladder_joint/results.rds"
cesd_design_file <- "output/cesd_ols_presentation/results.rds"
panel_files <- c(ASIF = file.path(candidate_dir, "asif_stayer_sample.rds"),
  CESD = file.path(candidate_dir, "cesd_zero_missing_panel.rds"))
municipalities <- c(1100L, 1200L, 3100L, 5000L)
excluded_types <- c("autonomous_prefecture", "league", "prefecture")
definitions <- c("I1", "I3")
reference_year <- 2005L
policy_year <- 2006L
pre_years <- 2001:2004
target_scale <- 10
fixed_effects <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")
paths <- data.table(path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L), group = rep(c("S", "C", "B"), 2L))
solvers <- list(ASIF = list(fixef.rm = "singletons", fixef.tol = 1e-8,
  fixef.iter = 10000L, nthreads = 4L), CESD = list(fixef.rm = "perfect_fit",
  fixef.tol = 1e-6, fixef.iter = 10000L, nthreads = 1L))

if (!("--resume" %in% arguments) && (dir.exists(out_dir) || dir.exists(private_dir))) {
  stop("Destination already exists. Use --resume only for this identical run.")
}
manifest <- readRDS(manifest_file)
verification <- readRDS(verification_file)
stopifnot(verification$status == "PASS_IMPLEMENTATION_CONDITIONAL_ON_REFERENCES",
  isTRUE(verification$all_checks_completed), is.null(verification$failure),
  identical(verification$manifest_md5, unname(tools::md5sum(manifest_file))),
  identical(manifest$panels, tools::md5sum(names(manifest$panels))),
  identical(manifest$code_hashes, tools::md5sum(names(manifest$code_hashes))))
asif_design <- readRDS(asif_design_file)
cesd_design <- readRDS(cesd_design_file)
stopifnot(identical(asif_design$fixed_effects, fixed_effects),
  identical(cesd_design$fixed_effects, fixed_effects),
  identical(asif_design$ssc, small_sample), identical(cesd_design$small_sample, small_sample),
  asif_design$target_scale == target_scale, cesd_design$target_scale == target_scale,
  identical(asif_design$definitions, definitions), identical(cesd_design$definitions, definitions),
  cesd_design$reference_year == reference_year, cesd_design$policy_year == policy_year,
  identical(cesd_design$paths$term, paths$path))
outcomes <- rbindlist(list(data.table(dataset = "ASIF", outcome = asif_design$outcomes,
  label = unname(asif_design$outcome_labels[asif_design$outcomes]), display_scale = 1,
  unit = c(rep("log points", 3), rep("real monetary units (source scale)", 2))),
  copy(cesd_design$outcomes)[, dataset := "CESD"][,
    .(dataset, outcome, label, display_scale, unit)]))
input_files <- c(manifest_file, verification_file, reference_file, target_file,
  asif_design_file, cesd_design_file, unname(panel_files))
input_hashes <- tools::md5sum(input_files)
# Plain data.frames avoid data.table's process-local external pointer in signatures.
design <- list(outcomes = as.data.frame(outcomes), paths = as.data.frame(paths),
  definitions = definitions,
  target_scale = target_scale, fixed_effects = fixed_effects, small_sample = small_sample,
  reference_year = reference_year, policy_year = policy_year, pre_years = pre_years,
  solvers = solvers, municipalities = municipalities, excluded_types = excluded_types,
  mover_rules = manifest$mover_rules, limitations = manifest$limitations)
signature <- list(inputs = input_hashes, code = tools::md5sum(script_file),
  design = design, fixest = as.character(packageVersion("fixest")), R = R.version.string)
run_file <- file.path(out_dir, "run_manifest.rds")
if ("--resume" %in% arguments) {
  stopifnot(file.exists(run_file))
  run <- readRDS(run_file)
  stopifnot(identical(run$signature, signature),
    identical(run$protected_hashes, tools::md5sum(names(run$protected_hashes))))
} else {
  historical_dirs <- file.path("output", c("stable_firm_benchmarks", "industry_ladder_joint",
    "joint_event_pretrends", "cesd_zero_missing_steps", "cesd_ols_presentation",
    "four_term_comparison"))
  protected_files <- sort(unique(c(list.files(historical_dirs, recursive = TRUE,
    full.names = TRUE), list.files(candidate_dir, recursive = TRUE, full.names = TRUE),
    "Slides/separating_so2_cod.tex", "Slides/separating_so2_cod.pdf")))
  message("Hashing historical outputs and the sealed candidate; no inputs will be written.")
  protected_hashes <- tools::md5sum(protected_files)
  stopifnot(!anyNA(protected_hashes), !anyNA(input_hashes))
  invisible(lapply(c(out_dir, file.path(out_dir, "tables"), private_dir,
    file.path(private_dir, "models")), dir.create, recursive = TRUE, showWarnings = FALSE))
  run <- list(signature = signature, protected_hashes = protected_hashes,
    started = format(Sys.time(), tz = "UTC"), candidate_status = verification$status)
  saveRDS(run, run_file)
}

# 1. Reference-based administrative classification ----------------------------
reference <- fread(reference_file, colClasses = "character", na.strings = "")
stopifnot(all(reference$reference_date == "2005-12-31"),
  !anyDuplicated(reference$code6), reference[level == "prefecture", .N] == 333L)
jurisdictions <- reference[level == "prefecture" | code6 %in% paste0(municipalities, "00"),
  .(city = as.integer(substr(code6, 1, 4)), name_2005 = name, level, source_url)]
jurisdictions[, type_2005 := fcase(city %in% municipalities, "municipality",
  grepl("自治州$", name_2005), "autonomous_prefecture", grepl("盟$", name_2005), "league",
  grepl("地区$", name_2005), "prefecture", grepl("市$", name_2005), "prefecture_city",
  default = "UNCLASSIFIED")]
stopifnot(!anyDuplicated(jurisdictions$city),
  !any(jurisdictions$type_2005 == "UNCLASSIFIED"))
target_register <- fread(target_file, encoding = "UTF-8")
stopifnot(!anyDuplicated(target_register$city))
target_register <- merge(target_register, jurisdictions, by = "city", all.x = TRUE)
stopifnot(!anyNA(target_register$type_2005),
  identical(target_register$city_name_2005, target_register$name_2005))
target_register[, excluded := type_2005 %in% excluded_types]
complete_targets <- target_register[complete_target_pair == TRUE]
excluded_codes <- complete_targets[excluded == TRUE, city]
stopifnot(nrow(complete_targets) == 305L, length(excluded_codes) == 23L,
  complete_targets[excluded == TRUE & type_2005 == "autonomous_prefecture", .N] == 16L,
  complete_targets[excluded == TRUE & type_2005 == "league", .N] == 3L,
  complete_targets[excluded == TRUE & type_2005 == "prefecture", .N] == 4L,
  all(municipalities %in% complete_targets[excluded == FALSE, city]))
tables <- list(target_classification = target_register,
  excluded_jurisdictions = complete_targets[excluded == TRUE], outcome_definitions = outcomes)
sample_flows <- diagnostics <- group_support <- result_rows <- model_rows <- list()
test_rows <- year_support <- model_index <- checks <- warning_rows <- list()

#' Save an aggregate table without any row-level firm identifiers.
#' @param name Filename stem.
#' @param value Table to export.
#' @return The table, invisibly.
export_table <- function(name, value) {
  stopifnot(!any(c("firm_id", "firm_CESD", "source_row", "sample_rows") %in% names(value)))
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

#' Strip environments from compact cached fits so panel data are not serialized.
#' @param object A fit or one of its nested components.
#' @return Equivalent object with base formula/call environments.
strip_environments <- function(object) {
  if (is.environment(object)) return(baseenv())
  if (inherits(object, "formula")) environment(object) <- baseenv() else
    if (is.list(object)) object[] <- lapply(object, strip_environments)
  object
}

#' Estimate one fixed-design OLS model and cache exact membership privately.
#' @param data Eligible, ordered, finite-outcome observations.
#' @param terms Regressor names in fixed order.
#' @param dataset_name ASIF or CESD.
#' @param sample_name Full or Restricted.
#' @param definition_name I1 or I3.
#' @param outcome_name Dependent variable.
#' @param dynamic Whether to fit year-specific interactions.
#' @return Private model record, coefficients, covariance, diagnostics and membership.
estimate_model <- function(data, terms, dataset_name, sample_name, definition_name,
    outcome_name, dynamic = FALSE) {
  id <- paste(dataset_name, sample_name, definition_name, outcome_name,
    if (dynamic) "Event" else "Static", sep = "_")
  formula <- as.formula(paste(outcome_name, "~", paste(terms, collapse = "+"), "|",
    fixed_effects), env = baseenv())
  model_signature <- list(run = signature, formula = deparse(formula),
    source_rows = data$source_row, terms = terms, dynamic = dynamic)
  destination <- file.path(private_dir, "models", paste0(id, ".rds"))
  if (file.exists(destination)) {
    stopifnot("--resume" %in% arguments)
    record <- readRDS(destination)
    stopifnot(identical(record$signature, model_signature))
    message("Verified cache: ", id)
    return(record)
  }
  captured <- character()
  fit <- withCallingHandlers(do.call(feols, c(list(fml = formula, data = data,
    vcov = ~city, ssc = small_sample, data.save = FALSE, mem.clean = TRUE, notes = FALSE),
    solvers[[dataset_name]])), warning = function(w) {
      captured <<- c(captured, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  stopifnot(identical(names(coef(fit)), terms), is.null(fit$collin.var),
    all(is.finite(coef(fit))), all(is.finite(se(fit))), all(se(fit) > 0))
  actual <- data[as.integer(obs(fit))]
  stopifnot(nrow(actual) == nobs(fit), !anyDuplicated(actual$source_row),
    setequal(unique(actual$group), c("S", "C", "B", "N")),
    all(municipalities %in% actual$city))
  co <- as.data.table(coeftable(fit), keep.rownames = "term")
  setnames(co, c("term", "estimate", "std_error", "statistic", "p_value"))
  ci <- confint(fit)
  co[, `:=`(conf_low = ci[term, 1], conf_high = ci[term, 2], model_id = id,
    dataset = dataset_name, sample = sample_name, definition = definition_name,
    outcome = outcome_name, dynamic = dynamic, path = sub("_y[0-9]+$", "", term),
    standardized_effect = estimate / sd(actual[[outcome_name]]))]
  # Branch outside data.table: its new 'dynamic' column would mask the scalar flag.
  if (dynamic) co[, year := as.integer(sub(".*_y", "", term))] else
    co[, year := NA_integer_]
  gram <- fit$hessian
  scaled <- gram / outer(sqrt(diag(gram)), sqrt(diag(gram)))
  eigenvalues <- eigen(scaled, symmetric = TRUE, only.values = TRUE)$values
  stopifnot(qr(scaled)$rank == length(terms), min(eigenvalues) > 1e-10)
  model <- data.table(model_id = id, dataset = dataset_name, sample = sample_name,
    definition = definition_name, outcome = outcome_name, dynamic = dynamic,
    nobs = nobs(fit), firms = uniqueN(actual$firm_id), cities = uniqueN(actual$city),
    eligible_rows = nrow(data), singleton_rows_removed = nrow(data) - nobs(fit),
    first_year = min(actual$year), last_year = max(actual$year),
    pre_rows = sum(actual$Post == 0), post_rows = sum(actual$Post == 1),
    within_r2 = as.numeric(fitstat(fit, "wr2")$wr2), terms = length(terms),
    design_rank = qr(scaled)$rank, min_design_eigenvalue = min(eigenvalues),
    standardized_design_condition = sqrt(max(eigenvalues) / min(eigenvalues)))
  support <- actual[, .(firm_years = .N, firms = uniqueN(firm_id), cities = uniqueN(city)),
    by = .(year, group)][, model_id := id]
  compact_fit <- strip_environments(summary(fit, lean = TRUE))
  # do.call embeds literal arguments in match.call(); never serialize the panel there.
  compact_fit$call <- call("feols", fml = formula, data = as.name("estimation_data"),
    vcov = ~city)
  environment(compact_fit$call$vcov) <- baseenv()
  record <- list(signature = model_signature, coefficients = co, model = model,
    sample_rows = actual$source_row, covariance = vcov(fit), warnings = captured,
    support = support, fit = compact_fit)
  saveRDS(record, destination)
  message(id, ": N=", nobs(fit), "; cities=", model$cities)
  record
}

#' Test selected coefficients jointly using city-clustered finite-cluster F inference.
#' @param record Model record.
#' @param selected Exact coefficient names under the zero null.
#' @param test_name Hypothesis name.
#' @param family_name Multiplicity family before dataset/sample stratification.
#' @return One-row F test with explicit restrictions and degrees of freedom.
test_zero <- function(record, selected, test_name, family_name) {
  stopifnot(length(selected) > 0, !anyDuplicated(selected),
    all(selected %in% record$coefficients$term))
  delta <- setNames(record$coefficients$estimate, record$coefficients$term)[selected]
  variance <- record$covariance[selected, selected, drop = FALSE]
  scaled <- variance / outer(sqrt(diag(variance)), sqrt(diag(variance)))
  q <- length(selected)
  clusters <- record$model$cities
  stopifnot(all(is.finite(scaled)), qr(scaled)$rank == q, clusters > q,
    min(eigen(scaled, symmetric = TRUE, only.values = TRUE)$values) > 0)
  statistic <- as.numeric(crossprod(delta, solve(variance, delta))) / q
  cbind(record$model[, .(model_id, dataset, sample, definition, outcome, dynamic)],
    data.table(test = test_name, family = family_name, f_statistic = statistic,
      df_num = q, df_denom = clusters - 1L,
      p_value = pf(statistic, q, clusters - 1L, lower.tail = FALSE),
      tested_terms = paste(selected, collapse = ";")))
}

# 2. Paired full and restricted estimation -------------------------------------
for (dataset_name in names(panel_files)) {
  panel <- as.data.table(readRDS(panel_files[[dataset_name]]))
  if (dataset_name == "CESD") for (pollutant in c("cod", "so2")) {
    generated <- panel[[paste0(pollutant, "_gen_tons")]]
    panel[, (paste0("ln_", pollutant, "_generated")) :=
      log(fifelse(is.finite(generated) & generated > 0, generated, NA_real_))]
  }
  selected_outcomes <- outcomes[dataset == dataset_name, outcome]
  panel <- panel[, c("firm_id", "source_row", "year", "Post", "city", "cic2",
    "SO2Target", "CODTarget", definitions, selected_outcomes), with = FALSE]
  setorder(panel, source_row)
  stopifnot(!anyDuplicated(panel$source_row), !anyDuplicated(panel[, .(firm_id, year)]),
    all(panel$year %in% 2001:2009), all(panel$Post == as.integer(panel$year >= policy_year)),
    all(is.finite(panel$SO2Target)), all(is.finite(panel$CODTarget)),
    setequal(unique(panel$city), complete_targets$city),
    all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1))
  city_index <- match(panel$city, complete_targets$city)
  stopifnot(isTRUE(all.equal(panel$SO2Target, complete_targets$SO2_Target[city_index],
    check.attributes = FALSE)), isTRUE(all.equal(panel$CODTarget,
    complete_targets$COD_Target[city_index], check.attributes = FALSE)))
  for (sample_name in c("Full", "Restricted")) {
    keep <- if (sample_name == "Full") rep(TRUE, nrow(panel)) else
      !(panel$city %in% excluded_codes)
    sample_data <- copy(panel[keep])
    expected_rows <- switch(dataset_name, ASIF = c(840769L, 833661L),
      CESD = c(277932L, 268017L))[if (sample_name == "Full") 1L else 2L]
    stopifnot(nrow(sample_data) == expected_rows,
      all(municipalities %in% sample_data$city),
      identical(sample_data, panel[keep]))
    if (sample_name == "Restricted") stopifnot(!any(sample_data$city %in% excluded_codes))
    key <- paste(dataset_name, sample_name, sep = "_")
    sample_flows[[key]] <- data.table(dataset = dataset_name, sample = sample_name,
      rows = nrow(sample_data), firms = uniqueN(sample_data$firm_id),
      cities = uniqueN(sample_data$city), municipalities = uniqueN(
        sample_data$city[sample_data$city %in% municipalities]))
    diagnostics[[key]] <- rbindlist(lapply(selected_outcomes, function(variable) {
      x <- sample_data[[variable]]
      finite <- is.finite(x)
      data.table(dataset = dataset_name, sample = sample_name, outcome = variable,
        eligible_rows = sum(finite), missing_rows = sum(!finite),
        mean = mean(x[finite]), sd = sd(x[finite]), p01 = quantile(x[finite], .01),
        median = median(x[finite]), p99 = quantile(x[finite], .99),
        first_year = min(sample_data$year[finite]), last_year = max(sample_data$year[finite]))
    }))
    for (definition_name in definitions) {
      data <- copy(sample_data)
      data[, group := get(definition_name)]
      stopifnot(all(data$group %in% c("S", "C", "B", "N")))
      group_support[[paste(key, definition_name)]] <- data[,
        .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city)), by = group][,
        `:=`(dataset = dataset_name, sample = sample_name, definition = definition_name)]
      if ("--prepare-only" %in% arguments) next
      for (i in seq_len(nrow(paths))) data[, (paths$path[i]) :=
        get(paste0(paths$pollutant[i], "Target")) / target_scale * Post *
          as.integer(group == paths$group[i])]
      for (outcome_name in selected_outcomes) {
        finite_data <- data[is.finite(get(outcome_name))]
        observed_years <- sort(unique(finite_data$year))
        stopifnot(all(c(pre_years, reference_year) %in% observed_years))
        event_years <- setdiff(observed_years, reference_year)
        event_map <- paths[rep(seq_len(.N), each = length(event_years))]
        event_map[, year := rep(event_years, times = nrow(paths))]
        event_map[, term := paste0(path, "_y", year)]
        for (i in seq_len(nrow(event_map))) finite_data[, (event_map$term[i]) :=
          get(paste0(event_map$pollutant[i], "Target")) / target_scale *
            as.integer(group == event_map$group[i]) * as.integer(year == event_map$year[i])]
        static <- estimate_model(finite_data, paths$path, dataset_name, sample_name,
          definition_name, outcome_name)
        event <- estimate_model(finite_data, event_map$term, dataset_name, sample_name,
          definition_name, outcome_name, dynamic = TRUE)
        stopifnot(identical(static$sample_rows, event$sample_rows))
        for (record in list(static, event)) {
          id <- record$model$model_id
          result_rows[[id]] <- record$coefficients
          model_rows[[id]] <- record$model
          year_support[[id]] <- record$support
          warning_rows[[id]] <- data.table(model_id = rep(id, length(record$warnings)),
            warning = record$warnings)
          model_index[[id]] <- data.table(model_id = id,
            private_file = file.path(private_dir, "models", paste0(id, ".rds")))
          if (sample_name == "Restricted") {
            full_id <- sub("_Restricted_", "_Full_", id, fixed = TRUE)
            full <- readRDS(file.path(private_dir, "models", paste0(full_id, ".rds")))
            retained_full <- full$sample_rows[!(panel$city[match(full$sample_rows,
              panel$source_row)] %in% excluded_codes)]
            stopifnot(identical(record$sample_rows, retained_full))
          }
          checks[[id]] <- data.table(model_id = id, static_event_rows_identical = TRUE,
            restricted_exact_subset = if (sample_name == "Restricted") TRUE else NA,
            all_municipalities_retained = TRUE, all_terms_identified = TRUE)
        }
        for (test_name in c("all_SO2_zero", "all_COD_zero", "cross_exposure_zero")) {
          selection <- switch(test_name, all_SO2_zero = paths[pollutant == "SO2", path],
            all_COD_zero = paths[pollutant == "COD", path],
            cross_exposure_zero = c("so2_C", "cod_S"))
          test_rows[[paste(static$model$model_id, test_name)]] <-
            test_zero(static, selection, test_name, paste0("static_", test_name))
        }
        leads <- event_map[year %in% pre_years]
        stopifnot(nrow(leads) == 24L)
        selections <- c(list(all_leads = leads$term),
          setNames(lapply(c("SO2", "COD"), function(arm) leads[pollutant == arm, term]),
            c("SO2_all_groups", "COD_all_groups")),
          setNames(lapply(paths$path, function(p) leads[path == p, term]), paths$path))
        for (test_name in names(selections)) {
          family <- if (test_name == "all_leads") "pretrend_overall" else
            if (test_name %in% c("SO2_all_groups", "COD_all_groups")) "pretrend_pollutant" else
              "pretrend_path"
          test_rows[[paste(event$model$model_id, test_name)]] <-
            test_zero(event, selections[[test_name]], test_name, family)
        }
        fwrite(rbindlist(model_rows), file.path(out_dir, "tables", "progress.csv"))
        rm(finite_data, static, event, record)
        invisible(gc())
      }
      rm(data)
      invisible(gc())
    }
    rm(sample_data)
  }
  rm(panel)
  invisible(gc())
}

# 3. Aggregate exports, multiplicity and preservation --------------------------
tables$sample_flow <- rbindlist(sample_flows)
tables$outcome_diagnostics <- rbindlist(diagnostics)
tables$group_support <- rbindlist(group_support)
if (!("--prepare-only" %in% arguments)) {
  coefficients <- rbindlist(result_rows)
  coefficients[, p_holm := NA_real_]
  coefficients[dynamic == FALSE, p_holm := p.adjust(p_value, "holm"),
    by = .(dataset, sample)]
  tests <- rbindlist(test_rows)
  tests[, `:=`(p_holm = p.adjust(p_value, "holm"), family_size = .N),
    by = .(dataset, sample, family)]
  tables$static_coefficients <- coefficients[dynamic == FALSE]
  tables$event_coefficients <- coefficients[dynamic == TRUE]
  tables$pretrend_tests <- tests[dynamic == TRUE]
  tables$static_tests <- tests[dynamic == FALSE]
  tables$model_samples <- rbindlist(model_rows)
  tables$group_year_support <- rbindlist(year_support)
  tables$validation <- rbindlist(checks)
  tables$warnings <- rbindlist(warning_rows)
  tables$model_index <- rbindlist(model_index)
  tables$model_index[, md5 := unname(tools::md5sum(private_file))]
  stopifnot(nrow(tables$model_samples) == 120L,
    nrow(tables$static_coefficients) == 360L,
    tables$pretrend_tests[test == "all_leads", .N] == 60L,
    all(tables$pretrend_tests[test == "all_leads", df_num] == 24L),
    nrow(tables$pretrend_tests) == 540L,
    nrow(tables$static_tests) == 180L,
    !anyNA(tables$model_index$md5))
}
stopifnot(identical(input_hashes, tools::md5sum(input_files)),
  identical(signature$code, tools::md5sum(script_file)),
  identical(run$protected_hashes, tools::md5sum(names(run$protected_hashes))))
tables$preservation <- data.table(file = names(run$protected_hashes),
  md5_before = unname(run$protected_hashes), md5_after = unname(run$protected_hashes),
  unchanged = TRUE)
for (name in names(tables)) export_table(name, tables[[name]])
bundle <- list(design = design, tables = tables, signature = signature,
  candidate_status = verification$status, private_models = private_dir,
  full_sample_comparator = "Fresh fits on the same audited candidate; legacy results untouched",
  multiplicity = "Separate dataset/sample families; I1 and I3 pooled within each family",
  session_info = sessionInfo(), complete = !("--prepare-only" %in% arguments))
saveRDS(bundle, file.path(out_dir, if (bundle$complete) "results.rds" else "preparation.rds"))
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
print(tables$sample_flow)
message(if (bundle$complete) "Completed 120 six-term static/event models." else
  "Preparation complete; rerun with --resume to estimate.")
