# Shi and Xu (2018), Table 2, exporter participation under two employment cutoffs.
# Run from the project root after the cell build and model fit.
if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(htmltools)})
run <- "output/shi_xu_2018_emp30_20261130"
read <- function(name) fread(file.path(run,name),encoding="UTF-8")
e <- read("models/estimates.csv")[order(threshold)]
change <- read("models/change.csv")
panel <- read("panel/summary.csv")[order(threshold)]
paper <- fread("output/shi_xu_2018_table2_20261129/models/benchmark.csv")[outcome=="exporter_share"]
stopifnot(identical(as.integer(e$threshold),c(8L,30L)),
          all(e$firm_years==panel$firm_years),all(e$exporters==panel$exporters),
          all(e$n_cells==panel$n_cells), abs(e[1,estimate]-paper$estimate)<1e-10,
          abs(change$change-diff(e$estimate))<1e-10)
count <- function(x) formatC(as.integer(x),format="d",big.mark=",")
number <- function(x,d=5) formatC(x,format="f",digits=d)
signed <- function(x,d=5) paste0(ifelse(x<0,"−","+"),number(abs(x),d))
interval <- function(lo,hi) paste0("[",signed(lo),", ",signed(hi),"]")
p_string <- function(x) ifelse(x<.001,"<0.001",number(x,3))
table_html <- function(d) {
  rows <- lapply(seq_len(nrow(d)),function(i)tags$tr(lapply(d,function(v)tags$td(as.character(v[i])))))
  tags$div(class="scroll",tags$table(tags$thead(tags$tr(lapply(names(d),function(x)tags$th(scope="col",x)))),tags$tbody(rows)))
}
eligible <- e[1,firm_years]-e[2,firm_years]
removed_export <- e[1,exporters]-e[2,exporters]
css <- "body{max-width:980px;margin:auto;padding:28px 20px 50px;color:#253842;font:16px/1.55 system-ui,sans-serif}h1,h2{color:#163d50;line-height:1.2}h1{font-size:2rem}h2{font-size:1.4rem;margin-top:1.8rem}table{border-collapse:collapse;width:100%;font-size:.93rem;font-variant-numeric:tabular-nums}th,td{text-align:right;padding:.5rem;border-bottom:1px solid #d9e4e8}th{background:#eef3f5}td:first-child,th:first-child{text-align:left}.scroll{overflow-x:auto}a{color:#165471}p{max-width:900px}@media(max-width:600px){body{padding:12px}h1{font-size:1.55rem}}"
doc <- tags$html(lang="en",tags$head(tags$meta(charset="utf-8"),
  tags$meta(name="viewport",content="width=device-width, initial-scale=1"),
  tags$title("Exporter participation with a 30-employee minimum"),tags$style(HTML(css))),
  tags$body(tags$h1("Exporter participation with a 30-employee minimum"),
  tags$p(sprintf("Shi and Xu (2018) report an SO₂ coefficient of −0.004 (SE 0.001) for exporter share. In the final-GY ASIF reconstruction, increasing the minimum from eight to 30 employees changes the estimate from %s to %s. The change is %s (95%% interval %s, p = %s). The higher cutoff brings the cell count closer to the published figure while leaving the SO₂ slope positive and close to zero.",signed(e[1,estimate],7),signed(e[2,estimate],7),signed(change$change,8),interval(change$ci_low,change$ci_high),p_string(change$p))),
  tags$h2("SO₂-only weighted OLS"),
  table_html(e[,.(`Employees in the firm-year`=paste("At least",threshold),`SO₂ coefficient`=signed(estimate,7),`Clustered SE`=number(se,7),`95% CI`=interval(ci_low,ci_high),p=p_string(p),`R²`=number(r2,4),Clusters=count(n_clusters))]),
  tags$h2("Who enters the regression"),
  table_html(data.table(Sample=c("Shi and Xu","At least 8","At least 30"),
    `Firm-years`=count(c(2109196,e$firm_years)),`Distinct firms`=c("—",count(panel$firms)),
    `Exporter firm-years`=c("—",count(e$exporters)),`Province–industry–year cells`=count(c(paper$published_n,e$n_cells)),
    `Mean share`=c("0.263",number(e$mean_share,4)),`SD of cell share`=c("0.186",number(e$sd_share,4)))),
  tags$p(sprintf("The higher cutoff excludes %s firm-years with employment of at least eight and below 30 (%s%% of the baseline). Of those, %s exported (%s%%). Among retained firm-years, %s%% exported. The loss of %s province–industry–year cells reflects cells with no firms remaining at the higher threshold.",count(eligible),number(100*eligible/e[1,firm_years],2),count(removed_export),number(100*removed_export/eligible,2),number(100*e[2,mean_share],2),count(e[1,n_cells]-e[2,n_cells]))),
  tags$h2("How the comparison is constructed"),
  tags$p("Eligibility is assessed separately in each survey year from 2002 to 2009. A firm qualifies in a year with exactly 30 employees. We use annual-average employment where available, then year-end employment, then reported total employment. For each cutoff, we divide positive exporters by all eligible firms in each province–industry–year cell and weight the regression by that cell’s eligible firm count."),
  tags$p("Both regressions use the historical manufacturing-industry assignment, the same financial and opening-date checks and the same SO₂ interaction. This multiplies the transformed provincial reduction target by the post-2005 indicator and log average national industry SO₂ emissions in 2003–2005. Positive percentage-point targets enter in logs and a zero target receives zero on the transformed scale. Fixed effects are province × year, industry × year and province × industry. Standard errors cluster by province × industry. The interval for the difference accounts for the overlapping samples by aligning the two regressions’ cluster contributions."),
  tags$p("The 30-employee minimum is a sensitivity check. The authors cite earlier data-cleaning procedures and do not specify this cutoff for Table 2. They report the participation regression on 7,137 cells."),
  tags$p(tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=8","Shi and Xu (2018), Table 2"))))
writeLines(enc2utf8(c("<!doctype html>",as.character(doRenderTags(doc)))),file.path(run,"report.html"),useBytes=TRUE)
