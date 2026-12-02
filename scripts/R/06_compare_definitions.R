#=====================================================#
# 06_compare_definitions.R
# Compare Def 1 (old hardcoded) vs Def 2 (data-driven)
#
# Def 1 (hardcoded):
#   SO2 = {25,26,31,32,33}
#   COD = {13,14,15,17,22,26,27}
#   Both = {26}; COD_only = {13,14,15,17,22,27}; SO2_only = {25,31,32,33}
#
# Def 2 (data-driven, in analysis_sample.rds):
#   SO2_emis_4==4: {17,22,25,26,31,32,33}
#   COD_emis_4==4: {13,14,15,17,22,26,32}
#   Both = {17,22,26,32}; COD_only = {13,14,15}; SO2_only = {25,31,33}
#
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/def1/ddd_def1_R.tex
#          ${output}/def1/ddd_def1_trends_R.tex
#          ${output}/def1/pretrend_def1.txt
#          ${output}/def1/ES_lnemp_def1.png
#          ${output}/def1/ES_lnoutput_def1.png
#=====================================================#

cat("\n--- 06_compare_definitions.R ---\n")
t0 <- proc.time()

dt_base2 <- readRDS(file.path(data, "analysis_sample.rds"))
dir.create(file.path(output, "def1"), showWarnings = FALSE)

outcomes     <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
fe_str       <- "city^year + cic2^year + city^cic2"
cluster_str  <- ~prov:cic2

# ---- Helpers (shared with other scripts) ----

make_event_dummies_local <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]; G <- dt[[grp_var]]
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

pretrend_p_local <- function(fit, prefix) {
  pre_vars <- paste0(prefix, "pre", 2:5)
  found    <- pre_vars[pre_vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}

extract_coefs_local <- function(fit, prefix) {
  var_names <- paste0(prefix, c(paste0("pre", 5:2), paste0("post", 1:4)))
  cf <- coef(fit); se_ <- se(fit); ci <- confint(fit)
  ref_row <- data.frame(term = paste0(prefix, "pre1"),
                        estimate = 0, std.error = 0,
                        conf.low = 0, conf.high = 0,
                        t_index = 5, stringsAsFactors = FALSE)
  rows <- lapply(seq_along(var_names), function(i) {
    nm <- var_names[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(term = nm, estimate = cf[nm], std.error = se_[nm],
               conf.low = ci[nm, 1], conf.high = ci[nm, 2],
               t_index = c(1:4, 6:9)[i], stringsAsFactors = FALSE)
  })
  rows <- do.call(rbind, c(rows, list(ref_row)))
  rows[order(rows$t_index), ]
}

plot_es_local <- function(coef_df, group_label, p_val, title_str) {
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val))
  ggplot(coef_df, aes(x = t_index, y = estimate)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_vline(xintercept = 5.5, linetype = "dashed", color = "#008080", linewidth = 0.4) +
    geom_ribbon(aes(ymin = conf.low, ymax = conf.high), alpha = 0.15, fill = "steelblue") +
    geom_line(color = "steelblue", linewidth = 0.7) +
    geom_point(color = "steelblue", size = 2) +
    scale_x_continuous(breaks = 1:9,
                       labels = c("2001","2002","2003","2004","2005",
                                  "2006","2007","2008","2009")) +
    labs(title = paste0(group_label, "  [p = ", p_str, "]"),
         x = NULL, y = "Coefficient") +
    theme_bw(base_size = 9) +
    theme(plot.title = element_text(size = 8))
}

#==============================================================#
# Build Def 1 dataset
#==============================================================#
cat("Building Def 1 dataset...\n")

dt1 <- copy(dt_base2)

# Override group indicators with hardcoded Def 1
dt1[, SO2     := as.integer(cic2 %in% c(25L, 26L, 31L, 32L, 33L))]
dt1[, COD     := as.integer(cic2 %in% c(13L, 14L, 15L, 17L, 22L, 26L, 27L))]
dt1[, both     := as.integer(COD == 1L & SO2 == 1L)]   # only {26}
dt1[, COD_only := as.integer(COD == 1L & SO2 == 0L)]   # {13,14,15,17,22,27}
dt1[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]   # {25,31,32,33}

cat(sprintf("Def 1 groups: Both={%s}  COD_only={%s}  SO2_only={%s}\n",
  paste(sort(unique(dt1[both==1, cic2])), collapse=","),
  paste(sort(unique(dt1[COD_only==1, cic2])), collapse=","),
  paste(sort(unique(dt1[SO2_only==1, cic2])), collapse=",")))

# Rebuild treatment interactions
dt1[, CODTarget_Post_both     := CODTarget * Post * both]
dt1[, SO2Target_Post_both     := SO2Target * Post * both]
dt1[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt1[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

# Rebuild event dummies (x1–x9 year dummies already in dt_base2)
dt1 <- make_event_dummies_local(dt1, "CODTarget", "both",     "COD_both")
dt1 <- make_event_dummies_local(dt1, "SO2Target", "both",     "SO2_both")
dt1 <- make_event_dummies_local(dt1, "CODTarget", "COD_only", "COD_only")
dt1 <- make_event_dummies_local(dt1, "SO2Target", "SO2_only", "SO2_only")

# Province × group linear trends (year_c already in dt_base2)
treat_vars <- c("CODTarget_Post_both", "SO2Target_Post_both",
                "CODTarget_Post_COD_only", "SO2Target_Post_SO2_only")
trends_terms <- c("factor(prov):year_c:both",
                  "factor(prov):year_c:COD_only",
                  "factor(prov):year_c:SO2_only")

coef_labels <- c(
  "CODTarget_Post_both"     = "COD target $\\times$ Post $\\times$ Both",
  "SO2Target_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both",
  "CODTarget_Post_COD_only" = "COD target $\\times$ Post $\\times$ COD only",
  "SO2Target_Post_SO2_only" = "SO2 target $\\times$ Post $\\times$ SO2 only"
)

build_fml <- function(y, extra_rhs = NULL) {
  rhs <- paste(treat_vars, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

#==============================================================#
# DDD tables: no trends + with trends
#==============================================================#

run_export <- function(dt, extra_rhs, outfile, title_str, note_extra = "") {
  fits <- lapply(setNames(outcomes, c("ln(Emp)", "ln(Output)", "ln(Sales)",
                                      "Real Profit", "Real VA")),
                 function(y) feols(build_fml(y, extra_rhs), data = dt, vcov = cluster_str))
  notes_vec <- c(
    paste0(note_extra,
           " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry",
           " FEs absorbed. SE clustered at province$\\\\times$industry."),
    "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
  )
  etable(fits,
         keep    = paste0("%", treat_vars),
         dict    = coef_labels,
         se.below = TRUE,
         signif.code = c("***" = 0.01, "**" = 0.05, "*" = 0.1),
         fitstat = c("n", "wr2"),
         title   = title_str,
         notes   = notes_vec,
         tex     = TRUE,
         file    = outfile,
         replace = TRUE)
  cat("Exported:", outfile, "\n")
  fits
}

cat("\n--- Def 1: No trends ---\n")
fits_def1_notrd <- run_export(
  dt1, NULL,
  outfile   = file.path(output, "def1", "ddd_def1_R.tex"),
  title_str = "Def 1 (Hardcoded): DDD Results, No Province Trends",
  note_extra = "Def 1: SO2=\\{25,26,31,32,33\\}, COD=\\{13,14,15,17,22,26,27\\}, Both=\\{26\\}."
)

cat("\n--- Def 1: With province x group trends ---\n")
fits_def1_trend <- run_export(
  dt1, trends_terms,
  outfile   = file.path(output, "def1", "ddd_def1_trends_R.tex"),
  title_str = "Def 1 (Hardcoded): DDD Results, Province$\\times$Group Trends",
  note_extra = "Def 1: SO2=\\{25,26,31,32,33\\}, COD=\\{13,14,15,17,22,26,27\\}, Both=\\{26\\}. Province$\\\\times$group trends added."
)

#==============================================================#
# Pre-trend tests: Def 1
#==============================================================#
cat("\n--- Pre-trend tests: Def 1 ---\n")

event_vars_def1 <- c(
  paste0("COD_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_both",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("COD_only",  c(paste0("pre",  5:1), paste0("post", 1:4))),
  paste0("SO2_only",  c(paste0("pre",  5:1), paste0("post", 1:4)))
)

sink(file.path(output, "def1", "pretrend_def1.txt"))
cat("Def 1 Pre-trend F-test p-values (Old Hardcoded Classification)\n")
cat("SO2={25,26,31,32,33}; COD={13,14,15,17,22,26,27}; Both={26}\n")
cat(strrep("=", 60), "\n")
sink()

pretrend_results_def1 <- list()

for (y in outcomes) {
  for (spec in c("notrend", "trend")) {
    ev_ref  <- event_vars_def1[!grepl("pre1$", event_vars_def1)]
    extra   <- if (spec == "trend") trends_terms else NULL
    rhs_ev  <- paste(ev_ref, collapse = " + ")
    if (!is.null(extra)) rhs_ev <- paste(rhs_ev, paste(extra, collapse = " + "), sep = " + ")
    fml_es  <- as.formula(paste0(y, " ~ ", rhs_ev, " | ", fe_str))
    fit_es  <- feols(fml_es, data = dt1, vcov = cluster_str)

    p_cb <- pretrend_p_local(fit_es, "COD_both")
    p_sb <- pretrend_p_local(fit_es, "SO2_both")
    p_co <- pretrend_p_local(fit_es, "COD_only")
    p_so <- pretrend_p_local(fit_es, "SO2_only")

    key <- paste0(y, "_", spec)
    pretrend_results_def1[[key]] <- list(
      y = y, spec = spec,
      COD_both = p_cb, SO2_both = p_sb,
      COD_only = p_co, SO2_only = p_so
    )

    slabel <- if (spec == "notrend") "No province trends" else "With province x group trends"
    sink(file.path(output, "def1", "pretrend_def1.txt"), append = TRUE)
    cat(sprintf("\n[%s — %s]\n", y, slabel))
    cat(sprintf("  COD x Both:  p = %.4f\n", p_cb))
    cat(sprintf("  SO2 x Both:  p = %.4f\n", p_sb))
    cat(sprintf("  COD only:    p = %.4f\n", p_co))
    cat(sprintf("  SO2 only:    p = %.4f\n", p_so))
    sink()

    # Event study plots for key outcomes (no trends spec only)
    if (spec == "notrend" && y %in% c("lnemp", "lnoutput", "rprofit", "rva")) {
      panels <- list(
        plot_es_local(extract_coefs_local(fit_es, "COD_only"),  "COD only",       p_co, y),
        plot_es_local(extract_coefs_local(fit_es, "SO2_only"),  "SO2 only",       p_so, y),
        plot_es_local(extract_coefs_local(fit_es, "COD_both"),  "Both (COD tgt)", p_cb, y),
        plot_es_local(extract_coefs_local(fit_es, "SO2_both"),  "Both (SO2 tgt)", p_sb, y)
      )
      fig <- wrap_plots(panels, ncol = 2) +
        plot_annotation(title = paste0("Def 1 Event Study: ", y),
                        theme = theme(plot.title = element_text(size = 10)))
      ggsave(file.path(output, "def1", paste0("ES_", y, "_def1.png")),
             fig, width = 9, height = 6, dpi = 150)
      cat("  Saved ES_", y, "_def1.png\n", sep = "")
    }
  }
}

cat("Saved pretrend_def1.txt\n")

#==============================================================#
# Print summary comparison: Def 1 vs Def 2 (no trends)
#==============================================================#
cat("\n--- Summary: Pre-trend p-values (no trends) ---\n")
cat(sprintf("%-10s  %12s  %12s  %12s  %12s\n",
            "Outcome", "COD_only(D1)", "COD_only(D2)", "SO2_only(D1)", "SO2_only(D2)"))

# Load Def 2 pre-trend values from file
def2_lines <- readLines(file.path(output, "baseline", "ES_pretrend_R.txt"))

extract_p <- function(lines, outcome, group) {
  # Find the block for this outcome (no trends) and group
  out_pattern <- paste0("\\[", outcome, " — No province trends\\]")
  grp_pattern <- paste0(group, ":.*p = ([0-9.]+)")
  in_block <- FALSE
  for (line in lines) {
    if (grepl(out_pattern, line)) { in_block <- TRUE; next }
    if (in_block && grepl("^\\[", line)) in_block <- FALSE
    if (in_block && grepl(grp_pattern, line)) {
      m <- regmatches(line, regexpr("[0-9]+\\.[0-9]+", line))
      return(as.numeric(m))
    }
  }
  NA_real_
}

for (y in outcomes) {
  r <- pretrend_results_def1[[paste0(y, "_notrend")]]
  co_d2 <- extract_p(def2_lines, y, "COD only")
  so_d2 <- extract_p(def2_lines, y, "SO2 only")
  cat(sprintf("%-10s  %12.4f  %12.4f  %12.4f  %12.4f\n",
              y, r$COD_only, co_d2, r$SO2_only, so_d2))
}

cat(sprintf("\n06_compare_definitions.R complete (%.1f s)\n",
            (proc.time() - t0)["elapsed"]))
