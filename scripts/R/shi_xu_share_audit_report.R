# Export participation in Shi and Xu's Table 2: a standalone sample and mapping audit.
# Run after the bridge, fits, source coverage and industry exposure-join checks.
if (.Platform$OS.type=="windows") invisible(Sys.setlocale("LC_CTYPE",".UTF-8"))
suppressPackageStartupMessages({library(data.table);library(htmltools)})
run <- "output/shi_xu_2018_share_audit_20261129"
previous <- "output/shi_xu_2018_table2_20261129"
read <- function(p) fread(file.path(run,p),encoding="UTF-8")
stages <- read("models/stages.csv")
support <- read("support/source_and_threshold.csv")
source_cells <- read("support/vintage_cells_by_year.csv")
cells <- read("panel/cells.csv")
flows <- read("panel/common_assignment_flows.csv")
contrib <- read("models/contributions.csv")
gas <- fread(file.path(previous,"exposure/industry.csv"),encoding="UTF-8")
benchmark <- fread(file.path(previous,"models/benchmark.csv"))[outcome=="exporter_share"]
st <- function(s,k="historical") stages[stage==s & industry_scheme==k]
main <- st("dates")
cm_old <- st("common")
cm_new <- st("common","named")
stopifnot(abs(main$estimate - benchmark$estimate)<1e-10, cm_old$weight_total==cm_new$weight_total,
          cm_old$exporters==cm_new$exporters, sum(flows$firm_years)==cm_new$weight_total)
paper <- "https://mis.sem.tsinghua.edu.cn/UploadFiles/File/201804/20180428130825638.pdf"

# Figure 6, PDF page 6 (printed p. 192). Centers and heights of the filled rectangles,
# calibrated with the axis ticks. Retain 3-decimal digitizations solely for auditing.
# Source SHA-256 cce7d868ec95b3d620a261e5e77e58429c71a8c710af3552a440e8acbf09e134.
bar <- data.table(exposure_cic2=c(13:37,39:43),figure=c(16.675,8.232,10.834,1.327,27.881,1.221,
  1.699,4.248,.318,39.512,.213,.265,61.020,101.168,7.381,11.949,4.089,1.114,169.517,
  112.957,66.437,2.656,5.363,3.346,5.522,1.911,1.592,1.327,.371,.105))
bars <- merge(bar,gas[,.(exposure_cic2,industry_zh,so2_emissions)],by="exposure_cic2",all=TRUE)
bars[,difference:=figure-so2_emissions]
stopifnot(nrow(bars)==30,!anyNA(bars),max(abs(bars$difference))<.038)

# Table 8, footnote 22. Only participation counts are compared with its IV subsamples.
sets <- list(East=c(11,12,13,21,31,32,33,35,37,44,46),Central=c(14,22,23,34,36,41,42,43),
             West=c(15,45,50,51,52,53,54,61,62,63,64,65))
region <- rbindlist(lapply(sets,function(v)data.table(province=v)),idcol="group")
regional <- merge(cells[stage=="dates"],region,by="province",all.x=TRUE)
stopifnot(!anyNA(regional$group))
support_counts <- function(x) c(x[,.N,by=group][match(names(sets),group),N],x[year<=2007,.N],x[year>=2008,.N])
counts <- data.table(Sample=c(names(sets),"2002–2007","2008–2009"),Paper=c(2604L,1897L,2636L,5384L,7137L-5384L),
                      Historical=support_counts(regional[industry_scheme=="historical"]),
                      Named=support_counts(regional[industry_scheme=="named"]))
stopifnot(sum(counts[1:3,Historical])==main$n_cells,sum(counts[1:3,Paper])==benchmark$published_n)

fmt <- function(x,d=6) formatC(x,format="f",digits=d)
signed <- function(x,d=6) ifelse(x>=0,paste0("+",fmt(x,d)),paste0("−",fmt(-x,d)))
n <- function(x) formatC(as.integer(x),format="d",big.mark=",")
ci <- function(lo,hi) paste0("[",signed(lo,6),", ",signed(hi,6),"]")
tbl <- function(d) {
  rows <- lapply(seq_len(nrow(d)),function(i) tags$tr(lapply(d,function(col) tags$td(as.character(col[i])))))
  tags$div(class="scroll", tags$table(tags$thead(tags$tr(lapply(names(d),function(col)tags$th(scope="col",col)))),tags$tbody(rows)))
}
P <- tags$p
fold <- function(title,...) tags$details(tags$summary(title),...)
sample_names <- c(observed_exports="Observed, nonnegative exports and valid province",financials="Require core financial fields",
  employment="Require at least eight employees",accounts="Apply asset consistency checks",dates="Exclude invalid recorded opening dates")
make_steps <- function(k) stages[industry_scheme==k & stage!="common",.(Stage=unname(sample_names[stage]),
  `Firm-years`=n(weight_total),Cells=n(n_cells),`Share mean`=fmt(mean_share,5),`Share SD`=fmt(sd_share,5),
  `SO₂ slope`=signed(estimate),`Step change`=c("—",signed(diff(estimate))),`Clustered SE`=fmt(se))]
bridge <- rbind(st("dates"),cm_old,cm_new,st("dates","named"))
map_table <- data.table(Sample=c("Historical, all eligible records","Historical, common firm-years",
                                 "2002 activities, same common firm-years","2002 activities, all eligible records"),
  `Firm-years`=n(bridge$weight_total),Exporters=n(bridge$exporters),Cells=n(bridge$n_cells),
  `SO₂ slope`=signed(bridge$estimate),`Step change`=c("—",signed(diff(bridge$estimate))))
support_labels <- c(final_preferred="Final-GY, preferred rows", survey_threshold="Final-GY, add sales threshold",
   final_all="Final-GY source, all eligible records",ancestor_all="Earlier ASIF9809_raw source, all eligible records")
sup <- support[match(names(support_labels),sample)]
sup_tbl <- sup[,.(Sample=unname(support_labels[sample]),`Survey records`=n(firm_records),Cells=n(n_cells),
  `Share mean`=fmt(mean,5),`SO₂ slope`=signed(estimate),`Clustered SE`=fmt(se))]
missing_exports <- read("panel/invalid_export_rows.csv")
tg <- read("support/survey_threshold_counts.csv")
css <- "body{max-width:1040px;margin:auto;padding:32px 22px 50px;font:16px/1.55 system-ui,sans-serif;color:#202f38}h1,h2{color:#153d52;line-height:1.2}h1{font-size:2.25rem}h2{font-size:1.4rem;margin-top:2rem}p{max-width:910px}a,summary{color:#165374}details{margin:1rem 0}summary{cursor:pointer;font-weight:600}.lead{border-left:3px solid #47849a;padding-left:1rem;font-size:1.15rem}.scroll{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:.91rem;font-variant-numeric:tabular-nums}th,td{border-bottom:1px solid #dce5e9;text-align:right;padding:.48rem .55rem}th{background:#edf3f5}td:first-child,th:first-child{text-align:left}footer{margin-top:2rem;padding:1rem 0;border-top:1px solid #cbd9e1;font-size:.9rem}@media(max-width:630px){body{padding:15px 12px}h1{font-size:1.65rem}}"
article <- function(page,label) tags$a(href=paste0(paper,"#page=",page),label)

joins <- read("exposure_join/estimates.csv")
join_counts <- read("exposure_join/counts.csv")
pair <- read("exposure_join/paired_change.csv")
join_names <- c(full_activity="Historical baseline, match by activity",shared_activity="Omit historical recycling, match by activity",
                shared_literal="Same cells, match on the printed code number")
stopifnot(joins[model=="shared_activity",firm_years]==joins[model=="shared_literal",firm_years],
          joins[model=="shared_activity",cells]==joins[model=="shared_literal",cells])
part <- contrib[stage=="dates" & industry_scheme=="historical" & dimension=="industry"]
stopifnot(abs(sum(part$contribution)-main$estimate)<1e-10)
positive <- part[which.max(contribution)]
negative <- part[which.min(contribution)]
paper_n <- n(benchmark$published_n)
full <- tags$html(lang="en",tags$head(tags$meta(charset="utf-8"),
  tags$meta(name="viewport",content="width=device-width, initial-scale=1"),
  tags$title("Why the exporter-share coefficient differs from Shi and Xu"),
  tags$style(HTML(css))),tags$body(
  tags$h1("Why the exporter-share coefficient differs from Shi and Xu"),
  P("Table 2, column 1 · Manufacturing firms in ASIF · 2002–2009 · SO₂-only weighted OLS"),
  P(class="lead",sprintf("Shi and Xu report −0.004 (SE 0.001). We obtain %s (SE %s, 95%% interval %s). Both exporter-share moments match at printed precision. Neither the tested firm screens nor the industry assignments reproduce the negative slope.",signed(main$estimate),fmt(main$se),ci(main$ci_low,main$ci_high))),
  tags$h2("What determines the sign"),
  P("The mean and standard deviation summarize the level and dispersion of exporter shares across cells. The coefficient asks whether, after 2005, exporter shares changed more in higher-target provinces in industries with higher baseline SO₂ emissions. The paper’s two summary statistics would be the same if equally weighted cells exchanged their exporter shares. That exchange could reverse the regression slope."),
  P(sprintf("We removed province × year, industry × year and province × industry fixed effects from both the exporter share and the treatment interaction, using the cell firm counts as weights. The weighted sum of their residual cross-products is %s. Dividing by the weighted sum of squared residual treatment, %s, gives %s. Their residual correlation is %s. The positive sign is imprecise (p = %s).",fmt(main$numerator,1),format(round(main$denominator,1),big.mark=",",nsmall=1),signed(main$estimate),signed(main$within_correlation,3),fmt(main$p,3))),
  fold("What enters the calculation",
    P("The treatment is log provincial SO₂ reduction target × the indicator for 2006–2009 × log national baseline industry SO₂ emissions. The baseline averages emissions over 2003–2005 using available observations for recycling. Targets are percentage points. Positive targets enter as natural logarithms and a zero target receives zero on the transformed scale. This convention is held fixed throughout. A firm exports when its observed export delivery value is positive. Standard errors are clustered by province × industry."),
    P(sprintf("Industry contributions sum to the reconstructed slope. The largest positive contribution comes from %s (code %s, %s). The largest negative contribution comes from %s (code %s, %s). They describe the reconstruction. The paper does not publish the corresponding cell-level cross-products.",positive$industry_name,positive$code,signed(positive$contribution),negative$industry_name,negative$code,signed(negative$contribution)))),
  tags$h2("Firm selection with the historical industry assignment held fixed"),
  tbl(make_steps("historical")),
  P(sprintf("The employment floor removes %s firm-years, including %s exporter firm-years. This brings the share mean and SD to the paper’s 0.263 and 0.186 at printed precision, while the SO₂ slope rises by %s. Across all four cleaning steps combined, the slope changes by %s. The paper reports 2,109,196 firm-years in %s cells. The fully screened reconstruction has %s firm-years in %s cells.",n(st("financials")$weight_total-st("employment")$weight_total),n(st("financials")$exporters-st("employment")$exporters),signed(st("employment")$estimate-st("financials")$estimate),signed(main$estimate-st("observed_exports")$estimate),paper_n,n(main$weight_total),n(main$n_cells))),
  fold("Field definitions, missing exports and 2002 activity results",
    P("The core screen requires assets, sales and output, plus net fixed assets in 2002–2007 when this field is available. Missing 2004 output is reconstructed from sales minus opening inventory plus closing inventory when possible. Observed current assets, fixed assets and net fixed assets each must be no greater than total assets. Recorded establishment years and months must be valid. These are our implementations of the paper’s cited cleaning procedures."),
    P(sprintf("The source contains %s missing export records in 2004 and two negative export records in 2002. Only %s of the missing records and both negative records pass all the other screens. The baseline excludes them. With minimal screens and the 2002 activity assignment, the sample has 7,138 cells, only one more than the paper, but still gives a positive slope.",n(missing_exports[export_record=="missing",all_rows]),n(missing_exports[export_record=="missing",pass_remaining]))),
    tbl(make_steps("named"))),
  tags$h2("Industry assignment on identical firm-years"),
  tbl(map_table),
  P(sprintf("Compare the middle two rows. They have exactly the same %s firm-years, %s exporters, provincial targets and years. Of those rows, %s (%.2f%%) change two-digit activity. Regrouping them changes cell weights, means and industry fixed effects and moves the SO₂ coefficient by %s. That is about %.1f%% of the %s distance from the historical estimate to the printed coefficient. The first and last steps show the separate effect of eligibility under only one mapping.",
    n(cm_old$weight_total),n(cm_old$exporters),n(flows[historical!=named,sum(firm_years)]),100*flows[historical!=named,sum(firm_years)]/cm_old$weight_total,
    signed(cm_new$estimate-cm_old$estimate),100*abs(cm_new$estimate-cm_old$estimate)/main$publication_gap,fmt(main$publication_gap))),
  tags$h2("Assigning industry emissions while holding every cell fixed"),
  P("Section 3 says firms were harmonized to the 1994 classification. Figure 6 labels the emissions series with the later code numbers, 13–37 and 39–43. All 30 plotted bars agree with the reconstruction’s code–emissions pairs within chart precision. This verifies the emissions series itself. The published information leaves open how the authors attached those emissions to historical firm divisions."),
  tbl(joins[,.(Join=unname(join_names[model]),Cells=n(cells),`Firm-years`=n(firm_years),`SO₂ slope`=signed(estimate),`Clustered SE`=fmt(se))]),
  P(sprintf("For a check on the merge, we omit the historical recycling proxy (code 62) so every remaining historical code exists in the plotted series. We then change only the emissions assigned to historical divisions 40–43 by joining on the code number, even though it designates different activities across vintages. This reassigns emissions for %s cells. On identical cells the slope changes by %s (paired 95%% interval %s). There is no evidence in the article that the authors made this join.",n(join_counts[sample=="different industry exposure",cells]),signed(pair$change),ci(pair$ci_low,pair$ci_high))),
  fold("Figure 6 values by industry",
    P("The vertical axis is in 10,000 tonnes. Heights were read from the 30 vector rectangles in the author-hosted PDF. Values rounded from graphical coordinates are approximate. The largest discrepancy is below 0.038 chart units. The activity-specific source values enter the regressions."),
    tbl(bars[,.(`2002 code`=exposure_cic2,Activity=industry_zh,`From chart`=fmt(figure,3),`Emissions input`=fmt(so2_emissions,3))]),article(6,"Check Figure 6")),
  tags$h2("Survey coverage and the earlier ASIF file"),
  tbl(sup_tbl),
  P(sprintf("The paper describes an NBS reporting threshold for non-state firms. As a separate check we exclude %s otherwise eligible records with annual sales below RMB 5 million, while retaining firms registered as state-owned or wholly state-owned (codes 110 or 151), or recorded as state-controlled (control code 1). Records with unknown ownership would be retained. This check uses contemporaneous nominal sales. The paper gives no instruction to reapply that cutoff to the observed survey records.",n(sum(tg$excluded)))),
  P(sprintf("The final two rows compare raw source versions under the same screens and mapping, counting each survey record. Both contain %s records. Across eight years their firm-count weights differ in only %s cells and their exporter counts in %s. The earlier ASIF9809_raw file is a project archive. The authors’ own extraction remains unavailable.",n(support[sample=="final_all",firm_records]),n(sum(source_cells$changed_weights)),n(sum(source_cells$changed_exporters)))),
  tags$h2("Where the published cell counts differ"),
  tbl(counts[,.(Sample,`Paper cells`=n(Paper),`Historical cells`=n(Historical),`Historical minus paper`=Historical-Paper,`2002 activity cells`=n(Named))]),
  P("The regional counts come from the participation regressions in Table 8, using the provinces in footnote 22. The 2002–2007 count comes from Table 5, and the 2008–2009 count is the difference from Table 2. The historical reconstruction has 26 more cells overall, with 23 of that net excess in the west. The counts establish where coverage differs. They do not show which cells differ, how many exporters each contains, or the direction of the resulting coefficient change."),
  P("The outstanding evidence is the authors’ province–industry–year file with firm counts, exporter counts and the SO₂ exposure actually used. An exact comparison of its rows, weights and treatment values would locate the remaining difference. Matching another marginal statistic cannot do that."),
  tags$footer(article(6,"Shi and Xu (2018), data and Figure 6")," · ",article(8,"Table 2")," · ",article(10,"Table 5")," · ",article(12,"Table 8 and regional definitions"))))
writeLines(enc2utf8(c("<!doctype html>",as.character(doRenderTags(full)))),file.path(run,"report.html"),useBytes=TRUE)
