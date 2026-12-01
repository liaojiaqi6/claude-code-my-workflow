# Synthetic checks for the standalone CESD measurement helpers.
# Author: project research workflow / Codex; date: 2026-10-23.
# Inputs: this fixture and the helper only; no project data or estimator packages.
# Outputs: console success/failure; no saved files or regressions.
# Run from the repository root with Rscript --vanilla scripts/R/test_geography_2005_cesd_measures.R.

# 0. Load only the helper ------------------------------------------------------
source("scripts/R/geography_2005_cesd_measures.R", encoding = "UTF-8")

# 1. Cover independently missing pollutants and accounting/denominator edges ---
fixture <- data.table::data.table(
  case = c("positive", "cod_zero", "so2_zero", "both_zero", "missing", "invalid",
    "zero_output", "invalid_output", "share_boundary", "share_outside",
    "share_sum_scale", "share_unit_floor", "removed_over_generated",
    "zero_generation", "missing_component", "large_values"),
  source_row = c(9L, 3L, 7L, 2L, 5L, 1L, 6L, 4L, 8L, 16L, 15L, 14L, 13L, 12L, 11L, 10L),
  cod_emis = c(800, 0, 600, 0, NA, -1, 10, 20, 80, 80, 80, .25, 0, 0, 20, 1e9),
  so2_emis = c(1600, 500, 0, 0, NaN, Inf, 20, 30, 50, 50, 50, .5, 0, 0, NA, 2e9),
  cod_gen = c(1000, 400, 700, 0, 100, -2, 20, 30, 100, 100, 99, .25, 100, 0, 30, 2e9),
  so2_gen = c(2000, 600, 400, 0, 100, -3, 25, 40, 100, 100, 100, 1, 50, 0, 100, 4e9),
  cod_remov = c(200, 400, 100, 0, 100, -Inf, 10, 10, 19, 18.99, 20, 1 / 128,
    100.5, 0, NA, 1e9),
  so2_remov = c(400, 100, 400, 0, Inf, -4, 5, 10, 50, 48, 49, .5, 50.2, 0, 100, 2e9),
  output_CESD = c(100, 100, 100, 100, 100, Inf, 0, -1, 100, 100, 100, 100, 100, 100, NA, 1e-6),
  ww_num = c(0, 2, 1, 0, NA, -1, Inf, NaN, 3, 0, 4, 1, 2, 0, 1, 5),
  exhaust_num = c(2, 0, 3, 0, NA, -Inf, 1, Inf, 0, 3, 2, 1, 0, 1, 2, 6))
raw_measures <- c("cod_emis", "so2_emis", "cod_gen", "so2_gen", "cod_remov",
  "so2_remov", "ww_num", "exhaust_num", "output_CESD", "coal_use", "ww_emis",
  "water_use", "ww_cap", "desulfur_num", "desulfur_cap", "cod_remov_new")
for (variable in setdiff(raw_measures, names(fixture))) {
  data.table::set(fixture, j = variable,
    value = rep(c(0, 2, NA_real_, NaN, Inf, -Inf, -1, 1e9), length.out = nrow(fixture)))
}
data.table::set(fixture, j = "firm_CESD", value = rep(c("firm_a", "firm_b"), 8L))
data.table::set(fixture, j = "firm_id", value = fixture$firm_CESD)
data.table::set(fixture, j = "year", value = rep(c(2005L, 2006L), 8L))
data.table::set(fixture, j = "region6", value = rep("452223", nrow(fixture)))
data.table::set(fixture, j = "prov", value = rep(45L, nrow(fixture)))
data.table::set(fixture, j = "city", value = rep(4502L, nrow(fixture)))
data.table::set(fixture, j = "city_name", value = rep("original city label", nrow(fixture)))
data.table::set(fixture, j = "mapping_status", value = factor(rep("resolved", nrow(fixture))))
data.table::setattr(fixture[["city_name"]], "label", "Original survey field")
fixture_before <- data.table::copy(fixture)
base <- cesd_measure_base(fixture)
stopifnot(identical(fixture, fixture_before), data.table::is.data.table(base),
  nrow(base) == nrow(fixture), identical(base$source_row, fixture$source_row),
  identical(base$firm_id, fixture$firm_id), identical(base$firm_CESD, fixture$firm_CESD),
  all(names(fixture) %in% names(base)))
for (variable in setdiff(names(fixture), raw_measures)) {
  stopifnot(identical(base[[variable]], fixture[[variable]]))
}
for (variable in raw_measures) {
  invalid <- !is.finite(fixture[[variable]]) | fixture[[variable]] < 0
  stopifnot(all(is.na(base[[variable]][invalid])), !any(is.nan(base[[variable]])),
    identical(base[[variable]][!invalid], fixture[[variable]][!invalid]))
}

# 2. Check numerical expectations, including the inclusive tolerance boundary --
stopifnot(base$cod_tons[1] == .8, base$so2_tons[1] == 1.6,
  base$cod_gen_tons[1] == 1, base$so2_gen_tons[1] == 2,
  base$ln_cod[1] == log(800), base$ln_so2[1] == log(1600),
  base$cod_intensity[1] == 8, base$so2_intensity[1] == 16,
  base$ln_cod_intensity[1] == log(8), base$ln_so2_intensity[1] == log(16),
  base$cod_tons[2] == 0, base$cod_intensity[2] == 0,
  is.na(base$ln_cod[2]), is.na(base$ln_cod_intensity[2]),
  base$so2_tons[3] == 0, base$so2_intensity[3] == 0,
  is.na(base$ln_so2[3]), is.na(base$ln_so2_intensity[3]))
for (pollutant in c("cod", "so2")) {
  stopifnot(all(is.na(base[[paste0(pollutant, "_intensity")]][c(6, 7, 8, 15)])),
    all(is.na(base[[paste0("ln_", pollutant, "_intensity")]][c(6, 7, 8, 15)])))
}
expected_cod_share <- c(.2, 1, 1 / 7, NA, NA, NA, .5, 1 / 3,
  .19, NA, 20 / 99, 1 / 32, NA, NA, NA, .5)
stopifnot(identical(base$cod_removal_share, expected_cod_share),
  base$so2_removal_share[3] == 1,
  identical(base$ww_facility, c(0, 1, 1, 0, NA, NA, NA, NA, 1, 0, 1, 1, 1, 0, 1, 1)),
  identical(base$exhaust_facility, c(1, 0, 1, 0, NA, NA, 1, NA, 0, 1, 1, 1, 0, 1, 1, 1)),
  base$cod_emis[16] == 1e9, base$cod_tons[16] == 1e6,
  base$cod_intensity[16] == 1e15)

# 3. Zero recoding changes only the matching pollutant's emission-derived cells -
base_before <- data.table::copy(base)
zero <- cesd_measure_zero_missing(base)
stopifnot(identical(base, base_before), data.table::is.data.table(zero),
  nrow(zero) == nrow(base), identical(zero$source_row, base$source_row),
  identical(zero$firm_id, base$firm_id), identical(zero$firm_CESD, base$firm_CESD))
changed <- c("cod_emis", "so2_emis", "cod_tons", "so2_tons", "cod_intensity",
  "so2_intensity", "ln_cod", "ln_so2", "ln_cod_intensity", "ln_so2_intensity")
for (variable in setdiff(names(base), changed)) {
  stopifnot(identical(zero[[variable]], base[[variable]]))
}
for (pollutant in c("cod", "so2")) {
  expected_zero <- seq_len(nrow(base)) %in%
    if (pollutant == "cod") c(2L, 4L, 13L, 14L) else c(3L, 4L, 13L, 14L)
  stopifnot(identical(zero[[paste0(pollutant, "_zero_recoded")]], expected_zero))
  for (variable in c(paste0(pollutant, c("_emis", "_tons", "_intensity")),
    paste0("ln_", pollutant, c("", "_intensity")))) {
    stopifnot(all(is.na(zero[[variable]][expected_zero])),
      identical(zero[[variable]][!expected_zero], base[[variable]][!expected_zero]))
  }
}
stopifnot(zero$so2_tons[2] == .5, zero$cod_tons[3] == .6,
  zero$cod_gen_tons[2] == .4, zero$so2_gen_tons[3] == .4,
  zero$cod_removal_share[2] == 1, zero$so2_removal_share[3] == 1)
# Explicitly retain generation/removal/facility measures and prevalidated shares.
for (variable in c("cod_gen", "so2_gen", "cod_remov", "so2_remov", "cod_gen_tons",
  "so2_gen_tons", "cod_removal_share", "so2_removal_share", "ww_num", "exhaust_num",
  "ww_facility", "exhaust_facility")) {
  stopifnot(identical(zero[[variable]], base[[variable]]))
}
# A later by-reference edit to either output must also leave its input untouched.
data.table::set(zero, i = 1L, j = "city_name", value = "output-only change")
stopifnot(identical(base, base_before))
data.table::set(base, i = 1L, j = "region6", value = "output-only change")
stopifnot(identical(fixture, fixture_before))

# 4. Data frames, empty inputs and schema errors require no sample assumptions --
frame <- as.data.frame(fixture)
frame_before <- frame
frame_base <- cesd_measure_base(frame)
frame_zero_input <- as.data.frame(frame_base)
frame_zero_before <- frame_zero_input
frame_zero <- cesd_measure_zero_missing(frame_zero_input)
stopifnot(identical(frame, frame_before), identical(frame_zero_input, frame_zero_before))
for (variable in names(base_before)) {
  stopifnot(identical(frame_base[[variable]], base_before[[variable]]))
}
stopifnot(frame_zero$cod_removal_share[2] == 1, frame_zero$so2_tons[2] == .5)
empty_base <- cesd_measure_base(fixture[0L])
empty_zero <- cesd_measure_zero_missing(empty_base)
stopifnot(nrow(empty_base) == 0L, nrow(empty_zero) == 0L,
  identical(names(empty_base), names(base_before)),
  identical(names(empty_zero), names(zero)))
missing_base <- data.table::copy(fixture)
data.table::set(missing_base, j = "cod_gen", value = NULL)
missing_zero <- data.table::copy(base_before)
data.table::set(missing_zero, j = "so2_emis", value = NULL)
stopifnot(inherits(try(cesd_measure_base(missing_base), silent = TRUE), "try-error"),
  inherits(try(cesd_measure_zero_missing(missing_zero), silent = TRUE), "try-error"),
  !"fixest" %in% loadedNamespaces())
message("CESD synthetic measurement tests passed: cleaning, tolerance edges, independent ",
  "zero recoding, unchanged shares/generation/facilities, copy isolation and empty inputs.")
