# Publish a presentation revision from the sealed final-GY I1 hazard report.
suppressPackageStartupMessages(library(data.table))
source("scripts/R/final_gy_i1_hazard_helpers.R", encoding = "UTF-8")

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 2L)
original <- args[1L]
destination <- args[2L]
root <- normalizePath(hazard_root, winslash = "/")
stopifnot(identical(normalizePath(dirname(original), winslash = "/"), root),
  identical(normalizePath(dirname(destination), winslash = "/"), root),
  dir.exists(original), !file.exists(destination))
prior <- verify_hazard_stage(original)
report_files <- names(prior$artifacts)
stopifnot("results.html" %in% report_files)
original_seal <- tools::md5sum(file.path(original, "manifest.rds"))
verify_hazard_stage(file.path(hazard_root, "cloglog")) |> invisible()
verify_hazard_stage(file.path(hazard_root, "cox")) |> invisible()
stopifnot(identical(prior$cloglog_manifest_md5,
  tools::md5sum(file.path(hazard_root, "cloglog", "manifest.rds"))),
  identical(prior$cox_manifest_md5, tools::md5sum(file.path(hazard_root, "cox", "manifest.rds"))))

samples <- fread(file.path(original, "sample_counts.csv"))
static <- fread(file.path(original, "static_coefficients.csv"))
sample_models <- c(
  "Archived linear DDD rows" = "Archived linear DDD",
  "Finite fixed-effect binomial support" = "Complementary log-log and matched linear DDD",
  "Cox risk rows with positive limiting weight" = "City-stratified Cox (main fit)",
  "Common four-city exclusion" = "Complementary log-log, Cox, and linear DDD (sensitivity)"
)
stopifnot(identical(samples$stage, names(sample_models)),
  samples$events[2L] == samples$events[3L], samples$cities[2L] - samples$cities[4L] == 4L)
format_n <- function(x) format(x, big.mark = ",", trim = TRUE, scientific = FALSE)
rows <- format_n(samples$transitions)
events <- format_n(samples$events)
trimmed <- format_n(samples$transitions[1L] - samples$transitions[2L])
trimmed_events <- format_n(samples$events[1L] - samples$events[2L])
zero_weight <- format_n(samples$transitions[2L] - samples$transitions[3L])

estimators <- c("Complementary log-log", "City-stratified Cox (limit)",
  "OLS (archived rows)", "OLS (hazard rows)")
example <- static[analysis == "Main analysis" & path == "so2_B" & estimator %chin% estimators]
stopifnot(nrow(example) == length(estimators), setequal(example$estimator, estimators))
setkey(example, estimator)
hr <- example[estimators[1:2], hazard_ratio]
pp <- example[estimators[3:4], estimate]
annual_example <- -100 * expm1(hr[1L] * log1p(-0.01))

index <- function(symbol, sub, sup = NULL) {
  if (is.null(sup)) return(sprintf("<msub><mi>%s</mi><mtext>%s</mtext></msub>", symbol, sub))
  sprintf("<msubsup><mi>%s</mi><mtext>%s</mtext><mtext>%s</mtext></msubsup>", symbol, sub, sup)
}
eq <- function(label, ...) paste0("<div class='model-equation'><math display='block' aria-label='",
  label, "'><mrow>", paste0(..., collapse = ""), "</mrow></math></div>")
add <- "<mo>+</mo>"
equals <- "<mo>=</mo>"
# HTML entities keep the math portable across Rscript source encodings.
sum_groups <- "<munder><mo>&sum;</mo><mrow><mi>g</mi><mo>&isin;</mo><mtext>{S, C, B}</mtext></mrow></munder>"
group_terms <- function(lead = FALSE) {
  suffix <- if (lead) ",&tau;" else ""
  paste0(sum_groups, index("I", "jg"), "<mo>[</mo>",
    index("T", "c", "SO&#8322;"), index("&beta;", paste0("SO&#8322;,g", suffix)), add,
    index("T", "c", "COD"), index("&beta;", paste0("COD,g", suffix)), "<mo>]</mo>")
}
linear_equation <- function(model) eq(paste("Linear exit equation for", model),
  "<mn>100</mn>", index("Y", "it"), equals, index("&alpha;", "ct", model), add,
  index("&gamma;", "jt", model), add, index("&mu;", "cj", model), add,
  index("D", "cjt", model), add, index("&epsilon;", "it", model))

guide <- c(
  "<details class='model-guide' id='model-guide'><summary>Model guide, equations, and coefficient examples</summary>",
  "<div class='model-guide-body'><h3>The shared six-term I1 specification</h3>",
  paste0("<p>The ASIF and CARD rules define the exit indicator before estimation. DDD specifies how the ",
    "post-policy exit contrast between each industry group and the reference group varies with the city's target. ",
    "The four columns use the same six treatment terms and estimate their own coefficients.</p>"),
  paste0("<p>Let <var>i</var> index firms, <var>c</var> cities, <var>j</var> two-digit industries, and ",
    "<var>t</var> the year an annual transition ends. <var>Y</var><sub>it</sub> is the binary exit indicator. ",
    "Each <var>T</var> is a signed city target divided by ten. <var>I</var><sub>jg</sub> is one if industry <var>j</var> ",
    "belongs to group <var>g</var>. All three group indicators are zero in the reference group N. ",
    "Post<sub>t</sub> equals one from 2006 onward.</p>"),
  eq("D D D static index with six pollutant target and industry group interactions in the post period",
    index("D", "cjt"), equals, index("Post", "t"), group_terms()),
  paste0("<p>The fixed effects <var>&alpha;</var><sub>ct</sub>, <var>&gamma;</var><sub>jt</sub>, and ",
    "<var>&mu;</var><sub>cj</sub> are city by year, industry by year, and city by industry, respectively. ",
    "Inference is clustered by city in all models.</p>"),
  "<h3>Complementary log-log</h3>",
  paste0("<p>We fit a binomial model by maximum likelihood. <var>p</var><sub>it</sub> is the probability of exit during ",
    "the annual interval, conditional on being at risk. An exit contributes <var>p</var><sub>it</sub> to the likelihood, ",
    "and a non-exit contributes 1 &minus; <var>p</var><sub>it</sub>.</p>"),
  eq("Complementary log-log of annual exit probability equals three fixed effects and the D D D index",
    "<mi>log</mi><mo>[</mo><mo>&minus;</mo><mi>log</mi><mo>(</mo><mn>1</mn><mo>&minus;</mo>",
    index("p", "it"), "<mo>)</mo><mo>]</mo>", equals,
    index("&alpha;", "ct"), add, index("&gamma;", "jt"), add, index("&mu;", "cj"), add, index("D", "cjt")),
  sprintf(paste0("<p><strong>Sample.</strong> The support screen keeps %s transitions and %s exits. It recursively removes ",
    "fixed-effect levels in which all rows have the same outcome. In a city-year with zero exits, the likelihood ",
    "increases as that fixed effect tends to minus infinity. This is why the main fit uses the screened rows.</p>"),
    rows[2L], events[2L]),
  sprintf(paste0("<p><strong>Coefficient.</strong> Exponentiating the SO&#8322;&times;B coefficient gives %.3f. ",
    "A 10-point higher SO&#8322; target multiplies the B-versus-N, post-versus-pre cumulative annual hazard contrast ",
    "by %.3f. For illustration, applying only this multiplier to a fitted 1.000%% annual exit risk gives about %.3f%% ",
    "under the transformation 1 &minus; (1 &minus; <var>p</var>)<sup>exp(&beta;)</sup>. The probability change depends on the starting risk.</p>"),
    hr[1L], hr[1L], annual_example),
  "<h3>City-stratified Cox</h3>",
  paste0("<p>Cox compares exits with firms at risk in the same city and calendar year. At calendar time <var>u</var> ",
    "in the annual interval ending in <var>t</var>, each city has its own baseline hazard ",
    "<var>&lambda;</var><sub>0c</sub>(<var>u</var>). It cancels within each risk-set comparison. ",
    "The Efron partial likelihood handles exits assigned to the same year.</p>"),
  eq("Cox calendar-time hazard equals the city baseline hazard times the exponential of two fixed effects and the D D D index",
    index("&lambda;", "i"), "<mo>(</mo><mi>u</mi><mo>)</mo>", equals,
    index("&lambda;", "0c"), "<mo>(</mo><mi>u</mi><mo>)</mo><mi>exp</mi><mo>[</mo>",
    index("&gamma;", "jt"), add, index("&mu;", "cj"), add, index("D", "cjt"), "<mo>]</mo>"),
  sprintf(paste0("<p><strong>Sample.</strong> The fit starts with the %s complementary log-log transitions. ",
    "Local separation in four cities gives %s non-exit rows zero weight at the likelihood limit. ",
    "The %s rows with positive limiting weight retain all %s exits.</p>"),
    rows[2L], zero_weight, rows[3L], events[3L]),
  sprintf(paste0("<p><strong>Coefficient.</strong> The SO&#8322;&times;B hazard ratio of %.3f multiplies the ",
    "B-versus-N, post-versus-pre calendar-time hazard contrast per 10 target points. This fit checks ",
    "sensitivity to using the Cox risk-set likelihood on the annual exit clock.</p>"), hr[2L]),
  "<h3>Archived linear DDD</h3>",
  linear_equation("A"),
  sprintf(paste0("<p><strong>Sample.</strong> The original November 19 final-GY I1 five-year administrative-exit fit ",
    "uses %s transitions and %s exits. <strong>Coefficient.</strong> The SO&#8322;&times;B estimate is %+.3f percentage points ",
    "of annual exit probability per 10 target points, for the B-versus-N, post-versus-pre contrast.</p>"),
    rows[1L], events[1L], pp[1L]),
  "<h3>Matched linear DDD</h3>",
  linear_equation("M"),
  sprintf(paste0("<p><strong>Sample.</strong> The same OLS equation is fit on the exact %s transitions and %s exits ",
    "used by complementary log-log. <strong>Coefficient.</strong> The SO&#8322;&times;B estimate is %+.3f percentage points ",
    "per 10 target points for the same contrast. At an illustrative 1.000%% starting probability, the linear increment ",
    "would give %.3f%%. The two OLS estimates show how the linear coefficient changes with the support screen.</p>"),
    rows[2L], events[2L], pp[2L], 1 + pp[2L]),
  "<h3>Event studies and the common-sample check</h3>",
  paste0("<p>For the event study, replace the static index with six year-specific terms per year. ",
    "The reference year is 2005, so 2002 through 2004 supply the 18 leads in the omnibus pre-trend test.</p>"),
  eq("Dynamic D D D index with a separate six-term interaction for each year except 2005",
    index("D", "cjt", "ES"), equals,
    "<munderover><mo>&sum;</mo><mrow><mi>&tau;</mi><mo>=</mo><mn>2002</mn><mtext>, &tau; &ne; 2005</mtext></mrow><mn>2009</mn></munderover>",
    "<mn>1</mn><mo>[</mo><mi>t</mi><mo>=</mo><mi>&tau;</mi><mo>]</mo>", group_terms(TRUE)),
  sprintf(paste0("<p>The four-city exclusion fits the same static and event-study equations on %s transitions, ",
    "with %s exits in %s cities. Complementary log-log, Cox, and linear DDD all use these same rows.</p>"),
    rows[4L], events[4L], format_n(samples$cities[4L])),
  "</div></details>"
)

# Replace only anchored presentation fragments of the base report.
replace_once <- function(x, anchor, replacement) {
  hits <- gregexpr(anchor, x, fixed = TRUE)[[1L]]
  stopifnot(length(hits) == 1L, hits[1L] > 0L)
  sub(anchor, replacement, x, fixed = TRUE)
}

report_block <- function(document, prefix, end) {
  start <- gregexpr(prefix, document, fixed = TRUE)[[1L]]
  stopifnot(length(start) == 1L, start[1L] > 0L)
  tail <- substring(document, start)
  finish <- regexpr(end, tail, fixed = TRUE)[1L]
  stopifnot(finish > 0L)
  substr(tail, 1L, finish + nchar(end) - 1L)
}

# Match the sealed p-values to each static table's existing row and column labels.
add_static_p_values <- function(table, coefficients) {
  header <- "<th scope='col'>"
  tags <- regmatches(table, gregexpr(paste0(header, "[^<]+</th>"), table))[[1L]]
  columns <- sub("</th>", "", sub(header, "", tags, fixed = TRUE), fixed = TRUE)
  stopifnot(columns[1L] == "Path", setequal(columns[-1L], coefficients$estimator),
    nrow(coefficients) == (length(columns) - 1L) * nrow(hazard_paths))

  for (i in seq_len(nrow(hazard_paths))) {
    label <- paste(hazard_paths$pollutant[i], hazard_paths$group[i], sep = intToUtf8(215L))
    prefix <- paste0("<tr><th scope='row'>", label, "</th>")
    old <- report_block(table, prefix, "</tr>")
    cells <- regmatches(old, gregexpr("<td>[^<]*</td>", old))[[1L]]
    path_key <- hazard_paths$path[i]
    values <- coefficients[path == path_key]
    p <- values$p_value[match(columns[-1L], values$estimator)]
    stopifnot(length(cells) == length(p), !anyDuplicated(values$estimator),
      all(is.finite(p) & p >= 0 & p <= 1))
    cells <- paste0(sub("</td>", "", cells, fixed = TRUE),
      "<span class='static-p'>p = ", formatC(p, format = "f", digits = 4L), "</span></td>")
    table <- replace_once(table, old, paste0(prefix, paste0(cells, collapse = ""), "</tr>"))
  }
  table
}

html <- paste(readLines(file.path(original, "results.html"), encoding = "UTF-8", warn = FALSE), collapse = "\n")
styles <- paste0(
  ".sample-model{text-align:left;white-space:normal;min-width:165px}",
  ".static-p{display:block;color:#435463;font-size:.85em;margin-top:.12rem}",
  ".model-guide{border-block:1px solid #dbe2e7;margin:1.5rem 0 2rem}",
  ".model-guide summary{color:#153f5a;cursor:pointer;font-weight:650;padding:.8rem 0}",
  ".model-guide summary:focus-visible{outline:2px solid #1b5376;outline-offset:3px}",
  ".model-guide-body{padding:0 0 .9rem}",
  ".model-guide h3{font-size:1.12rem;margin:1.4rem 0 .45rem}",
  ".model-guide p{margin:.55rem 0 .8rem}",
  ".model-equation{overflow-x:auto;background:#f3f6f9;padding:.65rem .9rem;margin:.75rem 0}",
  ".model-equation math{width:max-content;margin-inline:auto;font-size:1.08rem}",
  "</style>")
html <- replace_once(html, "</style>", styles)
html <- replace_once(html, "<th scope='col'>Stage</th>",
  "<th scope='col'>Stage</th><th scope='col' class='sample-model'>Models using these rows</th>")
for (stage in names(sample_models)) {
  label <- paste0("<th scope='row'>", stage, "</th>")
  html <- replace_once(html, label, paste0(label, "<td class='sample-model'>", sample_models[[stage]], "</td>"))
}
html <- replace_once(html,
  "The archived and matched linear fits isolate the contribution of this sample change to differences across results.",
  sprintf("The screen leaves %s transitions and %s exits for both complementary log-log and the matched linear DDD. The two linear fits show how the OLS estimates change when the same screen removes %s transitions and %s exits.",
    rows[2L], events[2L], trimmed, trimmed_events))
static_heading <- "<section><h2>Static estimates</h2>"
html <- replace_once(html, static_heading, paste0(paste(guide, collapse = "\n"), "\n", static_heading))

pretrend <- report_block(html, "<section><h2>Pre-trend tests</h2>", "</section>")
cox_heading <- "<section><h2>Cox separation and sensitivity</h2>"
html <- replace_once(html, pretrend, "")
html <- replace_once(html, cox_heading, paste0(pretrend, "\n", cox_heading))

table_start <- "<div class='table'><table><caption>"
table_end <- "</table></div>"
main_table <- report_block(html, paste0(table_start, "Hazard ratios for the two hazard models"), table_end)
sensitivity_table <- report_block(html, paste0(table_start,
  "Four-city exclusion, static hazard ratios and linear percentage-point estimates with 95% intervals"), table_end)
sensitivity_tests <- report_block(html, paste0(table_start,
  "Four-city exclusion, raw and Holm-adjusted lead-test p-values"), table_end)
p_note <- "<p class='small'>Coefficient p-values are raw and two-sided.</p>"
main_with_p <- add_static_p_values(main_table, static[analysis == "Main analysis"])
four_with_p <- add_static_p_values(sensitivity_table, static[analysis == "Four-city exclusion"])
html <- replace_once(html, main_table, paste0(main_with_p, "\n", p_note))
html <- replace_once(html, sensitivity_tests, "")
html <- replace_once(html, sensitivity_table, paste(four_with_p, p_note, sensitivity_tests, sep = "\n"))
stopifnot(length(gregexpr("class='static-p'", html, fixed = TRUE)[[1L]]) == nrow(static))

work <- tempfile(".model_guide_", tmpdir = root)
dir.create(work)
preserved <- setdiff(report_files, "results.html")
stopifnot(all(file.copy(file.path(original, preserved), work)),
  identical(unname(tools::md5sum(file.path(work, preserved))), unname(prior$artifacts[preserved])))
writeLines(enc2utf8(html), file.path(work, "results.html"), useBytes = TRUE)
stopifnot(identical(prior, verify_hazard_stage(original)))
revision <- prior
revision$code_md5 <- c(prior$code_md5, tools::md5sum("scripts/R/final_gy_i1_hazard_model_guide.R"))
revision$presentation <- list(date = "2026-11-20", prior_manifest_md5 = unname(original_seal))
seal_hazard_stage(work, destination, revision)
invisible(verify_hazard_stage(destination))
message("Verified presentation revision at ", destination)
