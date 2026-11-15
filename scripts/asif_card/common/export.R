# One Stata exporter, preserving the accepted missing/string conventions.
write_matching_export <- function(z, path) {
 z<-data.table::copy(z)
 data.table::setnames(z,'firm_id','kl_firm_id',skip_absent=TRUE)
 stopifnot(ncol(z)<2048L,all(nchar(names(z),type='bytes')<=32L),!file.exists(path))
 for(v in names(z)) {
  if(is.logical(z[[v]]))data.table::set(z,j=v,value=as.integer(z[[v]]))
  if(is.character(z[[v]])) {
   a<-enc2utf8(as.character(z[[v]]));a[is.na(a)]<-''
   data.table::set(z,j=v,value=sub(' +$','',a))
  }
 }
 haven::write_dta(z,path,version=14L,strl_threshold=2045L)
 b<-data.table::as.data.table(haven::read_dta(path))
 stopifnot(nrow(z)==nrow(b),identical(names(z),names(b)))
 for(v in names(z)) {
  if(is.character(z[[v]]))stopifnot(identical(as.character(z[[v]]),as.character(b[[v]])))
  else stopifnot(identical(as.numeric(z[[v]]),as.numeric(b[[v]])))
 }
 data.table::data.table(file=path,rows=nrow(z),columns=ncol(z),md5=unname(tools::md5sum(path)))
}
