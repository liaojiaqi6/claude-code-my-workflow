# Helpers for exact code/name matching to unique registry firms (2026-10-29).
# Functions only; no matching filters inherited from earlier linkage workflows.

#' Apply exactly the user's fixed name-token removals, longest phrases first.
#' @param x Raw enterprise names.
#' @return Cleaned strings, retaining all unrequested characters literally.
clean_registry_name <- function(x) {
  tokens <- c("股份有限", "集团有限", "有限责任", "有限", "责任", "股份",
    "公司", "厂", " ", "(集团)", "（集团）", "（", "）", "(", ")", "省", "市",
    "区", "县", "回族自治区", "壮族自治区", "维吾尔自治区", "自治区")
  for (token in tokens[order(-nchar(tokens), seq_along(tokens))]) {
    x <- gsub(token, "", x, fixed = TRUE)
  }
  x
}

#' Remove display hyphens only, keeping case, leading zeros and other characters.
#' @param x Raw organization codes.
#' @return Normalized codes.
clean_registry_org <- function(x) gsub("[-‐‑‒–—−－]", "", x, perl = TRUE)

#' Distinguish absent keys from observed values without placeholder filters.
#' @param x Atomic field.
#' @return Nonmissing, nonblank indicator.
registry_observed <- function(x) {
  if (is.character(x)) !is.na(x) & !grepl("^[\\s\\p{Z}]*$", x, perl = TRUE)
  else !is.na(x)
}

#' Preserve every exact entity candidate, with organization-code priority.
#' @param a One row per original TFP observation, including tfp_row and keys.
#' @param org_alias Unique registry_index/org_key pairs.
#' @param name_alias Unique registry_index/name_key pairs.
#' @return All (tfp_row, registry_index) candidates, plus unmatched TFP rows.
merge_unique_registry <- function(a, org_alias, name_alias) {
  p1 <- merge(a[registry_observed(org_key), .(tfp_row, org_key)], org_alias,
    by = "org_key", allow.cartesian = TRUE, sort = FALSE)
  p1 <- unique(p1[, .(tfp_row, registry_index, match_stage = 1L)])
  remaining <- a[!tfp_row %in% p1$tfp_row]
  p2 <- merge(remaining[registry_observed(name_key), .(tfp_row, name_key)], name_alias,
    by = "name_key", allow.cartesian = TRUE, sort = FALSE)
  p2 <- unique(p2[, .(tfp_row, registry_index, match_stage = 2L)])
  matched <- rbindlist(list(p1, p2))
  unmatched <- a[!tfp_row %in% matched$tfp_row,
    .(tfp_row, registry_index = NA_integer_, match_stage = 0L)]
  pairs <- rbindlist(list(matched, unmatched))
  counts <- matched[, .(match_n = .N), by = tfp_row]
  pairs[, match_n := 0L]
  pairs[counts, match_n := i.match_n, on = "tfp_row"]
  setorder(pairs, tfp_row, registry_index)
  pairs
}

#' Export Stata strL strings and verify every cell at zero numeric tolerance.
#' @param data Table; its original strings and missingness remain in RDS.
#' @param path New Stata destination.
#' @return Read-back verification metadata, invisibly.
write_registry_dta <- function(data, path) {
  export <- copy(data)
  conversions <- list()
  chars <- names(export)[vapply(export, is.character, logical(1L))]
  for (nm in chars) {
    blank <- is.na(export[[nm]]) | grepl("^ +$", export[[nm]])
    conversions[[nm]] <- sum(blank)
    set(export, which(blank), nm, "")
  }
  haven::write_dta(export, path, version = 14, strl_threshold = 0)
  # ReadStat's full-file strL dictionary exceeded memory on the 920k-firm file.
  # Check saved values one string column at a time with the audited decoder.
  verify_registry_export(export, path)
  result <- list(rows = nrow(data), columns = names(data), passed = TRUE,
    string_missing_conversions = conversions)
  saveRDS(result, paste0(path, ".verification.rds"))
  invisible(result)
}

#' Verify every saved value with bounded-memory strL and fixed-field decoders.
#' @param expected Expected Stata-converted data.
#' @param path Saved Stata 118 file.
#' @return TRUE after all cells pass.
verify_registry_export <- function(expected, path) {
  cache <- file.path(dirname(path), "cpp_cache")
  if (!exists("read_selected_strl118", mode = "function")) {
    Rcpp::sourceCpp("scripts/R/registry_strl_reader.cpp", cacheDir = cache,
      showOutput = FALSE)
  }
  if (!exists("read_prematched_fields", mode = "function")) {
    Rcpp::sourceCpp("scripts/R/prematched_dta_reader.cpp", cacheDir = cache,
      showOutput = FALSE)
  }
  info <- load_schema_reader()$read_schema(path)
  stopifnot(info$rows == nrow(expected),
    identical(info$schema$variable, names(expected)), info$endian == "LSF")
  schema <- as.data.table(info$schema)
  schema[, offset := c(0L, head(cumsum(width), -1L))]
  fixed_names <- names(expected)[!vapply(expected, is.character, logical(1L))]
  if (length(fixed_names)) {
    spec <- select_fixed_schema(info, setNames(fixed_names, fixed_names))
    fixed <- read_prematched_fields(path, info$map[[10L]] + 6, info$rows,
      info$row_width, as.integer(spec$offset), as.integer(spec$width),
      as.integer(spec$stata_type), little = TRUE)
    for (j in seq_along(fixed_names)) {
      value <- expected[[fixed_names[[j]]]]
      if (inherits(value, "Date")) value <- as.numeric(value - as.Date("1960-01-01"))
      stopifnot(isTRUE(all.equal(as.numeric(value), fixed[[j]],
        tolerance = 0, check.attributes = FALSE)))
    }
    rm(fixed)
  }
  for (nm in names(expected)[vapply(expected, is.character, logical(1L))]) {
    field <- schema[variable == nm]
    stopifnot(field$stata_type == 32768L)
    actual <- read_selected_strl118(path, info$map[[10L]] + 6, info$rows,
      info$row_width, field$offset, info$map[[11L]], info$map[[12L]])$value
    stopifnot(identical(expected[[nm]], actual))
    rm(actual)
  }
  invisible(TRUE)
}

#' Independently check selected source cells with base-R binary decoding.
#' @param path Original Stata file.
#' @param info Parsed file schema.
#' @param spec Selected field specifications.
#' @param values Native decoder results, in spec order.
#' @return Number of cells verified.
check_registry_source_cells <- function(path, info, spec, values) {
  con <- file(path, "rb")
  on.exit(close(con))
  rows <- unique(round(seq(1, info$rows, length.out = 41L)))
  endian <- if (info$endian == "LSF") "little" else "big"
  for (j in seq_len(nrow(spec))) for (i in rows) {
    seek(con, info$map[[10L]] + 6 + (i - 1) * info$row_width + spec$offset[[j]])
    bytes <- readBin(con, "raw", n = spec$width[[j]])
    type <- spec$stata_type[[j]]
    if (type <= 2045L) {
      zero <- which(bytes == as.raw(0))
      if (length(zero)) bytes <- head(bytes, zero[[1L]] - 1L)
      value <- rawToChar(bytes)
      Encoding(value) <- "UTF-8"
    } else if (type %in% 65528:65530) {
      value <- as.numeric(readBin(bytes, "integer", 1L,
        size = spec$width[[j]], endian = endian))
      limit <- c(`65528` = 2147483620, `65529` = 32740, `65530` = 100)[as.character(type)]
      if (is.na(value) || value > limit) value <- NA_real_
    } else {
      value <- readBin(bytes, "double", 1L, size = spec$width[[j]], endian = endian)
      limit <- if (type == 65527) 1.7014118346046923e38 else 8.98846567431158e307
      if (!is.finite(value) || value >= limit) value <- NA_real_
    }
    expected <- values[[j]][[i]]
    if (inherits(expected, "Date")) {
      expected <- as.numeric(expected) - as.numeric(as.Date("1960-01-01"))
    } else if (is.numeric(expected)) expected <- as.numeric(expected)
    stopifnot(identical(value, expected))
  }
  length(rows) * nrow(spec)
}
