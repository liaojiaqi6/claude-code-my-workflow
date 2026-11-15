# Bounded tests of the actual accepted key/claim/competition helpers; no firms matched.
suppressPackageStartupMessages({library(data.table);library(jsonlite);library(stringi)})
set.seed(20261110)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
source('scripts/asif_card/common/paths.R',encoding='UTF-8')
cfg<-read_matching_config();load_matching_helpers()
test_paths<-function() {
 d<-tempfile('R_paths_',tmpdir=cfg$report);dir.create(d)
 absolute<-normalizePath(d,winslash='/',mustWork=TRUE)
 stopifnot(matching_descendant(absolute,normalizePath(cfg$report,winslash='/'),FALSE))
 on.exit(unlink(absolute,recursive=TRUE),add=TRUE)
 dir.create(file.path(d,'inputs'))
 old<-file.path(d,'original.txt');new<-file.path(d,'inputs','企业资料.json')
 writeLines('same',old);writeLines('same',new)
 local_cfg<-list(path_map=list(original.txt='inputs/企业资料.json'))
 expected<-normalizePath(new,winslash='/')
 stopifnot(resolve_matching_path('original.txt',local_cfg,d)==expected,
  resolve_matching_path(normalizePath(old,winslash='/'),local_cfg,d)==expected)
 bad<-try(resolve_matching_path('../outside',local_cfg,d),silent=TRUE)
 stopifnot(inherits(bad,'try-error'))
 local_cfg$path_map$original.txt<-'../outside'
 stopifnot(inherits(try(resolve_matching_path('original.txt',local_cfg,d),silent=TRUE),'try-error'))
 for(path in c(file.path(cfg$card,'nested','new'),file.path(cfg$stage1,'nested','new'),
               'Data/new_matching_output'))
  stopifnot(inherits(try(matching_output_path(path,cfg),silent=TRUE),'try-error'))
 stopifnot(matching_descendant(matching_output_path('output/asif_card_reproduction/bounded_fixture/new',cfg),
  canonical_matching_path('output/asif_card_reproduction'),FALSE))
}
test_paths()
stopifnot(all(guarded_card_org(c('未公开','暂未公开','','123456789'))==''),
 guarded_card_org('10112340-5')==guarded_card_org('101123405'))
history<-data.table(firm_id=1:4,year_mask=c(1L,4L,4L,4L))
codes<-new.env(parent=emptyenv());registered<-new.env(parent=emptyenv())
entities<-data.table(entity_id=c(10L,20L),payload_ambiguous=FALSE)
empty<-data.table(firm_id=integer(),entity_id=integer())
owner<-data.table(firm_id=1L,entity_id=10L);cp<-data.table(firm_id=2L,entity_id=10L)
run<-function(cp,active,strong=empty)assess_temporal_stage(cp,active,owner,strong,
 entities,history,codes,registered)
stopifnot(nrow(run(cp,2L)$accepted)==1L,
 nrow(run(data.table(firm_id=2:3,entity_id=10L),2:3)$accepted)==0L,
 nrow(run(cp,2L,data.table(firm_id=4L,entity_id=10L))$accepted)==0L)
history[firm_id==1L,year_mask:=5L];stopifnot(nrow(run(cp,2L)$accepted)==0L)
history[firm_id==1L,year_mask:=1L]
codes[['1']]<-'A';codes[['2']]<-'B';registered[['10']]<-'A'
stopifnot(nrow(run(cp,2L)$accepted)==0L)
registered[['10']]<-c('A','B');stopifnot(nrow(run(cp,2L)$accepted)==1L,
 nrow(run(data.table(firm_id=2L,entity_id=c(10L,20L)),2L)$accepted)==0L)
entities[entity_id==10L,payload_ambiguous:=TRUE]
stopifnot(nrow(run(cp,2L)$accepted)==0L)
source('scripts/asif_card/stage2_card/engine.R',encoding='UTF-8')
stopifnot(is.function(run_card_engine))
source('scripts/asif_card/common/export.R',encoding='UTF-8')
test_export<-function() {
 d<-tempfile('R_export_',tmpdir=cfg$report);dir.create(d)
 absolute<-normalizePath(d,winslash='/');stopifnot(matching_descendant(absolute,
  normalizePath(cfg$report,winslash='/'),FALSE))
 on.exit(unlink(absolute,recursive=TRUE),add=TRUE)
 z<-data.table(firm_id=1:2,selected_newgcid=c('000123','大企业'),
  reg_status_raw=c('注销',NA_character_),reg_approval_date=as.Date(c('2012-04-01',NA)),
  usable_link=c(TRUE,FALSE))
 receipt<-write_matching_export(z,file.path(d,'fixture.dta'))
 stopifnot(receipt$rows==2L,receipt$columns==5L)
}
test_export()
for(p in c(list.files('scripts/asif_card',pattern='\\.R$',recursive=TRUE,full.names=TRUE)))parse(p)
receipt<-list(passed=TRUE,scope='bounded helper/parse tests; no production matching',
 full_matching_executed=FALSE,checks=c('placeholder_rejection','display_hyphens',
 'temporal_reuse','simultaneous_claims','strong_reservations','full_source_overlap',
 'code_conflict','registry_supported_codes','multiple_entities','ambiguous_payload','R_parse'))
saveRDS(receipt,file.path(cfg$report,'fixtures_R.rds'))
write_json(receipt,file.path(cfg$report,'fixtures_R.json'),pretty=TRUE,auto_unbox=TRUE)
message('Bounded accepted-policy and R parsing fixtures PASSED.')
