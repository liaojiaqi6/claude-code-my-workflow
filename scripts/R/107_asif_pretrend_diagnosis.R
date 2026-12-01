# ============================================================
# October versus strict-ASIF log-output pretrend diagnosis
# Author: Jiaqi Liao / project research workflow
# Purpose: Decompose saved event-study lead tests without refitting models.
# Inputs: Four authenticated October/current I1 log-output model records.
# Outputs: RDS/CSV diagnostics and a COD-lead comparison figure.
# ============================================================

# 0. Setup ---------------------------------------------------------------

set.seed(42)
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
})

input_paths <- c(
  october_six =
    "output/joint_event_pretrends/models/I1_lnoutput.rds",
  october_four = paste0(
    "output/four_term_comparison/ASIF/models/",
    "ASIF_I1_lnoutput_Four_event.rds"
  ),
  current_six = paste0(
    "output/i1_latest_20261110/asif_strict_2004_output/results/models/",
    "STRICT2004__ln_real_output__Joint__Six__joint__event.rds"
  ),
  current_four = paste0(
    "output/i1_latest_20261110/asif_strict_2004_output/results/models/",
    "STRICT2004__ln_real_output__Joint__Four__joint__event.rds"
  ),
  october_results = "output/joint_event_pretrends/results.rds",
  october_metadata =
    "output/joint_event_pretrends/tables/model_samples.csv",
  current_manifest = paste0(
    "output/i1_latest_20261110/asif_strict_2004_output/results/",
    "manifest.rds"
  )
)
expected_md5 <- c(
  october_six = "51885930b973306de31e3d950b4adedf",
  october_four = "78c1d1b4cea57f936b0e35667b1c175c",
  current_six = "ef2b23bca6a46d589f8c47450123d563",
  current_four = "3f73169577f151eda06f1cc72dcf8586",
  october_results = "143acc86bc2b88b5628fadb1a51d4522",
  october_metadata = "563ff482a20c157128cca263633e89f6",
  current_manifest = "aeb0201a8e5b00cd16356965c9599a93"
)
observed_md5 <- unname(tools::md5sum(input_paths))
stopifnot(identical(observed_md5, unname(expected_md5)))

delivery_root <-
  "output/i1_latest_20261110/asif_pretrend_diagnosis_20261112"
work_root <- file.path(delivery_root, ".work")
final_root <- file.path(delivery_root, "report")
if (dir.exists(final_root)) stop("Final pretrend diagnosis already exists.")
if (dir.exists(work_root)) stop("Pretrend diagnosis work directory exists.")
dir.create(file.path(work_root, "tables"), recursive = TRUE)
dir.create(file.path(work_root, "figures"), recursive = TRUE)

# 1. Standardize sealed model records -----------------------------------

parse_term_map <- function(term_names) {
  stopifnot(all(grepl("^(so2|cod)_[SCB]_y[0-9]{4}$", term_names)))
  data.table(
    term = term_names,
    path = sub("_y[0-9]{4}$", "", term_names),
    year = as.integer(sub("^.*_y", "", term_names))
  )[, `:=`(
    pollutant = toupper(sub("_.*$", "", path)),
    group = sub("^.*_", "", path)
  )]
}

make_record <- function(
    release, model_type, coefficient, covariance, term_map,
    observations, firms, pre_rows, post_rows, cities = 305L) {
  stopifnot(
    !anyDuplicated(names(coefficient)),
    identical(rownames(covariance), names(coefficient)),
    identical(colnames(covariance), names(coefficient)),
    setequal(term_map$term, names(coefficient)),
    cities == 305L
  )
  list(
    release = release,
    model_type = model_type,
    coefficient = coefficient,
    covariance = covariance,
    term_map = copy(term_map),
    observations = observations,
    firms = firms,
    pre_rows = pre_rows,
    post_rows = post_rows,
    cities = cities
  )
}

october_six_fit <- readRDS(input_paths[["october_six"]])
october_four_record <- readRDS(input_paths[["october_four"]])
current_six_payload <- readRDS(input_paths[["current_six"]])
current_four_payload <- readRDS(input_paths[["current_four"]])
current_six_record <- current_six_payload$record
current_four_record <- current_four_payload$record
current_six_signature <- current_six_payload$signature
current_four_signature <- current_four_payload$signature
october_results <- readRDS(input_paths[["october_results"]])
october_metadata <- fread(input_paths[["october_metadata"]])
current_manifest <- readRDS(input_paths[["current_manifest"]])

october_six_metadata <- october_metadata[
  definition == "I1" & outcome == "lnoutput"
]
expected_six_paths <- c(
  "so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"
)
expected_four_paths <- c("so2_S", "so2_B", "cod_C", "cod_B")
expected_event_years <- c(2001:2004, 2006:2009)
stopifnot(
  nrow(october_six_metadata) == 1L,
  october_six_metadata$nobs == 839292L,
  october_six_metadata$firms == 120218L,
  october_six_metadata$pre_rows == 420977L,
  october_six_metadata$post_rows == 418315L,
  october_six_metadata$cities == 305L,
  october_results$target_scale == 10,
  october_results$reference_year == 2005L,
  october_results$policy_year == 2006L,
  identical(
    october_results$fixed_effects,
    "city^year + cic2^year + city^cic2"
  ),
  identical(october_results$clustering, "city"),
  october_four_record$signature$target_scale == october_results$target_scale,
  october_four_record$signature$reference_year ==
    october_results$reference_year,
  october_four_record$signature$policy_year == october_results$policy_year,
  identical(
    october_four_record$signature$benchmark_rows,
    october_four_record$signature$eligible_rows
  ),
  identical(
    october_four_record$sample_rows,
    october_four_record$signature$eligible_rows
  ),
  identical(current_manifest$status, "complete"),
  identical(current_manifest$fixed_effects, october_results$fixed_effects),
  identical(current_six_record$sample_rows, current_four_record$sample_rows),
  identical(current_six_signature$years, 2001:2009),
  identical(current_four_signature$years, 2001:2009),
  identical(
    current_six_signature$fixed_effects,
    october_results$fixed_effects
  ),
  identical(
    current_four_signature$fixed_effects,
    october_results$fixed_effects
  ),
  identical(current_six_signature$plan$outcome, "ln_real_output"),
  identical(current_four_signature$plan$outcome, "ln_real_output")
)

records <- list(
  october_six = make_record(
    "October", "Full six-term",
    coef(october_six_fit), vcov(october_six_fit),
    parse_term_map(names(coef(october_six_fit))),
    october_six_metadata$nobs, october_six_metadata$firms,
    october_six_metadata$pre_rows, october_six_metadata$post_rows,
    october_six_metadata$cities
  ),
  october_four = make_record(
    "October", "Restricted four-term",
    coef(october_four_record$fit), october_four_record$covariance,
    october_four_record$term_map,
    october_four_record$metadata$nobs,
    october_four_record$metadata$firms,
    october_four_record$metadata$pre_rows,
    october_four_record$metadata$post_rows,
    october_four_record$metadata$cities
  ),
  current_six = make_record(
    "Current strict", "Full six-term",
    setNames(
      current_six_record$coefficients$estimate,
      current_six_record$coefficients$term
    ),
    current_six_record$covariance,
    current_six_record$term_map,
    current_six_record$metadata$nobs,
    current_six_record$metadata$firms,
    current_six_record$metadata$pre_rows,
    current_six_record$metadata$post_rows,
    current_six_record$metadata$cities
  ),
  current_four = make_record(
    "Current strict", "Restricted four-term",
    setNames(
      current_four_record$coefficients$estimate,
      current_four_record$coefficients$term
    ),
    current_four_record$covariance,
    current_four_record$term_map,
    current_four_record$metadata$nobs,
    current_four_record$metadata$firms,
    current_four_record$metadata$pre_rows,
    current_four_record$metadata$post_rows,
    current_four_record$metadata$cities
  )
)

stopifnot(
  length(records$october_six$coefficient) == 48L,
  length(records$october_four$coefficient) == 32L,
  length(records$current_six$coefficient) == 48L,
  length(records$current_four$coefficient) == 32L,
  setequal(records$october_six$term_map$path, expected_six_paths),
  setequal(records$current_six$term_map$path, expected_six_paths),
  setequal(records$october_four$term_map$path, expected_four_paths),
  setequal(records$current_four$term_map$path, expected_four_paths),
  all(vapply(records, function(value) {
    setequal(value$term_map$year, expected_event_years)
  }, logical(1))),
  all(vapply(records, function(value) {
    !any(value$term_map$year == 2005L)
  }, logical(1)))
)

# 2. Wald decomposition -------------------------------------------------

test_zero <- function(coefficient, covariance, selected, clusters) {
  stopifnot(
    length(selected) > 0L,
    !anyDuplicated(selected),
    all(selected %in% names(coefficient)),
    clusters > length(selected)
  )
  estimate <- coefficient[selected]
  variance <- covariance[selected, selected, drop = FALSE]
  correlation <- variance / outer(sqrt(diag(variance)), sqrt(diag(variance)))
  stopifnot(
    all(is.finite(correlation)),
    qr(correlation)$rank == length(selected)
  )
  statistic <- as.numeric(
    crossprod(estimate, solve(variance, estimate))
  ) / length(selected)
  data.table(
    f_statistic = statistic,
    df_num = length(selected),
    df_denom = clusters - 1L,
    p_value = pf(
      statistic, length(selected), clusters - 1L, lower.tail = FALSE
    )
  )
}

select_terms <- function(term_map, scope, detail) {
  pre <- term_map[year < 2005L]
  if (scope == "period" && detail == "All 2001-2004") return(pre$term)
  if (scope == "period" && detail == "Early 2001-2003") {
    return(pre[year <= 2003L, term])
  }
  if (scope == "period" && detail == "Last lead 2004") {
    return(pre[year == 2004L, term])
  }
  if (scope == "pollutant") return(pre[pollutant == detail, term])
  if (scope == "path") return(pre[path == detail, term])
  if (scope == "year") return(pre[year == as.integer(detail), term])
  stop("Unknown diagnostic selection.")
}

test_plan <- rbindlist(list(
  data.table(
    scope = "period",
    detail = c("All 2001-2004", "Early 2001-2003", "Last lead 2004")
  ),
  data.table(scope = "pollutant", detail = c("SO2", "COD")),
  data.table(
    scope = "path",
    detail = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B")
  ),
  data.table(scope = "year", detail = as.character(2001:2004))
))

test_rows <- list()
for (record_name in names(records)) {
  record <- records[[record_name]]
  for (index in seq_len(nrow(test_plan))) {
    selected <- select_terms(
      record$term_map, test_plan$scope[index], test_plan$detail[index]
    )
    if (!length(selected)) next
    result <- test_zero(
      record$coefficient, record$covariance, selected, record$cities
    )
    result[, `:=`(
      record = record_name,
      release = record$release,
      model_type = record$model_type,
      scope = test_plan$scope[index],
      detail = test_plan$detail[index],
      selected_terms = length(selected)
    )]
    test_rows[[paste(record_name, index, sep = "_")]] <- result
  }
}
wald_decomposition <- rbindlist(test_rows, use.names = TRUE)
setcolorder(
  wald_decomposition,
  c(
    "record", "release", "model_type", "scope", "detail",
    "selected_terms", "f_statistic", "df_num", "df_denom", "p_value"
  )
)

headline_expected <- data.table(
  record = names(records),
  expected_p = c(
    0.0184619893239952, 0.0273860930651312,
    0.00228385252511476, 0.0111273153958827
  )
)
headline_observed <- wald_decomposition[
  scope == "period" & detail == "All 2001-2004",
  .(record, observed_p = p_value)
]
headline_check <- merge(headline_expected, headline_observed, by = "record")
stopifnot(
  nrow(headline_check) == 4L,
  all(abs(headline_check$expected_p - headline_check$observed_p) < 1e-12)
)

# 3. Coefficient comparison ---------------------------------------------

extract_coefficients <- function(record_name) {
  record <- records[[record_name]]
  value <- copy(record$term_map[year < 2005L])
  value[, `:=`(
    estimate = record$coefficient[term],
    std_error = sqrt(diag(record$covariance))[term],
    release = record$release,
    model_type = record$model_type,
    record = record_name
  )]
  critical_value <- qt(0.975, df = record$cities - 1L)
  value[, `:=`(
    conf_low = estimate - critical_value * std_error,
    conf_high = estimate + critical_value * std_error
  )]
  value
}

lead_coefficients <- rbindlist(
  lapply(names(records), extract_coefficients),
  use.names = TRUE,
  fill = TRUE
)
stopifnot(
  nrow(lead_coefficients) == 80L,
  lead_coefficients[
    model_type == "Restricted four-term" & pollutant == "COD", .N
  ] == 16L
)
four_comparison <- dcast(
  lead_coefficients[model_type == "Restricted four-term"],
  path + pollutant + group + year ~ release,
  value.var = c("estimate", "std_error", "conf_low", "conf_high")
)
four_comparison[, estimate_change :=
  `estimate_Current strict` - estimate_October]

sample_comparison <- rbindlist(lapply(names(records), function(record_name) {
  record <- records[[record_name]]
  data.table(
    record = record_name,
    release = record$release,
    model_type = record$model_type,
    observations = record$observations,
    firms = record$firms,
    pre_rows = record$pre_rows,
    post_rows = record$post_rows,
    pre_share = record$pre_rows / record$observations
  )
}))

figure_value <- lead_coefficients[
  model_type == "Restricted four-term" & pollutant == "COD"
]
figure_value[, release := factor(
  release, levels = c("October", "Current strict")
)]
figure <- ggplot(
  figure_value,
  aes(year, estimate, color = release, group = release)
) +
  geom_hline(yintercept = 0, color = "#8795a1") +
  geom_errorbar(
    aes(ymin = conf_low, ymax = conf_high),
    width = 0.08, position = position_dodge(width = 0.16)
  ) +
  geom_line(position = position_dodge(width = 0.16), linewidth = 0.65) +
  geom_point(position = position_dodge(width = 0.16), size = 1.8) +
  facet_wrap(~path, ncol = 2, scales = "free_y") +
  scale_x_continuous(breaks = 2001:2004) +
  scale_color_manual(values = c(
    "October" = "#8795a1", "Current strict" = "#2468a2"
  )) +
  labs(
    title = "Log real output: restricted-model COD leads",
    subtitle = "October and current strict samples; 2005 is the reference year",
    x = "Pre-policy year",
    y = "Coefficient per 10pp target with 95% CI",
    color = NULL,
    caption = paste(
      "Cross-release differences are descriptive; the releases use different",
      "firm-identity systems and are not a paired sample comparison."
    )
  ) +
  theme_minimal(base_size = 11) +
  theme(
    plot.title = element_text(face = "bold", color = "#263746"),
    legend.position = "bottom",
    panel.grid.minor = element_blank(),
    strip.text = element_text(face = "bold")
  )

figure_paths <- file.path(
  work_root, "figures", paste0(
    "four_term_cod_leads_comparison", c(".png", ".pdf")
  )
)
ggsave(figure_paths[1L], figure, width = 9, height = 5.5, dpi = 180,
  bg = "white")
ggsave(figure_paths[2L], figure, width = 9, height = 5.5, bg = "white")

# 4. Export and verify ---------------------------------------------------

tables <- list(
  wald_decomposition = wald_decomposition,
  lead_coefficients = lead_coefficients,
  four_term_lead_comparison = four_comparison,
  sample_comparison = sample_comparison
)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work_root, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work_root, "tables", paste0(name, ".csv")),
    bom = TRUE)
}
saveRDS(tables, file.path(work_root, "diagnostic_bundle.rds"))

artifact_files <- gsub("\\\\", "/", c(
  "diagnostic_bundle.rds",
  file.path("tables", unlist(lapply(names(tables), function(name) {
    paste0(name, c(".rds", ".csv"))
  }), use.names = FALSE)),
  file.path("figures", basename(figure_paths))
))
stopifnot(
  length(artifact_files) == 11L,
  setequal(
    gsub("\\\\", "/", list.files(work_root, recursive = TRUE)),
    artifact_files
  )
)
artifact_md5 <- tools::md5sum(file.path(work_root, artifact_files))
names(artifact_md5) <- artifact_files
manifest <- list(
  version = "asif_pretrend_diagnosis_20261112",
  status = "complete",
  created = format(Sys.time(), tz = "Asia/Shanghai", usetz = TRUE),
  input_md5 = tools::md5sum(input_paths),
  code_md5 = tools::md5sum("scripts/R/107_asif_pretrend_diagnosis.R"),
  artifact_md5 = artifact_md5,
  regressions_refit = FALSE,
  session = sessionInfo()
)
saveRDS(manifest, file.path(work_root, "manifest.rds"))
if (!file.rename(work_root, final_root)) {
  stop("Failed to publish the pretrend diagnosis.")
}

verification_error <- tryCatch({
  published <- readRDS(file.path(final_root, "manifest.rds"))
  published_md5 <- tools::md5sum(
    file.path(final_root, names(published$artifact_md5))
  )
  names(published_md5) <- names(published$artifact_md5)
  stopifnot(
    identical(published$status, "complete"),
    identical(published$artifact_md5, published_md5),
    identical(
      published$input_md5, tools::md5sum(names(published$input_md5))
    ),
    identical(
      published$code_md5, tools::md5sum(names(published$code_md5))
    ),
    length(list.files(final_root, recursive = TRUE)) == 12L
  )
  NULL
}, error = function(condition) condition)
if (!is.null(verification_error)) {
  rolled_back <- file.rename(final_root, work_root)
  stopifnot(rolled_back)
  stop(
    "Pretrend diagnosis verification failed; publication rolled back: ",
    conditionMessage(verification_error)
  )
}

message("Published ASIF pretrend diagnosis to ", final_root, ".")
