# Title: Policy fixtures for the fresh name/date ASIF–CARD rematch
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Check code normalization, reservations, source-year sharing and conflicts.
# Inputs: Established pure matching helpers only.
# Outputs: Bound focused policy-test receipt; no source data changes.
suppressPackageStartupMessages({library(data.table);library(jsonlite)})
set.seed(20261110)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
out<-'output/asif_card_fullname_20261110'
helpers<-c('asif_card_linkage.R','unique_registry_merge_helpers.R','registry_duplicate_helpers.R',
 'kl_card_rebuild_helpers.R','card_temporal_helpers.R','guarded_card_helpers.R')
for(f in helpers)source(file.path('scripts/R',f),encoding='UTF-8')
stopifnot(all(guarded_card_org(c('未公开','暂未公开','','123456789'))==''),
 guarded_card_org('10112340-5')==guarded_card_org('101123405'))
bad_outer<-c('91320214000000000K','91320205000000000J')
stopifnot(all(valid_uscc_code(bad_outer)),identical(guarded_card_org(bad_outer),bad_outer))
history<-data.table(firm_id=1:4,year_mask=c(1L,4L,4L,4L))
codes<-new.env(parent=emptyenv());registered<-new.env(parent=emptyenv())
entities<-data.table(entity_id=c(10L,20L),payload_ambiguous=FALSE)
empty<-data.table(firm_id=integer(),entity_id=integer())
owner<-data.table(firm_id=1L,entity_id=10L)
cp<-data.table(firm_id=2L,entity_id=10L)
run<-function(cp,active,strong=empty)assess_temporal_stage(cp,active,owner,strong,
 entities,history,codes,registered)
stopifnot(nrow(run(cp,2L)$accepted)==1L,
 nrow(run(data.table(firm_id=2:3,entity_id=10L),2:3)$accepted)==0L,
 nrow(run(cp,2L,data.table(firm_id=4L,entity_id=10L))$accepted)==0L)
history[firm_id==1L,year_mask:=5L]
stopifnot(nrow(run(cp,2L)$accepted)==0L)
history[firm_id==1L,year_mask:=1L]
codes[['1']]<-'A';codes[['2']]<-'B';registered[['10']]<-'A'
stopifnot(nrow(run(cp,2L)$accepted)==0L)
registered[['10']]<-c('A','B')
stopifnot(nrow(run(cp,2L)$accepted)==1L,
 nrow(run(data.table(firm_id=2L,entity_id=c(10L,20L)),2L)$accepted)==0L)
entities[entity_id==10L,payload_ambiguous:=TRUE]
stopifnot(nrow(run(cp,2L)$accepted)==0L)
receipt<-list(passed=TRUE,code_md5=tools::md5sum(c('scripts/R/test_fullname_card.R',
 file.path('scripts/R',helpers))),checks=c('sentinel_codes','hyphens','invalid_uscc_body',
 'temporal_reuse','simultaneous_competition','protected_claims','excluded_source_overlap',
 'conflicting_codes','registry_supported_codes','multiple_entities','ambiguous_payload'))
saveRDS(receipt,file.path(out,'fixtures_verified.rds'))
write_json(list(passed=TRUE,code_md5=as.list(receipt$code_md5),checks=receipt$checks),
 file.path(out,'fixtures_verified.json'),pretty=TRUE,auto_unbox=TRUE)
message('Focused CARD linkage policy fixtures PASSED.')
