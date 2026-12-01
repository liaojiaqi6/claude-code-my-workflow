# Final-GY five-year administrative exit: six-term I1 complementary log-log.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: archived I1 exit risk rows. Outputs: matched support and fitted models.

suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(20261119)
setDTthreads(4L)
setFixest_nthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

# Verify the installed high-dimensional binomial implementation on supported data.
fixture <- CJ(city = 1:4, year = 1:6, replicate = 1:50)
fixture[, x := rnorm(.N)]
fixture[, event := rbinom(.N, 1L, 1 - exp(-exp(-1 + 0.2 * x + city / 10)))]
fixture[city == 4L, event := 0L]
fixture[, `:=`(cic2 = 1L, transition_id = .I, firm_id = .I, I1 = "N")]
checked <- fixture[prune_hazard_fe(fixture)$used]
stopifnot(nrow(checked) == fixture[city != 4L, .N])
cloglog_family <- binomial(link = "cloglog")
fixture_fixest <- feglm(event ~ x | city + year, data = checked,
  family = cloglog_family, fixef.rm = "none", notes = FALSE)
fixture_dense <- glm(event ~ x + factor(city) + factor(year), data = checked,
  family = cloglog_family, control = glm.control(epsilon = 1e-10))
stopifnot(isTRUE(all.equal(coef(fixture_fixest)[["x"]], coef(fixture_dense)[["x"]],
  tolerance = 1e-6)))

root <- file.path(hazard_root, "cloglog")
stopifnot(!dir.exists(root))
dir.create(hazard_root, recursive = TRUE, showWarnings = FALSE)
work <- tempfile(".cloglog_", tmpdir = hazard_root)
dir.create(work)
code <- c("scripts/R/final_gy_i1_hazard_cloglog.R",
  "scripts/R/final_gy_i1_hazard_helpers.R", "scripts/R/i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(code)
archive <- read_archived_i1_exit()
d <- archive$data
screen <- prune_hazard_fe(d)
keep <- d[screen$used]
flow <- rbindlist(list(
  d[, .(stage = "Archived linear DDD rows", transitions = .N,
    firms = uniqueN(firm_id), cities = uniqueN(city), events = sum(event))],
  keep[, .(stage = "Finite fixed-effect binomial support", transitions = .N,
    firms = uniqueN(firm_id), cities = uniqueN(city), events = sum(event))]
))
stopifnot(nrow(d) == nrow(keep) + nrow(screen$removed),
  sum(d$event) == sum(keep$event) + sum(screen$removed$event),
  !anyDuplicated(screen$removed$transition_id),
  !any(screen$removed$transition_id %in% keep$transition_id))
print(flow)
support <- keep[, .(transitions = .N, events = sum(event), cities = uniqueN(city)),
  by = .(year, I1)][order(year, I1)]
stopifnot(nrow(support) == 32L, all(support$cities > 1L))
print(support)
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")

#' Estimate one cloglog and one matched-row linear DDD from a shared term map.
fit_matched_hazards <- function(d, dynamic) {
  design <- make_i1_design(d, hazard_paths, dynamic)
  x <- design$data
  terms <- design$term_map$term
  stopifnot(length(terms) == if (dynamic) 42L else 6L)
  rhs <- paste(terms, collapse = " + ")
  formula <- function(response) as.formula(paste(response, "~", rhs, "|", hazard_fe))
  warnings <- character()
  clog <- withCallingHandlers(
    feglm(formula("event"), data = x, family = cloglog_family, vcov = ~city,
      ssc = small_sample, fixef.rm = "none", glm.iter = 200L, glm.tol = 1e-9,
      fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE, mem.clean = TRUE),
    warning = function(w) {
      warnings <<- c(warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  stopifnot(isTRUE(clog$convStatus), identical(names(coef(clog)), terms),
    nobs(clog) == nrow(x), identical(as.integer(obs(clog)), seq_len(nrow(x))),
    !any(grepl("not converge|diverg|singular|removed|not positive", warnings, ignore.case = TRUE)))
  clog_result <- hazard_record(x, design$term_map, coef(clog), vcov(clog),
    "Complementary log-log", dynamic, warnings)
  rm(clog)
  x[, event_pp := 100 * event]
  ols <- feols(formula("event_pp"), data = x, vcov = ~city, ssc = small_sample,
    fixef.rm = "none", fixef.tol = 1e-9, fixef.iter = 10000L,
    notes = FALSE, mem.clean = TRUE)
  stopifnot(identical(names(coef(ols)), terms), nobs(ols) == nrow(x),
    identical(as.integer(obs(ols)), seq_len(nrow(x))))
  ols_result <- hazard_record(x, design$term_map, coef(ols), vcov(ols),
    "OLS (hazard rows)", dynamic)
  list(cloglog = clog_result, matched_ols = ols_result)
}

message("Fitting the six-term static complementary log-log model.")
static <- fit_matched_hazards(keep, FALSE)
message("Fitting the 42-coefficient complementary log-log event study.")
event <- fit_matched_hazards(keep, TRUE)
print(event$cloglog$tests)
fig_data <- list(static = static, event = event, flow = flow, support = support,
  prior = archive[c("benchmark_samples", "benchmark_coefficients", "benchmark_tests")])
saveRDS(fig_data, file.path(work, "models.rds"))
saveRDS(keep, file.path(work, "estimation_panel.rds"))
saveRDS(screen$removed, file.path(work, "dropped_rows.rds"))
fwrite(screen$removed[, .(transitions = .N, events = sum(event)),
  by = .(iteration, reason, year, I1)][order(iteration, reason, year, I1)],
  file.path(work, "dropped_by_year_group.csv"))
fwrite(flow, file.path(work, "sample_flow.csv"))
fwrite(support, file.path(work, "support_by_year_group.csv"))
stopifnot(identical(archive$input_md5, tools::md5sum(names(archive$input_md5))),
  identical(code_md5, tools::md5sum(code)))
seal_hazard_stage(work, root, list(passed = TRUE, code_md5 = code_md5,
  input_md5 = archive$input_md5, session = sessionInfo()))
message("Published verified complementary log-log and matched-row linear estimates.")
