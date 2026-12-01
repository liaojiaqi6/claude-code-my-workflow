# Render a standalone HTML report from verified aggregate benchmark outputs.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(ggplot2)
library(htmltools)

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
run_dir <- normalizePath(args[1L], winslash = "/", mustWork = TRUE)
benchmarks <- file.path(run_dir, "benchmarks")
checks <- fread(file.path(benchmarks, "benchmark_checks.csv"))
summary <- fread(file.path(benchmarks, "table1_col4.csv"))
table1 <- fread(file.path(benchmarks, "table1_comparison.csv"))
figure2 <- fread(file.path(benchmarks, "figure2_comparison.csv"))
lead_test <- fread(file.path(benchmarks, "figure2_lead_test.csv"))
appendix_d1 <- fread(file.path(benchmarks, "appendix_table_d1.csv"))
coverage <- fread(file.path(benchmarks, "deposited_panel_coverage.csv"))
stopifnot(
  identical(checks$benchmark, c("Table 1(4)", "Figure 2", "Appendix Table D1")),
  all(checks[benchmark %in% c("Table 1(4)", "Figure 2"), status] == "Passed"),
  checks[benchmark == "Appendix Table D1", status] == "Awaiting published table",
  nrow(summary) == 1L, nrow(lead_test) == 1L, identical(figure2$year, 2001:2010),
  identical(appendix_d1$column, 1:4)
)

figure <- ggplot(figure2, aes(year, estimate)) +
  geom_hline(yintercept = 0, colour = "#4F5D6B", linewidth = 0.4) +
  geom_vline(xintercept = 2005, colour = "#697788", linetype = "dotted", linewidth = 0.6) +
  geom_line(aes(y = lower), colour = "#306181", linetype = "dashed", linewidth = 0.45) +
  geom_line(aes(y = upper), colour = "#306181", linetype = "dashed", linewidth = 0.45) +
  geom_line(colour = "#153E60", linewidth = 0.65) +
  geom_point(colour = "#153E60", size = 2) +
  scale_x_continuous(breaks = 2001:2010) +
  labs(x = "Year", y = "COD target × year coefficient") +
  theme_minimal(base_size = 11) +
  theme(panel.grid.minor = element_blank(), panel.grid.major.x = element_blank(),
        plot.margin = margin(8, 12, 8, 6))
figure_path <- file.path(run_dir, "figure2_reproduced.png")
ggsave(figure_path, figure, width = 7.3, height = 4, dpi = 180, bg = "white", type = "cairo")
ggsave(file.path(run_dir, "figure2_reproduced.pdf"), figure,
       device = cairo_pdf, width = 7.3, height = 4, bg = "white")

html_table <- function(data) {
  tags$div(class = "scroll", tags$table(
    tags$thead(tags$tr(lapply(names(data), tags$th, scope = "col"))),
    tags$tbody(lapply(seq_len(nrow(data)), function(row) {
      tags$tr(lapply(data, function(column) tags$td(column[[row]])))
    }))
  ))
}

count <- function(x) formatC(x, format = "d", big.mark = ",")
display_table1 <- data.table(
  Quantity = table1$quantity,
  Published = c(sprintf("%.3f", table1$published[1:2]),
                count(table1$published[3]), sprintf("%.3f", table1$published[4])),
  Reproduced = c(sprintf("%.6f", table1$reproduced[1:2]),
                 count(table1$reproduced[3]), sprintf("%.6f", table1$reproduced[4]))
)
display_intervals <- figure2[, .(
  Year = as.character(year), Estimate = sprintf("%.5f", estimate), SE = sprintf("%.5f", se),
  `95% lower` = sprintf("%.5f", lower), `95% upper` = sprintf("%.5f", upper)
)]
display_appendix <- appendix_d1[, .(
  Column = sprintf("(%d)", column),
  `Additional fixed effects` = c("None", "Region × year", "Industry × year", "Industry × year and region × year"),
  Estimate = sprintf("%.6f", estimate), SE = sprintf("%.6f", se),
  `p-value` = format.pval(p_value, digits = 3, eps = 0.0001),
  `Firm-years` = count(firm_years), `Adjusted R²` = sprintf("%.6f", adjusted_r2)
)]

article <- "https://static1.squarespace.com/static/616f4c4bb65cb40907fd0083/t/67bbbe7faab87263af3a8311/1740357250830/Going%2BGreen%2BChina%2BCJE25.pdf"
appendix <- "https://onlinelibrary.wiley.com/doi/full/10.1111/caje.12756#support-information-section"
deposit <- "https://doi.org/10.5683/SP3/KLJJDZ"
title <- "Fan et al. (2025) replication"
html <- tags$html(lang = "en", tags$head(
  tags$meta(charset = "utf-8"),
  tags$meta(name = "viewport", content = "width=device-width, initial-scale=1"),
  tags$title(title),
  tags$style(HTML(paste0(
    "body{margin:0;background:#f4f6f8;color:#192b3b;font:16px/1.55 system-ui,sans-serif}",
    "main{max-width:950px;margin:2rem auto;padding:clamp(1rem,3vw,2.75rem);background:white}",
    "h1,h2{line-height:1.2;color:#153e60}h1{font-size:clamp(1.8rem,4vw,2.6rem);margin-top:0}",
    "section{margin-top:2rem}h2{margin-bottom:.6rem}p{max-width:80ch}",
    "a{color:#174c73;text-underline-offset:3px}a:focus-visible,summary:focus-visible{outline:2px solid #174c73}",
    ".scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}",
    "th,td{text-align:right;padding:.6rem .8rem;border-bottom:1px solid #d7e0e7;white-space:nowrap}",
    "th:first-child,td:first-child{text-align:left}th{background:#eef3f7}",
    "figure{margin:1rem 0}img{display:block;width:100%;max-width:850px;height:auto}",
    "figcaption,.note{color:#425568;font-size:.92rem}details{margin:.8rem 0}summary{cursor:pointer}",
    ".pending{border-left:4px solid #9a681e;padding:.8rem 1rem;background:#fbf6eb}",
    ".pending p{margin:.35rem 0}",
    "@media(max-width:700px){main{margin:0}th,td{padding:.45rem .6rem}}"
  )))
), tags$body(tags$main(
  tags$h1(title),
  tags$p("Table 1(4) and Figure 2 match the published COD results using the authors’ prepared panel. All four D1 columns were rerun and are awaiting a check against the published supplement.",
         tags$a(href = article, "Published article")),
  tags$section(tags$h2("Table 1(4) · COD emissions"),
    html_table(display_table1),
    tags$p(sprintf(
      "A 10,000-tonne higher city COD reduction target is associated with %.3f log points in firm COD emissions from 2006 onward, or %.1f%% lower on the fitted multiplicative scale.",
      summary$estimate, 100 * (1 - exp(summary$estimate))
    )),
    tags$p(class = "note", sprintf(
      "%s firms and %s cities. The regression used all deposited firm-years. No fixed-effect singletons were dropped.",
      count(summary$firms), count(summary$cities)
    )),
    tags$details(tags$summary("Specification and sample"),
      tags$p(paste(
        "The outcome is log COD emissions. The coefficient multiplies the authors’ absolute city COD reduction target by an indicator for 2006–2010.",
        "Firm, 4-digit industry × year, and environmental supervision region × year fixed effects are absorbed, with standard errors clustered by city.",
        "City targets are constant within firms in the deposited data, and the post indicator is absorbed by the year effects."
      )),
      tags$p("Stata 16/reghdfe reproduces the paper’s estimates. R/fixest independently agrees to published precision.",
             tags$a(href = deposit, "Borealis replication files"))
    )
  ),
  tags$section(tags$h2("Figure 2 · COD event study"),
    tags$figure(
      tags$img(src = base64enc::dataURI(file = figure_path, mime = "image/png"),
               alt = "COD event study from 2001 to 2010. The 2005 estimate is zero. Estimates turn negative in 2006 and the 95 percent intervals exclude zero from 2007 through 2010."),
      tags$figcaption("Dashed curves show pointwise 95% intervals computed as the coefficient ± 1.96 city-clustered standard errors. The dotted vertical line marks the reference year, 2005.")
    ),
    tags$p(sprintf(
      "The largest difference from the digitized published graph is %.6f across points and interval endpoints. In this replication, the joint test of the four 2001–2004 leads gives F(%d, %d) = %.3f and p = %.3f.",
      max(figure2$discrepancy), lead_test$numerator_df, lead_test$denominator_df,
      lead_test$statistic, lead_test$p_value
    )),
    tags$p("The 2006 interval crosses zero. The 2007–2010 intervals lie below zero. This event study uses exactly the same firm-years as Table 1(4)."),
    tags$details(tags$summary("Annual estimates and intervals"), html_table(display_intervals))
  ),
  tags$section(tags$h2("Appendix Table D1 · SO₂ emissions"),
    html_table(display_appendix),
    tags$p(class = "note", "The outcome is log SO₂ emissions. All columns include firm and year fixed effects. The estimate is on SO₂ target × post and standard errors are clustered by city. Following the authors’ code, all four columns use the firm-years retained by column (4). Stata and R agree at the precision shown for the coefficients."),
    tags$div(class = "pending", tags$p(
      "Wiley returned HTTP 403 for the online appendix download. Comparison against the printed D1 values is pending. The joint models follow that check.",
      tags$a(href = appendix, "Wiley supporting information")
    )),
    tags$p(sprintf(
      "Both target variables are present on all %s deposited firm-years. Log SO₂ is observed on %s, and the preferred D1 model drops %s fixed-effect singletons. The single-target and joint comparison will keep the estimation rows fixed within each outcome.",
      count(sum(coverage$both_targets)), count(sum(coverage$log_so2)),
      count(appendix_d1$singletons[4L])
    ))
  )
)))
report_path <- file.path(run_dir, "report.html")
writeLines(enc2utf8(c("<!doctype html>", as.character(html))), report_path, useBytes = TRUE)
message("Report written to ", report_path)
