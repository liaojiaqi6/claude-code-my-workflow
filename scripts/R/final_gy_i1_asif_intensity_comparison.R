# ASIF log-output event studies on common rows: raw, log, and quartile I1.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: signed November 23 archived ASIF models and November 26 analysis support.
# Outputs: a new shareable report, model and inference RDS, and aggregate figures/tables.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
  library(ggplot2)
  library(digest)
  library(base64enc)
  library(xml2)
})
set.seed(20261126)
setDTthreads(4L)
setFixest_nthreads(4L)

source("scripts/R/final_gy_i1_continuous_design.R", encoding = "UTF-8")
source("scripts/R/i1_latest_regression_helpers.R", encoding = "UTF-8")

output_root <- "output/final_gy_i1_asif_intensity_comparison_20261126"
archived <- "output/final_gy_i1_industrial_20261123/asif"
sources <- c(
  preflight = file.path(continuous_root, "preflight"), raw = file.path(continuous_root, "raw"),
  log = file.path(continuous_root, "log"), quartile = archived
)
pinned_sha <- c(
  preflight = "84d6c0a5e6adec3df1558a4d8b4f8b52c98ba8247419ad1d3f2cc4a66b69de8d",
  raw = "494b7e494012cec0f79a4ef5aeeb3ddcbb1192cb7a49afd8cc68f6e477a0c1c9",
  log = "15b7c272e15bf172296d8185bd251e6dfaF05e99252b262bec4cb1179ddf2f87",
  quartile = "091bc7b8159f67982a517c751a0a66e9f8f2042ffeBD748ae8a2476d2c8aeaa3"
)
study_years <- 2001:2009
outcome <- "ln_real_output"
scenarios <- c(all = "With electricity and heat", no44 = "Without electricity and heat")
scenario_group <- c(all = "ASIF__primary__ln_real_output__eligible",
  no44 = "ASIF__without44__ln_real_output__eligible")
old_groups <- data.table(
  path = c("so2_S", "so2_C", "so2_B", "cod_S", "cod_C", "cod_B"),
  pollutant = rep(c("SO2", "COD"), each = 3L),
  group = rep(c("S", "C", "B"), 2L)
)
pollutants <- c(SO2 = "SO2-only vs neither", COD = "COD-only vs neither")
spec <- data.table(
  id = c("raw4", "log4", "quartile6", "raw6", "log6", "quartileR4", "rawR4", "logR4"),
  form = c("raw", "log", "quartile", "raw", "log", "quartile", "raw", "log"),
  shape = c("main4", "main4", "joint6", "joint6", "joint6",
    "restricted4", "restricted4", "restricted4")
)
labels <- setNames(c("Raw (main 4)", "Log (main 4)", "Quartile (full 6)",
  "Raw (full 6)", "Log (full 6)", "Quartile (restricted 4)", "Raw (restricted 4)",
  "Log (restricted 4)"), spec$id)
chart_specs <- list(main = c("raw4", "log4", "quartile6"),
  six = c("raw6", "log6", "quartile6"), restricted = c("rawR4", "logR4", "quartileR4"))
ssc_city <- ssc(K.adj = FALSE, K.fixef = "nonnested", K.exact = FALSE,
  G.adj = TRUE, G.df = "min", t.df = "min")

#' Authenticate the exact prior stages used here, then preserve their row identities.
load_authenticated_samples <- function() {
  paths <- file.path(sources, "manifest.rds")
  seals <- hash_sha(paths)
  stopifnot(identical(unname(seals), unname(tolower(pinned_sha))))
  stages <- lapply(sources, read_continuous_stage)
  stopifnot(identical(stages$raw$signature$preflight, seals[1L]),
    identical(stages$log$signature$preflight, seals[1L]),
    identical(stages$log$signature$raw, seals[2L]))
  ctx <- read_continuous_inputs()
  pp <- readRDS(file.path(sources[["preflight"]], "preflight.rds"))
  stopifnot(isTRUE(all.equal(pp$industry_reference, ctx$ref, tolerance = 0)),
    isTRUE(all.equal(pp$exposure_contrasts, ctx$scales, tolerance = 0)),
    identical(ctx$gate$outcome_years[[outcome]], study_years))
  raw <- readRDS(file.path(sources[["raw"]], "models.rds"))
  log <- readRDS(file.path(sources[["log"]], "models.rds"))
  old <- setNames(lapply(c("six", "four"), function(m) {
    filename <- paste0("ASIF__final_gy__", outcome, "__OLS__", m, "__Joint__event.rds")
    stopifnot(paste0("models/", filename) %chin% names(stages$quartile$artifacts))
    readRDS(file.path(archived, "models", filename))
  }), c("quartile6", "quartileR4"))

  panel <- read_continuous_panel("ASIF", ctx)[year %in% study_years & is.finite(get(outcome))]
  check_i1 <- ctx$ref$I1[match(panel$cic2, ctx$ref$cic2)]
  stopifnot(identical(panel$I1, check_i1))
  sets <- lapply(scenario_group, function(nm) {
    pin <- pp$membership[group_id == nm]
    g <- readRDS(file.path(sources[["preflight"]], "groups", paste0(nm, ".rds")))
    main_id <- paste(nm, "OLS", "main4", "event", sep = "__")
    pos <- match(g$micro$row_id, panel$row_id)
    d <- panel[pos]
    stopifnot(!anyNA(pos), nrow(pin) == 1L, nrow(d) == pin$used,
      identical(digest(d$row_id, algo = "sha256"), pin$sha),
      isTRUE(all.equal(g$micro, d[, .(row_id, city, year, cic2, firm_id)], tolerance = 0)),
      identical(raw[[main_id]]$metadata$sample_hash, pin$sha),
      identical(log[[main_id]]$metadata$sample_hash, pin$sha))
    z <- collapse_continuous(d, outcome, "OLS")
    stopifnot(isTRUE(all.equal(z, g$cells, tolerance = 1e-12)))
    z[, I1 := ctx$ref$I1[match(cic2, ctx$ref$cic2)]]
    list(micro = g$micro, cells = z, hash = pin$sha)
  })
  stopifnot(identical(sets$no44$micro$row_id, sets$all$micro[cic2 != 44L, row_id]),
    all(vapply(old, function(m) {
      identical(sort(m$sample_rows), sort(sets$all$micro$row_id))
    }, logical(1L))))
  shared_divisions <- intersect(sets$all$cells$cic2, sets$no44$cells$cic2)
  profiles <- ctx$ref[cic2 %in% shared_divisions][order(cic2)]
  stopifnot(nrow(profiles) == uniqueN(sets$no44$cells$cic2),
    all(c("S", "C", "N", "B") %chin% profiles$I1), !44L %in% profiles$cic2)
  sample_table <- rbindlist(lapply(names(sets), function(nm) {
    d <- sets[[nm]]$micro
    data.table(sample = nm, rows = nrow(d), firms = uniqueN(d$firm_id), cities = uniqueN(d$city),
      divisions = uniqueN(d$cic2), cells = nrow(sets[[nm]]$cells), sample_sha = sets[[nm]]$hash)
  }))
  message("Frozen sample: ", paste(sample_table$rows, collapse = " / "), " firm-years.")
  message("Fixed profile counts S/C/B/N: ", paste(profiles[, .N, by = I1][
    match(c("S", "C", "B", "N"), I1), N], collapse = " / "))
  list(sets = sets, ctx = ctx, samples = sample_table, profiles = profiles, seals = seals,
    references = list(raw = raw, log = log, quartile = old))
}

#' Create the eight year paths using the corresponding legacy or continuous basis.
case_design <- function(d, ctx, model) {
  if (model$form == "quartile") {
    paths <- if (model$shape == "joint6") old_groups else {
      old_groups[path %chin% c("so2_S", "so2_B", "cod_C", "cod_B")]
    }
    return(make_i1_design(d, paths, TRUE, reference_year))
  }
  make_continuous_design(d, ctx, model$form, model$shape, TRUE)
}

#' Fit weighted cell means on the fixed sample with the microdata city correction.
fit_output <- function(design) {
  z <- design$data
  terms <- design$term_map$term
  support <- continuous_rank(design)
  f <- as.formula(paste("response ~", paste(terms, collapse = " + "), "|", continuous_fe))
  fit <- feols(f, z, weights = ~n, vcov = ~city, ssc = ssc_city, fixef.rm = "none",
    fixef.tol = 1e-9, fixef.iter = 10000L, notes = FALSE)
  n <- sum(z$n)
  v <- vcov(fit, attr = TRUE)
  k <- attr(v, "df.K")
  stopifnot(identical(names(coef(fit)), terms), nobs(fit) == nrow(z),
    identical(as.integer(obs(fit)), seq_len(nrow(z))), length(k) == 1L, n > k)
  vc <- vcov(fit) * (n - 1) / (n - k)
  stopifnot(all(is.finite(vc)), all(diag(vc) > 0), all(is.finite(coef(fit))))
  list(beta = coef(fit), vc = vc, map = design$term_map, rank = support$rank,
    rcond = support$rcond, n = n, df = uniqueN(z$city) - 1L,
    within_r2 = 1 - (fit$ssr + sum(z$cell_sse)) / (fit$ssr_fe_only + sum(z$cell_sse)))
}

#' Reproduce published coefficient/covariance matrices wherever they exist.
match_published <- function(fit, refs, model, sample, sets) {
  if (model$form == "quartile") {
    if (sample == "no44") return(NULL)
    a <- refs$quartile[[model$id]]
  } else {
    id <- paste(scenario_group[sample], "OLS", model$shape, "event", sep = "__")
    a <- refs[[model$form]][[id]]
    if (is.null(a) && sample == "no44" && model$shape != "main4") return(NULL)
    stopifnot(!is.null(a), identical(a$metadata$sample_hash, sets[[sample]]$hash))
  }
  b <- setNames(a$coefficients$estimate, a$coefficients$term)
  stopifnot(setequal(names(fit$beta), names(b)), a$metadata$nobs == fit$n)
  path <- names(fit$beta)
  beta_diff <- max(abs(fit$beta - b[path]))
  v_diff <- max(abs(fit$vc - a$covariance[path, path, drop = FALSE]))
  stopifnot(beta_diff < 1e-7, v_diff < 1e-8)
  data.table(sample = sample, model_id = model$id, max_beta_diff = beta_diff,
    max_covariance_diff = v_diff)
}

#' Compare fitted target slopes on the same actual, equally weighted divisions.
make_comparison_matrix <- function(fit, model, profiles, ctx) {
  periods <- setdiff(study_years, reference_year)
  pts <- CJ(year = study_years, cic2 = profiles$cic2)
  pts[, `:=`(Post = as.integer(year >= policy_year), I1 = profiles$I1[match(cic2, profiles$cic2)])]
  out <- rbindlist(lapply(names(pollutants), function(p) data.table(pollutant = p, year = periods)))
  w <- matrix(0, nrow(out), length(fit$beta),
    dimnames = list(paste(out$pollutant, out$year, sep = "_"), names(fit$beta)))
  for (p in names(pollutants)) {
    pts[, `:=`(SO2Target_10pp = as.integer(p == "SO2"), CODTarget_10pp = as.integer(p == "COD"))]
    build <- case_design(pts, ctx, model)$data
    high <- if (p == "SO2") "S" else "C"
    for (yr in periods) {
      terms <- fit$map[year == yr & pollutant == p, term]
      asv <- function(g) colMeans(as.matrix(build[year == yr & I1 == g, ..terms]))
      w[paste(p, yr, sep = "_"), terms] <- asv(high) - asv("N")
      if (model$form == "quartile") {
        target <- paste0(tolower(p), "_", high, "_y", yr)
        stopifnot(identical(names(which(w[paste(p, yr, sep = "_"), ] != 0)), target),
          w[paste(p, yr, sep = "_"), target] == 1)
      }
    }
  }
  list(map = out, weights = w)
}

#' City-cluster Wald inference for both projected and native parameter vectors.
wald_blocks <- function(beta, variance, labels, df) {
  split <- list(all = which(labels$year < reference_year),
    SO2 = which(labels$year < reference_year & labels$pollutant == "SO2"),
    COD = which(labels$year < reference_year & labels$pollutant == "COD"))
  dt <- rbindlist(lapply(names(split), function(nm) {
    pick <- split[[nm]]
    v <- variance[pick, pick, drop = FALSE]
    rank <- qr(cov2cor(v), tol = 1e-9)$rank
    k <- length(pick)
    stopifnot(rank == k, df > k, all(diag(v) > 0))
    # Normalize to the correlation matrix for numerical stability.
    w <- forwardsolve(t(chol(cov2cor(v))), beta[pick] / sqrt(diag(v)))
    stat <- sum(w^2) / k
    data.table(block = nm, F_stat = stat, df_num = k, df_den = df,
      p_value = pf(stat, k, df, lower.tail = FALSE))
  }))
  dt[, p_holm := NA_real_]
  dt[block != "all", p_holm := p.adjust(p_value, "holm")]
  dt
}

#' Attach estimates and interval bounds on both log and percentage scales.
interval_rows <- function(beta, variance, map, df) {
  se <- sqrt(diag(variance))
  q <- qt(.975, df)
  d <- copy(map)[, `:=`(estimate = as.numeric(beta), se = se,
    lo = beta - q * se, hi = beta + q * se, p_value = 2 * pt(-abs(beta / se), df))]
  d[, `:=`(percent = 100 * expm1(estimate), percent_lo = 100 * expm1(lo),
    percent_hi = 100 * expm1(hi))]
  d
}

#' Run all 16 event studies, retaining contrasts and covariance for read-back.
estimate_all <- function(input) {
  fits <- checks <- list()
  for (s in names(input$sets)) {
    set <- input$sets[[s]]
    for (i in seq_len(nrow(spec))) {
      m <- spec[i]
      id <- paste(s, m$id, sep = "/")
      p <- fit_output(case_design(set$cells, input$ctx, m))
      checks[[id]] <- match_published(p, input$references, m, s, input$sets)
      r <- make_comparison_matrix(p, m, input$profiles, input$ctx)
      delta <- as.numeric(r$weights %*% p$beta)
      variance <- r$weights %*% p$vc %*% t(r$weights)
      common <- wald_blocks(delta, variance, r$map, p$df)
      native <- wald_blocks(p$beta, p$vc, p$map, p$df)
      attr_cols <- function(d) d[, `:=`(sample = s, model_id = m$id, sample_sha = set$hash)]
      fits[[id]] <- list(
        contrast = attr_cols(interval_rows(delta, variance, r$map, p$df)),
        term = attr_cols(interval_rows(p$beta, p$vc, p$map, p$df)),
        tests = attr_cols(rbindlist(list(common[, type := "common"], native[, type := "native"]))),
        fit = p, W = r$weights, contrast_vc = variance
      )
      stopifnot(all(common$df_num == c(8L, 4L, 4L)),
        all(native$df_num == length(p$beta) / 8L * c(4L, 2L, 2L)),
        # A direct quadratic-form cross-check on the 8-lead Wald test.
        abs(common$F_stat[1L] - {
          use <- which(r$map$year < reference_year)
          sum(delta[use] * solve(variance[use, use, drop = FALSE], delta[use])) / length(use)
        }) < 1e-7)
      message("Verified ", id, " (", p$n, " rows)")
    }
  }
  summary <- lapply(c("contrast", "term", "tests"), function(nm) {
    rbindlist(lapply(fits, `[[`, nm), fill = TRUE)
  })
  names(summary) <- c("contrast", "term", "tests")
  summary$replication <- rbindlist(checks)
  summary$fit_summary <- rbindlist(lapply(names(fits), function(nm) {
    v <- fits[[nm]]
    data.table(sample = v$contrast$sample[1L], model_id = v$contrast$model_id[1L],
      terms = length(v$fit$beta), rank = v$fit$rank, rcond = v$fit$rcond,
      within_r2 = v$fit$within_r2)
  }))
  stopifnot(length(fits) == nrow(spec) * length(scenarios),
    nrow(summary$replication) == 10L, all(summary$tests[, .N == 6L, by = .(sample, model_id)]$V1),
    summary$contrast[, all(uniqueN(sample_sha) == 1L), by = sample][, all(V1)])
  list(fits = fits, tables = summary)
}

#' Same percentage axis across coverage panels for each pollutant.
make_plot <- function(value, ids, name, work) {
  d <- copy(value[model_id %chin% ids])
  origin <- unique(d[, .(sample, model_id, pollutant)])[, `:=`(
    year = reference_year, percent = 0, percent_lo = 0, percent_hi = 0)]
  d <- rbindlist(list(d, origin), fill = TRUE)
  d[, `:=`(coverage = factor(scenarios[sample], levels = unname(scenarios)),
    series = factor(labels[model_id], levels = labels[ids]),
    group = factor(pollutants[pollutant], levels = unname(pollutants)))]
  stopifnot(!anyNA(d$series), !anyNA(d$coverage))
  dodge <- position_dodge(width = .3)
  fig <- ggplot(d, aes(year, percent, colour = series, shape = series, group = series)) +
    geom_hline(yintercept = 0, colour = "#95a5a6", linewidth = .35) +
    geom_vline(xintercept = 2005.5, linetype = "dashed", colour = "#95a5a6", linewidth = .4) +
    geom_line(position = dodge, linewidth = .52) +
    geom_errorbar(aes(ymin = percent_lo, ymax = percent_hi), position = dodge, width = .13,
      linewidth = .4) +
    geom_point(position = dodge, size = 1.75) +
    facet_grid(rows = vars(group), cols = vars(coverage), scales = "free_y", switch = "y") +
    scale_x_continuous(breaks = study_years) +
    scale_colour_manual(values = setNames(c("#1a4f8a", "#c0392b", "#2c3e50"), labels[ids])) +
    labs(x = "Year", y = "Log-output contrast back-transformed (%)", colour = NULL, shape = NULL) +
    theme_minimal(base_size = 11) +
    theme(legend.position = "bottom", panel.grid.minor = element_blank(),
      strip.text = element_text(face = "bold"), strip.placement = "outside",
      axis.text = element_text(colour = "#2c3e50"),
      axis.title = element_text(colour = "#2c3e50"), panel.spacing = grid::unit(1, "lines"))
  path <- file.path(work, paste0("event_", name, ".png"))
  ggsave(path, fig, width = 11.8, height = 6.1, dpi = 144, bg = "transparent")
  ggsave(sub("png$", "pdf", path), fig, width = 11.8, height = 6.1, bg = "transparent")
  path
}

escape <- function(s) {
  s <- gsub("&", "&amp;", enc2utf8(as.character(s)), fixed = TRUE)
  s <- gsub("<", "&lt;", s, fixed = TRUE)
  s <- gsub(">", "&gt;", s, fixed = TRUE)
  gsub('"', "&quot;", s, fixed = TRUE)
}
fmt_p <- function(p) ifelse(p < .001, formatC(p, digits = 2, format = "e"), sprintf("%.3f", p))
fmt_count <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
html_table <- function(d, title) {
  hdr <- paste0("<th scope='col'>", escape(names(d)), "</th>", collapse = "")
  rows <- apply(d, 1L, function(x) paste0("<tr><td>",
    paste(escape(x), collapse = "</td><td>"), "</td></tr>"))
  paste0("<div class='table'><table><caption>", escape(title), "</caption><thead><tr>",
    hdr, "</tr></thead><tbody>", paste(rows, collapse = ""), "</tbody></table></div>")
}

#' Pair the same 8-restriction joint test with each model's native test.
test_table <- function(tests, ids) {
  t <- copy(tests[model_id %chin% ids])
  v <- dcast(t, sample + model_id ~ type + block, value.var = "p_value")
  n <- t[type == "native" & block == "all", .(sample, model_id, df_num)]
  v <- merge(v, n, by = c("sample", "model_id"), sort = FALSE)
  setorder(v[, order := match(model_id, ids)], sample, order)
  v[, .(Sample = scenarios[sample], Model = labels[model_id],
    `Common: all 8` = fmt_p(common_all), `Common: SO2 4` = fmt_p(common_SO2),
    `Common: COD 4` = fmt_p(common_COD), `Native: all` = fmt_p(native_all),
    `Native leads` = df_num)]
}

#' Summarize the distinct pre-trend and post-policy comparisons without re-estimation.
report_findings <- function(tables) {
  p_of <- function(s, m, kind = "native") {
    v <- tables$tests[sample == s & model_id == m & type == kind & block == "all", p_value]
    stopifnot(length(v) == 1L)
    fmt_p(v)
  }
  d_at <- function(s, m, arm, t) {
    v <- tables$contrast[sample == s & model_id == m & pollutant == arm & year == t, percent]
    stopifnot(length(v) == 1L)
    sprintf("%.2f%%", v)
  }
  p_list <- function(m, kind, s) paste(vapply(m, function(x) p_of(s, x, kind), ""), collapse = ", ")
  m <- chart_specs$main
  paste0(
    "<div class='finding'><p><strong>Pre-trends.</strong> The two plotted contrasts jointly ",
    "show no pre-trend rejection in any of the three primary models. The common lead-test ",
    "p-values are ", p_list(m, "common", "all"), " with electricity and heat and ",
    p_list(m, "common", "no44"), " without it (raw, log, quartile). The raw main-four ",
    "model's test of all its own fitted leads changes from p = ", p_of("all", "raw4"),
    " to p = ", p_of("no44", "raw4"), " when electricity and heat is removed.</p>",
    "<p><strong>After 2006.</strong> In 2008 without electricity and heat, the SO2 contrast ",
    "is ", d_at("no44", "raw4", "SO2", 2008), " (raw), ", d_at("no44", "log4", "SO2", 2008),
    " (log), and ", d_at("no44", "quartile6", "SO2", 2008),
    " (quartile); the log interval just includes zero. The main raw/log COD paths are ",
    "imprecise. The full quartile COD contrast in 2009 is ",
    d_at("all", "quartile6", "COD", 2009), " with division 44 and ",
    d_at("no44", "quartile6", "COD", 2009), " without it. The full raw six-term specification ",
    "also has a negative 2009 COD contrast (", d_at("no44", "raw6", "COD", 2009),
    " without division 44), while the full log specification remains imprecise. ",
    "Interval comparisons are pointwise; no test of differences between model estimates ",
    "is implied.</p></div>")
}

#' Assemble and verify the portable report with inline figures.
write_report <- function(tables, prod, figures, work) {
  pic <- function(key, alt) paste0("<figure><img alt=\"", escape(alt),
    "\" src='data:image/png;base64,", base64encode(figures[[key]]), "'><figcaption>",
    "Source: final-GY ASIF, 2001-2009. City-clustered 95% pointwise intervals. ",
    "2005 is normalized to zero; the vertical line marks policy start in 2006.</figcaption></figure>")
  fold <- function(title, body) paste0("<details><summary>", escape(title), "</summary>",
    body, "</details>")
  sample <- prod$samples[, .(Sample = scenarios[sample], `Firm-years` = fmt_count(rows),
    Firms = fmt_count(firms), Cities = cities, Divisions = divisions)]
  profile <- prod$profiles[, .(Divisions = .N, `SO2 intensity: mean` = mean(intensity_so2),
    `COD intensity: mean` = mean(intensity_cod)), by = I1]
  profile[, Group := c(S = "SO2 only", C = "COD only", B = "Both high", N = "Neither")[I1]]
  profile <- profile[, .(Group, Divisions, `SO2 intensity` = sprintf("%.2f", `SO2 intensity: mean`),
    `COD intensity` = sprintf("%.2f", `COD intensity: mean`))]
  chart_and_tests <- function(key, caption) paste0(pic(key, caption),
    html_table(test_table(tables$tests, chart_specs[[key]]), "Joint pre-trend test p-values"))
  native_blocks <- copy(tables$tests[type == "native"])
  native_blocks[, `:=`(fit_order = match(model_id, spec$id),
    test_order = match(block, c("all", "SO2", "COD")))]
  setorder(native_blocks, sample, fit_order, test_order)
  nt <- native_blocks[, .(Sample = scenarios[sample], Model = labels[model_id], Block = block,
    `Numerator df` = df_num, `Denominator df` = df_den, `Raw p` = fmt_p(p_value),
    `Holm p` = ifelse(is.na(p_holm), "-", fmt_p(p_holm)))]
  download_names <- c("contrasts.csv", "pretrend_tests.csv", "event_coefficients.csv",
    "samples.csv", "contrast_profiles.csv")
  downloads <- paste0("<li><a download='", download_names, "' href='data:text/csv;base64,",
    vapply(file.path(work, download_names), base64encode, character(1)), "'>",
    download_names, "</a></li>", collapse = "")
  h <- c("<!doctype html><html lang='en'><head><meta charset='utf-8'>",
    "<meta name='viewport' content='width=device-width, initial-scale=1'>",
    "<title>ASIF log real output: raw, log, and quartile I1</title>",
    "<style>*{box-sizing:border-box}body{margin:0;background:#f5f7fa;color:#203449;",
    "font:16px/1.55 system-ui,'Segoe UI',sans-serif}header{background:white}",
    "header div,main{max-width:1240px;margin:auto;padding:25px 28px}h1{",
    "font-size:clamp(29px,5vw,51px);margin:.2em 0;line-height:1.09}h2{margin:24px 0 8px}",
    ".kicker{color:#4e6680;font-size:.82em;letter-spacing:.08em;text-transform:uppercase}",
    "p{max-width:104ch;margin:.5em 0 1em}.finding{padding:8px 15px;background:#eaf1f8;",
    "border-left:3px solid #1a4f8a}a{color:#154e82}caption{text-align:left;",
    "font-weight:650;padding:.36em 0}.table{overflow-x:auto;margin:12px 0}",
    "table{border-collapse:collapse;background:white;width:100%;font-variant-numeric:tabular-nums}",
    "th,td{border-bottom:1px solid #dee6ec;text-align:left;padding:7px 10px;white-space:nowrap}",
    "th{background:#e8eff6}figure{margin:12px 0;background:white;padding:10px}",
    "img{display:block;width:100%;height:auto}figcaption{font-size:.85rem;color:#52687b}",
    "details{border:1px solid #d9e3ed;background:#fff;padding:8px 14px;margin:12px 0}",
    "summary{font-weight:620;cursor:pointer;color:#204e77}@media(max-width:630px){",
    "header div,main{padding-left:12px;padding-right:12px}th,td{font-size:.84rem}}",
    "</style></head><body><header><div><p class='kicker'>11th Five-Year Plan / Nov 26, 2026</p>",
    "<h1>ASIF log real output: raw, log, and quartile I1</h1>",
    "<p>Same firm-years within each sample. Same policy contrasts across all specifications.</p>",
    "</div></header><main><h2>Estimation samples</h2>",
    html_table(sample, "Firm-years and coverage shared by every model"),
    "<h2>Primary comparison</h2>",
    report_findings(tables),
    chart_and_tests("main", "Raw and log main-four versus full-six quartile output event studies"),
    paste0("<p><strong>Common tests:</strong> the same eight restrictions in every model",
      " (2001-04 for each of the two plotted contrasts). The pollutant columns use four",
      " restrictions each. <strong>Native tests:</strong> every lead in that model; the number",
      " of restrictions grows from 16 to 24 with the number of fitted paths. Higher p-values",
      " are not evidence that the identifying assumption holds.</p>"),
    fold("Equal parameter count: all three full six-term models",
      chart_and_tests("six", "Raw, log, and quartile full-six output event studies")),
    fold("Restricted four-term specifications",
      chart_and_tests("restricted", "Raw, log, and quartile restricted-four output event studies")),
    fold("All native lead tests, including pollutant blocks",
      html_table(nt, "Native city-cluster Wald tests (Holm across the two pollutant blocks)")),
    "<h2>How to read the comparison</h2>",
    paste0("<p>Every model uses log real output, city-by-year, industry-by-year and",
      " city-by-industry fixed effects, signed city targets per 10 points and city clustering.",
      " The archived manufacturing-based quartile cutoffs are held fixed in both samples.",
      " Division 44 (electricity and heat) is the only difference in estimation rows.",
      " No other utilities are removed. Final-GY preparation is unchanged.</p>"),
    paste0("<p>For each target, the chart compares the fitted response to a 10-point stronger",
      " target in the corresponding pollutant-only group versus the neither-high group, relative",
      " to 2005, with the other target held fixed. The reference consists of the same actual",
      " two-digit divisions in both samples, with each division weighted equally <em>within</em>",
      " its reference group. Raw/log model fits use the industry intensities of all eligible firms;",
      " the grouping only defines the reported contrasts. For quartile models these are the",
      " native own-only event coefficients. For continuous models both intensity coordinates",
      " can differ across group profiles.</p>"),
    html_table(profile, "Comparison profile intensity means (tonnes per RMB 100 million)"),
    paste0("<p>The full raw/log models add an interaction of the two median-centered intensity",
      " scores for each target. Restricted raw/log models constrain the cross slopes at the",
      " target's own median; restricted quartile removes the other-only paths. The reported",
      " percentages are 100 times exp(contrast in log points) minus 100.</p>"),
    "<h2>Aggregate downloads</h2><ul>", downloads, "</ul></main></body></html>")
  path <- file.path(work, "index.html")
  writeLines(h, path, useBytes = TRUE)
  doc <- read_html(path)
  pics <- xml_attr(xml_find_all(doc, "//img"), "src")
  links <- xml_find_all(doc, "//a[@download]")
  stopifnot(length(pics) == length(figures), length(links) == length(download_names),
    !length(xml_find_all(doc, "//link[@href] | //script[@src]")))
  check_bytes <- function(uri, file) {
    stopifnot(identical(base64decode(sub("^data:[^,]+,", "", uri)),
      readBin(file, "raw", n = file.size(file))))
  }
  for (i in seq_along(pics)) check_bytes(pics[i], figures[i])
  for (i in seq_along(links)) {
    check_bytes(xml_attr(links[[i]], "href"), file.path(work, download_names[i]))
  }
}

run <- function() {
  stopifnot(!file.exists(output_root))
  code <- hash_sha(file.path("scripts/R", c("final_gy_i1_asif_intensity_comparison.R",
    "final_gy_i1_continuous_design.R", "i1_latest_regression_helpers.R")))
  prod <- load_authenticated_samples()
  a <- estimate_all(prod)
  work <- tempfile(".asif_comparison_", tmpdir = dirname(output_root))
  dir.create(work, recursive = TRUE)
  results <- c(a$tables, list(samples = prod$samples,
    profiles = prod$profiles[, .(cic2, I1, intensity_so2, intensity_cod)]))
  names_export <- c(contrast = "contrasts", term = "event_coefficients", tests = "pretrend_tests",
    replication = "replication", fit_summary = "fit_summary", samples = "samples",
    profiles = "contrast_profiles")
  for (nm in names(results)) {
    fwrite(results[[nm]], file.path(work, paste0(names_export[nm], ".csv")), bom = TRUE)
  }
  saveRDS(list(tables = results, fits = a$fits, sources = prod$seals),
    file.path(work, "results.rds"))
  figures <- vapply(names(chart_specs), function(nm) {
    make_plot(a$tables$contrast, chart_specs[[nm]], nm, work)
  }, character(1L))
  write_report(a$tables, prod, figures, work)
  stopifnot(identical(prod$seals, hash_sha(names(prod$seals))), identical(code, hash_sha(names(code))))
  publish_continuous(work, output_root, list(code = code, source_manifests = prod$seals,
    model_count = length(a$fits), session = sessionInfo()))
  message("Verified and published ", file.path(output_root, "index.html"))
}

if (sys.nframe() == 0L) run()
