// Read selected rows/all fields from Stata 118/LSF in one sequential pass.
// Uses the established fixed-cell decoder; resolves requested strL objects once.
// [[Rcpp::plugins(cpp17)]]
#include <filesystem>
#include <unordered_map>
#include "prematched_dta_decode.h"

static uint64_t subset_uint(const char *p, int n) {
  uint64_t value = 0;
  for (int k = 0; k < n; ++k)
    value |= static_cast<uint64_t>(static_cast<unsigned char>(p[k])) << (8 * k);
  return value;
}

// [[Rcpp::export]]
Rcpp::List read_registry_subset118(std::string path, double data_start,
    double total_rows, int row_width, Rcpp::IntegerVector offsets,
    Rcpp::IntegerVector widths, Rcpp::IntegerVector types,
    Rcpp::IntegerVector selected_rows, double strls_start, double strls_end) {
  if (row_width < 1 || row_width > 67108864 || offsets.size() != widths.size() ||
      offsets.size() != types.size()) Rcpp::stop("Invalid schema");
  for (int j = 0; j < types.size(); ++j) {
    if (types[j] == 32768) {
      if (widths[j] != 8 || offsets[j] < 0 || offsets[j] > row_width - 8)
        Rcpp::stop("Invalid strL field bounds");
    } else validate_schema(row_width, Rcpp::IntegerVector::create(offsets[j]),
      Rcpp::IntegerVector::create(widths[j]), Rcpp::IntegerVector::create(types[j]));
  }
  for (R_xlen_t i = 0; i < selected_rows.size(); ++i) {
    if (selected_rows[i] == NA_INTEGER || selected_rows[i] < 1 ||
        selected_rows[i] > total_rows || (i && selected_rows[i] <= selected_rows[i-1]))
      Rcpp::stop("Selected rows must be strictly increasing valid row numbers");
  }
  std::ifstream input(std::filesystem::u8path(path), std::ios::binary);
  if (!input) Rcpp::stop("Cannot open source read-only");
  validate_range(input, data_start, total_rows, row_width);
  double file_size = static_cast<double>(input.tellg());
  if (!std::isfinite(strls_start) || !std::isfinite(strls_end) ||
      std::floor(strls_start) != strls_start || std::floor(strls_end) != strls_end ||
      strls_start < data_start + total_rows * row_width || strls_end > file_size ||
      strls_end < strls_start + 15) Rcpp::stop("Invalid strL section bounds");
  R_xlen_t n = selected_rows.size();
  Rcpp::List values(types.size()), positions(types.size());
  std::vector<std::vector<uint64_t>> refs(types.size());
  std::unordered_map<uint64_t, size_t> needed;
  for (int j = 0; j < types.size(); ++j) {
    if (types[j] <= 2045 || types[j] == 32768) values[j] = Rcpp::CharacterVector(n, "");
    else values[j] = Rcpp::NumericVector(n, NA_REAL);
    if (types[j] == 32768) {
      refs[j].resize(n);
      positions[j] = Rcpp::NumericVector(n, NA_REAL);
    }
  }
  int chunk_rows = std::max(1, 67108864 / row_width);
  std::vector<char> buffer(static_cast<size_t>(chunk_rows) * row_width);
  input.seekg(static_cast<std::streamoff>(data_start));
  R_xlen_t next = 0;
  for (R_xlen_t start = 0; start < total_rows && next < n; start += chunk_rows) {
    Rcpp::checkUserInterrupt();
    int count = static_cast<int>(std::min(static_cast<double>(chunk_rows), total_rows-start));
    std::streamsize bytes = static_cast<std::streamsize>(count) * row_width;
    input.read(buffer.data(), bytes);
    if (input.gcount() != bytes) Rcpp::stop("Truncated source data block");
    while (next < n && selected_rows[next] - 1 < start + count) {
      size_t local = static_cast<size_t>(selected_rows[next] - 1 - start);
      for (int j = 0; j < types.size(); ++j) {
        const char *p = buffer.data() + local * row_width + offsets[j];
        if (types[j] == 32768) {
          uint64_t ref = subset_uint(p, 8);
          refs[j][next] = ref;
          if (ref && needed.find(ref) == needed.end()) needed.emplace(ref, needed.size());
        } else if (types[j] <= 2045) {
          std::string value = field_string(p, widths[j]);
          if (!valid_utf8(value)) Rcpp::stop("Invalid UTF-8 in fixed field");
          Rcpp::CharacterVector column = values[j];
          column[next] = Rf_mkCharCE(value.c_str(), CE_UTF8);
        } else {
          double value = field_number(p, types[j], true);
          Rcpp::NumericVector column = values[j];
          column[next] = std::isfinite(value) ? value : NA_REAL;
        }
      }
      ++next;
    }
  }
  if (next != n) Rcpp::stop("Not every requested row was read");
  Rcpp::CharacterVector strings(needed.size());
  Rcpp::NumericVector gso_positions(needed.size(), NA_REAL);
  input.seekg(static_cast<std::streamoff>(strls_start));
  char tag[8]; input.read(tag, 7);
  if (input.gcount() != 7 || std::string(tag, 7) != "<strls>")
    Rcpp::stop("Missing strL opening tag");
  size_t found = 0, scanned = 0;
  while (static_cast<double>(input.tellg()) < strls_end - 8) {
    if (++scanned % 10000 == 0) Rcpp::checkUserInterrupt();
    double pos = static_cast<double>(input.tellg());
    char header[20]; input.read(header, 20);
    if (input.gcount() != 20 || std::string(header, 3) != "GSO")
      Rcpp::stop("Malformed GSO header");
    uint64_t v = subset_uint(header+3, 4), o = subset_uint(header+7, 8);
    if (v > 65535 || o >= (static_cast<uint64_t>(1) << 48))
      Rcpp::stop("GSO reference outside Stata 118 range");
    uint64_t length = subset_uint(header+16, 4), key = v | (o << 16);
    if (pos + 20 + static_cast<double>(length) > strls_end - 8)
      Rcpp::stop("GSO payload exceeds section");
    auto wanted = needed.find(key);
    if (wanted == needed.end()) input.ignore(static_cast<std::streamsize>(length));
    else {
      size_t k = wanted->second;
      if (!Rcpp::NumericVector::is_na(gso_positions[k])) Rcpp::stop("Duplicate GSO key");
      if (static_cast<unsigned char>(header[15]) != 130 || length < 1 || length > 67108864)
        Rcpp::stop("Invalid requested GSO text");
      std::string value(length, '\0');
      input.read(value.data(), static_cast<std::streamsize>(length));
      if (input.gcount() != static_cast<std::streamsize>(length) || value.back() != '\0')
        Rcpp::stop("Truncated GSO text");
      value.pop_back();
      if (value.find('\0') != std::string::npos || !valid_utf8(value))
        Rcpp::stop("Invalid GSO UTF-8 or embedded NUL");
      strings[k] = Rf_mkCharCE(value.c_str(), CE_UTF8);
      gso_positions[k] = pos;
      ++found;
    }
    if (!input) Rcpp::stop("GSO read failure");
  }
  input.read(tag, 8);
  if (input.gcount() != 8 || std::string(tag, 8) != "</strls>" ||
      static_cast<double>(input.tellg()) != strls_end || found != needed.size())
    Rcpp::stop("Unresolved reference or malformed strL closing section");
  for (int j = 0; j < types.size(); ++j) if (types[j] == 32768) {
    Rcpp::CharacterVector column = values[j];
    Rcpp::NumericVector pos = positions[j];
    for (R_xlen_t i = 0; i < n; ++i) if (refs[j][i]) {
      size_t k = needed.at(refs[j][i]);
      column[i] = strings[k]; pos[i] = gso_positions[k];
    }
  }
  return Rcpp::List::create(Rcpp::Named("values") = values,
    Rcpp::Named("gso_positions") = positions,
    Rcpp::Named("unique_requested_strings") = static_cast<double>(found),
    Rcpp::Named("scanned_gso_objects") = static_cast<double>(scanned));
}
