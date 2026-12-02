#=====================================================#
# 08_strict_cod_only.R
# Confirmed COD-only identification robustness
#   Original strict filter (COD_emis_4==4 & SO2_emis_4<=2)
#   yields 0 industries: all top-quartile COD industries
#   also have SO2_emis_4>=3. Revised approach:
#     (A) Hardcode {13,14,15} food/beverage as "confirmed COD"
#     (B) COD-dominant: COD_emis_4 > SO2_emis_4 (6 industries)
# Inputs:  ${data}/analysis_sample.rds
# Outputs: ${output}/robust/ddd_confirmed_cod_R.tex
#          ${output}/robust/ddd_coddominant_R.tex
#          ${output}/robust/pretrend_strict_cod.txt
#          ${output}/robust/ES_*_strict_cod.png
#=====================================================#

cat("\n--- 08_strict_cod_only.R ---\n")
t0 <- proc.time()

dt_base <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes    <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

#==============================================================#
# Shared helpers
#==============================================================#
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
plot_es <- function(df, label, p_val, main="") {
  p_str <- ifelse(is.na(p_val), "NA", sprintf("%.3f", p_val))
  ggplot(df, aes(x=t_index, y=estimate)) +
    geom_hline(yintercept=0, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_vline(xintercept=5.5, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_ribbon(aes(ymin=conf.low, ymax=conf.high), alpha=0.15, fill="steelblue") +
    geom_line(color="steelblue", linewidth=0.7) +
    geom_point(color="steelblue", size=2) +
    scale_x_continuous(breaks=1:9, labels=c("2001","2002","2003","2004","2005",
                                             "2006","2007","2008","2009")) +
    labs(title=paste0(label,"  [p=",p_str,"]"), x=NULL, y="Coefficient") +
    theme_bw(base_size=9) + theme(plot.title=element_text(size=8))
}

#==============================================================#
# Diagnostic: emission profile of COD-only industries
#==============================================================#
cat("Emission quartile cross-tab (COD_q x SO2_q) by cic2:\n")
tmp <- unique(dt_base[, .(cic2, COD_emis_4, SO2_emis_4)])
print(table(tmp$COD_emis_4, tmp$SO2_emis_4, dnn=c("COD_q","SO2_q")))
cat("COD_only cic2:", sort(unique(dt_base[COD_only==1, cic2])), "\n")
cat("Note: strict filter (COD_emis_4==4 & SO2_emis_4<=2) yields 0 industries;\n",
    "all top-quartile COD industries have SO2_emis_4>=3.\n")

dt <- copy(dt_base)
if (!"year_c" %in% names(dt)) dt[, year_c := year - 2005L]

#==============================================================#
# Approach A: Hardcoded {13,14,15} confirmed food/beverage group
#==============================================================#
cat("\n--- Approach A: Confirmed food/beverage {13,14,15} ---\n")

dt[, COD_food := as.integer(cic2 %in% c(13L, 14L, 15L))]
cat(sprintf("COD_food industries: cic2 = {%s}\n",
            paste(sort(unique(dt[COD_food==1, cic2])), collapse=",")))
dt[, CODTarget_Post_COD_food := CODTarget * Post * COD_food]

fits_food <- lapply(setNames(outcomes, c("ln(Emp)","ln(Output)","ln(Sales)","Real Profit","Real VA")),
                    function(y) {
                      fml <- as.formula(paste0(y, " ~ CODTarget_Post_COD_food | ", fe_str))
                      feols(fml, data=dt, vcov=cluster_str)
                    })

coef_labels_A <- c("CODTarget_Post_COD_food" =
                     "COD target $\\times$ Post $\\times$ Food/Beverage $\\{13,14,15\\}$")

etable(fits_food,
       keep    = "%CODTarget_Post_COD_food",
       dict    = coef_labels_A,
       se.below = TRUE,
       signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title   = "Confirmed COD-Only DiD: Food/Beverage Industries $\\{13,14,15\\}$",
       notes   = c(
         paste0("Hardcoded food/beverage industries (grain milling, feed, oils) as COD group.",
                " City$\\times$year, industry$\\times$year, city$\\times$industry FEs.",
                " SE clustered at province$\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
       ),
       tex = TRUE,
       file = file.path(output, "robust", "ddd_confirmed_cod_R.tex"),
       replace = TRUE)
cat("Exported: ddd_confirmed_cod_R.tex\n")

#==============================================================#
# Approach B: COD-dominant industries (COD_emis_4 > SO2_emis_4)
#==============================================================#
cat("\n--- Approach B: COD-dominant (COD_emis_4 > SO2_emis_4) ---\n")

dt[, COD_dominant := as.integer(COD_emis_4 > SO2_emis_4)]
cat(sprintf("COD-dominant industries: cic2 = {%s}\n",
            paste(sort(unique(dt[COD_dominant==1, cic2])), collapse=",")))
dt[, CODTarget_Post_COD_dom := CODTarget * Post * COD_dominant]

fits_dom <- lapply(setNames(outcomes, c("ln(Emp)","ln(Output)","ln(Sales)","Real Profit","Real VA")),
                   function(y) {
                     fml <- as.formula(paste0(y, " ~ CODTarget_Post_COD_dom | ", fe_str))
                     feols(fml, data=dt, vcov=cluster_str)
                   })

coef_labels_B <- c("CODTarget_Post_COD_dom" =
                     "COD target $\\times$ Post $\\times$ COD-dominant industry")

etable(fits_dom,
       keep    = "%CODTarget_Post_COD_dom",
       dict    = coef_labels_B,
       se.below = TRUE,
       signif.code = c("***"=0.01,"**"=0.05,"*"=0.1),
       fitstat = c("n","wr2"),
       title   = "COD-Dominant DiD: Industries Where COD Rank $>$ SO2 Rank",
       notes   = c(
         paste0("COD-dominant = industries with COD emission quartile $>$ SO2 emission quartile.",
                " City$\\times$year, industry$\\times$year, city$\\times$industry FEs.",
                " SE clustered at province$\\times$industry."),
         "$^{*}p<0.10$, $^{**}p<0.05$, $^{***}p<0.01$"
       ),
       tex = TRUE,
       file = file.path(output, "robust", "ddd_coddominant_R.tex"),
       replace = TRUE)
cat("Exported: ddd_coddominant_R.tex\n")

#==============================================================#
# Pre-trend tests + Event studies
#==============================================================#
cat("\n--- Pre-trend tests (both approaches) ---\n")

# Build event dummies
dt <- make_evt(dt, "CODTarget", "COD_food",    "codfood_")
dt <- make_evt(dt, "CODTarget", "COD_dominant","coddom_")

event_vars_food <- c(paste0("codfood_", c(paste0("pre",5:1), paste0("post",1:4))))
event_vars_dom  <- c(paste0("coddom_",  c(paste0("pre",5:1), paste0("post",1:4))))

sink(file.path(output, "robust", "pretrend_strict_cod.txt"))
cat("Confirmed COD-only: Pre-trend F-test p-values\n")
cat("(A) Hardcoded {13,14,15}  |  (B) COD-dominant (COD_emis_4 > SO2_emis_4)\n")
cat("Reference: 2005. Test: 2001-2004.\n")
cat(strrep("=", 65), "\n")
sink()

for (y in outcomes) {
  ev_ref_food <- event_vars_food[!grepl("pre1$", event_vars_food)]
  ev_ref_dom  <- event_vars_dom[!grepl("pre1$", event_vars_dom)]

  fml_food <- as.formula(paste0(y, " ~ ", paste(ev_ref_food, collapse=" + "), " | ", fe_str))
  fml_dom  <- as.formula(paste0(y, " ~ ", paste(ev_ref_dom,  collapse=" + "), " | ", fe_str))

  fit_food <- feols(fml_food, data=dt, vcov=cluster_str)
  fit_dom  <- feols(fml_dom,  data=dt, vcov=cluster_str)

  p_food <- pretrend_p(fit_food, "codfood_")
  p_dom  <- pretrend_p(fit_dom,  "coddom_")

  sink(file.path(output, "robust", "pretrend_strict_cod.txt"), append=TRUE)
  cat(sprintf("\n[%s]\n  (A) Confirmed {13,14,15}: p = %.4f\n  (B) COD-dominant:         p = %.4f\n",
              y, p_food, p_dom))
  sink()

  if (y %in% c("lnemp","lnoutput","rprofit","rva")) {
    panels <- list(
      plot_es(extract_coefs(fit_food, "codfood_"), "Confirmed {13,14,15}", p_food, y),
      plot_es(extract_coefs(fit_dom,  "coddom_"),  "COD-dominant",         p_dom,  y)
    )
    fig <- wrap_plots(panels, ncol=2) +
      plot_annotation(title=paste0("Confirmed COD Event Study: ", y),
                      theme=theme(plot.title=element_text(size=10)))
    ggsave(file.path(output, "robust", paste0("ES_",y,"_strict_cod.png")),
           fig, width=9, height=4, dpi=150)
    cat("  Saved ES_",y,"_strict_cod.png\n", sep="")
  }
}

cat("Saved pretrend_strict_cod.txt\n")
cat(sprintf("\n08_strict_cod_only.R complete (%.1f s)\n", (proc.time()-t0)["elapsed"]))
