# ============================================================
# Prefecture SO2/COD economic-outcome preflight
# Author: Jiaqi Liao / Codex research workflow
# Purpose: Audit the 2001-2010 whole-prefecture socioeconomic panel,
#          merge 11th FYP SO2/COD targets, and test target support before
#          any outcome estimation.
# Inputs: Data/city_socioecon_2001_2010.dta
#         Data/Target_11FYP.dta
#         output/geography_2005_audit/preparation/target_register_verified.csv
#         output/geography_2005_audit/reference/mca_{2001,2005}_codes.csv
#         scripts/config/geography_2005_partial_transfers.csv
# Outputs: output/prefecture_so2_cod/preflight/* and RDS bundles
# ============================================================

# 0. Setup ----
suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
  library(haven)
})

set.seed(42)
options(stringsAsFactors = FALSE)

output_dir <- file.path("output", "prefecture_so2_cod", "preflight")
table_dir <- file.path(output_dir, "tables")
figure_dir <- file.path(output_dir, "figures")
invisible(lapply(c(output_dir, table_dir, figure_dir), dir.create,
  recursive = TRUE, showWarnings = FALSE
))

tables <- list()

export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(table_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

safe_cor <- function(x, y) {
  keep <- is.finite(x) & is.finite(y)
  if (sum(keep) < 3L || sd(x[keep]) == 0 || sd(y[keep]) == 0) {
    return(NA_real_)
  }
  cor(x[keep], y[keep])
}

theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) +
    theme(
      legend.position = "bottom",
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      plot.title = element_text(face = "bold", color = "#2c3e50")
    )
}

# 1. Input and schema audit ----
input_paths <- c(
  socioeconomic = file.path("Data", "city_socioecon_2001_2010.dta"),
  targets_raw = file.path("Data", "Target_11FYP.dta"),
  targets_verified = file.path(
    "output", "geography_2005_audit", "preparation",
    "target_register_verified.csv"
  ),
  geography_2001 = file.path(
    "output", "geography_2005_audit", "reference", "mca_2001_codes.csv"
  ),
  geography_1995 = file.path(
    "output", "geography_2005_audit", "reference", "mca_1995_codes.csv"
  ),
  geography_2000 = file.path(
    "output", "geography_2005_audit", "reference", "mca_2000_codes.csv"
  ),
  geography_2005 = file.path(
    "output", "geography_2005_audit", "reference", "mca_2005_codes.csv"
  ),
  partial_transfers = file.path(
    "scripts", "config", "geography_2005_partial_transfers.csv"
  )
)
stopifnot(all(file.exists(input_paths)))

input_manifest <- data.table(
  input = names(input_paths),
  path = unname(input_paths),
  bytes = file.info(input_paths)$size,
  md5 = unname(tools::md5sum(input_paths))
)
export_table("input_manifest", input_manifest)

raw_panel <- as.data.table(read_dta(input_paths[["socioeconomic"]]))
raw_targets <- as.data.table(read_dta(input_paths[["targets_raw"]]))
verified_targets <- fread(input_paths[["targets_verified"]], encoding = "UTF-8")
geo_2001 <- fread(input_paths[["geography_2001"]], encoding = "UTF-8")
geo_1995 <- fread(input_paths[["geography_1995"]], encoding = "UTF-8")
geo_2000 <- fread(input_paths[["geography_2000"]], encoding = "UTF-8")
geo_2005 <- fread(input_paths[["geography_2005"]], encoding = "UTF-8")
partial_transfers <- fread(input_paths[["partial_transfers"]], encoding = "UTF-8")

source_variables <- c(
  city_name = "\u57ce\u5e02",
  population = "\u5e74\u672b\u603b\u4eba\u53e3_\u5168\u5e02_\u4e07\u4eba",
  gdp_current = paste0(
    "\u5730\u533a\u751f\u4ea7\u603b\u503c_\u5f53\u5e74\u4ef7\u683c_",
    "\u5168\u5e02_\u4e07\u5143"
  ),
  gdp_growth = paste0(
    "\u5730\u533a\u751f\u4ea7\u603b\u503c\u589e\u957f\u7387_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  primary_share = paste0(
    "\u7b2c\u4e00\u4ea7\u4e1a\u5360GDP\u7684\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  secondary_share = paste0(
    "\u7b2c\u4e8c\u4ea7\u4e1a\u5360GDP\u7684\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  tertiary_share = paste0(
    "\u7b2c\u4e09\u4ea7\u4e1a\u5360GDP\u7684\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  primary_employment_share = paste0(
    "\u7b2c\u4e00\u4ea7\u4e1a\u4ece\u4e1a\u4eba\u5458\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  secondary_employment_share = paste0(
    "\u7b2c\u4e8c\u4ea7\u4e1a\u4ece\u4e1a\u4eba\u5458\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  ),
  tertiary_employment_share = paste0(
    "\u7b2c\u4e09\u4ea7\u4e1a\u4ece\u4e1a\u4eba\u5458\u6bd4\u91cd_",
    "\u5168\u5e02_\u767e\u5206\u6bd4"
  )
)

schema_audit <- data.table(
  analysis_name = names(source_variables),
  source_name = unname(source_variables),
  source_index = match(unname(source_variables), names(raw_panel)),
  present = unname(source_variables) %in% names(raw_panel)
)
export_table("schema_audit", schema_audit)
stopifnot(all(schema_audit$present), all(c("city_code", "year") %in% names(raw_panel)))

panel <- raw_panel[, c("city_code", "year", unname(source_variables)), with = FALSE]
setnames(panel, unname(source_variables), names(source_variables))
panel[, `:=`(city_code_raw = as.integer(city_code), year = as.integer(year))]
setorder(panel, city_code_raw, year)

stopifnot(
  nrow(panel) == 2870L,
  uniqueN(panel$city_code_raw) == 287L,
  identical(sort(unique(panel$year)), 2001:2010),
  !anyDuplicated(panel[, .(city_code_raw, year)]),
  panel[, all(.N == 10L), by = city_code_raw][, V1]
)

# The panel stores Suihua under its retired 1995 prefecture code 2323. Reproduce
# the bridge from declared official 1995 and 2000 component rosters. The former
# county-level Suihua city became Beilin district; the other nine names persist.
suihua_old <- geo_1995[
  level == "county" & as.integer(reference_city_code6) == 232300L,
  .(reference_year = 1995L, old_city_code = 2323L, component_code = code6,
    component_name = name)
]
suihua_new <- geo_2000[
  level == "county" & as.integer(reference_city_code6) == 231200L,
  .(reference_year = 2000L, new_city_code = 2312L, component_code = code6,
    component_name = name)
]
suihua_old[, comparable_name := fifelse(
  component_name == "\u7ee5\u5316\u5e02",
  "\u5317\u6797\u533a",
  component_name
)]
suihua_new[, comparable_name := component_name]
stopifnot(
  nrow(suihua_old) == 10L,
  nrow(suihua_new) == 10L,
  setequal(suihua_old$comparable_name, suihua_new$comparable_name)
)
approved_city_bridges <- data.table(
  city_code_raw = 2323L,
  city_code_2005 = 2312L,
  bridge_status = "approved_component_roster_equivalence",
  evidence = paste(
    "Official 1995 and 2000 MCA rosters: ten components;",
    "Suihua county-level city becomes Beilin district; nine names persist."
  )
)
export_table("suihua_roster_1995", suihua_old)
export_table("suihua_roster_2000", suihua_new)
export_table("approved_city_bridges", approved_city_bridges)

# Apply only the declared bridge; this is not a general code-prefix rewrite.
panel[, `:=`(
  city_code_2005 = fifelse(city_code_raw == 2323L, 2312L, city_code_raw),
  code_bridge = fifelse(
    city_code_raw == 2323L,
    "2323_to_2312_verified_suihua_roster",
    "none"
  )
)]
stopifnot(!anyDuplicated(panel[, .(city_code_2005, year)]))
stopifnot(setequal(
  unique(panel[city_code_raw != city_code_2005, city_code_raw]),
  approved_city_bridges$city_code_raw
))

# 2. Official geography and boundary flags ----
official_city_codes <- function(reference) {
  unique(as.integer(as.numeric(reference$reference_city_code6) / 100))
}

official_2001 <- official_city_codes(geo_2001)
official_2005 <- official_city_codes(geo_2005)
stopifnot(all(unique(panel$city_code_2005) %in% official_2005))

# The existing partial-transfer audit identifies unresolved cross-prefecture
# footprint issues within Ningxia. At the prefecture aggregate, all five
# ordinary prefectures that can send or receive the listed transfers are held.
partial_transfer_prefectures <- c(6401L, 6402L, 6403L, 6404L, 6405L)

city_geography <- unique(panel[, .(
  city_code_raw, city_code_2005, city_name, code_bridge
)])
city_geography <- city_geography[, .(
  city_name = city_name[.N],
  name_variants = uniqueN(city_name),
  panel_names = paste(unique(city_name), collapse = " | "),
  code_bridge = code_bridge[1]
), by = .(city_code_raw, city_code_2005)]
city_geography[, `:=`(
  official_in_2001 = city_code_2005 %in% official_2001,
  official_in_2005 = city_code_2005 %in% official_2005,
  retrospective_preformation_series = !city_code_2005 %in% official_2001,
  documented_partial_transfer_region =
    city_code_2005 %in% partial_transfer_prefectures
)]
city_geography[, boundary_flag :=
  retrospective_preformation_series |
  documented_partial_transfer_region |
  code_bridge != "none"]
city_geography[, boundary_status := fcase(
  documented_partial_transfer_region,
  "flagged: documented cross-prefecture partial-transfer risk",
  retrospective_preformation_series,
  "flagged: 2001 value is retrospective for a city code absent from official 2001 roster",
  code_bridge != "none",
  "flagged: verified code bridge; fixed-boundary construction not documented in panel",
  default = "not flagged by available roster/partial-transfer checks"
)]
export_table("city_geography_audit", city_geography)
export_table("partial_transfer_source_rows", partial_transfers)

# 3. Target verification and merge ----
setnames(raw_targets,
  old = c("SO2_Target", "COD_Target"),
  new = c("so2_target_raw", "cod_target_raw")
)
raw_targets[, city_code_2005 := as.integer(city)]
verified_targets[, `:=`(
  city_code_2005 = as.integer(city),
  so2_target = as.numeric(SO2_Target),
  cod_target = as.numeric(COD_Target)
)]

target_check <- merge(
  raw_targets[, .(city_code_2005, so2_target_raw, cod_target_raw)],
  verified_targets[, .(
    city_code_2005, city_name_target = city_name, so2_target, cod_target,
    identity_status, complete_target_pair, territorial_scope_status
  )],
  by = "city_code_2005", all = TRUE
)
same_or_missing <- function(x, y) {
  (is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & abs(x - y) < 1e-10)
}
target_check[, verified_matches_raw :=
  same_or_missing(so2_target_raw, so2_target) &
  same_or_missing(cod_target_raw, cod_target)]
stopifnot(
  !anyDuplicated(target_check$city_code_2005),
  all(target_check$verified_matches_raw)
)
export_table("target_source_verification", target_check)

targets <- target_check[, .(
  city_code_2005, city_name_target, so2_target, cod_target,
  identity_status, complete_target_pair, territorial_scope_status
)]
targets[, `:=`(
  province = as.integer(city_code_2005 %/% 100L),
  complete_targets = is.finite(so2_target) & is.finite(cod_target),
  so2_dose = so2_target / 10,
  cod_dose = cod_target / 10
)]

panel <- merge(panel, city_geography[, .(
  city_code_raw, city_code_2005, code_bridge, name_variants, panel_names,
  official_in_2001, official_in_2005, retrospective_preformation_series,
  documented_partial_transfer_region, boundary_flag, boundary_status
)],
  by = c("city_code_raw", "city_code_2005", "code_bridge"),
  all.x = TRUE, sort = FALSE
)
panel <- merge(panel, targets,
  by = "city_code_2005", all.x = TRUE, sort = FALSE
)
panel[is.na(complete_targets), complete_targets := FALSE]
panel[, province := as.integer(city_code_2005 %/% 100L)]
setorder(panel, city_code_2005, year)
stopifnot(nrow(panel) == 2870L, !anyNA(panel$boundary_flag))

city_target_merge <- panel[, .(
  city_code_raw = city_code_raw[1],
  city_name = city_name[.N],
  panel_names = panel_names[1],
  city_name_target = city_name_target[1],
  complete_targets = complete_targets[1],
  so2_target = so2_target[1],
  cod_target = cod_target[1],
  code_bridge = code_bridge[1],
  boundary_flag = boundary_flag[1],
  boundary_status = boundary_status[1]
), by = city_code_2005]
city_target_merge[, merge_status := fcase(
  is.na(city_name_target), "panel_city_without_target_row",
  !complete_targets, "target_row_missing_one_or_both_targets",
  default = "complete_target_pair"
)]
export_table("city_target_merge", city_target_merge)

# 4. Outcome construction and coverage ----
panel[, share_sum := primary_share + secondary_share + tertiary_share]
stopifnot(
  panel[is.finite(share_sum), max(abs(share_sum - 100))] <= 0.02,
  panel[is.finite(gdp_current), all(gdp_current > 0)],
  panel[is.finite(gdp_growth), all(gdp_growth > -100)]
)

# The source provides current-price GDP levels and comparable-price growth.
# Chaining the official growth rates gives a within-city real GDP index. Its
# arbitrary 2001 normalization is absorbed by city fixed effects.
panel[, growth_chain_complete :=
  all(is.finite(gdp_growth[year %in% 2002:2010])), by = city_code_2005]
panel[, ln_real_gdp_index := {
  value <- rep(NA_real_, .N)
  if (growth_chain_complete[1]) {
    value[year == 2001L] <- 0
    value[year %in% 2002:2010] <- cumsum(log1p(gdp_growth[year %in% 2002:2010] / 100))
  }
  value
}, by = city_code_2005]
panel[, `:=`(
  ln_current_gdp = fifelse(gdp_current > 0, log(gdp_current), NA_real_),
  nominal_secondary_va = gdp_current * secondary_share / 100,
  nominal_tertiary_va = gdp_current * tertiary_share / 100,
  post_11fyp = as.integer(year >= 2006L)
)]

baseline <- panel[year == 2005L, .(
  city_code_2005,
  baseline_gdp_per_capita = gdp_current / population,
  baseline_secondary_share = secondary_share,
  baseline_tertiary_share = tertiary_share
)]
baseline[, baseline_log_gdp_per_capita := fifelse(
  baseline_gdp_per_capita > 0,
  log(baseline_gdp_per_capita),
  NA_real_
)]
panel <- merge(panel, baseline, by = "city_code_2005", all.x = TRUE, sort = FALSE)
setorder(panel, city_code_2005, year)

outcome_names <- c(
  "ln_real_gdp_index", "ln_current_gdp", "gdp_growth",
  "secondary_share", "tertiary_share",
  "secondary_employment_share", "tertiary_employment_share",
  "nominal_secondary_va", "nominal_tertiary_va"
)
outcome_coverage <- rbindlist(lapply(outcome_names, function(variable) {
  panel[, .(
    observations = .N,
    nonmissing = sum(is.finite(get(variable))),
    cities_nonmissing = uniqueN(city_code_2005[is.finite(get(variable))])
  ), by = year][, variable := variable][]
}), use.names = TRUE)
setcolorder(outcome_coverage, c("variable", "year", "observations", "nonmissing", "cities_nonmissing"))
export_table("outcome_coverage", outcome_coverage)

panel[, baseline_complete :=
  is.finite(baseline_log_gdp_per_capita) &
  is.finite(baseline_secondary_share)]
panel[, sector_chain_complete := all(
  is.finite(secondary_share) & is.finite(tertiary_share) &
    is.finite(secondary_employment_share) &
    is.finite(tertiary_employment_share)
), by = city_code_2005]

city_samples <- panel[, .(
  city_name = city_name[.N],
  province = province[1],
  so2_target = so2_target[1],
  cod_target = cod_target[1],
  so2_dose = so2_dose[1],
  cod_dose = cod_dose[1],
  complete_targets = complete_targets[1],
  baseline_complete = baseline_complete[1],
  growth_chain_complete = growth_chain_complete[1],
  sector_chain_complete = sector_chain_complete[1],
  boundary_flag = boundary_flag[1],
  boundary_status = boundary_status[1]
), by = city_code_2005]
city_samples[, `:=`(
  sample_target_matched = complete_targets & baseline_complete,
  sample_real_gdp_balanced = complete_targets & baseline_complete &
    growth_chain_complete,
  sample_sector_balanced = complete_targets & baseline_complete &
    sector_chain_complete
)]
export_table("city_samples", city_samples)

# 5. Joint target support on actual economic-outcome samples ----
support_sets <- list(
  target_matched = city_samples[sample_target_matched == TRUE],
  real_gdp_balanced = city_samples[sample_real_gdp_balanced == TRUE],
  sector_balanced = city_samples[sample_sector_balanced == TRUE]
)

support_summary <- rbindlist(lapply(names(support_sets), function(sample_name) {
  d <- copy(support_sets[[sample_name]])
  d[, `:=`(
    so2_within = so2_dose - mean(so2_dose),
    cod_within = cod_dose - mean(cod_dose)
  ), by = province]
  x <- as.matrix(d[, .(so2_within, cod_within)])
  nonzero <- rowSums(abs(x)) > 1e-12
  x_used <- x[nonzero, , drop = FALSE]
  rank <- qr(x_used)$rank
  norms <- sqrt(colSums(x_used^2))
  standardized <- sweep(x_used, 2, norms, "/")
  singular_values <- svd(standardized, nu = 0, nv = 0)$d
  within_correlation <- safe_cor(x_used[, 1], x_used[, 2])
  medians <- d[, .(
    so2_median = median(so2_dose), cod_median = median(cod_dose)
  )]
  d[, regime := paste0(
    fifelse(so2_dose >= medians$so2_median, "H", "L"),
    fifelse(cod_dose >= medians$cod_median, "H", "L")
  )]
  regimes <- d[, .N, by = regime]
  data.table(
    sample = sample_name,
    cities = nrow(d),
    provinces = uniqueN(d$province),
    boundary_flagged_cities = sum(d$boundary_flag),
    raw_correlation = safe_cor(d$so2_dose, d$cod_dose),
    within_province_correlation = within_correlation,
    residualized_rank = rank,
    standardized_condition_number = max(singular_values) / min(singular_values),
    two_target_vif = 1 / (1 - within_correlation^2),
    low_so2_low_cod = regimes[regime == "LL", sum(N)],
    low_so2_high_cod = regimes[regime == "LH", sum(N)],
    high_so2_low_cod = regimes[regime == "HL", sum(N)],
    high_so2_high_cod = regimes[regime == "HH", sum(N)]
  )
}))
export_table("support_summary", support_summary)

province_support <- rbindlist(lapply(names(support_sets), function(sample_name) {
  d <- copy(support_sets[[sample_name]])
  d[, .(
    cities = .N,
    so2_unique = uniqueN(so2_dose),
    cod_unique = uniqueN(cod_dose),
    so2_sd = sd(so2_dose),
    cod_sd = sd(cod_dose),
    within_correlation = safe_cor(so2_dose, cod_dose),
    local_two_target_rank = qr(cbind(
      so2_dose - mean(so2_dose),
      cod_dose - mean(cod_dose)
    ))$rank
  ), by = province][, sample := sample_name][]
}), use.names = TRUE)
setcolorder(province_support, c("sample", "province"))
export_table("province_support", province_support)

leverage_rows <- rbindlist(lapply(names(support_sets), function(sample_name) {
  d <- copy(support_sets[[sample_name]])
  d[, `:=`(
    so2_within = so2_dose - mean(so2_dose),
    cod_within = cod_dose - mean(cod_dose)
  ), by = province]
  x <- as.matrix(d[, .(so2_within, cod_within)])
  q <- qr.Q(qr(x))
  d[, .(
    sample = sample_name,
    city_code_2005,
    city_name,
    province,
    leverage = rowSums(q^2),
    boundary_flag
  )]
}))
leverage_rows[, leverage_share := leverage / sum(leverage), by = sample]
setorder(leverage_rows, sample, -leverage_share)
export_table("city_target_leverage", leverage_rows)

target_status <- city_target_merge[, .(
  cities = .N,
  so2_negative = sum(so2_target < 0, na.rm = TRUE),
  so2_zero = sum(so2_target == 0, na.rm = TRUE),
  so2_missing = sum(!is.finite(so2_target)),
  cod_negative = sum(cod_target < 0, na.rm = TRUE),
  cod_zero = sum(cod_target == 0, na.rm = TRUE),
    cod_missing = sum(!is.finite(cod_target)),
  complete_pairs = sum(complete_targets, na.rm = TRUE)
)]
export_table("target_value_status", target_status)

# 6. Figures, decision, and serialization ----
plot_data <- support_sets[["target_matched"]]
target_plot <- ggplot(plot_data, aes(
  x = so2_target, y = cod_target,
  color = boundary_flag
)) +
  geom_hline(yintercept = 0, color = "#95a5a6", linewidth = 0.3) +
  geom_vline(xintercept = 0, color = "#95a5a6", linewidth = 0.3) +
  geom_point(alpha = 0.75, size = 2) +
  scale_color_manual(
    values = c(`FALSE` = "#1a4f8a", `TRUE` = "#c0392b"),
    labels = c(`FALSE` = "No known boundary flag", `TRUE` = "Boundary review flag")
  ) +
  theme_project() +
  labs(
    title = "Joint target support in the prefecture outcome panel",
    subtitle = "One point per matched prefecture; flagged cities require boundary review",
    x = "SO2 assigned reduction (percentage points)",
    y = "COD assigned reduction (percentage points)",
    caption = "Targets retain negative and zero values; no flooring or trimming."
  )
for (extension in c("png", "pdf")) {
  ggsave(
    file.path(figure_dir, paste0("target_support.", extension)),
    target_plot, width = 8, height = 6, dpi = 180, bg = "transparent"
  )
}
saveRDS(target_plot, file.path(figure_dir, "target_support.rds"))

# These are descriptive screening heuristics, not formal identification
# thresholds. Passing them authorizes provisional diagnostics only.
real_support <- support_summary[sample == "real_gdp_balanced"]
real_province_support <- province_support[sample == "real_gdp_balanced"]
real_leverage <- leverage_rows[sample == "real_gdp_balanced"]
support_gate <- if (
  nrow(real_support) == 1L && real_support$residualized_rank == 2L &&
    real_support$standardized_condition_number < 10 &&
    min(unlist(real_support[, .(
      low_so2_low_cod, low_so2_high_cod,
      high_so2_low_cod, high_so2_high_cod
    )])) >= 20L
) "PASS" else "BLOCKED"

data_gate <- if (
  nrow(raw_panel) == 2870L &&
    sum(city_samples$sample_real_gdp_balanced) >= 200L
) "CONDITIONAL" else "BLOCKED"

overall_decision <- if (support_gate == "PASS" && data_gate == "CONDITIONAL") {
  "CONDITIONAL"
} else {
  "BLOCKED"
}

decision <- data.table(
  decision = overall_decision,
  support_gate,
  data_gate,
  threshold_status = "descriptive_heuristics_not_identification_test",
  rank2_provinces = sum(real_province_support$local_two_target_rank == 2L),
  provinces = nrow(real_province_support),
  maximum_city_leverage_share = max(real_leverage$leverage_share),
  provisional_estimation_authorized = overall_decision == "CONDITIONAL",
  reason = paste(
    "Target rank/cell support is evaluated on the actual balanced outcome samples.",
    "Estimation remains provisional because source provenance, deflator metadata,",
    "and fixed-boundary construction are not embedded in the supplied panel;",
    "flagged cities require exclusion and sensitivity checks."
  )
)
export_table("preflight_decision", decision)

analysis_panel <- panel[, .(
  city_code_raw, city_code_2005, city_name, city_name_target, province, year,
  code_bridge, boundary_flag, boundary_status,
  so2_target, cod_target, so2_dose, cod_dose, complete_targets,
  post_11fyp, population, gdp_current, gdp_growth, ln_current_gdp,
  ln_real_gdp_index, primary_share, secondary_share, tertiary_share,
  primary_employment_share, secondary_employment_share,
  tertiary_employment_share, nominal_secondary_va, nominal_tertiary_va,
  baseline_gdp_per_capita, baseline_log_gdp_per_capita,
  baseline_secondary_share, baseline_tertiary_share,
  baseline_complete, growth_chain_complete, sector_chain_complete
)]
saveRDS(analysis_panel, file.path(output_dir, "analysis_panel.rds"))
saveRDS(list(
  tables = tables,
  support_sets = support_sets,
  source_variables = source_variables,
  decision = decision
), file.path(output_dir, "preflight_bundle.rds"))

writeLines(capture.output(sessionInfo()), file.path(output_dir, "session_info.txt"))
message("Prefecture preflight complete: ", overall_decision)
