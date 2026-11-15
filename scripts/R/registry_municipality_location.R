# Functions only: align municipality district labels across city/county columns.

#' Derive an explicit district without overriding contradictory source fields.
#' @param province,city,county Literal location strings from one name alias.
#' @return Data table with district, internal conflict and city-field district flags.
municipality_district <- function(province, city, county) {
  municipalities <- c('北京市', '天津市', '上海市', '重庆市')
  generic <- c('', '市辖区', '市辖县', '城区', '郊区', '矿区', '新区', '县',
               '东区', '西区', '市中区', '新市区', '南郊区', '北郊区',
               '西市区', '东市区', '直辖县级行政区划')
  observed <- function(x) !is.na(x) & nzchar(trimws(x))
  municipal <- !is.na(province) & province %in% municipalities
  city_upper <- !observed(city) | city %in% generic | city == province
  city_upper[is.na(city_upper)] <- FALSE
  city_district <- municipal & observed(city) & !city_upper &
    grepl('(区|县)$', city)
  city_district[is.na(city_district)] <- FALSE
  county_district <- municipal & observed(county) & !county %in% generic &
    county != province & grepl('(区|县)$', county)
  county_district[is.na(county_district)] <- FALSE
  county_other <- observed(county) & !county %in% generic & !county_district
  conflict <- municipal & ((!city_upper & !city_district) | county_other |
    (city_district & county_district & city != county))
  conflict[is.na(conflict)] <- TRUE
  district <- rep(NA_character_, length(province))
  district[municipal & !conflict & county_district] <-
    county[municipal & !conflict & county_district]
  use_city <- municipal & !conflict & city_district & !county_district
  district[use_city] <- city[use_city]
  data.table::data.table(district = district, internal_conflict = conflict,
                        district_in_city = city_district)
}

#' Require same municipality and same explicit district within the matched alias.
#' @param a_prov,a_city,a_county ASIF fields, tied to the matching name.
#' @param r_prov,r_city,r_county Registry fields, tied to the same matching name.
#' @return Evidence table; no municipality-only or cross-alias support inferred.
municipality_location_support <- function(a_prov, a_city, a_county,
                                          r_prov, r_city, r_county) {
  a <- municipality_district(a_prov, a_city, a_county)
  r <- municipality_district(r_prov, r_city, r_county)
  same <- !is.na(a_prov) & !is.na(r_prov) & a_prov == r_prov
  support <- same & !a$internal_conflict & !r$internal_conflict &
    !is.na(a$district) & !is.na(r$district) & a$district == r$district &
    (a$district_in_city | r$district_in_city)
  support[is.na(support)] <- FALSE
  data.table::data.table(municipality_supported = support,
    asif_district = a$district, registry_district = r$district,
    asif_location_conflict = a$internal_conflict,
    registry_location_conflict = r$internal_conflict)
}
