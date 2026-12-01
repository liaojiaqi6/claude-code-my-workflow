# CESD measurement construction for versioned, data-only geography preparation.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: raw/corrected CESD rows; geography and sample selection belong to callers.
# Outputs: independent data.table copies; no file writes or model dependencies.
# Source semantics: script 23 measurement block and script 26 zero-cell recode.

#' Construct the original script-23 CESD measurements on a private copy.
#' @param panel A data.frame or data.table containing all 16 raw measurement fields.
#' @return A data.table with unchanged rows, order and unrelated input columns.
#'   Negative/nonfinite raw measurements become NA; recorded zeros remain zeros.
cesd_measure_base <- function(panel) {
  stopifnot(is.data.frame(panel))
  raw_measures <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov",
    "so2_remov", "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis",
    "water_use", "ww_cap", "desulfur_num", "desulfur_cap", "cod_remov_new")
  missing_measures <- setdiff(raw_measures, names(panel))
  if (length(missing_measures)) stop("Missing CESD base measurements: ",
    paste(missing_measures, collapse = ", "), call. = FALSE)
  stopifnot(all(vapply(raw_measures, function(variable) is.numeric(panel[[variable]]),
    logical(1))))
  panel <- data.table::as.data.table(data.table::copy(panel))
  for (variable in raw_measures) {
    invalid <- !is.finite(panel[[variable]]) | panel[[variable]] < 0
    data.table::set(panel, i = which(invalid), j = variable, value = NA_real_)
  }
  output <- panel[["output_CESD"]]
  for (pollutant in c("cod", "so2")) {
    emitted <- panel[[paste0(pollutant, "_emis")]]
    removed <- panel[[paste0(pollutant, "_remov")]]
    generated <- panel[[paste0(pollutant, "_gen")]]
    data.table::set(panel, j = paste0(pollutant, "_tons"), value = emitted / 1000)
    data.table::set(panel, j = paste0(pollutant, "_gen_tons"), value = generated / 1000)
    data.table::set(panel, j = paste0("ln_", pollutant),
      value = log(data.table::fifelse(emitted > 0, emitted, NA_real_)))
    data.table::set(panel, j = paste0(pollutant, "_intensity"),
      value = data.table::fifelse(output > 0, emitted / output, NA_real_))
    data.table::set(panel, j = paste0("ln_", pollutant, "_intensity"),
      value = log(data.table::fifelse(emitted > 0 & output > 0,
        emitted / output, NA_real_)))
    # Keep the original inclusive 1% accounting tolerance, including its unit floor.
    valid_share <- is.finite(emitted) & is.finite(removed) & is.finite(generated) &
      generated > 0 & abs(generated - emitted - removed) <=
      .01 * pmax(generated, emitted + removed, 1) & removed <= generated
    data.table::set(panel, j = paste0(pollutant, "_removal_share"),
      value = data.table::fifelse(valid_share, removed / generated, NA_real_))
  }
  data.table::set(panel, j = "ww_facility", value = as.numeric(panel[["ww_num"]] > 0))
  data.table::set(panel, j = "exhaust_facility",
    value = as.numeric(panel[["exhaust_num"]] > 0))
  panel
}

#' Apply the original script-26 independent zero-emission recode to a private copy.
#' @param base A data.frame or data.table constructed by cesd_measure_base().
#' @return A data.table with identical rows/order, pollutant-specific recode flags,
#'   and recalculated emission-derived measurements. All other columns are retained.
cesd_measure_zero_missing <- function(base) {
  stopifnot(is.data.frame(base))
  required <- c("cod_emis", "so2_emis", "output_CESD")
  missing_measures <- setdiff(required, names(base))
  if (length(missing_measures)) stop("Missing CESD zero-recode measurements: ",
    paste(missing_measures, collapse = ", "), call. = FALSE)
  stopifnot(all(vapply(required, function(variable) is.numeric(base[[variable]]), logical(1))))
  panel <- data.table::as.data.table(data.table::copy(base))
  output <- panel[["output_CESD"]]
  for (pollutant in c("cod", "so2")) {
    emission <- paste0(pollutant, "_emis")
    zero <- is.finite(panel[[emission]]) & panel[[emission]] == 0
    data.table::set(panel, j = paste0(pollutant, "_zero_recoded"), value = zero)
    data.table::set(panel, i = which(zero), j = emission, value = NA_real_)
    emitted <- panel[[emission]]
    data.table::set(panel, j = paste0(pollutant, "_tons"), value = emitted / 1000)
    data.table::set(panel, j = paste0("ln_", pollutant),
      value = log(data.table::fifelse(emitted > 0, emitted, NA_real_)))
    data.table::set(panel, j = paste0(pollutant, "_intensity"),
      value = data.table::fifelse(output > 0, emitted / output, NA_real_))
    data.table::set(panel, j = paste0("ln_", pollutant, "_intensity"),
      value = log(data.table::fifelse(emitted > 0 & output > 0,
        emitted / output, NA_real_)))
    stopifnot(all(emitted[is.finite(emitted)] > 0))
  }
  # Script 26 deliberately retains generation, removal, facilities and the shares
  # validated before zero recoding; recomputing shares here would change outcomes.
  panel
}
