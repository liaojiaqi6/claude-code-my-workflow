# Exporter participation in Shi & Xu (2018), Table 2. Compare inclusive
# employment floors on final-GY firm-years with the same historical industries.
# Run from the project root after the primary Table 2 panel.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(haven); library(jsonlite)})
source("scripts/R/i1_latest_helpers.R", encoding="UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding="UTF-8")
setDTthreads(4L)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args) <= 1L)
run <- if (length(args)) args[1L] else "output/shi_xu_2018_emp30_20261130"
out <- file.path(run, "panel")
stopifnot(!file.exists(out))
base <- "output/shi_xu_2018_table2_20261129"
source_file <- "Data/ASIF_final.dta"
pins <- read_json(file.path(base,"panel/receipt.json"),simplifyVector=TRUE)
extra_pins <- read_json(file.path(base,"export_log_order/receipt.json"),simplifyVector=TRUE)
release <- read_json("output/asif_card_gy_final_20261118/published.json",simplifyVector=TRUE)
base_cells <- file.path(base,"panel/cells.csv")
map_file <- file.path(base,"panel/mapping_tuples.csv")
hash <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  as.character(openssl::sha256(con))[[1L]]
}
paths <- c(asif=source_file, benchmark=base_cells, mapping=map_file)
expected <- c(pins$sha256$ASIF,pins$sha256$cells,extra_pins$sha256$mapping)
stamp <- file.info(source_file)[,c("size","mtime")]
stopifnot(release$passed,stamp$size==release$outputs$ASIF_final$bytes,
          pins$sha256$ASIF==release$outputs$ASIF_final$sha256,
          all(vapply(paths,hash,"")==expected))

fields <- c(firm="firm_id_final",preferred="analysis_preferred",year="year",sector="行业门类代码",
  reg6="省地县码",reg12="行政区划代码",raw2="行业大类代码",raw3="行业中类代码",raw4="行业小类代码",
  exports="其中出口交货值千元",avg="全部从业人员年平均人数人",end="年末从业人员合计人",
  other_emp="从业人数合计",opened_y="开业成立时间年",opened_m="开业成立时间月",
  assets="资产总计千元",liquid="流动资产合计千元",fixed="固定资产合计千元",
  net="固定资产净值年平均余额千元",output="工业总产值_当年价格千元",sales="主营业务产品销售收入千元",
  inv_start="年初存货千元",inv_end="存货千元")
message("Reading final-GY ASIF")
d <- as.data.table(read_dta(source_file,col_select=tidyselect::all_of(unname(fields))))
setnames(d,unname(fields),names(fields))
d <- d[preferred==1 & sector=="C" & year %between% c(2002L,2009L)]
stopifnot(nrow(d)==2176480L,uniqueN(d$firm)==621457L,!anyNA(d$firm),
          !anyDuplicated(d,by=c("firm","year")))
for (f in names(fields)[match("exports",names(fields)):length(fields)]) {
  if (!is.numeric(d[[f]])) set(d,j=f,value=parse_numeric_text(d[[f]]))
}
r6 <- normalize_region_code(d$reg6)
r6[!grepl("^[0-9]{6}$",r6)] <- NA_character_
r12 <- trimws(as.character(d$reg12))
r12[!grepl("^[0-9]{6}([0-9]{6})?$",r12)] <- NA_character_
d[,province:=as.integer(substr(fcoalesce(r12,r6),1L,2L))]
provinces <- c(11:15,21:23,31:37,41:46,50:54,61:65)
d[,emp:=fcoalesce(as.numeric(avg),as.numeric(end),as.numeric(other_emp))]
d[year==2004L & !is.finite(output),output:=sales-inv_start+inv_end]
d <- d[province %in% provinces & is.finite(exports) & exports>=0 &
    is.finite(assets) & is.finite(sales) & is.finite(output) &
    (!year %in% pins$net_fixed_surveyed_years | is.finite(net)) &
    is.finite(emp) & emp>=8 &
    (!is.finite(liquid)|liquid<=assets) & (!is.finite(fixed)|fixed<=assets) &
    (!is.finite(net)|net<=assets) &
    (!is.finite(opened_m)|(opened_m %between% c(1,12) & opened_m==floor(opened_m))) &
    (!is.finite(opened_y)|(opened_y>=1000 & opened_y<=year & opened_y==floor(opened_y))),
    .(firm,province,year,raw2,raw3,raw4,old_vintage=year==2002L,emp,exporter=exports>0)]
tuple <- c("raw2","raw3","raw4","old_vintage")
for (f in tuple[1:3]) set(d,j=f,value=normalize_industry_code(d[[f]]))
mapping <- fread(map_file,select=c(tuple,"old2"))
stopifnot(!anyDuplicated(mapping,by=tuple))
mapping[,known:=TRUE]
d <- merge(d,mapping,by=tuple,all.x=TRUE,sort=FALSE)
stopifnot(all(d$known))
d <- d[!is.na(old2),.(firm,industry=old2,province,year,emp,exporter)]

keys <- c("province","industry","year")
cells <- list()
summary <- list()
for (cutoff in c(8L,30L)) {
  selected <- d[emp>=cutoff]
  cell <- selected[,.(weight=.N,exporters=sum(exporter)),by=keys]
  cell[, `:=`(threshold=cutoff,exporter_share=exporters/weight)]
  cells[[as.character(cutoff)]] <- cell
  summary[[as.character(cutoff)]] <- data.table(threshold=cutoff,
    firm_years=nrow(selected),firms=uniqueN(selected$firm),exporters=sum(selected$exporter),
    n_cells=nrow(cell),positive_cells=sum(cell$exporters>0),provinces=uniqueN(cell$province),
    industries=uniqueN(cell$industry))
}
cells <- rbindlist(cells)
setcolorder(cells,c("threshold",keys,"weight","exporters","exporter_share"))
setorderv(cells,c("threshold",keys))
summary <- rbindlist(summary)
bands <- d[,.(firm_years=.N,exporters=sum(exporter)),by=.(employment_band=fcase(
                 emp<30,"8 to below 30",emp==30,"Exactly 30",default="Above 30"))]
setorder(bands,employment_band)
baseline <- fread(base_cells,select=c(keys,"weight","exporters","exporter_share"))
check <- merge(baseline,cells[threshold==8],by=keys,all=TRUE,suffixes=c("_released","_new"))
stopifnot(nrow(check)==7163L,!anyNA(check),
          all(check$weight_released==check$weight_new),all(check$exporters_released==check$exporters_new),
          max(abs(check$exporter_share_released-check$exporter_share_new))<1e-12)
inner <- cells[threshold==8][cells[threshold==30],on=keys]
stopifnot(!anyNA(inner),all(inner$i.weight<=inner$weight),all(inner$i.exporters<=inner$exporters),
          all(inner$i.weight-inner$i.exporters<=inner$weight-inner$exporters),
          summary[threshold==8,firm_years]-summary[threshold==30,firm_years]==bands[employment_band=="8 to below 30",firm_years],
          summary[threshold==8,exporters]-summary[threshold==30,exporters]==bands[employment_band=="8 to below 30",exporters],
          summary[threshold==30,firm_years]==bands[employment_band!="8 to below 30",sum(firm_years)],
          bands[employment_band=="Exactly 30",firm_years]>0L,
          identical(stamp,file.info(source_file)[,c("size","mtime")]),
          all(vapply(paths[-1],hash,"")==expected[-1]))
dir.create(run,recursive=TRUE,showWarnings=FALSE)
temp <- tempfile(".cells-",tmpdir=run)
stopifnot(dir.create(temp))
fwrite(cells,file.path(temp,"cells.csv"))
fwrite(summary,file.path(temp,"summary.csv"))
fwrite(bands,file.path(temp,"cutoff_bands.csv"))
write_json(list(description="Same preferred final-GY manufacturing firm-years, historical division assignments and screens as the released Shi and Xu Table 2 panel, filtered by year-specific employment.",
  employee_measure="Annual average employment, with year-end and other total employment as fallbacks, in that order.",
  inclusive_yearly_minimum=c(8L,30L),matched_released_cells=nrow(check),
  dropped_cells=summary[threshold==8,n_cells]-summary[threshold==30,n_cells],
  input_sha256=as.list(setNames(expected,names(paths))),
  script_sha256=hash("scripts/R/shi_xu_emp30_cells.R"),cells_sha256=hash(file.path(temp,"cells.csv"))),
  file.path(temp,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(out),file.rename(temp,out))
print(summary)
print(bands)
