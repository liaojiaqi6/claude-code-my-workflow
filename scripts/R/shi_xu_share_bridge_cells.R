# Reconstruct the exporter-share cells at each sample screen and under both
# industry assignments. All outputs use exposure_cic2, including historical
# cells, so a mere change in a division's numerical code is not a sector switch.
# Run from the project root after the Shi and Xu Table 2 reconstruction.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({ library(data.table); library(haven); library(jsonlite) })
source("scripts/R/i1_latest_helpers.R", encoding = "UTF-8")
source("scripts/R/industry_2002_harmonize.R", encoding = "UTF-8")
setDTthreads(4L)
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
audit <- if (length(args)) args[1L] else "output/shi_xu_2018_share_audit_20261129"
base <- "output/shi_xu_2018_table2_20261129"
out <- file.path(audit, "panel")
stopifnot(!file.exists(out))
pin <- read_json(file.path(base, "panel/receipt.json"), simplifyVector = TRUE)
previous_log_audit <- read_json(file.path(base, "export_log_order/receipt.json"), simplifyVector = TRUE)
release <- read_json("output/asif_card_gy_final_20261118/published.json", simplifyVector = TRUE)
asif <- "Data/ASIF_final.dta"
tuples_file <- file.path(base, "panel/mapping_tuples.csv")
exposure_file <- file.path(base, "exposure/industry.csv")
old_file <- file.path(base, "panel/cells.csv")
named_file <- file.path(base, "panel/named_cells.csv")
source_files <- c(raw = asif, lookup = tuples_file, sectors = exposure_file,
                  old_cells = old_file, named_cells = named_file)
source_sha <- c(pin$sha256$ASIF, previous_log_audit$sha256$mapping,
                previous_log_audit$sha256$industry, pin$sha256$cells, pin$sha256$named_cells)
hash <- function(path) {
  con <- file(path, "rb")
  on.exit(close(con))
  as.character(openssl::sha256(con))[[1L]]
}
stamp <- file.info(asif)[, c("size","mtime"), drop=FALSE]
stopifnot(release$passed, pin$sha256$ASIF == release$outputs$ASIF_final$sha256,
          stamp$size == release$outputs$ASIF_final$bytes,
          all(vapply(source_files, hash, "") == source_sha))
fields <- c(firm_id="firm_id_final", preferred="analysis_preferred", year="year", sector="行业门类代码",
    reg6="省地县码", reg12="行政区划代码", raw2="行业大类代码", raw3="行业中类代码", raw4="行业小类代码",
    exports="其中出口交货值千元", avg="全部从业人员年平均人数人", end="年末从业人员合计人",
    other_emp="从业人数合计", opened_y="开业成立时间年", opened_m="开业成立时间月",
    assets="资产总计千元", liquid="流动资产合计千元", fixed="固定资产合计千元",
    net="固定资产净值年平均余额千元", output="工业总产值_当年价格千元", sales="主营业务产品销售收入千元",
    inv_start="年初存货千元", inv_end="存货千元")
message("Reading the final-GY manufacturing records")
d <- as.data.table(read_dta(asif, col_select = tidyselect::all_of(unname(fields))))
setnames(d, unname(fields), names(fields))
d <- d[preferred == 1 & sector == "C" & year %between% c(2002L, 2009L)]
stopifnot(nrow(d) == 2176480L, uniqueN(d$firm_id) == 621457L,
          !anyNA(d$firm_id), !anyDuplicated(d, by = c("firm_id","year")))
measures <- names(fields)[match("exports", names(fields)):length(fields)]
for (f in measures) if (!is.numeric(d[[f]])) set(d, j = f, value = parse_numeric_text(d[[f]]))
r6 <- normalize_region_code(d$reg6)
r6[!grepl("^[0-9]{6}$", r6)] <- NA_character_
r12 <- trimws(as.character(d$reg12))
r12[!grepl("^[0-9]{6}([0-9]{6})?$", r12)] <- NA_character_
d[, province := as.integer(substr(fcoalesce(r12, r6), 1L, 2L))]
d[, emp := fcoalesce(as.numeric(avg), as.numeric(end), as.numeric(other_emp))]
d[year == 2004L & !is.finite(output), output := sales - inv_start + inv_end]
provs <- c(11:15, 21:23, 31:37, 41:46, 50:54, 61:65)
stopifnot(all(d$province %in% provs),sum(!is.finite(d$exports)) == 2425L,
          sum(d$exports < 0, na.rm=TRUE) == 2L)

# Each row carries the highest screen passed, skipping none of its predecessors.
stage_names <- c("observed_exports", "financials", "employment", "accounts", "dates")
d[, valid_export := is.finite(exports) & exports >= 0]
d[, financials := is.finite(assets) & is.finite(sales) & is.finite(output) &
     (!year %in% pin$net_fixed_surveyed_years | is.finite(net))]
d[, employment := is.finite(emp) & emp >= 8]
d[, accounts := (!is.finite(liquid) | liquid <= assets) & (!is.finite(fixed) | fixed <= assets) &
     (!is.finite(net) | net <= assets)]
d[, dates := (!is.finite(opened_m) | (opened_m %between% c(1,12) & opened_m == floor(opened_m))) &
     (!is.finite(opened_y) | (opened_y >= 1000 & opened_y <= year & opened_y == floor(opened_y)))]
d[, stage_rank := fcase(!valid_export, 0L, !financials, 1L, !employment, 2L,
                        !accounts, 3L, !dates, 4L, default = 5L)]
d[, other_screens := financials & employment & accounts & dates]
for (f in c("raw2","raw3","raw4")) set(d, j=f, value=normalize_industry_code(d[[f]]))
d <- d[, .(province, year, firm_id, raw2, raw3, raw4, old_vintage=year==2002L,
           exports, stage_rank, other_screens)]
tuple_keys <- c("raw2","raw3","raw4","old_vintage")
lookup <- fread(tuples_file)
stopifnot(!anyDuplicated(lookup, by=tuple_keys))
lookup[, verified := TRUE]
d <- merge(d, lookup, by=tuple_keys, all.x=TRUE, sort=FALSE)
stopifnot(nrow(d)==2176480L, all(d$verified))
exposure <- fread(exposure_file, select = c("industry","exposure_cic2"))
stopifnot(!anyDuplicated(exposure$industry), !anyDuplicated(exposure$exposure_cic2))
d[, historical := exposure$exposure_cic2[match(old2,exposure$industry)]]
setnames(d,"new2","named")
stopifnot(identical(is.na(d$historical), is.na(d$old2)))
invalid <- d[stage_rank == 0L, .(all_rows=.N, pass_remaining=sum(other_screens),
                          remaining_historical=sum(other_screens & !is.na(historical)),
                          remaining_named=sum(other_screens & !is.na(named))),
             by=.(year, export_record=ifelse(is.finite(exports),"negative","missing"))]
d <- d[stage_rank > 0L, .(firm_id, province, year, historical, named,
                          exporter=exports > 0, stage_rank, reverse_status, forward_status)]
source_flow <- fread(file.path(base, "panel/sample_flow.csv"))[order_id>=3L]
stopifnot(nrow(source_flow)==length(stage_names))
as_cells <- function(data, scheme, label) {
  assigned <- data[!is.na(get(scheme))]
  out <- assigned[, .(weight=.N, exporters=sum(exporter)), by=.(province,industry=get(scheme),year)]
  out[, `:=`(stage=label, industry_scheme=scheme, exporter_share=exporters/weight)]
  setcolorder(out, c("stage","industry_scheme","province","industry","year","weight","exporters","exporter_share"))
  stopifnot(sum(out$weight)==nrow(assigned), sum(out$exporters)==sum(assigned$exporter))
  out
}
blocks <- list()
for (k in seq_along(stage_names)) {
  this <- d[stage_rank>=k]
  prev <- source_flow[k]
  stopifnot(nrow(this)==prev$rows, sum(!is.na(this$historical))==prev$has_old,
            sum(!is.na(this$named))==prev$has_named, uniqueN(this$firm_id)==prev$firms)
  for (scheme in c("historical","named")) {
    blocks[[paste(stage_names[k], scheme)]] <- as_cells(this, scheme, stage_names[k])
  }
}
full <- d[stage_rank==length(stage_names)]
common <- full[!is.na(historical) & !is.na(named)]
setorder(common, firm_id, year)
common_firm_year_hash <- digest::digest(as.data.frame(common[, .(firm_id,year)]), algo="sha256")
for (scheme in c("historical","named")) blocks[[paste("common",scheme)]] <- as_cells(common, scheme, "common")
cells <- rbindlist(blocks)
setorder(cells,stage,industry_scheme,province,industry,year)
stopifnot(!anyDuplicated(cells,by=c("stage","industry_scheme","province","industry","year")),
          uniqueN(cells$industry_scheme)==2L, uniqueN(cells$stage)==6L)
for (scheme in c("historical","named")) {
  old <- fread(if (scheme=="historical") old_file else named_file,
               select=c("province","industry","year","weight","exporters","exporter_share"))
  if (scheme=="historical") old[, industry:=exposure$exposure_cic2[match(industry, exposure$industry)]]
  cmp <- merge(cells[stage=="dates" & industry_scheme==scheme], old,
               by=c("province","industry","year"),all=TRUE,suffixes=c("","_prev"))
  stopifnot(nrow(cmp)==nrow(old), !anyNA(cmp), all(cmp$weight==cmp$weight_prev),
            all(cmp$exporters==cmp$exporters_prev), max(abs(cmp$exporter_share-cmp$exporter_share_prev))<1e-12)
}
flow <- cells[, .(firm_years=sum(weight), exporters=sum(exporters), cells=.N,
                  positive_cells=sum(exporters>0), provinces=uniqueN(province), industries=uniqueN(industry)),
              by=.(stage,industry_scheme)]
flow[, screen_order:=match(stage,c(stage_names,"common"))]
setorder(flow, screen_order, industry_scheme)
overlap <- full[, .(historical_only=sum(!is.na(historical)&is.na(named)),
                    named_only=sum(is.na(historical)&!is.na(named)),
                    common=sum(!is.na(historical)&!is.na(named)), neither=sum(is.na(historical)&is.na(named))),
                by=year][order(year)]
previous_overlap <- fread(file.path(base,"panel/eligibility_overlap.csv"))
stopifnot(identical(overlap$historical_only, previous_overlap$primary_only),
          identical(overlap$named_only, previous_overlap$named_only),
          identical(overlap$common, previous_overlap$both),
          identical(overlap$neither, previous_overlap$neither))
ledger <- full[, .(firm_years=.N, exporters=sum(exporter)), by=.(year,historical,named)]
setorder(ledger,year,historical,named)
drift <- common[, .(firm_years=.N, exporters=sum(exporter)), by=.(historical,named)]
setorder(drift,-firm_years,historical,named)
coverage <- full[, .(firm_years=.N, exporters=sum(exporter)), by=.(year,reverse_status,forward_status)]
setorder(coverage,year,reverse_status,forward_status)
stopifnot(sum(drift$firm_years)==nrow(common), sum(drift$exporters)==sum(common$exporter),
          identical(stamp,file.info(asif)[,c("size","mtime"), drop=FALSE]),
          all(vapply(source_files[-1L],hash,"")==source_sha[-1L]))
dir.create(audit,recursive=TRUE,showWarnings=FALSE)
work <- tempfile(".share-cells-",audit)
stopifnot(dir.create(work))
fwrite(cells,file.path(work,"cells.csv"))
fwrite(flow,file.path(work,"sample_flow.csv"))
fwrite(ledger,file.path(work,"division_assignments_by_year.csv"))
fwrite(drift,file.path(work,"common_assignment_flows.csv"))
fwrite(coverage,file.path(work,"classification_status_by_year.csv"))
fwrite(overlap,file.path(work,"eligibility_by_year.csv"))
fwrite(invalid,file.path(work,"invalid_export_rows.csv"))
write_json(list(common_firm_year_sha256=common_firm_year_hash,
  common_firm_years=nrow(common), common_firms=uniqueN(common$firm_id), common_exporters=sum(common$exporter),
  reassigned=sum(common$historical!=common$named), reassigned_exporters=sum(common$exporter & common$historical!=common$named),
  stages=c(stage_names,"common"), industry_key="Appendix exposure_cic2 in both historical and named classifications",
  invalid_exports="Exclude all missing and negative export records in every stage. Recorded zeros contribute to firm counts.",
  cells_sha256=hash(file.path(work,"cells.csv")), script_sha256=hash("scripts/R/shi_xu_share_bridge_cells.R"),
  input_sha256=as.list(setNames(source_sha,names(source_files)))),file.path(work,"receipt.json"),
  pretty=TRUE,auto_unbox=TRUE)
stopifnot(!file.exists(out),file.rename(work,out))
print(flow)
