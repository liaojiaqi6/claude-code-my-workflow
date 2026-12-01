# Shi and Xu (2018) Table 2 on the project's cleaned production panel.
# Render after shi_xu_own_sample_panel.R and shi_xu_own_sample_fits.R from the repository root.
if (.Platform$OS.type=="windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(htmltools)})
run <- "output/shi_xu_2018_own_sample_20261130"
read <- function(name) fread(file.path(run,name),encoding="UTF-8")
e <- read("models/estimates.csv")
delta <- read("models/changes.csv")
sample_changes <- read("models/sample_changes.csv")
ids <- read("models/sample_identity.csv")
stats <- read("panel/summary.csv")
flow <- read("panel/flow.csv")
years <- read("panel/years.csv")
prior <- fread("output/shi_xu_2018_table2_20261129/models/benchmark.csv")
ref30 <- fread("output/shi_xu_2018_emp30_20261130/models/estimates.csv")[threshold==30]
responses <- c("exporter_share","ln_mean_exports")
labels <- c(exporter_share="Share of firms exporting",ln_mean_exports="Log mean real exports among exporters")
ordered <- function(d) d[match(responses,outcome)]
baseline <- ordered(e[model=="so2_only"])
prior <- ordered(prior)
ids <- ordered(ids)
stats <- ordered(stats)
delta <- ordered(delta)
sample_changes <- ordered(sample_changes)
stopifnot(identical(baseline$outcome, responses),all(ids$single_joint_identical),
    all(stats$cells==ids$n_cells),all(stats$firm_years==ids$weight_total),
    tail(flow$firm_years,1L)==ids$weight_total[1],
    max(abs(sample_changes$delta-(baseline$estimate-prior$estimate)))<1e-10)
number <- function(x,k=4) formatC(x,digits=k,format="f")
count <- function(x) formatC(as.integer(x),format="d",big.mark=",")
signed <- function(x,k=5) paste0(ifelse(x<0,"−","+"),number(abs(x),k))
pval <- function(x) ifelse(x<.001,"<0.001",number(x,3))
ci <- function(lo,hi) paste0("[",signed(lo),", ",signed(hi),"]")
bs <- function(b,se,k=5) paste0(signed(b,k)," (",number(se,k),")")
lnames <- function(x) unname(labels[x])
tab <- function(d) {
  rows <- lapply(seq_len(nrow(d)),function(i)tags$tr(lapply(d,function(v)tags$td(as.character(v[i])))))
  tags$div(class="scroll",tags$table(tags$thead(tags$tr(lapply(names(d),function(x)tags$th(scope="col",x)))),tags$tbody(rows)))
}
fold <- function(title,...) tags$details(tags$summary(title),...)
P <- tags$p
t2 <- data.table(Outcome=lnames(responses),`Published b (SE)`=bs(prior$published_b,prior$published_se,3),
  `Broader ASIF b (SE)`=bs(prior$estimate,prior$se),
  `Cleaned ASIF b (SE)`=bs(baseline$estimate,baseline$se),
  `Cleaned 95% CI`=ci(baseline$ci_low,baseline$ci_high),`Cleaned p`=pval(baseline$p))
effect <- baseline$estimate*log(2)^2
samp <- data.table(Outcome=lnames(responses),`Paper cells`=count(prior$published_n),`Broader ASIF cells`=count(prior$n_cells),
  `Cleaned cells`=count(ids$n_cells),`Cleaned firm-year weight`=count(ids$weight_total),
  `Exporter firm-years`=count(ids$exporters),`Province–industry clusters`=count(ids$n_clusters),
  `Cleaned R²`=number(baseline$r2,4))
joint <- ordered(e[model=="joint" & term=="so2"])
cod <- ordered(e[model=="joint" & term=="cod"])
headings <- c("Frozen final-GY production panel, all three sectors and 2001–2009",
 "Manufacturing in the frozen panel, 2001–2009","Manufacturing during 2002–2009",
 "Recorded, nonnegative export deliveries","Province with a published target",
 "Historical industry can be matched to its published emissions")
stopifnot(nrow(flow)==length(headings))
css <- "body{max-width:1070px;margin:auto;padding:32px 22px 60px;color:#243945;background:white;font:16px/1.55 system-ui,sans-serif}h1,h2{color:#173e54;line-height:1.18}h1{font-size:2.15rem}h2{font-size:1.45rem;margin-top:1.85rem}p{max-width:945px}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:.91rem;font-variant-numeric:tabular-nums}th,td{border-bottom:1px solid #d9e3e9;text-align:right;padding:.5rem .55rem}th{background:#edf3f5}th:first-child,td:first-child{text-align:left}summary,a{color:#135875}summary{cursor:pointer;font-weight:600}details{margin:1rem 0}footer{margin-top:2.2rem;border-top:1px solid #d8e1e5;padding-top:1rem;font-size:.92rem}@media(max-width:620px){body{padding:14px 12px}h1{font-size:1.65rem}}"
doc <- tags$html(lang="en", tags$head(tags$meta(charset="utf-8"),
  tags$meta(name="viewport",content="width=device-width, initial-scale=1"),
  tags$title("Shi and Xu’s Table 2 on the cleaned ASIF production sample"),tags$style(HTML(css))),
  tags$body(tags$h1("Shi and Xu’s Table 2 on the cleaned ASIF production sample"),
  P(sprintf("In our final-GY manufacturing sample the SO₂ slope for exporter participation is close to zero (%s, p = %s). The estimated slope for log mean exports among exporters is positive (%s, p = %s), with its 95%% interval spanning zero. These weighted OLS results do not reproduce the declines reported in either column of the paper.",signed(baseline$estimate[1]),pval(baseline$p[1]),signed(baseline$estimate[2]),pval(baseline$p[2]))),
  tags$h2("Table 2 · SO₂ only"),tab(t2),
  P(sprintf("Consider two provinces with reduction targets of 10%% and 5%%. Compare the difference in their post-2005 export changes across two industries whose baseline SO₂ emissions differ by a factor of two. On the cleaned sample this contrast corresponds to %s percentage points in exporter share and %s%% in mean real exports among exporters. Each contrast uses the estimated slope times (ln 2)². The export-value percentage uses the exponential transformation.",signed(100*effect[1],3),signed(100*expm1(effect[2]),2))),
  tags$h2("How the sample changes the estimates"),tab(samp),
  P("The broader ASIF estimates reproduce our November 29 reconstruction, with a minimum of eight employees. The cleaned ASIF estimates start from the production panel. Both use the same provincial targets, baseline industry emissions, export definitions, fixed effects and clustering. The differences below compare two estimates we computed. Confidence intervals account for shared province–industry clusters."),
  tab(sample_changes[,.(Outcome=lnames(outcome),`Cleaned minus broader SO₂ slope`=signed(delta),
     `Paired SE`=number(paired_se,5),`95% CI`=ci(ci_low,ci_high),p=pval(p))]),
  P("Both paired intervals span zero. Every retained province–industry–year cell also appears in the broader sample. The production restrictions change the contributing firms and weights within cells as well as the number of cells."),
  P(sprintf("Our earlier exercise applying only the 30-employee minimum to the broader panel gave %s for participation on %s cells. The cleaned production panel adds early entry, geographic and industry stability, accounting, and continuous observation requirements. Some eligibility decisions depend on post-2005 observations, so these estimates describe a selected group of manufacturers.",signed(ref30$estimate),count(ref30$n_cells))),
  tags$h2("Which firms and export records enter"),
  P(sprintf("We used the November 23 production panel underlying the November 26 analysis. After choosing manufacturing and 2002–2009, it contains 849,959 firm-years from 135,192 firms. Five have missing exports and one reports a negative value. Another 7,799 lack a unique, eligible historical industry assignment. The result is %s firm-years from %s firms in 30 provinces and 30 manufacturing divisions. In this sample %s%% of firm-years report positive deliveries.",count(flow$firm_years[nrow(flow)]),count(flow$firms[nrow(flow)]),number(100*stats$weighted_mean[1],2))),
  fold("Selection from the frozen production panel",
    tab(data.table(Stage=headings,`Firm-years`=count(flow$firm_years),Firms=count(flow$firms))),
    P("Production membership was determined using all years from 2001 through 2009. We then limited the export regressions to 2002–2009. Production eligibility requires a first assigned year by 2004, at least 30 employees, valid financial records and accounting identities, at least four observations and a continuous assigned span. The construction permits an early last year and screens for city or industry switches across the three supported sectors. Original city target and price availability also enter selection. Export values were recovered on the exact original source rows, with the final firm ID, year and preferred-record flag checked. Every export-eligible record’s source province agreed with its production city’s province. Tibet has no final cells."),
    tab(years[,.(Year=year,`Eligible firm-years`=count(firm_years),`Exporter firm-years`=count(exporter_firm_years),
                 `Participation cells`=count(cells),`Value cells`=count(positive_cells))])),
  fold("Outcome definitions, weights and treatment",
    P("Column 1 divides positive exporters by the eligible firm count in each province × historical two-digit industry × year. A recorded zero remains in this denominator. Column 2 keeps cells with a positive exporter. It takes the arithmetic mean of real export deliveries across exporters in the cell and then its natural log. Both regressions use the full eligible firm count in each cell as their analytical weight. Column 2 reflects both the export values and the composition of firms exporting that year."),
    P(sprintf("Real deliveries are in thousands of 1998 yuan. The weighted mean of the cell averages among positive exporters is %s thousand yuan before logging.",formatC(stats$weighted_mean[2],format="f",digits=1,big.mark=","))),
    P("The SO₂ regressor multiplies the transformed provincial SO₂ reduction target by the 2006–2009 indicator and log national industry SO₂ emissions averaged over 2003–2005. The recycling source has one observed baseline year. Targets are measured in percentage points. Positive targets enter in logs and a zero target receives zero on the transformed scale, the same as a 1% target. This preserves the convention used in the previous reconstruction. The paper does not give the original zero-target code."),
    P("All fits include province × year, industry × year and province × industry fixed effects. Standard errors are clustered by province × industry. The historical concordance, emissions values and industry-year output price indices are held fixed across samples.")),
  tags$h2("Joint SO₂ and COD extension"),
  P("The joint model adds the analogous provincial COD target × post × log national industry COD discharge interaction. It uses exactly the same cells, outcomes and weights as SO₂ alone within each column."),
  tab(data.table(Outcome=lnames(responses),`SO₂ only`=signed(baseline$estimate),`Joint SO₂ (SE)`=bs(joint$estimate,joint$se),
    `Joint COD (SE)`=bs(cod$estimate,cod$se),`SO₂ change`=signed(delta$delta),
    `95% CI for change`=ci(delta$ci_low,delta$ci_high),`p for change`=pval(delta$p))),
  P(sprintf("Including COD changes the participation slope by %s and the export-value slope by %s. The uncertainty in both comparisons is large relative to these changes.",signed(delta$delta[1]),signed(delta$delta[2]))),
  tags$footer(P(tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=8","Shi and Xu (2018), Table 2")," · ",
    tags$a(href="https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf#page=7","Equation (1) and the two export outcomes")))))
writeLines(enc2utf8(c("<!doctype html>",as.character(doRenderTags(doc)))),file.path(run,"report.html"),useBytes=TRUE)
