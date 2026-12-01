# ============================================================
# Latest-ASIF I1 regression release
# Author: Jiaqi Liao / project research workflow
# Purpose: Estimate approved ASIF, CESD and exit I1 models.
# Inputs: Verified Gate 2 panels and sealed CESD variants.
# Outputs: Versioned compact models, exact samples and tables.
# Options: --resume reuses model files with identical signatures.
# ============================================================

set.seed(20261110)
if (.Platform$OS.type == "windows") {
  invisible(Sys.setlocale("LC_CTYPE", "Chinese (Simplified)_China.utf8"))
}
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
})
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

arguments <- commandArgs(trailingOnly = TRUE)
resume <- "--resume" %in% arguments
data_root <- "Data/derived/i1_latest_asif_20261110"
gate_root <- "output/i1_latest_20261110/gate2"
output_parent <- "output/i1_latest_20261110"
work_root <- file.path(output_parent, ".results_work")
final_root <- file.path(output_parent, "results")
if (dir.exists(final_root)) stop("Final regression release already exists.")
if (dir.exists(work_root) && !resume) {
  stop("Regression work directory exists; rerun with --resume or archive it.")
}
dir.create(file.path(work_root, "models"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(work_root, "tables"), recursive = TRUE, showWarnings = FALSE)

verification_environment <- new.env(parent = globalenv())
sys.source(
  "scripts/R/92_i1_latest_gate2_verify.R",
  envir = verification_environment,
  keep.source = FALSE
)
rm(verification_environment)
invisible(gc())
gate_manifest <- readRDS(file.path(data_root, "manifest.rds"))
code_paths <- c(
  "scripts/R/92_i1_latest_gate2_verify.R",
  "scripts/R/93_i1_latest_regressions.R",
  "scripts/R/94_i1_latest_regression_verify.R",
  "scripts/R/i1_latest_regression_helpers.R",
  "scripts/R/i1_latest_helpers.R"
)
code_md5 <- tools::md5sum(code_paths)
input_paths <- c(
  gate_manifest = file.path(data_root, "manifest.rds"),
  asif_preferred = file.path(data_root, "asif_preferred_panel.rds"),
  asif_replication = file.path(data_root, "asif_replication_panel.rds"),
  exit_risk = file.path(data_root, "exit_risk_panel.rds"),
  exit_rows = file.path(data_root, "exit_estimation_rows.rds"),
  cesd_base = "Data/derived/industry_2002_20261024/cesd_stayer_panel.rds",
  cesd_zero = "Data/derived/industry_2002_20261024/cesd_zero_missing_panel.rds"
)
input_md5 <- tools::md5sum(input_paths)
source_signature <- list(code_md5 = code_md5, input_md5 = input_md5)

paths_six <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L),
  group = rep(c("S", "C", "B"), 2L)
)
paths_four <- paths_six[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]
fixed_effects <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(
  K.adj = TRUE,
  K.fixef = "nonnested",
  K.exact = FALSE,
  G.adj = TRUE,
  G.df = "min",
  t.df = "min"
)

source_signature$runtime <- list(
  r = R.version.string,
  platform = R.version$platform,
  data_table = as.character(packageVersion("data.table")),
  digest = as.character(packageVersion("digest")),
  fixest = as.character(packageVersion("fixest"))
)

asif_outcomes <- c(
  "ln_employment", "ln_real_output", "ln_real_sales", "asinh_real_profit",
  "asinh_real_va", "ln_real_fixed_capital", "asinh_real_investment",
  "investment_rate_change_w005", "investment_rate_change_raw"
)
replication_outcomes <- asif_outcomes[1:6]
cesd_outcomes <- c(
  "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity",
  "asinh_cod_generation", "asinh_so2_generation",
  "cod_removal_share", "so2_removal_share", "ww_facility", "exhaust_facility"
)
cesd_zero_outcomes <- c(
  "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity"
)
exit_outcomes <- c(
  "asif_disappearance",
  paste0("admin_exit_w", 1:5),
  paste0("cancel_exit_w", 1:5),
  paste0("revoke_exit_w", 1:5)
)

#' Expand one declared model-plan block.
#' @param dataset Dataset label.
#' @param sample Sample label.
#' @param outcomes Outcome vector.
#' @param estimator Estimator label.
#' @param path_models Path-model vector.
#' @param dynamics Logical dynamic vector.
#' @return Model-plan data.table.
plan_block <- function(dataset, sample, outcomes, estimator, path_models, dynamics) {
  CJ(
    dataset = dataset,
    sample = sample,
    outcome = outcomes,
    estimator = estimator,
    path_model = path_models,
    dynamic = dynamics,
    sorted = FALSE
  )
}

model_plan <- rbindlist(list(
  plan_block("ASIF", "preferred", asif_outcomes, "OLS", "Six", c(FALSE, TRUE)),
  plan_block("ASIF", "replication", replication_outcomes, "OLS", "Six", FALSE),
  plan_block("CESD", "base", cesd_outcomes, "OLS", "Six", c(FALSE, TRUE)),
  plan_block("CESD", "zero_to_missing", cesd_zero_outcomes, "OLS", "Six", FALSE),
  plan_block("CESD", "base", c("cod_tons", "so2_tons"), "PPML", "Six", FALSE),
  plan_block("EXIT", "risk", exit_outcomes, "OLS", c("Six", "Four"), c(FALSE, TRUE))
))
model_plan[, model_id := paste(
  dataset,
  sample,
  outcome,
  estimator,
  path_model,
  fifelse(dynamic, "event", "static"),
  sep = "__"
)]
stopifnot(nrow(model_plan) == 114L, !anyDuplicated(model_plan$model_id))

model_files <- character()

#' Fit or reload one model with an exact reproducibility signature.
#' @param data Eligible data.table.
#' @param outcome Outcome column.
#' @param dataset Dataset label.
#' @param sample Sample label.
#' @param dynamic Event-study indicator.
#' @param paths Treatment-path dictionary.
#' @param path_label Six or Four.
#' @param row_id Stable row-ID column.
#' @param firm_id Firm-ID column.
#' @param estimator OLS or PPML.
#' @return Compact model record.
run_model <- function(
    data,
    outcome,
    dataset,
    sample,
    dynamic,
    paths,
    path_label,
    row_id,
    firm_id,
    estimator = "OLS") {
  model_id <- paste(
    dataset,
    sample,
    outcome,
    estimator,
    path_label,
    if (dynamic) "event" else "static",
    sep = "__"
  )
  file <- file.path(work_root, "models", paste0(model_id, ".rds"))
  signature <- list(
    source_signature = source_signature,
    model_id = model_id,
    outcome = outcome,
    estimator = estimator,
    dynamic = dynamic,
    # data.table's internal self-reference is intentionally not stable across
    # saveRDS/readRDS; seal a plain data.frame so exact cache checks are valid.
    paths = as.data.frame(paths),
    eligible_rows = length(data[[row_id]]),
    eligible_rows_md5 = digest(data[[row_id]], algo = "md5"),
    fixed_effects = fixed_effects
  )
  if (resume && file.exists(file)) {
    saved <- readRDS(file)
    stopifnot(identical(saved$signature, signature))
    record <- saved$record
  } else {
    record <- fit_i1_model(
      data = data,
      outcome = outcome,
      paths = paths,
      dynamic = dynamic,
      model_id = model_id,
      row_id = row_id,
      firm_id = firm_id,
      estimator = estimator,
      fixed_effects = fixed_effects,
      small_sample = small_sample
    )
    record$metadata[, `:=`(
      dataset = dataset,
      sample = sample,
      path_model = path_label,
      outcome_unit = fifelse(
        dataset == "EXIT",
        "percentage_points",
        "native_transformed_unit"
      )
    )]
    record$coefficients[, `:=`(
      model_id = model_id,
      dataset = dataset,
      sample = sample,
      outcome = outcome,
      path_model = path_label,
      dynamic = dynamic,
      estimator = estimator
    )]
    record$tests[, `:=`(
      model_id = model_id,
      dataset = dataset,
      sample = sample,
      outcome = outcome,
      path_model = path_label,
      dynamic = dynamic,
      estimator = estimator
    )]
    payload <- list(signature = signature, record = record)
    temporary_file <- tempfile(".model_", tmpdir = dirname(file), fileext = ".rds")
    saveRDS(payload, temporary_file)
    readback <- readRDS(temporary_file)
    stopifnot(identical(readback$signature, signature))
    if (!file.rename(temporary_file, file)) {
      unlink(temporary_file)
      stop("Failed to atomically publish model cache: ", model_id)
    }
  }
  model_files <<- c(model_files, file)
  if (length(model_files) %% 10L == 0L) {
    message("Completed ", length(model_files), " of 114 scheduled models.")
  }
  record
}

#' Run one outcome under the requested path models and dynamics.
#' @param data Source panel.
#' @param outcome Outcome column.
#' @param dataset Dataset label.
#' @param sample Sample label.
#' @param row_id Stable row-ID column.
#' @param firm_id Firm-ID column.
#' @param path_models Vector containing Six and optionally Four.
#' @param dynamics Logical vector.
#' @param fixed_rows Optional predeclared eligible row IDs.
#' @param estimator OLS or PPML.
#' @return Named list of compact records.
run_outcome <- function(
    data,
    outcome,
    dataset,
    sample,
    row_id,
    firm_id,
    path_models,
    dynamics,
    fixed_rows = NULL,
    estimator = "OLS") {
  eligible_columns <- unique(c(
    outcome,
    "SO2Target_10pp",
    "CODTarget_10pp",
    "I1",
    "year",
    "Post",
    "city",
    "cic2",
    row_id,
    firm_id
  ))
  eligible <- if (is.null(fixed_rows)) {
    data[is.finite(get(outcome)), ..eligible_columns]
  } else {
    data[get(row_id) %in% fixed_rows, ..eligible_columns]
  }
  if (!is.null(fixed_rows)) {
    stopifnot(
      length(eligible[[row_id]]) == length(fixed_rows),
      setequal(eligible[[row_id]], fixed_rows)
    )
  }
  stopifnot(
    nrow(eligible) > 0L,
    !anyDuplicated(eligible[[row_id]]),
    all(is.finite(eligible[[outcome]])),
    identical(sort(unique(eligible$I1)), c("B", "C", "N", "S"))
  )
  if (estimator == "PPML") stopifnot(all(eligible[[outcome]] >= 0))
  records <- list()
  for (dynamic in dynamics) {
    comparison <- list()
    for (path_model in path_models) {
      paths <- if (path_model == "Six") paths_six else paths_four
      id <- paste(path_model, if (dynamic) "event" else "static", sep = "_")
      comparison[[id]] <- run_model(
        eligible,
        outcome,
        dataset,
        sample,
        dynamic,
        paths,
        path_model,
        row_id,
        firm_id,
        estimator
      )
    }
    if (length(comparison) == 2L) {
      stopifnot(identical(
        comparison[[1L]]$sample_rows,
        comparison[[2L]]$sample_rows
      ))
    }
    records <- c(records, comparison)
  }
  records
}

records <- list()

# 1. ASIF intensive-margin outcomes -------------------------------------------
asif <- as.data.table(readRDS(input_paths[["asif_preferred"]]))
asif[, Post := as.integer(year >= 2006L)]
rate_bounds <- quantile(
  asif[is.finite(investment_rate_change), investment_rate_change],
  c(0.005, 0.995),
  names = FALSE
)
asif[, `:=`(
  ln_employment = fifelse(employment > 0, log(employment), NA_real_),
  ln_real_output = fifelse(routput > 0, log(routput), NA_real_),
  ln_real_sales = fifelse(rsales > 0, log(rsales), NA_real_),
  asinh_real_profit = asinh(rprofit),
  asinh_real_va = asinh(rva),
  ln_real_fixed_capital = fifelse(rfixed > 0, log(rfixed), NA_real_),
  asinh_real_investment = asinh(real_fixed_asset_change),
  investment_rate_change_w005 = fifelse(
    is.finite(investment_rate_change),
    pmax(rate_bounds[1L], pmin(rate_bounds[2L], investment_rate_change)),
    NA_real_
  ),
  investment_rate_change_raw = investment_rate_change
)]
for (outcome in asif_outcomes) {
  value <- run_outcome(
    asif,
    outcome,
    "ASIF",
    "preferred",
    "record_id",
    "firm_id",
    path_models = "Six",
    dynamics = c(FALSE, TRUE)
  )
  records <- c(records, value)
  names(records)[(length(records) - length(value) + 1L):length(records)] <-
    paste("ASIF", "preferred", outcome, names(value), sep = "__")
}
rm(asif)
invisible(gc())

# 2. Historical-cleaning replication sensitivity -----------------------------
replication <- as.data.table(readRDS(input_paths[["asif_replication"]]))
replication[, Post := as.integer(year >= 2006L)]
replication[, `:=`(
  ln_employment = fifelse(employment > 0, log(employment), NA_real_),
  ln_real_output = fifelse(routput > 0, log(routput), NA_real_),
  ln_real_sales = fifelse(rsales > 0, log(rsales), NA_real_),
  asinh_real_profit = asinh(rprofit),
  asinh_real_va = asinh(rva),
  ln_real_fixed_capital = fifelse(rfixed > 0, log(rfixed), NA_real_)
)]
for (outcome in replication_outcomes) {
  value <- run_outcome(
    replication,
    outcome,
    "ASIF",
    "replication",
    "record_id",
    "firm_id",
    path_models = "Six",
    dynamics = FALSE
  )
  records <- c(records, value)
  names(records)[length(records)] <- paste(
    "ASIF", "replication", outcome, names(value), sep = "__"
  )
}
rm(replication)
invisible(gc())

# 3. CESD pollution behavior --------------------------------------------------
#' Prepare one sealed CESD variant for the common I1 estimator.
#' @param path Input RDS path.
#' @return Analysis data.table with explicit 10pp targets and derived outcomes.
prepare_cesd <- function(path) {
  value <- as.data.table(readRDS(path))
  value[, `:=`(
    SO2Target_10pp = SO2Target / 10,
    CODTarget_10pp = CODTarget / 10,
    Post = as.integer(year >= 2006L),
    asinh_cod_generation = asinh(cod_gen_tons),
    asinh_so2_generation = asinh(so2_gen_tons)
  )]
  value
}
cesd <- prepare_cesd(input_paths[["cesd_base"]])
for (outcome in cesd_outcomes) {
  value <- run_outcome(
    cesd,
    outcome,
    "CESD",
    "base",
    "source_row",
    "firm_id",
    path_models = "Six",
    dynamics = c(FALSE, TRUE)
  )
  records <- c(records, value)
  names(records)[(length(records) - length(value) + 1L):length(records)] <-
    paste("CESD", "base", outcome, names(value), sep = "__")
}
rm(cesd)
invisible(gc())

cesd_ppml <- prepare_cesd(input_paths[["cesd_base"]])
for (outcome in c("cod_tons", "so2_tons")) {
  value <- run_outcome(
    cesd_ppml,
    outcome,
    "CESD",
    "base",
    "source_row",
    "firm_id",
    path_models = "Six",
    dynamics = FALSE,
    estimator = "PPML"
  )
  records <- c(records, value)
  names(records)[length(records)] <- paste(
    "CESD", "base", outcome, "PPML", names(value), sep = "__"
  )
}
rm(cesd_ppml)
invisible(gc())

cesd_zero <- prepare_cesd(input_paths[["cesd_zero"]])
for (outcome in cesd_zero_outcomes) {
  value <- run_outcome(
    cesd_zero,
    outcome,
    "CESD",
    "zero_to_missing",
    "source_row",
    "firm_id",
    path_models = "Six",
    dynamics = FALSE
  )
  records <- c(records, value)
  names(records)[length(records)] <- paste(
    "CESD", "zero_to_missing", outcome, names(value), sep = "__"
  )
}
rm(cesd_zero)
invisible(gc())

# 4. Exit: six- and four-term models on frozen identical rows -----------------
exit <- as.data.table(readRDS(input_paths[["exit_risk"]]))
exit_rows <- readRDS(input_paths[["exit_rows"]])
stopifnot(identical(names(exit_rows), exit_outcomes))
for (prefix in c("admin", "cancel", "revoke")) {
  family <- paste0(prefix, "_exit_w", 1:5)
  stopifnot(all(vapply(family[-1L], function(outcome) {
    identical(exit_rows[[outcome]], exit_rows[[family[1L]]])
  }, logical(1))))
}
exit[, (exit_outcomes) := lapply(.SD, function(value) value * 100),
  .SDcols = exit_outcomes]
stopifnot(
  all(vapply(exit_outcomes, function(outcome) {
    all(exit[[outcome]][is.finite(exit[[outcome]])] %in% c(0, 100))
  }, logical(1)))
)
for (outcome in exit_outcomes) {
  value <- run_outcome(
    exit,
    outcome,
    "EXIT",
    "risk",
    "transition_id",
    "firm_id",
    path_models = c("Six", "Four"),
    dynamics = c(FALSE, TRUE),
    fixed_rows = exit_rows[[outcome]]
  )
  records <- c(records, value)
  names(records)[(length(records) - length(value) + 1L):length(records)] <-
    paste("EXIT", "risk", outcome, names(value), sep = "__")
}
rm(exit)
invisible(gc())

# 5. Aggregate, adjust inference families, seal and publish -------------------
metadata <- rbindlist(lapply(records, `[[`, "metadata"), fill = TRUE)
coefficients <- rbindlist(lapply(records, `[[`, "coefficients"), fill = TRUE)
tests <- rbindlist(lapply(records, `[[`, "tests"), fill = TRUE)
warnings <- rbindlist(lapply(names(records), function(id) {
  value <- records[[id]]$warnings
  if (!length(value)) return(NULL)
  data.table(model_id = id, warning = value)
}), fill = TRUE)
coefficients[, `:=`(
  family_type = fifelse(dynamic, "event_coefficients", "static_coefficients"),
  family_id = paste(
    "coefficient",
    dataset,
    sample,
    estimator,
    path_model,
    fifelse(dynamic, "event", "static"),
    sep = "__"
  )
)]
coefficients[, `:=`(
  family_size = .N,
  p_holm = p.adjust(p_value, "holm")
), by = family_id]
tests[, family_id := paste(
  "test",
  dataset,
  sample,
  estimator,
  path_model,
  fifelse(dynamic, "event", "static"),
  family_type,
  sep = "__"
)]
tests[, `:=`(
  family_size = sum(!is.na(p_value)),
  p_holm = p.adjust(p_value, "holm")
), by = family_id]
transformations <- data.table(
  outcome = c("investment_rate_change_w005", "investment_rate_change_raw"),
  transformation = c("winsorized_0.5_99.5_percent", "unwinsorized"),
  lower_bound = c(rate_bounds[1L], NA_real_),
  upper_bound = c(rate_bounds[2L], NA_real_)
)
stopifnot(
  nrow(metadata) == length(records),
  nrow(metadata) == 114L,
  !anyDuplicated(metadata$model_id),
  setequal(metadata$model_id, model_plan$model_id),
  nrow(warnings) == 0L,
  all(metadata$cities >= 2L),
  identical(code_md5, tools::md5sum(code_paths)),
  identical(input_md5, tools::md5sum(input_paths))
)
tables <- list(
  model_plan = model_plan,
  metadata = metadata,
  coefficients = coefficients,
  tests = tests,
  transformations = transformations
)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")), bom = TRUE)
}
sample_rows <- lapply(records, `[[`, "sample_rows")
names(sample_rows) <- metadata$model_id
saveRDS(sample_rows, file.path(work_root, "estimation_samples.rds"))
model_files <- unique(model_files)
expected_model_files <- paste0(metadata$model_id, ".rds")
stopifnot(
  length(model_files) == 114L,
  identical(sort(basename(model_files)), sort(expected_model_files)),
  identical(
    sort(list.files(file.path(work_root, "models"), pattern = "[.]rds$")),
    sort(expected_model_files)
  ),
  length(sample_rows) == 114L,
  !anyDuplicated(names(sample_rows)),
  setequal(names(sample_rows), metadata$model_id)
)
model_md5 <- tools::md5sum(model_files)
names(model_md5) <- basename(model_files)
table_paths <- file.path(
  work_root,
  "tables",
  paste0(names(tables), ".rds")
)
table_md5 <- tools::md5sum(table_paths)
names(table_md5) <- basename(table_paths)
manifest <- list(
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  definition = "I1",
  target_scale = gate_manifest$target_scale,
  fixed_effects = fixed_effects,
  clustering = "city",
  small_sample = small_sample,
  code_md5 = code_md5,
  input_md5 = input_md5,
  runtime = source_signature$runtime,
  model_md5 = model_md5,
  table_md5 = table_md5,
  model_count = nrow(metadata),
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
stopifnot(!dir.exists(final_root))
if (!file.rename(work_root, final_root)) stop("Failed to publish regression release.")
verification_environment <- new.env(parent = globalenv())
verification_error <- tryCatch({
  sys.source(
    "scripts/R/94_i1_latest_regression_verify.R",
    envir = verification_environment,
    keep.source = FALSE
  )
  NULL
}, error = function(condition) condition)
rm(verification_environment)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop("Regression verification failed; publication rolled back: ",
    conditionMessage(verification_error))
}
message("Published ", nrow(metadata), " verified I1 models to ", final_root, ".")
