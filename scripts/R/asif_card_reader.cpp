// Bounded fixed-width Stata reader and conservative linkage-key normalization.
// Source files are opened read-only; strL payloads are never decoded here.
// Author: project research workflow / Codex; 2026-10-27.
// [[Rcpp::plugins(cpp11)]]
#include <Rcpp.h>
#include <fstream>
#include <unordered_set>
#include <map>
#include <vector>
#include <cstring>
#include <algorithm>
#include <cmath>
using namespace Rcpp;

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

static std::string normalized(const std::string &s, bool code) {
  if (!valid_utf8(s)) return "";
  std::string result;
  for (size_t i = 0; i < s.size();) {
    unsigned char ch = s[i];
    size_t len = ch < 128 ? 1 : ((ch & 224) == 192 ? 2 : ((ch & 240) == 224 ? 3 : 4));
    if (i + len > s.size()) stop("Truncated UTF-8 linkage key");
    unsigned int cp = ch & (len == 1 ? 127 : (len == 2 ? 31 : (len == 3 ? 15 : 7)));
    for (size_t k = 1; k < len; ++k) {
      unsigned char next = s[i + k];
      if ((next & 192) != 128) stop("Invalid UTF-8 linkage key");
      cp = (cp << 6) | (next & 63);
    }
    if (cp == 0x3000 || cp == 0xa0 || cp <= 32 || cp == 0xfeff) { i += len; continue; }
    if (cp >= 0xff01 && cp <= 0xff5e) cp -= 0xfee0;
    if (code && (cp == '-' || (cp >= 0x2010 && cp <= 0x2015) || cp == 0x2212)) {
      i += len; continue;
    }
    if (cp < 128) {
      if (cp >= 'a' && cp <= 'z') cp -= 32;
      result.push_back(static_cast<char>(cp));
    } else result.append(s, i, len);
    i += len;
  }
  return result;
}

// [[Rcpp::export]]
CharacterVector normalize_link_keys(CharacterVector values, bool code = false) {
  CharacterVector result(values.size());
  for (R_xlen_t i = 0; i < values.size(); ++i) {
    if (values[i] == NA_STRING) result[i] = NA_STRING;
    else {
      std::string input = as<std::string>(values[i]);
      result[i] = valid_utf8(input) ? Rf_mkCharCE(normalized(input, code).c_str(), CE_UTF8) : NA_STRING;
    }
  }
  return result;
}

static std::vector<std::string> aliases(const std::string &s) {
  std::vector<std::string> result;
  if (!valid_utf8(s)) return result;
  // Preserve a complete former name before interpreting punctuation as separators.
  result.push_back(normalized(s, false));
  std::string token;
  for (size_t i = 0; i < s.size();) {
    unsigned char c = s[i];
    size_t n = c < 128 ? 1 : ((c & 224) == 192 ? 2 : ((c & 240) == 224 ? 3 : 4));
    if (i + n > s.size()) stop("Truncated UTF-8 alias");
    std::string part = s.substr(i, n);
    bool delimiter = part == ";" || part == "," || part == "|" || part == "\n" ||
      part == "\r" || part == "；" || part == "，" || part == "、" || part == "｜";
    if (delimiter) { result.push_back(normalized(token, false)); token.clear(); }
    else token += part;
    i += n;
  }
  result.push_back(normalized(token, false));
  return result;
}

// [[Rcpp::export]]
List split_link_aliases(CharacterVector values) {
  List result(values.size());
  for (R_xlen_t i = 0; i < values.size(); ++i) {
    std::vector<std::string> parts;
    if (values[i] != NA_STRING) parts = aliases(as<std::string>(values[i]));
    CharacterVector out(parts.size());
    for (size_t j = 0; j < parts.size(); ++j)
      out[j] = Rf_mkCharCE(parts[j].c_str(), CE_UTF8);
    result[i] = out;
  }
  return result;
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
  stop("Unsupported numeric field");
  return NA_REAL;
}

static void validate_schema(int row_width, const IntegerVector &offsets,
                            const IntegerVector &widths, const IntegerVector &types) {
  if (row_width < 1 || row_width > 67108864 || offsets.size() != widths.size() ||
      offsets.size() != types.size()) stop("Invalid fixed-width schema");
  for (int j = 0; j < offsets.size(); ++j) {
    int expected = types[j] >= 1 && types[j] <= 2045 ? types[j] :
      (types[j] == 65530 ? 1 : (types[j] == 65529 ? 2 :
       (types[j] == 65528 || types[j] == 65527 ? 4 : (types[j] == 65526 ? 8 : -1))));
    if (offsets[j] < 0 || expected < 1 || widths[j] != expected ||
        static_cast<double>(offsets[j]) + widths[j] > row_width)
      stop("Invalid field type, width or bounds");
  }
}

static void validate_range(std::ifstream &input, double data_start, double rows, int width) {
  if (!std::isfinite(data_start) || data_start < 0 || std::floor(data_start) != data_start ||
      !std::isfinite(rows) || rows < 0 || std::floor(rows) != rows)
    stop("Nonintegral or negative source position/count");
  input.seekg(0, std::ios::end);
  double file_size = static_cast<double>(input.tellg());
  if (data_start + rows * width > file_size) stop("Requested data exceeds source file");
}

// [[Rcpp::export]]
List read_fixed_rows(std::string path, double data_start, int row_width,
                     NumericVector rows, IntegerVector offsets, IntegerVector widths,
                     IntegerVector types, bool little = true) {
  std::ifstream input(path.c_str(), std::ios::binary);
  if (!input) stop("Cannot open fixed-width source");
  validate_schema(row_width, offsets, widths, types);
  double max_row = 0;
  for (auto r : rows) {
    if (!std::isfinite(r) || r < 1 || std::floor(r) != r) stop("Invalid one-based row");
    max_row = std::max(max_row, r);
  }
  validate_range(input, data_start, max_row, row_width);
  List result(offsets.size());
  std::vector<char> row(row_width);
  for (int j = 0; j < offsets.size(); ++j) {
    if (types[j] >= 1 && types[j] <= 2045) result[j] = CharacterVector(rows.size());
    else if (types[j] >= 65526 && types[j] <= 65530) result[j] = NumericVector(rows.size());
    else stop("Selected strL or unsupported type");
  }
  for (R_xlen_t i = 0; i < rows.size(); ++i) {
    input.seekg(static_cast<std::streamoff>(data_start + (rows[i] - 1) * row_width));
    input.read(row.data(), row_width);
    if (input.gcount() != row_width) stop("Truncated fixed-width observation");
    for (int j = 0; j < offsets.size(); ++j) {
      if (offsets[j] < 0 || offsets[j] + widths[j] > row_width) stop("Field out of bounds");
      if (types[j] <= 2045) {
        CharacterVector v = result[j];
        std::string value = field_string(row.data() + offsets[j], widths[j]);
        v[i] = valid_utf8(value) ? Rf_mkCharCE(value.c_str(), CE_UTF8) : NA_STRING;
      } else {
        NumericVector v = result[j];
        v[i] = field_number(row.data() + offsets[j], types[j], little);
      }
    }
  }
  return result;
}

// [[Rcpp::export]]
List scan_card_candidates(std::string path, double data_start, double total_rows,
                         int row_width, IntegerVector offsets, IntegerVector widths,
                         IntegerVector types, CharacterVector org_keys,
                         CharacterVector reg_keys, CharacterVector name_keys,
                         int chunk_rows = 16384, bool little = true,
                         int max_hits = 2000000) {
  // Fields 0..4: organization code, USCC, registration no., current name, former names.
  if (offsets.size() < 10 || offsets.size() != widths.size() || types.size() != widths.size())
    stop("Invalid scan schema");
  std::unordered_set<std::string> org, reg, name;
  for (auto s : org_keys) if (s != NA_STRING) org.insert(as<std::string>(s));
  for (auto s : reg_keys) if (s != NA_STRING) reg.insert(as<std::string>(s));
  for (auto s : name_keys) if (s != NA_STRING) name.insert(as<std::string>(s));
  std::ifstream input(path.c_str(), std::ios::binary);
  if (!input || chunk_rows < 1 || total_rows < 0) stop("Invalid scan source or size");
  validate_schema(row_width, offsets, widths, types);
  validate_range(input, data_start, total_rows, row_width);
  for (int j = 0; j < 5; ++j) if (types[j] > 2045) stop("Identity scan key is not a string");
  if (types[9] < 65526 || types[9] > 65530) stop("Establishment year must be numeric");
  if (max_hits < 0) stop("Invalid retained-hit limit");
  chunk_rows = std::min(chunk_rows, 67108864 / row_width);
  for (int j = 0; j < offsets.size(); ++j)
    if (offsets[j] < 0 || widths[j] < 1 || offsets[j] + widths[j] > row_width)
      stop("Scan field out of bounds");
  input.seekg(static_cast<std::streamoff>(data_start));
  std::vector<char> buffer(static_cast<size_t>(chunk_rows) * row_width);
  std::vector<double> hit_rows;
  std::vector<double> invalid_key_rows;
  double retained_bytes = 0;
  std::map<int, double> cohort_counts;
  std::vector< std::vector<std::string> > text_values(offsets.size());
  std::vector< std::vector<double> > num_values(offsets.size());
  for (double start = 0; start < total_rows; start += chunk_rows) {
    Rcpp::checkUserInterrupt();
    int count = static_cast<int>(std::min(static_cast<double>(chunk_rows), total_rows - start));
    std::streamsize bytes = static_cast<std::streamsize>(count) * row_width;
    input.read(buffer.data(), bytes);
    if (input.gcount() != bytes) stop("Truncated CARD data block");
    for (int i = 0; i < count; ++i) {
      const char *p = buffer.data() + static_cast<size_t>(i) * row_width;
      bool invalid_key = false;
      for (int j = 0; j < 5; ++j)
        if (!valid_utf8(field_string(p + offsets[j], widths[j]))) invalid_key = true;
      if (invalid_key) {
        if (invalid_key_rows.size() >= 2000000) stop("Invalid-key audit cap exceeded; scan incomplete");
        invalid_key_rows.push_back(start + i + 1);
      }
      double cohort = field_number(p + offsets[9], types[9], little);
      cohort_counts[R_IsNA(cohort) ? -9999 : static_cast<int>(cohort)] += 1;
      bool hit = false;
      std::string oc = normalized(field_string(p + offsets[0], widths[0]), true);
      hit = org.count(oc) != 0;
      std::string uc = normalized(field_string(p + offsets[1], widths[1]), true);
      if (!hit && uc.size() == 18) hit = org.count(uc.substr(8, 9)) != 0;
      if (!hit) hit = reg.count(uc) != 0;
      if (!hit) hit = reg.count(normalized(field_string(p + offsets[2], widths[2]), true)) != 0;
      if (!hit) hit = name.count(normalized(field_string(p + offsets[3], widths[3]), false)) != 0;
      if (!hit) {
        for (auto &part : aliases(field_string(p + offsets[4], widths[4])))
          if (name.count(part)) { hit = true; break; }
      }
      if (!hit) continue;
      if (static_cast<int>(hit_rows.size()) >= max_hits) stop("Candidate cap exceeded");
      hit_rows.push_back(start + i + 1);
      for (int j = 0; j < offsets.size(); ++j) {
        if (types[j] >= 1 && types[j] <= 2045) {
          std::string value = field_string(p + offsets[j], widths[j]);
          retained_bytes += value.size() + sizeof(std::string);
          text_values[j].push_back(value);
        }
        else if (types[j] >= 65526 && types[j] <= 65530)
          { num_values[j].push_back(field_number(p + offsets[j], types[j], little)); retained_bytes += 8; }
        else stop("Selected strL or unsupported scan type");
      }
      if (retained_bytes > 536870912) stop("Retained-hit byte cap exceeded; scan incomplete");
    }
  }
  List result(offsets.size() + 1);
  result[0] = wrap(hit_rows);
  for (int j = 0; j < offsets.size(); ++j) {
    if (types[j] <= 2045) {
      CharacterVector v(hit_rows.size());
      for (size_t k = 0; k < hit_rows.size(); ++k)
        v[k] = valid_utf8(text_values[j][k]) ? Rf_mkCharCE(text_values[j][k].c_str(), CE_UTF8) : NA_STRING;
      result[j + 1] = v;
    } else result[j + 1] = wrap(num_values[j]);
  }
  IntegerVector years(cohort_counts.size());
  NumericVector counts(cohort_counts.size());
  int h = 0;
  for (auto &item : cohort_counts) {
    years[h] = item.first == -9999 ? NA_INTEGER : item.first;
    counts[h] = item.second;
    ++h;
  }
  result.attr("cohort_histogram") = DataFrame::create(_["establishment_year"] = years,
                                                    _["rows"] = counts);
  result.attr("invalid_key_rows") = wrap(invalid_key_rows);
  return result;
}
