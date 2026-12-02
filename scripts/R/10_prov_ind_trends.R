# =============================================================================
# 10_prov_ind_trends.R
# Robustness: DDD with province x industry (cic2) linear time trends
#
# Adds ~270 province x cic2 linear slope parameters as RHS controls to absorb
# province-industry-specific differential growth trends.
#
# Key diagnostic: does SO2-only rprofit pre-trend p improve from p=0.012?
# =============================================================================

library(data.table)
library(fixest)

# -----------------------------------------------------------------------------
# Paths (set by 00_master.R before source()ing this script)
# -----------------------------------------------------------------------------
if (!exists("data"))   stop("'data' path not set — run via 00_master.R")
if (!exists("output")) stop("'output' path not set — run via 00_master.R")

# Ensure robust output subdirectory exists
dir.create(file.path(output, "robust"), showWarnings = FALSE, recursive = TRUE)

cat("============================================================\n")
cat("10_prov_ind_trends.R: Province x Industry Linear Trends\n")
cat("============================================================\n")
cat("NOTE: This model includes ~270 prov x cic2 slope parameters.\n")
cat("      Estimation will be slow. Please be patient.\n\n")

# =============================================================================
# Step 1: Load data and create year_c (centered at 2005)
# =============================================================================
cat("[Step 1] Loading analysis sample...\n")
dt <- readRDS(file.path(data, "analysis_sample.rds"))
cat("         Rows:", nrow(dt), " | Cols:", ncol(dt), "\n")

if (!"year_c" %in% names(dt)) {
  dt[, year_c := year - 2005L]
  cat("         Created year_c (centered at 2005).\n")
} else {
  cat("         year_c already present.\n")
}

# =============================================================================
# Step 2: Prepare treatment variables (same as 02_ddd_baseline.R)
# =============================================================================
cat("\n[Step 2] Constructing DDD treatment variables...\n")

dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]
dt[, CODTarget_Post_both     := CODTarget * Post * both]
dt[, SO2Target_Post_both     := SO2Target * Post * both]

cat("         CODTarget_Post_COD_only: ", sum(dt$CODTarget_Post_COD_only, na.rm=TRUE), "\n")
cat("         SO2Target_Post_SO2_only: ", sum(dt$SO2Target_Post_SO2_only, na.rm=TRUE), "\n")
cat("         CODTarget_Post_both:     ", sum(dt$CODTarget_Post_both,     na.rm=TRUE), "\n")
cat("         SO2Target_Post_both:     ", sum(dt$SO2Target_Post_both,     na.rm=TRUE), "\n")

# =============================================================================
# Step 3: DDD with province x industry linear trends
# =============================================================================
cat("\n[Step 3] Running DDD with prov x cic2 linear trends...\n")
cat("         FE: city^year + cic2^year + city^cic2\n")
cat("         Trend controls: factor(prov):year_c:factor(cic2)\n")
cat("         Cluster: ~prov:cic2\n\n")

outcomes <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")

build_fml_prov_ind <- function(y) {
  as.formula(paste0(
    y, " ~ ",
    "CODTarget_Post_COD_only + SO2Target_Post_SO2_only + ",
    "CODTarget_Post_both + SO2Target_Post_both + ",
    "factor(prov):year_c:factor(cic2) | ",
    "city^year + cic2^year + city^cic2"
  ))
}

fits_prov_ind <- vector("list", length(outcomes))
names(fits_prov_ind) <- outcomes

for (i in seq_along(outcomes)) {
  y <- outcomes[i]
  cat("  Estimating:", y, "...\n")
  t0 <- proc.time()["elapsed"]

  fits_prov_ind[[i]] <- tryCatch(
    feols(
      build_fml_prov_ind(y),
      data    = dt,
      cluster = ~prov:cic2,
      warn    = FALSE,
      notes   = FALSE
    ),
    error = function(e) {
      cat("    ERROR for", y, ":", conditionMessage(e), "\n")
      NULL
    }
  )

  t1 <- proc.time()["elapsed"]
  if (!is.null(fits_prov_ind[[i]])) {
    n_dropped <- fits_prov_ind[[i]]$collin.var
    if (!is.null(n_dropped) && length(n_dropped) > 0) {
      cat("    WARNING: collinear/dropped variables:", paste(n_dropped, collapse=", "), "\n")
    }
    cat("    Done in", round(t1 - t0, 1), "sec | N =",
        nobs(fits_prov_ind[[i]]), "\n")
  }
}

# Drop any NULL entries
fits_prov_ind_clean <- Filter(Negate(is.null), fits_prov_ind)
if (length(fits_prov_ind_clean) < length(outcomes)) {
  cat("\nWARNING:", length(outcomes) - length(fits_prov_ind_clean),
      "outcome(s) failed to estimate.\n")
}

# =============================================================================
# Step 4: Export etable()
# =============================================================================
cat("\n[Step 4] Exporting regression table...\n")

etable(
  fits_prov_ind_clean,
  keep = c("%CODTarget_Post_COD_only", "%SO2Target_Post_SO2_only",
           "%CODTarget_Post_both",     "%SO2Target_Post_both"),
  dict = c(
    "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
    "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only",
    "CODTarget_Post_both"     = "COD target $\\times$ Post $\\times$ Both",
    "SO2Target_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both"
  ),
  se.below    = TRUE,
  signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
  fitstat     = c("n", "wr2"),
  title       = "DDD with Province $\\times$ Industry Linear Trends",
  notes       = c(
    paste0(
      "Province $\\times$ cic2 linear time trends included as controls.",
      " City$\\times$year, industry$\\times$year, city$\\times$industry FEs.",
      " SE clustered at province$\\times$industry."
    ),
    "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
  ),
  tex     = TRUE,
  file    = file.path(output, "robust", "ddd_prov_ind_trends_R.tex"),
  replace = TRUE
)

cat("   Saved:", file.path(output, "robust", "ddd_prov_ind_trends_R.tex"), "\n")

# =============================================================================
# Step 5: Pre-trend tests with province x industry trends
# =============================================================================
cat("\n[Step 5] Event study pre-trend tests with prov x cic2 trends...\n")

# Build year dummies x1..x9 if not already present
# Convention (same as 03_event_study.R):
#   x1 = 1{year==2001}, x2 = 1{year==2002}, ..., x5 = 1{year==2005} (omitted base),
#   x6 = 1{year==2006}, ..., x9 = 1{year==2009}
years_seq <- sort(unique(dt$year))
year_labels <- seq_along(years_seq)
for (j in seq_along(years_seq)) {
  xvar <- paste0("x", j)
  if (!xvar %in% names(dt)) {
    dt[[xvar]] <- as.integer(dt$year == years_seq[j])
  }
}
cat("   Year dummies x1..x", length(years_seq), " cover years:",
    paste(years_seq, collapse=", "), "\n")

# Helper: build event-study dummies for one treatment arm
# pre1 (year==2005, relative -1) is omitted as the base period
make_evt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]
  G <- dt[[grp_var]]
  dt[[paste0(prefix, "pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix, "pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix, "pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix, "pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix, "pre1")]]  <- 0           # omitted base period
  dt[[paste0(prefix, "post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix, "post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix, "post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix, "post4")]] <- T * dt$x9 * G
  dt
}

# Pre-trend Wald test helper
pretrend_p <- function(fit, prefix) {
  vars  <- paste0(prefix, "pre", 2:5)
  found <- vars[vars %in% names(coef(fit))]
  if (length(found) < 2) {
    cat("    WARNING: fewer than 2 pre-period dummies found for prefix '",
        prefix, "' — p-value set to NA\n", sep = "")
    return(NA_real_)
  }
  as.numeric(wald(fit, found)["p"])
}

# Create all event dummies
cat("   Building event-study dummies...\n")
dt <- make_evt(dt, "CODTarget", "COD_only", "cod_only_")
dt <- make_evt(dt, "SO2Target", "SO2_only", "so2_only_")
dt <- make_evt(dt, "CODTarget", "both",     "cod_both_")
dt <- make_evt(dt, "SO2Target", "both",     "so2_both_")

prefixes    <- c("cod_only_", "so2_only_", "cod_both_", "so2_both_")
arm_labels  <- c("COD-only arm (CODTarget)",
                 "SO2-only arm (SO2Target)",
                 "Both arm (CODTarget)",
                 "Both arm (SO2Target)")

es_periods <- c("pre5","pre4","pre3","pre2","post1","post2","post3","post4")

build_fml_es_prov_ind <- function(y, ev_vars) {
  as.formula(paste0(
    y, " ~ ",
    paste(ev_vars, collapse = " + "),
    " + factor(prov):year_c:factor(cic2) | ",
    "city^year + cic2^year + city^cic2"
  ))
}

# Collect results
pretrend_results <- list()

for (y in outcomes) {
  cat("  Event study:", y, "\n")
  outcome_results <- list()

  for (k in seq_along(prefixes)) {
    pfx   <- prefixes[k]
    label <- arm_labels[k]
    ev_vars <- paste0(pfx, es_periods)
    # Keep only variables that actually exist in dt
    ev_vars <- ev_vars[ev_vars %in% names(dt)]

    cat("    Arm:", label, "| vars:", length(ev_vars), "...\n")
    t0 <- proc.time()["elapsed"]

    fit_es <- tryCatch(
      feols(
        build_fml_es_prov_ind(y, ev_vars),
        data    = dt,
        cluster = ~prov:cic2,
        warn    = FALSE,
        notes   = FALSE
      ),
      error = function(e) {
        cat("      ERROR:", conditionMessage(e), "\n")
        NULL
      }
    )

    t1 <- proc.time()["elapsed"]

    if (!is.null(fit_es)) {
      p_val <- pretrend_p(fit_es, pfx)
      cat("      Pre-trend p =", round(p_val, 4),
          " | Time:", round(t1 - t0, 1), "sec\n")
      if (pfx == "so2_only_" && y == "rprofit") {
        cat("      *** KEY DIAGNOSTIC: SO2-only rprofit pre-trend p =",
            round(p_val, 4),
            "(baseline: 0.012) ***\n")
      }
      outcome_results[[label]] <- list(
        outcome  = y,
        arm      = label,
        prefix   = pfx,
        pretrend_p = p_val,
        n        = nobs(fit_es)
      )
    } else {
      outcome_results[[label]] <- list(
        outcome  = y,
        arm      = label,
        prefix   = pfx,
        pretrend_p = NA_real_,
        n        = NA_integer_
      )
    }
  }
  pretrend_results[[y]] <- outcome_results
}

# Write pre-trend results to file
cat("\n   Writing pre-trend results to file...\n")
ptt_file <- file.path(output, "robust", "pretrend_prov_ind.txt")

sink(ptt_file)
cat("Pre-trend Tests: DDD with Province x Industry Linear Trends\n")
cat("============================================================\n")
cat("Date:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n\n")
cat("Model: feols(y ~ [event dummies] + factor(prov):year_c:factor(cic2)\n")
cat("            | city^year + cic2^year + city^cic2, cluster = ~prov:cic2)\n\n")
cat("Wald test H0: all pre-period interaction coefficients (pre2..pre5) = 0\n\n")
cat(sprintf("%-12s  %-35s  %10s  %10s\n",
            "Outcome", "Treatment Arm", "Pre-trend p", "N"))
cat(strrep("-", 75), "\n")

for (y in outcomes) {
  for (k in seq_along(prefixes)) {
    label <- arm_labels[k]
    res   <- pretrend_results[[y]][[label]]
    flag  <- ""
    if (!is.na(res$pretrend_p)) {
      if (res$pretrend_p < 0.01) flag <- " ***"
      else if (res$pretrend_p < 0.05) flag <- " **"
      else if (res$pretrend_p < 0.10) flag <- " *"
    }
    diagnostic_flag <- ""
    if (res$prefix == "so2_only_" && y == "rprofit") {
      diagnostic_flag <- "  << KEY DIAGNOSTIC (baseline: 0.012)"
    }
    cat(sprintf("%-12s  %-35s  %10s  %10s%s%s\n",
                y, label,
                ifelse(is.na(res$pretrend_p), "NA",
                       formatC(res$pretrend_p, digits=4, format="f")),
                ifelse(is.na(res$n), "NA", as.character(res$n)),
                flag, diagnostic_flag))
  }
}

cat("\n", strrep("-", 75), "\n")
cat("Signif. codes: *** p<0.01, ** p<0.05, * p<0.10\n\n")
cat("NOTE: Province x cic2 linear trends absorb province-industry-specific\n")
cat("differential growth. ~270 additional slope parameters included.\n")
cat("Compare pre-trend p-values to baseline (without prov x ind trends).\n")
sink()

cat("   Saved:", ptt_file, "\n")

# Also print to console
writeLines(readLines(ptt_file))

# =============================================================================
# Step 6: Document collinearity
# =============================================================================
cat("\n[Step 6] Collinearity diagnostics...\n")

coll_file <- file.path(output, "robust", "collinearity_prov_ind.txt")
sink(coll_file)
cat("Collinearity Diagnostics: DDD with Province x Industry Linear Trends\n")
cat("======================================================================\n")
cat("Date:", format(Sys.time(), "%Y-%m-%d %H:%M:%S"), "\n\n")
cat("Model includes ~270 factor(prov):year_c:factor(cic2) slope parameters.\n")
cat("Dropped/collinear variables are reported per outcome below.\n\n")

for (i in seq_along(outcomes)) {
  y   <- outcomes[i]
  fit <- fits_prov_ind[[i]]
  cat("Outcome:", y, "\n")
  if (is.null(fit)) {
    cat("  FAILED TO ESTIMATE\n\n")
    next
  }
  dropped <- fit$collin.var
  if (!is.null(dropped) && length(dropped) > 0) {
    cat("  Dropped due to collinearity (", length(dropped), "):\n", sep = "")
    for (v in dropped) cat("    -", v, "\n")
    if (length(dropped) > 20) {
      cat("  WARNING: High collinearity — ", length(dropped),
          " variables dropped.\n",
          "  Consider whether prov x cic2 trends are too absorptive.\n",
          sep = "")
    }
  } else {
    cat("  No collinear variables detected.\n")
  }
  cat("  N obs:", nobs(fit), "\n\n")
}

# Check R warnings from this session
w <- warnings()
if (length(w) > 0) {
  cat("R warnings from this session:\n")
  print(w)
} else {
  cat("No R warnings recorded.\n")
}
sink()

cat("   Saved:", coll_file, "\n")

# Print collinearity summary to console
for (i in seq_along(outcomes)) {
  y   <- outcomes[i]
  fit <- fits_prov_ind[[i]]
  if (is.null(fit)) next
  dropped <- fit$collin.var
  if (!is.null(dropped) && length(dropped) > 0) {
    cat("  [collinearity]", y, ": dropped", length(dropped), "variable(s)\n")
    if (length(dropped) > 20) {
      cat("  WARNING: High collinearity for", y, "—",
          length(dropped), "variables dropped.\n")
    }
  }
}

# =============================================================================
# Done
# =============================================================================
cat("\n============================================================\n")
cat("10_prov_ind_trends.R: COMPLETE\n")
cat("Outputs:\n")
cat("  ", file.path(output, "robust", "ddd_prov_ind_trends_R.tex"), "\n")
cat("  ", file.path(output, "robust", "pretrend_prov_ind.txt"),     "\n")
cat("  ", file.path(output, "robust", "collinearity_prov_ind.txt"), "\n")
cat("============================================================\n")
