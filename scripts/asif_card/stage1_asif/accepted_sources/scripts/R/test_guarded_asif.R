# Meaningful policy fixtures for the new guarded record forest.
suppressPackageStartupMessages({library(Rcpp);library(data.table);library(stringi)})
invisible(Sys.setlocale('LC_CTYPE','.UTF-8'))
source('scripts/R/guarded_identity_helpers.R',encoding='UTF-8')
sourceCpp('scripts/asif_kl_guarded_graph.cpp',cacheDir='output/asif_KL_guarded_20261109/cpp_cache')
run <- function(y,c=rep(0L,length(y)),fn=seq_along(y),sn=fn,fd=rep(200001L,length(y)),
                ph=rep(0L,length(y)),ad=ph,co=ph,cert=matrix(integer(),ncol=2),
                prior=matrix(integer(),ncol=2),g4=rep(0L,length(y))) {
  z<-function(x)as.integer(x)
  guarded_asif_match(z(y),z(c),z(fd),z(fn),z(sn),z(ph),z(ad),z(co),
    list(z(c),z(fn),z(sn),z(g4),z(ph)),z(cert[,1]),z(cert[,2]),z(seq_len(nrow(cert))),
    z(prior[,1]),z(prior[,2]),z(seq_len(nrow(prior))))
}
z<-run(c(2001,2002),fn=c(1,1),fd=c(199001,199902))
stopifnot(uniqueN(z$component)==1L,z$edges$stage==2L) # sole full name, date errors allowed
z<-run(c(2001,2002),c=c(1,2),fn=c(1,1));stopifnot(uniqueN(z$component)==2L)
z<-run(c(2001,2002,2003),c=c(1,0,2),fn=c(1,1,1))
stopifnot(uniqueN(z$component)==3L,z$component[2]==2L,
 any(z$held$reason_code==6L)) # equally supported unknown stays separate
z<-run(c(2001,2001,2002),fn=c(1,2,3),cert=rbind(c(1,3),c(2,3)))
stopifnot(uniqueN(z$component)==3L,all(z$certificate_status==2L))
z<-run(c(2001,2002),c=c(1,2),cert=matrix(c(1,2),ncol=2))
stopifnot(uniqueN(z$component)==1L,z$edges$stage==7L)
z<-run(c(2001,2002),fd=c(199001,199902),prior=matrix(c(1,2),ncol=2))
stopifnot(uniqueN(z$component)==1L,z$edges$stage==6L)
z<-run(c(2001,2002),c=c(1,2),prior=matrix(c(1,2),ncol=2))
stopifnot(uniqueN(z$component)==2L,z$approved_pair_status==3L)
for(bad in c(0L,NA_integer_,-1L,3L))
 stopifnot(inherits(try(run(c(2001,2002),cert=matrix(c(1L,bad),ncol=2)),silent=TRUE),'try-error'))
z<-run(c(2003,2002,2001),c=c(1,0,2),fn=c(1,1,1))
stopifnot(uniqueN(z$component)==3L,z$component[2]==2L)
z<-run(c(2001,2002),fn=c(1,2),sn=c(3,3),ph=c(1,1),co=c(1,1))
stopifnot(uniqueN(z$component)==1L,z$edges$stage==3L)
z<-run(c(2001,2002),fn=c(1,2),sn=c(1,2),ph=c(1,1),co=c(1,1),g4=c(1,1))
stopifnot(uniqueN(z$component)==2L) # telephone/legal tuple alone not identity
stopifnot(guarded_full_name('江苏红光化工厂（五三一五厂）')=='江苏红光化工厂(五三一五厂)',
 guarded_short_name('甲集团公司')!='甲',
 guarded_phone('12345678','010')=='',guarded_phone('69243911','')=='',
 guarded_phone('010-69243911','010')=='L:01069243911',
 guarded_address('某某工业园区')=='',guarded_address('北京市海淀区上地街道')=='',
 guarded_address('北京市海淀区上地街道中关村路12号')!='',
 guarded_full_name('甲）乙（有限公司')=='')
saveRDS(list(passed=TRUE,fixtures=13L,code_md5=tools::md5sum(c(
 'scripts/R/test_guarded_asif.R','scripts/asif_kl_guarded_graph.cpp',
 'scripts/R/guarded_identity_helpers.R'))),'output/asif_KL_guarded_20261109/fixtures_verified.rds')
message('Guarded graph and normalization policy fixtures passed.')
