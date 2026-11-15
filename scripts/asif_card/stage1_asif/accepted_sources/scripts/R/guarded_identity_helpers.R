# Pure identity normalization for the guarded ASIF build; raw fields never change.

#' Normalize presentation without folding substantive names or Chinese numerals.
#' @param x Raw firm names or addresses.
#' @return Character keys; exact missing/sentinel labels become empty strings.
guarded_text <- function(x) {
  z <- stringi::stri_trans_toupper(stringi::stri_trans_nfkc(as.character(x)))
  z <- stringi::stri_replace_all_regex(z,'[\\s\\p{Z}\\u200B\\uFEFF]+','')
  z[is.na(z)|z%in%c('','无','暂无','未知','不详','未公开','暂未公开','未提供',
    'NULL','NONE','NA','N/A','.','-','--','***')] <- ''
  z
}

#' Preserve full legal words; malformed brackets do not create full-name keys.
#' @param x Original enterprise names.
#' @return Strict presentation-normalized complete names.
guarded_full_name <- function(x) {
  z <- guarded_text(x)
  valid <- nchar(z)>=4L & !grepl('^[0-9]+$',z)
  # Balanced parentheses are checked without deleting their contents.
  valid <- valid & stringi::stri_count_fixed(z,'(')==stringi::stri_count_fixed(z,')')
  bracketed <- unique(z[valid & grepl('[()]',z)])
  malformed <- bracketed[!vapply(strsplit(bracketed,'',fixed=TRUE),function(ch) {
    depth<-cumsum(as.integer(ch=='(')-as.integer(ch==')'))
    all(depth>=0L) && tail(depth,1L)==0L
  },logical(1))]
  valid <- valid & !z%in%malformed
  z[!valid] <- '';z
}

#' Generate a candidate short name without deleting branch/group text or numerals.
#' @param x Strict full-name keys.
#' @return Short candidate strings, never sufficient positive identity alone.
guarded_short_name <- function(x) {
  z <- x
  words <- c('回族自治区','壮族自治区','维吾尔自治区','自治区','有限责任',
    '股份有限','有限','责任','股份','公司','厂','省','市','区','县')
  for(w in words[order(nchar(words),decreasing=TRUE)])z <- gsub(w,'',z,fixed=TRUE)
  z <- gsub('[()]','',z);z[nchar(z)<2L]<-'';z
}

#' Read a qualified telephone, rejecting placeholders and multi-number strings.
#' @param number,area Raw telephone and area-code vectors.
#' @return Area-qualified landline or complete mobile key; empty when uncertain.
guarded_phone <- function(number,area) {
  z <- guarded_text(number);a <- guarded_text(area)
  z[grepl('[,，、;/；]|转|分机',z)] <- ''
  z <- gsub('[()‐‑‒–—−-]','',z,perl=TRUE)
  a <- gsub('[()‐‑‒–—−-]','',a,perl=TRUE)
  z[!grepl('^[0-9]+$',z)] <- ''
  a[!grepl('^0[0-9]{2,3}$',a)] <- ''
  mobile <- grepl('^1[3-9][0-9]{9}$',z)
  full <- startsWith(z,'0') & nchar(z)%in%10:12
  prefix <- ifelse(substr(z,1L,3L)%in%c('010','020','021','022','023','024',
    '025','027','028','029'),3L,4L)
  parsed <- ifelse(full,substr(z,1L,prefix),'')
  local <- z;local[full]<-substring(z[full],prefix[full]+1L)
  conflict <- full & a!='' & a!=parsed
  land <- nchar(local)%in%7:8 & !startsWith(local,'0') & !conflict
  bad <- grepl('^(.)\\1+$',local)|local%in%c('1234567','12345678','01234567',
    '0123456789','123456789','1234567890')
  qualified <- ifelse(full,parsed,a)
  out <- rep('',length(z))
  out[mobile & !bad] <- paste0('M:',z[mobile & !bad])
  take <- !mobile & land & !bad & qualified!=''
  out[take] <- paste0('L:',qualified[take],local[take]);out
}

#' Require detailed observed location text, not an administrative/park label alone.
#' @param x Original detailed address strings.
#' @return Specific address keys or empty strings.
guarded_address <- function(x) {
  z <- guarded_text(x)
  detail <- sub('^.*(?:街道(?:办事处)?|乡|镇|县|区|市|省|开发区|工业园区|园区)','',z,perl=TRUE)
  good <- nchar(z)>=6L & grepl('路|街|巷|弄|号|栋|幢|村|组|道|屯|社',detail) &
    nchar(detail)>=2L &
    !grepl('^[0-9]+$',z) & !grepl('^(.)\\1+$',z)
  z[!good] <- '';z
}

#' Normalize registry numbers without losing leading zeros.
#' @param x Source registration identifiers.
#' @return Admissible government registration keys; others empty.
guarded_registration <- function(x) {
  z <- guarded_text(x)
  good <- valid_reg_code(z) & !z%in%c('1234567890123','123456789012345',
    '123456789012345678','012345678901234','0123456789012')
  z[!good] <- '';z
}

#' Integer-code nonempty exact values without inventing missing-category matches.
#' @param x Character/integer vector; empty, missing and numeric zero mean unknown.
#' @return Positive integer IDs, with zero for unknown.
guarded_factor <- function(x) {
  ok <- !is.na(x)&as.character(x)!=''&as.character(x)!='0'
  out <- integer(length(x));out[ok] <- match(x[ok],unique(x[ok]));out
}

#' Map explicit province labels to stable two-digit source identifiers.
#' @param x Registry province strings, not city/district strings.
#' @return Two-digit codes or empty strings; no guessed province assignment.
guarded_province <- function(x) {
  z <- guarded_text(x)
  for(w in c('维吾尔自治区','壮族自治区','回族自治区','自治区','省','市'))
    z <- gsub(w,'',z,fixed=TRUE)
  names <- c('北京','天津','河北','山西','内蒙古','辽宁','吉林','黑龙江',
    '上海','江苏','浙江','安徽','福建','江西','山东','河南','湖北','湖南',
    '广东','广西','海南','重庆','四川','贵州','云南','西藏','陕西','甘肃',
    '青海','宁夏','新疆')
  codes <- c('11','12','13','14','15','21','22','23','31','32','33','34','35','36',
    '37','41','42','43','44','45','46','50','51','52','53','54','61','62','63','64','65')
  out <- codes[match(z,names)];out[is.na(out)]<-'';out
}
