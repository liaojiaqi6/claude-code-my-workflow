# Shi and Xu Table 2 export outcomes on the project's saved production firm-years.
# Execute from project root. All previously released samples are read-only inputs.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite)})
source("scripts/R/i1_latest_helpers.R", encoding="UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding="UTF-8")
setDTthreads(4L)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)<=1L)
run <- if (length(args)) args[[1L]] else "output/shi_xu_2018_own_sample_20261130"
out <- file.path(run,"panel")
stopifnot(!file.exists(out))
gate <- "output/final_gy_i1_industrial_20261123/gate"
prior <- "output/shi_xu_2018_table2_20261129"
paths <- c(production=file.path(gate,"asif_panel.rds"),manifest=file.path(gate,"manifest.rds"),
           asif="Data/ASIF_final.dta",prices="Data/deflator_long.dta",
           history=file.path(prior,"panel/mapping_tuples.csv"),
           industry=file.path(prior,"exposure/industry.csv"),
           provinces=file.path(prior,"exposure/provinces.csv"))
prev <- read_json(file.path(prior,"panel/receipt.json"),simplifyVector=TRUE)
prev_log <- read_json(file.path(prior,"export_log_order/receipt.json"),simplifyVector=TRUE)
prev_fit <- read_json(file.path(prior,"models/run_receipt.json"),simplifyVector=TRUE)
release <- read_json("output/asif_card_gy_final_20261118/published.json",simplifyVector=TRUE)
manifest <- readRDS(paths["manifest"])
sha <- function(f) {
  con <- file(f,"rb")
  on.exit(close(con))
  as.character(openssl::sha256(con))[[1L]]
}
stamp <- file.info(paths)[,c("size","mtime")]
hashes <- vapply(paths,sha,"")
stopifnot(isTRUE(manifest$passed),isTRUE(release$passed),
          unname(tools::md5sum(paths["production"]))==manifest$artifacts[["asif_panel.rds"]],
          hashes["asif"]==release$outputs$ASIF_final$sha256,hashes["asif"]==prev$sha256$ASIF,
          hashes["prices"]==prev$sha256$deflators,hashes["history"]==prev_log$sha256$mapping,
          hashes["industry"]==prev_fit$inputs$industry,hashes["provinces"]==prev_fit$inputs$province)

flow <- list()
by_year <- list()
count_sample <- function(x,label) {
  k <- length(flow)+1L
  flow[[k]] <<- x[,.(stage=label,firm_years=.N,firms=uniqueN(firm_id))]
  by_year[[k]] <<- x[,.(stage=label,firm_years=.N,firms=uniqueN(firm_id)),by=year]
}
project <- as.data.table(readRDS(paths["production"]))[,.(record_id,firm_id,year,city,cic2)]
stopifnot(!anyNA(project),!anyDuplicated(project$record_id),
          !anyDuplicated(project,by=c("firm_id","year")),nrow(project)==989667L)
count_sample(project,"01 All production firm-years, 2001–2009")
bridge <- fread(paths["industry"],encoding="UTF-8",select=c("industry","exposure_cic2"))
stopifnot(nrow(bridge)==30L,!anyDuplicated(bridge$industry),!anyDuplicated(bridge$exposure_cic2))
project <- project[cic2 %in% bridge$exposure_cic2]
count_sample(project,"02 Manufacturing, 2001–2009")
project <- project[year %between% c(2002L,2009L)]
count_sample(project,"03 Manufacturing, 2002–2009")
stopifnot(nrow(project)==849959L,uniqueN(project$firm_id)==135192L,uniqueN(project$city)==305L)

# The GY production gate used identical original source-row positions and final IDs
# in the paired ASIF-CARD release. Require all three keys and preferred status.
fields <- c(record_id="source_record_id",raw_firm="firm_id_final",source_year="year",
            preferred="analysis_preferred",raw_sector="行业门类代码",reg6="省地县码",reg12="行政区划代码",
            raw2="行业大类代码",raw3="行业中类代码",raw4="行业小类代码",exports="其中出口交货值千元")
message("Matching original export deliveries onto the verified production membership")
raw <- as.data.table(zap_labels(read_dta(paths["asif"],col_select=tidyselect::all_of(unname(fields)))))
setnames(raw,unname(fields),names(fields))
stopifnot(nrow(raw)==release$source_rows,!anyNA(raw$record_id),!anyDuplicated(raw$record_id))
raw <- raw[project,on="record_id",nomatch=NA]
stopifnot(nrow(raw)==nrow(project),identical(raw$record_id,project$record_id),!anyNA(raw$raw_firm),
          all(raw$raw_firm==raw$firm_id),all(raw$source_year==raw$year),all(raw$preferred==1),
          all(raw$raw_sector=="C"))
rm(project)

if (!is.numeric(raw$exports)) raw[,exports:=parse_numeric_text(exports)]
raw[,export_status:=fcase(!is.finite(exports),"missing",exports<0,"negative",exports==0,"zero",default="positive")]
export_counts <- raw[,.(firm_years=.N),by=.(year,export_status)][order(year,export_status)]
raw <- raw[export_status %chin% c("zero","positive")]
count_sample(raw,"04 Recorded nonnegative export deliveries")
primary_code <- normalize_region_code(raw$reg6)
primary_code[!grepl("^[0-9]{6}$",primary_code)] <- NA_character_
secondary_code <- trimws(as.character(raw$reg12))
secondary_code[!grepl("^[0-9]{6}([0-9]{6})?$",secondary_code)] <- NA_character_
set(raw,j="province",value=as.integer(substr(fcoalesce(secondary_code,primary_code),1L,2L)))
province_list <- fread(paths["provinces"])$province
# Every preferred manufacturing source row in the 2002–2009 universe passed
# this stage in the original Shi-Xu build. Its production subset must do so too.
stopifnot(all(raw$province %in% province_list))
raw[,geography_status:=fcase(!province %in% province_list,"outside or missing",
           province!=city%/%100L,"different from production city province",default="same province")]
geography <- raw[,.(firm_years=.N,firms=uniqueN(firm_id)),by=.(year,geography_status)][order(year)]
raw <- raw[province %in% province_list]
count_sample(raw,"05 Province with published target")
tuple <- c("raw2","raw3","raw4","old_vintage")
for (f in tuple[1:3]) set(raw,j=f,value=normalize_industry_code(raw[[f]]))
raw[,old_vintage:=year==2002L]
mapping <- fread(paths["history"],select=c(tuple,"old2","reverse_status"))
stopifnot(!anyDuplicated(mapping,by=tuple))
d <- merge(raw[,c("record_id","firm_id","province","year","exports",tuple),with=FALSE],
           mapping,by=tuple,all.x=TRUE,sort=FALSE)
stopifnot(nrow(d)==nrow(raw),!anyDuplicated(d$record_id),!anyNA(d$reverse_status))
rm(raw)
allocation <- d[,.(firm_years=.N,exporters=sum(exports>0)),by=.(year,reverse_status)][order(year,reverse_status)]
d <- d[!is.na(old2),.(record_id,firm_id,province,industry=old2,year,exports)]
count_sample(d,"06 Unique historical division with published exposure")
stopifnot(!anyDuplicated(d,by=c("firm_id","year")))
prices <- as.data.table(read_dta(paths["prices"],col_select=c("ind2","year","pj")))
prices[,exposure_cic2:=as.integer(ind2)]
prices <- merge(bridge,prices,by="exposure_cic2")
stopifnot(!anyDuplicated(prices,by=c("industry","year")),
          nrow(prices[year==1998 & pj==100])==nrow(bridge))
d[prices,on=.(industry,year),pj:=i.pj]
stopifnot(all(is.finite(d$pj) & d$pj>0))
d[,real_exports:=exports*100/pj]
cells <- d[,.(weight=.N,exporters=sum(exports>0),exporter_share=mean(exports>0),
              mean_real_exports=if (any(exports>0)) mean(real_exports[exports>0]) else NA_real_),
            by=.(province,industry,year)]
cells[,log_mean_real_exports:=log(mean_real_exports)]
setorder(cells,province,industry,year)
stopifnot(sum(cells$weight)==nrow(d),sum(cells$exporters)==sum(d$exports>0),
          !anyDuplicated(cells,by=c("province","industry","year")),
          all(is.na(cells$log_mean_real_exports)==(cells$exporters==0)),!anyNA(cells$exporter_share),
          all(is.finite(cells[exporters>0,log_mean_real_exports])),
          abs(sum(cells[exporters>0,mean_real_exports*exporters])-sum(d$real_exports))<1e-10*sum(d$real_exports))
make_summary <- function(cells) {
  bind <- function(x,y,outcome) {
    mu <- weighted.mean(y,x$weight)
    data.table(outcome=outcome,cells=nrow(x),firm_years=sum(x$weight),exporter_firm_years=sum(x$exporters),
      provinces=uniqueN(x$province),industries=uniqueN(x$industry),weighted_mean=mu,
      weighted_sd=sqrt(weighted.mean((y-mu)^2,x$weight)*nrow(x)/(nrow(x)-1)))
  }
  value <- cells[exporters>0L]
  rbind(bind(cells,cells$exporter_share,"exporter_share"),
        bind(value,value$mean_real_exports,"ln_mean_exports"))
}
summ <- make_summary(cells)
annual <- cells[,.(firm_years=sum(weight),exporter_firm_years=sum(exporters),cells=.N,
           positive_cells=sum(exporters>0),positive_cell_firm_years=sum(weight[exporters>0])),by=year][order(year)]
stopifnot(identical(stamp,file.info(paths)[,c("size","mtime")]))
dir.create(run,recursive=TRUE,showWarnings=FALSE)
stage <- tempfile(".panel-",tmpdir=run)
stopifnot(dir.create(stage))
outputs <- list(cells=cells,flow=rbindlist(flow),flow_by_year=rbindlist(by_year),summary=summ,
                years=annual,industry_allocation=allocation,export_field=export_counts,
                geography=geography)
for (key in names(outputs)) fwrite(outputs[[key]],file.path(stage,paste0(key,".csv")))
write_json(list(membership="November 23 three-sector final-GY production panel; period and manufacturing selection applied after original continuity/production screens.",
    source_join="source_record_id; all rows also verified against firm_id_final, year, analysis_preferred == 1 and original manufacturing sector C.",
    industry="Published historical two-digit classification from the November 29 release's original-code tuples.",
    exports="Raw export delivery value in thousand yuan. Recorded zero denotes non-exporter. Missing or negative records excluded. Positive exports divided by industry-year output-price index pj/100.",
    value_summary="Cell mean real export delivery among exporters, before logarithms. Both models use total eligible firm count as analytical weight. Positive-cell weight includes non-exporters.",
    inputs_sha256=as.list(hashes),cells_sha256=sha(file.path(stage,"cells.csv")),
    panel_keys_sha256=digest::digest(d[order(record_id),.(record_id,firm_id,year)],algo="sha256"),
    script_sha256=sha("scripts/R/shi_xu_own_sample_panel.R")),file.path(stage,"receipt.json"),
    auto_unbox=TRUE,pretty=TRUE)
stopifnot(!file.exists(out),file.rename(stage,out))
print(rbindlist(flow))
print(summ)
