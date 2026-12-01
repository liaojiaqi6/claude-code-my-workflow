# Positive-firm log outcomes on the identical firm-years used in the primary
# Table 2 reconstruction. Replay firm eligibility and validate every cell against
# the signed primary panel before releasing the additional export-value measure.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite)})
source("scripts/R/i1_latest_helpers.R", encoding="UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding="UTF-8")
setDTthreads(4L)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)<=1L)
root <- if (length(args)) args[1L] else "output/shi_xu_2018_table2_20261129"
published <- file.path(root,"panel")
out <- file.path(root,"export_log_order")
stopifnot(!file.exists(out))
pin <- read_json(file.path(published,"receipt.json"),simplifyVector=TRUE)
release <- read_json("output/asif_card_gy_final_20261118/published.json",simplifyVector=TRUE)
asif <- "Data/ASIF_final.dta"
cells_file <- file.path(published,"cells.csv")
prices_file <- "Data/deflator_long.dta"
industry_file <- file.path(root,"exposure/industry.csv")
mapping_file <- file.path(published,"mapping_tuples.csv")
hash <- function(path) {
  con <- file(path,open="rb")
  on.exit(close(con))
  as.vector(as.character(openssl::sha256(con)),mode="character")
}
stamp <- file.info(asif)[,c("size","mtime"),drop=FALSE]
stopifnot(release$passed,identical(hash(asif),pin$sha256$ASIF),
          identical(pin$sha256$ASIF,release$outputs$ASIF_final$sha256),
          identical(hash(cells_file),pin$sha256$cells),identical(hash(prices_file),pin$sha256$deflators),
          identical(hash("scripts/R/shi_xu_2018_panel.R"),pin$sha256$script))
fields <- c(firm_id="firm_id_final",preferred="analysis_preferred",year="year",sector="行业门类代码",
    reg6="省地县码",reg12="行政区划代码",raw2="行业大类代码",raw3="行业中类代码",raw4="行业小类代码",
    exports="其中出口交货值千元",avg="全部从业人员年平均人数人",end="年末从业人员合计人",
    other_emp="从业人数合计",opened_y="开业成立时间年",opened_m="开业成立时间月",
    assets="资产总计千元",liquid="流动资产合计千元",fixed="固定资产合计千元",
    net="固定资产净值年平均余额千元",output="工业总产值_当年价格千元",sales="主营业务产品销售收入千元",
    inv_start="年初存货千元",inv_end="存货千元")
message("Reading final-GY records for the Table 2 log-order comparison")
d <- as.data.table(read_dta(asif,col_select=tidyselect::all_of(unname(fields))))
setnames(d,unname(fields),names(fields))
d <- d[preferred==1 & sector=="C" & year %between% c(2002L,2009L)]
stopifnot(nrow(d)==2176480L,!anyDuplicated(d,by=c("firm_id","year")))
measures <- names(fields)[match("exports",names(fields)):length(fields)]
for (f in measures) if (!is.numeric(d[[f]])) set(d,j=f,value=parse_numeric_text(d[[f]]))
r6 <- normalize_region_code(d$reg6)
r6[!grepl("^[0-9]{6}$",r6)] <- NA_character_
r12 <- trimws(as.character(d$reg12))
r12[!grepl("^[0-9]{6}([0-9]{6})?$",r12)] <- NA_character_
d[, province := as.integer(substr(fcoalesce(r12,r6),1L,2L))]
d[, emp := fcoalesce(as.numeric(avg),as.numeric(end),as.numeric(other_emp))]
d[year==2004L & !is.finite(output),output:=sales-inv_start+inv_end]
provs <- c(11:15,21:23,31:37,41:46,50:54,61:65)
d <- d[province %in% provs & is.finite(exports) & exports>=0 &
       is.finite(assets) & is.finite(sales) & is.finite(output) &
       (!year %in% pin$net_fixed_surveyed_years | is.finite(net)) &
       is.finite(emp) & emp>=8 &
       (!is.finite(liquid) | liquid<=assets) & (!is.finite(fixed) | fixed<=assets) &
       (!is.finite(net) | net<=assets) &
       (!is.finite(opened_m) | (opened_m %between% c(1,12) & opened_m==floor(opened_m))) &
       (!is.finite(opened_y) | (opened_y>=1000 & opened_y<=year & opened_y==floor(opened_y))),
       .(province,year,raw2,raw3,raw4,old_vintage=year==2002L,exports)]
for (f in c("raw2","raw3","raw4")) set(d,j=f,value=normalize_industry_code(d[[f]]))
lookup_cols <- c("raw2","raw3","raw4","old_vintage")
lookup <- fread(mapping_file,select=c(lookup_cols,"old2"))
stopifnot(!anyDuplicated(lookup,by=lookup_cols))
d <- merge(d,lookup,by=lookup_cols,all.x=TRUE,sort=FALSE)[!is.na(old2),.(province,industry=old2,year,exports)]
bridge <- fread(industry_file,select=c("industry","exposure_cic2"))
prices <- as.data.table(read_dta(prices_file,col_select=c("ind2","year","pj")))
prices[, exposure_cic2:=as.integer(ind2)]
prices <- merge(bridge,prices,by="exposure_cic2")[,.(industry,year,pj)]
d <- merge(d,prices,by=c("industry","year"),all.x=TRUE,sort=FALSE)
stopifnot(all(is.finite(d$pj) & d$pj>0))
d[, real := exports*100/pj]
by_cell <- d[, {
    pos <- real[real>0]
    .(weight=.N,exporters=length(pos),mean_real_exports_all=mean(real),
      log_mean_real_exports=if (length(pos)) log(mean(pos)) else NA_real_,
      mean_log_real_exports=if (length(pos)) mean(log(pos)) else NA_real_)
  },by=.(province,industry,year)]
key <- c("province","industry","year")
base <- fread(cells_file,select=c(key,"weight","exporters","mean_real_exports_all","log_mean_real_exports"))
check <- merge(by_cell,base,by=key,suffixes=c("","_base"),all=TRUE)
stopifnot(nrow(check)==nrow(base),!anyNA(check$weight),!anyNA(check$weight_base),
          all(check$weight==check$weight_base),all(check$exporters==check$exporters_base),
          isTRUE(all.equal(check$mean_real_exports_all,check$mean_real_exports_all_base,tolerance=1e-12)),
          isTRUE(all.equal(check$log_mean_real_exports,check$log_mean_real_exports_base,tolerance=1e-12)),
          identical(stamp,file.info(asif)[,c("size","mtime"),drop=FALSE]))
values <- check[exporters>0L,.(province,industry,year,weight,exporters,mean_log_real_exports,
                     log_mean_real_exports=log_mean_real_exports_base,
                     geo_mean_real_exports=exp(mean_log_real_exports))]
setorderv(values,key)
stopifnot(all(values$mean_log_real_exports<=values$log_mean_real_exports+1e-12),
          nrow(values)==sum(base$exporters>0L),sum(values$exporters)==sum(base$exporters))
geo <- values$geo_mean_real_exports
geo_mean <- weighted.mean(geo,values$weight)
geo_sd <- sqrt(weighted.mean((geo-geo_mean)^2,values$weight)*nrow(values)/(nrow(values)-1L))
stage <- tempfile(".sx-log-order-",root)
stopifnot(dir.create(stage))
fwrite(values,file.path(stage,"values.csv"))
write_json(list(cells=nrow(values),eligible_firms_in_positive_cells=sum(values$weight),
   exporter_firm_years=sum(values$exporters),geometric_value_weighted_mean=geo_mean,
   geometric_value_weighted_sd=geo_sd,
   primary="Equation 1 prose: log of arithmetic mean real export values across positive exporters",
   alternate="Table 2 heading diagnostic: arithmetic mean of individual log real positive export values",
   sha256=list(script=hash("scripts/R/shi_xu_2018_panel_log_values.R"),primary_script=pin$sha256$script,
       primary_cells=pin$sha256$cells,asif=pin$sha256$ASIF,deflator=pin$sha256$deflators,
       mapping=hash(mapping_file),industry=hash(industry_file),values=hash(file.path(stage,"values.csv")))),
   file.path(stage,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(out),file.rename(stage,out))
message(sprintf("Reconstructed all %d primary cells; %d positive. Weighted geometric mean %.3f.",
    nrow(check),nrow(values),geo_mean))
