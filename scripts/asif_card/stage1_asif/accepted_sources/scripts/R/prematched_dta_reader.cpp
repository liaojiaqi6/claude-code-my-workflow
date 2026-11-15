// Sequential fixed-field reader for the user-supplied, Unicode-path Stata file.
// Reuses audited decoders; never reads strL payloads or modifies the source.
// [[Rcpp::plugins(cpp17)]]
#include <filesystem>
#include "prematched_dta_decode.h"

// [[Rcpp::export]]
Rcpp::List read_prematched_fields(std::string path, double data_start,
                                double total_rows, int row_width,
                                Rcpp::IntegerVector offsets,
                                Rcpp::IntegerVector widths,
                                Rcpp::IntegerVector types,
                                double first_row = 1, double take_rows = -1,
                                bool little = true) {
  validate_schema(row_width, offsets, widths, types);
  std::ifstream input(std::filesystem::u8path(path), std::ios::binary);
  if (!input) Rcpp::stop("Cannot open supplied Stata file read-only");
  validate_range(input, data_start, total_rows, row_width);
  if (!std::isfinite(first_row) || std::floor(first_row) != first_row || first_row < 1 ||
      first_row > total_rows + 1) Rcpp::stop("Invalid starting observation");
  if (take_rows == -1) take_rows = total_rows - first_row + 1;
  if (!std::isfinite(take_rows) || take_rows < 0 || std::floor(take_rows) != take_rows ||
      first_row - 1 + take_rows > total_rows) Rcpp::stop("Invalid requested row count");
  R_xlen_t n = static_cast<R_xlen_t>(take_rows);
  Rcpp::List result(offsets.size());
  for (int j = 0; j < offsets.size(); ++j) {
    if (types[j] <= 2045) result[j] = Rcpp::CharacterVector(n);
    else result[j] = Rcpp::NumericVector(n);
  }
  int chunk_rows = std::max(1, 67108864 / row_width);
  std::vector<char> buffer(static_cast<size_t>(chunk_rows) * row_width);
  input.seekg(static_cast<std::streamoff>(data_start + (first_row - 1) * row_width));
  for (R_xlen_t start = 0; start < n; start += chunk_rows) {
    Rcpp::checkUserInterrupt();
    int count = static_cast<int>(std::min(static_cast<R_xlen_t>(chunk_rows), n - start));
    std::streamsize bytes = static_cast<std::streamsize>(count) * row_width;
    input.read(buffer.data(), bytes);
    if (input.gcount() != bytes) Rcpp::stop("Truncated supplied Stata data block");
    for (int j = 0; j < offsets.size(); ++j) {
      if (types[j] <= 2045) {
        Rcpp::CharacterVector column = result[j];
        for (int i = 0; i < count; ++i) {
          const char *p = buffer.data() + static_cast<size_t>(i) * row_width + offsets[j];
          std::string value = field_string(p, widths[j]);
          if (!valid_utf8(value)) Rcpp::stop("Invalid UTF-8 in selected supplied field");
          column[start + i] = Rf_mkCharCE(value.c_str(), CE_UTF8);
        }
      } else {
        Rcpp::NumericVector column = result[j];
        for (int i = 0; i < count; ++i) {
          const char *p = buffer.data() + static_cast<size_t>(i) * row_width + offsets[j];
          double value = field_number(p, types[j], little);
          column[start + i] = std::isfinite(value) ? value : NA_REAL;
        }
      }
    }
  }
  return result;
}
