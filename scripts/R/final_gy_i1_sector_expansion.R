# Rerun the approved I1 specifications after the industrial coverage gate passes.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
})
set.seed(20261123)
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

root <- "output/final_gy_i1_industrial_20261123"
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, args %chin% c("asif", "cesd", "exit_linear", "exit_cloglog", "exit_cox"))
stage <- args[[1L]]
if (stage %chin% c("exit_cloglog", "exit_cox")) {
  source("scripts/R/final_gy_i1_hazard_cox.R", encoding = "UTF-8")
}
code_md5 <- tools::md5sum(file.path("scripts/R", c("final_gy_i1_sector_expansion.R",
  "final_gy_i1_hazard_helpers.R", "i1_latest_regression_helpers.R", "final_gy_i1_hazard_cox.R")))
gate_dir <- file.path(root, "gate")
gate <- verify_hazard_stage(gate_dir)
stopifnot(identical(gate$inputs, tools::md5sum(names(gate$inputs))),
  identical(gate$paired_sha256, "6a06f3e4c5b8d694a7839dc10523a91c85ebd2e00f440e7e9d33d158dc78b7df"),
  identical(gate$paired_stamp, file.info("Data/ASIF_CARD_final.dta")[, c("size", "mtime")]))
final <- file.path(root, stage)
stopifnot(!dir.exists(final))
input_stages <- switch(stage, exit_cloglog = "exit_linear", exit_cox = "exit_cloglog", character())
for (input_stage in input_stages) verify_hazard_stage(file.path(root, input_stage))
input_md5 <- tools::md5sum(file.path(root, c("gate", input_stages), "manifest.rds"))
work <- file.path(root, paste0(".", stage, "_work"))
signature <- list(stage = stage, code = code_md5, inputs = input_md5, R = R.version.string,
  fixest = as.character(packageVersion("fixest")))
if (dir.exists(work)) {
  stopifnot(identical(readRDS(file.path(work, "signature.rds")), signature))
} else {
  dir.create(file.path(work, "models"), recursive = TRUE)
  saveRDS(signature, file.path(work, "signature.rds"))
}

small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")
four_paths <- hazard_paths[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]
sector_name <- function(cic2) fcase(cic2 %in% 6:11, "Mining", cic2 %in% 44:46, "Utilities",
  default = "Manufacturing")
save_model <- function(value, path) {
  temporary <- tempfile(".model_", tmpdir = dirname(path))
  saveRDS(value, temporary)
  stopifnot(file.rename(temporary, path))
}
add_adjustment <- function(table, family) {
  table[, `:=`(p_holm = p.adjust(p_value, "holm"), family_size = .N), by = family]
}

ladder <- data.table(model = rep(c("Broad", "Drop other-only", "Exclusive"), each = 2L),
  arm = rep(c("SO2", "COD"), 3L),
  groups = c("S+C+B+N", "S+C+B+N", "S+B+N", "C+B+N", "S+N", "C+N"),
  focal = c("S+B", "C+B", "S+B", "C+B", "S", "C"))
joint <- data.table(model = c("Six", "Four"), arm = "Joint", groups = "S+C+B+N", focal = NA_character_)
cesd_outcomes <- c("ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share", "so2_removal_share",
  "ww_facility", "exhaust_facility")
schedule <- function(outcomes, estimator, sample, event) {
  specifications <- rbindlist(list(copy(ladder)[, dynamic := FALSE], copy(joint)[, dynamic := FALSE],
    if (event) copy(joint)[, dynamic := TRUE]))
  rbindlist(lapply(outcomes, function(outcome) {
    copy(specifications)[, `:=`(outcome = outcome, sample = sample, estimator = estimator)]
  }))
}
make_plan <- function(section) {
  if (section == "asif") {
    cod_event <- rbindlist(lapply(c("ln_real_output", "ln_real_sales"), function(outcome) {
      copy(ladder[arm == "COD"])[, `:=`(dynamic = TRUE, sample = "final_gy", estimator = "OLS", outcome = outcome)]
    }))
    plan <- rbindlist(list(schedule(names(gate$outcome_years), "OLS", "final_gy", TRUE), cod_event), use.names = TRUE)
  } else {
    plan <- rbindlist(list(schedule(cesd_outcomes, "OLS", "base", TRUE),
      schedule(cesd_outcomes[1:4], "OLS", "zero_to_missing", FALSE),
      schedule(c("cod_tons", "so2_tons"), "PPML", "base", FALSE)))
  }
  plan[, model_id := paste(toupper(section), sample, outcome, estimator,
    tolower(gsub(" ", "_", model)), arm, fifelse(dynamic, "event", "static"), sep = "__")]
  stopifnot(!anyDuplicated(plan$model_id), nrow(plan) == if (section == "asif") 96L else 148L)
  plan
}
read_pollution_panel <- function(sample) {
  file <- if (sample == "base") "cesd_stayer_panel.rds" else "cesd_zero_missing_panel.rds"
  p <- readRDS(file.path(gate_dir, file))
  setnames(p, "source_row", "record_id")
  p[, `:=`(SO2Target_10pp = SO2Target / 10, CODTarget_10pp = CODTarget / 10,
    asinh_cod_generation = asinh(cod_gen_tons), asinh_so2_generation = asinh(so2_gen_tons))]
  p
}
estimate_behavior <- function(p, job, years) {
  path <- file.path(work, "models", paste0(job$model_id, ".rds"))
  if (file.exists(path)) return(readRDS(path))
  groups <- strsplit(job$groups, "+", fixed = TRUE)[[1L]]
  d <- p[year %in% years & I1 %chin% groups & is.finite(get(job$outcome))]
  if (job$estimator == "PPML") d <- d[get(job$outcome) >= 0]
  stopifnot(setequal(d$I1, groups), setequal(d$year, years))
  paths <- switch(job$model, Six = hazard_paths, Four = four_paths)
  if (is.null(paths)) {
    focal <- strsplit(job$focal, "+", fixed = TRUE)[[1L]]
    d[, I1 := fifelse(I1 %chin% focal, "Focal", "Control")]
    paths <- data.table(path = paste0(tolower(job$arm), "_pooled"), pollutant = job$arm, group = "Focal")
  }
  fit <- fit_i1_model(d, job$outcome, paths, job$dynamic, job$model_id,
    "record_id", "firm_id", job$estimator, hazard_fe, small_sample)
  if (job$model %chin% ladder$model) {
    fit$coefficients[, group := job$focal]
    if (job$dynamic) {
      map <- fit$term_map
      b <- setNames(fit$coefficients$estimate, fit$coefficients$term)
      sets <- list(pre_all = map[year < 2005L, term], pre_early_2001_2003 = map[year <= 2003L, term],
        pre_2004 = map[year == 2004L, term])
      fit$tests <- rbindlist(lapply(names(sets), function(test) {
        test_i1_zero(b, fit$covariance, sets[[test]], fit$metadata$cities)[,
          `:=`(test = test, family_type = paste0("cod_ladder_", test))]
      }))
    }
    fit$term_map[, group := job$focal]
  }
  fit$tests <- fit$tests[df_num > 0L]
  stopifnot(!any(grepl("not converge|singular|positive semi-definite", fit$warnings, ignore.case = TRUE)))
  save_model(fit, path)
  fit
}
run_behavior <- function(section) {
  plan <- make_plan(section)
  coefficients <- tests <- sample_rows <- group_rows <- sector_rows <- warning_rows <- vector("list", nrow(plan))
  for (sample in unique(plan$sample)) {
    p <- if (section == "asif") readRDS(file.path(gate_dir, "asif_panel.rds")) else read_pollution_panel(sample)
    stopifnot(!anyDuplicated(p$record_id), !anyDuplicated(p[, .(firm_id, year)]))
    p[, sector := sector_name(cic2)]
    for (i in which(plan$sample == sample)) {
      job <- plan[i]
      years <- if (section == "asif") gate$outcome_years[[job$outcome]] else 2001:2009
      fit <- estimate_behavior(p, job, years)
      ids <- match(fit$sample_rows, p$record_id)
      stopifnot(identical(fit$metadata$model_id, job$model_id), !anyNA(ids),
        !anyDuplicated(ids), length(ids) == fit$metadata$nobs,
        nrow(fit$coefficients) == fit$metadata$terms,
        identical(fit$coefficients$term, fit$term_map$term))
      sample_rows[[i]] <- fit$metadata[, sample_md5 := digest(fit$sample_rows)]
      group_rows[[i]] <- p[ids, .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city),
        industries = uniqueN(cic2)), by = .(I1)][, model_id := job$model_id]
      sector_rows[[i]] <- p[ids, .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city),
        industries = uniqueN(cic2)), by = .(sector)][, model_id := job$model_id]
      coefficients[[i]] <- fit$coefficients[, model_id := job$model_id]
      tests[[i]] <- fit$tests[, model_id := job$model_id]
      if (length(fit$warnings)) warning_rows[[i]] <- data.table(model_id = job$model_id, message = fit$warnings)
      if (i %% 12L == 0L || i == nrow(plan)) message(toupper(section), ": verified ", i, "/", nrow(plan), " fits.")
    }
  }
  samples <- merge(plan, rbindlist(sample_rows), by = c("model_id", "outcome", "estimator", "dynamic"))
  coef <- merge(plan, rbindlist(coefficients), by = "model_id")
  lead <- merge(plan, rbindlist(tests), by = "model_id")
  family <- c("sample", "estimator", "path_model", "dynamic")
  for (table in list(coef, lead)) {
    table[, path_model := fifelse(model %chin% c("Six", "Four"), model, "Ladder")]
  }
  add_adjustment(coef, family)
  add_adjustment(lead, c(family, "family_type"))
  joint_support <- samples[model %chin% c("Six", "Four"),
    .(fits = .N, samples = uniqueN(sample_md5)), by = .(sample, estimator, outcome, dynamic)]
  stopifnot(all(joint_support$fits == 2L), all(joint_support[estimator == "OLS", samples] == 1L),
    !anyDuplicated(coef[, .(model_id, term)]), !anyDuplicated(lead[, .(model_id, test)]),
    all(is.finite(coef$p_value)), all(is.finite(lead$p_value)))
  warning_table <- rbindlist(warning_rows)
  if (!nrow(warning_table)) warning_table <- data.table(model_id = character(), message = character())
  list(model_plan = plan, model_samples = samples, coefficients = coef, tests = lead,
    model_groups = rbindlist(group_rows), model_sectors = rbindlist(sector_rows), fit_warnings = warning_table)
}

run_linear_exit <- function() {
  t <- readRDS(file.path(gate_dir, "transitions.rds"))
  t[, `:=`(SO2Target_10pp = SO2, CODTarget_10pp = COD)]
  plan <- CJ(endpoint = gate$exit_outcomes, model = c("Six", "Four"), dynamic = c(FALSE, TRUE))
  records <- vector("list", nrow(plan))
  membership <- list()
  for (i in seq_len(nrow(plan))) {
    job <- plan[i]
    id <- paste(job$endpoint, tolower(job$model), if (job$dynamic) "event" else "static", sep = "__")
    path <- file.path(work, "models", paste0(id, ".rds"))
    if (file.exists(path)) {
      fit <- readRDS(path)
    } else {
      d <- t[!is.na(get(job$endpoint))]
      d[, exit_pp := 100 * get(job$endpoint)]
      fit <- fit_i1_model(d, "exit_pp", if (job$model == "Six") hazard_paths else four_paths,
        job$dynamic, id, "transition_id", "firm_id", "OLS", hazard_fe, small_sample)
      stopifnot(!length(fit$warnings))
      save_model(fit, path)
    }
    if (is.null(membership[[job$endpoint]])) membership[[job$endpoint]] <- fit$sample_rows
    stopifnot(identical(fit$metadata$model_id, id),
      identical(membership[[job$endpoint]], fit$sample_rows), length(fit$sample_rows) == fit$metadata$nobs,
      nrow(fit$coefficients) == fit$metadata$terms,
      all(!is.na(t[[job$endpoint]][fit$sample_rows])))
    fit$metadata[, events := sum(t[[job$endpoint]][fit$sample_rows])]
    fit$tests <- fit$tests[df_num > 0L]
    for (table in c("metadata", "coefficients", "tests")) {
      fit[[table]][, `:=`(model_id = id, endpoint = job$endpoint, model = job$model, dynamic = job$dynamic)]
    }
    records[[i]] <- fit[c("metadata", "coefficients", "tests")]
    if (i %% 8L == 0L) message("Linear exit: verified ", i, "/", nrow(plan), " fits.")
  }
  stopifnot(all(membership$admin_exit_w5 %in% membership$asif_disappearance))
  saveRDS(membership, file.path(work, "estimation_row_membership.rds"))
  coef <- rbindlist(lapply(records, "[[", "coefficients"))
  lead <- rbindlist(lapply(records, "[[", "tests"))
  add_adjustment(coef, c("endpoint", "model", "dynamic"))
  add_adjustment(lead, c("endpoint", "model", "dynamic", "family_type"))
  stopifnot(all(is.finite(coef$p_value)), all(is.finite(lead$p_value)))
  list(model_samples = rbindlist(lapply(records, "[[", "metadata")), coefficients = coef, tests = lead)
}

as_endpoint <- function(pool, endpoint) {
  d <- pool[, .(transition_id, firm_id, origin_year, year, city, cic2, I1, Post,
    SO2Target_10pp = SO2, CODTarget_10pp = COD, event = get(endpoint))]
  stopifnot(!anyNA(d), all(d$event %in% 0:1), !anyDuplicated(d[, .(firm_id, year)]),
    all(d$year == d$origin_year + 1L), setequal(d$year, 2002:2009))
  d
}
screen_support <- function(data, endpoints, exclude_cities) {
  exclusions <- list()
  repeat {
    start <- nrow(data)
    for (endpoint in endpoints) {
      screen <- prune_hazard_fe(as_endpoint(data, endpoint))
      data <- data[screen$used]
    }
    if (nrow(data) != start) next
    if (!exclude_cities) break
    cells <- rbindlist(lapply(endpoints, function(endpoint) {
      z <- group_cox_rows(as_endpoint(data, endpoint))
      z[local_monotone_cells(z)$monotone, .(city, year, cic2, endpoint)]
    }))
    if (!nrow(cells)) break
    exclusions[[length(exclusions) + 1L]] <- cells
    data <- data[!city %in% cells$city]
  }
  list(data = data, separation = rbindlist(exclusions))
}
fit_exit_pair <- function(d, dynamic) {
  design <- make_i1_design(d, hazard_paths, dynamic)
  x <- design$data
  map <- design$term_map
  formula <- function(y) as.formula(paste(y, "~", paste(map$term, collapse = " + "), "|", hazard_fe))
  warnings <- character()
  clog <- withCallingHandlers(feglm(formula("event"), data = x, family = binomial("cloglog"),
    vcov = ~city, ssc = small_sample, fixef.rm = "none", glm.iter = 200L, glm.tol = 1e-9,
    fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  stopifnot(isTRUE(clog$convStatus), identical(names(coef(clog)), map$term),
    identical(as.integer(obs(clog)), seq_len(nrow(x))),
    !any(grepl("converg|diverg|singular|removed|not positive", warnings, ignore.case = TRUE)))
  clog_record <- hazard_record(x, map, coef(clog), vcov(clog), "Complementary log-log", dynamic, warnings)
  x[, event_pp := 100 * event]
  ols <- feols(formula("event_pp"), data = x, vcov = ~city, ssc = small_sample,
    fixef.rm = "none", fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE)
  stopifnot(identical(as.integer(obs(ols)), seq_len(nrow(x))))
  list(cloglog = clog_record, matched_ols = hazard_record(x, map, coef(ols), vcov(ols), "OLS (hazard rows)", dynamic))
}
hazard_tables <- function(records) {
  list(model_samples = rbindlist(lapply(records, "[[", "summary"), fill = TRUE),
    coefficients = rbindlist(lapply(records, "[[", "coefficients"), fill = TRUE),
    tests = rbindlist(lapply(records, "[[", "tests"), fill = TRUE))
}
tag_hazard <- function(record, study, form) {
  for (table in c("summary", "coefficients", "tests")) {
    if (nrow(record[[table]])) record[[table]][, `:=`(study = study, form = form)]
  }
  if (form == "event") {
    stopifnot(nrow(record$tests) == 9L, all(record$tests$covariance_rank == record$tests$df_num),
      all(is.finite(record$tests$p_value)))
  }
  record
}
forms <- c(static = FALSE, event = TRUE)
run_cloglog <- function() {
  t <- readRDS(file.path(gate_dir, "transitions.rds"))
  ids <- readRDS(file.path(root, "exit_linear", "estimation_row_membership.rds"))
  known <- t[ids$admin_exit_w5]
  wide <- t[ids$asif_disappearance]
  outcomes <- c(admin = "admin_exit_w5", disappearance = "asif_disappearance")
  admin <- screen_support(known, outcomes["admin"], FALSE)
  admin_finite <- screen_support(admin$data, outcomes["admin"], TRUE)
  common <- screen_support(known, outcomes, TRUE)
  wider <- screen_support(wide, outcomes["disappearance"], FALSE)
  groups <- list(admin_exclude_separating = admin_finite$separation,
    common_endpoints = common$separation)
  separation <- rbindlist(lapply(names(groups), function(label) {
    if (nrow(groups[[label]])) copy(groups[[label]])[, sample := label]
  }))
  if (nrow(separation)) fwrite(separation, file.path(work, "separating_cities.csv"))
  cases <- list(admin = as_endpoint(admin$data, outcomes[["admin"]]),
    admin_exclude_separating = as_endpoint(admin_finite$data, outcomes[["admin"]]),
    common_admin = as_endpoint(common$data, outcomes[["admin"]]),
    common_disappearance = as_endpoint(common$data, outcomes[["disappearance"]]),
    wider_disappearance = as_endpoint(wider$data, outcomes[["disappearance"]]))
  stopifnot(identical(cases$common_admin$transition_id, cases$common_disappearance$transition_id),
    all(cases$admin_exclude_separating$transition_id %in% cases$admin$transition_id))
  saveRDS(cases, file.path(work, "panels.rds"))
  records <- list()
  for (study in names(cases)) for (form in names(forms)) {
    message("Complementary log-log: ", study, " ", form)
    key <- paste(study, form, sep = "__")
    path <- file.path(work, "models", paste0(key, ".rds"))
    fit <- if (file.exists(path)) readRDS(path) else fit_exit_pair(cases[[study]], forms[[form]])
    if (!file.exists(path)) save_model(fit, path)
    for (method in names(fit)) {
      stopifnot(identical(fit[[method]]$transition_ids, cases[[study]]$transition_id))
      records[[paste(key, method, sep = "__")]] <- tag_hazard(fit[[method]], study, form)
    }
  }
  hazard_tables(records)
}
run_cox <- function() {
  cases <- readRDS(file.path(root, "exit_cloglog", "panels.rds"))
  # Check the shared grouped partial likelihood and cluster VCV against tied ordinary Cox.
  fixture <- CJ(city = 1:14, cic2 = 1:5, year = 2002:2009, replicate = 1:16)
  policy <- data.table(city = 1:14, SO2Target_10pp = runif(14L, -1, 3),
    CODTarget_10pp = runif(14L, -1, 2))
  fixture[policy, on = "city", `:=`(SO2Target_10pp = i.SO2Target_10pp, CODTarget_10pp = i.CODTarget_10pp)]
  fixture[, `:=`(I1 = c("S", "C", "B", "N", "N")[cic2], origin_year = year - 1L,
    Post = as.integer(year >= 2006L), transition_id = .I, firm_id = .I)]
  fixture[, event := as.integer(replicate <= sample(2:7, 1L)), by = .(city, cic2, year)]
  validation <- rbindlist(lapply(forms, function(dynamic) {
    verify_ordinary_cox(fixture, dynamic, "Synthetic tied annual intervals")
  }))
  records <- list()
  for (study in names(cases)) {
    d <- cases[[study]]
    all_cells <- group_cox_rows(d)
    boundary <- local_monotone_cells(all_cells)
    zero <- all_cells[boundary$monotone]
    cells <- all_cells[!boundary$monotone]
    used <- d[!zero, on = .(city, year, cic2)]
    stopifnot(all(zero$failures == 0L), nrow(used) == nrow(d) - sum(zero$at_risk),
      sum(used$event) == sum(d$event), setequal(used$city, d$city),
      study %chin% c("admin", "wider_disappearance") || !nrow(zero))
    fwrite(zero, file.path(work, paste0("zero_weight_cells_", study, ".csv")))
    for (form in names(forms)) {
      key <- paste(study, form, sep = "__")
      message("City-stratified Efron Cox: ", study, " ", form)
      path <- file.path(work, "models", paste0(key, ".rds"))
      if (file.exists(path)) {
        rec <- readRDS(path)
      } else {
        fit <- fit_grouped_cox(cells, forms[[form]])
        map <- fit$design$term_map
        rec <- hazard_record(used, map, fit$beta[map$term], fit$vcov, "City-stratified Cox", forms[[form]])
        rec$diagnostics <- fit[c("iterations", "max_gradient", "max_nuisance", "loglik")]
        if (nrow(zero)) rec$limit <- verify_monotone_limit(fit, all_cells, boundary, forms[[form]])
        stopifnot(isTRUE(all.equal(unname(rec$covariance), unname(crossprod(fit$projected_scores)),
          tolerance = 1e-9)))
        save_model(rec, path)
      }
      stopifnot(identical(rec$transition_ids, used$transition_id))
      records[[key]] <- tag_hazard(rec, study, form)
    }
  }
  c(hazard_tables(records), list(efron_validation = validation))
}

tables <- switch(stage, asif = run_behavior("asif"), cesd = run_behavior("cesd"),
  exit_linear = run_linear_exit(), exit_cloglog = run_cloglog(), exit_cox = run_cox())
stopifnot(nrow(tables$model_samples) == switch(stage, asif = 96L, cesd = 148L,
  exit_linear = 64L, exit_cloglog = 20L, exit_cox = 10L),
  nrow(tables$coefficients) == switch(stage, asif = 802L, cesd = 1056L,
    exit_linear = 1280L, exit_cloglog = 480L, exit_cox = 240L),
  nrow(tables$tests) == switch(stage, asif = 180L, cesd = 186L,
    exit_linear = 288L, exit_cloglog = 90L, exit_cox = 45L),
  all(is.finite(tables$coefficients$p_value)), all(is.finite(tables$tests$p_value)))
for (name in names(tables)) fwrite(tables[[name]], file.path(work, paste0(name, ".csv")), bom = TRUE)
saveRDS(tables, file.path(work, "tables.rds"))
stopifnot(identical(code_md5, tools::md5sum(names(code_md5))),
  identical(input_md5, tools::md5sum(names(input_md5))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = input_md5,
  models = nrow(tables$model_samples), session = sessionInfo()))
message(stage, " complete: ", nrow(tables$model_samples), " verified fits.")
