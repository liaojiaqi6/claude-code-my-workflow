# Observed land finance over the same years as the municipal work programmes.
# Input: validated prefectural yearbook/published land panels and land-text eligibility.
# Output: full-sample and text-overlap estimates, common-sample pretests, and model receipt.
suppressPackageStartupMessages({
  library(data.table)
  library(fixest)
})
set.seed(42)
out <- file.path("output","prefecture_work_reports","land_pledges")
sources <- file.path("output","prefecture_land_yearbooks","analysis")
programmes <- fread(file.path(out,"coded_panel.csv"),encoding="UTF-8")
key <- c("city_code_2005","year")
stopifnot(!anyDuplicated(programmes,by=key))
eligibility <- programmes[,.(city_code_2005,year,eligible)]
henan <- fread(file.path(sources,"matched_henan_yearbook.csv"),encoding="UTF-8")
ratio <- fread(file.path(sources,"matched_fiscal_ratio.csv"),encoding="UTF-8")
stopifnot(!anyDuplicated(henan,by=key),!anyDuplicated(ratio,by=key),
          length(unique(henan$amount_label))==1,all(henan$amount_label=="出让收入"),
          all(henan$grant_amount_10k_yuan>0),all(henan$grant_area_ha>0),all(henan$grants_n>0))
henan[, `:=`(grant_value=log(grant_amount_10k_yuan),grant_area=log(grant_area_ha),grant_count=log(grants_n))]

results <- list()
fits <- list()
diagnostics <- list()
for (name in c("ratio_pp","grant_value","grant_area","grant_count")) {
  nationwide <- name=="ratio_pp"
  land <- if (nationwide) ratio[ratio_status=="matched"] else henan
  d <- merge(land,eligibility,by=key)
  d <- d[is.finite(get(name))]
  d[, post := as.integer(year>=2007)]
  for (scope in c("all_land","speech_overlap")) {
    dd <- if (scope=="speech_overlap") d[eligible==1] else copy(d)
    repeat {
      n <- nrow(dd)
      dd <- dd[, if (uniqueN(post)==2) .SD,by=city_code_2005]
      dd <- dd[, if (uniqueN(city_code_2005)>=2L) .SD,by=.(province,year)]
      if (nrow(dd)==n) break
    }
    cluster <- if (nationwide) ~province else ~city_code_2005
    groups <- if (nationwide) uniqueN(dd$province) else uniqueN(dd$city_code_2005)
    stopifnot(groups>=3L)
    fixed <- if (nationwide) "city_code_2005 + province^year" else "city_code_2005 + year"
    fit <- function(rhs) feols(as.formula(paste(name,"~",rhs,"|",fixed)),data=dd,vcov=cluster)
    main <- fit("post:so2_dose + post:cod_dose")
    event <- fit("i(year, so2_dose, ref=2005) + i(year, cod_dose, ref=2005)")
    id <- paste(name,scope)
    fits[[id]] <- list(main=main,event=event)
    stopifnot(nobs(main)==nrow(dd),nobs(event)==nrow(dd))
    ci <- confint(main)
    b <- coef(main)
    fmt <- if (nationwide) identity else function(x) 100*expm1(x)
    results[[id]] <- data.table(outcome=name,sample=scope,pollutant=ifelse(grepl("so2",names(b)),"SO2","COD"),
                                estimate=fmt(unname(b)),ci_low=fmt(ci[names(b),1]),ci_high=fmt(ci[names(b),2]),
                                p=unname(pvalue(main)),unit=if(nationwide) "percentage points" else "percent",
                                city_years=nobs(main),cities=uniqueN(dd$city_code_2005),clusters=groups)
    terms <- grep("^year::200[34]:",names(coef(event)),value=TRUE)
    stopifnot(length(terms)==4L)
    pre <- coef(event)[terms]
    cov <- vcov(event)[terms,terms,drop=FALSE]
    p_joint <- if(qr(cov)$rank==4L) pf(drop(crossprod(pre,solve(cov,pre)))/4,4,groups-1,lower.tail=FALSE) else NA_real_
    diagnostics[[id]] <- data.table(outcome=name,sample=scope,joint_pre_p=p_joint,
                                     pre_city_years=sum(dd$post==0),post_city_years=sum(dd$post==1))
  }
}
betas <- rbindlist(results)
pretests <- rbindlist(diagnostics)
fwrite(betas,file.path(out,"observed_land_estimates.csv"))
fwrite(pretests,file.path(out,"observed_land_pretests.csv"))
saveRDS(list(models=fits,estimates=betas,pretests=pretests,input_md5=tools::md5sum(file.path(out,"coded_panel.csv"))),
        file.path(out,"observed_land_models.rds"))
