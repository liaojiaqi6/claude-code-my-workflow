# Bounded ASIF/CARD exit-feasibility probe.
# Author: project research workflow / Codex; 2026-10-26.
# Purpose: inspect schemas and explicitly selected small samples, never match firms.
# Inputs: shared data directory supplied as the first command-line argument.
# Outputs: aggregate-only RDS under output/asif_card_exit_feasibility_20261026/.
# Source files are opened read-only. No names, identifiers, or addresses are exported.
# Run from repository root; this script never changes an existing analysis panel.

set.seed(20261026)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) %in% c(1L, 2L), dir.exists(args[[1L]]))
input_dir <- normalizePath(args[[1L]], winslash = "/", mustWork = TRUE)
out_dir <- "output/asif_card_exit_feasibility_20261026"
out_path <- file.path(out_dir, "metadata.rds")
if (length(args) == 2L) {
  stopifnot(args[[2L]] == "--show")
  saved <- readRDS(out_path)
  for (name in names(saved$schemas)) {
    item <- saved$schemas[[name]]
    cat(name, ": ", item$rows, " rows; ", item$columns, " columns\n", sep = "")
  }
  for (name in c("CARD2001.dta", "CARD2010.dta", "ASIFtfp0109_raw.dta")) {
    cat("\n", name, "\n", sep = "")
    item <- saved$schemas[[name]]$schema
    if (grepl("^ASIF", name)) item <- head(item, 30L)
    for (j in seq_len(nrow(item))) {
      cat(item$variable[[j]], item$label[[j]], item$stata_type[[j]],
          item$stata_format[[j]], "\n", sep = " | ")
    }
  }
  quit(status = 0L)
}
stopifnot(!file.exists(out_path))
card_paths <- file.path(input_dir, paste0("CARD", 2001:2010, ".dta"))
asif_paths <- c(file.path(input_dir, "ASIFtfp0109_raw.dta"),
                "Data/ASIFtfp9809_raw.dta", "Data/ASIF0109.dta")
input_paths <- c(card_paths, asif_paths)
stopifnot(all(file.exists(input_paths)))
before <- file.info(input_paths)[, c("size", "mtime"), drop = FALSE]

#' Decode a nonnegative binary integer only within exact double precision.
#' @param bytes Little- or big-endian raw bytes (up to eight).
#' @param endian Stata's LSF or MSF byte-order token.
#' @return Exactly representable numeric integer.
decode_uint <- function(bytes, endian) {
  stopifnot(endian %in% c("LSF", "MSF"), length(bytes) %in% c(1L, 2L, 4L, 8L))
  if (endian == "MSF") bytes <- rev(bytes)
  value <- sum(as.numeric(bytes) * 256^(seq_along(bytes) - 1L))
  stopifnot(is.finite(value), value <= 2^53 - 1)
  value
}

#' Read variable metadata with bounded binary reads, skipping data and strL heaps.
#' Haven's metadata-only mode still failed to allocate memory on CARD2002 here.
#' @param path Existing XML-format Stata 118 or 119 file path.
#' @return List of schema and file dimensions; never any source observations.
read_schema <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  size <- file.info(path)$size
  read_at <- function(offset, n) {
    stopifnot(offset >= 0, n >= 0, n <= 4 * 1024^2, offset + n <= size)
    seek(con, where = offset, origin = "start")
    bytes <- readBin(con, "raw", n = n)
    stopifnot(length(bytes) == n)
    bytes
  }
  header <- read_at(0, min(4096L, size))
  after_tag <- function(tag) {
    target <- charToRaw(tag)
    hits <- which(header == target[[1L]])
    hits <- hits[hits + length(target) - 1L <= length(header)]
    hits <- hits[vapply(hits, function(i) {
      identical(header[seq.int(i, length.out = length(target))], target)
    }, logical(1L))]
    stopifnot(length(hits) >= 1L)
    hits[[1L]] + length(target)
  }
  field_bytes <- function(tag, n) {
    header[seq.int(after_tag(tag), length.out = n)]
  }
  release <- rawToChar(field_bytes("<release>", 3L))
  stopifnot(release %in% c("118", "119"))
  endian <- rawToChar(field_bytes("<byteorder>", 3L))
  k <- decode_uint(field_bytes("<K>", if (release == "119") 4L else 2L), endian)
  rows <- decode_uint(field_bytes("<N>", 8L), endian)
  stopifnot(k > 0L, k < 10000L)
  map_start <- after_tag("<map>") - 1L
  map_raw <- read_at(map_start, 14L * 8L)
  offsets <- vapply(seq_len(14L), function(i) {
    decode_uint(map_raw[seq.int(8L * (i - 1L) + 1L, length.out = 8L)], endian)
  }, numeric(1L))
  stopifnot(offsets[[1L]] == 0, offsets[[14L]] == size, all(diff(offsets) > 0))
  block <- function(index, tag, bytes_per_field) {
    start <- offsets[[index]]
    stopifnot(identical(read_at(start, nchar(tag)), charToRaw(tag)))
    count <- k * bytes_per_field
    closing <- sub("<", "</", tag, fixed = TRUE)
    stopifnot(start + nchar(tag) + count + nchar(closing) == offsets[[index + 1L]])
    stopifnot(identical(read_at(start + nchar(tag) + count, nchar(closing)),
                        charToRaw(closing)))
    read_at(start + nchar(tag), count)
  }
  decode_strings <- function(bytes, width) {
    vapply(seq_len(k), function(i) {
      piece <- bytes[seq.int(width * (i - 1L) + 1L, length.out = width)]
      zero <- which(piece == as.raw(0L))
      if (length(zero)) piece <- head(piece, zero[[1L]] - 1L)
      result <- rawToChar(piece)
      Encoding(result) <- "UTF-8"
      stopifnot(validUTF8(result))
      result
    }, character(1L))
  }
  types_raw <- block(3L, "<variable_types>", 2L)
  types <- vapply(seq_len(k), function(i) {
    decode_uint(types_raw[seq.int(2L * (i - 1L) + 1L, length.out = 2L)], endian)
  }, numeric(1L))
  valid_types <- types >= 1 & types <= 2045 |
    types %in% c(32768, 65526, 65527, 65528, 65529, 65530)
  stopifnot(all(valid_types))
  widths <- types
  widths[types == 32768 | types == 65526] <- 8L
  widths[types %in% c(65527, 65528)] <- 4L
  widths[types == 65529] <- 2L
  widths[types == 65530] <- 1L
  schema <- data.frame(
    variable = decode_strings(block(4L, "<varnames>", 129L), 129L),
    label = decode_strings(block(8L, "<variable_labels>", 321L), 321L),
    stata_type = types,
    stata_format = decode_strings(block(6L, "<formats>", 57L), 57L),
    width = widths,
    row.names = NULL
  )
  stopifnot(!anyDuplicated(schema$variable), all(nzchar(schema$variable)))
  row_width <- sum(widths)
  expected_data_end <- offsets[[10L]] + nchar("<data>") + rows * row_width
  stopifnot(expected_data_end + nchar("</data>") == offsets[[11L]])
  stopifnot(identical(read_at(expected_data_end, nchar("</data>")),
                      charToRaw("</data>")))
  list(release = release, endian = endian, rows = rows, columns = k,
       row_width = row_width, map = offsets, schema = schema)
}

schemas <- setNames(vector("list", length(input_paths)), basename(input_paths))
for (j in seq_along(input_paths)) {
  message("Schema only: ", basename(input_paths[[j]]))
  schemas[[j]] <- read_schema(input_paths[[j]])
}

after <- file.info(input_paths)[, c("size", "mtime"), drop = FALSE]
stopifnot(identical(before, after))
result <- list(
  generated_at = Sys.time(),
  scope = "Header-only inspection; no source observations read or classified",
  input_paths = input_paths, file_metadata_before = before, file_metadata_after = after,
  source_size_and_mtime_unchanged = TRUE,
  schemas = schemas,
  script_md5 = tools::md5sum("scripts/R/42_probe_asif_card_exit.R"),
  session = sessionInfo()
)
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
saveRDS(result, out_path)
stopifnot(identical(readRDS(out_path), result))
for (name in c("CARD2001.dta", "CARD2010.dta", "ASIFtfp0109_raw.dta")) {
  cat("\n", name, "\n", sep = "")
  print(schemas[[name]]$schema, row.names = FALSE)
}
message("Saved: ", out_path)
