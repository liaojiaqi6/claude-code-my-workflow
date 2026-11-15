# Title: Full-name-only continuity and complete competing-group fixtures
# Author: Jiaqi Liao / Codex, 2026-11-10
# Inputs: Pure name/competition helpers. Outputs: Bound policy fixture receipt.
suppressPackageStartupMessages({library(data.table);library(jsonlite)})
set.seed(20261110)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
helpers<-c('guarded_identity_helpers.R','registry_duplicate_helpers.R','fullname_code_only_helpers.R')
for(f in helpers)source(file.path('scripts/R',f),encoding='UTF-8')
out<-'output/asif_fullname_code_only_20261110'
dir.create(out,recursive=TRUE,showWarnings=FALSE)
h<-data.table(firm_id=1:3,year_mask=c(1L,2L,3L))
p<-data.table(firm_a=c(1L,1L,2L),firm_b=c(2L,3L,3L),scope_edge=c(TRUE,TRUE,FALSE),
 pair_source_overlap=c(FALSE,TRUE,TRUE))
z<-fullname_guard_groups(h,p)
stopifnot(z$pairs[firm_a==1L&firm_b==2L,decision]=='competing_complete_source_years',
 !any(z$pairs$decision=='accepted_full_name'))
positive<-fullname_guard_groups(h[firm_id<=2L],p[firm_a==1L&firm_b==2L])
stopifnot(positive$pairs$decision=='accepted_full_name')
guard_only<-copy(p[firm_a==1L&firm_b==2L]);guard_only[,scope_edge:=FALSE]
stopifnot(fullname_guard_groups(h[firm_id<=2L],guard_only)$pairs$decision=='guard_only')
stopifnot(guarded_full_name('甲乙有限责任公司')!=guarded_full_name('甲乙有限公司'),
 guarded_full_name('甲乙公司(分厂)')!=guarded_full_name('甲乙公司'),
 guarded_full_name('甲乙第一厂')!=guarded_full_name('甲乙第十厂'),
 guarded_full_name('甲乙．公司')!=guarded_full_name('甲乙公司'),
 all(guarded_full_name(c('未公开','未知','12345678',''))==''),
 guarded_full_name(' 甲乙有限公司 ')==guarded_full_name('甲乙有限公司'))
codes<-c('scripts/R/test_fullname_code_only.R',file.path('scripts/R',helpers))
result<-list(passed=TRUE,spanning_overlap_competitor_held=TRUE,positive_full_name=TRUE,
 guard_only_no_union=TRUE,code_date_phone_not_tested_or_required=TRUE,
 code_md5=tools::md5sum(codes))
saveRDS(result,file.path(out,'fixtures_verified.rds'))
write_json(list(passed=TRUE,code_md5=as.list(result$code_md5)),
 file.path(out,'fixtures_verified.json'),pretty=TRUE,auto_unbox=TRUE)
message('Full-name scope, complete-group overlap and substantive-name fixtures PASSED.')
