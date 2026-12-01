# Shi and Xu (2018), Table 2: independent export-cell reconstruction using final-GY ASIF.
# Run from repository root. Output contains cell-level aggregates and sample diagnostics.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(haven)
library(jsonlite)
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
setDTthreads(4L)

sha <- function(path) {
  connection <- file(path, open = "rb")
  on.exit(close(connection))
  as.vector(as.character(openssl::sha256(connection)), mode = "character")
}

# The input's contemporaneous raw classification is GB94 for 2002, GB02 thereafter.
# Recover the reverse two-digit division only when all candidate older leaves agree.
classify <- function(tuples, ref, bridge) {
  pairs <- ref$pairs
  old_leaves <- unique(pairs$old_code)
  new_leaves <- unique(ref$official[level == 4L, code])
  tuples[, `:=`(old2 = NA_integer_, new2 = NA_integer_, reverse_status = "unresolved",
               forward_status = "unresolved", candidates_old2 = "")]
  for (i in seq_len(nrow(tuples))) {
    rec <- tuples[i]
    h <- c(rec$raw2, rec$raw3, rec$raw4)
    idx <- which(!is.na(h))
    if (!length(idx)) next
    level <- max(idx) + 1L
    code <- h[level-1L]
    if (any(h[idx] != code %/% (10L ^ (level - (idx + 1L))))) {
      tuples[i, `:=`(reverse_status = "hierarchy_conflict", forward_status = "hierarchy_conflict")]
      next
    }
    mult <- as.integer(10^(4L-level))
    if (rec$old_vintage) {
      leaves <- old_leaves[old_leaves %/% mult == code]
      if (!length(leaves)) next
      old <- unique(leaves %/% 100L)
      stopifnot(length(old) == 1L)
      if (old %in% bridge$old2 && old != 62L) {
        tuples[i, `:=`(old2 = old, reverse_status = "GB94_as_reported")]
      } else {
        tuples[i, reverse_status := "no_published_old_division_or_unverified_recycling"]
      }
      new <- sort(unique(pairs[old_code %in% leaves, new_cic2]))
      if (length(new) == 1L && new %in% bridge$exposure_cic2 &&
          !any(leaves %in% c(3420L,3563L,6290L))) {
        tuples[i, `:=`(new2 = new, forward_status = "unique_forward_new_division")]
      } else tuples[i, forward_status := "ambiguous_or_out_of_scope_forward"]
    } else {
      leaves <- new_leaves[new_leaves %/% mult == code]
      if (!length(leaves)) next
      new <- unique(leaves %/% 100L)
      stopifnot(length(new) == 1L)
      if (!(new %in% bridge$exposure_cic2)) next
      tuples[i, `:=`(new2 = new, forward_status = "GB02_as_reported")]
      old <- sort(unique(pairs[new_code %in% leaves, old_code] %/% 100L))
      tuples[i, candidates_old2 := paste(old, collapse = ",")]
      if (length(old) == 1L && old %in% bridge$old2 &&
          (old != 62L || (level == 4L && code %in% c(4310L,4320L)))) {
        tuples[i, `:=`(old2 = old, reverse_status = if (old == 62L)
          "recycling_activity_proxy_62" else "unique_reverse_old_division")]
      } else tuples[i, reverse_status := if (length(old) > 1L) "multiple_old_divisions" else
        "no_published_old_division_or_unverified_recycling"]
    }
  }
  tuples[]
}

make_cells <- function(firms, assignment, bridge, prices) {
  a <- firms[!is.na(get(assignment)), .(province, year, industry = get(assignment),
                                         exports, fixed_assets)]
  a[, exposure_cic2 := if (assignment == "old2")
    bridge$exposure_cic2[match(industry, bridge$old2)] else industry]
  a <- merge(a, prices, by = c("exposure_cic2", "year"), all.x = TRUE, sort = FALSE)
  stopifnot(all(is.finite(a$pj) & a$pj > 0), all(is.finite(a$ipj) & a$ipj > 0))
  cells <- a[, {
    real <- exports * 100 / pj
    positive <- exports > 0
    .(weight = .N, exporters = sum(positive), exporter_share = mean(positive),
      mean_real_exports = if (any(positive)) mean(real[positive]) else NA_real_,
      mean_real_exports_all = mean(real), mean_nominal_exports_all = mean(exports),
      real_fixed_assets = if (any(is.finite(fixed_assets)))
        mean(fixed_assets[is.finite(fixed_assets)] * 100 / ipj[1L]) else NA_real_)
  }, by = .(province, industry, year)]
  cells[, log_mean_real_exports := log(mean_real_exports)]
  setorder(cells, province, industry, year)
  stopifnot(!anyDuplicated(cells[,.(province, industry, year)]), sum(cells$weight) == nrow(a),
            all((cells$exporters == 0L) == is.na(cells$log_mean_real_exports)),
            all(cells$exporters <= cells$weight), !anyNA(cells$exporter_share))
  cells
}

summarize_cells <- function(cells, definition, screening) {
  value <- cells[exporters > 0L]
  table_stat <- function(dt, field) {
    v <- dt[[field]]
    w <- dt$weight
    ok <- is.finite(v) & w > 0
    v <- v[ok]; w <- w[ok]
    m <- weighted.mean(v, w)
    c(mean = m, sd = sqrt(weighted.mean((v-m)^2, w) * length(v)/(length(v)-1L)))
  }
  s <- table_stat(cells, "exporter_share"); e <- table_stat(value, "mean_real_exports")
  f <- table_stat(cells, "real_fixed_assets")
  data.table(classification=definition, screening=screening,
    firm_years=sum(cells$weight), exporters=sum(cells$exporters),
    participation_cells=nrow(cells), value_cells=nrow(value), industries=uniqueN(cells$industry),
    provinces=uniqueN(cells$province), exporter_share=unname(s[1]), exporter_share_sd=unname(s[2]),
    mean_real_exports=unname(e[1]), mean_real_exports_sd=unname(e[2]),
    all_firm_mean_exports_positive_cells=weighted.mean(value$mean_real_exports_all,value$weight),
    fixed_assets_mean=unname(f[1]), fixed_assets_sd=unname(f[2]))
}

build <- function() {
  root <- "output/shi_xu_2018_table2_20261129"
  out <- file.path(root,"panel")
  if (dir.exists(out)) stop("Published panel exists. Replay in a separate copy of this project.")
  dir.create(root, recursive=TRUE, showWarnings=FALSE)
  work <- tempfile(".sx-cell-build-", root)
  stopifnot(dir.create(work))
  on.exit(if (dir.exists(work)) {
    owned <- normalizePath(work, winslash="/", mustWork=TRUE)
    stopifnot(identical(dirname(owned),normalizePath(root,winslash="/",mustWork=TRUE)),
              startsWith(basename(owned),".sx-cell-build-"))
    unlink(owned, recursive=TRUE)
  }, add=TRUE)
  input <- "Data/ASIF_final.dta"
  pin <- read_json("output/asif_card_gy_final_20261118/published.json", simplifyVector=TRUE)
  stamp <- file.info(input)[,c("size","mtime"),drop=FALSE]
  stopifnot(pin$passed, stamp$size == pin$outputs$ASIF_final$bytes,
            identical(sha(input), pin$outputs$ASIF_final$sha256))
  fields <- c(firm_id="firm_id_final", source_row="source_record_id", preferred="analysis_preferred",
    year="year", sector="行业门类代码", reg6="省地县码", reg12="行政区划代码",
    raw2="行业大类代码", raw3="行业中类代码", raw4="行业小类代码", exports="其中出口交货值千元",
    emp_average="全部从业人员年平均人数人", emp_yearend="年末从业人员合计人", emp_other="从业人数合计",
    established_year="开业成立时间年", established_month="开业成立时间月",
    assets="资产总计千元", liquid_assets="流动资产合计千元", fixed_assets="固定资产合计千元",
    net_fixed="固定资产净值年平均余额千元", output="工业总产值_当年价格千元",
    sales="主营业务产品销售收入千元", inv_start="年初存货千元", inv_end="存货千元")
  message("Reading verified final-GY ASIF")
  d <- as.data.table(read_dta(input,col_select=tidyselect::all_of(unname(fields))))
  setnames(d,unname(fields),names(fields))
  stopifnot(nrow(d)==pin$source_rows,sum(d$preferred)==3977312L)
  d <- d[preferred==1 & year %between% c(2002L,2009L) & sector=="C"]
  stopifnot(nrow(d)==2176480L,uniqueN(d$firm_id)==621457L,!anyNA(d$firm_id),
            !anyDuplicated(d,by=c("firm_id","year")))
  numeric_fields <- names(fields)[match("exports",names(fields)):length(fields)]
  for (f in numeric_fields) if (!is.numeric(d[[f]])) set(d,j=f,value=parse_numeric_text(d[[f]]))
  d[, employment := fcoalesce(as.numeric(emp_average),as.numeric(emp_yearend),as.numeric(emp_other))]
  n6 <- normalize_region_code(d$reg6)
  n6[!grepl("^[0-9]{6}$",n6)] <- NA_character_
  n12 <- trimws(as.character(d$reg12))
  n12[!grepl("^[0-9]{6}([0-9]{6})?$",n12)] <- NA_character_
  d[, province := as.integer(substr(fcoalesce(n12,n6),1L,2L))]
  provs <- c(11:15,21:23,31:37,41:46,50:54,61:65)
  d[,c("preferred","sector","reg12","reg6","emp_average","emp_yearend","emp_other") := NULL]
  coverage <- melt(d[, lapply(.SD,function(v)sum(is.finite(v))),by=year,
     .SDcols=c("exports","assets","net_fixed","liquid_assets","fixed_assets","output","sales",
              "employment","established_month","established_year")], id.vars="year",
     variable.name="field",value.name="finite")
  coverage <- merge(coverage,d[,.(records=.N),by=year],by="year")
  fwrite(coverage,file.path(work,"field_coverage.csv"))
  export_checked <- d[,.(rows=.N,missing=sum(!is.finite(exports)),
    negative=sum(exports<0,na.rm=TRUE),zero=sum(exports==0,na.rm=TRUE),
    positive=sum(exports>0,na.rm=TRUE)),by=year][order(year)]
  stopifnot(sum(export_checked$missing)==2425L,sum(export_checked$negative)==2L)
  fwrite(export_checked,file.path(work,"raw_exports.csv"))

  # The paper's English industry list uses modern names including recycling. The
  # explicit old-to-published name bridge is shared with the exposure construction.
  bridge <- data.table(old2=c(13:37,40:43,62L),exposure_cic2=c(13:37,39:43))
  ref <- load_industry_reference_gate2()
  for (name in c("raw2","raw3","raw4")) set(d,j=name,value=normalize_industry_code(d[[name]]))
  d[,old_vintage:=year==2002L]
  tuple_fields <- c("raw2","raw3","raw4","old_vintage")
  tuples <- classify(unique(d[,..tuple_fields]),ref,bridge)
  d <- merge(d,tuples,by=tuple_fields,all.x=TRUE,sort=FALSE)
  stopifnot(nrow(d)==2176480L)
  fwrite(d[,.(rows=.N),by=.(year,reverse_status,forward_status)][order(year,reverse_status)],
         file.path(work,"mapping_counts.csv"))
  fwrite(tuples,file.path(work,"mapping_tuples.csv"))
  d[,c(tuple_fields,"reverse_status","forward_status","candidates_old2"):=NULL]
  prices <- as.data.table(read_dta("Data/deflator_long.dta",col_select=c("ind2","year","pj","ipj")))
  prices[, exposure_cic2:=as.integer(ind2)]
  prices <- prices[exposure_cic2 %in% bridge$exposure_cic2]
  stopifnot(all(prices[year==1998L,pj]==100), all(prices[year==1998L,ipj]==100),
            !anyDuplicated(prices,by=c("exposure_cic2","year")))
  prices <- prices[year %between% c(2002L,2009L),.(exposure_cic2,year,pj,ipj)]
  flow <- list(); annual_flow <- list()
  record <- function(label) {
    order_id <- length(flow)+1L
    flow[[order_id]] <<- d[,.(order_id,stage=label,rows=.N,firms=uniqueN(firm_id),
                               has_old=sum(!is.na(old2)),has_named=sum(!is.na(new2)))]
    annual_flow[[order_id]] <<- d[,.(order_id,stage=label,rows=.N,has_old=sum(!is.na(old2)),
                                     has_named=sum(!is.na(new2))),by=year]
  }
  record("Preferred final-GY manufacturing, 2002–2009")
  d <- d[province %in% provs]
  record("Valid mainland province")
  d <- d[is.finite(exports) & exports>=0]
  record("Observed nonnegative export value")
  minimal_old <- make_cells(d,"old2",bridge,prices)
  minimal_named <- make_cells(d,"new2",bridge,prices)
  message("Minimal-screen summary complete. Applying cited accounting and employment checks.")
  d[year==2004L & !is.finite(output),output:=sales-inv_start+inv_end]
  # Yu (2015) core field screen. Year-specific exceptions reflect complete gaps
  # in a raw field. Preserve the field availability decision independently of y.
  surveyed_net <- coverage[field=="net_fixed" & finite>0,year]
  d <- d[is.finite(assets) & is.finite(sales) & is.finite(output) &
         (!year %in% surveyed_net | is.finite(net_fixed))]
  record("Core financial variables available in surveyed years")
  d <- d[is.finite(employment) & employment>=8]
  record("At least eight employees")
  d <- d[(!is.finite(liquid_assets)|liquid_assets<=assets) &
         (!is.finite(fixed_assets)|fixed_assets<=assets) &
         (!is.finite(net_fixed)|net_fixed<=assets)]
  record("Observed liquid, fixed and net fixed assets within total assets")
  bad_month <- is.finite(d$established_month) & (d$established_month<1|d$established_month>12|
                d$established_month!=floor(d$established_month))
  bad_year <- is.finite(d$established_year) & (d$established_year<1000|d$established_year>d$year|
                d$established_year!=floor(d$established_year))
  d <- d[!(bad_month|bad_year)]
  record("Exclude invalid recorded establishment dates")
  main <- make_cells(d,"old2",bridge,prices)
  named <- make_cells(d,"new2",bridge,prices)
  stopifnot(uniqueN(main$province)==31L,uniqueN(named$province)==31L,setequal(main$year,2002:2009),
    setequal(named$year,2002:2009),sum(main$weight)<=sum(minimal_old$weight),
    sum(named$weight)<=sum(minimal_named$weight))
  overlap <- d[,.(primary_only=sum(!is.na(old2)&is.na(new2)),named_only=sum(is.na(old2)&!is.na(new2)),
    both=sum(!is.na(old2)&!is.na(new2)),neither=sum(is.na(old2)&is.na(new2))),by=year][order(year)]
  fwrite(overlap,file.path(work,"eligibility_overlap.csv"))
  summary <- rbind(summarize_cells(main,"GB94","cited screens"), summarize_cells(named,"named GB02","cited screens"),
    summarize_cells(minimal_old,"GB94","minimal"),summarize_cells(minimal_named,"named GB02","minimal"))
  fwrite(rbindlist(flow),file.path(work,"sample_flow.csv"))
  fwrite(rbindlist(annual_flow)[order(order_id,year)],file.path(work,"annual_flow.csv"))
  fwrite(summary,file.path(work,"summary.csv"))
  annual <- rbindlist(lapply(list(GB94=main,GB02=named),function(x) x[,.(firm_years=sum(weight),
    exporters=sum(exporters),participation_cells=.N,value_cells=sum(exporters>0)),by=year]),idcol="classification")
  fwrite(annual,file.path(work,"annual_cells.csv"))
  fwrite(main,file.path(work,"cells.csv"))
  fwrite(named,file.path(work,"named_cells.csv"))
  saveRDS(list(main=main,named=named,summary=summary),file.path(work,"aggregates.rds"))
  hashes <- c(ASIF=pin$outputs$ASIF_final$sha256,deflators=sha("Data/deflator_long.dta"),
    crosswalk=sha("Data/reference/industry_2002/validated/gb1994_to_2002_pairs.csv"),
    cells=sha(file.path(work,"cells.csv")),named_cells=sha(file.path(work,"named_cells.csv")),
    script=sha("scripts/R/shi_xu_2018_panel.R"))
  stopifnot(identical(stamp,file.info(input)[,c("size","mtime"),drop=FALSE]))
  write_json(list(sha256=as.list(hashes),net_fixed_surveyed_years=surveyed_net,
    weights="Number of eligible firms in the cell, both outcomes",
    export_value="log of arithmetic mean of positive real export delivery values (thousand 1998 yuan)",
    deflation="pj industry output index, 1998=100, matched on the equivalent published industry and year",
    cleaning="Yu 2015 cited criteria, available fields. 2004 output reconstructed as sales minus beginning inventory plus ending inventory where inputs exist. Establishment year/month validity conditional on observed field. Current/total fixed/net fixed accounting comparisons conditional on observed field.",
    historical_classification="GB94, 2002 raw and post-2002 reversed using official at-most-one eligible old division per source code. The published names supply the activity-based link to emissions, including a recycling-only old62 proxy. Old39 munitions has no separate exposure.",
    named_classification="GB02, 2003 onward native and 2002 unique validated forward conversion.",
    runtime=R.version.string),file.path(work,"receipt.json"),pretty=TRUE,auto_unbox=TRUE)
  stopifnot(!dir.exists(out),file.rename(work,out))
  print(rbindlist(flow))
  print(summary)
}
build()
