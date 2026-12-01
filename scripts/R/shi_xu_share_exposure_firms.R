# Count distinct final-GY firms as well as firm-years in the literal-join audit.
# Replay the verified selection in a temporary directory on the project volume
# and retain only the aggregate counts in the result release.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table); library(jsonlite)})
run <- "output/shi_xu_2018_share_audit_20261129"
previous <- "output/shi_xu_2018_table2_20261129"
out <- file.path(run,"exposure_join/distinct_firms.csv")
builder <- "scripts/R/shi_xu_share_bridge_cells.R"
pin <- read_json(file.path(run,"panel/receipt.json"),simplifyVector=TRUE)
stopifnot(!file.exists(out),unname(tools::sha256sum(builder)) == pin$script_sha256)
expected <- fread(file.path(run,"exposure_join/counts.csv"))
compare <- fread(file.path(run,"exposure_join/division_comparison.csv"))
targets <- fread(file.path(previous,"exposure/provinces.csv"))
write_firm_counts <- function() {
  replay <- tempfile(".share-firm-counts-",tmpdir=run)
  stopifnot(dir.create(replay))
  on.exit({
    own <- normalizePath(replay,winslash="/",mustWork=TRUE)
    stopifnot(dirname(own)==normalizePath(run,winslash="/",mustWork=TRUE),
              startsWith(basename(own),".share-firm-counts-"))
    unlink(own,recursive=TRUE)
  })
  # The cell builder accepts its output directory as its sole argument. Giving
  # its own evaluation environment that argument keeps the published files sealed.
  selection <- new.env(parent=globalenv())
  selection$commandArgs <- function(trailingOnly=FALSE) {
    if (trailingOnly) replay else base::commandArgs(FALSE)
  }
  sys.source(builder,envir=selection)
  stopifnot(unname(tools::sha256sum(file.path(replay,"panel/cells.csv"))) == pin$cells_sha256)
  firms <- selection$full[!is.na(historical),.(firm_id,year,province,activity_code=historical,exporter)]
  firms <- merge(firms,compare[,.(activity_code,activity_emissions,literal_emissions)],
                 by="activity_code",all.x=TRUE)
  firms <- merge(firms,targets[,.(province,so2_target)],by="province",all.x=TRUE)
  stopifnot(!anyNA(firms[,.(firm_id,activity_emissions,so2_target,exporter)]),
            !anyDuplicated(firms, by=c("firm_id","year")))
  firms[, common := is.finite(literal_emissions)]
  firms[, different := common & activity_emissions!=literal_emissions]
  firms[, changed_x := different & year>=2006L & so2_target>0 & so2_target!=1]
  count <- function(z,label) data.table(sample=label,distinct_firms=uniqueN(z$firm_id),
                                        firm_years=nrow(z),exporter_years=sum(z$exporter))
  counts <- rbind(count(firms,"all historical"),count(firms[common==FALSE],"lost from numerical support"),
                  count(firms[common==TRUE],"common numerical support"),
                  count(firms[different==TRUE],"different industry exposure"),
                  count(firms[changed_x==TRUE],"different treatment regressor"))
  check <- merge(expected,counts,by="sample",all=TRUE,suffixes=c("_cell","_firm"))
  stopifnot(nrow(check)==nrow(expected),!anyNA(check),all(check$firm_years_cell==check$firm_years_firm),
            all(check$exporter_years_cell==check$exporter_years_firm))
  temporary <- tempfile(".distinct-firms-",tmpdir=dirname(out))
  fwrite(counts,temporary)
  stopifnot(!file.exists(out),file.rename(temporary,out))
}
write_firm_counts()
