# Estimate final-GY I1 and I3 six-term DDDs on authenticated exit transitions.
# Inputs: verified final-GY exit panel. Outputs: fits, tables, figures and HTML.

suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
})
set.seed(20261119)
setDTthreads(4L)
setFixest_nthreads(4L)
invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

root <- "output/exit_final_GY_20261119"
gate <- file.path(root, "gate", "manifest.rds")
verified <- readRDS(gate)
stopifnot(isTRUE(verified$passed),
  identical(verified$code_md5, tools::md5sum(names(verified$code_md5))),
  identical(verified$input_md5, tools::md5sum(names(verified$input_md5))),
  identical(verified$artifacts, tools::md5sum(names(verified$artifacts))),
  identical(verified$source_stamp,
    file.info("Data/ASIF_CARD_final.dta")[, c("size", "mtime")]))
code_md5 <- tools::md5sum(c("scripts/R/final_gy_exit_estimate.R",
  "scripts/R/i1_latest_regression_helpers.R"))
gate_md5 <- tools::md5sum(gate)
final <- file.path(root, "results")
stopifnot(!dir.exists(final))
work <- tempfile(".estimation_", tmpdir = root)
for (name in c("models", "tables", "figures")) {
  dir.create(file.path(work, name), recursive = TRUE)
}

# Reuse the six-path model builder and the November finite-cluster correction.
t <- readRDS(file.path(root, "gate", "transitions.rds"))
outcomes <- verified$outcomes
stopifnot(length(outcomes) == 16L, identical(t$transition_id, seq_len(nrow(t))))
paths <- data.table(path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L), group = rep(c("S", "C", "B"), 2L))
fixed_effects <- "city^year + cic2^year + city^cic2"
correction <- ssc(K.adj = TRUE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")
plan <- CJ(definition = c("I1", "I3"), outcome = outcomes, dynamic = c(FALSE, TRUE))
plan[, model_id := paste("final_GY", definition, outcome,
  fifelse(dynamic, "event", "static"), sep = "__")]
records <- vector("list", nrow(plan))
canonical_samples <- list()
for (i in seq_len(nrow(plan))) {
  m <- plan[i]
  message("Estimating ", m$model_id)
  d <- t[!is.na(get(m$outcome)), .(transition_id, firm_id, year, Post, city, cic2,
    I1 = get(m$definition), SO2Target_10pp = SO2, CODTarget_10pp = COD,
    exit_pp = 100 * get(m$outcome))]
  rec <- fit_i1_model(d, "exit_pp", paths, m$dynamic, m$model_id,
    "transition_id", "firm_id", "OLS", fixed_effects, correction)
  stopifnot(length(rec$warnings) == 0L, all(rec$sample_rows %in% d$transition_id))
  if (is.null(canonical_samples[[m$outcome]])) {
    canonical_samples[[m$outcome]] <- rec$sample_rows
  }
  stopifnot(identical(canonical_samples[[m$outcome]], rec$sample_rows))
  rec$metadata[, `:=`(definition = m$definition, outcome = m$outcome,
    events = sum(t[[m$outcome]][rec$sample_rows]), formula_effects = fixed_effects)]
  rec$coefficients[, `:=`(model_id = m$model_id, definition = m$definition,
    outcome = m$outcome, dynamic = m$dynamic)]
  rec$tests <- rec$tests[df_num > 0L]
  rec$tests[, `:=`(model_id = m$model_id, definition = m$definition,
    outcome = m$outcome, dynamic = m$dynamic)]
  records[[i]] <- list(metadata = rec$metadata, coefficients = rec$coefficients,
    tests = rec$tests)
  saveRDS(rec, file.path(work, "models", paste0(m$model_id, ".rds")))
}

# Reconstruct coefficient inference and Wald tests independently from the covariance.
samples <- rbindlist(lapply(records, "[[", "metadata"))
coefficients <- rbindlist(lapply(records, "[[", "coefficients"))
tests <- rbindlist(lapply(records, "[[", "tests"))
stopifnot(nrow(samples) == 64L, nrow(coefficients) == 1536L, nrow(tests) == 352L,
  !anyDuplicated(tests[, .(model_id, test)]),
  all(tests[test == "pre_all", df_num] == 18L))
for (i in seq_len(nrow(plan))) {
  m <- plan[i]
  rec <- readRDS(file.path(work, "models", paste0(m$model_id, ".rds")))
  v <- rec$covariance
  b <- setNames(rec$coefficients$estimate, rec$coefficients$term)
  dof <- rec$metadata$cities - 1L
  stopifnot(identical(rownames(v), colnames(v)), setequal(names(b), rownames(v)),
    identical(rec$sample_rows, canonical_samples[[m$outcome]]),
    isTRUE(all.equal(unname(sqrt(diag(v))[names(b)]), rec$coefficients$std_error)),
    isTRUE(all.equal(2 * pt(-abs(rec$coefficients$statistic), dof), rec$coefficients$p_value)))
  map <- rec$term_map
  for (j in seq_len(nrow(rec$tests))) {
    row <- rec$tests[j]
    selected <- switch(row$test,
      cross_paths_zero = map[path %chin% c("so2_C", "cod_S"), term],
      pre_all = map[year %in% 2002:2004, term],
      pre_SO2 = map[year %in% 2002:2004 & pollutant == "SO2", term],
      pre_COD = map[year %in% 2002:2004 & pollutant == "COD", term],
      map[year %in% 2002:2004 & path == sub("^pre_path_", "", row$test), term]
    )
    stopifnot(length(selected) == row$df_num, dof == row$df_denom)
    z <- forwardsolve(t(chol(v[selected, selected])), b[selected])
    f <- sum(z^2) / length(z)
    stopifnot(isTRUE(all.equal(f, row$f_statistic, tolerance = 1e-8)),
      isTRUE(all.equal(pf(f, length(z), dof, lower.tail = FALSE), row$p_value,
        tolerance = 1e-8)))
  }
}
for (type in c("admin", "cancel", "revoke")) {
  for (w in 2:5) {
    stopifnot(identical(canonical_samples[[paste0(type, "_exit_w", 1L)]],
      canonical_samples[[paste0(type, "_exit_w", w)]]))
  }
}
coefficients[, `:=`(family_size = .N, p_holm = p.adjust(p_value, "holm")),
  by = .(definition, dynamic)]
tests[, `:=`(family_size = .N, p_holm = p.adjust(p_value, "holm")),
  by = .(definition, dynamic, family_type)]

# Retain exact coefficients, inference families and model sample counts.
tables <- list(model_plan = plan, samples = samples, coefficients = coefficients,
  tests = tests)
for (name in names(tables)) {
  saveRDS(tables[[name]], file.path(work, "tables", paste0(name, ".rds")))
  fwrite(tables[[name]], file.path(work, "tables", paste0(name, ".csv")), bom = TRUE)
}
saveRDS(canonical_samples, file.path(work, "estimation_row_membership.rds"))

label_outcome <- function(x) {
  fifelse(x == "asif_disappearance", "ASIF disappearance",
    paste(fcase(startsWith(x, "admin"), "注销 or 吊销", startsWith(x, "cancel"), "注销",
      default = "吊销"), "· window", sub(".*w", "", x)))
}
labels <- c(so2_S = "SO2×S", so2_C = "SO2×C", so2_B = "SO2×B",
  cod_S = "COD×S", cod_C = "COD×C", cod_B = "COD×B")
for (def in c("I1", "I3")) for (endpoint in outcomes) {
  z <- coefficients[definition == def & outcome == endpoint & dynamic == TRUE]
  z <- rbindlist(list(z, data.table(path = names(labels), year = 2005L,
    estimate = 0, conf_low = 0, conf_high = 0)), fill = TRUE, use.names = TRUE)
  z[, path_label := factor(unname(labels[path]), levels = unname(labels))]
  figure <- ggplot(z, aes(year, estimate)) +
    geom_hline(yintercept = 0, color = "grey55", linewidth = 0.35) +
    geom_vline(xintercept = 2005.5, linetype = "dashed", color = "grey55") +
    geom_errorbar(aes(ymin = conf_low, ymax = conf_high), width = 0.1,
      colour = "#1a4f8a") +
    geom_line(colour = "#1a4f8a") + geom_point(colour = "#1a4f8a", size = 1.5) +
    facet_wrap(~path_label, ncol = 3, scales = "free_y") +
    scale_x_continuous(breaks = 2002:2009) +
    labs(title = paste(def, label_outcome(endpoint)),
      subtitle = "2005 reference · pointwise 95% city-clustered intervals",
      x = "Transition year", y = "Percentage points per ten-point target increase") +
    theme_minimal(base_size = 12) +
    theme(panel.grid.minor = element_blank(), strip.text = element_text(face = "bold"),
      plot.title = element_text(face = "bold", colour = "#2c3e50"))
  for (ext in c("png", "pdf")) {
    path <- file.path(work, "figures", paste0(def, "_", endpoint, ".", ext))
    ggsave(path, figure, width = 12, height = 7, dpi = 160, bg = "transparent",
      device = if (ext == "pdf") grDevices::cairo_pdf else "png")
  }
}

# Offline report with headline results, all windows, and downloadable details.
html_table <- function(d) {
  escape <- function(x) {
    x <- gsub("&", "&amp;", x, fixed = TRUE)
    x <- gsub("<", "&lt;", x, fixed = TRUE)
    gsub(">", "&gt;", x, fixed = TRUE)
  }
  cells <- apply(d, 1L, function(row) paste0("<tr><td>",
    paste(escape(row), collapse = "</td><td>"), "</td></tr>"))
  paste0("<div class='scroll'><table><thead><tr><th>",
    paste(escape(names(d)), collapse = "</th><th>"), "</th></tr></thead><tbody>",
    paste(cells, collapse = "\n"), "</tbody></table></div>")
}
num <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
pv <- function(x) format.pval(x, digits = 3, eps = 1e-12)
headline <- merge(samples[dynamic == TRUE], tests[test == "pre_all",
  .(model_id, p_value, p_holm)], by = "model_id")
headline[, sort_key := match(outcome, outcomes)]
setorder(headline, sort_key, definition)
static <- coefficients[dynamic == FALSE & outcome == "admin_exit_w5",
  .(Definition = definition, Path = unname(labels[path]),
    Estimate = sprintf("%.4f", estimate), SE = sprintf("%.4f", std_error),
    `Raw p` = pv(p_value), `Holm p` = pv(p_holm))]
overview <- function(rows) {
  html_table(rows[, .(Definition = definition, Outcome = label_outcome(outcome),
    Transitions = num(nobs), Firms = num(firms), Cities = cities, Events = num(events),
    `Joint raw p` = pv(p_value), `Joint Holm p` = pv(p_holm))])
}
gallery <- vapply(seq_len(nrow(headline)), function(k) {
  m <- headline[k]
  base <- paste0("figures/", m$definition, "_", m$outcome)
  paste0("<details><summary>", m$definition, " · ", label_outcome(m$outcome),
    "</summary><img loading='lazy' src='", base, ".png' alt='Six event-study paths'>",
    "<p><a href='", base, ".pdf'>Download PDF</a></p></details>")
}, character(1))
html <- paste0("<!doctype html><html lang='en'><meta charset='UTF-8'>",
  "<meta name='viewport' content='width=device-width,initial-scale=1'>",
  "<title>Final GY firm exits</title><style>",
  "body{margin:0;color:#243549;background:#f3f5f7;font:16px/1.55 system-ui,sans-serif}",
  "main{max-width:1040px;margin:auto;background:white;padding:34px 5vw 60px}",
  "h1,h2{line-height:1.2}h2{margin-top:2rem}th{text-align:left;background:#eaf0f5}",
  "td,th{padding:.5rem .7rem;border-bottom:1px solid #dfe7ee;white-space:nowrap}",
  "table{border-collapse:collapse;width:100%;font-variant-numeric:tabular-nums}",
  ".scroll{overflow:auto}img{width:100%;height:auto}summary{cursor:pointer;padding:.45rem}",
  "a{color:#1a4f8a}</style><main><h1>Firm exits using final GY firm IDs</h1>",
  "<p>ASIF_CARD_final.dta · 2002–2009 transitions · 64 six-term models</p>",
  "<h2>Five-year administrative exit</h2>", overview(headline[outcome == "admin_exit_w5"]),
  html_table(static),
  "<p>Estimates are percentage points per ten-point increase in the city target. ",
  "Models use city × year, industry × year and city × industry fixed effects ",
  "and city-clustered inference. The omnibus F test covers all 18 leads for 2002–2004. ",
  "Holm adjustments group tests by definition, model form and test family.</p>",
  "<h2>Confirmation windows and disappearance</h2>", overview(headline),
  "<p>Each registry window uses its component’s complete-case sample. ",
  "ASIF disappearance uses all eligible transitions. The origin row supplies its own CARD ",
  "status and dates. Later full-source presence under the final ID or an accepted link to ",
  "the same CARD group prevents an exit. Event windows require exact 注销 or 吊销 and an ",
  "approval year between L+1 and L+w, where L is the last presence year.</p>",
  "<h2>Event studies</h2>", paste(gallery, collapse = "\n"),
  "<h2>Downloads</h2><ul>",
  "<li><a href='tables/coefficients.csv'>Coefficients and intervals</a></li>",
  "<li><a href='tables/tests.csv'>Wald and pre-trend tests</a></li>",
  "<li><a href='tables/samples.csv'>Counts and fit diagnostics</a></li>",
  "<li><a href='../gate/sample_flow.csv'>Sample flow</a></li></ul></main></html>")
writeLines(enc2utf8(html), file.path(work, "results.html"), useBytes = TRUE)
stopifnot(length(list.files(file.path(work, "figures"))) == 64L,
  identical(code_md5, tools::md5sum(names(code_md5))),
  identical(gate_md5, tools::md5sum(gate)))
files <- list.files(work, recursive = TRUE)
hashes <- setNames(unname(tools::md5sum(file.path(work, files))), files)
stopifnot(!anyNA(hashes))
saveRDS(list(passed = TRUE, artifacts = hashes, code_md5 = code_md5, gate_md5 = gate_md5,
  session = sessionInfo(), n_models = nrow(plan)),
  file.path(work, "manifest.rds"))
stopifnot(file.rename(work, final), identical(unname(hashes),
  unname(tools::md5sum(file.path(final, names(hashes))))))
print(headline[outcome == "admin_exit_w5",
  .(definition, nobs, firms, cities, events, p_value, p_holm)])
