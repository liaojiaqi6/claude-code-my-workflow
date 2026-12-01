# Shi and Xu (2018), Table 2. Province-industry-year cells aggregated from raw ASIF.
# Fit after shi_xu_raw_sample_panel.R. Run from the repository root.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({
  library(data.table)
  library(digest)
  library(fixest)
  library(jsonlite)
})
setDTthreads(4L)
setFixest_nthreads(4L)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)<=1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_raw_sample_20261130"
clean <- "output/shi_xu_2018_own_sample_20261130"
prior <- "output/shi_xu_2018_table2_20261129"
destination <- file.path(run,"models")
stopifnot(!file.exists(destination))
paths <- c(raw=file.path(run,"panel/cells.csv"),
  missing_as_zero=file.path(run,"panel/cells_missing_as_zero.csv"),
  raw_receipt=file.path(run,"panel/receipt.json"),
  cleaned=file.path(clean,"panel/cells.csv"),
  cleaned_receipt=file.path(clean,"panel/receipt.json"),
  cleaned_model_receipt=file.path(clean,"models/receipt.json"),
  cleaned_reference=file.path(clean,"models/estimates.csv"),
  benchmark=file.path(prior,"models/benchmark.csv"),
  province=file.path(prior,"exposure/provinces.csv"),industry=file.path(prior,"exposure/industry.csv"))
hashes <- setNames(unname(tools::sha256sum(paths)),names(paths))
raw_receipt <- read_json(paths["raw_receipt"], simplifyVector=TRUE)
clean_receipt <- read_json(paths["cleaned_receipt"], simplifyVector=TRUE)
historical_inputs <- read_json(paths["cleaned_model_receipt"],simplifyVector=TRUE)$inputs
stopifnot(length(raw_receipt$cells_sha256)==1L,length(raw_receipt$missing_cells_sha256)==1L,
          hashes["raw"]==raw_receipt$cells_sha256,hashes["missing_as_zero"]==raw_receipt$missing_cells_sha256,
          hashes["cleaned"]==clean_receipt$cells_sha256,
          hashes["province"]==historical_inputs$province, hashes["industry"]==historical_inputs$industry)
industry <- fread(paths["industry"],select=c("industry","so2_emissions"))
province <- fread(paths["province"],select=c("province","so2_target"))
stopifnot(nrow(industry)==30L,nrow(province)==31L,!anyDuplicated(industry$industry),
          !anyDuplicated(province$province),all(industry$so2_emissions>0),all(province$so2_target>=0),
          sum(province$so2_target==0)==5L)
keys <- c("province","industry","year")
weighted_keys <- c(keys,"weight")
common_fields <- c(weighted_keys,"exporters","exporter_share","mean_real_exports","log_mean_real_exports")
outcomes <- c("exporter_share","ln_mean_exports")
correction <- ssc(K.adj=TRUE,K.fixef="nonnested",G.adj=TRUE,G.df="min",t.df="min")

prepare <- function(label) {
  fields <- common_fields
  if (label!="cleaned") fields <- c(fields,"nominal_export_total","real_export_total")
  d <- fread(paths[label],select=fields)
  stopifnot(!anyDuplicated(d,by=keys),setequal(d$year,2002:2009),all(d$weight>0 & d$weight==floor(d$weight)),
            all(d$exporters %between% list(0,d$weight) & d$exporters==floor(d$exporters)),
            max(abs(d$exporter_share-d$exporters/d$weight))<1e-12,
            all(is.na(d[exporters==0L,log_mean_real_exports])),
            all(is.finite(d[exporters>0L,log_mean_real_exports])),
            max(abs(d[exporters>0L,log(mean_real_exports)-log_mean_real_exports]))<1e-10)
  if (label!="cleaned") {
    expected <- fifelse(d$exporters>0,d$mean_real_exports*d$exporters,0)
    stopifnot(all(d$real_export_total>=0),all(d$nominal_export_total>=0),
              all((d$exporters>0)==(d$real_export_total>0)),all((d$exporters>0)==(d$nominal_export_total>0)),
              max(abs(expected-d$real_export_total)/pmax(1,d$real_export_total))<1e-10)
  }
  merged <- merge(merge(d,industry,by="industry",all.x=TRUE),province,by="province",all.x=TRUE)
  stopifnot(nrow(merged)==nrow(d), !anyNA(merged[,.(so2_target,so2_emissions)]))
  setorderv(merged,keys)
  merged[,so2:=log(fifelse(so2_target==0,1,so2_target))*(year>=2006L)*log(so2_emissions)]
  merged[,py:=.GRP,by=.(province,year)]
  merged[,iy:=.GRP,by=.(industry,year)]
  merged[,pi_group:=.GRP,by=.(province,industry)]
  setnames(merged,"log_mean_real_exports","ln_mean_exports")
  merged
}

designs <- lapply(setNames(c("raw","missing_as_zero","cleaned"),c("raw","missing_as_zero","cleaned")),prepare)
counts <- merge(designs$raw[,c(weighted_keys,"exporters","real_export_total"),with=FALSE],
                designs$missing_as_zero[,c(weighted_keys,"exporters","real_export_total"),with=FALSE],
                by=keys,all=TRUE,suffixes=c("_raw","_zero"))
stopifnot(!anyNA(counts$weight_zero))
counts[is.na(weight_raw),`:=`(weight_raw=0,exporters_raw=0,real_export_total_raw=0)]
stopifnot(all(counts$weight_zero>=counts$weight_raw), all(counts$exporters_raw==counts$exporters_zero),
          max(abs(counts$real_export_total_raw-counts$real_export_total_zero)/
              pmax(1,counts$real_export_total_raw))<1e-10)

# Match the archived finite-sample correction and verify it from province–industry scores.
estimate <- function(d,response,sample_name) {
  s <- d[is.finite(get(response))]
  s[,y:=get(response)]
  m <- feols(y~so2|py+iy+pi_group,s,weights=~weight,vcov=~pi_group,ssc=correction,
             fixef.rm="none",fixef.tol=1e-9,demeaned=TRUE,notes=FALSE)
  obs_count <- nrow(s)
  g <- uniqueN(s$pi_group)
  stopifnot(identical(obs(m),seq_len(obs_count)), all(m$weights==s$weight),
            !length(m$collin.var),degrees_freedom(m,"t")==g-1L)
  w <- s$weight
  x <- as.numeric(m$X_demeaned)
  within_y <- m$y_demeaned
  ssx <- sum(w*x*x)
  b <- sum(w*x*within_y)/ssx
  k <- degrees_freedom(m,"k",vcov=~pi_group,ssc=correction)
  set(s,j="influence",value=w*x*(within_y-x*b)/ssx*sqrt(g/(g-1L)*(obs_count-1L)/(obs_count-k)))
  scores <- s[,.(score=sum(influence)),by=.(province,industry)]
  se <- sqrt(sum(scores$score^2))
  half <- qt(.975,g-1L)*se
  p <- 2*pt(-abs(b/se),g-1L)
  db <- abs(b-as.numeric(coef(m)))
  dse <- abs(se-unname(fixest::se(m)))
  stopifnot(db<1e-10,dse<1e-10,abs(p-coeftable(m)[1,4])<1e-10)
  level <- if (response=="exporter_share") s$exporter_share else s$mean_real_exports
  level_mean <- weighted.mean(level,w)
  level_sd <- sqrt(weighted.mean((level-level_mean)^2,w)*obs_count/(obs_count-1L))
  result <- data.table(sample=sample_name,outcome=response,estimate=b,se=se,ci_low=b-half,ci_high=b+half,p=p,
       r2=as.numeric(r2(m,"r2")),n_cells=obs_count,n_clusters=g,weight_total=sum(w),exporters=sum(s$exporters),
       provinces=uniqueN(s$province),industries=uniqueN(s$industry),mean_level=level_mean,sd_level=level_sd,
       weighted_key_sha256=digest(as.data.frame(s[,..weighted_keys]),algo="sha256"))
  list(result=result,scores=scores,keys=s[,..weighted_keys],checks=data.table(sample=sample_name,
       outcome=response,coefficient_error=db,se_error=dse))
}

results <- list()
for (sample_name in names(designs)) for (response in outcomes) {
  key <- paste(sample_name,response,sep="_")
  results[[key]] <- estimate(designs[[sample_name]],response,sample_name)
}
all_fits <- rbindlist(lapply(results,`[[`,"result"))
reference <- fread(paths["cleaned_reference"])[model=="so2_only" & term=="so2"]
cleaned_check <- merge(all_fits[sample=="cleaned"],reference,by="outcome",suffixes=c("_rerun","_sealed"))
stopifnot(nrow(cleaned_check)==2L)
for (v in c("estimate","se","ci_low","ci_high","p","r2","n_cells","n_clusters","weight_total")) {
  stopifnot(max(abs(cleaned_check[[paste0(v,"_rerun")]]-cleaned_check[[paste0(v,"_sealed")]]))<1e-9)
}
pair <- function(response) {
  raw <- results[[paste0("raw_",response)]]
  cleaned <- results[[paste0("cleaned_",response)]]
  clusters <- merge(raw$scores,cleaned$scores,by=c("province","industry"),all=TRUE,suffixes=c("_raw","_cleaned"))
  clusters[is.na(score_raw),score_raw:=0]
  clusters[is.na(score_cleaned),score_cleaned:=0]
  overlap <- merge(raw$keys,cleaned$keys,by=keys,all=TRUE,suffixes=c("_raw","_cleaned"))
  delta <- raw$result$estimate-cleaned$result$estimate
  se <- sqrt(sum((clusters$score_raw-clusters$score_cleaned)^2))
  g <- nrow(clusters)
  half <- qt(.975,g-1L)*se
  data.table(outcome=response,raw_so2=raw$result$estimate,cleaned_so2=cleaned$result$estimate,delta=delta,
      paired_se=se,ci_low=delta-half,ci_high=delta+half,p=if (se>0) 2*pt(-abs(delta/se),g-1L) else NA_real_,
      n_clusters_union=g,common_cells=overlap[!is.na(weight_raw)&!is.na(weight_cleaned),.N],
      raw_only_cells=overlap[!is.na(weight_raw)&is.na(weight_cleaned),.N],
      cleaned_only_cells=overlap[is.na(weight_raw)&!is.na(weight_cleaned),.N],
      delta_firm_years=raw$result$weight_total-cleaned$result$weight_total)
}
changes <- rbindlist(lapply(outcomes,pair))
bmarks <- fread(paths["benchmark"],select=c("outcome","published_b","published_se","published_n","published_r2"))
comparison <- merge(all_fits[sample=="raw"],bmarks,by="outcome")
totals <- rbindlist(lapply(c("raw","missing_as_zero"),function(name) {
  z <- designs[[name]]
  data.table(sample=name,report_count=sum(z$weight),exporters=sum(z$exporters),
    nominal_export_total=sum(z$nominal_export_total),real_export_total=sum(z$real_export_total),
    cells=nrow(z),positive_cells=z[exporters>0L,.N])
}))
stopifnot(nrow(comparison)==2L,identical(unname(hashes),unname(tools::sha256sum(paths))))
stage <- tempfile(".raw-models-",tmpdir=run)
stopifnot(dir.create(stage))
fwrite(all_fits[sample!="cleaned"],file.path(stage,"estimates.csv"))
fwrite(changes,file.path(stage,"sample_changes.csv"))
fwrite(comparison,file.path(stage,"benchmark.csv"))
fwrite(totals,file.path(stage,"aggregate_sums.csv"))
fwrite(cleaned_check,file.path(stage,"cleaned_check.csv"))
fwrite(rbindlist(lapply(results,`[[`,"checks")),file.path(stage,"numerical_checks.csv"))
write_json(list(inputs=as.list(hashes),script=unname(tools::sha256sum("scripts/R/shi_xu_raw_sample_fits.R")),
    treatment="Post is 2006–2009. Log positive percentage-point SO2 targets, assigning zero targets zero on the transformed scale, times post times log national average industry SO2.",
    weights="Total included survey records in each province-industry-year cell for both outcomes.",
    fixed_effects=c("province-year","industry-year","province-industry"),
    inference="Province-industry clusters. CR1, nonnested fixed effects, t(G-1), retaining singletons.",
    contrasts="Raw minus cleaned. Cluster influence vectors aligned by actual province and historical industry, with zero influence for absent clusters. Inference conditional on observed designs.",
    versions=c(R=as.character(getRversion()),fixest=as.character(packageVersion("fixest")))),
    file.path(stage,"receipt.json"),auto_unbox=TRUE,pretty=TRUE)
stopifnot(!file.exists(destination),file.rename(stage,destination))
print(all_fits)
print(changes)
