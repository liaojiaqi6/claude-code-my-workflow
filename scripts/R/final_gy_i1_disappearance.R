# Fit six-term I1 administrative and terminal-ASIF outcomes on common support.
# Inputs: sealed final-GY transitions and earlier estimation memberships.
# Outputs: new model, sample, and separation artifacts.
suppressPackageStartupMessages(library(fixest))
source("scripts/R/final_gy_i1_hazard_cox.R", encoding = "UTF-8")
setFixest_nthreads(4L)

root <- "output/exit_final_GY_I1_disappearance_20261121"
final <- file.path(root, "estimates")
stopifnot(!dir.exists(final))
dir.create(root, recursive = TRUE, showWarnings = FALSE)
work <- tempfile(".estimates_", tmpdir = root)
dir.create(work)
runtime <- c("final_gy_i1_disappearance.R", "final_gy_i1_hazard_cox.R",
  "final_gy_i1_hazard_helpers.R", "i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(file.path("scripts/R", runtime))
prior <- read_archived_i1_exit()
previous_stages <- file.path(hazard_root, c("cloglog", "cox"))
baseline_manifests <- lapply(previous_stages, verify_hazard_stage)
input_md5 <- c(prior$input_md5, tools::md5sum(file.path(previous_stages, "manifest.rds")))
source_file <- file.path(archived_root, "gate", "transitions.rds")
membership_file <- file.path(archived_root, "results", "estimation_row_membership.rds")
pool <- readRDS(source_file)
membership <- readRDS(membership_file)
stopifnot(identical(pool$transition_id, seq_len(nrow(pool))),
  identical(pool$asif_disappearance, as.integer(pool$origin_year == pool$last_presence)),
  all(pool$admin_exit_w5 <= pool$asif_disappearance, na.rm = TRUE),
  identical(prior$data$transition_id, membership$admin_exit_w5),
  all(membership$admin_exit_w5 %in% membership$asif_disappearance))
base <- pool[, .(transition_id, firm_id, origin_year, year, city, cic2, I1, Post,
  SO2Target_10pp = SO2, CODTarget_10pp = COD, administrative = admin_exit_w5,
  disappearance = asif_disappearance)]
rm(pool)
registry <- base[membership$admin_exit_w5]
wide <- base[membership$asif_disappearance]
stopifnot(nrow(wide) == 1324527L, sum(wide$disappearance) == 150209L,
  uniqueN(wide$firm_id) == 310634L, uniqueN(wide$city) == 305L,
  !anyNA(registry), identical(registry$administrative, prior$data$event),
  !anyDuplicated(wide[, .(firm_id, year)]))
rm(base, membership, prior)

#' Select the endpoint without changing which intervals are at risk.
as_endpoint <- function(data, endpoint) {
  out <- data[, .(transition_id, firm_id, origin_year, year, city, cic2, I1, Post,
    SO2Target_10pp, CODTarget_10pp, event = get(endpoint))]
  stopifnot(!anyNA(out), all(out$event %in% 0:1), setequal(out$year, 2002:2009),
    all(out$year == out$origin_year + 1L), all(out$Post == as.integer(out$year >= 2006L)))
  out
}

#' Apply the published support screen to all requested endpoints repeatedly.
screen_support <- function(data, endpoints, common) {
  removed <- list()
  separating <- list()
  round <- 0L
  repeat {
    round <- round + 1L
    start <- nrow(data)
    for (endpoint in endpoints) {
      p <- prune_hazard_fe(as_endpoint(data, endpoint))
      if (nrow(p$removed)) {
        removed[[length(removed) + 1L]] <- p$removed[, `:=`(endpoint = endpoint, round = round)]
      }
      data <- data[p$used]
    }
    if (nrow(data) != start) next
    if (!common) break
    edges <- rbindlist(lapply(endpoints, function(endpoint) {
      cells <- group_cox_rows(as_endpoint(data, endpoint))
      cells[local_monotone_cells(cells)$monotone, .(city, year, cic2, at_risk,
        failures, endpoint = endpoint, round = round)]
    }))
    if (!nrow(edges)) break
    cities <- unique(edges$city)
    separating[[length(separating) + 1L]] <- edges
    removed[[length(removed) + 1L]] <- data[city %in% cities, .(transition_id, firm_id,
      city, cic2, year, I1, event = NA_integer_, iteration = NA_integer_,
      reason = "cox_city_exclusion", endpoint = "either", round = round)]
    data <- data[!city %in% cities]
  }
  list(data = data, removed = rbindlist(removed, use.names = TRUE), separation = rbindlist(separating))
}

endpoint_names <- c("administrative", "disappearance")
common <- screen_support(registry, endpoint_names, common = TRUE)
asif <- screen_support(wide, "disappearance", common = FALSE)
cases <- list(common_admin = as_endpoint(common$data, "administrative"),
  common_disappearance = as_endpoint(common$data, "disappearance"),
  wider_disappearance = as_endpoint(asif$data, "disappearance"))
for (key in names(cases)) {
  p <- cases[[key]]
  terminal <- p[event == 1L, .(firm_id, terminal = year)]
  stopifnot(!anyDuplicated(terminal$firm_id), !nrow(p[terminal, on = "firm_id"][year > terminal]),
    !nrow(prune_hazard_fe(p)$removed))
}
stopifnot(identical(cases$common_admin$transition_id, cases$common_disappearance$transition_id),
  anyDuplicated(common$removed$transition_id) == 0L, anyDuplicated(asif$removed$transition_id) == 0L,
  setequal(c(common$data$transition_id, common$removed$transition_id), registry$transition_id),
  setequal(c(asif$data$transition_id, asif$removed$transition_id), wide$transition_id),
  nrow(common$data) + nrow(common$removed) == nrow(registry),
  nrow(asif$data) + nrow(asif$removed) == nrow(wide))

describe <- function(data, study, stage, endpoint) {
  data.table(study = study, stage = stage, endpoint = endpoint, transitions = nrow(data),
    firms = uniqueN(data$firm_id), cities = uniqueN(data$city), events = sum(data[[endpoint]]))
}
flow <- rbindlist(list(describe(registry, "common_admin", "Archived linear rows", "administrative"),
  describe(common$data, "common_admin", "Common estimable rows", "administrative"),
  describe(registry, "common_disappearance", "Archived linear rows", "disappearance"),
  describe(common$data, "common_disappearance", "Common estimable rows", "disappearance"),
  describe(wide, "wider_disappearance", "Archived linear rows", "disappearance"),
  describe(asif$data, "wider_disappearance", "Binomial support", "disappearance")))
print(flow)
saveRDS(list(common = common$removed, wider = asif$removed), file.path(work, "support_excluded_rows.rds"))
fwrite(common$separation, file.path(work, "common_separating_cells.csv"))
support <- rbindlist(lapply(names(cases), function(key) {
  cases[[key]][, .(study = key, transitions = .N, exits = sum(event), cities = uniqueN(city)), by = .(year, I1)]
}))
stopifnot(all(support[, .N, by = study]$N == 32L))
fwrite(support, file.path(work, "group_year_support.csv"))
removed <- rbindlist(list(common$removed[, study := "common"], asif$removed[, study := "wider"]), fill = TRUE)
fwrite(removed[, .(transitions = .N), by = .(study, endpoint, round, iteration, reason)],
  file.path(work, "support_exclusions.csv"))

small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")

#' Fit matched binomial and linear DDD with the previously used controls.
fit_binomial_linear <- function(data, dynamic) {
  design <- make_i1_design(data, hazard_paths, dynamic)
  panel <- design$data
  map <- design$term_map
  rhs <- paste(map$term, collapse = " + ")
  forms <- function(y) as.formula(paste(y, "~", rhs, "|", hazard_fe))
  captured <- character()
  binomial_fit <- withCallingHandlers(feglm(forms("event"), data = panel,
    family = binomial(link = "cloglog"), vcov = ~city, ssc = small_sample, fixef.rm = "none",
    glm.iter = 200L, glm.tol = 1e-9, fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE),
    warning = function(w) {
      captured <<- c(captured, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  stopifnot(isTRUE(binomial_fit$convStatus), identical(names(coef(binomial_fit)), map$term),
    identical(as.integer(obs(binomial_fit)), seq_len(nrow(panel))),
    !any(grepl("converg|diverg|singular|removed|not positive", captured, ignore.case = TRUE)))
  cloglog <- hazard_record(panel, map, coef(binomial_fit), vcov(binomial_fit),
    "Complementary log-log", dynamic, captured)
  panel[, event_pp := 100 * event]
  linear_fit <- feols(forms("event_pp"), data = panel, vcov = ~city, ssc = small_sample,
    fixef.rm = "none", fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE)
  stopifnot(identical(names(coef(linear_fit)), map$term),
    identical(as.integer(obs(linear_fit)), seq_len(nrow(panel))))
  linear <- hazard_record(panel, map, coef(linear_fit), vcov(linear_fit), "OLS (hazard rows)", dynamic)
  list(cloglog = cloglog, linear = linear)
}

forms <- c(static = FALSE, event = TRUE)
records <- setNames(vector("list", length(cases)), names(cases))
for (key in names(cases)) {
  records[[key]] <- lapply(forms, function(dynamic) {
    message("Fitting complementary log-log and linear DDD: ", key, ", dynamic = ", dynamic)
    fit_binomial_linear(cases[[key]], dynamic)
  })
}
saveRDS(records, file.path(work, "binomial_linear_models.rds"))

#' Fit the published unweighted Efron objective on the risk-set support.
fit_cox_pair <- function(panel, key) {
  all_cells <- group_cox_rows(panel)
  boundary <- local_monotone_cells(all_cells)
  zero_cells <- all_cells[boundary$monotone]
  cells <- all_cells[!boundary$monotone]
  used <- panel[!zero_cells, on = .(city, year, cic2)]
  stopifnot(all(zero_cells$failures == 0L), nrow(used) == nrow(panel) - sum(zero_cells$at_risk),
    sum(used$event) == sum(panel$event), setequal(panel$city, used$city),
    key == "wider_disappearance" || !nrow(zero_cells))
  risk <- all_cells[, .(at_risk = sum(at_risk), events = sum(failures)), by = .(city, year)]
  risk <- risk[cells[, .(positive_weight_rows = sum(at_risk)), by = .(city, year)], on = .(city, year)]
  fwrite(risk, file.path(work, paste0("cox_risk_sets_", key, ".csv")))
  fwrite(zero_cells, file.path(work, paste0("cox_zero_weight_cells_", key, ".csv")))
  lapply(forms, function(dynamic) {
    message("Fitting city-stratified Efron Cox: ", key, ", dynamic = ", dynamic)
    fit <- fit_grouped_cox(cells, dynamic)
    map <- fit$design$term_map
    row <- hazard_record(used, map, fit$beta[map$term], fit$vcov, "City-stratified Cox", dynamic)
    row$diagnostics <- fit[c("iterations", "max_gradient", "max_nuisance", "loglik")]
    if (nrow(zero_cells)) row$limit_validation <- verify_monotone_limit(fit, all_cells, boundary, dynamic)
    row$projected_city_scores <- fit$projected_scores
    stopifnot(isTRUE(all.equal(unname(row$covariance), unname(crossprod(fit$projected_scores)), tolerance = 1e-9)))
    row
  })
}

for (key in names(cases)) {
  cox <- fit_cox_pair(cases[[key]], key)
  for (form in names(forms)) records[[key]][[form]]$cox <- cox[[form]]
}
records_flat <- list()
for (key in names(records)) for (form in names(forms)) for (method in names(records[[key]][[form]])) {
  record <- records[[key]][[form]][[method]]
  if (key != "wider_disappearance" || method != "cox") {
    stopifnot(identical(record$transition_ids, cases[[key]]$transition_id))
  }
  if (forms[[form]]) stopifnot(nrow(record$tests) == 9L,
    all(record$tests$covariance_rank == record$tests$df_num), all(is.finite(record$tests$p_value)))
  for (table in c("coefficients", "tests", "summary")) {
    if (nrow(record[[table]])) record[[table]][, `:=`(study = key, form = form, method = method)]
  }
  records_flat[[paste(key, form, method, sep = "__")]] <- record
}
stopifnot(length(records_flat) == 18L)
tables <- list(sample_flow = flow, fit_samples = rbindlist(lapply(records_flat, `[[`, "summary")),
  coefficients = rbindlist(lapply(records_flat, `[[`, "coefficients"), fill = TRUE),
  pretrend_tests = rbindlist(lapply(records_flat, `[[`, "tests"), fill = TRUE))
stopifnot(nrow(tables$coefficients) == 432L, nrow(tables$pretrend_tests) == 81L,
  !anyDuplicated(tables$coefficients[, .(study, method, form, term)]),
  !anyDuplicated(tables$pretrend_tests[, .(study, method, test)]))
for (name in names(tables)) fwrite(tables[[name]], file.path(work, paste0(name, ".csv")))
saveRDS(tables, file.path(work, "tables.rds"))
saveRDS(records_flat, file.path(work, "models.rds"))
print(tables$pretrend_tests[test == "pre_all", .(study, method, p_value)])
stopifnot(identical(input_md5, tools::md5sum(names(input_md5))),
  identical(code_md5, tools::md5sum(names(code_md5))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, sources = input_md5,
  models = length(records_flat), session = sessionInfo()))
