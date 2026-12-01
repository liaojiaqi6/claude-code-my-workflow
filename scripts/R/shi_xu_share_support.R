# Shi and Xu Table 2 participation: source vintage and survey-threshold checks.
# Run from the repository root. Retain the published historical industry mapping.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(haven); library(fixest); library(jsonlite)})
source("scripts/R/i1_latest_helpers.R", encoding="UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding="UTF-8")
setDTthreads(4L)
setFixest_nthreads(4L)
prior <- "output/shi_xu_2018_table2_20261129"
root <- "output/shi_xu_2018_share_audit_20261129"
dest <- file.path(root, "support")
stopifnot(!file.exists(dest))
dir.create(root,recursive=TRUE,showWarnings=FALSE)
pin <- read_json(file.path(prior,"panel/receipt.json"),simplifyVector=TRUE)
tuples <- c("raw2","raw3","raw4","old_vintage")
map <- fread(file.path(prior,"panel/mapping_tuples.csv"),select=c(tuples,"old2"))
map[,known_tuple:=TRUE]
gas <- fread(file.path(prior,"exposure/industry.csv"),select=c("industry","so2_emissions"))
prov <- fread(file.path(prior,"exposure/provinces.csv"),select=c("province","so2_target"))
files <- c(final="Data/ASIF_final.dta",ancestor="Data/ASIF9809_raw.dta")
stamps <- file.info(files)[,c("size","mtime")]
fields <- c(year="统计时间",gy="工业企业标识码",sector="行业门类代码",reg6="省地县码",reg12="行政区划代码",
    raw2="行业大类代码",raw3="行业中类代码",raw4="行业小类代码",register="djzclx",control="kgqk",
    exports="其中出口交货值千元",avg="全部从业人员年平均人数人",end="年末从业人员合计人",
    other_emp="从业人数合计",opened_y="开业成立时间年",opened_m="开业成立时间月",
    assets="资产总计千元",liquid="流动资产合计千元",fixed="固定资产合计千元",
    net="固定资产净值年平均余额千元",output="工业总产值_当年价格千元",sales="主营业务产品销售收入千元",
    inv_start="年初存货千元",inv_end="存货千元")

read_coverage <- function(path, final) {
  use <- if (final) c(fields,preferred="analysis_preferred",firm="firm_id_final") else fields
  message("Reading ",path)
  d <- as.data.table(read_dta(path,col_select=tidyselect::all_of(unname(use))))
  setnames(d,unname(use),names(use))
  d <- d[year %between% c(2002L,2009L) & sector=="C"]
  if (!final) d[,preferred:=1L]
  for (f in names(fields)[match("register",names(fields)):length(fields)]) {
    if (!is.numeric(d[[f]])) set(d,j=f,value=parse_numeric_text(d[[f]]))
  }
  r6 <- normalize_region_code(d$reg6)
  r6[!grepl("^[0-9]{6}$",r6)] <- NA_character_
  r12 <- trimws(as.character(d$reg12))
  r12[!grepl("^[0-9]{6}([0-9]{6})?$",r12)] <- NA_character_
  d[,province:=as.integer(substr(fcoalesce(r12,r6),1L,2L))]
  d[,emp:=fcoalesce(as.numeric(avg),as.numeric(end),as.numeric(other_emp))]
  d[year==2004L & !is.finite(output),output:=sales-inv_start+inv_end]
  d <- d[province %in% prov$province & is.finite(exports) & exports>=0 &
       is.finite(assets) & is.finite(sales) & is.finite(output) &
       (!year %in% pin$net_fixed_surveyed_years | is.finite(net)) & is.finite(emp) & emp>=8 &
       (!is.finite(liquid)|liquid<=assets) & (!is.finite(fixed)|fixed<=assets) & (!is.finite(net)|net<=assets) &
       (!is.finite(opened_m)|(opened_m %between% c(1,12) & opened_m==floor(opened_m))) &
       (!is.finite(opened_y)|(opened_y>=1000 & opened_y<=year & opened_y==floor(opened_y)))]
  if (final) stopifnot(!anyDuplicated(d[preferred==1],by=c("firm","year")))
  d[,old_vintage:=year==2002L]
  for (f in c("raw2","raw3","raw4")) set(d,j=f,value=normalize_industry_code(d[[f]]))
  # Use the same classifier for rare tuples found only in the earlier source.
  missing <- unique(d[,..tuples])[!map,on=tuples]
  lookup <- map
  if (nrow(missing)) {
    exprs <- parse("scripts/R/shi_xu_2018_panel.R",encoding="UTF-8")
    classifier <- Filter(function(e) is.call(e) && identical(e[[1L]],as.name("<-")) &&
                              identical(e[[2L]],as.name("classify")),as.list(exprs))
    stopifnot(length(classifier)==1L)
    classify <- eval(classifier[[1L]][[3L]])
    bridge <- fread(file.path(prior,"exposure/industry.csv"))[,.(old2=industry,exposure_cic2)]
    extra <- classify(missing,load_industry_reference_gate2(),bridge)
    lookup <- rbind(map,extra[,c(tuples,"old2"),with=FALSE][,known_tuple:=TRUE])
  }
  d <- merge(d,lookup,by=tuples,all.x=TRUE,sort=FALSE)
  stopifnot(all(d$known_tuple))
  d <- d[!is.na(old2),.(province,industry=old2,year,gy,preferred,exports,sales,register,control)]
  d[,state:=register %in% c(110,151) | control %in% 1]
  d[,known_ownership:=register %in% c(110,120,130,140:143,149:152,159:160,170:174,190,200:240,290,300:340,390) |
                        control %in% c(1:5,9)]
  d
}

collapse <- function(d) d[,.(weight=.N,exporters=sum(exports>0L)),by=.(province,industry,year)]
audit <- function(d) d[,.(source_records=.N,extra_raw_gy_years=sum(duplicated(gy[!is.na(gy) & nzchar(gy)])),
                         missing_gy=sum(is.na(gy)|!nzchar(gy))),by=year]
final <- read_coverage(files["final"],TRUE)
annual <- list(final=audit(final))
data <- list(final_all=collapse(final),final_preferred=collapse(final[preferred==1]))
primary <- final[preferred==1]
remove_threshold <- with(primary,sales<5000 & !state & known_ownership)
data$survey_threshold <- collapse(primary[!remove_threshold])
threshold <- primary[,.(below_5000=sum(sales<5000),retained_state=sum(sales<5000 & state),
          retained_unknown=sum(sales<5000 & !state & !known_ownership),excluded=sum(sales<5000 & !state & known_ownership)),by=year]
stopifnot(sum(data$final_preferred$weight)==2126555L, sum(remove_threshold)==sum(threshold$excluded))
rm(final,primary)
invisible(gc())
ancestor <- read_coverage(files["ancestor"],FALSE)
annual$ancestor <- audit(ancestor)
data$ancestor_all <- collapse(ancestor)
rm(ancestor)
invisible(gc())
base <- fread(file.path(prior,"panel/cells.csv"),select=c("province","industry","year","weight","exporters"))
keys <- c("province","industry","year")
setorderv(base,keys)
stopifnot(isTRUE(all.equal(base,setorderv(copy(data$final_preferred),keys),check.attributes=FALSE)))
fit <- function(cells) {
  d <- merge(merge(cells,gas,by="industry",all.x=TRUE),prov,by="province",all.x=TRUE)
  d[,y:=exporters/weight]
  d[,x:=log(fifelse(so2_target==0,1,so2_target))*as.integer(year>=2006)*log(so2_emissions)]
  d[,py:=.GRP,by=.(province,year)]
  d[,iy:=.GRP,by=.(industry,year)]
  d[,pi_group:=.GRP,by=.(province,industry)]
  m <- feols(y~x|py+iy+pi_group,d,weights=~weight,vcov=~pi_group,fixef.rm="none",fixef.tol=1e-9)
  mu <- weighted.mean(d$y,d$weight)
  stopifnot(nobs(m)==nrow(d))
  data.table(firm_records=sum(d$weight),exporters=sum(d$exporters),n_cells=nrow(d),mean=mu,
    sd=sqrt(weighted.mean((d$y-mu)^2,d$weight)*nrow(d)/(nrow(d)-1L)),
    estimate=unname(coef(m)[1]),se=unname(se(m)[1]))
}
fits <- rbindlist(lapply(data,fit),idcol="sample")
stopifnot(abs(fits[sample=="final_preferred",estimate]-.00111197752352358)<1e-10)
comp <- merge(data$final_all,data$ancestor_all,by=keys,all=TRUE,suffixes=c("_final","_ancestor"))
for (v in setdiff(names(comp),keys)) set(comp,which(is.na(comp[[v]])),v,0)
cc <- comp[,.(cells=.N, changed_weights=sum(weight_final!=weight_ancestor),changed_exporters=sum(exporters_final!=exporters_ancestor),
               final_rows=sum(weight_final),earlier_rows=sum(weight_ancestor)),by=year][order(year)]
staged <- tempfile(".support-",root)
stopifnot(dir.create(staged))
fwrite(fits,file.path(staged,"source_and_threshold.csv"))
fwrite(threshold,file.path(staged,"survey_threshold_counts.csv"))
fwrite(rbindlist(annual,idcol="source"),file.path(staged,"raw_identity_counts.csv"))
fwrite(cc,file.path(staged,"vintage_cells_by_year.csv"))
fwrite(rbindlist(data,idcol="sample"),file.path(staged,"cells.csv"))
stopifnot(identical(stamps,file.info(files)[,c("size","mtime")]))
write_json(list(files=as.list(files),bytes=stamps$size,script_sha256=unname(tools::sha256sum("scripts/R/shi_xu_share_support.R")),
   state="registration 110 or 151, or state control code 1; preserve unknown ownership below cutoff",
   source="All archived survey rows versus all final-GY source rows under identical screens. Primary verification separately applies final preferred flag."),
   file.path(staged,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(dest),file.rename(staged,dest))
print(fits)
