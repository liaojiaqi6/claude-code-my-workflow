# Guarded linkage keys retain the established nine-character auxiliary policy.
# A USCC body substitutes for its full code only with its own valid checksum.
guarded_card_org <- function(x) {
 z<-validated_registry_org(stringi::stri_trans_nfkc(as.character(x)))
 body<-substr(z,9L,17L)
 take<-valid_uscc_code(z)&valid_org_code(body)
 z[take]<-body[take];z
}
