# Resolve immutable historical input names before/after archive adoption.
read_matching_config <- function(project_root='.') {
 jsonlite::read_json(file.path(project_root,'config/asif_card_reference.json'),simplifyVector=TRUE)
}
canonical_matching_path <- function(path, project_root='.') {
 path<-gsub('\\','/',path,fixed=TRUE)
 if(!grepl('^([A-Za-z]:/|/)',path))path<-file.path(project_root,path)
 suffix<-character()
 while(!file.exists(path)&&!dir.exists(path)) {
  parent<-dirname(path)
  if(identical(parent,path))stop('Cannot canonicalize path: ',path)
  suffix<-c(basename(path),suffix);path<-parent
 }
 path<-normalizePath(path,winslash='/',mustWork=TRUE)
 for(part in suffix) {
  if(part=='..')path<-dirname(path) else if(part!='.')path<-file.path(path,part)
  if(file.exists(path)||dir.exists(path))path<-normalizePath(path,winslash='/',mustWork=TRUE)
 }
 gsub('\\','/',path,fixed=TRUE)
}
matching_descendant <- function(path, parent, include_parent=TRUE) {
 path<-tolower(sub('/+$','',path));parent<-tolower(sub('/+$','',parent))
 (include_parent&&path==parent)||startsWith(path,paste0(parent,'/'))
}
matching_output_path <- function(path, config, project_root='.') {
 root<-normalizePath(project_root,winslash='/',mustWork=TRUE)
 out<-canonical_matching_path(path,root)
 allowed<-canonical_matching_path('output/asif_card_reproduction',root)
 stopifnot(!file.exists(out),!dir.exists(out),matching_descendant(out,root,FALSE),
  matching_descendant(out,allowed,FALSE))
 for(protected in c(config$card,config$stage1))stopifnot(!matching_descendant(out,
  canonical_matching_path(protected,root)))
 out
}
resolve_matching_path <- function(path, config, project_root='.') {
 root<-normalizePath(project_root,winslash='/',mustWork=TRUE)
 original<-canonical_matching_path(path,root)
 if(!matching_descendant(original,root,FALSE))stop('Nonproject dependency: ',path)
 key<-substring(original,nchar(root)+2L)
 mapped <- config$path_map[[key]]
 if(!is.null(mapped)) {
  target<-canonical_matching_path(mapped,root)
  if(!matching_descendant(target,root,FALSE))stop('Mapped path escaped project: ',path)
  if(file.exists(target)&&!dir.exists(target))return(target)
 }
 if(!file.exists(original)||dir.exists(original))stop('Unresolved historical dependency: ',path)
 original
}
load_matching_helpers <- function(project_root='.') {
 helpers <- c('asif_card_linkage.R','unique_registry_merge_helpers.R',
  'registry_duplicate_helpers.R','kl_card_rebuild_helpers.R',
  'registry_name_province_helpers.R','registry_municipality_location.R',
  'card_exact_name_helpers.R','card_temporal_helpers.R','guarded_card_helpers.R')
 for(f in helpers)source(file.path(project_root,'scripts/R',f),local=.GlobalEnv,encoding='UTF-8')
 invisible(helpers)
}
