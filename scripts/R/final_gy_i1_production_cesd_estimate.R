# Estimate the established I1 production and pollution schedules on sealed panels.
# Inputs: final-GY ASIF gate and the separately verified CESD stayer panels.
# Outputs: fitted coefficients, city-clustered tests and exact model membership.
set.seed(20261120)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(haven)
})
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

root <- "output/final_gy_i1_production_cesd_20261120"
gate_path <- file.path(root, "gate")
final <- file.path(root, "estimates")
work <- file.path(root, ".estimates_work")
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L, all(args == "--resume"), !dir.exists(final))
gate <- verify_hazard_stage(gate_path)
stopifnot(identical(gate$inputs, tools::md5sum(names(gate$inputs))),
  identical(file.info("Data/ASIF_final.dta")[, c("size", "mtime")], gate$final_asif_stamp))

prior_path <- "output/i1_latest_20261110/results/manifest.rds"
extension_path <- "output/i1_latest_20261110/ladder_events_windows/manifest.rds"
previous <- readRDS(prior_path)
extension <- readRDS(extension_path)
panels <- c(base = "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds",
  zero_to_missing = "Data/derived/industry_2002_20261024/cesd_zero_missing_panel.rds")
stopifnot(identical(previous$status, "complete"),
  identical(previous$input_md5[panels], tools::md5sum(unname(panels))),
  identical(extension$input_md5[panels], tools::md5sum(unname(panels))),
  identical(previous$fixed_effects, "city^year + cic2^year + city^cic2"),
  identical(previous$fixed_effects, extension$fixed_effects),
  identical(previous$small_sample, extension$small_sample))
fixed_effects <- previous$fixed_effects
small_sample <- previous$small_sample
input_md5 <- tools::md5sum(c(file.path(gate_path, "manifest.rds"), prior_path, extension_path, unname(panels)))
code_paths <- c("final_gy_i1_production_cesd_estimate.R", "final_gy_i1_hazard_helpers.R",
  "i1_latest_regression_helpers.R")
code_md5 <- tools::md5sum(file.path("scripts/R", code_paths))
signature <- list(code_md5 = code_md5, input_md5 = input_md5, R = R.version.string,
  fixest = as.character(packageVersion("fixest")))
if (dir.exists(work)) {
  stopifnot("--resume" %in% args, identical(readRDS(file.path(work, "signature.rds")), signature))
} else {
  dir.create(file.path(work, "models"), recursive = TRUE)
  saveRDS(signature, file.path(work, "signature.rds"))
}

ladder <- data.table(
  model = rep(c("Broad", "Drop other-only", "Exclusive"), each = 2L),
  arm = rep(c("SO2", "COD"), 3L),
  groups = c("S+C+B+N", "S+C+B+N", "S+B+N", "C+B+N", "S+N", "C+N"),
  focal = c("S+B", "C+B", "S+B", "C+B", "S", "C"),
  comparison = c("S+B vs C+N", "C+B vs S+N", "S+B vs N", "C+B vs N", "S vs N", "C vs N"))
joint <- data.table(model = c("Six", "Four"), arm = "Joint", groups = "S+C+B+N",
  focal = NA_character_, comparison = "S, C, B against N")
paths_six <- hazard_paths
paths_four <- paths_six[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]

#' Expand one approved outcome block into static and event-study specifications.
schedule <- function(dataset, sample, outcomes, estimator, dynamic) {
  specifications <- rbindlist(list(
    copy(ladder)[, dynamic := FALSE], copy(joint)[, dynamic := FALSE],
    if (dynamic) copy(joint)[, dynamic := TRUE]
  ))
  rbindlist(lapply(outcomes, function(variable) copy(specifications)[,
    `:=`(dataset = dataset, sample = sample, outcome = variable, estimator = estimator)]))
}
cesd_outcomes <- c("ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "asinh_cod_generation", "asinh_so2_generation", "cod_removal_share", "so2_removal_share",
  "ww_facility", "exhaust_facility")
asif_outcomes <- names(gate$outcome_years)
asif_cod_events <- rbindlist(lapply(c("ln_real_output", "ln_real_sales"), function(variable) {
  copy(ladder[arm == "COD"])[, `:=`(dynamic = TRUE, dataset = "ASIF", sample = "final_gy",
    outcome = variable, estimator = "OLS")]
}))
plan <- rbindlist(list(schedule("ASIF", "final_gy", asif_outcomes, "OLS", TRUE), asif_cod_events,
  schedule("CESD", "base", cesd_outcomes, "OLS", TRUE),
  schedule("CESD", "zero_to_missing", cesd_outcomes[1:4], "OLS", FALSE),
  schedule("CESD", "base", c("cod_tons", "so2_tons"), "PPML", FALSE)))
plan[, model_id := paste(dataset, sample, outcome, estimator,
  tolower(gsub(" ", "_", model)), arm, fifelse(dynamic, "event", "static"), sep = "__")]
stopifnot(nrow(plan) == 244L, plan[dataset == "ASIF", .N] == 96L,
  plan[dataset == "CESD" & sample == "base" & estimator == "OLS", .N] == 100L,
  plan[sample == "zero_to_missing", .N] == 32L, plan[estimator == "PPML", .N] == 16L,
  !anyDuplicated(plan$model_id))

split_groups <- function(x) strsplit(x, "+", fixed = TRUE)[[1L]]

#' Estimate one exact specification, recording data support and membership.
estimate_one <- function(panel, job, years) {
  outcome_name <- job$outcome
  groups <- split_groups(job$groups)
  fields <- c(outcome_name, "record_id", "firm_id", "year", "city", "cic2", "I1", "Post",
    "SO2Target_10pp", "CODTarget_10pp")
  eligible <- panel[year %in% years & I1 %chin% groups & is.finite(get(outcome_name)), ..fields]
  if (job$estimator == "PPML") eligible <- eligible[get(outcome_name) >= 0]
  stopifnot(setequal(eligible$I1, groups), setequal(eligible$year, years))
  cached <- file.path(work, "models", paste0(job$model_id, ".rds"))
  if (file.exists(cached)) return(readRDS(cached))

  if (job$model == "Six") {
    paths <- paths_six
  } else if (job$model == "Four") {
    paths <- paths_four
  } else {
    focal_groups <- split_groups(job$focal)
    eligible[, I1 := fifelse(I1 %chin% focal_groups, "Focal", "Control")]
    paths <- data.table(path = paste0(tolower(job$arm), "_pooled"), pollutant = job$arm, group = "Focal")
  }
  record <- fit_i1_model(eligible, outcome_name, paths, job$dynamic, job$model_id,
    "record_id", "firm_id", job$estimator, fixed_effects, small_sample)
  if (job$model %chin% ladder$model) {
    record$coefficients[, group := job$focal]
    record$term_map[, group := job$focal]
  }
  if (job$dynamic && job$model %chin% ladder$model) {
    dates <- record$term_map
    subsets <- list(pre_all = dates[year < 2005L, term],
      pre_early_2001_2003 = dates[year <= 2003L, term], pre_2004 = dates[year == 2004L, term])
    b <- setNames(record$coefficients$estimate, record$coefficients$term)
    record$tests <- rbindlist(lapply(names(subsets), function(name) {
      test_i1_zero(b, record$covariance, subsets[[name]], record$metadata$cities)[,
        `:=`(test = name, family_type = paste0("cod_ladder_", name))]
    }))
  }
  record$tests <- record$tests[df_num > 0L]
  record$metadata[, sample_md5 := digest(record$sample_rows, algo = "md5")]
  stopifnot(!any(grepl("not converge|singular|positive semi-definite", record$warnings, ignore.case = TRUE)))
  tmp <- tempfile(".model_", tmpdir = dirname(cached))
  saveRDS(record, tmp)
  stopifnot(file.rename(tmp, cached))
  record
}

#' Read one CESD panel on its original firm-year and pollution definitions.
load_cesd <- function(path) {
  panel <- as.data.table(readRDS(path))
  stopifnot(!anyDuplicated(panel$source_row), !anyDuplicated(panel[, .(firm_id, year)]),
    setequal(panel$year, 2001:2009), setequal(panel$I1, c("S", "C", "B", "N")),
    all(panel$has_pre), all(panel$has_post),
    all(panel[, uniqueN(city) == 1L & uniqueN(cic2) == 1L, by = firm_id]$V1),
    all(panel$Post == as.integer(panel$year >= 2006L)))
  target_data <- as.data.table(zap_labels(read_dta("Data/Target_11FYP.dta")))
  joined <- target_data[unique(panel[, .(city, SO2Target, CODTarget)]), on = "city"]
  stopifnot(!anyNA(joined$SO2_Target), all(joined$SO2_Target == joined$SO2Target),
    all(joined$COD_Target == joined$CODTarget))
  setnames(panel, "source_row", "record_id")
  panel[, `:=`(SO2Target_10pp = SO2Target / 10, CODTarget_10pp = CODTarget / 10,
    asinh_cod_generation = asinh(cod_gen_tons), asinh_so2_generation = asinh(so2_gen_tons))]
  columns <- c("record_id", "firm_id", "year", "city", "cic2", "I1", "Post",
    "SO2Target_10pp", "CODTarget_10pp", cesd_outcomes, "cod_tons", "so2_tons")
  panel[, ..columns]
}

details <- list()
groups <- list()
sample_info <- list()
metadata <- coefficients <- tests <- warnings <- vector("list", nrow(plan))
blocks <- unique(plan[, .(dataset, sample)])
for (block in seq_len(nrow(blocks))) {
  dataset_name <- blocks$dataset[block]
  sample_name <- blocks$sample[block]
  positions <- plan[dataset == dataset_name & sample == sample_name, which = TRUE]
  panel <- if (dataset_name == "ASIF") readRDS(file.path(gate_path, "asif_panel.rds")) else load_cesd(panels[[sample_name]])
  sample_info[[block]] <- panel[, .(dataset = dataset_name, sample = sample_name,
    rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city), industries = uniqueN(cic2))]
  groups[[block]] <- panel[, .(dataset = dataset_name, sample = sample_name,
    rows = .N, firms = uniqueN(firm_id), cities = uniqueN(city)), by = .(year, I1)]
  details[[block]] <- rbindlist(lapply(unique(plan$outcome[positions]), function(variable) {
    panel[, .(dataset = dataset_name, sample = sample_name, outcome = variable,
      rows = .N, finite = sum(is.finite(get(variable))), mean = mean(get(variable)[is.finite(get(variable))])), by = year]
  }))
  message(dataset_name, " ", sample_name, ": ", nrow(panel), " panel rows, ", length(positions), " models.")
  for (position in positions) {
    job <- plan[position]
    years <- if (dataset_name == "ASIF") gate$outcome_years[[job$outcome]] else 2001:2009
    record <- estimate_one(panel, job, years)
    stopifnot(identical(record$metadata$model_id, job$model_id),
      identical(record$metadata$sample_md5, digest(record$sample_rows, algo = "md5")),
      length(record$sample_rows) == record$metadata$nobs, !anyDuplicated(record$sample_rows),
      all(record$sample_rows %in% panel$record_id), nrow(record$coefficients) == record$metadata$terms)
    metadata[[position]] <- record$metadata
    coefficients[[position]] <- record$coefficients[, model_id := job$model_id]
    tests[[position]] <- record$tests[, model_id := job$model_id]
    if (length(record$warnings)) warnings[[position]] <- data.table(model_id = job$model_id, message = record$warnings)
    if (position %% 12L == 0L) message("Verified ", position, " of ", nrow(plan), " models.")
  }
  rm(panel, record)
  invisible(gc())
}

metadata <- merge(plan, rbindlist(metadata), by = c("model_id", "outcome", "estimator", "dynamic"), sort = FALSE)
coef <- merge(plan, rbindlist(coefficients), by = "model_id", sort = FALSE)
lead <- merge(plan, rbindlist(tests, fill = TRUE), by = "model_id", sort = FALSE)
warning_table <- rbindlist(warnings)
if (!nrow(warning_table)) warning_table <- data.table(model_id = character(), message = character())
coef[, `:=`(path_model = fifelse(model %chin% c("Six", "Four"), model, "Ladder"),
  form = fifelse(dynamic, "event", "static"))]
coef[, family_id := paste(dataset, sample, estimator, path_model, form, sep = "__")]
lead[, family_id := paste(dataset, sample, estimator,
  fifelse(model %chin% c("Six", "Four"), model, "Ladder"),
  fifelse(dynamic, "event", "static"), family_type, sep = "__")]
coef[, `:=`(p_holm = p.adjust(p_value, "holm"), family_size = .N), by = family_id]
lead[, `:=`(p_holm = p.adjust(p_value, "holm"), family_size = .N), by = family_id]
same_rows <- metadata[model %chin% c("Six", "Four"),
  .(fits = .N, distinct_samples = uniqueN(sample_md5)), by = .(dataset, sample, estimator, outcome, dynamic)]
stopifnot(nrow(metadata) == nrow(plan), all(same_rows$fits == 2L),
  all(same_rows[estimator == "OLS", distinct_samples] == 1L),
  !anyDuplicated(coef[, .(model_id, term)]), !anyDuplicated(lead[, .(model_id, test)]),
  all(is.finite(coef$estimate) & is.finite(coef$p_value)), all(is.finite(lead$p_value)))

tables <- list(model_plan = plan, model_samples = metadata, coefficients = coef, tests = lead,
  panel_sizes = rbindlist(sample_info), outcome_support = rbindlist(details),
  group_year_support = rbindlist(groups), joint_sample_contracts = same_rows, fit_warnings = warning_table)
for (name in names(tables)) fwrite(tables[[name]], file.path(work, paste0(name, ".csv")))
saveRDS(tables, file.path(work, "tables.rds"))
stopifnot(identical(input_md5, tools::md5sum(names(input_md5))),
  identical(code_md5, tools::md5sum(names(code_md5))),
  identical(gate, verify_hazard_stage(gate_path)))
seal_hazard_stage(work, final, list(passed = TRUE, code_md5 = code_md5, inputs = input_md5,
  model_count = nrow(plan), coefficient_count = nrow(coef), test_count = nrow(lead), session = sessionInfo()))
message("Published ", nrow(plan), " verified I1 models.")
