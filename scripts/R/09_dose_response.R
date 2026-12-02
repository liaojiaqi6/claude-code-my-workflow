# =============================================================================
# 09_dose_response.R
# Quantile dose-response identification strategy
# Bins cities into COD/SO2 target quartiles (within province), Q1 = reference
# =============================================================================

library(data.table)
library(fixest)
library(ggplot2)
library(patchwork)

# -----------------------------------------------------------------------------
# Paths (set in 00_master.R)
# -----------------------------------------------------------------------------
# data   <- ...
# output <- ...

# -----------------------------------------------------------------------------
# Load data
# -----------------------------------------------------------------------------
dt <- readRDS(file.path(data, "analysis_sample.rds"))
setDT(dt)

outcomes <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")

# =============================================================================
# Step 1: Create quartile bins (within province)
# =============================================================================
# Use rank-based binning to handle ties (quantile breaks may not be unique)
dt[, COD_q := as.integer(cut(frank(CODTarget, ties.method = "first") / .N,
                              c(0, .25, .5, .75, 1.0),
                              labels = FALSE, include.lowest = TRUE)), by = prov]

dt[, SO2_q := as.integer(cut(frank(SO2Target, ties.method = "first") / .N,
                              c(0, .25, .5, .75, 1.0),
                              labels = FALSE, include.lowest = TRUE)), by = prov]

# =============================================================================
# Step 2: Create treatment interactions (Q1 = reference)
# =============================================================================

# COD dose-response for COD-only industries
dt[, COD_Q2_Post_CODonly := (COD_q == 2L) * Post * COD_only]
dt[, COD_Q3_Post_CODonly := (COD_q == 3L) * Post * COD_only]
dt[, COD_Q4_Post_CODonly := (COD_q == 4L) * Post * COD_only]

# SO2 dose-response for SO2-only industries
dt[, SO2_Q2_Post_SO2only := (SO2_q == 2L) * Post * SO2_only]
dt[, SO2_Q3_Post_SO2only := (SO2_q == 3L) * Post * SO2_only]
dt[, SO2_Q4_Post_SO2only := (SO2_q == 4L) * Post * SO2_only]

# Clean Q4-vs-Q1 binary DiD variable (used after subsetting to Q1 & Q4)
dt[, Q4vsQ1_COD := as.integer(COD_q == 4L) * Post * COD_only]

# =============================================================================
# Helper functions (same pattern as 07_binary_target_did.R)
# =============================================================================

make_evt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]
  G <- dt[[grp_var]]
  dt[[paste0(prefix, "pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix, "pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix, "pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix, "pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix, "pre1")]]  <- 0
  dt[[paste0(prefix, "post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix, "post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix, "post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix, "post4")]] <- T * dt$x9 * G
  dt
}

pretrend_p <- function(fit, prefix) {
  vars  <- paste0(prefix, "pre", 2:5)
  found <- vars[vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

extract_coefs <- function(fit, prefix) {
  nms <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf  <- coef(fit)
  se_ <- se(fit)
  ci  <- confint(fit)
  ref <- data.frame(
    term       = paste0(prefix, "pre1"),
    estimate   = 0,
    std.error  = 0,
    conf.low   = 0,
    conf.high  = 0,
    t_index    = 5,
    stringsAsFactors = FALSE
  )
  rows <- lapply(seq_along(nms), function(i) {
    nm <- nms[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(
      term      = nm,
      estimate  = cf[nm],
      std.error = se_[nm],
      conf.low  = ci[nm, 1],
      conf.high = ci[nm, 2],
      t_index   = c(1:4, 6:9)[i],
      stringsAsFactors = FALSE
    )
  })
  rows <- do.call(rbind, c(rows, list(ref)))
  rows[order(rows$t_index), ]
}

plot_es <- function(df, label, p_val, main = "") {
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val))
  ggplot(df, aes(x = t_index, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_vline(xintercept = 5.5, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(aes(ymin = conf.low, ymax = conf.high), alpha = 0.15, fill = "steelblue") +
    geom_line(color = "steelblue", linewidth = 0.7) +
    geom_point(color = "steelblue", size = 2) +
    scale_x_continuous(
      breaks = 1:9,
      labels = c("2001", "2002", "2003", "2004", "2005", "2006", "2007", "2008", "2009")
    ) +
    labs(title = paste0(label, "  [p=", p_str, "]"), x = NULL, y = "Coefficient") +
    theme_bw(base_size = 9) +
    theme(plot.title = element_text(size = 8))
}

# =============================================================================
# Step 3: Full dose-response table (Q2 / Q3 / Q4 coefficients)
# =============================================================================

fe_spec <- "city^year + cic2^year + city^cic2"
cl_spec <- "~prov:cic2"

fits_dr <- lapply(outcomes, function(y) {
  fml_dr <- as.formula(paste0(
    y, " ~ COD_Q2_Post_CODonly + COD_Q3_Post_CODonly + COD_Q4_Post_CODonly +",
    "SO2_Q2_Post_SO2only + SO2_Q3_Post_SO2only + SO2_Q4_Post_SO2only | ", fe_spec
  ))
  feols(fml_dr, data = dt, cluster = as.formula(cl_spec))
})
names(fits_dr) <- outcomes

dir.create(file.path(output, "robust"), showWarnings = FALSE, recursive = TRUE)

etable(
  fits_dr,
  file      = file.path(output, "robust", "ddd_dose_response_R.tex"),
  title     = "Dose-Response: COD and SO2 Target Quartiles (Q1 = Reference)",
  style.tex = style.tex("aer"),
  replace   = TRUE
)

message("Exported: ddd_dose_response_R.tex")

# =============================================================================
# Step 4: Clean Q4-vs-Q1 DiD (restrict to Q1 and Q4 cities)
# =============================================================================

dt_q4q1 <- dt[COD_q %in% c(1L, 4L)]
dt_q4q1[, Q4_Post_CODonly := (COD_q == 4L) * Post * COD_only]

fits_q4q1 <- lapply(outcomes, function(y) {
  fml_q4q1 <- as.formula(paste0(
    y, " ~ Q4_Post_CODonly | ", fe_spec
  ))
  feols(fml_q4q1, data = dt_q4q1, cluster = as.formula(cl_spec))
})
names(fits_q4q1) <- outcomes

etable(
  fits_q4q1,
  file      = file.path(output, "robust", "ddd_q4q1_R.tex"),
  title     = "Clean DiD: Q4 vs Q1 COD Target Cities (COD-Only Industries)",
  style.tex = style.tex("aer"),
  replace   = TRUE
)

message("Exported: ddd_q4q1_R.tex")

# =============================================================================
# Step 5: Monotonicity coefficient plot (lnemp and rprofit)
# =============================================================================

plot_outcomes <- c("lnemp", "rprofit")
plot_labels   <- c("Log Employment", "Return on Assets (Profit)")

mono_plots <- lapply(seq_along(plot_outcomes), function(i) {
  y    <- plot_outcomes[i]
  fit  <- fits_dr[[y]]
  cf   <- coef(fit)
  ci   <- confint(fit)

  q_vars <- paste0("COD_Q", 2:4, "_Post_CODonly")
  found  <- q_vars[q_vars %in% names(cf)]

  df_ref <- data.frame(
    quartile  = 1L,
    estimate  = 0,
    conf.low  = 0,
    conf.high = 0,
    stringsAsFactors = FALSE
  )

  df_qs <- do.call(rbind, lapply(seq_along(found), function(j) {
    nm <- found[j]
    data.frame(
      quartile  = j + 1L,
      estimate  = cf[nm],
      conf.low  = ci[nm, 1],
      conf.high = ci[nm, 2],
      stringsAsFactors = FALSE
    )
  }))

  df_mono <- rbind(df_ref, df_qs)

  ggplot(df_mono, aes(x = quartile, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(aes(ymin = conf.low, ymax = conf.high), alpha = 0.15, fill = "steelblue") +
    geom_line(color = "steelblue", linewidth = 0.8) +
    geom_point(color = "steelblue", size = 3) +
    scale_x_continuous(breaks = 1:4, labels = paste0("Q", 1:4)) +
    labs(
      title = plot_labels[i],
      x     = "COD Target Quartile (Q1 = Reference)",
      y     = "Coefficient"
    ) +
    theme_bw(base_size = 10) +
    theme(plot.title = element_text(size = 9, face = "bold"))
})

mono_combined <- mono_plots[[1]] + mono_plots[[2]] +
  plot_annotation(
    title    = "Dose-Response: Effect by COD Target Quartile (COD-Only Industries)",
    subtitle = "Q1 (lowest target) = reference; 95% CI shown",
    theme    = theme(
      plot.title    = element_text(size = 11, face = "bold"),
      plot.subtitle = element_text(size = 9)
    )
  )

ggsave(
  filename = file.path(output, "robust", "dose_response_plot.png"),
  plot     = mono_combined,
  width    = 10,
  height   = 4.5,
  dpi      = 300
)

message("Exported: dose_response_plot.png")

# =============================================================================
# Step 6: Pre-trend tests and event study for Q4 vs Q1
# =============================================================================

# Add COD_q4flag for use in make_evt
dt_q4q1[, COD_q4flag := as.numeric(COD_q == 4L)]

# Build event-study dummies
dt_q4q1 <- make_evt(dt_q4q1, "COD_q4flag", "COD_only", "Q4CODonly")

es_outcomes <- c("lnemp", "lnoutput", "rprofit", "rva")
es_labels   <- c("Log Employment", "Log Output", "Return on Assets", "Log Value Added")

evt_vars <- paste0("Q4CODonly", c(paste0("pre", 5:2), paste0("post", 1:4)))

pretrend_results <- list()
es_plots         <- list()

for (i in seq_along(es_outcomes)) {
  y <- es_outcomes[i]

  # Build formula: pre1 omitted (reference), pre5 through post4 included
  fml_es <- as.formula(paste0(
    y, " ~ ",
    paste(evt_vars, collapse = " + "),
    " | ", fe_spec
  ))

  fit_es <- feols(fml_es, data = dt_q4q1, cluster = as.formula(cl_spec))

  # Pre-trend p-value (joint test of pre2, pre3, pre4, pre5)
  p_val <- pretrend_p(fit_es, "Q4CODonly")
  pretrend_results[[y]] <- p_val

  # Extract coefficients
  df_es <- extract_coefs(fit_es, "Q4CODonly")

  # Event study plot
  p_es <- plot_es(df_es, label = paste0(es_labels[i], " — Q4 vs Q1"), p_val = p_val)
  es_plots[[y]] <- p_es

  ggsave(
    filename = file.path(output, "robust", paste0("ES_", y, "_q4q1.png")),
    plot     = p_es,
    width    = 7,
    height   = 4,
    dpi      = 300
  )

  message("Exported: ES_", y, "_q4q1.png")
}

# Export pre-trend p-values to text file
pretrend_lines <- c(
  "Pre-trend test p-values: Q4 vs Q1 COD target event study",
  paste0(rep("=", 55), collapse = ""),
  ""
)
for (y in es_outcomes) {
  p_val <- pretrend_results[[y]]
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.4f", p_val))
  pretrend_lines <- c(pretrend_lines, paste0(y, ": p = ", p_str))
}

writeLines(
  pretrend_lines,
  con = file.path(output, "robust", "pretrend_dose_response.txt")
)

message("Exported: pretrend_dose_response.txt")
message("09_dose_response.R complete.")
