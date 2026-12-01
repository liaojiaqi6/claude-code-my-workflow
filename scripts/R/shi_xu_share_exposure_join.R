# Shi and Xu exporter participation. Remove historical divisions without a
# Figure 6 numerical counterpart, then change only the numerical exposure join.
# Run from the project root after the historical exporter-share reconstruction.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(fixest); library(jsonlite)})
setFixest_nthreads(4L)
setDTthreads(4L)
previous <- "output/shi_xu_2018_table2_20261129"
audit <- "output/shi_xu_2018_share_audit_20261129"
out <- file.path(audit, "exposure_join")
stopifnot(!file.exists(out))
source_files <- c(cells = file.path(previous, "panel/cells.csv"),
                  chart = file.path(previous, "exposure/industry.csv"),
                  province = file.path(previous, "exposure/provinces.csv"),
                  reference = file.path(audit, "models/stages.csv"))
hashes <- tools::sha256sum(source_files)
d <- fread(source_files["cells"], select=c("province","industry","year","weight","exporters","exporter_share"))
chart <- fread(source_files["chart"], encoding="UTF-8")
targets <- fread(source_files["province"])
prior <- fread(source_files["reference"])[stage == "dates" & industry_scheme == "historical"]
stopifnot(nrow(prior)==1, setequal(chart$exposure_cic2,c(13:37,39:43)),
          setequal(chart$industry,c(13:37,40:43,62)), !anyDuplicated(chart$industry),
          !anyDuplicated(chart$exposure_cic2), !anyDuplicated(targets$province),
          !anyDuplicated(d,by=c("province","industry","year")), all(d$weight>0))
# The name-aligned crosswalk and the literal number interpretation use the same
# annual SO2 figures for every industry. Only the row selected in that list varies.
lookup <- chart[,.(industry, activity_code=exposure_cic2, activity_name=industry_zh,
                   activity_emissions=so2_emissions)]
lookup[, `:=`(literal_code = fifelse(industry %in% chart$exposure_cic2,industry,NA_integer_),
              literal_emissions = chart$so2_emissions[match(industry,chart$exposure_cic2)],
              literal_name = chart$industry_zh[match(industry,chart$exposure_cic2)])]
stopifnot(identical(lookup[is.na(literal_emissions),industry],62L),
          setequal(lookup[activity_emissions!=literal_emissions,industry],40:43))
d <- merge(d, lookup, by="industry", all.x=TRUE)
d <- merge(d, targets[,.(province,so2_target)], by="province", all.x=TRUE)
setorder(d,province,industry,year)
stopifnot(nrow(d)==prior$n_cells, sum(d$weight)==prior$weight_total,
          !anyNA(d$activity_emissions), !anyNA(d$so2_target), all(d$activity_emissions>0))
d[, post_target := as.integer(year>=2006L) * log(fifelse(so2_target==0,1,so2_target))]
d[, `:=`(aligned = post_target * log(activity_emissions), literal = post_target * log(literal_emissions))]
d[, py := .GRP, by=.(province,year)]
d[, iy := .GRP, by=.(industry,year)]
d[, pi := .GRP, by=.(province,industry)]
ssc_spec <- ssc(K.adj=TRUE,K.fixef="nonnested",G.adj=TRUE,G.df="min",t.df="min")
estimate <- function(z, col) {
  z <- copy(z)
  z[, treatment := get(col)]
  fit <- feols(exporter_share ~ treatment | py + iy + pi,z,weights=~weight,
               vcov=~pi,ssc=ssc_spec,fixef.rm="none",fixef.tol=1e-9,demeaned=TRUE,notes=FALSE)
  stopifnot(identical(obs(fit),seq_len(nrow(z))),all(fit$weights==z$weight))
  x <- as.numeric(fit$X_demeaned)
  y <- fit$y_demeaned
  b <- unname(coef(fit)[1L])
  g <- uniqueN(z$pi)
  n <- nrow(z)
  k <- degrees_freedom(fit, "k",vcov=~pi,ssc=ssc_spec)
  den <- sum(z$weight*x*x)
  score <- rowsum(z$weight*x*(y-x*b), z$pi)/den * sqrt(g/(g-1L)*(n-1L)/(n-k))
  se <- sqrt(sum(score^2))
  stopifnot(abs(sum(z$weight*x*y)/den-b)<1e-10, abs(se-unname(fixest::se(fit)[1L]))<1e-10)
  margin <- qt(.975,g-1L)*se
  list(table=data.table(estimate=b,se=se,p=2*pt(-abs(b/se),g-1L),ci_low=b-margin,
                        ci_high=b+margin,cells=n,clusters=g,firm_years=sum(z$weight),
                        exporter_years=sum(z$exporters),mean_share=sum(z$exporters)/sum(z$weight)),
       score=score)
}
shared <- d[!is.na(literal_emissions)]
fits <- list(full_activity=estimate(d,"aligned"),shared_activity=estimate(shared,"aligned"),
             shared_literal=estimate(shared,"literal"))
table <- rbindlist(lapply(fits, `[[`, "table"),idcol="model")
stopifnot(abs(table[1,estimate]-prior$estimate)<1e-10, abs(table[1,se]-prior$se)<1e-10,
          identical(rownames(fits$shared_activity$score),rownames(fits$shared_literal$score)),
          table[2,cells]==table[3,cells], table[2,firm_years]==table[3,firm_years],
          table[2,exporter_years]==table[3,exporter_years])
table[, change_from_previous := estimate - shift(estimate)]
table[, gap_to_printed := estimate - (-.004)]
paired_se <- sqrt(sum((fits$shared_literal$score - fits$shared_activity$score)^2))
diff <- table[3,change_from_previous]
g <- table[3,clusters]
margin <- qt(.975,g-1L)*paired_se
changes <- data.table(comparison="literal minus activity, same weighted cells",change=diff,
                      paired_se,ci_low=diff-margin,ci_high=diff+margin,p=2*pt(-abs(diff/paired_se),g-1L))
share_counts <- function(z,label) {
  data.table(sample=label,cells=nrow(z),firm_years=sum(z$weight),exporter_years=sum(z$exporters))
}
counts <- rbind(share_counts(d,"all historical"),
                share_counts(d[is.na(literal_emissions)],"lost from numerical support"),
                share_counts(shared,"common numerical support"),
                share_counts(shared[activity_emissions!=literal_emissions],"different industry exposure"),
                share_counts(shared[aligned!=literal],"different treatment regressor"))
counts_by_division <- d[,.(cells=.N,firm_years=sum(weight),exporter_years=sum(exporters),
                           changed_x_cells=sum(aligned!=literal,na.rm=TRUE),
                           changed_x_firm_years=sum(weight[!is.na(literal) & literal!=aligned])),
                        by=industry]
by_division <- merge(lookup,counts_by_division,by="industry")
keys <- c("province","industry","year","weight","exporters","exporter_share")
stopifnot(identical(hashes,tools::sha256sum(source_files)))
work <- tempfile(".share-join-",tmpdir=audit)
stopifnot(dir.create(work))
fwrite(table,file.path(work,"estimates.csv"))
fwrite(changes,file.path(work,"paired_change.csv"))
fwrite(counts,file.path(work,"counts.csv"))
fwrite(by_division,file.path(work,"division_comparison.csv"),bom=TRUE)
write_json(list(source_sha256=as.list(setNames(as.character(hashes),names(source_files))),
                frozen_sample_sha256=digest::digest(as.data.frame(shared[,..keys]),algo="sha256"),
                model="Same weighted province-year, historical division-year and province-division fixed effects and targets for both shared-support estimates",
                comparison="A numeric code join intentionally mismatches activities in old divisions 40-43; it is a diagnostic only. No unpublished author choice is inferred.",
                affected="Exposure assignment changes even in pre-policy and zero-target cells, but the interaction regressor changes only at nonzero transformed post-policy target."),
           file.path(work,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(out),file.rename(work,out))
