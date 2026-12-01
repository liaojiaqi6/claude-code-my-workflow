# Independent artifact and numerical checks for continuous I1.
# Author: Jiaqi Liao research workflow / Codex.
# Inputs: signed analysis and portable report stages.
# Outputs: a fresh validation receipt, no refits or upstream writes.

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(base64enc)
  library(xml2)
})
source("scripts/R/final_gy_i1_continuous_design.R", encoding = "UTF-8")
set.seed(20261126)

check_signatures <- function() {
  root <- file.path(continuous_root, c("preflight", "raw", "log", "cox", "report"))
  stages <- setNames(lapply(root, read_continuous_stage), basename(root))
  for (x in stages) {
    code <- x$signature$code
    stopifnot(identical(hash_sha(names(code)), code))
  }
  sig <- lapply(stages, `[[`, "signature")
  h <- hash_sha(file.path(root, "manifest.rds"))
  stopifnot(identical(sig$raw$preflight, h[1L]), identical(sig$log$preflight, h[1L]),
    identical(sig$log$raw, h[2L]), identical(sig$cox$input_manifests, h[1:3]),
    identical(sig$report$input_manifests, h[1:4]))
  source <- read_continuous_inputs()
  stopifnot(identical(sig$preflight$data_files, source$source_md5),
    identical(sig$preflight$pinned_sources, source$source_pins))
  h
}

#' Recalculate each displayed coefficient, p value, and joint restriction test.
check_models <- function(plan, membership) {
  root <- file.path(continuous_root, c("raw", "log", "cox"))
  stats <- lapply(root, function(p) {
    fit <- readRDS(file.path(p, "models.rds"))
    tests_n <- cuts_n <- n_rows <- 0L
    for (x in fit) {
      m <- x$metadata
      c <- x$coefficients
      k <- x$tests
      v <- x$covariance
      expected <- membership[group_id == m$group_id]
      n_rows <- n_rows + nrow(m)
      cuts_n <- cuts_n + nrow(c)
      tests_n <- tests_n + nrow(k)
      n_terms <- if (m$shape == "joint6") 6L else 4L
      stopifnot(nrow(m) == 1L, nrow(expected) == 1L, m$nobs == expected$used,
        identical(m$sample_hash, expected$sha), !anyDuplicated(c$term),
        setequal(colnames(v), c$term), identical(dimnames(v), list(c$term, c$term)),
        nrow(c) == n_terms * if (m$dynamic) m$last_year - m$first_year else 1L)
      if (m$dynamic) {
        stopifnot(setequal(unique(c$year), setdiff(seq.int(m$first_year, m$last_year), 2005L)),
          setequal(k[test == "pre_all", restrictions], n_terms * (2005L - m$first_year)))
      }
      df <- m$cities - 1L
      se <- sqrt(diag(v))
      b <- setNames(c$estimate, c$term)
      critical <- qt(.975, df)
      stopifnot(max(abs(se - c$std_error)) < 1e-10, all(se > 0),
        max(abs(c$p_value - 2 * pt(-abs(b / se), df))) < 1e-10,
        max(abs(c$conf_low - (b - critical * se))) < 1e-10,
        max(abs(c$conf_high - (b + critical * se))) < 1e-10)
      for (i in seq_len(nrow(k))) {
        row <- k[i]
        terms <- strsplit(row$tested_terms, "|", fixed = TRUE)[[1L]]
        stat <- sum(b[terms] * solve(v[terms, terms, drop = FALSE], b[terms])) / length(terms)
        stopifnot(length(terms) == row$restrictions, row$rank == row$restrictions, row$df == df,
          is.finite(stat), abs(stat - row$F_stat) < 2e-6,
          abs(pf(stat, length(terms), df, lower.tail = FALSE) - row$p_value) < 1e-7)
      }
      block <- k[test %chin% c("pre_SO2", "pre_COD")]
      if (m$dynamic) stopifnot(nrow(block) == 2L,
        isTRUE(all.equal(p.adjust(block$p_value, "holm"), block$p_holm)))
    }
    data.table(stage = basename(p), models = n_rows, coefficients = cuts_n, tests = tests_n)
  })
  tab <- rbindlist(stats)
  stopifnot(sum(tab$models) == nrow(plan) * 2L)
  tab
}

#' Verify external-file independence and match embedded image/CSV bytes.
check_report <- function(root) {
  manifest <- read_continuous_stage(root)
  html <- read_html(file.path(root, "index.html"))
  index <- fread(file.path(root, "figure_index.csv"))
  pics <- xml_attr(xml_find_all(html, "//img"), "src")
  a <- xml_find_all(html, "//a[@download]")
  nav <- xml_attr(xml_find_all(html, "//nav//a"), "href")
  ids <- xml_attr(xml_find_all(html, "//section[@id]"), "id")
  stopifnot(identical(sub("^#", "", nav), ids), length(ids) == 7L,
    length(pics) == manifest$figures, nrow(index) == length(pics), length(a) == 4L,
    all(startsWith(pics, "data:image/png;base64,")),
    !length(xml_find_all(html, "//script[@src] | //link[@href] | //iframe | //object")))
  for (i in seq_along(pics)) {
    p <- file.path(root, "figures", paste0(index$figure[i], ".png"))
    q <- sub("png$", "pdf", p)
    original <- readBin(p, what = "raw", n = file.size(p))
    embedded <- base64decode(sub("^data:image/png;base64,", "", pics[i]))
    stopifnot(identical(original, embedded), file.size(q) > 1024)
  }
  for (node in a) {
    p <- file.path(root, xml_attr(node, "download"))
    original <- readBin(p, what = "raw", n = file.size(p))
    url <- xml_attr(node, "href")
    stopifnot(startsWith(url, "data:text/csv;base64,"),
      identical(original, base64decode(sub("^data:text/csv;base64,", "", url))))
  }
  list(figures = nrow(index), downloads = length(a), sections = ids)
}

run_verification <- function() {
  manifests <- check_signatures()
  pre <- readRDS(file.path(continuous_root, "preflight", "preflight.rds"))
  report <- file.path(continuous_root, "report")
  display <- check_report(report)
  estimates <- check_models(pre$model_plan, pre$membership)
  s <- fread(file.path(report, "samples.csv"))
  match <- s[, .(n_scale = uniqueN(scale), n_sample = uniqueN(sample_hash)), by = job_id]
  stopifnot(all(match$n_scale == 2L & match$n_sample == 1L),
    uniqueN(s[role == "cox_finite" & scenario == "primary", sample_hash]) == 1L,
    uniqueN(s[scenario == "common_endpoints", sample_hash]) == 1L,
    nrow(s) == sum(estimates$models), nrow(pre$rank) == 2L * uniqueN(pre$rank,
      by = c("group_id", "shape", "dynamic")))
  gate <- file.path(continuous_root, "verification")
  work <- tempfile(".verification_", tmpdir = continuous_root)
  stopifnot(!file.exists(gate), !file.exists(work))
  dir.create(work)
  saveRDS(list(estimates = estimates, display = display, rows_match = nrow(match)),
    file.path(work, "checks.rds"))
  fwrite(estimates, file.path(work, "checks.csv"))
  stopifnot(identical(manifests, hash_sha(names(manifests))))
  publish_continuous(work, gate, list(stage = "verification", manifests = manifests,
    code = hash_sha("scripts/R/final_gy_i1_continuous_verify.R")))
  message("Verified ", sum(estimates$models), " models; ", sum(estimates$tests),
    " tests; ", nrow(match), " identical raw/log sample pairs; ",
    display$figures, " offline figures and ", display$downloads, " aggregate downloads.")
}

if (sys.nframe() == 0L) run_verification()
