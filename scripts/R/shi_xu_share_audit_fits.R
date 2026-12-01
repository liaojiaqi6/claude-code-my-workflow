# Shi and Xu (2018), Table 2, column 1. Trace changes in the exporter-share
# coefficient as firm-year screens and industry assignments change individually.
# Run from the repository root after shi_xu_share_bridge_cells.R.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(jsonlite)
})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_share_audit_20261129"
previous <- "output/shi_xu_2018_table2_20261129"
destination <- file.path(run, "models")
stopifnot(!file.exists(destination))
inputs <- c(bridge = file.path(run, "panel/cells.csv"),
            historical = file.path(previous, "panel/cells.csv"),
            named = file.path(previous, "panel/named_cells.csv"),
            exposures = file.path(previous, "exposure/industry.csv"),
            targets = file.path(previous, "exposure/provinces.csv"),
            principal = file.path(previous, "models/benchmark.csv"),
            alternative = file.path(previous, "models/diagnostic_estimates.csv"))
before <- tools::sha256sum(inputs)
cells <- fread(inputs["bridge"])
exposures <- fread(inputs["exposures"], encoding = "UTF-8")
targets <- fread(inputs["targets"])
published <- fread(inputs["principal"])[outcome == "exporter_share"]
alternative <- fread(inputs["alternative"])[case == "named_2002" & outcome == "exporter_share" &
                                            model == "so2_only" & term == "so2"]
keys <- c("province", "industry", "year")
screen_order <- c("observed_exports", "financials", "employment", "accounts", "dates")
stages <- c(screen_order, "common")
schemes <- c("historical", "named")
stopifnot(nrow(published) == 1L, nrow(alternative) == 1L,
          published$published_b == -.004, published$published_n == 7137L,
          setequal(cells$industry_scheme, schemes), all(stages %in% cells$stage),
          !anyDuplicated(cells, by = c("stage", "industry_scheme", keys)),
          !anyDuplicated(exposures$industry), !anyDuplicated(exposures$exposure_cic2),
          !anyDuplicated(targets$province), sum(targets$so2_target == 0) == 5L)
count_fields <- c(keys, "weight", "exporters")
for (scheme in schemes) {
  old <- fread(inputs[scheme], select = count_fields)
  if (scheme == "historical") {
    old[, industry := exposures$exposure_cic2[match(industry, exposures$industry)]]
  }
  check <- cells[stage == "dates" & industry_scheme == scheme, ..count_fields]
  setorderv(old, keys)
  setorderv(check, keys)
  stopifnot(!anyNA(old), isTRUE(all.equal(as.data.frame(old), as.data.frame(check),
                                         check.attributes = FALSE, tolerance = 0)))
}
design <- merge(cells, exposures[, .(industry = exposure_cic2, so2_emissions)],
                by = "industry", all.x = TRUE)
design <- merge(design, targets[, .(province, so2_target)], by = "province", all.x = TRUE)
setorderv(design, c("industry_scheme", "stage", keys))
stopifnot(nrow(design) == nrow(cells), !anyNA(design), all(design$weight >= 1),
          all(design$weight == floor(design$weight)),
          all(design$exporters >= 0 & design$exporters <= design$weight),
          max(abs(design$exporters / design$weight - design$exporter_share)) < 1e-12,
          all(design$so2_emissions > 0), all(design$so2_target >= 0))
# Targets are measured in percentage points. A zero takes transformed value 0.
design[, exposure := log(fifelse(so2_target == 0, 1, so2_target)) *
                     (year >= 2006L) * log(so2_emissions)]
design[, province_year := .GRP, by = .(province, year)]
design[, industry_year := .GRP, by = .(industry, year)]
design[, province_industry := .GRP, by = .(province, industry)]
correction <- ssc(K.adj = TRUE, K.fixef = "nonnested", G.adj = TRUE, G.df = "min", t.df = "min")

# The scores use one global weighted projection per regression. Their normalized
# sums by group partition the fitted coefficient. They are not subgroup fits.
fit_stage <- function(d) {
  fit <- feols(exporter_share ~ exposure | province_year + industry_year + province_industry,
               data = d, weights = ~weight, vcov = ~province_industry, ssc = correction,
               fixef.rm = "none", fixef.tol = 1e-9, demeaned = TRUE, notes = FALSE)
  n <- nrow(d)
  clusters <- uniqueN(d$province_industry)
  w <- d$weight
  x <- as.numeric(fit$X_demeaned)
  y <- as.numeric(fit$y_demeaned)
  cross <- w*x*y
  ssx <- w*x^2
  ssy <- sum(w*y^2)
  denominator <- sum(ssx)
  b <- unname(coef(fit)[1L])
  std_error <- unname(se(fit)[1L])
  mean_share <- sum(d$exporters)/sum(w)
  # Stata aweight summary convention uses N cells in the finite-sample SD.
  sd_share <- sqrt(sum(w*(d$exporter_share - mean_share)^2)/sum(w) * n/(n-1L))
  k <- degrees_freedom(fit, "k", vcov = ~province_industry, ssc = correction)
  cluster_scores <- rowsum(w*x*(y-b*x), d$province_industry, reorder = FALSE)
  se_check <- sqrt(sum(cluster_scores^2) * clusters/(clusters-1L) * (n-1L)/(n-k))/denominator
  stopifnot(identical(obs(fit), seq_len(n)), all(fit$weights == w),
            abs(sum(cross)/denominator - b) < 1e-11, abs(se_check-std_error) < 1e-10,
            abs(mean_share - weighted.mean(d$exporter_share, w)) < 1e-12)
  ci <- qt(.975, clusters-1L) * std_error
  p <- 2 * pt(-abs(b / std_error), clusters-1L)
  values <- data.table(n_cells = n, weight_total = sum(w), exporters = sum(d$exporters),
                       n_clusters = clusters, mean_share = mean_share, sd_share = sd_share,
                       estimate = b, se = std_error, ci_low = b-ci, ci_high = b+ci, p = p,
                       r2 = unname(r2(fit, "r2")), numerator = sum(cross), denominator = denominator,
                       within_correlation = sum(cross)/sqrt(denominator*ssy),
                       publication_gap = b - published$published_b)
  dimensions <- c("industry", "province", "year")
  groups <- rbindlist(lapply(dimensions, function(dim) {
    g <- data.table(code = d[[dim]], weight = w, cross, ssx)[,
      .(n_cells = .N, weight_total = sum(weight), covariance_sum = sum(cross),
        exposure_squares = sum(ssx), contribution = sum(cross)/denominator,
        exposure_weight = sum(ssx)/denominator), by = code]
    stopifnot(abs(sum(g$contribution)-b) < 1e-11, abs(sum(g$exposure_weight)-1) < 1e-11)
    g[, dimension := dim]
  }))
  list(values = values, groups = groups)
}

values <- list()
groups <- list()
for (scheme in schemes) {
  for (stage_name in unique(c(stages, cells$stage))) {
    d <- design[industry_scheme == scheme & stage == stage_name]
    stopifnot(nrow(d) > 0L)
    result <- fit_stage(d)
    key <- paste(scheme, stage_name, sep = "/")
    values[[key]] <- result$values[, `:=`(stage = stage_name, industry_scheme = scheme)]
    groups[[key]] <- result$groups[, `:=`(stage = stage_name, industry_scheme = scheme)]
  }
}
v <- rbindlist(values)
g <- rbindlist(groups)
setcolorder(v, c("stage", "industry_scheme"))
setcolorder(g, c("stage", "industry_scheme", "dimension", "code"))
g[dimension == "industry", industry_name := exposures$industry_zh[match(code, exposures$exposure_cic2)]]
stopifnot(all(abs(v[stage == "dates" & industry_scheme == "historical", estimate] -
                    c(published$estimate, .00111197752352358)) < 1e-10),
          all(abs(v[stage == "dates" & industry_scheme == "named", estimate] -
                    c(alternative$estimate, .00105484972968112)) < 1e-10),
          v[stage == "common", uniqueN(weight_total)] == 1L,
          v[stage == "common", uniqueN(exporters)] == 1L,
          abs(diff(v[stage == "common", mean_share])) < 1e-14)

compare <- function(type, scheme_a, stage_a, scheme_b, stage_b) {
  a <- v[industry_scheme == scheme_a & stage == stage_a]
  b <- v[industry_scheme == scheme_b & stage == stage_b]
  stopifnot(nrow(a) == 1, nrow(b) == 1)
  data.table(type, from_scheme = scheme_a, from_stage = stage_a, to_scheme = scheme_b, to_stage = stage_b,
             b_from = a$estimate, b_to = b$estimate, delta = b$estimate - a$estimate,
             weight_delta = b$weight_total - a$weight_total, cells_delta = b$n_cells - a$n_cells,
             exporter_delta = b$exporters - a$exporters, mean_delta = b$mean_share - a$mean_share,
             sd_delta = b$sd_share - a$sd_share)
}
sample_steps <- rbindlist(lapply(schemes, function(scheme) {
  rbindlist(lapply(seq_len(length(screen_order)-1L), function(i) {
    compare("sample", scheme, screen_order[i], scheme, screen_order[i+1L])
  }))
}))
mapping_steps <- rbind(compare("mapping", "historical", "dates", "historical", "common"),
                       compare("mapping", "historical", "common", "named", "common"),
                       compare("mapping", "named", "common", "named", "dates"))
stopifnot(all(sample_steps$weight_delta <= 0L),
          abs(sum(mapping_steps$delta) - (alternative$estimate-published$estimate)) < 1e-10,
          mapping_steps[2, weight_delta] == 0L, mapping_steps[2, exporter_delta] == 0L)
bridges <- rbind(sample_steps, mapping_steps)
stopifnot(identical(before, tools::sha256sum(inputs)))
work <- tempfile(".share-models-", tmpdir = run)
stopifnot(dir.create(work))
fwrite(v, file.path(work, "stages.csv"))
fwrite(bridges, file.path(work, "bridges.csv"))
fwrite(g, file.path(work, "contributions.csv"))
saveRDS(list(stages = v, bridges = bridges, contributions = g), file.path(work, "audit.rds"))
write_json(list(inputs = as.list(setNames(as.character(before), names(inputs))),
                published_coefficient = published$published_b, published_cells = published$published_n,
                coefficient = "sum(weight * residualized exposure * residualized share) / sum(weight * residualized exposure^2)",
                exposure = "ln(positive province SO2 target in percentage points), with 0 coded as 0, times post-2005 times ln(2003-2005 national SO2 industry emissions)",
                inference = "Province-industry clustered CR1, absorbed province-year, industry-year and province-industry fixed effects, all singleton cells retained.",
                group_sums = "Contributions by province, industry, or year add to each reconstruction slope. Individual contributions use the projection and denominator from that full fit.",
                runtime = c(R = as.character(getRversion()), fixest = as.character(packageVersion("fixest")))),
           file.path(work, "receipt.json"), pretty = TRUE, auto_unbox = TRUE)
stopifnot(!file.exists(destination), file.rename(work, destination))
