# Title: Screen corroborated full-name/date ASIF continuations
# Author: Jiaqi Liao / Codex, 2026-11-09
# Purpose: Recover dot variants/code changes without relaxing full-source overlap.
# Inputs: Authenticated raw identities and current guarded metadata/key exports.
# Outputs: Complete candidate witnesses, group decisions and proposed ID crosswalk.

suppressPackageStartupMessages({
  library(data.table)
  library(haven)
  library(stringi)
  library(jsonlite)
})
set.seed(20261109)
setDTthreads(4L)
invisible(Sys.setlocale('LC_CTYPE', '.UTF-8'))
for (f in c('guarded_identity_helpers.R', 'registry_duplicate_helpers.R',
            'name_date_continuity_checked_helpers.R')) source(file.path('scripts/R', f), encoding='UTF-8')
out <- 'output/asif_name_date_continuity_checked_20261109'
base <- 'output/asif_KL_guarded_20261109'
dir.create(out, recursive=TRUE, showWarnings=FALSE)
stopifnot(!file.exists(file.path(out, 'screen_verified.rds')))
codes <- file.path('scripts/R', c('screen_name_date_continuity.R',
  'guarded_identity_helpers.R', 'registry_duplicate_helpers.R', 'name_date_continuity_checked_helpers.R'))
code_md5 <- tools::md5sum(codes)
seals <- lapply(c('output/asif_kou_liu_20261103/keys_verified.rds',
  file.path(base, 'matching_verified.rds'), file.path(base, 'tables_exported_verified.rds')), readRDS)
stopifnot(all(vapply(seals, function(s) isTRUE(s$passed), logical(1))))
known <- c(seals[[1]]$input_md5, seals[[2]]$artifact_md5,
  setNames(seals[[3]]$exports$md5, seals[[3]]$exports$file))
used <- character()
check <- function(path) {
  stopifnot(!is.na(known[path]), unname(tools::md5sum(path))==unname(known[path]))
  used <<- c(used, path)
}
nav <- c('Data/MAIN_ANALYSIS_DATA.txt', 'Data/CURRENT_ASIF_CARD_LINKAGE.txt',
  'scripts/Stata/asif_analysis/use_analysis_panel.do')
nav_md5 <- tools::md5sum(nav)
raw_path <- 'output/asif_kou_liu_20261103/raw_identity.rds'
meta_path <- file.path(base, 'export_metadata.dta')
key_path <- file.path(base, 'graph_verifier_keys.dta')
for (path in c(raw_path, meta_path, key_path)) check(path)
raw <- readRDS(raw_path)
mc <- c('record_id','kl_firm_id','duplicate_only_keep','guarded_code_class',
        'guarded_founding_profile')
m <- as.data.table(read_dta(meta_path, col_select=tidyselect::all_of(mc)))
k <- as.data.table(read_dta(key_path))
stopifnot(identical(as.integer(raw$record_id), seq_len(3977347L)),
  identical(as.integer(k$record_id), as.integer(m$record_id)),
  identical(as.integer(raw$record_id), as.integer(m$record_id)))
names <- unique(raw[, .(name_raw)])
names[, name_key := name_date_full_name(name_raw)]
raw[names, on='name_raw', name_key := i.name_key]
x <- data.table(record_id=as.integer(m$record_id), year=as.integer(k$year),
  firm_id=as.integer(m$kl_firm_id), keep=as.integer(m$duplicate_only_keep),
  code_class=as.integer(m$guarded_code_class), profile=as.integer(m$guarded_founding_profile),
  name_key=raw$name_key, founding=as.integer(k$full_founding), code_id=as.integer(k$code_id),
  phone=as.integer(k$phone_id), address=as.integer(k$address_id), county=as.integer(k$county_id))
x[, bit := bitwShiftL(1L, year-1998L)]
history <- x[, .(full_rows=.N, analysis_rows=sum(keep), year_mask=sum(bit)), by=firm_id]
class <- unique(x[, .(firm_id, code_class, profile)])
stopifnot(!anyDuplicated(class$firm_id))
history <- merge(history, class, by='firm_id')
message('Loaded all source histories; positive witnesses use retained observations only.')

# 1. Complete same-record name/date/contact witnesses ----
support_ledgers <- list()
pair_witnesses <- function(contact, rule) {
  keys <- c('name_key','founding',contact,'county')
  support <- x[keep==1L & name_key!='' & founding>0L & get(contact)>0L & county>0L,
    c('firm_id','record_id','code_id',keys), with=FALSE]
  z <- support[, .(record_id=if (any(code_id>0L)) min(record_id[code_id>0L])
    else min(record_id)), by=c('firm_id',keys)]
  counts <- z[, .N, by=keys][N>1L]
  counts[, signature_id := seq_len(.N)]
  membership <- merge(support, counts[, c(keys,'signature_id'), with=FALSE], by=keys)
  membership[, rule := rule]
  support_ledgers[[rule]] <<- membership
  z <- merge(z, counts[, ..keys], by=keys)
  expected <- sum(as.double(counts$N)^2)
  stopifnot(expected<=2e7) # Explicit failure, never truncate competing candidates.
  p <- merge(z, z, by=keys, allow.cartesian=TRUE, suffixes=c('_a','_b'))
  p <- p[firm_id_a<firm_id_b]
  p[, rule := rule]
  p
}
w <- rbindlist(list(pair_witnesses('phone','name_date_phone_county'),
  pair_witnesses('address','name_date_address_county')), fill=TRUE)
setnames(w, c('firm_id_a','firm_id_b','record_id_a','record_id_b'),
  c('firm_a','firm_b','record_a','record_b'))
w[, `:=`(class_a=history$code_class[match(firm_a, history$firm_id)],
  class_b=history$code_class[match(firm_b, history$firm_id)])]
w[, `:=`(code_a=x$code_id[record_a], code_b=x$code_id[record_b])]
w[, `:=`(pair_year_overlap=bitwAnd(history$year_mask[match(firm_a,history$firm_id)],
  history$year_mask[match(firm_b,history$firm_id)])!=0L,
  code_change=class_a>0L & class_b>0L & class_a!=class_b,
  date_noise=history$profile[match(firm_a,history$firm_id)]<0L |
    history$profile[match(firm_b,history$firm_id)]<0L)]
setorder(w, firm_a, firm_b, rule, record_a, record_b)
pairs <- w[!duplicated(w[, .(firm_a,firm_b)])]
pairs[, `:=`(pair_id=.I, decision='eligible')]
pairs[pair_year_overlap==TRUE, decision:='full_source_year_overlap']

# 2. Validate all connected proposals together, not in arbitrary pair order ----
eligible <- pairs[decision=='eligible']
nodes <- sort(unique(c(eligible$firm_a,eligible$firm_b)))
groups <- registry_components(length(nodes), match(eligible$firm_a,nodes),
  match(eligible$firm_b,nodes))
members <- history[match(nodes, firm_id)]
members[, group := nodes[groups]]
eligible[, group := members$group[match(firm_a,members$firm_id)]]
checks <- members[, .(histories=.N,
  year_conflict=name_date_year_conflict(year_mask),
  known_code_classes=uniqueN(code_class[code_class>0L])), by=group]
checks[, code_network_supported := TRUE]
waivers <- merge(w, eligible[, .(firm_a,firm_b,group)], by=c('firm_a','firm_b'))
waivers <- waivers[code_a>0L & code_b>0L]
for (gid in checks[known_code_classes>1L,group]) {
  known_histories <- members[group==gid & code_class>0L, firm_id]
  ce <- waivers[group==gid]
  if (!nrow(ce)) checks[group==gid, code_network_supported:=FALSE]
  else {
    cc <- registry_components(length(known_histories),
      match(ce$firm_a,known_histories), match(ce$firm_b,known_histories))
    checks[group==gid, code_network_supported:=uniqueN(cc)==1L]
  }
}
checks[, decision := fcase(year_conflict, 'competing_full_source_years',
  !code_network_supported, 'unsupported_cross_code_network', default='accepted_continuity')]
eligible[checks, on='group', decision:=i.decision]
pairs[eligible, on='pair_id', `:=`(group=i.group,decision=i.decision)]
mapping <- history[, .(pre_name_date_kl_firm_id=firm_id, kl_firm_id=firm_id,
  full_rows, analysis_rows, nd_merge_applied=0L)]
approved_members <- members[group%in%checks[decision=='accepted_continuity',group]]
mapping[approved_members, on=c(pre_name_date_kl_firm_id='firm_id'),
  `:=`(kl_firm_id=i.group, nd_merge_applied=1L)]
summary <- list(source_rows=nrow(x),analysis_rows=sum(x$keep),
  previous_full_histories=nrow(history),proposed_full_histories=uniqueN(mapping$kl_firm_id),
  previous_analysis_histories=sum(history$analysis_rows>0L),
  proposed_analysis_histories=uniqueN(mapping[analysis_rows>0L,kl_firm_id]),
  representative_signature_pairs=nrow(w),candidate_pairs=nrow(pairs),
  accepted_groups=checks[decision=='accepted_continuity',.N],
  accepted_pairs=pairs[decision=='accepted_continuity',.N],
  affected_source_rows=mapping[nd_merge_applied==1L,sum(full_rows)],
  affected_analysis_rows=mapping[nd_merge_applied==1L,sum(analysis_rows)],
  pair_year_overlap=pairs[decision=='full_source_year_overlap',.N],
  held_network_pairs=pairs[decision%in%c('competing_full_source_years','unsupported_cross_code_network'),.N],
  applied_to_production=FALSE)
examples <- mapping[pre_name_date_kl_firm_id%in%c(133L,511L,2302163L,2359642L)]
stopifnot(examples[pre_name_date_kl_firm_id==2302163L,kl_firm_id]==133L,
  examples[pre_name_date_kl_firm_id==2359642L,kl_firm_id]==511L)
objects <- list(source_features=x,source_identity=raw,history=history,witnesses=w,
  witness_membership=rbindlist(support_ledgers,fill=TRUE),code_waiver_witnesses=waivers,
  candidate_pairs=pairs,network_members=members,network_decisions=checks,
  identity_crosswalk=mapping,example_mapping=examples,summary=summary)
for (name in names(objects)) saveRDS(objects[[name]],file.path(out,paste0(name,'.rds')),compress=FALSE)
write_json(summary,file.path(out,'summary.json'),pretty=TRUE,auto_unbox=TRUE)
stopifnot(identical(code_md5,tools::md5sum(codes)),identical(nav_md5,tools::md5sum(nav)))
saveRDS(list(passed=TRUE,code_md5=code_md5,input_md5=tools::md5sum(used),navigation_md5=nav_md5,
 artifact_md5=tools::md5sum(file.path(out,paste0(names(objects),'.rds')))),
 file.path(out,'screen_verified.rds'))
message('Continuity screen: ',summary$accepted_groups,' supported groups; ',
 summary$previous_analysis_histories-summary$proposed_analysis_histories,' fewer retained histories.')
