# Shi and Xu, Table 2: sensitivity collapsing the raw two-digit survey codes.
# Requires only the reported-code cell sums, yearbook exposure keys and prices.
if (.Platform$OS.type=="windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(haven);library(fixest)})
source("scripts/R/industry_2002_harmonize.R",encoding="UTF-8")
setDTthreads(4L)
setFixest_nthreads(4L)
run <- "output/shi_xu_2018_raw_sample_20261130"
dest <- file.path(run,"reported_divisions")
stopifnot(!file.exists(dest))
exposure <- "output/shi_xu_2018_table2_20261129/exposure"
categories <- fread(file.path(exposure,"industry.csv"),encoding="UTF-8")[,.(old2=industry,modern=exposure_cic2,so2_emissions)]
targets <- fread(file.path(exposure,"provinces.csv"))
v <- fread(file.path(run,"panel/raw_reported_cells.csv"),encoding="UTF-8")
v[,old_vintage:=year==2002L]
v[,division:=normalize_industry_code(reported_industry)]
v[,modern:=division]
# The wholesale division (62) in 1994 alone cannot identify the recycling activity.
historical <- categories[old2!=62L]
v[old_vintage==TRUE,modern:=historical$modern[match(division,historical$old2)]]
v[,known:=province %in% targets$province & modern %in% categories$modern]
excluded <- v[known==FALSE,.(records=sum(records)),by=.(year,reported_industry)]
z <- v[known==TRUE,.(weight=sum(exporters+observed_zeros),exporters=sum(exporters),
  nominal_total=sum(positive_nominal_export_total)),by=.(province,modern,year)][weight>0]
prices <- as.data.table(read_dta("Data/deflator_long.dta",col_select=c("ind2","year","pj")))
prices[,modern:=as.integer(ind2)]
z[prices,on=.(modern,year),pj:=i.pj]
z[categories,on="modern",emissions:=i.so2_emissions]
z[targets,on="province",target:=i.so2_target]
z[,real_total:=nominal_total*100/pj]
z[,exporter_share:=exporters/weight]
z[exporters>0,ln_mean_exports:=log(real_total/exporters)]
z[,x:=as.integer(year>=2006L)*log(fifelse(target==0,1,target))*log(emissions)]
z[,py:=.GRP,by=.(province,year)]
z[,iy:=.GRP,by=.(modern,year)]
z[,cl:=.GRP,by=.(province,modern)]
stopifnot(sum(z$weight)==sum(v[known==TRUE,exporters+observed_zeros]),!anyNA(z$x),
   all(z$pj>0),!anyDuplicated(z,by=c("province","modern","year")),setequal(z$year,2002:2009),
   all(z$exporters<=z$weight),all((z$exporters==0)==is.na(z$ln_mean_exports)))
fit <- function(name) {
  d <- z[is.finite(get(name))]
  d[,y:=get(name)]
  m <- feols(y~x|py+iy+cl,d,weights=~weight,vcov=~cl,fixef.rm="none",fixef.tol=1e-9,demeaned=TRUE)
  b <- as.numeric(coef(m)); s <- as.numeric(se(m)); g <- uniqueN(d$cl)
  xwithin <- drop(m$X_demeaned)
  stopifnot(nobs(m)==nrow(d),abs(sum(d$weight*xwithin*m$y_demeaned)/sum(d$weight*xwithin^2)-b)<1e-10)
  half <- qt(.975,g-1L)*s
  data.table(outcome=name,estimate=b,se=s,ci_low=b-half,ci_high=b+half,p=2*pt(-abs(b/s),g-1L),
    n_cells=nrow(d),weight_total=sum(d$weight),exporters=sum(d$exporters),n_clusters=g,r2=unname(r2(m,"r2")))
}
est <- rbind(fit("exporter_share"),fit("ln_mean_exports"))
tmp <- tempfile(".reported-divisions-",tmpdir=run);stopifnot(dir.create(tmp))
fwrite(est,file.path(tmp,"estimates.csv"))
fwrite(excluded[order(year,reported_industry)],file.path(tmp,"unassigned.csv"))
fwrite(z[order(province,modern,year),.(province,industry_2002=modern,year,weight,exporters,nominal_total,real_total,exporter_share,ln_mean_exports)],file.path(tmp,"cells.csv"))
stopifnot(!file.exists(dest),file.rename(tmp,dest))
print(est)
