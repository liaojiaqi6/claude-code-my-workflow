# Apply Shi and Xu (2018) Table 2 to the project's production sample.
# From the project root, run after shi_xu_own_sample_panel.R.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(jsonlite)
})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_own_sample_20261130"
earlier <- "output/shi_xu_2018_table2_20261129"
output <- file.path(run, "models")
stopifnot(!file.exists(output))
paths <- c(own = file.path(run, "panel/cells.csv"), previous = file.path(earlier, "panel/cells.csv"),
           own_receipt = file.path(run, "panel/receipt.json"), prior_receipt = file.path(earlier, "panel/receipt.json"),
           industry = file.path(earlier, "exposure/industry.csv"), province = file.path(earlier, "exposure/provinces.csv"),
           reference = file.path(earlier, "models/estimates.csv"), earlier_change = file.path(earlier, "models/changes.csv"),
           benchmark = file.path(earlier, "models/benchmark.csv"))
hashes <- tools::sha256sum(paths)
stopifnot(unname(hashes[paths["own"]])==read_json(paths["own_receipt"],simplifyVector=TRUE)$cells_sha256,
          unname(hashes[paths["previous"]])==read_json(paths["prior_receipt"],simplifyVector=TRUE)$sha256$cells)
industry <- fread(paths["industry"], select = c("industry", "so2_emissions", "cod_emissions"))
province <- fread(paths["province"], select = c("province", "so2_target", "cod_target"))
stopifnot(nrow(industry) == 30L, nrow(province) == 31L, !anyDuplicated(industry$industry),
          !anyDuplicated(province$province), all(industry$so2_emissions > 0), all(industry$cod_emissions > 0),
          sum(province$so2_target == 0) == 5L, sum(province$cod_target == 0) == 4L)
keys <- c("province", "industry", "year")
weighted_keys <- c(keys, "weight")
outcomes <- c("exporter_share", "ln_mean_exports")
ssc_rule <- ssc(K.adj=TRUE, K.fixef="nonnested", G.adj=TRUE, G.df="min", t.df="min")

prepare <- function(path) {
  fields <- c(weighted_keys, "exporters", "exporter_share", "mean_real_exports", "log_mean_real_exports")
  cells <- fread(path, select=fields)
  stopifnot(!anyDuplicated(cells, by=keys), all(cells$weight > 0 & cells$weight == floor(cells$weight)),
            all(cells$exporters %between% list(0, cells$weight) & cells$exporters == floor(cells$exporters)),
            setequal(cells$year,2002:2009), max(abs(cells$exporters/cells$weight-cells$exporter_share))<1e-12,
            all(is.na(cells[exporters==0L,log_mean_real_exports])),
            all(is.finite(cells[exporters>0L,log_mean_real_exports])),
            max(abs(cells[exporters>0L, log(mean_real_exports)-log_mean_real_exports]))<1e-10)
  d <- merge(merge(cells, industry, by="industry", all.x=TRUE), province, by="province", all.x=TRUE)
  setorderv(d,keys)
  stopifnot(nrow(d)==nrow(cells), !anyNA(d[,.(so2_target,cod_target,so2_emissions,cod_emissions)]))
  d[, so2 := log(fifelse(so2_target==0,1,so2_target)) * (year>=2006L) * log(so2_emissions)]
  d[, cod := log(fifelse(cod_target==0,1,cod_target)) * (year>=2006L) * log(cod_emissions)]
  d[, py := .GRP, by=.(province,year)]
  d[, iy := .GRP, by=.(industry,year)]
  d[, pi_group := .GRP, by=.(province,industry)]
  setnames(d,"log_mean_real_exports","ln_mean_exports")
  d
}

# Province-industry cluster scores independently check the fixed-effect estimates.
check_fit <- function(m,d,g) {
  w <- d$weight
  x <- m$X_demeaned
  y <- m$y_demeaned
  bread <- solve(crossprod(x,w*x))
  b <- drop(bread %*% crossprod(x,w*y))
  u <- drop(y-x %*% b)
  s <- rowsum(x*(w*u),d$pi_group,reorder=FALSE)
  k <- degrees_freedom(m,"k",vcov=~pi_group,ssc=ssc_rule)
  influence <- (s %*% bread) * sqrt(g/(g-1)*(nrow(d)-1)/(nrow(d)-k))
  v <- crossprod(influence)
  db <- max(abs(b-coef(m)))
  dv <- max(abs(v-vcov(m)))
  stopifnot(db<1e-10,dv<1e-10,identical(obs(m),seq_len(nrow(d))),
            all(m$weights==w),degrees_freedom(m,"t")==g-1)
  cluster_keys <- d[match(as.integer(rownames(s)),pi_group),.(province,industry)]
  stopifnot(!anyNA(cluster_keys),nrow(cluster_keys)==g,!anyDuplicated(cluster_keys))
  cluster_keys[, so2_score := influence[,"so2"]]
  list(check=data.table(coefficient_error=db,cluster_vcov_error=dv),scores=cluster_keys)
}
interval <- function(b,se,g) {
  half <- qt(.975,g-1L)*se
  data.table(estimate=as.numeric(b),se=as.numeric(se),ci_low=as.numeric(b-half),ci_high=as.numeric(b+half),
             p=as.numeric(2*pt(-abs(b/se),g-1L)))
}

est <- changes <- identities <- moments <- checks <- covariances <- cluster_scores <- eligible_keys <- list()
for (sample_name in c("previous", "own")) {
  design <- prepare(paths[sample_name])
  for (response in outcomes) {
    d <- design[is.finite(get(response))]
    d[, y := get(response)]
    g <- uniqueN(d$pi_group)
    name <- paste(sample_name,response,sep="_")
    models <- list(so2_only = y ~ so2 | py + iy + pi_group, joint = y ~ so2 + cod | py + iy + pi_group)
    fits <- lapply(models,function(formula) feols(formula,d,weights=~weight,vcov=~pi_group,ssc=ssc_rule,
                    fixef.rm="none", fixef.tol=1e-9, demeaned=TRUE, notes=FALSE))
    for (model_name in names(fits)) {
      m <- fits[[model_name]]
      stopifnot(!length(m$collin.var))
      fit_id <- paste(name,model_name,sep="_")
      verified <- check_fit(m,d,g)
      checks[[fit_id]] <- verified$check[, `:=`(sample=sample_name,outcome=response,model=model_name)]
      if (model_name=="so2_only") {
        cluster_scores[[name]] <- verified$scores
        eligible_keys[[name]] <- d[,..weighted_keys]
      }
      vc <- vcov(m)
      covariances[[fit_id]] <- vc
      b <- coef(m)
      estimates <- interval(b,sqrt(diag(vc)),g)
      stopifnot(max(abs(estimates$p-coeftable(m)[,4L]))<1e-10)
      est[[fit_id]] <- estimates[, `:=`(sample=sample_name,outcome=response,model=model_name,term=names(b),
                            r2=as.numeric(r2(m,"r2")),n_cells=nrow(d),n_clusters=g,weight_total=sum(d$weight))]
    }
    same <- identical(obs(fits$joint),obs(fits$so2_only)) && identical(fits$joint$weights,fits$so2_only$weights)
    stopifnot(same)
    x <- fits$joint$X_demeaned
    lambda <- sum(d$weight*x[,"so2"]*x[,"cod"])/sum(d$weight*x[,"so2"]^2)
    b_single <- unname(coef(fits$so2_only)["so2"])
    b_joint <- unname(coef(fits$joint)["so2"])
    # The omitted-variable identity supplies the change variance conditional on the observed exposure design.
    shift <- interval(-lambda*coef(fits$joint)["cod"],abs(lambda)*sqrt(vcov(fits$joint)["cod","cod"]),g)
    stopifnot(abs(shift$estimate-(b_joint-b_single))<1e-10)
    setnames(shift,"estimate","delta")
    changes[[name]] <- shift[, `:=`(sample=sample_name,outcome=response,single_so2=b_single,joint_so2=b_joint,
                                    aux_slope=lambda)]
    identities[[name]] <- data.table(sample=sample_name,outcome=response,n_cells=nrow(d),provinces=uniqueN(d$province),
      industries=uniqueN(d$industry),n_clusters=g,weight_total=sum(d$weight),exporters=sum(d$exporters),
      weighted_key_sha256=digest(as.data.frame(d[,..weighted_keys]),algo="sha256"),single_joint_identical=same)
    level <- if (response=="exporter_share") d$exporter_share else d$mean_real_exports
    moments[[name]] <- data.table(sample=sample_name,outcome=response,cells=nrow(d),weights=sum(d$weight),
                                 aweighted_mean=weighted.mean(level,d$weight))
  }
}
result <- rbindlist(est)
setcolorder(result,c("sample","outcome","model","term"))
delta <- rbindlist(changes)
setcolorder(delta,c("sample","outcome","single_so2","joint_so2","delta"))
baseline <- fread(paths["reference"])[case=="primary" & zero_rule=="log_zero"]
by <- c("outcome","model","term")
previous_check <- merge(result[sample=="previous"],baseline,by=by,suffixes=c("_rerun","_previous"))
stopifnot(nrow(previous_check)==6L)
for (v in c("estimate","se","ci_low","ci_high","p","r2","n_cells","n_clusters","weight_total")) {
  stopifnot(max(abs(previous_check[[paste0(v,"_rerun")]]-previous_check[[paste0(v,"_previous")]]))<1e-9)
}
older_delta <- fread(paths["earlier_change"])[case=="primary" & zero_rule=="log_zero"]
change_check <- merge(delta[sample=="previous"],older_delta,by="outcome",suffixes=c("_rerun","_previous"))
stopifnot(nrow(change_check)==2L, max(abs(change_check$delta_rerun-change_check$delta_previous))<1e-10,
          max(abs(change_check$se_rerun-change_check$se_previous))<1e-10)
benchmark <- fread(paths["benchmark"],select=c("outcome","published_b","published_se","published_n","published_r2"))
table_2 <- merge(benchmark,result[sample=="own" & model=="so2_only"],by="outcome")
stopifnot(nrow(table_2)==2L,identical(hashes,tools::sha256sum(paths)))

# Estimated differences across the two locally observed samples. Their clusters overlap,
# and cell means and weights can change even in their shared province-industry-year cells.
sample_changes <- lapply(outcomes,function(response) {
  old_name <- paste("previous",response,sep="_")
  new_name <- paste("own",response,sep="_")
  clusters <- merge(cluster_scores[[old_name]],cluster_scores[[new_name]],by=c("province","industry"),
                    all=TRUE,suffixes=c("_old","_own"))
  clusters[is.na(so2_score_old),so2_score_old:=0]
  clusters[is.na(so2_score_own),so2_score_own:=0]
  overlap <- merge(eligible_keys[[old_name]],eligible_keys[[new_name]],by=keys,all=TRUE,suffixes=c("_old","_own"))
  fit_old <- result[outcome==response & model=="so2_only" & sample=="previous"]
  fit_new <- result[outcome==response & model=="so2_only" & sample=="own"]
  stopifnot(abs(sum(clusters$so2_score_old^2)-fit_old$se^2)<1e-10,
            abs(sum(clusters$so2_score_own^2)-fit_new$se^2)<1e-10)
  se <- sqrt(sum((clusters$so2_score_own-clusters$so2_score_old)^2))
  delta <- fit_new$estimate-fit_old$estimate
  g <- nrow(clusters)
  half <- qt(.975,g-1L)*se
  data.table(outcome=response,previous_so2=fit_old$estimate,own_so2=fit_new$estimate,delta=delta,
    paired_se=se,ci_low=delta-half,ci_high=delta+half,p=if (se>0) 2*pt(-abs(delta/se),g-1L) else NA_real_,
    n_clusters_union=g,common_cells=overlap[!is.na(weight_old)&!is.na(weight_own),.N],
    previous_only_cells=overlap[is.na(weight_own),.N],own_only_cells=overlap[is.na(weight_old),.N],
    delta_firm_years=fit_new$weight_total-fit_old$weight_total)
})
tmp <- tempfile(".own-models-",tmpdir=run)
stopifnot(dir.create(tmp))
fwrite(result[sample=="own"],file.path(tmp,"estimates.csv"))
fwrite(delta[sample=="own"],file.path(tmp,"changes.csv"))
fwrite(rbindlist(identities)[sample=="own"],file.path(tmp,"sample_identity.csv"))
fwrite(rbindlist(moments)[sample=="own"],file.path(tmp,"moments.csv"))
fwrite(table_2,file.path(tmp,"benchmark.csv"))
fwrite(rbindlist(sample_changes),file.path(tmp,"sample_changes.csv"))
fwrite(previous_check,file.path(tmp,"previous_sample_check.csv"))
fwrite(rbindlist(checks),file.path(tmp,"numerical_checks.csv"))
saveRDS(covariances,file.path(tmp,"cluster_covariances.rds"))
write_json(list(zero_handling="Natural log of positive province targets measured in percentage points. Zero maps to zero.",
                exposures="The November 29 historical-industry concordance and 2003–2005 national industry discharges.",
                weights="The number of eligible firms in each cell in both regressions.",
                FE=c("province-year","industry-year","province-industry"),
                inference="Province-industry CR1 with nonnested fixed effects counted and G-1 t degrees of freedom. Singletons retained.",
                local_sample_contrast="Conditional on the two observed samples, align cluster influence functions on the union of province-industry keys with zero influence when absent; use union cluster count minus one as t degrees of freedom.",
                outcomes=c("exporter_share","log of mean real export deliveries among positive exporters"),
                sample_verification="Earlier sample reproduced for all six model/term coefficients and standard errors. Own sample fits reproduce weighted within equations and cluster scores.",
                versions=c(R=as.character(getRversion()),fixest=as.character(packageVersion("fixest"))),
                inputs=as.list(setNames(unname(hashes),names(paths))),
                script=unname(tools::sha256sum("scripts/R/shi_xu_own_sample_fits.R"))),
           file.path(tmp,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(output),file.rename(tmp,output))
print(result[sample=="own"])
print(delta[sample=="own"])
