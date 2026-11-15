# Title: Bind completed independent CARD, fixture and whole-cell export checks
# Author: Jiaqi Liao / Codex, 2026-11-10
# Purpose: Recheck all recorded R artifacts/sources before native/pointer delivery.
# Inputs: Matching, independent, scope, fixture and export receipts.
# Outputs: SHA256 manifest of verified R evidence; no pointer or data mutation.
suppressPackageStartupMessages({library(data.table);library(jsonlite);library(digest)})
set.seed(20261110)
out<-'output/asif_card_fullname_20261110'
receipt_names<-c('matching_verified.rds','independent_verified.rds','scope_verified.rds',
 'tables_exported_verified.rds','extra_tables_exported_verified.rds','fixtures_verified.rds',
 'examples_verified.rds')
panel<-'output/asif_fullname_code_only_20261110'
receipts<-c(file.path(out,receipt_names),file.path(panel,c('screen_verified.rds',
 'prepared_verified.rds','fixtures_verified.rds','tables_verified.rds')))
bound<-receipts
for(p in receipts) {
 s<-readRDS(p);stopifnot(s$passed)
 for(field in c('artifact_md5','input_md5','code_md5','upstream_md5',
   'input_receipt_md5','matching_receipt_md5'))if(!is.null(s[[field]])) {
  z<-s[[field]];stopifnot(length(z)>0L,!anyNA(z),identical(z,tools::md5sum(names(z))))
  bound<-c(bound,names(z))
 }
 if(!is.null(s$exports)) {
  stopifnot(identical(as.character(s$exports$md5),unname(tools::md5sum(s$exports$file))))
  bound<-c(bound,s$exports$file)
 }
}
bound<-unique(c(bound,'scripts/R/seal_fullname_card_gates.R'))
hashes<-setNames(lapply(bound,function(p)digest(file=p,algo='sha256')),bound)
write_json(list(passed=TRUE,artifact_sha256=hashes),file.path(out,'r_gates_verified.json'),
 pretty=TRUE,auto_unbox=TRUE)
message('All independent R, source/helper and Stata readback gates authenticated.')
