# Shi and Xu Table 2, column 1: exporter-share OLS at employment floors of 8 and 30.
# From the project root, run after shi_xu_emp30_cells.R. Sources and older fits remain sealed.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(fixest); library(jsonlite)})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_emp30_20261130"
prior <- "output/shi_xu_2018_table2_20261129"
destination <- file.path(run, "models")
stopifnot(!file.exists(destination))
inputs <- c(cells = file.path(run, "panel/cells.csv"), baseline_cells = file.path(prior, "panel/cells.csv"),
            industry = file.path(prior, "exposure/industry.csv"), province = file.path(prior, "exposure/provinces.csv"),
            benchmark = file.path(prior, "models/benchmark.csv"))
input_hash <- tools::sha256sum(inputs)
keys <- c("province", "industry", "year")
fields <- c(keys, "weight", "exporters")
d <- fread(inputs["cells"])
baseline_rows <- fread(inputs["baseline_cells"], select = fields)
reference <- fread(inputs["benchmark"])[outcome == "exporter_share"]
industry <- fread(inputs["industry"], select = c("industry", "so2_emissions"))
province <- fread(inputs["province"], select = c("province", "so2_target"))
stopifnot(nrow(reference) == 1L, reference$published_b == -.004, setequal(d$threshold, c(8L,30L)),
          !anyDuplicated(d, by = c("threshold", keys)), !anyDuplicated(province$province),
          !anyDuplicated(industry$industry), setequal(d$year, 2002:2009), !anyNA(d[, ..fields]),
          all(d$weight >= 1 & d$weight == floor(d$weight)),
          all(d$exporters %between% list(0, d$weight) & d$exporters == floor(d$exporters)),
          max(abs(d$exporter_share - d$exporters/d$weight)) < 1e-12)
setorderv(d, c("threshold", keys))
setorderv(baseline_rows, keys)
stopifnot(isTRUE(all.equal(baseline_rows, d[threshold == 8L, ..fields], check.attributes = FALSE,
                          tolerance = 0)))
members <- merge(d[threshold == 8L, ..fields], d[threshold == 30L, ..fields], by = keys,
                 all = TRUE, suffixes = c("_8","_30"))
stopifnot(!anyNA(members$weight_8),
          all(members[!is.na(weight_30), weight_30 <= weight_8 & exporters_30 <= exporters_8 &
                      weight_30-exporters_30 <= weight_8-exporters_8]))
design <- merge(merge(d, industry, by = "industry", all.x = TRUE), province, by = "province", all.x = TRUE)
setorderv(design, c("threshold",keys))
stopifnot(nrow(design) == nrow(d), !anyNA(design[, .(so2_target,so2_emissions)]),
          all(design$so2_emissions>0 & design$so2_target>=0))
design[, treatment := log(fifelse(so2_target == 0, 1, so2_target)) * (year >= 2006L) * log(so2_emissions)]
design[, py := .GRP, by = .(province,year)]
design[, iy := .GRP, by = .(industry,year)]
design[, pi_group := .GRP, by = .(province,industry)]
correction <- ssc(K.adj = TRUE, K.fixef = "nonnested", G.adj = TRUE, G.df = "min", t.df = "min")
fit_sample <- function(s) {
  m <- feols(exporter_share ~ treatment | py+iy+pi_group, data = s, weights = ~weight,
             vcov = ~pi_group, ssc = correction, fixef.rm = "none", fixef.tol = 1e-9,
             demeaned = TRUE, notes = FALSE)
  n <- nrow(s)
  g <- uniqueN(s$pi_group)
  k <- degrees_freedom(m, "k", vcov = ~pi_group, ssc = correction)
  w <- s$weight
  x <- as.numeric(m$X_demeaned)
  y <- as.numeric(m$y_demeaned)
  b <- unname(coef(m)[1L])
  mean <- sum(s$exporters)/sum(w)
  denominator <- sum(w*x*x)
  raw_score <- w*x*(y-b*x)/denominator
  scores <- s[, .(score=sum(raw_score[.I])), by = .(province,industry)]
  # Adjust each equation's cluster scores to reproduce its own reported CR1 variance.
  scores[, score := score*sqrt(g/(g-1L)*(n-1L)/(n-k))]
  se <- sqrt(sum(scores$score^2))
  stopifnot(identical(obs(m),seq_len(n)), all(m$weights==w),
            abs(b - sum(w*x*y)/denominator)<1e-10, abs(se - unname(fixest::se(m)))<1e-10)
  ci <- qt(.975,g-1L)*se
  summary <- data.table(threshold=unique(s$threshold), n_cells=n, firm_years=sum(w),
        exporters=sum(s$exporters), n_clusters=g, mean_share=mean,
        sd_share=sqrt(weighted.mean((s$exporter_share-mean)^2,w)*n/(n-1L)), estimate=b, se=se,
        ci_low=b-ci, ci_high=b+ci, p=2*pt(-abs(b/se),g-1L), r2=unname(r2(m,"r2")),
        gap_to_printed=b-reference$published_b)
  list(summary=summary,scores=scores)
}
base <- fit_sample(design[threshold==8L])
strict <- fit_sample(design[threshold==30L])
estimates <- rbind(base$summary, strict$summary)
stopifnot(abs(base$summary$estimate-reference$estimate) < 1e-10,
          abs(base$summary$se-reference$se) < 1e-10, base$summary$n_cells==reference$n_cells,
          abs(base$summary$r2-reference$r2) < 1e-10, abs(base$summary$estimate-.00111197752352358) < 1e-10)
# Join scores by province and historical division. An omitted cluster contributes
# zero to that equation. Covariance between the two slopes is retained in their difference.
scores <- merge(base$scores, strict$scores, by=c("province","industry"), all=TRUE, suffixes=c("_8","_30"))
stopifnot(!anyNA(scores$score_8))
scores[is.na(score_30),score_30:=0]
scores[, score_change := score_30-score_8]
se_delta <- sqrt(sum(scores$score_change^2))
covariance <- sum(scores$score_8*scores$score_30)
stopifnot(abs(se_delta^2 - (sum(estimates$se^2)-2*covariance))<1e-12)
delta <- diff(estimates$estimate)
df <- nrow(scores)-1L
ci <- qt(.975,df)*se_delta
change <- data.table(change=delta,paired_se=se_delta,ci_low=delta-ci,ci_high=delta+ci,
       p=2*pt(-abs(delta/se_delta),df),n_clusters_union=nrow(scores),df=df,covariance=covariance,
       common_cells=members[!is.na(weight_30),.N],lost_cells=members[is.na(weight_30),.N],
       lost_firm_years=-diff(estimates$firm_years),lost_exporters=-diff(estimates$exporters))
stopifnot(identical(input_hash,tools::sha256sum(inputs)))
stage <- tempfile(".employee-models-",tmpdir=run)
stopifnot(dir.create(stage))
fwrite(estimates,file.path(stage,"estimates.csv"))
fwrite(change,file.path(stage,"change.csv"))
fwrite(scores,file.path(stage,"cluster_scores.csv"))
saveRDS(list(estimates=estimates,change=change,scores=scores),file.path(stage,"fit.rds"))
write_json(list(inputs=as.list(setNames(as.character(input_hash),names(inputs))),
   script_sha256=unname(tools::sha256sum("scripts/R/shi_xu_emp30_fit.R")),
   individual="Province-year, industry-year and province-industry fixed effects; firm count analytical weights; province-industry CR1 clustered covariance; retain singleton cells.",
   contrast="Conditional on designs, aligned province-industry cluster score contributions form the joint sandwich with separate marginal CR1 corrections; absent clusters have zero influence; t interval based on union cluster count minus one.",
   runtime=list(R=as.character(getRversion()),fixest=as.character(packageVersion("fixest")))),
   file.path(stage,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(destination),file.rename(stage,destination))
print(estimates)
print(change)
