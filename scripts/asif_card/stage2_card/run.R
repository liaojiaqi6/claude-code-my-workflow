# Title: Run the consolidated accepted ASIF–CARD engine in a fresh directory
# Author: Jiaqi Liao / Codex, 2026-11-10
# This is expensive: the master must receive explicit execution authorization.
suppressPackageStartupMessages({library(data.table);library(jsonlite);library(stringi);library(haven)})
set.seed(20261110);setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
args<-commandArgs(TRUE)
stopifnot(length(args)==3L,Sys.getenv('ASIF_CARD_EXECUTE_MATCHING')=='YES')
project<-normalizePath(args[1],winslash='/',mustWork=TRUE)
setwd(project)
source('scripts/asif_card/common/paths.R',encoding='UTF-8')
cfg<-read_matching_config();load_matching_helpers()
source('scripts/asif_card/stage2_card/engine.R',encoding='UTF-8')
source('scripts/asif_card/common/reporting.R',encoding='UTF-8')
source('scripts/asif_card/common/export.R',encoding='UTF-8')
index<-normalizePath(args[2],winslash='/',mustWork=TRUE)
out<-matching_output_path(args[3],cfg,project)
get_input<-function(path) {
 p<-resolve_matching_path(path,cfg);expected<-cfg$scientific_inputs_md5[[path]]
 stopifnot(length(expected)==1L,!is.na(expected),unname(tools::md5sum(p))==expected)
 readRDS(p)
}
inputs<-c('output/asif_kou_liu_20261103/raw_identity.rds',
 'output/asif_card_name_date_20261109/asif_histories.rds',
 'output/asif_card_missing_establishment_20261108/registry_entities.rds',
 'output/asif_card_missing_establishment_20261108/registry_org_aliases.rds',
 'output/asif_card_missing_establishment_20261108/registry_full_name_aliases.rds',
 'output/asif_card_missing_establishment_20261108/registry_source_records.rds')
objects<-lapply(inputs,get_input)
result<-run_card_engine(readRDS(index),objects[[1]],objects[[2]],objects[[3]],
 objects[[4]],objects[[5]],objects[[6]])
old<-get_input('output/asif_card_name_date_20261109/firm_registry_links.rds')
result<-add_card_reporting(result,old)
links<-result$firm_registry_links
summary<-result$summary
# No new result is certified merely because its counts agree.
for(n in names(result)) {
 if(n=='summary')next
 ref<-file.path(cfg$card,paste0(n,'.rds'))
 if(file.exists(ref)) {
  expected<-readRDS(ref);actual<-result[[n]]
  stopifnot(identical(names(actual),names(expected)),nrow(actual)==nrow(expected))
  for(v in names(actual)) {
   if(is.character(actual[[v]]))stopifnot(identical(as.character(actual[[v]]),as.character(expected[[v]])))
   else stopifnot(identical(as.numeric(actual[[v]]),as.numeric(expected[[v]])))
  }
 }
}
dir.create(out,recursive=TRUE,showWarnings=FALSE)
for(n in names(result))saveRDS(result[[n]],file.path(out,paste0(n,'.rds')),compress=FALSE)
tables<-c('firm_registry_links','firm_year_link_status','matched_firms','ambiguous_firms',
 'unmatched_firms','ambiguous_candidates','incumbent_registry_links','ambiguous_incumbents',
 'unmatched_incumbents','protected_code_claims','original_code_claims','stage_decisions',
 'holder_checks','sibling_checks','registry_shared_members','registry_group_pair_checks',
 'registry_source_presence','coverage','observation_status_changes','record_status_crosswalk',
 'reason_counts','history_diagnostics')
exports<-rbindlist(lapply(tables,function(n)write_matching_export(result[[n]],
 file.path(out,paste0(n,'.dta')))))
saveRDS(exports,file.path(out,'exports_verified.rds'))
saveRDS(summary,file.path(out,'summary.rds'))
write_json(summary,file.path(out,'summary.json'),pretty=TRUE,auto_unbox=TRUE)
saveRDS(list(passed=TRUE,full_matching_executed=TRUE,
 exact_reference_relationships_and_payloads=TRUE,
 input_md5=tools::md5sum(c(index,vapply(inputs,resolve_matching_path,character(1),config=cfg))),
 code_md5=tools::md5sum(c('scripts/asif_card/stage2_card/run.R',
 'scripts/asif_card/stage2_card/engine.R','scripts/asif_card/common/paths.R'))),
 file.path(out,'execution_verified.rds'))
message('Fresh results saved. Accepted production files/pointers were not changed.')
