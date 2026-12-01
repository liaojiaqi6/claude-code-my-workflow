# Standalone report of raw ASIF aggregation and the two SO2-only Table 2 models.
if (.Platform$OS.type=="windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(htmltools)})
run <- "output/shi_xu_2018_raw_sample_20261130"
read <- function(path) fread(file.path(run,path),encoding="UTF-8")
outcomes <- c("exporter_share","ln_mean_exports")
names_y <- c("Share of firms exporting","Log mean real exports among exporters")
ord <- function(x) x[match(outcomes,outcome)]
e <- read("models/estimates.csv")
main <- ord(e[sample=="raw"])
alt <- ord(e[sample=="missing_as_zero"])
clean <- ord(fread("output/shi_xu_2018_own_sample_20261130/models/benchmark.csv"))
changed <- ord(read("models/sample_changes.csv"))
direct <- ord(read("reported_divisions/estimates.csv"))
unassigned_direct <- read("reported_divisions/unassigned.csv")
flow <- read("panel/flow.csv")
annual <- read("panel/years.csv")[order(year)]
cells <- read("panel/cells.csv")
native <- read("panel/raw_reported_cells.csv")
agg <- read("models/aggregate_sums.csv")[sample=="raw"]
allocation <- read("panel/industry_allocation.csv")[,.(records=sum(records)),by=reverse_status][order(-records)]
stopifnot(nrow(flow)==7L,nrow(annual)==8L,sum(cells$weight)==main$weight_total[1],nrow(cells)==main$n_cells[1],
  sum(native$records)==flow$records[3],abs(agg$real_export_total-sum(cells$real_export_total))<1e-7*agg$real_export_total,
  max(abs(changed$delta-main$estimate+clean$estimate))<1e-8)
fmt <- function(v,d=5) formatC(v,digits=d,format="f")
num <- function(v) formatC(v,format="f",digits=0,big.mark=",")
signv <- function(v,d=5) paste0(ifelse(v<0,"−","+"),fmt(abs(v),d))
pval <- function(v) ifelse(v<.001,"<0.001",fmt(v,3))
ci <- function(x,y) paste0("[",signv(x),", ",signv(y),"]")
bs <- function(b,s,d=5) paste0(signv(b,d)," (",fmt(s,d),")")
P <- tags$p
fold <- function(s,...) tags$details(tags$summary(s),...)
tab <- function(d) tags$div(class="scroll",tags$table(
   tags$thead(tags$tr(lapply(names(d),function(n)tags$th(scope="col",n)))),
   tags$tbody(lapply(seq_len(nrow(d)),function(i)tags$tr(lapply(d,function(v)tags$td(as.character(v[i]))))))))
coefs <- data.table(Outcome=names_y,`Published b (SE)`=bs(clean$published_b,clean$published_se,3),
   `Cleaned b (SE)`=bs(clean$estimate,clean$se),`Raw b (SE)`=bs(main$estimate,main$se),
   `Raw 95% CI`=ci(main$ci_low,main$ci_high),`Raw p`=pval(main$p))
sizes <- data.table(Outcome=names_y,`Published cells`=num(clean$published_n),`Cleaned cells`=num(clean$n_cells),
   `Raw cells`=num(main$n_cells),`Raw survey records in those cells`=num(main$weight_total),
   `Exporting records`=num(main$exporters),`Clusters`=num(main$n_clusters),`Raw R²`=fmt(main$r2,3))
stage_text <- c("Entire raw survey archive","Survey years 2002–2009","Manufacturing during the study years",
  "Province has an SO₂ target","Historical division has an SO₂ exposure",
  "Primary sample, observed nonnegative exports","Sensitivity, count missing exports as zero")
css <- "body{max-width:1060px;margin:auto;padding:30px 20px 55px;color:#263a43;font:16px/1.55 system-ui,sans-serif}h1,h2{color:#153f54;line-height:1.2}h1{font-size:2.1rem}h2{font-size:1.45rem;margin-top:2rem}p{max-width:945px}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:.91rem;font-variant-numeric:tabular-nums}th,td{text-align:right;padding:.45rem .5rem;border-bottom:1px solid #dbe4e8}th{background:#ecf2f4}td:first-child,th:first-child{text-align:left}a,summary{color:#175975}summary{cursor:pointer;font-weight:600}details{margin:1rem 0}footer{margin-top:1.7rem;border-top:1px solid #cedce3;padding-top:1rem;font-size:.9rem}code{overflow-wrap:anywhere}@media(max-width:600px){body{padding:14px 12px}h1{font-size:1.6rem}}"
doc <- tags$html(lang="en",tags$head(tags$meta(charset="utf-8"),tags$meta(name="viewport",content="width=device-width, initial-scale=1"),
     tags$title("Shi and Xu Table 2 using raw ASIF survey records"),tags$style(HTML(css))),tags$body(
  tags$h1("Shi and Xu Table 2 using raw ASIF survey records"),
  P(sprintf("We started with every manufacturing record in the original 2002–2009 ASIF survey. The SO₂ estimates are %s for the exporter share and %s for log average real exports among exporters. The two regressions use %s and %s province–industry–year cells, respectively.",signv(main$estimate[1]),signv(main$estimate[2]),num(main$n_cells[1]),num(main$n_cells[2]))),
  tags$h2("Table 2 · SO₂-only weighted OLS"),tab(coefs),tab(sizes),
  P(sprintf("Both 95%% intervals include zero. Removing the project’s firm screens therefore does not recover the paper’s negative Table 2 results. The raw exporter share is %s%%. In cells with exporters, average real exports per exporter have a weighted mean of %s thousand 1998 yuan. The weights are the counts of all eligible survey records in each cell.",fmt(100*main$mean_level[1],2),num(main$mean_level[2]))),
  tags$h2("From record totals to the two outcomes"),
  P("For each province, two-digit industry and year, we count the survey records, count those with positive export deliveries, and sum their export deliveries. Column 1 divides the exporter count by the record count. Column 2 divides the sum of real export deliveries by the exporter count and then takes its natural log. Zero-export cells enter participation only. We deflate deliveries with the industry-year output-price index (1998 = 100)."),
  P(sprintf("The initial aggregation by reported two-digit code accounts for all %s manufacturing survey records. The historical-classification regression uses %s records from %s original GY identifiers. Employment, entry date, assets, accounting checks, number of observed years, and whether a firm moved never enter eligibility. No matching, preferred-record selection or deduplication is applied.",num(sum(native$records)),num(main$weight_total[1]),num(flow$raw_firm_ids[6]))),
  fold("Record flow and industry coverage",
    tab(data.table(Stage=stage_text,Records=num(flow$records),`Original GY identifiers`=num(flow$raw_firm_ids),`Extra records on repeated GY/year`=num(flow$duplicate_id_year_rows))),
    P(sprintf("In the historical-industry specification %s manufacturing records lack a compatible division with published emissions. Of these, %s records have multiple possible historical divisions. Among records with an exposure, %s have missing export deliveries and %s have negative deliveries. The primary estimates use observed zeros and positive values.",num(flow$records[4]-flow$records[5]),num(allocation[reverse_status=="multiple_old_divisions",records]),num(sum(annual$missing_exports)),num(sum(annual$negative_exports))))),
  fold("Annual counts and sums",
    tab(merge(annual,cells[,.(real_exports=sum(real_export_total)),by=year],by="year")[,.(Year=year,`Manufacturing records`=num(manufacturing_records),
       `Eligible records`=num(primary_records),`Exporters`=num(exporter_records),Cells=num(primary_cells),
       `Cells with exports`=num(positive_export_cells),`Real export total (million 1998 yuan)`=num(real_exports/1000))])),
  tags$h2("Raw survey versus our cleaned sample"),
  P("The cleaned benchmark is the previously estimated final-GY production panel. In the raw archive, firms may be small, enter after 2004, move, or have short or interrupted histories. The two samples also use different source releases. The intervals below allow estimates from the overlapping province–industry clusters to be correlated."),
  tab(data.table(Outcome=names_y,`Raw minus cleaned SO₂ coefficient`=signv(changed$delta),`Paired SE`=fmt(changed$paired_se),
    `95% CI for difference`=ci(changed$ci_low,changed$ci_high),p=pval(changed$p))),
  tags$h2("Two checks on raw reporting"),
  P(sprintf("The main results use the paper’s stated historical industry classification. For the direct two-digit check we group on the industry code in the original reports, use historical division names to align 2002 with the published emissions categories, and use the reported modern divisions from 2003 onward. This approach includes %s records with usable exports. Only %s manufacturing reports have a division with no published emissions activity (munitions, historical code 39 in 2002). Other records with a valid two-digit activity can enter even when their four-digit code corresponds to multiple historical divisions. The sector boundaries are less comparable across the 2002–2003 change.",num(direct$weight_total[1]),num(sum(unassigned_direct$records)))),
  tab(data.table(Outcome=names_y,`Historical grouping b (SE)`=bs(main$estimate,main$se),`Direct two-digit b (SE)`=bs(direct$estimate,direct$se),
     `Direct two-digit cells`=num(direct$n_cells),`Direct two-digit record weight`=num(direct$weight_total))),
  fold("Count missing export reports as nonexporters",
     P("This sensitivity keeps historical industry assignments, adds reports with missing exports to the record count, and continues to omit negative reports. It leaves positive export totals intact. Cell weights can change in both regressions."),
     tab(data.table(Outcome=names_y,`SO₂ coefficient (SE)`=bs(alt$estimate,alt$se),p=pval(alt$p),Cells=num(alt$n_cells),`Record weight`=num(alt$weight_total)))),
  fold("Regression specification and reproducibility",
    P("The regressor is the provincial SO₂ reduction target (natural log of positive percentage points and zero for a zero target) × the 2006–2009 indicator × log national average industry SO₂ emissions over 2003–2005. Recycling uses its only available baseline observation. Each regression includes province × year, industry × year and province × industry fixed effects, uses firm-count analytical weights and clusters standard errors by province × industry. This keeps the original project reconstruction’s conventions throughout."),
    P("The source is ASIF9809_raw.dta. The reported-code extract contains group totals before industry harmonization or export-outcome exclusions. The regression-cell extract includes eligible record counts, exporter counts, shares, total nominal deliveries (thousand current yuan), total real deliveries and mean real exports among exporters (thousand 1998 yuan).")),
  tags$footer(tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=7","Shi and Xu (2018), equation (1)")," · ",
              tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=8","Published Table 2"))))
writeLines(enc2utf8(c("<!doctype html>",as.character(doRenderTags(doc)))),file.path(run,"report.html"),useBytes=TRUE)
