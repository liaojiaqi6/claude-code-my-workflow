# Shared helpers for the versioned November 10 I1 rerun.
# Functions only: this file performs no I/O when sourced.

#' Parse numeric values stored as lossless character fields.
#' @param x Character or numeric vector.
#' @return Numeric vector; blank and malformed values are missing.
parse_numeric_text <- function(x) {
  value <- trimws(as.character(x))
  value[value == ""] <- NA_character_
  suppressWarnings(as.numeric(value))
}

#' Normalize a six-digit administrative code without inventing leading digits.
#' @param x Character or numeric vector.
#' @return Character vector; malformed values are retained for audit.
normalize_region_code <- function(x) {
  value <- trimws(as.character(x))
  value[value == ""] <- NA_character_
  numeric_code <- grepl("^[0-9]{1,6}$", value)
  value[numeric_code] <- sprintf("%06d", as.integer(value[numeric_code]))
  value
}

#' Normalize a registry status for exact-category comparison.
#' @param x Raw status vector.
#' @return NFKC-normalized, trimmed character vector.
normalize_registry_status <- function(x) {
  value <- stringi::stri_trans_nfkc(as.character(x))
  value <- stringi::stri_trim_both(value)
  value[value == ""] <- NA_character_
  value
}

#' Count rows, firms, cities and industries at one sample stage.
#' @param data A data.table.
#' @param stage Human-readable stage label.
#' @return One-row data.table.
count_i1_stage <- function(data, stage) {
  data.table::data.table(
    stage = stage,
    rows = nrow(data),
    firms = if ("firm_id" %in% names(data)) {
      data.table::uniqueN(data$firm_id)
    } else {
      NA_integer_
    },
    cities = if ("city" %in% names(data)) {
      data.table::uniqueN(data$city[!is.na(data$city)])
    } else {
      NA_integer_
    },
    industries = if ("cic2" %in% names(data)) {
      data.table::uniqueN(data$cic2[!is.na(data$cic2)])
    } else {
      NA_integer_
    }
  )
}

#' Winsorize finite values while preserving missingness.
#' @param x Numeric vector.
#' @param probabilities Two tail probabilities.
#' @return Winsorized numeric vector.
winsorize_finite <- function(x, probabilities = c(0.005, 0.995)) {
  finite <- is.finite(x)
  if (sum(finite) < 2L) return(x)
  bounds <- stats::quantile(x[finite], probabilities, na.rm = TRUE, names = FALSE)
  result <- x
  result[finite] <- pmax(bounds[1L], pmin(bounds[2L], x[finite]))
  result
}

#' Summarize one outcome without revealing firm-level observations.
#' @param data A data.table.
#' @param variable Column name.
#' @param sample Sample label.
#' @return One-row data.table.
summarize_i1_outcome <- function(data, variable, sample) {
  value <- data[[variable]]
  finite <- is.finite(value)
  data.table::data.table(
    sample = sample,
    variable = variable,
    rows = length(value),
    finite = sum(finite),
    missing_or_nonfinite = sum(!finite),
    zero = sum(value == 0, na.rm = TRUE),
    negative = sum(value < 0, na.rm = TRUE),
    p01 = if (any(finite)) stats::quantile(value[finite], 0.01, names = FALSE) else NA_real_,
    median = if (any(finite)) stats::median(value[finite]) else NA_real_,
    p99 = if (any(finite)) stats::quantile(value[finite], 0.99, names = FALSE) else NA_real_
  )
}

#' Summarize city-level support for one policy target.
#' @param value Numeric target vector with one value per city.
#' @param target Target name.
#' @return One-row data.table with quantiles and sign counts.
summarize_policy_target <- function(value, target) {
  stopifnot(all(is.finite(value)))
  quantiles <- stats::quantile(
    value,
    probs = c(0.1, 0.25, 0.5, 0.75, 0.9),
    names = FALSE
  )
  data.table::data.table(
    target = target,
    cities = length(value),
    minimum = min(value),
    p10 = quantiles[1L],
    p25 = quantiles[2L],
    median = quantiles[3L],
    p75 = quantiles[4L],
    p90 = quantiles[5L],
    maximum = max(value),
    mean = mean(value),
    standard_deviation = stats::sd(value),
    negative_cities = sum(value < 0),
    zero_cities = sum(value == 0),
    positive_cities = sum(value > 0)
  )
}

#' Hash a file through an explicit binary connection.
#' @param path Existing file.
#' @param algorithm Digest algorithm.
#' @return Hex digest.
#' @details Avoids a Windows sandbox false negative from file.access().
hash_file_binary <- function(path, algorithm = "sha256") {
  size <- file.info(path)$size
  stopifnot(length(size) == 1L, is.finite(size), size >= 0)
  connection <- file(path, open = "rb")
  on.exit(close(connection), add = TRUE)
  payload <- readBin(connection, what = "raw", n = size)
  stopifnot(length(payload) == size)
  digest::digest(payload, algo = algorithm, serialize = FALSE)
}

#' Load the sealed industry reference despite a Windows file.access false negative.
#' @param reference_dir Reference directory.
#' @return Reference list compatible with harmonize_industry_rows().
load_industry_reference_gate2 <- function(
    reference_dir = "Data/reference/industry_2002") {
  paths <- c(
    pairs = file.path(reference_dir, "validated/gb1994_to_2002_pairs.csv"),
    official = file.path(reference_dir, "gb2002_official_codes.csv")
  )
  expected <- c(
    pairs = "bebc657ee069445fdf7c22bd4509cc87e1a8cea64028addea2c440ebd4a32f97",
    official = "3c874d1bd20865e44e5b254d4b3bb91dc72652ccee31aacee3ac254891e533f5"
  )
  actual <- vapply(paths, hash_file_binary, character(1))
  stopifnot(identical(actual, expected))
  pairs <- data.table::fread(paths[["pairs"]])
  official <- data.table::fread(paths[["official"]])
  official[, code := as.integer(code)]
  stopifnot(
    !anyDuplicated(pairs[, .(old_code, new_code)]),
    !anyDuplicated(official[, .(level, code)]),
    all(pairs$new_code %in% official[level == 4L, code]),
    data.table::uniqueN(pairs[old_code >= 1300 & old_code < 4400, old_code]) == 544L,
    data.table::uniqueN(pairs[new_code >= 1300 & new_code < 4400, new_code]) == 482L
  )
  list(
    pairs = pairs,
    official = official,
    semantic_codes = c(3420L, 3563L, 6290L)
  )
}
