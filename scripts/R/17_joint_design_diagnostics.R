# Joint SO2/COD design diagnostics -- descriptive, not outcome estimation
# Author: project research workflow / Codex; date: 2026-10-21
# Inputs: existing target, 2005 industry pollution, and analysis-sample files.
# Outputs: output/joint_design/{tables,figures}, diagnostics.rds, overview.html.
# Run from repository root. Raw data and legacy scripts are never modified.

# 0. Setup ---------------------------------------------------------------
library(data.table)
library(haven)
library(ggplot2)
library(fixest)
set.seed(20261021)
options(stringsAsFactors = FALSE)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "joint_design")
table_dir <- file.path(out_dir, "tables")
figure_dir <- file.path(out_dir, "figures")
invisible(lapply(c(out_dir, table_dir, figure_dir), dir.create,
                 recursive = TRUE, showWarnings = FALSE))
group_levels <- c("N", "S", "C", "B")
group_colors <- c(N = "#95a5a6", S = "#1a4f8a", C = "#c0392b", B = "#e67e22")
tables <- list()

#' Save a table and keep the same object in the reproducible result bundle.
#' @param name Stable filename stem.
#' @param value Data frame to export, without firm identifiers.
#' @return The exported table, invisibly.
export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(table_dir, paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

#' Classify mutually exclusive exposure groups; missing never becomes N.
#' @param so2 Logical SO2 exposure.
#' @param cod Logical COD exposure.
#' @return Character group vector.
assign_group <- function(so2, cod) {
  fifelse(is.na(so2) | is.na(cod), NA_character_,
          fifelse(so2 & cod, "B", fifelse(so2, "S", fifelse(cod, "C", "N"))))
}

#' Return a safe sample correlation, with undefined correlations as NA.
#' @param x,y Numeric vectors.
#' @param method Correlation method.
#' @return Numeric correlation.
compute_cor <- function(x, y, method = "pearson") {
  if (length(x) < 3L || sd(x) == 0 || sd(y) == 0) return(NA_real_)
  cor(x, y, method = method)
}

#' Apply the common academic plotting theme.
#' @param base_size Base font size.
#' @return ggplot theme.
theme_project <- function(base_size = 14) {
  theme_minimal(base_size = base_size) +
    theme(legend.position = "bottom", legend.title = element_blank(),
          panel.grid.minor = element_blank(),
          plot.title = element_text(face = "bold", color = "#2c3e50"),
          strip.text = element_text(face = "bold"))
}

#' Save vector/raster versions and the plot object.
#' @param plot ggplot object.
#' @param name Output filename stem.
#' @param width,height Figure dimensions in inches.
#' @return Named list of figure paths.
save_figure <- function(plot, name, width = 11, height = 6) {
  paths <- list()
  for (ext in c("png", "pdf")) {
    paths[[ext]] <- file.path(figure_dir, paste0(name, ".", ext))
    ggsave(paths[[ext]], plot, width = width, height = height,
           dpi = 180, bg = "transparent")
  }
  saveRDS(plot, file.path(figure_dir, paste0(name, ".rds")))
  invisible(paths)
}

# 1. Input audit and diagnostic eligibility -------------------------------
message("Auditing target, industry, and panel inputs.")
input_files <- c("Data/Target_11FYP.dta", "Data/pollution.dta",
                 "Data/analysis_sample.rds")
stopifnot(all(file.exists(input_files)))
targets <- as.data.table(read_dta(input_files[1]))
pollution <- as.data.table(read_dta(input_files[2]))
panel_raw <- readRDS(input_files[3])
panel <- as.data.table(panel_raw)[, .(firm_id, city, prov, year, cic2, Post,
                                      SO2Target, CODTarget, region_6)]
rm(panel_raw)
invisible(gc())
setnames(targets, c("SO2_Target", "COD_Target"), c("so2_target", "cod_target"))
stopifnot(!anyDuplicated(targets$city), !anyDuplicated(pollution$cic2),
          all(pollution$year == 2005), !anyNA(panel[, .(firm_id, city, prov, year, cic2)]),
          !anyDuplicated(panel[, .(firm_id, year)]),
          all(panel$Post == as.integer(panel$year >= 2006)))
stopifnot(isTRUE(all.equal(as.numeric(pollution$SO2_output),
                          as.numeric(pollution$SO2_emis / pollution$output))),
          isTRUE(all.equal(as.numeric(pollution$COD_output),
                          as.numeric(pollution$COD_emis / pollution$output))))
targets[, target_province := as.integer(city %/% 100)]
panel <- merge(panel, targets[, .(city, so2_target, cod_target, target_province)],
               by = "city", all.x = TRUE, sort = FALSE)
equal_or_na <- function(x, y) (is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & x == y)
stopifnot(all(equal_or_na(panel$SO2Target, panel$so2_target)),
          all(equal_or_na(panel$CODTarget, panel$cod_target)),
          !anyNA(panel$target_province))
panel[, complete_targets := is.finite(so2_target) & is.finite(cod_target)]
panel[, geography_conflict := prov != target_province]
panel[, known_industry := cic2 %in% pollution$cic2]
panel[, eligible := complete_targets & !geography_conflict & known_industry]
export_table("input_manifest", data.table(path = input_files,
             bytes = file.info(input_files)$size, md5 = unname(tools::md5sum(input_files))))
export_table("sample_audit", panel[, .(firm_years = .N, firms = uniqueN(firm_id),
             cities = uniqueN(city)), by = .(complete_targets, geography_conflict,
                                             known_industry, eligible)])
export_table("geography_conflicts", panel[geography_conflict == TRUE,
             .(firm_years = .N, firms = uniqueN(firm_id)),
             by = .(city, target_province, panel_province = prov, region_6)])
export_table("year_coverage", panel[, .(firm_years = .N, firms = uniqueN(firm_id),
             cities = uniqueN(city), industries = uniqueN(cic2)), by = .(eligible, year)])
export_table("firm_assignment_switches", panel[, .(cities = uniqueN(city),
             industries = uniqueN(cic2)), by = firm_id][,
             .(firms = .N), by = .(city_switch = cities > 1, industry_switch = industries > 1)])
city_counts <- panel[, .(firm_years = .N, eligible_firm_years = sum(eligible)), by = city]
targets <- merge(targets, city_counts, by = "city", all.x = TRUE)
targets[is.na(firm_years), `:=`(firm_years = 0L, eligible_firm_years = 0L)]
targets[, eligible_city := eligible_firm_years > 0]
export_table("city_target_audit", targets)
base_cities <- copy(targets[eligible_city == TRUE])
eligible_panel <- panel[eligible == TRUE]
stopifnot(nrow(base_cities) > 0L, nrow(eligible_panel) > 0L)

# 2. Joint target support: each city receives one vote ---------------------
message("Constructing joint target support and industry crosswalks.")
probs <- c(0, .05, .10, .25, .50, .75, .90, .95, 1)
export_table("target_quantiles", rbindlist(lapply(c("so2_target", "cod_target"),
  function(v) data.table(target = v, probability = probs,
                        value = as.numeric(quantile(base_cities[[v]], probs, type = 7))))))
province_support <- base_cities[, .(cities = .N,
  so2_min = min(so2_target), so2_max = max(so2_target),
  cod_min = min(cod_target), cod_max = max(cod_target),
  so2_median = median(so2_target), cod_median = median(cod_target),
  so2_unique = uniqueN(so2_target), cod_unique = uniqueN(cod_target),
  pearson = compute_cor(so2_target, cod_target)), by = target_province]
base_cities <- merge(base_cities, province_support[,
  .(target_province, so2_median, cod_median)], by = "target_province", sort = FALSE)
base_cities[, `:=`(so2_within = so2_target - mean(so2_target),
                   cod_within = cod_target - mean(cod_target)), by = target_province]
export_table("province_support", province_support)

scenario_list <- list(raw = copy(base_cities))
scenario_list$zero_floor <- copy(base_cities)[,
  `:=`(so2_target = pmax(so2_target, 0), cod_target = pmax(cod_target, 0))]
q_so2 <- quantile(base_cities$so2_target, c(.05, .10, .90, .95), type = 7)
q_cod <- quantile(base_cities$cod_target, c(.05, .10, .90, .95), type = 7)
scenario_list$cod_trim_5_each_tail <- base_cities[
  cod_target >= q_cod[1] & cod_target <= q_cod[4]]
scenario_list$joint_trim_5_each_tail <- base_cities[
  so2_target >= q_so2[1] & so2_target <= q_so2[4] &
    cod_target >= q_cod[1] & cod_target <= q_cod[4]]
scenario_list$joint_trim_10_each_tail <- base_cities[
  so2_target >= q_so2[2] & so2_target <= q_so2[3] &
    cod_target >= q_cod[2] & cod_target <= q_cod[3]]
scenario_list$winsor_5_each_tail <- copy(base_cities)[,
  `:=`(so2_target = pmax(q_so2[1], pmin(so2_target, q_so2[4])),
       cod_target = pmax(q_cod[1], pmin(cod_target, q_cod[4])))]
# Raw-universe summaries are not valid metadata for transformed/restricted data.
# Scenario-specific centered values are recomputed below, not carried into RDS.
scenario_list <- lapply(scenario_list, function(d) {
  keep <- setdiff(names(d), c("so2_median", "cod_median", "so2_within", "cod_within"))
  d[, keep, with = FALSE]
})
scenario_stats <- rbindlist(lapply(names(scenario_list), function(nm) {
  d <- copy(scenario_list[[nm]])
  d[, `:=`(s_within = so2_target - mean(so2_target),
            c_within = cod_target - mean(cod_target)), by = target_province]
  data.table(scenario = nm, cities = nrow(d),
    firm_years = sum(d$eligible_firm_years),
    pearson = compute_cor(d$so2_target, d$cod_target),
    spearman = compute_cor(d$so2_target, d$cod_target, "spearman"),
    within_province_pearson = compute_cor(d$s_within, d$c_within),
    so2_negative = sum(d$so2_target < 0), cod_negative = sum(d$cod_target < 0),
    so2_zero = sum(d$so2_target == 0), cod_zero = sum(d$cod_target == 0),
    distinct_target_pairs = uniqueN(d[, .(so2_target, cod_target)]))
}))
export_table("target_scenarios", scenario_stats)
export_table("scenario_city_membership", rbindlist(lapply(names(scenario_list), function(nm) {
  scenario_list[[nm]][, .(scenario = nm, city, so2_target, cod_target)]
})))
export_table("scenario_cutpoints", data.table(probability = c(.05, .10, .90, .95),
                                              so2 = q_so2, cod = q_cod))

# Ties stay together. Median H means strictly above the median; all others L.
regimes <- list()
regimes$national_median <- base_cities[, .(city,
  so2_bin = fifelse(so2_target > median(so2_target), "H", "L"),
  cod_bin = fifelse(cod_target > median(cod_target), "H", "L"))]
regimes$province_median <- base_cities[, .(city,
  so2_bin = fifelse(so2_target > so2_median, "H", "L"),
  cod_bin = fifelse(cod_target > cod_median, "H", "L"))]
s_quartile <- quantile(base_cities$so2_target, c(.25, .75), type = 7)
c_quartile <- quantile(base_cities$cod_target, c(.25, .75), type = 7)
regimes$quartile_extremes <- base_cities[, .(city,
  so2_bin = fcase(so2_target <= s_quartile[1], "L", so2_target > s_quartile[2], "H"),
  cod_bin = fcase(cod_target <= c_quartile[1], "L", cod_target > c_quartile[2], "H"))]
regimes$sign_bins <- base_cities[, .(city,
  so2_bin = fcase(so2_target < 0, "negative", so2_target == 0, "zero",
                  so2_target <= 10, "(0,10]", so2_target <= 20, "(10,20]",
                  default = ">20"),
  cod_bin = fcase(cod_target < 0, "negative", cod_target == 0, "zero",
                  cod_target <= 10, "(0,10]", cod_target <= 20, "(10,20]",
                  default = ">20"))]
regime_data <- rbindlist(lapply(names(regimes), function(nm) {
  regimes[[nm]][, .(regime = nm, city, so2_bin, cod_bin,
                    selected = !is.na(so2_bin) & !is.na(cod_bin))]
}))
export_table("city_regimes", regime_data)
export_table("province_median_cells", merge(regimes$province_median,
  base_cities[, .(city, target_province)], by = "city")[,
  .(cities = .N), by = .(target_province, so2_bin, cod_bin)])
export_table("regime_selection", regime_data[, .(cities = .N), by = .(regime, selected)])

# 3. Industry crosswalk: preserve stored quartiles and disclose provenance -
crosswalk <- copy(pollution)
crosswalk[, `:=`(I1 = assign_group(SO2_output_4 == 4, COD_output_4 == 4),
                 I3 = assign_group(SO2_emis_4 == 4, COD_emis_4 == 4))]
threshold_rows <- list()
for (measure in c("intensity", "total")) {
  s <- if (measure == "intensity") "SO2_output" else "SO2_emis"
  c <- if (measure == "intensity") "COD_output" else "COD_emis"
  for (cut_name in c("median", "tercile", "quartile_type2")) {
    probability <- switch(cut_name, median = .5, tercile = 2 / 3, quartile_type2 = .75)
    s_cut <- unname(quantile(crosswalk[[s]], probability, type = 2))
    c_cut <- unname(quantile(crosswalk[[c]], probability, type = 2))
    name <- paste(measure, cut_name, sep = "_")
    crosswalk[, (name) := assign_group(get(s) > s_cut, get(c) > c_cut)]
    threshold_rows[[name]] <- data.table(definition = name, quantile_type = 2,
      probability = probability, so2_threshold = s_cut, cod_threshold = c_cut,
      rule = "strictly greater; ties low; 30 industries equally weighted")
  }
}
stopifnot(identical(crosswalk$I1, crosswalk$intensity_quartile_type2),
          identical(crosswalk$I3, crosswalk$total_quartile_type2))
# Inherited script 12 claims an official list but does not give a document citation.
crosswalk[, legacy_reg_list_UNVERIFIED := assign_group(
  cic2 %in% c(25, 26, 31, 32, 33), cic2 %in% c(13, 14, 15, 17, 19, 22, 26, 27, 28))]
# The 2007 policy text names broad sectors, not a complete binary exposure map.
crosswalk[, policy2007_air_mention := fcase(
  cic2 %in% c(31, 32, 33), "named_broad_sector",
  cic2 %in% c(25, 26), "petrochemical_mapping_partial", default = "not_named")]
crosswalk[, policy2007_water_mention := fcase(
  cic2 %in% c(17, 22), "named_broad_sector",
  cic2 == 15, "brewing_subset_only", cic2 == 26, "chemical_broad_mapping",
  default = "not_named")]
crosswalk[, `:=`(source_year = 2005L,
  source_status = "Local industry.dta -> pollution.dta; original yearbook not yet verified",
  emissions_unit = "10,000 tonnes", output_unit = "100 million RMB",
  intensity_unit = "10,000 tonnes per 100 million RMB",
  policy2007_warning = "Post-onset policy; not_named does not establish no exposure")]
export_table("industry_crosswalk", crosswalk)
export_table("industry_thresholds", rbindlist(threshold_rows))
export_table("industry_I1_I3_changes", crosswalk[I1 != I3,
  .(cic2, cic2_name, I1, I3, SO2_output, COD_output, SO2_emis, COD_emis)])
definitions <- c("I1", "I3", "intensity_median", "intensity_tercile",
                 "total_median", "total_tercile", "legacy_reg_list_UNVERIFIED")
industry_long <- melt(crosswalk[, c("cic2", definitions), with = FALSE],
  id.vars = "cic2", variable.name = "definition", value.name = "group")
export_table("industry_groups", industry_long[, .(industries = .N,
  industry_codes = paste(sort(cic2), collapse = ";")), by = .(definition, group)])

# 4. Full regime x exposure cell support, including genuinely empty cells -
support_rows <- list()
group_rows <- list()
city_regime_rows <- list()
year_support_rows <- list()
for (regime_name in names(regimes)) {
  reg <- regimes[[regime_name]][!is.na(so2_bin) & !is.na(cod_bin)]
  levels <- if (regime_name == "sign_bins") {
    c("negative", "zero", "(0,10]", "(10,20]", ">20")
  } else c("L", "H")
  grid <- CJ(so2_bin = levels, cod_bin = levels)
  counts <- merge(grid, reg[, .(cities = .N), by = .(so2_bin, cod_bin)],
                  by = c("so2_bin", "cod_bin"), all.x = TRUE)
  counts[is.na(cities), cities := 0L]
  city_regime_rows[[regime_name]] <- counts[, regime := regime_name]
  p <- merge(eligible_panel, reg, by = "city", sort = FALSE)
  for (definition_name in definitions) {
    d <- merge(p, crosswalk[, .(cic2, group = get(definition_name))], by = "cic2")
    cells <- d[, .(firm_years = .N, firms = uniqueN(firm_id), cities = uniqueN(city),
      industries = uniqueN(cic2), pre_firm_years = sum(year < 2006),
      post_firm_years = sum(year >= 2006)), by = .(so2_bin, cod_bin, group)]
    cells <- merge(CJ(so2_bin = levels, cod_bin = levels, group = group_levels), cells,
                   by = c("so2_bin", "cod_bin", "group"), all.x = TRUE)
    for (v in setdiff(names(cells), c("so2_bin", "cod_bin", "group"))) {
      set(cells, which(is.na(cells[[v]])), v, 0L)
    }
    cells[, `:=`(regime = regime_name, definition = definition_name)]
    support_rows[[paste(regime_name, definition_name)]] <- cells
    if (definition_name %in% c("I1", "I3")) {
      yearly <- d[, .(firm_years = .N, cities = uniqueN(city)),
                  by = .(so2_bin, cod_bin, group, year)]
      yearly <- merge(CJ(so2_bin = levels, cod_bin = levels, group = group_levels,
                          year = sort(unique(eligible_panel$year))), yearly,
                      by = c("so2_bin", "cod_bin", "group", "year"), all.x = TRUE)
      yearly[is.na(firm_years), `:=`(firm_years = 0L, cities = 0L)]
      yearly[, `:=`(regime = regime_name, definition = definition_name)]
      year_support_rows[[paste(regime_name, definition_name)]] <- yearly
    }
    if (regime_name == "national_median") {
      group_rows[[definition_name]] <- d[, .(firm_years = .N, firms = uniqueN(firm_id),
        cities = uniqueN(city), industries = uniqueN(cic2)), by = group][,
        definition := definition_name]
    }
  }
}
export_table("joint_regime_cities", rbindlist(city_regime_rows))
export_table("regime_industry_support", rbindlist(support_rows))
export_table("industry_group_sample", rbindlist(group_rows))
export_table("regime_industry_support_by_year", rbindlist(year_support_rows))
export_table("regime_minimum_year_support", tables$regime_industry_support_by_year[,
  .(minimum_year_cities = min(cities), minimum_year_firm_years = min(firm_years),
    years_with_zero = sum(firm_years == 0)),
  by = .(definition, regime, so2_bin, cod_bin, group)])
export_table("broad_single_target_comparisons", rbindlist(lapply(definitions, function(nm) {
  d <- tables$industry_group_sample[definition == nm]
  rbindlist(lapply(c("SO2", "COD"), function(target) {
    own_group <- if (target == "SO2") "S" else "C"
    other_group <- if (target == "SO2") "C" else "S"
    treated <- sum(d[group %in% c(own_group, "B")]$firm_years)
    control <- sum(d[group %in% c(other_group, "N")]$firm_years)
    data.table(definition = nm, target = target,
      treated_firm_years = treated, control_firm_years = control,
      both_share_of_treated = d[group == "B"]$firm_years / treated,
      other_high_share_of_control = d[group == other_group]$firm_years / control)
  }))
})))

# 5. Rank after absorbing city-year, industry-year, city-industry FE --------
# Collapsing is exact for the treatment Gram matrix under THESE FE because
# regressors and FE are constant within city-industry-year cells. It is NOT a
# firm-FE diagnostic, a causal test, or proof of valid parallel trends.
message("Checking six-coefficient identification rank after fixed effects.")
cell_panel <- eligible_panel[, .(weight = .N), by = .(city, cic2, year)]
city_group_rows <- list()
for (definition_name in c("I1", "I3")) {
  d <- merge(cell_panel, crosswalk[, .(cic2, group = get(definition_name))], by = "cic2")
  counts <- d[, .(firm_years = sum(weight)), by = .(city, group, year)]
  counts <- merge(CJ(city = sort(base_cities$city), group = group_levels,
                     year = sort(unique(eligible_panel$year))), counts,
                  by = c("city", "group", "year"), all.x = TRUE)
  counts[is.na(firm_years), firm_years := 0L]
  city_group_rows[[definition_name]] <- counts[, definition := definition_name]
}
export_table("city_group_year_support", rbindlist(city_group_rows))
city_group_summary <- tables$city_group_year_support[, .(
  pre_firm_years = sum(firm_years[year < 2006]),
  post_firm_years = sum(firm_years[year >= 2006]),
  minimum_year_firm_years = min(firm_years)), by = .(definition, city, group)]
export_table("city_common_group_support", city_group_summary[, .(
  all_four_groups_pre_and_post = all(pre_firm_years > 0 & post_firm_years > 0),
  all_four_groups_every_year = all(minimum_year_firm_years > 0)), by = .(definition, city)])
export_table("city_common_group_summary", tables$city_common_group_support[, .(cities = .N),
  by = .(definition, all_four_groups_pre_and_post, all_four_groups_every_year)])
rank_rows <- list()
leverage_rows <- list()
correlation_rows <- list()
for (definition_name in c("I1", "I3")) {
  for (scenario_name in names(scenario_list)) {
    d <- merge(cell_panel, scenario_list[[scenario_name]][,
      .(city, so2_target, cod_target)], by = "city")
    d <- merge(d, crosswalk[, .(cic2, group = get(definition_name))], by = "cic2")
    x <- do.call(cbind, lapply(c("S", "C", "B"), function(g) {
      cbind(SO2 = d$so2_target, COD = d$cod_target) *
        as.integer(d$year >= 2006 & d$group == g)
    }))
    colnames(x) <- as.vector(rbind(paste0("SO2_", c("S", "C", "B")),
                                  paste0("COD_", c("S", "C", "B"))))
    fe <- list(interaction(d$city, d$year, drop = TRUE),
               interaction(d$cic2, d$year, drop = TRUE),
               interaction(d$city, d$cic2, drop = TRUE))
    residual <- fixest::demean(x, f = fe, weights = d$weight,
                               iter = 10000, tol = 1e-9)
    # Verify weighted orthogonality to every absorbed fixed-effect group.
    orth_error <- max(vapply(fe, function(f) {
      group_sum <- rowsum(residual * d$weight, f, reorder = FALSE)
      group_weight <- rowsum(d$weight, f, reorder = FALSE)[, 1]
      max(abs(group_sum / group_weight))
    }, numeric(1)))
    stopifnot(is.finite(orth_error), orth_error < 1e-6)
    weighted <- residual * sqrt(d$weight)
    norms <- sqrt(colSums(weighted^2))
    stopifnot(all(norms > 0), all(is.finite(norms)))
    standardized <- sweep(weighted, 2, norms, "/")
    decomp <- svd(standardized, nu = 6, nv = 0)
    rank <- sum(decomp$d > decomp$d[1] * 1e-9)
    condition <- if (rank < 6) Inf else max(decomp$d) / min(decomp$d)
    gram <- crossprod(standardized)
    max_vif <- if (rank < 6) Inf else max(diag(solve(gram)))
    id <- paste(definition_name, scenario_name)
    rank_rows[[id]] <- data.table(definition = definition_name, scenario = scenario_name,
      cities = uniqueN(d$city), firm_years = sum(d$weight), cells = nrow(d),
      rank = rank, columns = 6L, standardized_condition = condition,
      max_vif = max_vif, min_singular_value = min(decomp$d),
      max_fe_mean_error = orth_error)
    lev <- rowSums(decomp$u[, seq_len(rank), drop = FALSE]^2)
    city_leverage <- data.table(city = d$city, leverage = lev)[,
      .(leverage = sum(leverage)), by = city]
    city_leverage <- merge(city_leverage, base_cities[, .(city, city_name)], by = "city")
    city_leverage[, `:=`(share = leverage / sum(leverage),
                         definition = definition_name, scenario = scenario_name)]
    leverage_rows[[id]] <- city_leverage[order(-share)]
    correlation_rows[[id]] <- as.data.table(as.table(gram))[, .(
      definition = definition_name, scenario = scenario_name,
      regressor1 = V1, regressor2 = V2, residual_correlation = N)]
  }
}
export_table("residualized_rank", rbindlist(rank_rows))
export_table("city_treatment_leverage", rbindlist(leverage_rows))
export_table("residualized_correlations", rbindlist(correlation_rows))

# 6. Figures and readable report -----------------------------------------
scatter_data <- rbindlist(list(
  base_cities[, .(city, so2_target, cod_target, view = "All eligible cities")],
  scenario_list$joint_trim_5_each_tail[, .(city, so2_target, cod_target,
                                         view = "5% each-tail joint trim")]))
scatter_data[, view := factor(view, levels = c("All eligible cities",
                                              "5% each-tail joint trim"))]
scatter <- ggplot(scatter_data, aes(so2_target, cod_target)) +
  geom_hline(yintercept = 0, color = "#95a5a6", linewidth = .3) +
  geom_vline(xintercept = 0, color = "#95a5a6", linewidth = .3) +
  geom_point(color = "#1a4f8a", alpha = .65, size = 1.8) +
  facet_wrap(~view, scales = "free") + theme_project() +
  labs(title = "Joint city target support before outcome estimation",
       x = "SO2 target (stored target units)", y = "COD target (stored target units)",
       caption = paste("One point per city; source: Target_11FYP.dta.",
                       "Axis scales differ. Target provenance confirmed by the researcher."))
save_figure(scatter, "joint_target_scatter", height = 5.8)
heat_data <- tables$joint_regime_cities[regime %in%
  c("national_median", "province_median", "quartile_extremes")]
heat_data[, `:=`(so2_bin = factor(so2_bin, levels = c("L", "H")),
                 cod_bin = factor(cod_bin, levels = c("L", "H")),
                 regime_label = factor(regime,
                   levels = c("national_median", "province_median", "quartile_extremes"),
                   labels = c("National median", "Provincial median", "Quartile extremes")))]
heatmap <- ggplot(heat_data, aes(so2_bin, cod_bin, fill = cities)) +
  geom_tile(color = "white", linewidth = 1) +
  geom_text(aes(label = cities), size = 6, color = "#2c3e50") +
  scale_fill_gradient(low = "#f3f6fa", high = "#86afd3") +
  facet_wrap(~regime_label) + theme_project() +
  labs(title = "Cities in the four joint target regimes", x = "SO2 target regime",
       y = "COD target regime", fill = "Cities",
       caption = paste("Median: H > cut; L <= cut.",
                       "Quartiles: L <= p25; H > p75; middle and p75 ties excluded.",
                       sep = "\n"))
save_figure(heatmap, "joint_regime_counts", height = 4.8)
group_plot <- ggplot(tables$industry_group_sample[definition %in% c("I1", "I3")],
                    aes(definition, firm_years / 1000, fill = group)) +
  geom_col(position = "dodge") + scale_fill_manual(values = group_colors) + theme_project() +
  labs(title = "Industry definition changes who enters each comparison",
       x = "Exposure definition: I1 intensity / I3 total emissions",
       y = "Eligible firm-year observations (thousands)",
       caption = "2001-2009; S = SO2-only high, C = COD-only high, B = both high, N = neither high.")
save_figure(group_plot, "industry_group_coverage", height = 5.5)

#' Escape text for self-contained HTML table cells.
#' @param x Vector to escape.
#' @return Escaped character vector.
escape_html <- function(x) {
  x <- gsub("&", "&amp;", as.character(x), fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  gsub(">", "&gt;", x, fixed = TRUE)
}

#' Render a small data table without external browser dependencies.
#' @param d Data frame to render.
#' @return HTML string.
render_table <- function(d) {
  d <- as.data.frame(d)
  for (j in seq_along(d)) if (is.double(d[[j]])) d[[j]] <- signif(d[[j]], 5)
  header <- paste0("<th>", escape_html(names(d)), "</th>", collapse = "")
  rows <- apply(d, 1, function(row) paste0("<tr><td>",
    paste(escape_html(row), collapse = "</td><td>"), "</td></tr>"))
  paste0("<div class='table'><table><tr>", header, "</tr>",
         paste(rows, collapse = ""), "</table></div>")
}
overview_audit <- copy(tables$sample_audit)[, .(
  Status = fifelse(eligible, "Eligible for diagnostics",
                   fifelse(!complete_targets, "Missing target pair", "Province/city conflict")),
  `Firm-years` = firm_years, `Unique firms` = firms, Cities = cities)]
overview_raw <- tables$target_scenarios[scenario == "raw"]
geography_followup <- if (nrow(tables$geography_conflicts)) {
  "<li>Repair county-to-prefecture harmonization for quarantined records before estimation.</li>"
} else {
  paste0("<li>No province/city conflicts remain. The former-Liuzhou county correction is ",
         "documented in <a href='../../quality_reports/geography_liuzhou_correction.md'>",
         "the geography audit</a>; the researcher deferred the wider historical mapping audit.</li>")
}
html <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>Joint environmental target design diagnostics</title><style>",
  "body{font:16px/1.55 system-ui;margin:40px auto;max-width:1100px;color:#243444;}",
  "h1,h2{color:#1a4f8a} .table{overflow:auto} table{border-collapse:collapse;font-size:13px}",
  "td,th{padding:7px 10px;border-bottom:1px solid #ddd;text-align:left}img{width:100%}",
  "aside{border-left:4px solid #c0392b;padding:12px 20px;background:#faf6f4}",
  "a{color:#1a4f8a}li{margin:8px 0}</style><body>",
  "<h1>Two targets, four industry groups</h1>",
  "<p>Design diagnostics · 21 October 2026 · existing 2001–2009 panel · no outcome estimation.</p>",
  paste0("<p><b>", overview_raw$cities, " eligible cities · ",
         format(overview_raw$firm_years, big.mark = ",", scientific = FALSE),
         " firm-year observations · 30 manufacturing industries</b></p>"),
  "<aside><b>Descriptive support is not causal identification.</b> Full rank does not establish",
  "parallel trends, exogenous targets, no spillovers, or sufficient precision.</aside>",
  "<h2>1. Input audit</h2>", render_table(overview_audit),
  "<p>Eligibility requires both finite targets, a known industry, and agreement between panel",
  "province and the province prefix of the target city code. Geography conflicts are quarantined",
  "for diagnostics, not silently corrected. This does not validate all within-province city mappings.",
  "Raw files are unchanged. See geography_conflicts.csv. Unique-firm and unique-city counts",
  "are not additive across categories, groups or years.</p>",
  "<h2>2. City-level joint support</h2>",
  "<p>Each eligible city receives one vote. Target quantiles use R type 7. Negative targets",
  "are retained in the raw baseline; flooring, winsorization and trimming are diagnostic variants,",
  "not selected specifications. A 5% trim means 5% at EACH tail, with ties retained at bounds.</p>",
  render_table(tables$target_scenarios),
  "<img src='figures/joint_target_scatter.png' alt='Joint target scatterplots'>",
  "<img src='figures/joint_regime_counts.png' alt='City counts in joint target regimes'>",
  "<p>Provincial medians are based on eligible cities only. H is strictly above the median.",
  "Quartile extremes require BOTH targets to lie in their respective lower/upper tails.",
  "Sign-bin boundaries 0, 10, 20 are descriptive, not documented policy thresholds.</p>",
  "<h2>3. Industry-definition crosswalk</h2>",
  "<p>I1 and I3 preserve the stored 2005 intensity and total-emissions top quartiles.",
  "Recomputed type-2 quartiles agree exactly; each industry receives one vote.",
  "Other cuts use type 2 and strict greater-than thresholds. N means neither HIGH, not unpolluted.</p>",
  render_table(tables$industry_groups[definition %in% c("I1", "I3")]),
  "<h3>Industries changing group</h3>",
  render_table(tables$industry_I1_I3_changes[, .(cic2, cic2_name, I1, I3)]),
  "<details><summary>Show all 30 industries and quantitative definitions</summary>",
  render_table(crosswalk[, .(cic2, cic2_name, I1, I3, intensity_median,
                             intensity_tercile, total_median, total_tercile)]), "</details>",
  "<img src='figures/industry_group_coverage.png' alt='Industry-group observation counts'>",
  "<p>The legacy regulatory list is explicitly UNVERIFIED. The separate 2007 policy-mention",
  "columns do not define clean controls: they postdate onset and use broad or partial sector mappings.</p>",
  "<p>Industry assignment here is the observed annual industry, as in the current panel.",
  "The emission classification is pre-policy, but firms can change industry. Before causal estimation,",
  "freeze firms' industry/location using an explicit pre-policy rule and handle post-policy entrants.</p>",
  render_table(tables$firm_assignment_switches),
  "<h3>Composition of conventional one-target comparisons</h3>",
  render_table(tables$broad_single_target_comparisons[definition %in% c("I1", "I3")]),
  "<p>Shares are firm-year-weighted. Exposure overlap is not itself proof of estimation bias.</p>",
  "<h3>Do the comparison groups coexist within the same cities?</h3>",
  render_table(tables$city_common_group_summary),
  "<p>All four groups must have at least one observation in each period, or each year, as labelled.",
  "These are diagnostics, not additional sample filters.</p>",
  "<h2>4. Residualized treatment rank</h2>",
  render_table(tables$residualized_rank[, .(definition, scenario, cities, rank,
                                           standardized_condition, max_vif)]),
  "<p>Six columns: each target × Post × S/C/B, with N omitted. Absorb city-year, industry-year",
  "and city-industry fixed effects, using firm-year cell weights. This checks this FE design,",
  "not firm fixed effects. Condition numbers use unit-length residualized columns.",
  "Leverage is for treatment columns only; see city_treatment_leverage.csv.</p>",
  "<h3>Largest treatment-leverage shares: I1, raw targets</h3>",
  render_table(tables$city_treatment_leverage[definition == "I1" & scenario == "raw"][1:5]),
  "<h2>5. Reproduction specifications and unresolved inputs</h2>",
  "<p><a href='../../quality_reports/lit_review_joint_target_replication.md'>Literature specification memo</a></p>",
  "<ul><li>Target provenance accepted: researcher confirms official websites and information-disclosure requests.",
  "Report stored target units and disclose any later transformations.</li>",
  geography_followup,
  "<li>Verify the original 2005 industry statistical source and retrieve paper-specific exposure years.</li>",
  "<li>Inspect joint cell coverage and leverage before freezing the primary comparison.</li></ul>",
  "<p><a href='tables/industry_crosswalk.csv'>Full industry crosswalk</a> · ",
  "<a href='tables/regime_industry_support.csv'>Target-regime × industry support</a> · ",
  "<a href='tables/city_target_audit.csv'>City audit</a></p></body></html>")
writeLines(html, file.path(out_dir, "overview.html"), useBytes = TRUE)
saveRDS(list(tables = tables, scenarios = scenario_list, industry_crosswalk = crosswalk,
             session_info = sessionInfo(), run_date = Sys.Date()),
        file.path(out_dir, "diagnostics.rds"))
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
# Core accounting identities: group partitions and city regime counts must reconcile.
stopifnot(all(tables$industry_group_sample[, sum(firm_years), by = definition]$V1 ==
                nrow(eligible_panel)),
          sum(tables$joint_regime_cities[regime == "national_median"]$cities) ==
                nrow(base_cities),
          sum(tables$sample_audit$firm_years) == nrow(panel))
message("Joint design diagnostics completed: ", out_dir)
