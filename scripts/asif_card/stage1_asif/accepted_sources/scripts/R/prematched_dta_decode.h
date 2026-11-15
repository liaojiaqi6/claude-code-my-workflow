// Fixed-cell decoder and guards copied from the existing validated CARD reader.
// Kept separate so the new Unicode-path reader does not change the prior release.
#ifndef PREMATCHED_DTA_DECODE_H
#define PREMATCHED_DTA_DECODE_H
#include <Rcpp.h>
#include <fstream>
#include <vector>
#include <cstring>
#include <cmath>
#include <algorithm>

static bool valid_utf8(const std::string &s) {
  for (size_t i = 0; i < s.size();) {
    unsigned char ch = s[i];
    size_t len;
    unsigned int cp;
    if (ch < 128) { len = 1; cp = ch; }
    else if (ch >= 0xc2 && ch <= 0xdf) { len = 2; cp = ch & 31; }
    else if (ch >= 0xe0 && ch <= 0xef) { len = 3; cp = ch & 15; }
    else if (ch >= 0xf0 && ch <= 0xf4) { len = 4; cp = ch & 7; }
    else return false;
    if (i + len > s.size()) return false;
    for (size_t k = 1; k < len; ++k) {
      unsigned char next = s[i + k];
      if ((next & 192) != 128) return false;
      cp = (cp << 6) | (next & 63);
    }
    if ((len == 2 && cp < 0x80) || (len == 3 && cp < 0x800) ||
        (len == 4 && cp < 0x10000) || (cp >= 0xd800 && cp <= 0xdfff) || cp > 0x10ffff)
      return false;
    i += len;
  }
  return true;
}

static std::string field_string(const char *p, int width) {
  const void *z = std::memchr(p, 0, width);
  return std::string(p, z ? static_cast<const char*>(z) - p : width);
}

static double field_number(const char *p, int type, bool little) {
  int n = type == 65530 ? 1 : (type == 65529 ? 2 : (type == 65526 ? 8 : 4));
  unsigned char bytes[8] = {0};
  const unsigned short test = 1;
  bool host_little = *reinterpret_cast<const unsigned char*>(&test) == 1;
  for (int i = 0; i < n; ++i) bytes[i] = p[little == host_little ? i : n - i - 1];
  if (type == 65530) { int8_t v; std::memcpy(&v, bytes, 1); return v > 100 ? NA_REAL : v; }
  if (type == 65529) { int16_t v; std::memcpy(&v, bytes, 2); return v > 32740 ? NA_REAL : v; }
  if (type == 65528) {
    int32_t v; std::memcpy(&v, bytes, 4); return v > 2147483620 ? NA_REAL : v;
  }
  if (type == 65527) {
    float v; std::memcpy(&v, bytes, 4); return v >= 1.7014118346046923e38 ? NA_REAL : v;
  }
  if (type == 65526) {
    double v; std::memcpy(&v, bytes, 8); return v >= 8.98846567431158e307 ? NA_REAL : v;
  }
  Rcpp::stop("Unsupported numeric field");
  return NA_REAL;
}

static void validate_schema(int row_width, const Rcpp::IntegerVector &offsets,
                           const Rcpp::IntegerVector &widths, const Rcpp::IntegerVector &types) {
  if (row_width < 1 || row_width > 67108864 || offsets.size() != widths.size() ||
      offsets.size() != types.size()) Rcpp::stop("Invalid fixed-width schema");
  for (int j = 0; j < offsets.size(); ++j) {
    int expected = types[j] >= 1 && types[j] <= 2045 ? types[j] :
      (types[j] == 65530 ? 1 : (types[j] == 65529 ? 2 :
       (types[j] == 65528 || types[j] == 65527 ? 4 : (types[j] == 65526 ? 8 : -1))));
    if (offsets[j] < 0 || expected < 1 || widths[j] != expected ||
        static_cast<double>(offsets[j]) + widths[j] > row_width)
      Rcpp::stop("Invalid field type, width or bounds");
  }
}

static void validate_range(std::ifstream &input, double data_start, double rows, int width) {
  if (!std::isfinite(data_start) || data_start < 0 || std::floor(data_start) != data_start ||
      !std::isfinite(rows) || rows < 0 || std::floor(rows) != rows)
    Rcpp::stop("Nonintegral or negative source position/count");
  input.seekg(0, std::ios::end);
  double file_size = static_cast<double>(input.tellg());
  if (data_start + rows * width > file_size) Rcpp::stop("Requested data exceeds source file");
}
#endif
