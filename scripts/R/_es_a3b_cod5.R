# Event-study figures for A3b + COD trim 5% (COD_only = {13,14,15}, SO2 arm as control)
cat("\n===== Event study: A3b + COD trim 5% =====\n")
library(data.table); library(fixest); library(ggplot2); library(patchwork)

launcher <- grep("^--file=", commandArgs(), value = TRUE)
root <- if (length(launcher) == 1L && basename(sub("^--file=", "", launcher)) == "_es_a3b_cod5.R") {
  normalizePath(file.path(dirname(sub("^--file=", "", launcher)), "..", ".."), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(".", winslash = "/", mustWork = TRUE)
}
stopifnot(file.exists(file.path(root, "scripts", "R", "_es_a3b_cod5.R")))
data    <- file.path(root, "Data")
figures <- file.path(root, "Figures")
dir.create(figures, recursive = TRUE, showWarnings = FALSE)
dt <- readRDS(file.path(data, "analysis_sample.rds"))

outcomes   <- c("lnemp", "lnoutput", "lnsales", "rprofit", "rva")
out_labels <- c("ln(Emp)", "ln(Output)", "ln(Sales)", "Real Profit", "Real VA")
fe_str      <- "city^year + cic2^year + city^cic2"
cluster_str <- ~prov:cic2

dt[, SO2_int      := as.integer(SO2_emis_4 == 4L)]
dt[, COD_int      := as.integer(COD_emis_4 == 4L)]
dt[, COD_only_int := as.integer(COD_int == 1L & SO2_int == 0L)]
dt[, SO2_only_int := as.integer(SO2_int == 1L & COD_int == 0L)]

city_tgt <- unique(dt[, .(city, CODTarget)])
cod_lo <- quantile(city_tgt$CODTarget, 0.05, na.rm = TRUE)
cod_hi <- quantile(city_tgt$CODTarget, 0.95, na.rm = TRUE)
dt <- dt[CODTarget >= cod_lo & CODTarget <= cod_hi]

make_evt <- function(dt, tgt_var, grp_var, prefix) {
  TT <- dt[[tgt_var]]; G <- dt[[grp_var]]
  dt[[paste0(prefix,"pre5")]]  <- TT * dt$x1 * G
  dt[[paste0(prefix,"pre4")]]  <- TT * dt$x2 * G
  dt[[paste0(prefix,"pre3")]]  <- TT * dt$x3 * G
  dt[[paste0(prefix,"pre2")]]  <- TT * dt$x4 * G
  dt[[paste0(prefix,"post1")]] <- TT * dt$x6 * G
  dt[[paste0(prefix,"post2")]] <- TT * dt$x7 * G
  dt[[paste0(prefix,"post3")]] <- TT * dt$x8 * G
  dt[[paste0(prefix,"post4")]] <- TT * dt$x9 * G
  dt
}
pretrend_p <- function(fit, prefix) {
  vars <- paste0(prefix, "pre", 2:5)
  found <- vars[vars %in% names(coef(fit))]
  if (length(found) < 2) return(NA_real_)
  as.numeric(wald(fit, found, print = FALSE)["p"])
}
extract_coefs <- function(fit, prefix) {
  nms <- paste0(prefix, c(paste0("pre",5:2), paste0("post",1:4)))
  cf <- coef(fit); ci <- confint(fit)
  rows <- lapply(seq_along(nms), function(i) {
    nm <- nms[i]
    if (!nm %in% names(cf)) return(NULL)
    data.frame(estimate = cf[nm], conf.low = ci[nm,1], conf.high = ci[nm,2],
               t_index = c(1:4,6:9)[i])
  })
  rows <- do.call(rbind, c(rows, list(data.frame(estimate=0, conf.low=0, conf.high=0, t_index=5))))
  rows[order(rows$t_index), ]
}
plot_es <- function(df, label, p_val) {
  ggplot(df, aes(x=t_index, y=estimate)) +
    geom_hline(yintercept=0, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_vline(xintercept=5.5, linetype="dashed", color="#008080", linewidth=0.4) +
    geom_ribbon(aes(ymin=conf.low, ymax=conf.high), alpha=0.15, fill="steelblue") +
    geom_line(color="steelblue", linewidth=0.7) +
    geom_point(color="steelblue", size=1.8) +
    scale_x_continuous(breaks=c(1,3,5,7,9), labels=c(2001,2003,2005,2007,2009)) +
    labs(title=sprintf("%s  [pre-trend p=%.3f]", label, p_val), x=NULL, y=NULL) +
    theme_bw(base_size=9) + theme(plot.title=element_text(size=8))
}

dt <- make_evt(dt, "CODTarget", "COD_only_int", "cod_")
dt <- make_evt(dt, "SO2Target", "SO2_only_int", "so2_")
ev_cod <- paste0("cod_", c(paste0("pre",5:2), paste0("post",1:4)))
ev_so2 <- paste0("so2_", c(paste0("pre",5:2), paste0("post",1:4)))
trends <- c("factor(prov):year_c:COD_only_int", "factor(prov):year_c:SO2_only_int")

for (spec in c("notrend", "trend")) {
  panels <- list()
  for (i in seq_along(outcomes)) {
    rhs <- c(ev_cod, ev_so2, if (spec == "trend") trends)
    fml <- as.formula(paste0(outcomes[i], " ~ ", paste(rhs, collapse=" + "), " | ", fe_str))
    fit <- feols(fml, data=dt, vcov=cluster_str)
    p <- pretrend_p(fit, "cod_")
    cat(sprintf("  [%s] %s: pre-trend p = %.3f\n", spec, outcomes[i], p))
    panels[[i]] <- plot_es(extract_coefs(fit, "cod_"), out_labels[i], p)
  }
  fig <- wrap_plots(panels, ncol=5)
  ggsave(file.path(figures, paste0("ES_a3b_cod5_", spec, ".png")),
         fig, width=12, height=2.8, dpi=200, bg="white")
}
cat("Done.\n")
