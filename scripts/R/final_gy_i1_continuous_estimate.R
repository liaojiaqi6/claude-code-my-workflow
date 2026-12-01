# Continuous I1 fixed-effect estimation and auditable preflight.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: authenticated final-GY panels and 2005 national intensity lookup.
# Outputs: staged preflight, raw-level estimates and same-row log robustness.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(haven)
})
source("scripts/R/final_gy_i1_hazard_cox.R", encoding = "UTF-8")
source("scripts/R/final_gy_i1_continuous_design.R", encoding = "UTF-8")
set.seed(20261126)
setDTthreads(4L)
setFixest_nthreads(4L)

# Match the historical city adjustment; apply its observation factor below.
continuous_ssc <- ssc(K.adj = FALSE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")
estimation_code <- file.path("scripts/R", c("final_gy_i1_continuous_estimate.R",
  "final_gy_i1_continuous_design.R", "final_gy_i1_hazard_cox.R",
  "final_gy_i1_hazard_helpers.R", "i1_latest_regression_helpers.R"))

#' Construct a versioned job schedule. Each group shares one outcome and support.
group_plan <- function(ctx) {
  groups <- list()
  add <- function(dataset, scenario, outcomes, role = "eligible", kinds = "OLS",
      use_shapes = "main4", times = c(FALSE, TRUE)) {
    rows <- CJ(outcome = outcomes, estimator = kinds, shape = use_shapes,
      dynamic = times, sorted = FALSE)
    rows[, `:=`(dataset = dataset, scenario = scenario, role = role)]
    rows[, group_id := paste(dataset, scenario, outcome, role, sep = "__")]
    rows[, job_id := paste(group_id, estimator, shape, fifelse(dynamic, "event", "static"),
      sep = "__")]
    groups[[length(groups) + 1L]] <<- rows
  }
  core_asif <- c("ln_real_output", "ln_real_sales", "asinh_real_investment",
    "investment_rate_change_w005")
  add("ASIF", "primary", names(ctx$gate$outcome_years), use_shapes = shapes)
  for (sc in c("without44", "without22")) add("ASIF", sc, core_asif)
  add("CESD", "primary_cesd", cesd_outcomes, use_shapes = shapes)
  add("CESD", "including44", cesd_outcomes)
  for (sc in c("without22_cesd", "without3681")) add("CESD", sc, cesd_outcomes[1:4])
  add("CESD", "primary_cesd", c("cod_tons", "so2_tons"), role = "poisson", kinds = "PPML")
  add("CESD", "including44", c("cod_tons", "so2_tons"), role = "poisson", kinds = "PPML")
  add("EXIT", "primary", "admin_exit_w5", use_shapes = shapes)
  add("EXIT", "primary", "admin_exit_w5", role = "binomial",
    kinds = c("cloglog", "OLS"), use_shapes = shapes)
  add("EXIT", "primary", "admin_exit_w5", role = "cox_finite",
    kinds = c("cloglog", "OLS", "Cox"), use_shapes = shapes)
  add("EXIT", "primary", setdiff(ctx$gate$exit_outcomes, "admin_exit_w5"))
  for (sc in c("without44", "without22")) {
    add("EXIT", sc, "admin_exit_w5", role = "binomial", kinds = c("cloglog", "OLS"))
  }
  add("EXIT", "disappearance_wider", "asif_disappearance", role = "binomial",
    kinds = c("cloglog", "OLS"))
  add("EXIT", "common_endpoints", c("admin_exit_w5", "asif_disappearance"),
    role = "binomial", kinds = c("cloglog", "OLS"))
  out <- rbindlist(groups)
  stopifnot(!anyDuplicated(out$job_id), all(out$scenario != "including44" | out$dataset == "CESD"))
  out
}

#' Describe candidate support, including signed target ranges and division coverage.
continuous_overlap <- function(d, group_id, ctx) {
  pos <- match(d$cic2, ctx$ref$cic2)
  sector <- ctx$ref$sector[pos]
  rows <- d[, .(rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city)),
    by = .(year, cic2, sector)]
  rows[, group_id := group_id]
  targets <- unique(d[, .(city, SO2Target_10pp, CODTarget_10pp)])
  div <- unique(pos)
  s <- ctx$ref$intensity_so2[div]
  c <- ctx$ref$intensity_cod[div]
  summary <- data.table(group_id = group_id, rows = nrow(d), cities = nrow(targets),
    divisions = length(div), target_cor = cor(targets$SO2Target_10pp, targets$CODTarget_10pp),
    so2_target_min = min(targets$SO2Target_10pp), so2_target_max = max(targets$SO2Target_10pp),
    cod_target_min = min(targets$CODTarget_10pp), cod_target_max = max(targets$CODTarget_10pp),
    so2_intensity_min = min(s), so2_intensity_max = max(s),
    cod_intensity_min = min(c), cod_intensity_max = max(c),
    intensity_cor_raw = cor(s, c), intensity_cor_log = cor(log2(s), log2(c)))
  list(rows = rows, summary = summary)
}

#' Prepare an endpoint on fixed origin/destination rows with explicit unknowns.
set_endpoint <- function(d, outcome_name) {
  d <- d[is.finite(get(outcome_name))]
  d[, event := get(outcome_name)]
  stopifnot(all(d$event %in% 0:1))
  exits <- d[event == 1L, .(firm_id, terminal = year)]
  stopifnot(!anyDuplicated(exits$firm_id), nrow(d[exits, on = "firm_id"][year > terminal]) == 0L)
  d
}

#' Screen Cox separation by city, retaining all excluded cells and lost events.
finite_cox_support <- function(d) {
  drops <- list()
  repeat {
    s <- screen_continuous_cells(collapse_continuous(d, "event", "cloglog"), "cloglog")
    if (nrow(s$removed)) {
      drops[[length(drops) + 1L]] <- s$removed[, .(city, year, cic2, n, total, reason)]
      d <- rows_in_cells(d, s$cells)
    }
    cells <- group_cox_rows(d)
    boundary <- local_monotone_cells(cells)
    if (!any(boundary$monotone)) break
    excluded_cities <- unique(cells$city[boundary$monotone])
    drops[[length(drops) + 1L]] <- cells[city %in% excluded_cities,
      .(city, year, cic2, n = at_risk, total = failures, reason = "Cox local separation city")]
    d <- d[!city %in% excluded_cities]
  }
  list(data = d, removed = rbindlist(drops))
}

#' Fit a common-support screen for administrative and disappearance outcomes.
joint_endpoint_support <- function(d) {
  d <- d[!is.na(admin_exit_w5)]
  repeat {
    start <- nrow(d)
    for (endpoint in c("admin_exit_w5", "asif_disappearance")) {
      p <- set_endpoint(d, endpoint)
      z <- screen_continuous_cells(collapse_continuous(p, "event", "cloglog"), "cloglog")
      d <- rows_in_cells(p, z$cells)
    }
    if (nrow(d) == start) break
  }
  d
}

#' Run outcome-level support checks and save exact membership, before fitting.
preflight_continuous <- function(ctx, work) {
  plan <- group_plan(ctx)
  fw <- file.path(work, "groups")
  dir.create(fw, recursive = TRUE)
  groups <- unique(plan[, .(group_id, dataset, scenario, outcome, role)])
  rank_records <- coverage <- overlap <- membership <- exclusions <- vector("list", nrow(groups))
  cox_exclusions <- data.table()
  for (source in unique(groups$dataset)) {
    panel <- read_continuous_panel(source, ctx)
    medical_rows <- if (source == "CESD") cesd_medical_rows(panel, ctx$cesd_raw) else integer()
    if (source == "CESD") {
      check <- read_continuous_panel("CESD_zero", ctx)
      stopifnot(identical(panel[, c("row_id", cesd_outcomes[1:4]), with = FALSE],
        check[, c("row_id", cesd_outcomes[1:4]), with = FALSE]))
      rm(check)
    }
    if (source == "EXIT") {
      admin <- set_endpoint(panel, "admin_exit_w5")
      initial <- screen_continuous_cells(collapse_continuous(admin, "event", "cloglog"), "cloglog")
      bin_rows <- rows_in_cells(admin, initial$cells)
      original_screen <- prune_hazard_fe(admin)
      stopifnot(identical(bin_rows$row_id, admin$row_id[original_screen$used]))
      finite <- finite_cox_support(bin_rows)
      common <- joint_endpoint_support(panel)
      stopifnot(all(finite$data$row_id %in% bin_rows$row_id),
        all(common$row_id %in% bin_rows$row_id), nrow(finite$data) > 0L)
      cox_exclusions <- finite$removed
      rm(admin, initial, bin_rows, original_screen)
    }
    for (g in which(groups$dataset == source)) {
      task <- groups[g]
      job_set <- plan[group_id == task$group_id]
      d <- subset_continuous(panel, task$scenario, medical_rows)
      y <- task$outcome
      years <- switch(source, ASIF = ctx$gate$outcome_years[[y]], CESD = cesd_years,
        EXIT = exit_years)
      d <- d[year %in% years & is.finite(get(y))]
      if (task$role == "poisson") d <- d[get(y) >= 0]
      if (source == "EXIT") {
        if (task$scenario == "common_endpoints") d <- d[row_id %in% common$row_id]
        if (task$role == "cox_finite") d <- d[row_id %in% finite$data$row_id]
        d <- set_endpoint(d, y)
        y <- "event"
      }
      stopifnot(setequal(d$year, years))
      count <- continuous_overlap(d, task$group_id, ctx)
      coverage[[g]] <- count$rows
      overlap[[g]] <- count$summary
      family_type <- switch(task$role, binomial = "cloglog", cox_finite = "cloglog",
        poisson = "PPML", eligible = "OLS")
      z <- collapse_continuous(d, y, family_type)
      screen <- screen_continuous_cells(z, family_type)
      rows <- rows_in_cells(d, screen$cells)
      # Use the binary cell response for both hazards and LPM; scale after fitting.
      if (source == "EXIT" && task$role == "cox_finite") {
        stopifnot(identical(rows$row_id, finite$data$row_id))
      }
      if (source == "EXIT" && task$scenario == "common_endpoints") {
        stopifnot(identical(rows$row_id, common$row_id))
      }
      if (source == "EXIT") {
        group_meta <- rows[, .(row_id, city, year, cic2, firm_id, origin_year, I1, Post,
          SO2Target_10pp, CODTarget_10pp, event)]
      } else {
        group_meta <- rows[, .(row_id, city, year, cic2, firm_id)]
      }
      membership[[g]] <- data.table(group_id = task$group_id, eligible = nrow(d),
        used = nrow(rows), missing_support = nrow(d) - nrow(rows), cells = nrow(screen$cells),
        sha = digest(rows$row_id, algo = "sha256"))
      lost <- screen$removed
      if (nrow(lost)) exclusions[[g]] <- lost[, group_id := task$group_id]
      grid <- unique(job_set[, .(shape, dynamic)])
      qr_records <- vector("list", nrow(grid) * length(forms))
      j <- 0L
      for (scale in forms) for (k in seq_len(nrow(grid))) {
        spec <- grid[k]
        design <- make_continuous_design(screen$cells, ctx, scale, spec$shape, spec$dynamic)
        retain_h <- spec$shape == "main4" && !spec$dynamic
        audit <- continuous_rank(design, retain_h)
        r <- data.table(group_id = task$group_id, scale = scale, shape = spec$shape,
          dynamic = spec$dynamic, rank = audit$rank, rcond = audit$rcond)
        if (retain_h) {
          fwrite(audit$leverage, file.path(fw, paste0(task$group_id, "__", scale, "__hat.csv")))
          r[, `:=`(division_max = max(audit$leverage[kind == "cic2", share]),
            city_max = max(audit$leverage[kind == "city", share]))]
        }
        j <- j + 1L
        qr_records[[j]] <- r
      }
      rank_records[[g]] <- rbindlist(qr_records, fill = TRUE)
      saveRDS(list(micro = group_meta, cells = screen$cells),
        file.path(fw, paste0(task$group_id, ".rds")))
      if (g %% 8L == 0L || g == nrow(groups)) message("Support: ", g, "/", nrow(groups))
    }
    rm(panel)
    invisible(gc())
  }
  stopifnot(all(rbindlist(rank_records)$rcond > 1e-10))
  if (!nrow(cox_exclusions)) cox_exclusions <- data.table(city = integer(), year = integer(),
    cic2 = integer(), n = integer(), total = integer(), reason = character())
  design_stats <- list(model_plan = plan, membership = rbindlist(membership),
    rank = rbindlist(rank_records), annual_coverage = rbindlist(coverage),
    overlap = rbindlist(overlap), exclusions = rbindlist(exclusions),
    cox_exclusions = cox_exclusions, industry_reference = ctx$ref, exposure_contrasts = ctx$scales)
  for (nm in names(design_stats)) {
    if (ncol(design_stats[[nm]])) {
      fwrite(design_stats[[nm]], file.path(work, paste0(nm, ".csv")), bom = TRUE)
    }
  }
  saveRDS(design_stats, file.path(work, "preflight.rds"))
  design_stats
}

#' Fit one frozen model with cell means and microdata small-sample corrections.
fit_continuous_behavior <- function(design, estimator, exit, precise_fixture = FALSE) {
  z <- design$data
  terms <- design$term_map$term
  formula <- as.formula(paste("response ~", paste(terms, collapse = " + "), "|", continuous_fe))
  warning_messages <- character()
  fit <- withCallingHandlers({
    if (estimator == "OLS") {
      feols(formula, z, weights = ~n, vcov = ~city, ssc = continuous_ssc,
        fixef.rm = "none", fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE)
    } else {
      family <- if (estimator == "cloglog") binomial("cloglog") else poisson()
      # Rare-event weighted FE projections converge slowly near the strict
      # fixture tolerance; the production tolerance was checked by tightening it.
      inner_tol <- if (precise_fixture) 1e-10 else 1e-7
      outer_tol <- if (precise_fixture) 1e-11 else 1e-8
      feglm(formula, z, weights = ~n, family = family, vcov = ~city, ssc = continuous_ssc,
        fixef.rm = "none", fixef.tol = inner_tol, fixef.iter = 20000L,
        glm.iter = 250L, glm.tol = outer_tol, notes = FALSE)
    }
  }, warning = function(w) {
    msg <- conditionMessage(w)
    warning_messages <<- c(warning_messages, msg)
    invokeRestart("muffleWarning")
  })
  if (estimator == "cloglog") {
    # A success proportion times its frequency is integer by construction.
    unsafe <- warning_messages[!grepl("non-integer #successes", warning_messages, fixed = TRUE)]
  } else unsafe <- warning_messages
  if (length(unsafe)) stop(paste(unsafe, collapse = "; "), call. = FALSE)
  stopifnot(identical(names(coef(fit)), terms), nobs(fit) == nrow(z),
    identical(as.integer(obs(fit)), seq_len(nrow(z))), all(is.finite(coef(fit))),
    estimator == "OLS" || isTRUE(fit$convStatus))
  k <- attr(vcov(fit, attr = TRUE), "df.K")
  micro_n <- sum(z$n)
  stopifnot(length(k) == 1L, is.finite(k), micro_n > k)
  vc <- vcov(fit) * ((micro_n - 1) / (micro_n - k))
  unit <- if (estimator == "OLS" && exit) 100 else 1
  r2 <- if (estimator == "OLS") {
    base <- fit$ssr_fe_only + sum(z$cell_sse)
    if (base > 0) 1 - (fit$ssr + sum(z$cell_sse)) / base else NA_real_
  } else NA_real_
  list(beta = coef(fit) * unit, covariance = vc * unit^2,
    diagnostics = list(k = k, warnings = warning_messages, within_r2 = r2,
      iterations = fit$iterations, sample_size = micro_n, cells = nrow(z)))
}

#' Validate the weighted-cell implementation against literal individual rows.
fixture_continuous <- function(ctx) {
  d <- CJ(city = 1:15, year = 2003:2008, cic2 = c(6L, 13:17, 22L, 31L, 44L, 45L),
    replicate = 1:13)
  d[replicate <= 4L, drop := rbinom(.N, 1, .2)]
  d <- d[is.na(drop) | drop == 0L][, drop := NULL]
  p <- data.table(city = 1:15, SO2Target_10pp = runif(15, -2, 4),
    CODTarget_10pp = runif(15, 0, 4))
  d[p, on = "city", `:=`(SO2Target_10pp = i.SO2Target_10pp, CODTarget_10pp = i.CODTarget_10pp)]
  d[, `:=`(outcome = rnorm(.N), event = rbinom(.N, 1, .25), count = rpois(.N, 2))]
  checks <- list()
  for (est in c("OLS", "cloglog", "PPML")) for (scale in forms) {
    y <- switch(est, OLS = "outcome", cloglog = "event", PPML = "count")
    z <- collapse_continuous(d, y, est)
    micro <- make_continuous_design(d, ctx, scale, "joint6", TRUE)
    small <- make_continuous_design(z, ctx, scale, "joint6", TRUE)
    f <- as.formula(paste(y, "~", paste(micro$term_map$term, collapse = " + "), "|", continuous_fe))
    ssc_micro <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
      G.adj = TRUE, G.df = "min", t.df = "min")
    raw <- if (est == "OLS") {
      feols(f, micro$data, ssc = ssc_micro, vcov = ~city, fixef.rm = "none", fixef.tol = 1e-9)
    } else {
      feglm(f, micro$data, ssc = ssc_micro, vcov = ~city, fixef.rm = "none",
        fixef.tol = 1e-10, glm.tol = 1e-11, glm.iter = 250L,
        family = if (est == "cloglog") binomial("cloglog") else poisson())
    }
    compact <- fit_continuous_behavior(small, est, FALSE, precise_fixture = TRUE)
    beta_gap <- max(abs(coef(raw) - compact$beta) / pmax(1, abs(coef(raw))))
    v_gap <- max(abs(vcov(raw) - compact$covariance) / pmax(1, abs(vcov(raw))))
    r2_gap <- if (est == "OLS") abs(fitstat(raw, "wr2")$wr2 - compact$diagnostics$within_r2) else 0
    if (!(beta_gap < 2e-6 && v_gap < 2e-6 && r2_gap < 1e-8)) {
      stop(sprintf("Micro vs. cells, %s/%s: coefficient %.6g, covariance %.6g, R2 %.6g",
        est, scale, beta_gap, v_gap, r2_gap), call. = FALSE)
    }
    checks[[length(checks) + 1L]] <- data.table(estimator = est, scale = scale,
      beta_gap = beta_gap, covariance_gap = v_gap, r2_gap = r2_gap)
  }
  rbindlist(checks)
}

#' Fit all announced fixed-effect estimators for one intensity scale.
estimate_continuous <- function(ctx, scale, work, preflight) {
  pre <- readRDS(file.path(preflight, "preflight.rds"))
  plan <- pre$model_plan[estimator != "Cox"]
  plan[, scale := scale]
  records <- vector("list", nrow(plan))
  for (id in unique(plan$group_id)) {
    g <- readRDS(file.path(preflight, "groups", paste0(id, ".rds")))
    stopifnot(identical(digest(g$micro$row_id, algo = "sha256"), pre$membership[group_id == id, sha]))
    # Derive the within-cell binary SSE for LPMs on binomial support.
    ix <- which(plan$group_id == id)
    for (i in ix) {
      task <- plan[i]
      design <- make_continuous_design(g$cells, ctx, scale, task$shape, task$dynamic)
      if (task$dataset == "EXIT" && task$estimator == "OLS") {
        design$data[, cell_sse := total * (1 - response)]
      }
      message_id <- paste(task$job_id, scale, sep = "/")
      fit <- tryCatch(fit_continuous_behavior(design, task$estimator, task$dataset == "EXIT"),
        error = function(e) stop(message_id, ": ", conditionMessage(e), call. = FALSE))
      record <- continuous_record(task, g$micro, design$term_map, fit$beta,
        fit$covariance, fit$diagnostics)
      record$metadata[, within_r2 := fit$diagnostics$within_r2]
      record$row_ids <- NULL # Exact row IDs are frozen once per group in preflight.
      records[[i]] <- record
      if (i %% 16L == 0L || i == nrow(plan)) message(scale, ": ", i, "/", nrow(plan), " fits")
    }
  }
  names(records) <- plan$job_id
  tab <- continuous_tables(records)
  stopifnot(nrow(tab$samples) == nrow(plan), !anyDuplicated(tab$samples$job_id),
    all(is.finite(tab$coefficients$p_value)))
  saveRDS(records, file.path(work, "models.rds"))
  saveRDS(tab, file.path(work, "tables.rds"))
  for (nm in names(tab)) fwrite(tab[[nm]], file.path(work, paste0(nm, ".csv")), bom = TRUE)
  nrow(plan)
}

#' Stack the auditable model records for reporting without fitting again.
continuous_tables <- function(records) {
  list(samples = rbindlist(lapply(records, `[[`, "metadata"), fill = TRUE),
    coefficients = rbindlist(lapply(records, function(rec) {
      cbind(rec$metadata[, .(job_id, group_id, dataset, scenario, outcome, role, estimator,
        shape, dynamic, scale)], rec$coefficients)
    })), tests = rbindlist(lapply(records, function(rec) {
      if (nrow(rec$tests)) cbind(rec$metadata[, .(job_id, group_id, dataset, scenario, outcome,
        role, estimator, shape, dynamic, scale)], rec$tests)
    })))
}

#' Execute preflight or one scale. Published stages are strictly one-shot.
run_continuous <- function() {
  stage <- commandArgs(trailingOnly = TRUE)
  stopifnot(length(stage) == 1L, stage %chin% c("preflight", forms))
  ctx <- read_continuous_inputs()
  final <- file.path(continuous_root, stage)
  work <- tempfile(paste0(".", stage, "_"), tmpdir = continuous_root)
  stopifnot(!file.exists(final), !file.exists(work))
  dir.create(work, recursive = TRUE)
  code <- hash_sha(estimation_code)
  signature <- list(stage = stage, code = code, pinned_sources = ctx$source_pins,
    data_files = ctx$source_md5, R = R.version.string, packages = c(
      fixest = as.character(packageVersion("fixest")), data.table = as.character(packageVersion("data.table"))))
  preflight <- file.path(continuous_root, "preflight")
  if (stage == "preflight") {
    design <- preflight_continuous(ctx, work)
    saveRDS(ctx$gate$outcome_years, file.path(work, "asif_outcome_years.rds"))
    meta <- list(groups = nrow(design$membership), jobs = nrow(design$model_plan))
  } else {
    p <- read_continuous_stage(preflight)
    stopifnot(identical(code, p$signature$code), identical(ctx$source_md5, p$signature$data_files))
    signature$preflight <- hash_sha(file.path(preflight, "manifest.rds"))
    if (stage == "log") {
      raw <- file.path(continuous_root, "raw")
      a <- read_continuous_stage(raw)
      stopifnot(identical(a$signature$preflight, signature$preflight),
        identical(code, a$signature$code))
      signature$raw <- hash_sha(file.path(raw, "manifest.rds"))
    }
    if (stage == "raw") {
      fixtures <- fixture_continuous(ctx)
      saveRDS(fixtures, file.path(work, "microdata_fixture.rds"))
      fwrite(fixtures, file.path(work, "microdata_fixture.csv"))
    }
    meta <- list(models = estimate_continuous(ctx, stage, work, preflight))
  }
  stopifnot(identical(code, hash_sha(estimation_code)),
    identical(ctx$source_md5, tools::md5sum(names(ctx$source_md5))))
  publish_continuous(work, final, signature, meta)
  message("Verified and published ", stage, " in ", final)
}

if (sys.nframe() == 0L) run_continuous()
