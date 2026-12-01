# ERA5 ventilation at the cities in the 11th FYP target register
# Purpose: Calculate pre-policy instruments and city-month and city-year VC.
# Inputs: Monthly ERA5 si10 and blh, historical target roster, city point crosswalk.
# Run from project root. One optional argument names a new results directory.
library(data.table)
library(terra)
library(haven)
library(digest)

source_dir <- "Data/ERA5 monthly NC 2000-2011"
target_file <- "Data/Target_11FYP.dta"
work_dir <- "output/era5_ventilation_20261201"
point_file <- file.path(work_dir, "geography", "city_points.csv")
instrument_windows <- list("2000_2004" = 2000:2004, "2000_2005" = 2000:2005)

# Distances to all grid centers, including coastal water cells. Ties at
# sub-millimetre precision are resolved by row-major cell number.
match_grid <- function(points, layer) {
  cells <- seq_len(ncell(layer))
  xy <- xyFromCell(layer, cells)
  rad <- pi / 180
  glat <- xy[, 2L] * rad
  glon <- xy[, 1L] * rad
  grid_cos <- cos(glat)
  earth_km <- 6371.0088
  rbindlist(lapply(seq_len(nrow(points)), function(i) {
    lat <- points$latitude[i] * rad
    lon <- points$longitude[i] * rad
    a <- sin((glat - lat) / 2)^2 + cos(lat) * grid_cos * sin((glon - lon) / 2)^2
    km <- 2 * earth_km * asin(sqrt(pmin(1, pmax(0, a))))
    ids <- head(order(round(km, 7), cells), 4L)
    data.table(city = points$city[i], grid_rank = seq_along(ids),
               grid_cell = ids, grid_longitude = xy[ids, 1L],
               grid_latitude = xy[ids, 2L], distance_km = km[ids], weight = 0.25)
  }))
}

build_ventilation <- function(result_dir) {
  if (file.exists(result_dir)) stop("Output path already exists. Supply a fresh directory to rerun.")
  nc_file <- list.files(source_dir, pattern = "\\.nc$", full.names = TRUE)
  stopifnot(length(nc_file) == 1L)
  input_paths <- c(nc_file, target_file, point_file, "scripts/R/era5_city_ventilation.R")
  inputs <- data.table(path = input_paths, sha256 = vapply(input_paths, function(path) {
    digest(readBin(path, "raw", n = file.size(path)), algo = "sha256", serialize = FALSE)
  }, character(1), USE.NAMES = FALSE))
  roster <- as.data.table(read_dta(target_file))[, .(city = as.integer(city), city_name)]
  points <- fread(point_file, encoding = "UTF-8", na.strings = c("", "NA"))
  stopifnot(all(c("city", "latitude", "longitude", "source_ref") %in% names(points)),
            !anyNA(roster$city), !anyDuplicated(roster$city),
            !anyNA(points$city), !anyDuplicated(points$city),
            setequal(points$city, roster$city), nrow(points) > 0L,
            all(is.finite(points$latitude)), all(is.finite(points$longitude)),
            !anyNA(points$source_ref), all(nzchar(points$source_ref)))
  if ("city_name" %in% names(points)) {
    stopifnot(identical(as.character(roster$city_name),
                        as.character(points$city_name[match(roster$city, points$city)])))
  }
  setorder(points, city)

  speed <- rast(nc_file, subds = "si10")
  height <- rast(nc_file, subds = "blh")
  dates <- as.Date(time(speed), tz = "UTC")
  expected_dates <- seq(as.Date("2000-01-01"), as.Date("2011-12-01"), by = "month")
  stopifnot(compareGeom(speed, height, stopOnError = FALSE),
            identical(dates, as.Date(time(height), tz = "UTC")),
            identical(dates, expected_dates), all(res(speed) == 0.25),
            is.lonlat(speed), all(units(speed) == "m s**-1"), all(units(height) == "m"),
            all(between(points$longitude, xmin(speed), xmax(speed))),
            all(between(points$latitude, ymin(speed), ymax(speed))))
  grid <- match_grid(points, speed[[1L]])
  stopifnot(all(grid[, .(n = uniqueN(grid_cell), w = sum(weight)), by = city][, n == 4L & w == 1]))
  cell_ids <- unique(grid$grid_cell)
  # Read each compressed field in one pass; immediately retain only selected rows.
  wind <- values(speed, mat = TRUE)[cell_ids, , drop = FALSE]
  blh <- values(height, mat = TRUE)[cell_ids, , drop = FALSE]
  stopifnot(all(is.finite(wind) & wind >= 0), all(is.finite(blh) & blh >= 0))
  products <- wind * blh
  rows <- split(match(grid$grid_cell, cell_ids), grid$city)
  monthly <- rbindlist(lapply(names(rows), function(city_id) {
    idx <- rows[[city_id]]
    data.table(city = as.integer(city_id), date = dates, year = as.integer(format(dates, "%Y")),
               wind10_ms = colMeans(wind[idx, , drop = FALSE]),
               blh_m = colMeans(blh[idx, , drop = FALSE]),
               vc_m2s = colMeans(products[idx, , drop = FALSE]))
  }))
  setorder(monthly, city, date)
  annual <- monthly[, .(months = .N, vc_m2s = mean(vc_m2s)), by = .(city, year)]
  stopifnot(nrow(monthly) == nrow(points) * length(dates), all(annual$months == 12L),
            !anyDuplicated(monthly[, .(city, date)]), !anyDuplicated(annual[, .(city, year)]))
  pre <- merge(roster, points[, .(city, latitude, longitude)], by = "city", all.x = TRUE)
  for (tag in names(instrument_windows)) {
    window <- instrument_windows[[tag]]
    m <- monthly[year %in% window, .(value = mean(vc_m2s), n = .N), by = city]
    stopifnot(all(m$n == 12L * length(window)), all(m$value > 0))
    value <- m$value[match(pre$city, m$city)]
    set(pre, j = paste0("vc_", tag), value = value)
    set(pre, j = paste0("ln_vc_", tag), value = log(value))
  }
  setorder(pre, city)
  # Publish the complete bundle with a single same-filesystem directory rename.
  parent <- dirname(result_dir)
  dir.create(parent, showWarnings = FALSE, recursive = TRUE)
  stage <- tempfile(pattern = ".vc_build_", tmpdir = parent)
  if (!dir.create(stage)) stop("Could not create staging directory.")
  fwrite(pre, file.path(stage, "city_ventilation_prepolicy.csv"), bom = TRUE)
  dta <- copy(pre)
  for (tag in names(instrument_windows)) {
    attr(dta[[paste0("vc_", tag)]], "label") <- paste("Mean monthly ventilation, m2/s,", gsub("_", "-", tag))
    attr(dta[[paste0("ln_vc_", tag)]], "label") <- paste("Natural log of mean ventilation,", gsub("_", "-", tag))
  }
  write_dta(dta, file.path(stage, "city_ventilation_prepolicy.dta"), version = 14)
  fwrite(monthly, file.path(stage, "city_ventilation_monthly.csv"))
  fwrite(annual, file.path(stage, "city_ventilation_annual.csv"))
  fwrite(grid, file.path(stage, "city_grid_cells.csv"))
  fwrite(inputs, file.path(stage, "input_sha256.csv"))
  saveRDS(list(prepolicy = pre, annual = annual, monthly = monthly, grid = grid, inputs = inputs),
          file.path(stage, "city_ventilation.rds"))
  check <- read_dta(file.path(stage, "city_ventilation_prepolicy.dta"))
  stopifnot(identical(names(check), names(pre)),
            identical(as.character(check$city_name), as.character(pre$city_name)))
  for (field in setdiff(names(pre), "city_name")) {
    stopifnot(identical(as.numeric(check[[field]]), as.numeric(pre[[field]])))
  }
  if (!file.rename(stage, result_dir)) stop("Could not publish staged results at ", result_dir)
  message("City points ", nrow(points), "/", nrow(roster), ", city-months ", nrow(monthly),
          ", city-years ", nrow(annual), ". Primary VC summary (m2/s):")
  print(summary(pre$vc_2000_2004))
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) > 1L) stop("Pass at most one argument (a fresh results directory).")
build_ventilation(if (length(args)) args[[1L]] else file.path(work_dir, "data"))
