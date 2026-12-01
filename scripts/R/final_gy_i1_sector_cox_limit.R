# Recover the exact Cox likelihood limit for the expanded disappearance risk set.
# The eight completed Cox fits and all preceding stages retain their signed code.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages(library(fixest))
source("scripts/R/final_gy_i1_hazard_cox.R", encoding = "UTF-8")

root <- "output/final_gy_i1_industrial_20261123"
work <- file.path(root, ".exit_cox_work")
final <- file.path(root, "exit_cox")
stopifnot(!dir.exists(final), dir.exists(work))
signature <- readRDS(file.path(work, "signature.rds"))
stopifnot(signature$stage == "exit_cox", identical(signature$R, R.version.string),
  identical(signature$fixest, as.character(packageVersion("fixest"))),
  identical(signature$code, tools::md5sum(names(signature$code))),
  identical(signature$inputs, tools::md5sum(names(signature$inputs))))
code_md5 <- c(signature$code, tools::md5sum("scripts/R/final_gy_i1_sector_cox_limit.R"))
cloglog <- file.path(root, "exit_cloglog")
verify_hazard_stage(cloglog)
panels <- readRDS(file.path(cloglog, "panels.rds"))
forms <- c(static = FALSE, event = TRUE)

# Find a recession direction composed solely of city–industry and industry–year
# effects. A city's failure years must tie, and no other year for that city can
# put an at-risk cell above the failure level. Transitive reachability gives
# levels satisfying all such constraints in eight nodes per industry.
industry_year_direction <- function(data) {
  values <- data[, {
    years <- sort(unique(year))
    year_index <- match(year, years)
    reach <- diag(TRUE, length(years))
    city_rows <- split(seq_len(.N), city)
    for (rows in city_rows) {
      event_years <- year_index[rows[failures[rows] > 0L]]
      reach[event_years, year_index[rows]] <- TRUE
    }
    for (k in seq_along(years)) reach <- reach | outer(reach[, k], reach[k, ], `&`)
    year_level <- -rowSums(reach)
    city_level <- numeric(.N)
    for (rows in city_rows) {
      event_rows <- rows[failures[rows] > 0L]
      city_level[rows] <- if (length(event_rows)) {
        year_level[year_index[event_rows[1L]]]
      } else {
        min(year_level[year_index[rows]]) - 1
      }
    }
    .(cell_row = .I, city_level = city_level, industry_year_level = -year_level[year_index])
  }, by = cic2][order(cell_row)]
  values[, slope := city_level + industry_year_level]
  stopifnot(all(values$slope <= 0), all(values$slope[data$failures > 0L] == 0))
  values
}

wider <- panels$wider_disappearance
wider_cells <- group_cox_rows(wider)
stopifnot(!any(local_monotone_cells(wider_cells)$monotone))
direction <- industry_year_direction(wider_cells)
boundary <- list(monotone = direction$slope < 0, level = direction$slope)
zero <- wider_cells[boundary$monotone]
finite_cells <- wider_cells[!boundary$monotone]
finite_wider <- wider[!zero, on = .(city, year, cic2)]
stopifnot(nrow(zero) == 2L, all(zero$cic2 == 11L & zero$year == 2002L),
  all(zero$failures == 0L), sum(zero$at_risk) == 2L, setequal(zero$city, c(4115L, 4208L)),
  nrow(wider) - nrow(finite_wider) == 2L, sum(finite_wider$event) == sum(wider$event),
  setequal(wider$city, finite_wider$city), !any(local_monotone_cells(finite_cells)$monotone))
fwrite(zero, file.path(work, "zero_weight_cells_wider_disappearance.csv"))

# The two zero-weight cells expose extra nuisance aliases. Use a stable
# independent nuisance basis and verify the removed columns are exact aliases
# within every surviving risk set. The existing Efron solver is unchanged.
cox_design_at_limit <- function(cells, dynamic, ix) {
  build <- make_i1_design(cells, hazard_paths, dynamic)
  terms <- build$term_map$term
  city_industry <- as.integer(interaction(cells$city, cells$cic2, drop = TRUE))
  industry_year <- as.integer(interaction(cells$cic2, cells$year, drop = TRUE))
  refs <- local_references(cells)
  stopifnot(!any(city_industry[refs] %in% city_industry[!refs]))
  local_ids <- match(city_industry[!refs], unique(city_industry[!refs]))
  local <- sparseMatrix(i = which(!refs), j = local_ids, x = 1,
    dims = c(nrow(cells), max(local_ids)))
  national <- sparseMatrix(i = seq_len(nrow(cells)), j = industry_year, x = 1,
    dims = c(nrow(cells), max(industry_year)))
  policy <- Matrix(as.matrix(build$data[, ..terms]), sparse = TRUE)
  colnames(local) <- paste0("ci_", seq_len(ncol(local)))
  colnames(national) <- paste0("iy_", seq_len(ncol(national)))
  design <- cbind(local, national, policy)
  p <- ncol(local)
  q <- ncol(national)
  info <- evaluate_efron(numeric(ncol(design)), design, cells, ix)$information
  shared <- p + seq_len(q + ncol(policy))
  local_factor <- Cholesky(info[seq_len(p), seq_len(p)], LDL = FALSE, perm = TRUE)
  cross <- as.matrix(info[seq_len(p), shared])
  profile <- as.matrix(info[shared, shared]) - crossprod(cross, as.matrix(solve(local_factor, cross)))
  profile <- (profile + t(profile)) / 2
  scales <- sqrt(pmax(diag(profile), max(diag(profile)) * 1e-11))
  scaled <- profile / tcrossprod(scales)
  national_pivot <- suppressWarnings(chol(scaled[seq_len(q), seq_len(q), drop = FALSE],
    pivot = TRUE, tol = 1e-8))
  keep <- sort(attr(national_pivot, "pivot")[seq_len(attr(national_pivot, "rank"))])
  omit <- setdiff(seq_len(q), keep)
  nuisance <- c(seq_len(p), p + keep)
  nuisance_factor <- Cholesky(info[nuisance, nuisance], LDL = FALSE, perm = TRUE)
  alias_coefficients <- solve(nuisance_factor, as.matrix(info[nuisance, p + omit]))
  alias_residual <- as.matrix(national[, omit] - design[, nuisance] %*% alias_coefficients)
  reference <- match(cells$set_id, cells$set_id)
  alias_error <- max(abs(alias_residual - alias_residual[reference, , drop = FALSE]))
  chosen <- c(keep, q + seq_len(ncol(policy)))
  block <- scaled[chosen, chosen, drop = FALSE]
  block_condition <- rcond(block)
  stopifnot(is.finite(block_condition), block_condition > 1e-10,
    all(is.finite(chol(block))), alias_error < 1e-7)
  design <- design[, c(seq_len(p), shared[chosen]), drop = FALSE]
  stopifnot(identical(tail(colnames(design), length(terms)), terms))
  local_keys <- unique(data.table(city = cells$city[!refs], cic2 = cells$cic2[!refs],
    term = colnames(local)[local_ids]))
  year_keys <- unique(data.table(cic2 = cells$cic2, year = cells$year,
    term = colnames(national)[industry_year]))[term %in% colnames(design)]
  list(matrix = design, term_map = build$term_map, local_keys = local_keys, year_keys = year_keys,
    local_effects = p, industry_year_effects = length(keep), nuisance_aliases = length(omit),
    profiled_rcond = block_condition, alias_error = alias_error)
}

fit_at_limit <- fit_grouped_cox
environment(fit_at_limit) <- new.env(parent = environment(fit_grouped_cox))
environment(fit_at_limit)$cox_design <- cox_design_at_limit

# Reproduce the ordinary Cox/Efron comparison that preceded the eight saved fits.
fixture <- CJ(city = 1:14, cic2 = 1:5, year = 2002:2009, replicate = 1:16)
policy <- data.table(city = 1:14, SO2Target_10pp = runif(14L, -1, 3),
  CODTarget_10pp = runif(14L, -1, 2))
fixture[policy, on = "city", `:=`(SO2Target_10pp = i.SO2Target_10pp, CODTarget_10pp = i.CODTarget_10pp)]
fixture[, `:=`(I1 = c("S", "C", "B", "N", "N")[cic2], origin_year = year - 1L,
  Post = as.integer(year >= 2006L), transition_id = .I, firm_id = .I)]
fixture[, event := as.integer(replicate <= sample(2:7, 1L)), by = .(city, cic2, year)]
efron <- rbindlist(lapply(forms, function(dynamic) {
  verify_ordinary_cox(fixture, dynamic, "Synthetic tied annual intervals")
}))

records <- list()
for (study in names(panels)) {
  active <- panels[[study]]
  if (study == "wider_disappearance") {
    active <- finite_wider
  } else {
    cells <- group_cox_rows(active)
    removed <- cells[local_monotone_cells(cells)$monotone]
    active <- active[!removed, on = .(city, year, cic2)]
  }
  for (form in names(forms)) {
    id <- paste(study, form, sep = "__")
    path <- file.path(work, "models", paste0(id, ".rds"))
    dynamic <- forms[[form]]
    if (file.exists(path)) {
      record <- readRDS(path)
    } else {
      stopifnot(study == "wider_disappearance")
      message("Fitting exact sparse-industry Cox limit: ", form)
      fit <- fit_at_limit(finite_cells, dynamic)
      term_map <- fit$design$term_map
      record <- hazard_record(active, term_map, fit$beta[term_map$term], fit$vcov, "City-stratified Cox", dynamic)
      record$diagnostics <- fit[c("iterations", "max_gradient", "max_nuisance", "loglik")]
      record$nuisance_basis <- fit$design[c("nuisance_aliases", "profiled_rcond", "alias_error")]
      record$limit <- verify_monotone_limit(fit, wider_cells, boundary, dynamic)
      stopifnot(isTRUE(all.equal(unname(record$covariance),
        unname(crossprod(fit$projected_scores)), tolerance = 1e-9)))
      temporary <- tempfile(".model_", tmpdir = dirname(path))
      saveRDS(record, temporary)
      stopifnot(file.rename(temporary, path))
    }
    stopifnot(identical(record$transition_ids, active$transition_id),
      nrow(record$coefficients) == if (dynamic) 42L else 6L)
    if (dynamic) stopifnot(nrow(record$tests) == 9L,
      all(record$tests$covariance_rank == record$tests$df_num), all(is.finite(record$tests$p_value)))
    for (table in c("summary", "coefficients", "tests")) {
      if (nrow(record[[table]])) record[[table]][, `:=`(study = study, form = form)]
    }
    records[[id]] <- record
  }
}
limits <- rbindlist(lapply(records[c("wider_disappearance__static", "wider_disappearance__event")], "[[", "limit"))
stopifnot(nrow(limits) == 8L)
fwrite(limits, file.path(work, "wider_limit_validation.csv"))
tables <- list(model_samples = rbindlist(lapply(records, "[[", "summary")),
  coefficients = rbindlist(lapply(records, "[[", "coefficients")),
  tests = rbindlist(lapply(records, "[[", "tests"), fill = TRUE), efron_validation = efron)
stopifnot(nrow(tables$model_samples) == 10L, nrow(tables$coefficients) == 240L,
  nrow(tables$tests) == 45L, all(is.finite(tables$coefficients$p_value)))
for (name in names(tables)) fwrite(tables[[name]], file.path(work, paste0(name, ".csv")), bom = TRUE)
saveRDS(tables, file.path(work, "tables.rds"))
stopifnot(identical(code_md5, tools::md5sum(names(code_md5))),
  identical(signature$inputs, tools::md5sum(names(signature$inputs))))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = signature$inputs,
  models = nrow(tables$model_samples), wider_zero_weight = zero, session = sessionInfo()))
message("Cox complete: two zero-weight transitions in the wider sample and ten verified fits.")
