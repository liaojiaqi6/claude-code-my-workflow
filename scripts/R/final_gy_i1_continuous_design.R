# Continuous I1 exposure: authenticated inputs, common samples and term maps.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: frozen November 23 industrial run and November 24 coverage audit.
# Outputs: named in-memory design, support and inference objects.

continuous_root <- "output/final_gy_i1_continuous_20261126"
continuous_gate <- "output/final_gy_i1_industrial_20261123/gate"
continuous_audit <- "output/final_gy_i1_four_digit_coverage_20261124"
continuous_fe <- "city^year + cic2^year + city^cic2"
reference_year <- 2005L
policy_year <- 2006L
cells_key <- c("city", "year", "cic2")
cesd_years <- 2001:2009
exit_years <- 2002:2009
physical_unit <- 100
target_unit <- 10
forms <- c("raw", "log")
shapes <- c("main4", "joint6", "restricted4")
cesd_outcomes <- c("ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share",
  "so2_removal_share", "ww_facility", "exhaust_facility")
design_sha <- c(
  "output/final_gy_i1_industrial_20261123/gate/manifest.rds" =
    "d24b05307955181372cf26f3bb157e042dcc43b8306908d135af6d0c25081a7a",
  "output/final_gy_i1_four_digit_coverage_20261124/manifest.rds" =
    "c8390423f73f91ac9153b6ec3f52b6aaff7d3a4ee6556d8a7b599dd2a4bd03f0",
  "output/asif_card_gy_final_20261118/published.json" =
    "3a6ee5e07966440f257fb6d5c5c891ccf037c9e82fc15b58fa178143dc07ee00"
)
path_def <- data.table(
  path = c("so2_S", "so2_C", "cod_S", "cod_C", "so2_both", "cod_both"),
  pollutant = c("SO2", "SO2", "COD", "COD", "SO2", "COD"),
  exposure = c("S", "C", "S", "C", "both", "both"),
  own = c(TRUE, FALSE, FALSE, TRUE, FALSE, FALSE))

#' Hash named paths with SHA-256, without loading entire files into R.
hash_sha <- function(paths) {
  stopifnot(all(file.exists(paths)))
  result <- tools::sha256sum(paths)
  stopifnot(!anyNA(result))
  result
}

#' Validate the sealed panels and separately pin the original release receipt.
read_continuous_inputs <- function() {
  stopifnot(identical(hash_sha(names(design_sha)), design_sha))
  gate <- readRDS(file.path(continuous_gate, "manifest.rds"))
  audit <- readRDS(file.path(continuous_audit, "manifest.rds"))
  stopifnot(isTRUE(gate$passed), isTRUE(audit$passed),
    identical(gate$paired_sha256,
      "6a06f3e4c5b8d694a7839dc10523a91c85ebd2e00f440e7e9d33d158dc78b7df"),
    identical(gate$paired_stamp, file.info("Data/ASIF_CARD_final.dta")[, c("size", "mtime")]))
  checks <- lapply(list(gate = gate, audit = audit), `[[`, "artifacts")
  names(checks$gate) <- file.path(continuous_gate, names(checks$gate))
  names(checks$audit) <- file.path(continuous_audit, names(checks$audit))
  cesd_raw <- names(gate$inputs)[grepl("CESD0110_raw\\.dta$", names(gate$inputs))]
  stopifnot(length(cesd_raw) == 1L, identical(gate$inputs[cesd_raw], audit$inputs[cesd_raw]))
  md5 <- c(checks$gate, checks$audit, gate$inputs[cesd_raw])
  stopifnot(!anyNA(md5), identical(md5, tools::md5sum(names(md5))))
  ref <- fread(file.path(continuous_gate, "industry_reference.csv"), encoding = "UTF-8")
  stopifnot(nrow(ref) == 39L, !anyDuplicated(ref$cic2),
    all(is.finite(ref$SO2) & ref$SO2 > 0), all(is.finite(ref$COD) & ref$COD > 0),
    all(is.finite(ref$output) & ref$output > 0),
    identical(as.integer(table(ref$sector)), c(6L, 30L, 3L)))
  ref[, `:=`(intensity_so2 = 10000 * SO2 / output, intensity_cod = 10000 * COD / output)]
  scales <- rbindlist(lapply(c("SO2", "COD"), function(poll) {
    x <- ref[[paste0("intensity_", tolower(poll))]]
    q <- unname(quantile(x, c(.25, .5, .75), type = 7L))
    data.table(pollutant = poll, low = q[1], median = q[2], high = q[3],
      raw_contrast = (q[3] - q[1]) / physical_unit, log_contrast = log2(q[3] / q[1]))
  }))
  list(gate = gate, source_pins = design_sha, source_md5 = md5,
    cesd_raw = cesd_raw, ref = ref, scales = scales)
}

#' Read an authenticated prepared panel and preserve original source row IDs.
read_continuous_panel <- function(dataset, ctx) {
  name <- switch(dataset, ASIF = "asif_panel", CESD = "cesd_stayer_panel",
    CESD_zero = "cesd_zero_missing_panel", EXIT = "transitions")
  stopifnot(!is.null(name))
  d <- readRDS(file.path(continuous_gate, paste0(name, ".rds")))
  if (dataset == "ASIF") setnames(d, "record_id", "row_id")
  if (startsWith(dataset, "CESD")) {
    setnames(d, "source_row", "row_id")
    d[, `:=`(SO2Target_10pp = SO2Target / target_unit, CODTarget_10pp = CODTarget / target_unit,
      asinh_cod_generation = asinh(cod_gen_tons), asinh_so2_generation = asinh(so2_gen_tons))]
  }
  if (dataset == "EXIT") {
    d[, `:=`(row_id = transition_id, SO2Target_10pp = SO2, CODTarget_10pp = COD)]
    stopifnot(all(d$origin_year + 1L == d$year),
      nrow(d[admin_exit_w5 == 1L & asif_disappearance != 1L]) == 0L)
  }
  stopifnot(!anyNA(d$row_id), !anyDuplicated(d$row_id), !anyNA(d$firm_id),
    !anyDuplicated(d[, .(firm_id, year)]), all(d$cic2 %in% ctx$ref$cic2),
    all(d$Post == as.integer(d$year >= policy_year)),
    all(is.finite(d$SO2Target_10pp) & is.finite(d$CODTarget_10pp)))
  u <- unique(d[, .(city, SO2Target_10pp, CODTarget_10pp)])
  stopifnot(!anyNA(u), !anyDuplicated(u$city))
  setorder(d, row_id)
  d
}

#' Rejoin medical equipment by exact CESD source-row IDs and verify key equality.
cesd_medical_rows <- function(d, path) {
  raw <- as.data.table(read_dta(path,
    col_select = tidyselect::all_of(c("firm_CESD", "year", "cic4_code"))))
  stopifnot(all(d$row_id %in% seq_len(nrow(raw))),
    identical(as.character(d$firm_id), as.character(raw$firm_CESD[d$row_id])),
    identical(as.integer(d$year), as.integer(raw$year[d$row_id])))
  hit <- trimws(as.character(raw$cic4_code[d$row_id])) == "3681" & d$cic2 == 36L
  stopifnot(any(hit, na.rm = TRUE))
  d$row_id[which(hit)]
}

#' Attach fixed continuous scores. Products use the same 39-division reference.
make_continuous_design <- function(cells, ctx, scale, shape, dynamic) {
  stopifnot(scale %chin% forms, shape %chin% shapes)
  z <- copy(cells)
  lookup <- ctx$ref[match(z$cic2, cic2)]
  stopifnot(identical(z$cic2, lookup$cic2))
  x_so2 <- lookup$intensity_so2
  x_cod <- lookup$intensity_cod
  med <- ctx$scales$median
  if (scale == "raw") {
    exposure <- list(S = x_so2 / physical_unit, C = x_cod / physical_unit,
      both = ((x_so2 - med[1]) / physical_unit) * ((x_cod - med[2]) / physical_unit))
  } else {
    exposure <- list(S = log2(x_so2), C = log2(x_cod),
      both = log2(x_so2 / med[1]) * log2(x_cod / med[2]))
  }
  m <- switch(shape, main4 = path_def[exposure != "both"], joint6 = copy(path_def),
    restricted4 = path_def[own | exposure == "both"])
  if (dynamic) {
    yrs <- setdiff(sort(unique(z$year)), reference_year)
    stopifnot(reference_year %in% z$year, any(yrs < reference_year), any(yrs >= policy_year))
    m <- m[rep(seq_len(.N), each = length(yrs))]
    m[, year := rep(yrs, times = nrow(m) / length(yrs))]
    m[, term := paste0(path, "_y", year)]
  } else {
    m[, `:=`(year = NA_integer_, term = path)]
  }
  for (k in seq_len(nrow(m))) {
    target <- z[[paste0(m$pollutant[k], "Target_10pp")]]
    when <- if (dynamic) z$year == m$year[k] else z$year >= policy_year
    set(z, j = m$term[k], value = target * exposure[[m$exposure[k]]] * when)
  }
  list(data = z, term_map = m)
}

#' Keep only prepared rows belonging to an announced reporting/leverage case.
subset_continuous <- function(d, scenario, medical_rows = integer()) {
  if (scenario %chin% c("primary_cesd", "without44", "without22_cesd", "without3681")) {
    d <- d[cic2 != 44L]
  }
  if (scenario %chin% c("without22", "without22_cesd")) d <- d[cic2 != 22L]
  if (scenario == "without3681") {
    d <- d[!row_id %in% medical_rows]
    d <- d[d[, .(both = any(year < policy_year) & any(year >= policy_year)),
      by = firm_id][both == TRUE], on = "firm_id", nomatch = 0L]
    setorder(d, row_id)
  }
  d
}

#' Cell means preserve fixed-effect coefficients and city-cluster score sums.
#' Keep within-cell SSE for the exact microdata within R-squared for OLS.
collapse_continuous <- function(d, outcome, estimator) {
  z <- d[, {
    y <- .SD[[1L]]
    avg <- mean(y)
    .(n = .N, total = sum(y), response = avg,
      cell_sse = if (estimator == "OLS") sum((y - avg)^2) else 0,
      SO2Target_10pp = SO2Target_10pp[1L], CODTarget_10pp = CODTarget_10pp[1L])
  }, by = cells_key, .SDcols = outcome]
  setorderv(z, cells_key)
  stopifnot(sum(z$n) == nrow(d), all(is.finite(z$response)), !anyDuplicated(z[, ..cells_key]))
  z
}

#' Remove invalid fixed-effect levels using microdata counts, not cell counts.
#' All three partitions are rechecked recursively after each simultaneous pass.
screen_continuous_cells <- function(z, kind, remove_singletons = TRUE) {
  first <- z
  dropped <- list()
  keys <- list(city_year = c("city", "year"), industry_year = c("cic2", "year"),
    city_industry = c("city", "cic2"))
  repeat {
    reason <- rep(NA_character_, nrow(z))
    for (nm in names(keys)) {
      key <- keys[[nm]]
      support <- z[, .(size = sum(n), events = sum(total)), by = key][z, on = key]
      why <- rep(NA_character_, nrow(z))
      if (remove_singletons) why[support$size == 1L] <- paste0(nm, "_singleton")
      if (kind %chin% c("PPML", "cloglog")) why[support$events == 0] <- paste0(nm, "_zero")
      if (kind == "cloglog") why[support$events == support$size] <- paste0(nm, "_all_exit")
      i <- is.na(reason) & !is.na(why)
      reason[i] <- why[i]
    }
    bad <- !is.na(reason)
    if (!any(bad)) break
    dropped[[length(dropped) + 1L]] <- z[bad, c(cells_key, "n", "total"), with = FALSE][,
      `:=`(reason = reason[bad], iteration = length(dropped) + 1L)]
    z <- z[!bad]
    stopifnot(nrow(z) > 0L)
  }
  lost <- rbindlist(dropped)
  stopifnot(sum(z$n) + sum(lost$n) == sum(first$n))
  list(cells = z, removed = lost)
}

#' Retain microdata rows in active cells, with immutable row order.
rows_in_cells <- function(d, z) {
  pos <- d[z[, ..cells_key], on = cells_key, which = TRUE, nomatch = 0L]
  used <- d[sort(pos)]
  stopifnot(nrow(used) == sum(z$n), !anyDuplicated(used$row_id))
  used
}

#' Weighted residualized rank/condition and distribution of policy leverage.
continuous_rank <- function(design, keep_leverage = FALSE) {
  z <- design$data
  vars <- design$term_map$term
  x <- demean(as.matrix(z[, ..vars]), f = list(interaction(z$city, z$year, drop = TRUE),
    interaction(z$cic2, z$year, drop = TRUE), interaction(z$city, z$cic2, drop = TRUE)),
    weights = z$n, as.matrix = TRUE, tol = 1e-9, iter = 10000L)
  x <- x * sqrt(z$n)
  norm <- sqrt(colSums(x^2))
  stopifnot(all(is.finite(norm) & norm > 0))
  x <- sweep(x, 2L, norm, "/")
  q <- qr(x, tol = 1e-8)
  rc <- rcond(crossprod(x))
  stopifnot(q$rank == length(vars), is.finite(rc), rc > 1e-10)
  leverage <- NULL
  if (keep_leverage) {
    h <- rowSums(qr.Q(q)^2) / length(vars)
    stopifnot(abs(sum(h) - 1) < 1e-9)
    leverage <- rbindlist(lapply(c("cic2", "city"), function(k) {
      data.table(unit = z[[k]], h = h)[, .(share = sum(h)), by = unit][, kind := k]
    }))
  }
  list(rank = q$rank, rcond = rc, leverage = leverage)
}

#' City-cluster Wald blocks based on named, scale-normalized covariance matrices.
continuous_tests <- function(beta, vc, map, clusters, dynamic) {
  sets <- list()
  if (dynamic) {
    m <- map[year < reference_year]
    sets <- list(pre_all = m$term, pre_SO2 = m[pollutant == "SO2", term],
      pre_COD = m[pollutant == "COD", term])
    for (nm in unique(m$path)) sets[[paste0("pre_", nm)]] <- m[path == nm, term]
  }
  sets$cross_zero <- map[path %chin% c("so2_C", "cod_S"), term]
  sets$both_zero <- map[exposure == "both", term]
  sets <- sets[lengths(sets) > 0L]
  tests <- rbindlist(lapply(names(sets), function(nm) {
    terms <- sets[[nm]]
    v <- vc[terms, terms, drop = FALSE]
    r <- cov2cor(v)
    k <- length(terms)
    rank <- qr(r, tol = 1e-9)$rank
    f <- NA_real_
    if (rank == k && clusters > k) {
      f <- sum(forwardsolve(t(chol(r)), beta[terms] / sqrt(diag(v)))^2) / k
    }
    data.table(test = nm, restrictions = k, df = clusters - 1L, rank = rank,
      F_stat = f, p_value = pf(f, k, clusters - 1L, lower.tail = FALSE),
      tested_terms = paste(terms, collapse = "|"))
  }))
  if (nrow(tests)) {
    tests[, p_holm := NA_real_]
    tests[test %chin% c("pre_SO2", "pre_COD"), p_holm := p.adjust(p_value, "holm")]
  }
  tests
}

#' Make a compact model record; retain both fitted terms and sample IDs.
continuous_record <- function(job, micro, map, beta, vc, diagnostics) {
  stopifnot(identical(map$term, names(beta)), identical(dimnames(vc), list(map$term, map$term)),
    all(is.finite(beta)), all(is.finite(vc)), all(diag(vc) > 0))
  df <- uniqueN(micro$city) - 1L
  se <- sqrt(diag(vc))
  crit <- qt(.975, df)
  coefficients <- copy(map)[, `:=`(estimate = as.numeric(beta), std_error = se,
    conf_low = beta - crit * se, conf_high = beta + crit * se,
    p_value = 2 * pt(-abs(beta / se), df))]
  meta <- cbind(job, micro[, .(nobs = .N, firms = uniqueN(firm_id), cities = uniqueN(city),
    industries = uniqueN(cic2), first_year = min(year), last_year = max(year),
    events = if (job$dataset == "EXIT") sum(event) else NA_real_,
    pre_rows = sum(year < policy_year), post_rows = sum(year >= policy_year))])
  meta[, sample_hash := digest(micro$row_id, algo = "sha256")]
  list(metadata = meta, coefficients = coefficients, covariance = vc, row_ids = micro$row_id,
    tests = continuous_tests(beta, vc, map, df + 1L, job$dynamic), diagnostics = diagnostics)
}

#' Seal and atomically publish a verified stage; never overwrite an existing run.
publish_continuous <- function(work, final, signature, metadata = list()) {
  stopifnot(dir.exists(work), !file.exists(final))
  artifacts <- list.files(work, recursive = TRUE)
  stopifnot(length(artifacts) > 0L, !"manifest.rds" %in% artifacts)
  files <- file.path(work, artifacts)
  m <- c(list(passed = TRUE, signature = signature,
    artifacts = setNames(unname(tools::md5sum(files)), artifacts)), metadata)
  stopifnot(!anyNA(m$artifacts))
  saveRDS(m, file.path(work, "manifest.rds"))
  read_continuous_stage(work)
  stopifnot(file.rename(work, final))
  tryCatch(read_continuous_stage(final), error = function(e) {
    if (!file.rename(final, work)) stop("Publication readback failed; quarantine manually.")
    stop(e)
  })
  invisible(m)
}

#' Verify every manifest entry on disk and optionally match its inputs.
read_continuous_stage <- function(root, signature = NULL) {
  m <- readRDS(file.path(root, "manifest.rds"))
  actual <- tools::md5sum(file.path(root, names(m$artifacts)))
  stopifnot(isTRUE(m$passed), identical(unname(m$artifacts), unname(actual)),
    is.null(signature) || identical(m$signature, signature))
  m
}
