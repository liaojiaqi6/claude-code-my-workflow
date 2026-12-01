# Employment benchmarks and joint-target extensions from Liao and Zhang's prepared sample.
# Run from the project root. Optional argument is a fresh output directory.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(fixest)
library(haven)
library(digest)
setDTthreads(4L)
setFixest_nthreads(4L)

root <- "output/liao_zhang_author_20261127"
source_dir <- file.path(root, "source")
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1)
dest <- if (length(args)) args[1] else file.path(root, "models")
stopifnot(!file.exists(dest))
manifest <- fread(file.path(source_dir, "source_manifest.csv"))
check_sources <- function() {
  stopifnot(all(toupper(unname(tools::sha256sum(file.path(source_dir, manifest$file)))) == manifest$sha256))
}
check_sources()
source_dta <- function(file, fields) {
  as.data.table(zap_labels(read_dta(file.path(source_dir, "Data", paste0(file, ".dta")),
                                  col_select = all_of(fields))))
}
controls <- c("employment_decile", "output_decile", "age_decile")
d <- source_dta("ASIF0109", c("firm_id","year","prov","cic2","employment", controls))
flow <- function(stage) d[, .(stage, firm_years = .N, firms = uniqueN(firm_id))]
flows <- list(flow("Prepared ASIF"))
policy <- source_dta("emission", c("prov","so2_target","cod_target"))
so2 <- source_dta("so2_cic2", c("cic2","so2_emis_4"))
cod <- source_dta("cod_cic2", c("cic2","cod_emis_4"))
stopifnot(!anyDuplicated(d, by=c("firm_id","year")), !anyDuplicated(policy$prov),
          !anyDuplicated(so2$cic2), !anyDuplicated(cod$cic2))
d <- merge(d, policy, by="prov", sort=FALSE)
flows[[2]] <- flow("Matched provincial targets")
d <- merge(d, so2, by="cic2", sort=FALSE)
flows[[3]] <- flow("Matched SO2 industry data")
d <- merge(d, cod, by="cic2", all.x=TRUE, sort=FALSE)
flows[[4]] <- flow("After COD industry merge")
stopifnot(!anyNA(d), all(d$employment > 0), all(d$so2_target >= 0 & d$cod_target >= 0),
          uniqueN(d$prov) == 29L, uniqueN(d$cic2) == 30L, nrow(d) == 859267L)
setorder(d, firm_id, year)
row_hash <- digest(as.data.frame(d[, .(firm_id, year)]), algo="sha256")
# Stata's untyped gen commands store log employment and log doses as 4-byte floats.
as_float <- function(x) readBin(writeBin(as.double(x), raw(), size=4), "double", n=length(x), size=4)
d[, lnemp := as_float(log(employment))]
d[, post := year >= 2006L]
d[, group := c("N","S","C","B")[1L + (so2_emis_4==4) + 2L*(cod_emis_4==4)]]
d[, province_year := .GRP, by=.(prov, year)]
d[, industry_year := .GRP, by=.(cic2, year)]
d[, cluster_id := .GRP, by=.(prov, cic2)]
for (control in controls) d[, (paste0(control,"_year")) := .GRP, by=c(control,"year")]
fixed <- c("province_year","industry_year","cluster_id",paste0(controls,"_year"))
fit_model <- function(rhs, column=4L, demean=FALSE) {
  f <- as.formula(paste("lnemp ~", rhs, "|", paste(head(fixed,2L+column), collapse="+")))
  fit <- feols(f, d, vcov=~cluster_id, fixef.rm="singletons", fixef.tol=1e-8, demeaned=demean,
               ssc=ssc(K.adj=TRUE,K.fixef="nonnested",G.adj=TRUE,G.df="min",t.df="min"))
  stopifnot(identical(obs(fit),seq_len(nrow(d))), !length(fit$collin.var))
  fit
}
clusters <- uniqueN(d$cluster_id)
df <- clusters - 1L
n_firms <- uniqueN(d$firm_id)
interval <- function(x,s) {
  x <- as.numeric(x); s <- as.numeric(s)
  q <- qt(.975,df)
  data.table(estimate=x,se=s,lower=x-q*s,upper=x+q*s,p_value=2*pt(-abs(x/s),df))
}
wald <- function(beta, vc, a) {
  v <- a %*% vc %*% t(a)
  z <- drop(a %*% beta)
  stopifnot(qr(v)$rank==length(z))
  f <- drop(crossprod(z,solve(v,z)))/length(z)
  data.table(statistic=f,df_num=length(z),df_den=df,p_value=pf(f,length(z),df,lower.tail=FALSE))
}
coefficients <- function(fit, terms) {
  r <- interval(coef(fit)[terms],sqrt(diag(vcov(fit)))[terms])
  stopifnot(max(abs(r$p_value-coeftable(fit)[terms,4]))<1e-10)
  r[, `:=`(firm_years=nobs(fit), firms=n_firms, clusters=clusters, r2=as.numeric(r2(fit,"r2")))]
}
specs <- list(so2_only="so2_high", additive=c("so2_high","cod_high"),
              restricted4=c("so2_S","so2_B","cod_C","cod_B"),
              full6=c("so2_S","so2_C","so2_B","cod_S","cod_C","cod_B"))
years <- setdiff(2001:2009,2005)
year_terms <- paste0("year::",years,":so2_exposure")
support <- d[, .(firm_years=.N,firms=uniqueN(firm_id),industries=uniqueN(cic2),provinces=uniqueN(prov),
                 pre_rows=sum(!post),post_rows=sum(post),base2005_rows=sum(year==2005)),by=group]
weights <- setNames(support$base2005_rows,support$group)[c("S","B")]
weights <- weights/sum(weights)
annual <- d[, .(firm_years=.N,firms=uniqueN(firm_id),mean_employment=mean(employment)),by=year][order(year)]
result <- list()
covariances <- list()
for (scale_name in c("package_log","published_level")) {
  logged <- scale_name == "package_log"
  transform_target <- function(x) if (logged) as_float(log(fifelse(x>0,x,1))) else x
  step <- if (logged) log(20/10) else 20-10
  d[, so2_dose := transform_target(so2_target)]
  d[, cod_dose := transform_target(cod_target)]
  d[, so2_exposure := so2_dose*(so2_emis_4==4)]
  d[, so2_high := so2_exposure*post]
  d[, cod_high := cod_dose*(cod_emis_4==4)*post]
  for (g in c("S","C","B")) {
    d[, (paste0("so2_",g)) := so2_dose*post*(group==g)]
    d[, (paste0("cod_",g)) := cod_dose*post*(group==g)]
  }
  baseline <- list(); static <- list(); tests <- list(); contrasts <- list()
  for (j in 1:3) {
    f <- fit_model("so2_high",j)
    baseline[[j]] <- coefficients(f,"so2_high")[, column := j]
  }
  for (model in c(names(specs),"event")) {
    dynamic <- model == "event"
    terms <- if (dynamic) year_terms else specs[[model]]
    rhs <- if (dynamic) "i(year,so2_exposure,ref=2005)" else paste(terms,collapse="+")
    f <- fit_model(rhs,demean=model=="additive")
    stopifnot(setequal(names(coef(f)),terms),degrees_freedom(f,"t")==df)
    b <- coef(f)[terms]
    v <- vcov(f)[terms,terms,drop=FALSE]
    u <- diag(length(terms)); dimnames(u) <- list(terms,terms)
    covariances[[paste(scale_name,model,sep="_")]] <- list(beta=b,vcov=v,row_hash=row_hash)
    z <- coefficients(f,terms)
    if (dynamic) {
      z[, `:=`(year=years,reference=FALSE)]
      ref <- copy(z[1L])
      ref[, `:=`(year=2005,reference=TRUE,estimate=0,se=NA_real_,lower=NA_real_,upper=NA_real_,p_value=NA_real_)]
      ev <- rbind(z,ref)[order(year)]
      tests[[model]] <- cbind(data.table(model=model,test="pre_2001_2004"),wald(b,v,u[years<2005,]))
    } else {
      if (model=="so2_only") baseline[[4L]] <- copy(z)[, column := 4L]
      static[[model]] <- z[, `:=`(model=model,term=terms)]
      w <- setNames(double(length(terms)),terms)
      if ("so2_high" %in% terms) w["so2_high"] <- step else w[c("so2_S","so2_B")] <- step*weights
      ct <- interval(crossprod(w,b),sqrt(drop(crossprod(w,v%*%w))))
      ct[, `:=`(model=model,step=step,weight_S=unname(weights["S"]),weight_B=unname(weights["B"]),
                percent=100*expm1(estimate),percent_lower=100*expm1(lower),percent_upper=100*expm1(upper))]
      contrasts[[model]] <- ct
      if (model=="additive") {
        # With identical rows and fixed regressors, the change in the SO2 slope is
        # minus the residualized auxiliary slope times the joint COD coefficient.
        x <- f$X_demeaned
        aux <- drop(crossprod(x[,"so2_high"],x[,"cod_high"])/crossprod(x[,"so2_high"]))
        change <- interval(-aux*b["cod_high"],abs(aux)*sqrt(v["cod_high","cod_high"]))
        change[, residualized_auxiliary_slope := aux]
        stopifnot(abs(change$estimate-(b["so2_high"]-static$so2_only$estimate))<1e-7)
        rm(x)
      }
      if (model=="restricted4") {
        a <- rbind(u["so2_B",]-u["so2_S",],u["cod_B",]-u["cod_C",])
        tests[[model]] <- cbind(data.table(model=model,test="equal_own_slopes"),wald(b,v,a))
      }
      if (model=="full6") {
        tests[[model]] <- cbind(data.table(model=model,test="zero_cross_slopes"),wald(b,v,u[c("so2_C","cod_S"),]))
      }
    }
    message(scale_name," ",model," N=",nobs(f)," first slope=",signif(b[1],7))
    rm(f)
  }
  result[[scale_name]] <- list(baseline=rbindlist(baseline),static=rbindlist(static),event=ev,
       change=change,tests=rbindlist(tests),contrasts=rbindlist(contrasts))
}
check_sources()
out <- tempfile(".fits-",tmpdir=dirname(dest))
stopifnot(dir.create(out))
for (name in names(result[[1]])) {
  all_scales <- rbindlist(lapply(result,`[[`,name),idcol="scale")
  fwrite(all_scales,file.path(out,paste0(name,".csv")))
}
fwrite(support,file.path(out,"support.csv"))
fwrite(annual,file.path(out,"annual_sample.csv"))
fwrite(rbindlist(flows),file.path(out,"sample_flow.csv"))
fwrite(unique(d[,.(cic2,so2_emis_4,cod_emis_4,group)])[order(cic2)],file.path(out,"industry_groups.csv"))
fwrite(data.table(firm_years=nrow(d),firms=n_firms,clusters=clusters,provinces=uniqueN(d$prov),
     industries=uniqueN(d$cic2),mean_employment=mean(d$employment),sd_employment=sd(d$employment),
     singletons=0L,row_sha256=row_hash),file.path(out,"sample_identity.csv"))
saveRDS(covariances,file.path(out,"coefficients_covariances.rds"))
writeLines(capture.output(sessionInfo()),file.path(out,"session_info.txt"))
stopifnot(!file.exists(dest),file.rename(out,dest))
