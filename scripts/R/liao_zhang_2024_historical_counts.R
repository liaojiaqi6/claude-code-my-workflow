# Historical ASIF counts for the Liao and Zhang employment reconstruction
# Run from the project root. Inputs are read-only. Outputs are aggregate counts.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
library(data.table)
library(haven)

setDTthreads(4L)
out <- "output/liao_zhang_2024_employment_run/historical"
dir.create(out, recursive = TRUE, showWarnings = FALSE)
policy <- fread("output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv")
divisions <- c(13:37, 39:43)
years <- 2001:2009

# Rows and distinct firm-years are reported separately before any duplicate decision.
counts <- function(x, source, stage) {
  by_year <- x[, .(source_rows = .N, firms = uniqueN(firm_id)), by = year][order(year)]
  by_year[, firm_years := firms]
  all_years <- data.table(year = NA_integer_, source_rows = nrow(x),
                          firms = uniqueN(x$firm_id), firm_years = sum(by_year$firm_years))
  rbind(by_year, all_years)[, `:=`(input = source, stage = stage)][]
}

raw_fields <- c(firm_id = "工业企业标识码", year = "统计时间", region = "省地县码",
                sector = "行业门类代码", avg = "全部从业人员年平均人数人",
                end = "年末从业人员合计人", other = "从业人数合计")
raw_path <- "Data/ASIFtfp9809_raw.dta"
x <- as.data.table(read_dta(raw_path, col_select = all_of(unname(raw_fields))))
setnames(x, unname(raw_fields), names(raw_fields))
x[, year := as.integer(year)]
x <- x[year %in% years]
stopifnot(!anyNA(x$firm_id), all(nzchar(x$firm_id)))
audits <- list(counts(x, "Historical raw", "2001–2009, all sectors"))
x <- x[sector == "C" & as.integer(substr(region, 1, 2)) %in% policy$province_code]
audits[[2L]] <- counts(x, "Historical raw", "Reported manufacturing sector, 29 provinces")
x[, emp := fcoalesce(as.numeric(avg), as.numeric(end), as.numeric(other))]
x <- x[is.finite(emp) & emp >= 0]
audits[[3L]] <- counts(x, "Historical raw", "Nonmissing nonnegative employment")
span <- x[, .(first = min(year), last = max(year), years_present = uniqueN(year)), by = firm_id]
span <- span[first <= 2004L & last >= 2007L & years_present >= 4L &
               years_present == last - first + 1L]
x <- x[span, on = "firm_id", nomatch = 0L]
audits[[4L]] <- counts(x, "Historical raw", "Contiguous employment records spanning 2004–2007")
rm(x, span)
invisible(gc())

clean_path <- "Data/ASIF0109.dta"
clean_fields <- c("firm_id", "year", "prov", "ind_code", "ind2")
clean <- as.data.table(read_dta(clean_path, col_select = all_of(clean_fields)))
clean <- clean[year %in% years]
audits[[5L]] <- counts(clean, "Historical cleaned", "All project-cleaned rows")
clean <- clean[ind_code == "C" & as.integer(ind2) %in% divisions &
                 as.integer(prov) %in% policy$province_code]
audits[[6L]] <- counts(clean, "Historical cleaned", "Published provinces and divisions")
stopifnot(nrow(clean) == 1050569L, uniqueN(clean$firm_id) == 148315L,
          nrow(clean[year == 2008L]) == 118673L)
results <- rbindlist(audits)
setcolorder(results, c("input", "stage", "year", "source_rows", "firm_years", "firms"))
fwrite(results, file.path(out, "historical_counts.csv"))
saveRDS(results, file.path(out, "historical_counts.rds"))
print(results[is.na(year)])
