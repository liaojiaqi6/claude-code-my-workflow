// Read a selected strL column in Stata 118/LSF without materializing other long strings.
// Format cross-check: pandas v2.3.3 io/stata.py, _read_strls (primary implementation).
// [[Rcpp::plugins(cpp17)]]
#include <filesystem>
#include <unordered_map>
#include "prematched_dta_decode.h"

static uint64_t little_uint(const char *p, int n) {
  uint64_t value = 0;
  for (int k = 0; k < n; ++k)
    value |= static_cast<uint64_t>(static_cast<unsigned char>(p[k])) << (8 * k);
  return value;
}

// [[Rcpp::export]]
Rcpp::List read_selected_strl118(std::string path, double data_start, double total_rows,
    int row_width, int offset, double strls_start, double strls_end, double take_rows = -1) {
  if (row_width < 8 || row_width > 67108864 || offset < 0 || offset > row_width - 8)
    Rcpp::stop("Invalid strL pointer location");
  if (take_rows == -1) take_rows = total_rows;
  if (!std::isfinite(take_rows) || take_rows < 0 || std::floor(take_rows) != take_rows ||
      take_rows > total_rows) Rcpp::stop("Invalid strL row count");
  std::ifstream input(std::filesystem::u8path(path), std::ios::binary);
  if (!input) Rcpp::stop("Cannot open strL source read-only");
  validate_range(input, data_start, total_rows, row_width);
  double file_size = static_cast<double>(input.tellg());
  if (!std::isfinite(strls_start) || !std::isfinite(strls_end) ||
      std::floor(strls_start) != strls_start || std::floor(strls_end) != strls_end ||
      strls_start < data_start + total_rows * row_width || strls_end > file_size ||
      strls_end < strls_start + 15) Rcpp::stop("Invalid strL section bounds");
  R_xlen_t n = static_cast<R_xlen_t>(take_rows);
  std::vector<uint64_t> refs(n);
  std::unordered_map<uint64_t, size_t> needed;
  int chunk_rows = std::max(1, 67108864 / row_width);
  std::vector<char> buffer(static_cast<size_t>(chunk_rows) * row_width);
  input.seekg(static_cast<std::streamoff>(data_start));
  for (R_xlen_t start = 0; start < n; start += chunk_rows) {
    Rcpp::checkUserInterrupt();
    int count = static_cast<int>(std::min(static_cast<R_xlen_t>(chunk_rows), n - start));
    std::streamsize bytes = static_cast<std::streamsize>(count) * row_width;
    input.read(buffer.data(), bytes);
    if (input.gcount() != bytes) Rcpp::stop("Truncated strL pointer rows");
    for (int i = 0; i < count; ++i) {
      uint64_t ref = little_uint(buffer.data() + static_cast<size_t>(i) * row_width + offset, 8);
      refs[start + i] = ref;
      if (ref && needed.find(ref) == needed.end()) needed.emplace(ref, needed.size());
    }
  }
  Rcpp::CharacterVector strings(needed.size());
  Rcpp::NumericVector positions(needed.size(), NA_REAL);
  input.seekg(static_cast<std::streamoff>(strls_start));
  char tag[8];
  input.read(tag, 7);
  if (input.gcount() != 7 || std::string(tag, 7) != "<strls>")
    Rcpp::stop("Missing strL opening tag");
  size_t found = 0, scanned = 0;
  while (static_cast<double>(input.tellg()) < strls_end - 8) {
    if (++scanned % 10000 == 0) Rcpp::checkUserInterrupt();
    double pos = static_cast<double>(input.tellg());
    char header[20];
    input.read(header, 20);
    if (input.gcount() != 20 || std::string(header, 3) != "GSO")
      Rcpp::stop("Malformed strL GSO header");
    uint64_t v = little_uint(header + 3, 4), o = little_uint(header + 7, 8);
    if (v > 65535 || o >= (static_cast<uint64_t>(1) << 48))
      Rcpp::stop("strL reference exceeds Stata 118 pointer range");
    uint64_t key = v | (o << 16);
    uint64_t length = little_uint(header + 16, 4);
    if (pos + 20 + static_cast<double>(length) > strls_end - 8)
      Rcpp::stop("strL payload outside section bounds");
    auto wanted = needed.find(key);
    // Consume sequentially: per-object seeks on an external drive are prohibitively slow.
    if (wanted == needed.end()) input.ignore(static_cast<std::streamsize>(length));
    else {
      size_t index = wanted->second;
      if (!Rcpp::NumericVector::is_na(positions[index])) Rcpp::stop("Duplicate requested GSO key");
      if (static_cast<unsigned char>(header[15]) != 130 || length < 1 || length > 67108864)
        Rcpp::stop("Requested strL is binary, empty-payload, or unexpectedly large");
      std::string value(static_cast<size_t>(length), '\0');
      input.read(value.data(), static_cast<std::streamsize>(length));
      if (input.gcount() != static_cast<std::streamsize>(length) || value.back() != '\0')
        Rcpp::stop("Truncated or unterminated strL text");
      value.pop_back();
      if (value.find('\0') != std::string::npos || !valid_utf8(value))
        Rcpp::stop("Invalid UTF-8 or embedded NUL in requested strL");
      strings[index] = Rf_mkCharCE(value.c_str(), CE_UTF8);
      positions[index] = pos;
      ++found;
    }
    if (!input) Rcpp::stop("strL source read failure");
  }
  input.read(tag, 8);
  if (input.gcount() != 8 || std::string(tag, 8) != "</strls>" ||
      static_cast<double>(input.tellg()) != strls_end || found != needed.size())
    Rcpp::stop("Unresolved strL reference or malformed closing section");
  Rcpp::CharacterVector result(n, "");
  Rcpp::NumericVector gso_position(n, NA_REAL);
  for (R_xlen_t i = 0; i < n; ++i) if (refs[i]) {
    size_t index = needed.at(refs[i]);
    result[i] = strings[index];
    gso_position[i] = positions[index];
  }
  return Rcpp::List::create(Rcpp::Named("value") = result,
    Rcpp::Named("gso_position") = gso_position,
    Rcpp::Named("unique_refs") = static_cast<double>(found),
    Rcpp::Named("scanned_objects") = static_cast<double>(scanned));
}
