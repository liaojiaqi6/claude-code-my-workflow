# Shi and Xu Table 2 from raw ASIF survey records. Run from the project root.
# The original record is the counting unit. Identity fields are audit fields.
if (.Platform$OS.type=="windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(haven);library(jsonlite)})
source("scripts/R/i1_latest_helpers.R",encoding="UTF-8")
source("scripts/R/industry_2002_harmonize.R",encoding="UTF-8")
setDTthreads(4L)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)<=1L)
run <- if (length(args)) args[[1]] else "output/shi_xu_2018_raw_sample_20261130"
out <- file.path(run,"panel")
stopifnot(!file.exists(out))
previous <- "output/shi_xu_2018_table2_20261129"
paths <- c(raw="Data/ASIF9809_raw.dta",prices="Data/deflator_long.dta",
           industry=file.path(previous,"exposure/industry.csv"),
           provinces=file.path(previous,"exposure/provinces.csv"),
           mapping=file.path(previous,"panel/mapping_tuples.csv"),
           classifier="scripts/R/shi_xu_2018_panel.R")
sha <- function(path) {
  con <- file(path,"rb")
  on.exit(close(con))
  as.character(openssl::sha256(con))[[1L]]
}
stamp <- file.info(paths)[,c("size","mtime")]
hashes <- vapply(paths,sha,"")
pin <- read_json(file.path(previous,"panel/receipt.json"),simplifyVector=TRUE)
mapping_pin <- read_json(file.path(previous,"export_log_order/receipt.json"),simplifyVector=TRUE)
model_pin <- read_json(file.path(previous,"models/run_receipt.json"),simplifyVector=TRUE)
stopifnot(hashes["prices"]==pin$sha256$deflators,hashes["mapping"]==mapping_pin$sha256$mapping,
          hashes["classifier"]==pin$sha256$script,hashes["industry"]==model_pin$inputs$industry,
          hashes["provinces"]==model_pin$inputs$province)
fields <- c(year="统计时间",gy="工业企业标识码",supplier="企业匹配唯一标识码",sector="行业门类代码",
            raw2="行业大类代码",raw3="行业中类代码",raw4="行业小类代码",
            reg6="省地县码",reg12="行政区划代码",exports="其中出口交货值千元")
message("Loading unfiltered raw ASIF records")
d <- as.data.table(zap_labels(read_dta(paths["raw"],col_select=tidyselect::all_of(unname(fields)))))
setnames(d,unname(fields),names(fields))
stopifnot(nrow(d)==3005274L)
for (f in c("gy","supplier")) {
  id_text <- trimws(as.character(d[[f]]))
  id_text[!nzchar(id_text) | is.na(id_text)] <- NA_character_
  set(d,j=f,value=id_text)
}
if (!is.numeric(d$exports)) set(d,j="exports",value=parse_numeric_text(d$exports))
stopifnot(!any(is.infinite(d$exports)))
flow <- list()
id_stats <- function(d) {
  with_gy <- d[!is.na(gy),.(gy,year)]
  with_supplier <- d[!is.na(supplier),.(supplier,year)]
  data.table(records=nrow(d),raw_firm_ids=uniqueN(with_gy$gy),duplicate_id_year_rows=sum(duplicated(with_gy)),
             missing_id_records=nrow(d)-nrow(with_gy),supplier_ids=uniqueN(with_supplier$supplier),
             duplicate_supplier_year_rows=sum(duplicated(with_supplier)),missing_supplier_records=nrow(d)-nrow(with_supplier))
}
record <- function(label,x) {
  point <- id_stats(x)
  point[,stage:=label]
  setcolorder(point,"stage")
  flow[[length(flow)+1L]] <<- point
}
record("01 Raw ASIF archive, all years and sectors",d)
d <- d[year %between% c(2002L,2009L)]
record("02 Survey years 2002–2009",d)
d <- d[sector=="C"]
record("03 Original manufacturing sector",d)
d[,export_status:=fcase(is.na(exports),"missing",exports<0,"negative",exports==0,"zero",default="positive")]
field_counts <- d[,.(records=.N),by=.(year,export_status)][order(year,export_status)]
manufacturing_counts <- d[,.(manufacturing_records=.N),by=year]
# Use the archived province extraction. Distinct names ensure lookup uses normalized codes.
short_code <- normalize_region_code(d$reg6)
short_code[!grepl("^[0-9]{6}$",short_code)] <- NA_character_
long_code <- trimws(as.character(d$reg12))
long_code[!grepl("^[0-9]{6}([0-9]{6})?$",long_code)] <- NA_character_
set(d,j="province",value=as.integer(substr(fcoalesce(long_code,short_code),1L,2L)))
provinces <- fread(paths["provinces"])$province
raw_reported <- d[,.(records=.N,exporters=sum(export_status=="positive"),
                   observed_zeros=sum(export_status=="zero"),missing_exports=sum(export_status=="missing"),
                   negative_exports=sum(export_status=="negative"),
                   positive_nominal_export_total=sum(exports[export_status=="positive"]),
                   signed_nominal_export_total=sum(exports,na.rm=TRUE)),by=.(province,reported_industry=raw2,year)]
setorder(raw_reported,province,reported_industry,year)
stopifnot(sum(raw_reported$records)==nrow(d),
          all(raw_reported[,records==exporters+observed_zeros+missing_exports+negative_exports]))
d <- d[province %in% provinces]
record("04 Raw province has published target",d)
for (f in c("raw2","raw3","raw4")) set(d,j=f,value=normalize_industry_code(d[[f]]))
d[,old_vintage:=year==2002L]
tuples <- c("raw2","raw3","raw4","old_vintage")
mapping_cols <- c(tuples,"old2","reverse_status")
mapping <- fread(paths["mapping"],select=mapping_cols)
bridge <- fread(paths["industry"])[,.(old2=industry,exposure_cic2)]
stopifnot(!anyDuplicated(mapping,by=tuples),nrow(bridge)==30)
new_tuples <- unique(d[,..tuples])[!mapping,on=tuples]
new_tuple_count <- nrow(new_tuples)
if (new_tuple_count) {
  exprs <- as.list(parse(paths["classifier"],encoding="UTF-8"))
  exprs <- Filter(function(e) is.call(e) && identical(e[[1]],as.name("<-")) && identical(e[[2]],as.name("classify")),exprs)
  stopifnot(length(exprs)==1L)
  classify <- eval(exprs[[1]][[3]])
  newer <- classify(new_tuples,load_industry_reference_gate2(),bridge)
  mapping <- rbind(mapping,newer[,..mapping_cols])
}
before_join <- nrow(d)
d <- merge(d[,c(tuples,"province","year","gy","supplier","exports","export_status"),with=FALSE],
           mapping,by=tuples,all.x=TRUE,sort=FALSE)
stopifnot(nrow(d)==before_join,!anyNA(d$reverse_status))
allocation <- d[,.(records=.N),by=.(year,reverse_status,export_status)][order(year,reverse_status,export_status)]
d <- d[!is.na(old2),.(province,industry=old2,year,gy,supplier,exports,export_status)]
record("05 Historical industry has unique published exposure",d)
exposure_eligible <- d[,.(eligible_sector_records=.N,missing_exports=sum(export_status=="missing"),
                          negative_exports=sum(export_status=="negative")),by=year]
prices <- as.data.table(read_dta(paths["prices"],col_select=c("ind2","year","pj")))
prices[,exposure_cic2:=as.integer(ind2)]
prices <- merge(bridge,prices,by="exposure_cic2")
stopifnot(!anyDuplicated(prices,by=c("old2","year")),nrow(prices[year==1998 & pj==100])==30L)
d[prices,on=.(industry=old2,year),pj:=i.pj]
stopifnot(all(is.finite(d$pj) & d$pj>0))
main <- d[export_status %chin% c("zero","positive")]
record("06 Observed nonnegative export record (primary)",main)
unreported_zero <- d[export_status!="negative"]
record("Alternative after 05: missing exports coded zero",unreported_zero)
aggregate_cells <- function(records) {
  # Missing values in the alternative contribute one to weight, zero to both totals.
  cells <- records[,.(weight=.N,exporters=sum(export_status=="positive"),
                    nominal_export_total=sum(exports,na.rm=TRUE),
                    real_export_total=sum(exports*(100/pj),na.rm=TRUE)),
                   by=.(province,industry,year)]
  cells[,exporter_share:=exporters/weight]
  cells[exporters>0,mean_real_exports:=real_export_total/exporters]
  cells[,log_mean_real_exports:=log(mean_real_exports)]
  setorder(cells,province,industry,year)
  stopifnot(!anyDuplicated(cells,by=c("province","industry","year")),
      sum(cells$weight)==nrow(records),sum(cells$exporters)==sum(records$exports>0,na.rm=TRUE),
      isTRUE(all.equal(sum(cells$nominal_export_total),sum(records$exports,na.rm=TRUE),tolerance=1e-12)),
      isTRUE(all.equal(sum(cells$real_export_total),sum(records$exports*(100/records$pj),na.rm=TRUE),tolerance=1e-12)),
      all((cells$exporters==0)==is.na(cells$log_mean_real_exports)),all(is.finite(cells[exporters>0,log_mean_real_exports])),
      setequal(cells$year,2002:2009),setequal(cells$province,provinces),setequal(cells$industry,bridge$old2))
  cells
}
cells <- aggregate_cells(main)
other <- aggregate_cells(unreported_zero)
stopifnot(sum(other$weight)-sum(cells$weight)==sum(is.na(d$exports)),
          sum(other$exporters)==sum(cells$exporters))
common <- merge(cells,other,by=c("province","industry","year"),suffixes=c("_main","_other"),all=TRUE)
stopifnot(all(common[is.na(weight_main),exporters_other]==0L),
          all(common[!is.na(weight_main),weight_main<=weight_other & exporters_main==exporters_other]),
          all(common[exporters_main>0,abs(log_mean_real_exports_main-log_mean_real_exports_other)]<1e-12))
# Compare the raw counts to identically classified, cleaned records from the same archive.
archive <- fread("output/shi_xu_2018_share_audit_20261129/support/cells.csv")[sample=="ancestor_all"]
coverage <- merge(archive,cells,by=c("province","industry","year"),all.x=TRUE,suffixes=c("_clean","_raw"))
stopifnot(!anyNA(coverage$weight_raw),all(coverage$weight_raw>=coverage$weight_clean),
          all(coverage$exporters_raw>=coverage$exporters_clean))
summarize <- function(cells,label) {
  outcome <- function(x,y,response) {
    mu <- weighted.mean(y,x$weight)
    data.table(sample=label,outcome=response,cells=nrow(x),records=sum(x$weight),
      exporter_records=sum(x$exporters),provinces=uniqueN(x$province),industries=uniqueN(x$industry),
      weighted_mean=mu,weighted_sd=sqrt(weighted.mean((y-mu)^2,x$weight)*nrow(x)/(nrow(x)-1L)))
  }
  v <- cells[exporters>0]
  rbind(outcome(cells,cells$exporter_share,"exporter_share"),outcome(v,v$mean_real_exports,"ln_mean_exports"))
}
summary <- rbind(summarize(cells,"raw"),summarize(other,"missing_as_zero"))
years <- cells[,.(primary_records=sum(weight),exporter_records=sum(exporters),primary_cells=.N,
                 positive_export_cells=sum(exporters>0),positive_cell_records=sum(weight[exporters>0])),by=year]
years <- merge(merge(years,manufacturing_counts,by="year"),exposure_eligible,by="year")
stopifnot(nrow(years)==8L,all(years$primary_records+years$missing_exports+years$negative_exports==years$eligible_sector_records),
          identical(stamp,file.info(paths)[,c("size","mtime")]))
dir.create(run,recursive=TRUE,showWarnings=FALSE)
tmp <- tempfile(".raw-cells-",tmpdir=run)
stopifnot(dir.create(tmp))
outputs <- list(cells=cells,cells_missing_as_zero=other,flow=rbindlist(flow),summary=summary,
                years=years,export_status=field_counts,industry_allocation=allocation,
                raw_reported_cells=raw_reported)
for (key in names(outputs)) fwrite(outputs[[key]],file.path(tmp,paste0(key,".csv")))
write_json(list(raw_source=paths["raw"],raw_source_rows=3005274L,new_source_code_tuples=new_tuple_count,
  selection="Source survey years 2002–2009, manufacturing, published province and a uniquely mapped historical industry. No firm identity filter or deduplication. Every source row counts.",
  export_value="Recorded zero denotes a nonexporter. Missing and negative export values excluded in primary. Missing treated as nonexporters only in sensitivity. Negative excluded in both.",
  sum_definitions="Province-industry-year totals: count of eligible survey reports, count of positives, sum of nominal and sum of real export deliveries in 1998 thousand yuan. Cell log outcome is the logarithm of total real deliveries divided by the number of positive records.",
  identifier_counts="Industrially assigned GY and supplier-enterprise IDs are descriptive. Duplicate ID-year rows counts additional rows beyond the first among nonmissing raw IDs. Identity codes do not define the analysis universe.",
  inputs_sha256=as.list(hashes),cells_sha256=sha(file.path(tmp,"cells.csv")),missing_cells_sha256=sha(file.path(tmp,"cells_missing_as_zero.csv")),
  script_sha256=sha("scripts/R/shi_xu_raw_sample_panel.R")),file.path(tmp,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(out),file.rename(tmp,out))
print(rbindlist(flow))
print(summary)
