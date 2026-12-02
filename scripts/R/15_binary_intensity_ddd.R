#=====================================================#
# 15_binary_intensity_ddd.R
# Continuous DDD with emission-intensity industry classification (I1)
#   Treatment: continuous city-level reduction target (trimmed 10% tails)
#   Industry:  SO2 = intensity Q4, COD = intensity Q4 (both per-output)
#   Groups: COD_only={13,14,15,27}, SO2_only={25,31,32,33}, both={22,26,28}
#   Main spec excludes "both" group for clean identification
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/binary_intensity/ddd_main_R.tex
#          ${output}/binary_intensity/ddd_main_notrend_R.tex
#          ${output}/binary_intensity/ddd_placebo_R.tex
#          ${output}/binary_intensity/ddd_full_R.tex
#          ${output}/binary_intensity/pretrend_binary_intensity.txt
#          ${figures}/ES_binary_intensity_*.png
#=====================================================#

cat("\n--- 15_binary_intensity_ddd.R ---\n")
t0 <- proc.time()

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes   <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
out_labels <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

outdir <- file.path(output, "binary_intensity")
dir.create(outdir, showWarnings = FALSE, recursive = TRUE)

# ---- Helpers ----
make_evt <- function(dt, tgt_var, grp_var, prefix) {
  T <- dt[[tgt_var]]; G <- dt[[grp_var]]
  dt[[paste0(prefix,"pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix,"pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix,"pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix,"pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix,"pre1")]]  <- 0
  dt[[paste0(prefix,"post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix,"post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix,"post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix,"post4")]] <- T * dt$x9 * G
  dt
}
pretrend_p <- function(fit, prefix) {
  vars <- paste0(prefix, "pre", 2:5)
  found <- vars[vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found)["p"])
}
extract_coefs <- function(fit, prefix) {
  nms <- paste0(prefix, c(paste0("pre",5:2), paste0("post",1:4)))
  cf <- coef(fit); se_ <- se(fit); ci <- confint(fit)
  ref <- data.frame(term=paste0(prefix,"pre1"), estimate=0, std.error=0,
                    conf.low=0, conf.high=0, t_index=5, stringsAsFactors=FALSE)
  rows <- lapply(seq_along(nms), function(i) {
    nm <- nms[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(term=nm, estimate=cf[nm], std.error=se_[nm],
               conf.low=ci[nm,1], conf.high=ci[nm,2],
               t_index=c(1:4,6:9)[i], stringsAsFactors=FALSE)
  })
  rows <- do.call(rbind, c(rows, list(ref)))
  rows[order(rows$t_index), ]
}
plot_es <- function(df, label, p_val) {
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val))
  ggplot(df, aes(x=t_index, y=estimate)) +
    geom_hline(yintercept=0, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_vline(xintercept=5.5, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_ribbon(aes(ymin=conf.low, ymax=conf.high), alpha=0.15, fill="steelblue") +
    geom_line(color="steelblue", linewidth=0.7) +
    geom_point(color="steelblue", size=2) +
    scale_x_continuous(breaks=1:9, labels=2001:2009) +
    labs(title=paste0(label,"  [pre-trend p=",p_str,"]"), x=NULL, y="Coefficient") +
    theme_bw(base_size=9) + theme(plot.title=element_text(size=8))
}

build_fml <- function(y, tvars, extra_rhs = NULL) {
  rhs <- paste(tvars, collapse = " + ")
  if (!is.null(extra_rhs)) rhs <- paste(rhs, paste(extra_rhs, collapse = " + "), sep = " + ")
  as.formula(paste0(y, " ~ ", rhs, " | ", fe_str))
}

# ================================================================
# PART 1: Data preparation
# ================================================================
cat("\n=== Part 1: Data prep ===\n")
dt <- copy(dt_base)

# -- Industry classification: emission intensity Q4 for both pollutants --
dt[, SO2_int      := as.integer(SO2_output_4 == 4L)]
dt[, COD_int      := as.integer(COD_output_4 == 4L)]
dt[, both_int     := as.integer(COD_int == 1L & SO2_int == 1L)]
dt[, COD_only_int := as.integer(COD_int == 1L & SO2_int == 0L)]
dt[, SO2_only_int := as.integer(SO2_int == 1L & COD_int == 0L)]

cat(sprintf("Intensity groups: SO2_int={%s}  COD_int={%s}  both_int={%s}  COD_only_int={%s}  SO2_only_int={%s}\n",
  paste(sort(unique(dt[SO2_int==1, cic2])), collapse=","),
  paste(sort(unique(dt[COD_int==1, cic2])), collapse=","),
  paste(sort(unique(dt[both_int==1, cic2])), collapse=","),
  paste(sort(unique(dt[COD_only_int==1, cic2])), collapse=","),
  paste(sort(unique(dt[SO2_only_int==1, cic2])), collapse=",")))

cat(sprintf("Firm-year obs: SO2_only_int=%d  COD_only_int=%d  both_int=%d  neither=%d\n",
  sum(dt$SO2_only_int), sum(dt$COD_only_int), sum(dt$both_int),
  nrow(dt) - sum(dt$SO2_int | dt$COD_int)))

# -- Trim 10% tails on city-level targets --
city_tgt <- unique(dt[, .(city, SO2Target, CODTarget)])
so2_lo <- quantile(city_tgt$SO2Target, 0.10, na.rm = TRUE)
so2_hi <- quantile(city_tgt$SO2Target, 0.90, na.rm = TRUE)
cod_lo <- quantile(city_tgt$CODTarget, 0.10, na.rm = TRUE)
cod_hi <- quantile(city_tgt$CODTarget, 0.90, na.rm = TRUE)
n_before <- nrow(dt)
dt <- dt[SO2Target >= so2_lo & SO2Target <= so2_hi &
         CODTarget >= cod_lo & CODTarget <= cod_hi]
cat(sprintf("Trim 10%%: SO2 [%.1f, %.1f], COD [%.1f, %.1f] -> %d/%d obs, %d cities\n",
            so2_lo, so2_hi, cod_lo, cod_hi, nrow(dt), n_before, dt[, uniqueN(city)]))

# -- DDD interactions (main): continuous target x post x industry group --
dt[, CODTgt_Post_CODonly := CODTarget * Post * COD_only_int]
dt[, SO2Tgt_Post_SO2only := SO2Target * Post * SO2_only_int]

# -- DDD interactions (full, incl. both) --
dt[, CODTgt_Post_both := CODTarget * Post * both_int]
dt[, SO2Tgt_Post_both := SO2Target * Post * both_int]

# -- Cross-placebo (falsification) --
dt[, CODTgt_Post_SO2only := CODTarget * Post * SO2_only_int]
dt[, SO2Tgt_Post_CODonly := SO2Target * Post * COD_only_int]

# -- Province x group linear trends --
trends_main <- c("factor(prov):year_c:COD_only_int",
                 "factor(prov):year_c:SO2_only_int")
trends_full <- c("factor(prov):year_c:both_int",
                 "factor(prov):year_c:COD_only_int",
                 "factor(prov):year_c:SO2_only_int")

# ================================================================
# PART 2: Main DDD (excl. "both" group)
# ================================================================
cat("\n=== Part 2: Main DDD (excl. both) ===\n")

treat_main <- c("CODTgt_Post_CODonly", "SO2Tgt_Post_SO2only")

coef_labels_main <- c(
  "CODTgt_Post_CODonly" = "COD target $\\times$ Post $\\times$ COD-intensive",
  "SO2Tgt_Post_SO2only" = "SO2 target $\\times$ Post $\\times$ SO2-intensive"
)

# (A) No province trends
fits_main_nt <- lapply(setNames(outcomes, out_labels),
  function(y) feols(build_fml(y, treat_main), data=dt, vcov=cluster_str))

etable(fits_main_nt,
       keep = paste0("%", treat_main), dict = coef_labels_main,
       se.below = TRUE, signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title = "Continuous DDD with Emission Intensity (Excl.~Both, No Trends)",
       notes = c(
         paste0("Continuous city-level reduction target (\\% cut). Emission intensity Q4 for both pollutants.",
                " 10\\% tail trimming on targets.",
                " No province$\\\\times$group trends.",
                " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry FEs.",
                " SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"),
       tex = TRUE,
       file = file.path(outdir, "ddd_main_notrend_R.tex"), replace = TRUE)
cat("Exported: ddd_main_notrend_R.tex\n")

# (B) With province x group trends
fits_main <- lapply(setNames(outcomes, out_labels),
  function(y) feols(build_fml(y, treat_main, trends_main), data=dt, vcov=cluster_str))

etable(fits_main,
       keep = paste0("%", treat_main), dict = coef_labels_main,
       se.below = TRUE, signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title = "Continuous DDD with Emission Intensity (Excl.~Both, With Trends)",
       notes = c(
         paste0("Continuous city-level reduction target (\\% cut). Emission intensity Q4 for both pollutants.",
                " 10\\% tail trimming on targets.",
                " Province$\\\\times$group linear trends included.",
                " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry FEs.",
                " SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"),
       tex = TRUE,
       file = file.path(outdir, "ddd_main_R.tex"), replace = TRUE)
cat("Exported: ddd_main_R.tex\n")

# ================================================================
# PART 3: Cross-placebo falsification
# ================================================================
cat("\n=== Part 3: Cross-placebo falsification ===\n")

treat_falsif <- c(treat_main,
                  "CODTgt_Post_SO2only", "SO2Tgt_Post_CODonly")

coef_labels_falsif <- c(coef_labels_main,
  "CODTgt_Post_SO2only" = "COD target $\\times$ Post $\\times$ SO2-intensive [placebo]",
  "SO2Tgt_Post_CODonly" = "SO2 target $\\times$ Post $\\times$ COD-intensive [placebo]"
)

fits_falsif <- lapply(setNames(outcomes, out_labels),
  function(y) feols(build_fml(y, treat_falsif, trends_main), data=dt, vcov=cluster_str))

etable(fits_falsif,
       keep = paste0("%", treat_falsif), dict = coef_labels_falsif,
       se.below = TRUE, signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title = "Falsification: Cross-Pollutant Placebo Test",
       notes = c(
         paste0("Placebo rows test whether the wrong target affects the wrong industry.",
                " If identification is valid, placebo coefficients should be near zero.",
                " Province$\\\\times$group trends. SE clustered at province$\\\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"),
       tex = TRUE,
       file = file.path(outdir, "ddd_placebo_R.tex"), replace = TRUE)
cat("Exported: ddd_placebo_R.tex\n")

# ================================================================
# PART 4: Full DDD (incl. "both" group)
# ================================================================
cat("\n=== Part 4: Full DDD (incl. both) ===\n")

n_both <- dt[, uniqueN(cic2[both_int == 1])]
cat(sprintf("Industries in both_int: %d\n", n_both))

if (n_both > 0) {
  treat_full <- c("CODTgt_Post_both", "SO2Tgt_Post_both",
                  "CODTgt_Post_CODonly", "SO2Tgt_Post_SO2only")

  coef_labels_full <- c(
    "CODTgt_Post_both"     = "COD target $\\times$ Post $\\times$ Both (intensity)",
    "SO2Tgt_Post_both"     = "SO2 target $\\times$ Post $\\times$ Both (intensity)",
    "CODTgt_Post_CODonly"  = "COD target $\\times$ Post $\\times$ COD-intensive",
    "SO2Tgt_Post_SO2only"  = "SO2 target $\\times$ Post $\\times$ SO2-intensive"
  )

  fits_full <- lapply(setNames(outcomes, out_labels),
    function(y) feols(build_fml(y, treat_full, trends_full), data=dt, vcov=cluster_str))

  # (A) No trends
  fits_full_nt <- lapply(setNames(outcomes, out_labels),
    function(y) feols(build_fml(y, treat_full), data=dt, vcov=cluster_str))

  etable(fits_full_nt,
         keep = paste0("%", treat_full), dict = coef_labels_full,
         se.below = TRUE, signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
         fitstat = c("n","wr2"),
         title = "Continuous DDD with Emission Intensity (All Groups, No Trends)",
         notes = c(
           paste0("Continuous city-level reduction target (\\% cut). Emission intensity Q4 for both pollutants.",
                  " 10\\% tail trimming on targets.",
                  " No province$\\\\times$group trends.",
                  " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry FEs.",
                  " SE clustered at province$\\\\times$industry."),
           "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"),
         tex = TRUE,
         file = file.path(outdir, "ddd_full_notrend_R.tex"), replace = TRUE)
  cat("Exported: ddd_full_notrend_R.tex\n")

  # (B) With trends
  fits_full <- lapply(setNames(outcomes, out_labels),
    function(y) feols(build_fml(y, treat_full, trends_full), data=dt, vcov=cluster_str))

  etable(fits_full,
         keep = paste0("%", treat_full), dict = coef_labels_full,
         se.below = TRUE, signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
         fitstat = c("n","wr2"),
         title = "Continuous DDD with Emission Intensity (All Groups)",
         notes = c(
           paste0("Continuous city-level reduction target (\\% cut). Emission intensity Q4 for both pollutants.",
                  " 10\\% tail trimming on targets.",
                  " Province$\\\\times$group linear trends included.",
                  " City$\\\\times$year, industry$\\\\times$year, city$\\\\times$industry FEs.",
                  " SE clustered at province$\\\\times$industry."),
           "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"),
         tex = TRUE,
         file = file.path(outdir, "ddd_full_R.tex"), replace = TRUE)
  cat("Exported: ddd_full_R.tex\n")
} else {
  cat("SKIP: no industries in both_int group\n")
}

# ================================================================
# PART 5: Event study
# ================================================================
cat("\n=== Part 5: Event study ===\n")

dt <- make_evt(dt, "CODTarget", "COD_only_int", "CODtgt_CODint_")
dt <- make_evt(dt, "SO2Target", "SO2_only_int", "SO2tgt_SO2int_")

ev_vars <- c(
  paste0("CODtgt_CODint_", c(paste0("pre",5:1), paste0("post",1:4))),
  paste0("SO2tgt_SO2int_", c(paste0("pre",5:1), paste0("post",1:4)))
)
ev_reg <- ev_vars[!grepl("pre1$", ev_vars)]

sink(file.path(outdir, "pretrend_binary_intensity.txt"))
cat("Continuous DDD (I1: intensity Q4 both, trim 10%): Pre-trend F-test p-values\n")
cat("Continuous city-level target. SO2 & COD: emission intensity Q4.\n")
cat("Reference: 2005 (pre1 omitted). Joint test: pre2..pre5.\n")
cat(strrep("=", 60), "\n")
sink()

for (y in outcomes) {
  fml_es <- as.formula(paste0(y, " ~ ",
    paste(ev_reg, collapse=" + "), " + ",
    paste(trends_main, collapse=" + "),
    " | ", fe_str))
  fit_es <- feols(fml_es, data=dt, vcov=cluster_str)

  p_co <- pretrend_p(fit_es, "CODtgt_CODint_")
  p_so <- pretrend_p(fit_es, "SO2tgt_SO2int_")

  sink(file.path(outdir, "pretrend_binary_intensity.txt"), append=TRUE)
  cat(sprintf("\n[%s]\n  CODTarget x COD_only_int: p = %.4f\n  SO2Target x SO2_only_int: p = %.4f\n",
              y, p_co, p_so))
  sink()

  panels <- list(
    plot_es(extract_coefs(fit_es, "CODtgt_CODint_"), "COD target x COD-intensive", p_co),
    plot_es(extract_coefs(fit_es, "SO2tgt_SO2int_"), "SO2 target x SO2-intensive", p_so)
  )
  fig <- wrap_plots(panels, ncol=2) +
    plot_annotation(title=paste0("Continuous Intensity DDD Event Study: ", y),
                    theme=theme(plot.title=element_text(size=10)))

  ggsave(file.path(outdir, paste0("ES_", y, "_binary_intensity.png")),
         fig, width=10, height=4, dpi=150, bg="transparent")
  ggsave(file.path(figures, paste0("ES_binary_intensity_", y, ".png")),
         fig, width=10, height=4, dpi=150, bg="transparent")
  cat("  Saved ES_", y, "\n", sep="")
}

cat("Saved pretrend_binary_intensity.txt\n")

# -- No-trends event study --
cat("  -- No-trends event study --\n")
sink(file.path(outdir, "pretrend_binary_intensity_notrend.txt"))
cat("Continuous DDD (I1: intensity Q4 both, trim 10%): Pre-trend F-test p-values [NO TRENDS]\n")
cat("Continuous city-level target. SO2 & COD: emission intensity Q4.\n")
cat("Reference: 2005 (pre1 omitted). Joint test: pre2..pre5. No province x group trends.\n")
cat(strrep("=", 60), "\n")
sink()

for (y in outcomes) {
  fml_es_nt <- as.formula(paste0(y, " ~ ",
    paste(ev_reg, collapse=" + "),
    " | ", fe_str))
  fit_es_nt <- feols(fml_es_nt, data=dt, vcov=cluster_str)

  p_co <- pretrend_p(fit_es_nt, "CODtgt_CODint_")
  p_so <- pretrend_p(fit_es_nt, "SO2tgt_SO2int_")

  sink(file.path(outdir, "pretrend_binary_intensity_notrend.txt"), append=TRUE)
  cat(sprintf("\n[%s]\n  CODTarget x COD_only_int: p = %.4f\n  SO2Target x SO2_only_int: p = %.4f\n",
              y, p_co, p_so))
  sink()

  panels <- list(
    plot_es(extract_coefs(fit_es_nt, "CODtgt_CODint_"), "COD target x COD-intensive", p_co),
    plot_es(extract_coefs(fit_es_nt, "SO2tgt_SO2int_"), "SO2 target x SO2-intensive", p_so)
  )
  fig <- wrap_plots(panels, ncol=2) +
    plot_annotation(title=paste0("Continuous Intensity DDD Event Study (no trends): ", y),
                    theme=theme(plot.title=element_text(size=10)))

  ggsave(file.path(outdir, paste0("ES_", y, "_binary_intensity_notrend.png")),
         fig, width=10, height=4, dpi=150, bg="transparent")
  ggsave(file.path(figures, paste0("ES_binary_intensity_notrend_", y, ".png")),
         fig, width=10, height=4, dpi=150, bg="transparent")
  cat("  Saved ES_notrend_", y, "\n", sep="")
}
cat("Saved pretrend_binary_intensity_notrend.txt\n")

cat(sprintf("\n15_binary_intensity_ddd.R complete (%.1f s)\n", (proc.time()-t0)["elapsed"]))
