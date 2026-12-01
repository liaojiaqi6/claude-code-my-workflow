# Self-contained HTML and figures for the Fan et al. (2025) joint-target comparison
# Usage: Rscript scripts/R/fan_cje_2025_joint_report.R <replication directory>

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(ggplot2)
library(htmltools)

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
run_dir <- normalizePath(args[1L], winslash = "/", mustWork = TRUE)
out_dir <- file.path(run_dir, "joint")
verified <- fread(file.path(out_dir, "benchmark_checks.csv"))
d1 <- fread(file.path(out_dir, "appendix_d1_verification.csv"))
stopifnot(identical(verified$benchmark, c("Table 1(4)", "Figure 2", "Appendix Table D1")),
          all(verified$status == "Passed"), identical(d1$column, 1:4), all(d1$match))
payload <- readRDS(file.path(out_dir, "estimates.rds"))
results <- payload$results
flow <- results$sample_flow
design <- results$design
changes <- results$static_changes
events <- results$event_study
leads <- results$lead_tests
decomposition <- results$decomposition

outcome_labels <- c(cod = "Log COD", so2 = "Log SO₂", output = "Log output")
target_labels <- c(COD = "COD", SO2 = "SO₂")
format_count <- function(x) formatC(x, format = "d", big.mark = ",")
format_coefficient <- function(x) sprintf("%.4f", x)
format_p <- function(x) ifelse(x < 0.0001, sprintf("%.2e", x), sprintf("%.4f", x))

# The native view uses all COD and output rows and the verified D1 rows for SO₂.
native_rows <- function(data) data[(sample == "full" & outcome != "so2") | outcome == "so2"]
native_changes <- native_rows(changes[outcome != "intensity"])
shared_changes <- changes[sample == "common" & outcome != "intensity"]
native_leads <- native_rows(leads)
shared_leads <- leads[sample == "common"]

render_event_study <- function(data, filename) {
  frame <- copy(data)
  frame[, outcome := factor(outcome, levels = names(outcome_labels))]
  frame[, target := factor(target, levels = names(target_labels))]
  frame[, specification := factor(ifelse(model == "joint", "Joint", "Single target"),
                                  levels = c("Single target", "Joint"))]
  plot <- ggplot(frame, aes(year, estimate, colour = specification, group = specification)) +
    geom_hline(yintercept = 0, colour = "#95a5a6", linewidth = 0.35) +
    geom_vline(xintercept = 2005.5, colour = "#95a5a6", linetype = "dashed", linewidth = 0.35) +
    geom_linerange(aes(ymin = lower, ymax = upper), position = position_dodge(width = 0.23),
                   linewidth = 0.4, alpha = 0.65) +
    geom_line(aes(linetype = specification), linewidth = 0.55) +
    geom_point(aes(shape = specification), size = 1.55, position = position_dodge(width = 0.23)) +
    facet_grid(outcome ~ target, scales = "free_y", labeller = labeller(
      outcome = as_labeller(c(cod = "Log~COD", so2 = "Log~SO[2]", output = "Log~output"), label_parsed),
      target = as_labeller(c(COD = "COD~target", SO2 = "SO[2]~target"), label_parsed)
    )) +
    scale_colour_manual(values = c("Single target" = "#c0392b", "Joint" = "#1a4f8a")) +
    scale_x_continuous(breaks = c(2001, 2003, 2005, 2007, 2009, 2010)) +
    labs(x = "Year", y = "Log points per 10,000 tonnes of the city target",
         linetype = NULL, colour = NULL, shape = NULL) +
    theme_minimal(base_size = 11) +
    theme(
      axis.title = element_text(colour = "#2c3e50"), axis.text = element_text(colour = "#2c3e50"),
      strip.text = element_text(face = "bold", colour = "#2c3e50"),
      legend.position = "bottom", panel.grid.minor = element_blank(),
      panel.grid.major.x = element_blank(), panel.spacing = grid::unit(1, "lines")
    )
  png <- file.path(out_dir, paste0(filename, ".png"))
  ggsave(png, plot, width = 9.5, height = 6.6, dpi = 160, bg = "white", type = "cairo")
  ggsave(file.path(out_dir, paste0(filename, ".pdf")), plot,
         device = cairo_pdf, width = 9.5, height = 6.6, bg = "white")
  png
}

native_png <- render_event_study(native_rows(events), "event_study_by_outcome")
shared_png <- render_event_study(events[sample == "common"], "event_study_shared_rows")

html_table <- function(data, left_columns = 1L) {
  header <- tags$tr(lapply(seq_along(data), function(col) {
    tags$th(names(data)[col], scope = "col", class = if (col %in% left_columns) "left" else NULL)
  }))
  rows <- lapply(seq_len(nrow(data)), function(row) {
    tags$tr(lapply(seq_along(data), function(col) {
      tags$td(data[[col]][row], class = if (col %in% left_columns) "left" else NULL)
    }))
  })
  tags$div(class = "table-wrap", tags$table(tags$thead(header), tags$tbody(rows)))
}

static_table <- function(data) {
  frame <- data[order(match(outcome, names(outcome_labels)), target)]
  html_table(frame[, .(
    Outcome = outcome_labels[outcome], Target = target_labels[target],
    `Single target (SE)` = sprintf("%.4f (%.4f)", single, single_se),
    `Joint (SE)` = sprintf("%.4f (%.4f)", joint, joint_se),
    `Change [95% CI]` = sprintf("%.4f [%.4f, %.4f]", change, change_lower, change_upper),
    `Joint p` = format_p(joint_p), `Firm-years` = format_count(firm_years)
  )], left_columns = 1:2)
}

lead_table <- function(data) {
  frame <- copy(data)
  frame[, test := ifelse(model == "joint", paste("joint", target, sep = "_"), model)]
  wide <- dcast(frame, outcome ~ test, value.var = "p_value")
  wide <- wide[match(names(outcome_labels), outcome)]
  html_table(wide[, .(
    Outcome = outcome_labels[outcome],
    `COD-only leads` = format_p(cod_only), `SO₂-only leads` = format_p(so2_only),
    `Joint COD leads` = format_p(joint_COD), `Joint SO₂ leads` = format_p(joint_SO2),
    `All joint leads` = format_p(joint_both)
  )])
}

table_d1 <- d1[, .(
  Column = sprintf("(%d)", column),
  `Additional fixed effects` = c("None", "Region × year", "Industry × year", "Both"),
  `Published coefficient (SE)` = sprintf("%.3f%s (%.3f)", published_estimate, published_stars, published_se),
  `Reproduced coefficient (SE)` = sprintf("%.6f (%.6f)", estimate, se),
  `Firm-years` = format_count(firm_years), `Published adjusted R²` = sprintf("%.3f", published_r2),
  `Reproduced adjusted R²` = sprintf("%.6f", adjusted_r2)
)]
table_samples <- flow[, .(
  Sample = c("COD and output coverage", "Shared across all outcomes"),
  `Complete firm-years` = format_count(complete_rows),
  `FE singleton drops` = format_count(singletons),
  `Estimation firm-years` = format_count(firm_years),
  Firms = format_count(firms), Cities = format_count(cities)
)]
decomp <- decomposition[target == "COD" & model != "so2_only"]
decomp[, sample_label := ifelse(sample == "full", "COD and output coverage", "Shared across all outcomes")]
decomp[, model_label := ifelse(model == "joint", "Joint", "COD only")]
table_decomp <- decomp[order(match(sample, c("full", "common")), model), .(
  Sample = sample_label, Model = model_label, `Log COD` = format_coefficient(cod),
  `Log output` = format_coefficient(output), `Log COD / output` = format_coefficient(intensity),
  `Output share` = sprintf("%.1f%%", 100 * output_share)
)]

cod_change <- native_changes[outcome == "cod" & target == "COD"]
so2_change <- native_changes[outcome == "so2" & target == "SO2"]
output_change <- native_changes[outcome == "output" & target == "COD"]
joint_output <- native_changes[outcome == "output" & target == "SO2"]
joint_so2_cod <- native_changes[outcome == "so2" & target == "COD"]
native_joint_leads <- native_leads[model == "joint" & target == "both"]
shared_joint_leads <- shared_leads[model == "joint" & target == "both"]
stopifnot(nrow(native_changes) == 6L, nrow(shared_changes) == 6L)

figure_tag <- function(path, alt, caption) {
  tags$figure(
    tags$img(src = base64enc::dataURI(file = path, mime = "image/png"), alt = alt),
    tags$figcaption(caption)
  )
}

article <- "https://doi.org/10.1111/caje.12756"
package <- "https://doi.org/10.5683/SP3/KLJJDZ"
targets <- "https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml"
title <- "Fan et al. (2025) single-target and joint estimates"
html <- tags$html(lang = "en", tags$head(
  tags$meta(charset = "utf-8"),
  tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
  tags$title(title),
  tags$style(HTML(paste0(
    "body{margin:0;background:#f1f4f6;color:#192b3b;font:16px/1.55 system-ui,sans-serif}",
    "main{max-width:1110px;margin:1.8rem auto;padding:clamp(1rem,3vw,2.5rem);background:white}",
    "h1,h2,h3{line-height:1.2;color:#153e60}h1{font-size:clamp(1.8rem,4vw,2.65rem);margin:0}",
    "h2{margin-bottom:.7rem}section{margin-top:2.25rem}p{max-width:90ch}h3{margin-top:1.4rem}",
    "a{color:#174c73;text-underline-offset:3px}summary{cursor:pointer;font-weight:600}",
    "a:focus-visible,summary:focus-visible{outline:2px solid #174c73}",
    ".table-wrap{overflow:auto}table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}",
    "th,td{text-align:right;padding:.55rem .65rem;border-bottom:1px solid #d7e0e7;white-space:nowrap}",
    "th{background:#eef3f7}th.left,td.left{text-align:left}",
    "figure{margin:1rem 0}img{display:block;width:100%;height:auto}figure.d1 img{max-width:650px}",
    "figcaption,.note{color:#425568;font-size:.92rem}details{margin:.85rem 0}",
    ".intro{border-left:3px solid #1a4f8a;padding:.1rem .9rem;background:#f3f7fb}",
    ".equation{overflow-x:auto;font:1rem Georgia,serif;padding:.6rem;background:#f2f5f7}",
    "@media(max-width:750px){main{margin:0}th,td{padding:.45rem .5rem}}"
  )))
), tags$body(tags$main(
  tags$h1(title),
  tags$div(class = "intro", tags$p(sprintf(
    paste("All four D1 columns match. Adding SO₂ leaves the COD-on-COD estimate close to the published",
          "baseline (%.4f to %.4f). Adding COD moves the SO₂-on-SO₂ estimate from %.4f to %.4f.",
          "The test of all eight joint-model leads rejects at 5%% for each outcome."),
    cod_change$single, cod_change$joint, so2_change$single, so2_change$joint
  ))),
  tags$section(tags$h2("Appendix D1 verification"),
    tags$p("All four columns match the supplied table in coefficient, city-clustered standard error, significance stars and adjusted R² at published precision, with exactly 300,617 observations in each. All columns include firm effects and absorb year variation. Table 1(4) and Figure 2 also passed their published checks."),
    html_table(table_d1, left_columns = 1:2),
    tags$details(tags$summary("Supplied reference table"),
      tags$figure(class = "d1", tags$img(
        src = base64enc::dataURI(file = file.path(out_dir, "appendix_d1_source.png"), mime = "image/png"),
        alt = "Supplied Table D1 showing all four published SO₂ regressions."
      ))
    )
  ),
  tags$section(tags$h2("Estimation samples"),
    html_table(table_samples),
    tags$p("The main COD and output estimates use the authors’ 436,269 deposited firm-years. The SO₂ and all-outcome checks use the same 300,617 rows from D1. Those rows have observed log SO₂ and survive fixed-effect singleton removal. For each comparison every model uses exactly the same rows. Both targets are observed throughout the deposit."),
    tags$details(tags$summary("Regression equations and target units"),
      tags$div(class = "equation", "Yᵢₜ = αᵢ + γⱼₜ + λᵣₜ + β", tags$sub("COD"),
        " R", tags$sub("COD,c"), " × Postₜ + β", tags$sub("SO₂"), " R", tags$sub("SO₂,c"),
        " × Postₜ + εᵢₜ"),
      tags$p("The single-target models retain one target × post interaction. The joint model includes both. Every model uses firm, 4-digit industry × year, and supervision-region × year fixed effects. Post starts in 2006. Standard errors are clustered across 285 cities."),
      tags$p("The targets are the authors’ constructed city reduction amounts, in units of 10,000 tonnes. For most cities the authors allocate province-level reduction amounts using 2005 industry output and emissions weights. In the event study, each target is interacted with the annual indicators and its 2005 coefficient is normalized to zero.",
             tags$a(href = article, "Fan et al., sections 3.1 and 4.1"), " · ",
             tags$a(href = targets, "Official 11th FYP target amounts"))
    )
  ),
  tags$section(tags$h2("Static comparison"),
    static_table(native_changes),
    tags$p(class = "note", "Coefficients are log points per 10,000 tonnes of tighter city reduction targets. Change is joint minus single target. Its 95% interval accounts for the two fits using the same rows by using the omitted-variable projection identity."),
    tags$p(sprintf(
      paste("The COD-target output slope moves from %.4f to %.4f. The SO₂-target output slope is %.4f",
            "in the joint model. For log SO₂, the conditional COD-target slope is %.4f",
            "(p = %s). The lead tests below matter for interpreting these cross-target relationships."),
      output_change$single, output_change$joint, joint_output$joint, joint_so2_cod$joint,
      format_p(joint_so2_cod$joint_p)
    )),
    tags$p(sprintf(
      "The raw targets have a city-level correlation of %.3f. After the fixed effects are removed, the target × post terms have a correlation of %.3f on the full sample and %.3f on the shared rows.",
      design$city_correlation[1], design[sample == "full", within_correlation],
      design[sample == "common", within_correlation]
    )),
    tags$details(tags$summary("Static estimates on the same 300,617 rows for all outcomes"),
      static_table(shared_changes)
    ),
    tags$details(tags$summary("Joint estimates for a one-standard-deviation target increase"),
      tags$p(sprintf(
        "One unweighted city standard deviation is %.0f tonnes for COD and %.0f tonnes for SO₂. The table converts the fitted log changes to percent changes using 100 × (exp(β × target SD) − 1).",
        10000 * design$cod_sd[1], 10000 * design$so2_sd[1]
      )),
      html_table(native_changes[order(match(outcome, names(outcome_labels)), target), .(
        Outcome = outcome_labels[outcome], Target = target_labels[target],
        `Fitted percent change` = sprintf("%.2f%%", sd_percent)
      )], left_columns = 1:2)
    )
  ),
  tags$section(tags$h2("Event studies"),
    figure_tag(native_png,
      "Six event-study panels comparing single-target and joint target coefficients for log COD, log SO₂ and log output.",
      "The reference year is 2005. The dashed vertical line marks the start of the post period. Pointwise intervals use estimate ± 1.96 city-clustered standard errors, as in Figure 2. Each pair uses the same estimation rows."
    ),
    tags$details(tags$summary("Event studies on the same 300,617 rows for all outcomes"),
      figure_tag(shared_png, "Six event-study panels using the 300,617 D1 firm-years in every outcome.",
        "All models use exactly the same firm-years across COD, SO₂ and output.")
    )
  ),
  tags$section(tags$h2("Pre-policy tests"),
    lead_table(native_leads),
    tags$p(class = "note", "Each target-specific test jointly tests the four 2001–2004 leads. The last column tests all eight leads in the joint model. The p-values use city-clustered Wald F tests."),
    tags$p(sprintf(
      "The all-lead tests reject for log COD (p = %s), log SO₂ (p = %s) and log output (p = %s). They also reject for all three when the D1 rows are used across outcomes. The joint estimates distinguish the two target slopes, and the lead results limit the causal interpretation.",
      format_p(native_joint_leads[outcome == "cod", p_value]),
      format_p(native_joint_leads[outcome == "so2", p_value]),
      format_p(native_joint_leads[outcome == "output", p_value])
    )),
    tags$details(tags$summary("Tests on the same 300,617 rows for all outcomes"),
      lead_table(shared_leads)
    )
  ),
  tags$section(tags$h2("COD emissions, output and emissions intensity"),
    html_table(table_decomp, left_columns = 1:2),
    tags$p(sprintf(
      paste("On these rows, log COD equals log output plus log COD per unit of output. The COD-target coefficients add up under each specification.",
            "The output share falls from %.1f%% to %.1f%% on the full sample. These are shares of the fitted COD-target coefficient.",
            "Their causal interpretation depends on the pre-policy evidence."),
      100 * decomp[sample == "full" & model == "cod_only", output_share],
      100 * decomp[sample == "full" & model == "joint", output_share]
    ))
  ),
  tags$section(tags$h2("Sources and replication"),
    tags$p("The published benchmark files use Stata/reghdfe. The comparison uses R/fixest and independently reproduces the original full-fixed-effect COD and SO₂ slopes and the single-target COD event study.",
           tags$a(href = article, "Published article"), " · ", tags$a(href = package, "Borealis release 1.1")),
    tags$p(class = "note", "This file embeds its figures and the supplied D1 excerpt for offline viewing.")
  )
)))
stopifnot(all(native_joint_leads$p_value < 0.05), all(shared_joint_leads$p_value < 0.05))
report_path <- file.path(out_dir, "report.html")
writeLines(enc2utf8(c("<!doctype html>", as.character(html))), report_path, useBytes = TRUE)
message("Report written to ", report_path)
