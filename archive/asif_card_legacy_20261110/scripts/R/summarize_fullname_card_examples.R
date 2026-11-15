# Title: Inspect the two continuity examples after the fresh CARD rematch
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Bind example outcomes and readable coverage diagnostics.
# Inputs: Sealed current firm-registry links.
# Outputs: Small example JSON/RDS with exact accepted/held payload fields.
suppressPackageStartupMessages({library(data.table);library(jsonlite)})
set.seed(20261110)
out<-'output/asif_card_fullname_20261110'
s<-readRDS(file.path(out,'matching_verified.rds'))
path<-file.path(out,'firm_registry_links.rds')
stopifnot(s$passed,unname(tools::md5sum(path))==unname(s$artifact_md5[path]))
l<-readRDS(path)
cross<-readRDS('output/asif_fullname_code_only_20261110/identity_crosswalk.rds')
ids<-cross[pre_fullname_kl_firm_id%in%c(120L,133L,511L,1431L),unique(kl_firm_id)]
examples<-l[firm_id%in%ids,.(kl_firm_id=firm_id,asif_name_raw_latest,status,
 final_reason,entity_id,selected_newgcid,reg_name_raw,reg_org_raw,
 reg_status_raw,reg_approval_date,reg_establishment_date)]
stopifnot(nrow(examples)==length(ids))
saveRDS(examples,file.path(out,'delivery_examples.rds'))
write_json(examples,file.path(out,'delivery_examples.json'),pretty=TRUE,dataframe='rows',
 na='null',Date='ISO8601')
saveRDS(list(passed=TRUE,input_md5=tools::md5sum(path),
 code_md5=tools::md5sum('scripts/R/summarize_fullname_card_examples.R'),
 artifact_md5=tools::md5sum(file.path(out,c('delivery_examples.rds','delivery_examples.json')))),
 file.path(out,'examples_verified.rds'))
message('Example outcomes: ',paste(examples$kl_firm_id,examples$status,collapse='; '))
