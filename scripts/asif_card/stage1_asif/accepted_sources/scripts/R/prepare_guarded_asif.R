# Title: Prepare guarded ASIF keys and independent raw CARD continuity witnesses
# Author: Jiaqi Liao / Codex, 2026-11-09
# Purpose: Freeze source records, code quality, strict names and explicit certificates.
# Inputs: Sealed original keys/full index, raw supplier rows/aliases and registration extract.
# Outputs: Guarded keys, immutable identity dictionary and source-record certificates.

# 0. Setup and authenticated source objects ----
suppressPackageStartupMessages({library(data.table);library(jsonlite);library(stringi);
  library(digest)})
set.seed(20261109)
setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
for(f in c('asif_card_linkage.R','unique_registry_merge_helpers.R',
  'registry_duplicate_helpers.R','kl_card_rebuild_helpers.R','guarded_identity_helpers.R'))
  source(file.path('scripts/R',f),encoding='UTF-8')
out <- 'output/asif_KL_guarded_20261109'
registry <- 'output/asif_card_missing_establishment_20261108'
dir.create(out,recursive=TRUE,showWarnings=FALSE)
stopifnot(!file.exists(file.path(out,'prepared_verified.rds')))
receipts <- c('output/asif_kou_liu_20261103/keys_verified.rds',
  'output/asif_KL_relaxed_applied_20261107/prepared_verified.rds',
  file.path(registry,'prepared_verified.rds'))
seals <- lapply(receipts,readRDS)
stopifnot(all(vapply(seals,function(z)isTRUE(z$passed),logical(1))))
known <- unlist(lapply(seals,function(z)c(z$output_md5,z$artifact_md5,z$input_md5)),
  use.names=TRUE)
used <- character()
load_input <- function(p) {
  stopifnot(!is.na(known[p]),unname(tools::md5sum(p))==unname(known[p]))
  used <<- unique(c(used,p));readRDS(p)
}
navigation <- c('Data/MAIN_ANALYSIS_DATA.txt','Data/CURRENT_ASIF_CARD_LINKAGE.txt',
  'scripts/Stata/asif_analysis/use_analysis_panel.do')
navigation_md5 <- tools::md5sum(navigation)
for(p in navigation)file.copy(p,file.path(out,paste0('previous_',basename(p))),overwrite=FALSE)
code_paths <- file.path('scripts/R',c('prepare_guarded_asif.R','guarded_identity_helpers.R',
  'asif_card_linkage.R','unique_registry_merge_helpers.R','registry_duplicate_helpers.R',
  'kl_card_rebuild_helpers.R'))
code_md5 <- tools::md5sum(code_paths)
k <- load_input('output/asif_kou_liu_20261103/keys.rds')
message('Loaded authenticated original source keys.')
p <- load_input('output/asif_KL_relaxed_applied_20261107/reconciled_panel_index.rds')
r <- load_input(file.path(registry,'registry_source_records.rds'))
aliases <- load_input(file.path(registry,'registry_full_name_aliases.rds'))
message('Loaded source index and frozen raw registry witnesses.')
stopifnot(identical(k$record_id,seq_len(3977347L)),identical(k$record_id,p$record_id),
  sum(p$duplicate_only_keep)==3954113L)

# 1. Guarded positive keys: source firm IDs are never used ----
name_map <- unique(k[,.(name_raw)])
name_map[,strict_name:=guarded_full_name(name_raw)]
name_map[,strict_short:=guarded_short_name(strict_name)]
k[name_map,on='name_raw',`:=`(strict_name=i.strict_name,strict_short=i.strict_short)]
raw_org <- guarded_text(k$org_raw)
raw_org <- gsub('[‐‑‒–—−-]','',raw_org,perl=TRUE)
codes<-unique(raw_org)
uscc <- valid_uscc_code(codes)
body <- substr(codes,9L,17L)
use_body <- uscc & valid_org_code(body)
strong <- rep('',length(codes))
valid_nine <- valid_org_code(codes)
strong[valid_nine] <- codes[valid_nine]
strong[uscc] <- codes[uscc];strong[use_body] <- body[use_body]
strong<-strong[match(raw_org,codes)]
k[,strong_org:=strong]
k[,code_quality:=fcase(strong_org!='',2L,org_key!='',1L,default=0L)]
k[,`:=`(qualified_phone=guarded_phone(phone_raw,area_raw),
  specific_address=guarded_address(address_raw))]
k[,full_founding:=fifelse(!is.na(est_year)&!is.na(est_month),
  est_year*100L+est_month,0L)]
for(pair in list(c('code_id','strong_org'),c('strict_name_id','strict_name'),
  c('short_name_id','strict_short'),c('phone_id','qualified_phone'),
  c('address_id','specific_address'),c('county_id','county')))
  k[,(pair[1L]):=guarded_factor(get(pair[2L]))]
k[,`:=`(g1=code_id,g2=strict_name_id,g3=short_name_id,g4=0L,g5=0L)]
k[legal_key!=''&county!=''&!is.na(est_year),g4:=.GRP,by=.(legal_key,county,est_year)]
k[qualified_phone!=''&county!=''&!is.na(est_year),g5:=.GRP,
  by=.(qualified_phone,county,est_year)]
code_dictionary <- unique(k[code_id>0L,.(code_id,strong_org)])
message('Guarded name/code/contact keys constructed.')

# 2. Direct registration-number witnesses against raw supplier identifiers ----
registration_receipt <- file.path(out,'registration_extract_verified.json')
reg_proof <- read_json(registration_receipt,simplifyVector=TRUE)
published_path <- 'output/asif_KL_relaxed_applied_20261107/published.json'
published <- read_json(published_path,simplifyVector=TRUE)
stopifnot(reg_proof$passed,
  reg_proof$source_sha256==published$outputs$sha256[1L],reg_proof$source_rows==nrow(k),
  digest(file=reg_proof$output,algo='sha256')==reg_proof$output_sha256,
  digest(file='scripts/guarded_extract_registration.py',algo='sha256')==reg_proof$code_sha256)
ar <- fread(reg_proof$output,colClasses=c(registration='character'))
ar[,registration:=guarded_registration(registration)]
ar <- ar[registration!='']
ar <- merge(ar,k[,.(record_id,year,code_id,strict_name)],by='record_id')
rr <- r[,.(newgcid,registration=guarded_registration(reg_registration),
  uscc_key,valid_uscc,registry_source_row)]
rr <- rr[registration!='']
rg <- rr[,.(valid_usccs=uniqueN(uscc_key[valid_uscc==TRUE]),
  raw_registry_ids=.N,witness_newgcid=newgcid[which.min(registry_source_row)]),by=registration]
safe_reg <- rg[valid_usccs<=1L]
ar <- ar[registration%in%safe_reg$registration]
reg_counts <- ar[,.(names=uniqueN(strict_name[strict_name!='']),
  codes=uniqueN(code_id[code_id>0L])),by=registration]
ar <- ar[registration%in%reg_counts[names>1L|codes>1L,registration]]

#' Join one bounded witness group batch, preserving every source-record witness.
#' @param z Source records with identity fields and witness grouping columns.
#' @param by Grouping fields that supply independent agreement.
#' @param rule Certificate source rule.
#' @return Full certificate witness table, without arbitrary identity selection.
certificate_pairs <- function(z,by,rule) {
  if(!nrow(z))return(data.table())
  counts <- z[,.N,by=by]
  counts[,batch:=as.integer(cumsum(as.double(N)^2)%/%2000000)]
  result <- list()
  for(batch_id in unique(counts$batch)) {
    zz <- merge(z,counts[batch==batch_id,..by],by=by)
    possible <- sum(as.double(zz[,.N,by=by]$N)^2)
    stopifnot(possible<=2e7) # Failure is explicit; no candidate truncation.
    w <- merge(zz,zz,by=by,allow.cartesian=TRUE,suffixes=c('_a','_b'))
    w <- w[record_id_a<record_id_b & year_a!=year_b &
      (strict_name_a!=strict_name_b | (code_id_a>0L&code_id_b>0L&code_id_a!=code_id_b))]
    if(nrow(w)) {
      w[,rule:=rule]
      result[[length(result)+1L]] <- w
    }
  }
  rbindlist(result,use.names=TRUE,fill=TRUE)
}
direct <- certificate_pairs(ar,'registration','same_raw_registration')
message('Direct raw registration witnesses assessed.')
if(nrow(direct)) {
  direct[safe_reg,on='registration',witness_newgcid:=i.witness_newgcid]
  direct <- direct[,.(a=record_id_a,b=record_id_b,rule,witness_newgcid,
    witness_key=registration)]
}

# 3. Explicit raw current/former-name witnesses plus date or phone/address proof ----
al <- unique(aliases[,.(newgcid=as.character(newgcid),
  strict_name=guarded_full_name(full_name),alias_type)])
al <- al[strict_name!='']
candidate_raw_ids <- al[,.(n=uniqueN(strict_name),former=any(alias_type=='former')),
  by=newgcid][n>1L & former,newgcid]
al <- al[newgcid%in%candidate_raw_ids]
src <- k[strict_name!='',.(record_id,year,code_id,strict_name,full_founding,
  phone_id,address_id)]
hits <- merge(al,src,by='strict_name',allow.cartesian=TRUE)
rp <- r[,.(newgcid=as.character(newgcid),raw_province=guarded_province(reg_province))]
hits <- merge(hits,rp,by='newgcid')
hits[,source_province:=k$province[match(record_id,k$record_id)]]
hits[,province_supported:=raw_province!='' & source_province==raw_province]
hits[,province_conflict:=raw_province!='' & source_province!='' &
  raw_province!=source_province]
mix <- hits[,.(names=uniqueN(strict_name),codes=uniqueN(code_id[code_id>0L])),by=newgcid]
hits <- unique(hits[newgcid%in%mix[names>1L|codes>1L,newgcid]])
date_w <- certificate_pairs(hits[full_founding>0L & province_supported],
  c('newgcid','full_founding'),
  'raw_former_name_full_founding')
contact_w <- certificate_pairs(hits[phone_id>0L&address_id>0L & !province_conflict],
  c('newgcid','phone_id','address_id'),'raw_former_name_phone_address')
message('Raw former-name continuity witnesses assessed.')
convert_alias <- function(z) {
  if(!nrow(z))return(data.table())
  z <- z[strict_name_a!=strict_name_b & (alias_type_a=='former'|alias_type_b=='former')]
  z[,.(a=record_id_a,b=record_id_b,rule,witness_newgcid=newgcid,
    witness_key=paste(strict_name_a,strict_name_b,sep=' | '))]
}
empty_cert <- data.table(a=integer(),b=integer(),rule=character(),
  witness_newgcid=character(),witness_key=character())
all_cert <- unique(rbindlist(list(empty_cert,direct,convert_alias(date_w),convert_alias(contact_w)),
  use.names=TRUE,fill=TRUE))
all_cert[,gap:=abs(k$year[a]-k$year[b])]
setorder(all_cert,a,b,rule,witness_newgcid)
cert <- all_cert[!duplicated(all_cert[,.(a,b)])]
setorder(cert,gap,a,b);cert[,certificate_id:=.I]
approved <- load_input('output/asif_KL_relaxed_applied_20261107/accepted_pairs.rds')
stopifnot(nrow(approved)==1291L,all(approved$applied==1L))
raw_coverage <- k[,.(rows=.N,valid_codes=sum(code_quality==2L),
  invalid_codes=sum(code_quality==1L),missing_codes=sum(code_quality==0L),
  strict_names=sum(g2>0L),qualified_phones=sum(phone_id>0L),specific_addresses=sum(address_id>0L)),
  by=year]
objects <- list(guarded_keys=k,code_dictionary=code_dictionary,
  source_index=p,raw_continuity_witnesses=all_cert,continuity_certificates=cert,
  approved_pairs=approved,key_coverage=raw_coverage)
for(n in names(objects))saveRDS(objects[[n]],file.path(out,paste0(n,'.rds')),compress=FALSE)
stopifnot(identical(code_md5,tools::md5sum(code_paths)),
  identical(navigation_md5,tools::md5sum(navigation)))
saveRDS(list(passed=TRUE,code_md5=code_md5,input_md5=tools::md5sum(used),
  parent_receipt_md5=tools::md5sum(receipts),navigation_md5=navigation_md5,
  registration_proof_md5=tools::md5sum(registration_receipt),
  external_input_md5=tools::md5sum(c(published_path,reg_proof$output)),
  artifact_md5=tools::md5sum(file.path(out,paste0(names(objects),'.rds')))),
  file.path(out,'prepared_verified.rds'))
message('Prepared guarded identities: ',nrow(k),' source rows; ',nrow(cert),
  ' independent continuity proposals; ',nrow(approved),' prior approved pairs.')
