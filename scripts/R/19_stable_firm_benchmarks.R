# Initial city-target DDD benchmarks after excluding observed industry/city switchers.
# Author: project research workflow / Codex; date: 2026-10-21.
# Inputs: corrected Data/analysis_sample.rds, Data/pollution.dta.
# Outputs: output/stable_firm_benchmarks/ (sample, audits, models, tables, report, figure).
# Run from repository root. Neither the input sample nor legacy results are overwritten.
# Scope/decisions: quality_reports/plans/2026-10-21_stable_firm_first_regressions.md.

# 0. Setup ---------------------------------------------------------------------
library(data.table)
library(haven)
library(fixest)
library(ggplot2)
library(modelsummary)
set.seed(20261021)
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
out_dir <- file.path("output", "stable_firm_benchmarks")
invisible(lapply(file.path(out_dir, c("tables", "models", "figures")), dir.create,
                 recursive = TRUE, showWarnings = FALSE))
input_files <- c("Data/analysis_sample.rds", "Data/pollution.dta")
input_hashes <- tools::md5sum(input_files)
outcomes <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
outcome_labels <- c(lnemp = "Log employment", lnoutput = "Log real output",
                    lnsales = "Log real sales", rprofit = "Real operating profit",
                    rva = "Real value added")
target_scale <- 10
definitions <- c("I1", "I3")
specifications <- list(SO2_only = "d_so2", COD_only = "d_cod",
                       Both_targets = c("d_so2", "d_cod"))
fe_string <- "city^year + cic2^year + city^cic2"
small_sample <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
                    G.adj = TRUE, G.df = "min", t.df = "min")
tables <- list()

#' Save a table and retain it in the reproducibility bundle.
#' @param name Output filename stem.
#' @param value Data-frame-like table without firm identifiers.
#' @return Saved data.table, invisibly.
export_table <- function(name, value) {
  value <- as.data.table(value)
  tables[[name]] <<- copy(value)
  fwrite(value, file.path(out_dir, "tables", paste0(name, ".csv")), bom = TRUE)
  invisible(value)
}

#' Mutually exclusive groups; neither-high does not mean zero exposure.
#' @param so2,cod Logical high-exposure vectors.
#' @return Character vector of group labels.
assign_group <- function(so2, cod) {
  stopifnot(!anyNA(so2), !anyNA(cod))
  fifelse(so2 & cod, "B", fifelse(so2, "S", fifelse(cod, "C", "N")))
}

#' Summarize one nested sample stage.
#' @param d Panel data.table.
#' @param stage Descriptive stage name.
#' @return One-row data.table.
count_stage <- function(d, stage) {
  data.table(stage = stage, firm_years = nrow(d), firms = uniqueN(d$firm_id),
             cities = uniqueN(d$city), industries = uniqueN(d$cic2))
}

# 1. Flag switches BEFORE selecting targets or outcomes -------------------------
message("Building the observed-stayer sample and documenting exclusions.")
raw <- as.data.table(readRDS(input_files[1]))
raw[, source_row := .I]
needed <- c("source_row", "firm_id", "year", "city", "prov", "cic2", "Post",
            "SO2Target", "CODTarget", outcomes)
panel <- raw[, ..needed]
rm(raw)
invisible(gc())
stopifnot(!anyDuplicated(panel[, .(firm_id, year)]),
          !anyNA(panel[, .(firm_id, city, prov, cic2, year)]),
          all(panel$year %in% 2001:2009),
          all(panel$Post == as.integer(panel$year >= 2006)),
          all(panel$prov == panel$city %/% 100L))
switches <- panel[, .(n_industries = uniqueN(cic2), n_cities = uniqueN(city),
                      observed_years = .N, first_year = min(year), last_year = max(year)),
                  by = firm_id]
switches[, `:=`(industry_switch = n_industries > 1L, city_switch = n_cities > 1L)]
switches[, exclusion := fcase(
  industry_switch & city_switch, "Both industry and city",
  industry_switch, "Industry only", city_switch, "City only", default = "No observed switch")]
panel <- merge(panel, switches[, .(firm_id, exclusion)], by = "firm_id", sort = FALSE)
setorder(panel, source_row)
export_table("switcher_attrition", panel[, .(firms = uniqueN(firm_id), firm_years = .N),
                                         by = exclusion])
export_table("observed_year_coverage", switches[, .(firms = .N),
                                               by = .(exclusion, observed_years)])
pollution <- as.data.table(zap_labels(read_dta(input_files[2])))
stopifnot(!anyDuplicated(pollution$cic2), all(pollution$year == 2005))
stayers <- panel[exclusion == "No observed switch"]
eligible <- stayers[is.finite(SO2Target) & is.finite(CODTarget) & cic2 %in% pollution$cic2]
stopifnot(eligible[, all(uniqueN(city) == 1L & uniqueN(cic2) == 1L), by = firm_id]$V1)
flow <- rbindlist(list(count_stage(panel, "Available corrected panel"),
                       count_stage(stayers, "Exclude all observed switching firms"),
                       count_stage(eligible, "Complete target pair and known industry")))
export_table("sample_flow", flow)
export_table("retained_firm_periods", eligible[, .(has_pre = any(year < 2006),
  has_post = any(year >= 2006), observed_years = .N), by = firm_id][,
    .(firms = .N), by = .(has_pre, has_post, observed_years)])
export_table("annual_coverage", eligible[, .(firm_years = .N, firms = uniqueN(firm_id),
                                            cities = uniqueN(city)), by = year][order(year)])
export_table("outcome_year_coverage", rbindlist(lapply(outcomes, function(outcome) {
  eligible[, .(observed_rows = sum(is.finite(get(outcome))),
               missing_rows = sum(!is.finite(get(outcome)))), by = year][, outcome := outcome]
})))

# 2. Fixed industry definitions and signed, untrimmed target interactions --------
industry <- pollution[, .(cic2, cic2_name,
  I1_so2 = as.integer(SO2_output_4 == 4L), I1_cod = as.integer(COD_output_4 == 4L),
  I3_so2 = as.integer(SO2_emis_4 == 4L), I3_cod = as.integer(COD_emis_4 == 4L))]
for (definition in definitions) {
  industry[, (definition) := assign_group(get(paste0(definition, "_so2")) == 1L,
                                          get(paste0(definition, "_cod")) == 1L)]
}
eligible <- merge(eligible, industry, by = "cic2", all.x = TRUE, sort = FALSE)
setorder(eligible, source_row)
stopifnot(nrow(eligible) == flow[3, firm_years], !anyNA(eligible[, .(I1, I3)]))
export_table("industry_definitions", industry)
export_table("group_support", rbindlist(lapply(definitions, function(definition) {
  eligible[, .(firm_years = .N, firms = uniqueN(firm_id), cities = uniqueN(city),
               industries = uniqueN(cic2), pre_rows = sum(Post == 0L),
               post_rows = sum(Post == 1L)), by = .(group = get(definition))][,
    definition := definition]
})))
export_table("city_targets", unique(eligible[, .(city, prov, SO2Target, CODTarget)])[order(city)])
stopifnot(nrow(tables$city_targets) == uniqueN(eligible$city))
saveRDS(eligible, file.path(out_dir, "stayer_sample.rds"))
saveRDS(switches, file.path(out_dir, "firm_switch_flags.rds"))
rm(panel, stayers)
invisible(gc())

# 3. Predeclared common-sample benchmark regressions -----------------------------
# These are broad-exposure models; the both-high industries remain in the sample.
# City clustering reflects the target-assignment level; no province trends or extra controls.
coefficient_rows <- list()
model_rows <- list()
sample_rows <- list()
model_paths <- list()
reference_rows <- list()
for (definition in definitions) {
  eligible[, d_so2 := (SO2Target / target_scale) * Post * get(paste0(definition, "_so2"))]
  eligible[, d_cod := (CODTarget / target_scale) * Post * get(paste0(definition, "_cod"))]
  for (outcome in outcomes) {
    message("Estimating ", definition, ": ", outcome_labels[[outcome]], ".")
    estimation_data <- eligible[is.finite(get(outcome))]
    stopifnot(nrow(estimation_data) > 0L,
              all(is.finite(estimation_data$d_so2)), all(is.finite(estimation_data$d_cod)))
    fits <- list()
    for (specification in names(specifications)) {
      terms <- specifications[[specification]]
      model_id <- paste(definition, outcome, specification, sep = "_")
      formula <- as.formula(paste(outcome, "~", paste(terms, collapse = " + "), "|", fe_string))
      fit <- feols(formula, data = estimation_data, vcov = ~city, ssc = small_sample,
                   fixef.rm = "singletons", fixef.tol = 1e-8, fixef.iter = 10000,
                   nthreads = 4, data.save = FALSE, mem.clean = TRUE, notes = FALSE)
      stopifnot(setequal(names(coef(fit)), terms), is.null(fit$collin.var),
                all(is.finite(coef(fit))), all(is.finite(se(fit))))
      used <- as.integer(obs(fit))
      stopifnot(length(used) == nobs(fit), !anyDuplicated(used))
      used_ids <- estimation_data$source_row[used]
      if (is.null(reference_rows[[outcome]])) reference_rows[[outcome]] <- used_ids
      stopifnot(identical(used_ids, reference_rows[[outcome]]))
      estimates <- as.data.table(coeftable(fit), keep.rownames = "term")
      setnames(estimates, c("term", "estimate", "std_error", "statistic", "p_value"))
      intervals <- confint(fit, level = 0.95)
      estimates[, `:=`(conf_low = intervals[term, 1], conf_high = intervals[term, 2],
                       definition = definition, outcome = outcome,
                       specification = specification, model_id = model_id)]
      stopifnot(all(is.finite(estimates$conf_low)), all(is.finite(estimates$conf_high)))
      coefficient_rows[[model_id]] <- estimates
      actual <- estimation_data[used]
      model_rows[[model_id]] <- data.table(
        model_id = model_id, definition = definition, outcome = outcome,
        specification = specification, nobs = nobs(fit), firms = uniqueN(actual$firm_id),
        cities = uniqueN(actual$city), industries = uniqueN(actual$cic2),
        first_year = min(actual$year), last_year = max(actual$year),
        pre_rows = sum(actual$Post == 0L), post_rows = sum(actual$Post == 1L),
        nonfinite_outcome_rows = nrow(eligible) - nrow(estimation_data),
        singleton_rows_removed = nrow(estimation_data) - nobs(fit),
        within_r2 = as.numeric(fitstat(fit, "wr2")$wr2)
      )
      sample_rows[[model_id]] <- used_ids
      model_path <- file.path(out_dir, "models", paste0(model_id, ".rds"))
      saveRDS(fit, model_path)
      model_paths[[model_id]] <- model_path
      fits[[specification]] <- fit
    }
    # The model objects use the same cluster-adjusted inference as the CSV extraction.
    table_notes <- c(
      "Broad exposure includes both-high industries. No observed industry/city switchers.",
      "Signed raw targets, no trimming. Coefficients per 10 stored target units.",
      "City-year, industry-year, city-industry FE; city-clustered standard errors.",
      "Identical outcome-specific sample across models and I1/I3; FE singletons removed.",
      paste("Observed estimation years:", paste(sort(unique(actual$year)), collapse = ", "))
    )
    for (extension in c("html", "tex")) {
      modelsummary(fits, coef_map = c(d_so2 = "SO2 target x Post x SO2-high",
                                      d_cod = "COD target x Post x COD-high"),
                    estimate = "{estimate}", statistic = "({std.error})", stars = FALSE,
                    fmt = 4, gof_map = c("nobs", "r2.within"), notes = table_notes,
                    title = paste(definition, outcome_labels[[outcome]], "- initial benchmark"),
                    output = file.path(out_dir, "tables", paste0(definition, "_", outcome,
                                                                 ".", extension)))
    }
    rm(fits, fit, actual, estimation_data)
    invisible(gc())
  }
}
coefficients <- rbindlist(coefficient_rows)
models <- rbindlist(model_rows)
stopifnot(nrow(models) == length(definitions) * length(outcomes) * length(specifications),
          models[, all(uniqueN(nobs) == 1L), by = outcome]$V1)
export_table("coefficients", coefficients)
export_table("model_samples", models)
single <- coefficients[(specification == "SO2_only" & term == "d_so2") |
                       (specification == "COD_only" & term == "d_cod"),
                       .(definition, outcome, term, single_estimate = estimate,
                         single_se = std_error, single_p = p_value)]
joint <- coefficients[specification == "Both_targets",
                       .(definition, outcome, term, joint_estimate = estimate,
                         joint_se = std_error, joint_p = p_value)]
comparison <- merge(single, joint, by = c("definition", "outcome", "term"))
comparison[, coefficient_change := joint_estimate - single_estimate]
export_table("single_vs_joint", comparison)
saveRDS(list(source_file = input_files[1], source_md5 = input_hashes[1],
             sample_rows = sample_rows), file.path(out_dir, "estimation_samples.rds"))

# 4. Figure and plain-language report -------------------------------------------
plot_data <- copy(coefficients)
plot_data[, model := fifelse(specification == "Both_targets", "Both targets", "Single target")]
plot_data[, pollutant := fifelse(term == "d_so2", "SO2 exposure", "COD exposure")]
plot_data[, panel := factor(paste(outcome_labels[outcome], pollutant, sep = " | "),
  levels = as.vector(t(outer(unname(outcome_labels), c("SO2 exposure", "COD exposure"),
                            paste, sep = " | "))))]
plot <- ggplot(plot_data, aes(x = estimate, y = definition, color = model)) +
  geom_vline(xintercept = 0, linetype = "dashed", color = "#95a5a6") +
  geom_errorbar(aes(xmin = conf_low, xmax = conf_high), orientation = "y",
                width = 0.15, position = position_dodge(width = 0.4)) +
  geom_point(position = position_dodge(width = 0.4), size = 2.5) +
  facet_wrap(~panel, ncol = 2, scales = "free_x") +
  scale_color_manual(values = c("Single target" = "#1a4f8a", "Both targets" = "#c0392b")) +
  labs(title = "Does including the other target change the broad-exposure estimate?",
       x = "Coefficient per 10 stored target units (95% confidence interval)", y = NULL,
       caption = "Observed stayers; city-clustered inference. Initial benchmarks, not clean causal effects.") +
  theme_minimal(base_size = 14) +
  theme(legend.position = "bottom", legend.title = element_blank(),
        panel.grid.minor = element_blank(), plot.title = element_text(color = "#2c3e50"),
        strip.text = element_text(face = "bold", size = 11))
for (extension in c("png", "pdf")) {
  ggsave(file.path(out_dir, "figures", paste0("single_vs_joint.", extension)), plot,
         width = 14, height = 13, dpi = 160, bg = "transparent")
}
saveRDS(plot, file.path(out_dir, "figures", "single_vs_joint.rds"))

#' Escape plain text for HTML cells.
#' @param value Character vector.
#' @return Escaped character vector.
escape_html <- function(value) {
  value <- gsub("&", "&amp;", as.character(value), fixed = TRUE)
  value <- gsub("<", "&lt;", value, fixed = TRUE)
  gsub(">", "&gt;", value, fixed = TRUE)
}

#' Render a small diagnostic table without adding a report dependency.
#' @param value Data frame to render.
#' @return HTML string.
render_table <- function(value) {
  header <- paste0("<th>", escape_html(names(value)), "</th>", collapse = "")
  rows <- apply(as.data.frame(value), 1, function(row) {
    paste0("<tr>", paste0("<td>", escape_html(row), "</td>", collapse = ""), "</tr>")
  })
  paste0("<table><tr>", header, "</tr>", paste(rows, collapse = ""), "</table>")
}
table_links <- unlist(lapply(definitions, function(definition) {
  paste0("<li><a href='tables/", definition, "_", outcomes, ".html'>", definition,
         " - ", unname(outcome_labels), "</a></li>")
}))
report <- c("<!doctype html><html lang='en'><meta charset='utf-8'>",
  "<title>First regressions: observed-stayer sample</title><style>",
  "body{font:16px/1.55 system-ui;max-width:1150px;margin:40px auto;color:#243444}",
  "h1,h2{color:#1a4f8a}table{border-collapse:collapse;font-size:14px}",
  "td,th{padding:8px;border-bottom:1px solid #ddd;text-align:left}img{max-width:100%}",
  "aside{border-left:4px solid #c0392b;background:#faf6f4;padding:15px}a{color:#1a4f8a}",
  "</style><body><h1>First regressions: exclude observed switchers</h1>",
  "<p>21 October 2026. Five outcomes, two industry definitions, three models: 30 regressions.</p>",
  "<aside>Initial city-target adaptations, not faithful paper replications or established clean effects.",
  "Dropping firms based on full-period switching can select on post-policy behavior.",
  "Pre-policy frozen assignment and event studies are later steps.</aside>",
  "<h2>Decisions for this pass</h2><ul>",
  "<li>Wider historical-geography audit deferred; retain the verified Liuzhou/Laibin correction.</li>",
  "<li>Researcher confirms official-website and information-disclosure target provenance.</li>",
  "<li>Drop a firm's entire observed history for any two-digit industry or harmonized-city change,",
  "flagged before target/outcome exclusions. Within-city moves are not measured.</li>",
  "<li>Unbalanced 2001-2009 cleaned panel; Post starts 2006. No firm fixed effects.</li>",
  "<li>No additional survival/balancing filter here, but upstream cleaning already selects firms",
  "observed by 2004 and through at least 2007, then requires at least four observations",
  "and no gaps within their observed span.",
  "This inherited survivor selection means the sample does not represent unrestricted entry/exit.</li>",
  "<li>Signed raw targets; no trimming, winsorizing, flooring, bins or province trends.</li></ul>",
  "<h2>Sample accounting</h2>", render_table(tables$switcher_attrition),
  render_table(tables$sample_flow),
  "<p>Switches are observable only within the available analysis panel. A one-year firm has",
  "no observed switch but is not proven geographically or industrially stable.</p>",
  "<h2>What is being compared?</h2>",
  "<p>SO2: target x Post x SO2-high (S+B versus C+N). COD: target x Post x COD-high",
  "(C+B versus S+N). The joint benchmark includes both terms on the identical sample.",
  "It does not separate exclusive from both-high responses, or use N as the sole reference.</p>",
  "<p>City-year, industry-year and city-industry fixed effects; city-clustered standard errors",
  "with fixest finite-sample adjustments. FE singletons removed identically across models.",
  "Each coefficient represents a 10-unit change on the stored target scale, not an assumed unit.</p>",
  "<h2>Coefficient comparison</h2><img src='figures/single_vs_joint.png' alt='Single versus joint estimates'>",
  "<p>A coefficient change is a conditional-association comparison, not proof of omitted-target",
  "bias. No result has been selected based on statistical significance or pretrend tests.</p>",
  "<h2>Regression tables</h2><ul>", table_links, "</ul>",
  "<h2>Actual estimation samples</h2>",
  render_table(models[definition == "I1" & specification == "Both_targets",
    .(outcome, nobs, firms, cities, first_year, last_year,
      nonfinite_outcome_rows, singleton_rows_removed)]),
  "<p>Value added is unavailable for 2008-2009 in this dataset; its post-policy estimates",
  "therefore cover 2006-2007 only. The other outcomes include 2006-2009.</p>",
  "<p>Sample membership is verified identical across all six models for each outcome.",
  "Fitted objects, coefficient CSVs and exact row membership are saved locally.</p>",
  "<h2>Next step</h2><p>Inspect these benchmarks, then change the industry comparison one",
  "component at a time and estimate the full six-term joint model. Later freeze industry/location",
  "at pre-policy values instead of conditioning on full-period stayers.</p></body></html>")
writeLines(report, file.path(out_dir, "overview.html"), useBytes = TRUE)
stopifnot(identical(input_hashes, tools::md5sum(input_files)))
saveRDS(list(tables = tables, model_paths = model_paths, outcomes = outcomes,
             definitions = definitions, specifications = specifications, target_scale = target_scale,
             fixed_effects = fe_string, clustering = "city", ssc = small_sample,
             target_provenance = "Researcher-confirmed official websites/information disclosure",
             deferred = c("Wider historical geography", "Pre-policy frozen assignment"),
             input_hashes = input_hashes, session_info = sessionInfo()),
        file.path(out_dir, "results.rds"))
writeLines(capture.output(sessionInfo()), file.path(out_dir, "session_info.txt"))
message("Completed the 30 predeclared benchmark regressions: ", out_dir)
