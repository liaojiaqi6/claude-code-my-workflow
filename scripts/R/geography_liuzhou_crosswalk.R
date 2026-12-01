# Former Liuzhou prefecture: county-to-2005-city crosswalk.
# Author: project research workflow / Codex; verified 2026-10-21.
# Inputs: historical six-digit county codes; no firm data or file writes.
# Sources and scope: quality_reports/geography_liuzhou_correction.md.

#' Return the verified mapping for the former prefecture 4522.
#' @return Data frame with original county code/name and harmonized county/city.
get_liuzhou_crosswalk <- function() {
  data.frame(
    region_6 = c("452201", "452223", "452224", "452225", "452226",
                 "452227", "452228", "452229", "452230", "452231"),
    county_original = c("合山市", "鹿寨县", "象州县", "武宣县", "来宾县",
                        "融安县", "三江侗族自治县", "融水苗族自治县",
                        "金秀瑶族自治县", "忻城县"),
    county_2005 = c("451381", "450223", "451322", "451323", "451302",
                    "450224", "450226", "450225", "451324", "451321"),
    city_2005 = c(4513L, 4502L, 4513L, 4513L, 4513L,
                  4502L, 4502L, 4502L, 4513L, 4513L),
    city_name_2005 = c("来宾市", "柳州市", "来宾市", "来宾市", "来宾市",
                       "柳州市", "柳州市", "柳州市", "来宾市", "来宾市"),
    stringsAsFactors = FALSE
  )
}

#' Harmonize the split prefecture without guessing unresolved county codes.
#' @param city Integer city vector, possibly already recoded by legacy code.
#' @param region_6 Original six-digit county codes; never overwritten.
#' @return Integer city vector with only former-4522 observations changed.
harmonize_liuzhou_city <- function(city, region_6) {
  stopifnot(length(city) == length(region_6))
  crosswalk <- get_liuzhou_crosswalk()
  affected <- which(substr(region_6, 1L, 4L) == "4522")
  index <- match(region_6[affected], crosswalk$region_6)
  if (anyNA(index)) {
    stop("Unresolved former-Liuzhou county codes: ",
         paste(unique(region_6[affected][is.na(index)]), collapse = ", "))
  }
  city[affected] <- crosswalk$city_2005[index]
  city
}

#' Check city-derived fields, including when reusing a prebuilt sample.
#' @param city Numeric harmonized city codes.
#' @param city_f Factor used by estimation.
#' @param matched_name City names stored after the target join.
#' @param expected_name Target-file city names in the same row order.
#' @return TRUE invisibly, or an error on any stale derived field.
assert_city_derivatives <- function(city, city_f, matched_name, expected_name) {
  stopifnot(is.factor(city_f),
            identical(as.character(city_f), as.character(city)),
            identical(as.character(matched_name), as.character(expected_name)))
  invisible(TRUE)
}
