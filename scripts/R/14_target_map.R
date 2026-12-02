#=====================================================#
# 14_target_map.R
# Maps: Province-level and city-level distribution of
#       11th FYP SO2 and COD reduction targets
# Input:  ${data}/Target_11FYP.dta
#         ${data}/external/gadm_chn_shp/gadm41_CHN_1.shp
#         ${data}/external/gadm_chn_shp/gadm41_CHN_2.shp
#         Natural Earth 10m rivers (via rnaturalearth)
# Output: ${figures}/map_targets_11FYP_province.png
#         ${figures}/map_targets_11FYP_city.png
#=====================================================#

cat("\n--- 14_target_map.R ---\n")

library(haven)
library(data.table)
library(sf)
library(ggplot2)
library(patchwork)
library(rnaturalearth)

# ---- Paths ----
launcher <- grep("^--file=", commandArgs(), value = TRUE)
root <- if (length(launcher) == 1L && basename(sub("^--file=", "", launcher)) == "14_target_map.R") {
  normalizePath(file.path(dirname(sub("^--file=", "", launcher)), "..", ".."), winslash = "/", mustWork = TRUE)
} else {
  normalizePath(".", winslash = "/", mustWork = TRUE)
}
stopifnot(file.exists(file.path(root, "scripts", "R", "14_target_map.R")))
data    <- file.path(root, "Data")
figures <- file.path(root, "Figures")
dir.create(figures, recursive = TRUE, showWarnings = FALSE)

# ---- Palette (from r-code-conventions) ----
primary_blue  <- "#1a4f8a"
secondary_red <- "#c0392b"
dark_gray     <- "#2c3e50"

# ---- Load major rivers (for COD maps) ----
rivers_all <- ne_download(scale = 10, type = "rivers_lake_centerlines",
                          category = "physical", returnclass = "sf")
china_bb <- st_bbox(c(xmin = 73, ymin = 18, xmax = 135, ymax = 54), crs = 4326)
rivers_china <- st_crop(rivers_all, china_bb)
major_names <- c("Yangtze", "Chang Jiang", "Huang", "Huai", "Hai",
                 "Xi", "Liao", "Songhua", "Nen", "Gan", "Xiang",
                 "Han", "Wu", "Yuan", "Zi", "Min", "Jialing",
                 "Tuo", "You", "Hongshui", "Bei", "Dong",
                 "Fen", "Wei", "Luan", "Fuchun", "Qin",
                 "Jinsha", "Yalong", "Dadu", "Tongtian")
rivers_major <- rivers_china[rivers_china$name %in% major_names & !is.na(rivers_china$name), ]
cat("Major river segments loaded:", nrow(rivers_major), "\n")

# ---- Load targets ----
target <- as.data.table(zap_labels(read_dta(file.path(data, "Target_11FYP.dta"))))
target[, prov_code := as.integer(substr(as.character(city), 1, 2))]

# ---- Shared color scale limits (computed once, used by both maps) ----
so2_range <- c(-10, 35)
cod_range <- c(0, 30)
so2_mid   <- median(target$SO2_Target, na.rm = TRUE)
cod_mid   <- median(target$COD_Target, na.rm = TRUE)

# ---- Custom theme for maps ----
theme_map <- function(base_size = 11) {
  theme_void(base_size = base_size) +
    theme(
      plot.title    = element_text(face = "bold", color = dark_gray, size = base_size + 2, hjust = 0.5),
      plot.subtitle = element_text(color = dark_gray, size = base_size - 1, hjust = 0.5),
      legend.position = "bottom",
      legend.title  = element_text(color = dark_gray, size = base_size - 1),
      legend.text   = element_text(color = dark_gray, size = base_size - 2),
      legend.key.width  = unit(1.5, "cm"),
      legend.key.height = unit(0.3, "cm"),
      plot.margin = margin(5, 5, 5, 5)
    )
}

# Reusable scale constructors so province and city maps share identical scales
scale_so2 <- function() {
  scale_fill_gradient2(
    low = "#2166ac", mid = "#f7f7f7", high = secondary_red,
    midpoint = so2_mid, na.value = "#e0e0e0",
    name = "Reduction target (%)",
    breaks = seq(-10, 30, 10), limits = so2_range, oob = scales::squish
  )
}
scale_cod <- function() {
  scale_fill_gradient2(
    low = "#2166ac", mid = "#f7f7f7", high = primary_blue,
    midpoint = cod_mid, na.value = "#e0e0e0",
    name = "Reduction target (%)",
    breaks = seq(0, 30, 5), limits = cod_range, oob = scales::squish
  )
}

# ======================================================================
# PART 1: Province-level map
# ======================================================================

prov_targets <- target[, .(
  SO2_mean = mean(SO2_Target, na.rm = TRUE),
  COD_mean = mean(COD_Target, na.rm = TRUE),
  n_cities = .N
), by = prov_code]

prov_xwalk <- data.table(
  prov_code = c(11L, 12L, 13L, 14L, 15L, 21L, 22L, 23L,
                31L, 32L, 33L, 34L, 35L, 36L, 37L,
                41L, 42L, 43L, 44L, 45L, 46L,
                50L, 51L, 52L, 53L, 54L,
                61L, 62L, 63L, 64L, 65L),
  NAME_1    = c("Beijing", "Tianjin", "Hebei", "Shanxi", "Nei Mongol",
                "Liaoning", "Jilin", "Heilongjiang",
                "Shanghai", "Jiangsu", "Zhejiang", "Anhui", "Fujian", "Jiangxi", "Shandong",
                "Henan", "Hubei", "Hunan", "Guangdong", "Guangxi", "Hainan",
                "Chongqing", "Sichuan", "Guizhou", "Yunnan", "Xizang",
                "Shaanxi", "Gansu", "Qinghai", "Ningxia", "Xinjiang")
)
prov_targets <- merge(prov_targets, prov_xwalk, by = "prov_code", all.x = TRUE)

china_prov <- st_read(file.path(data, "external/gadm_chn_shp/gadm41_CHN_1.shp"), quiet = TRUE)
china_prov <- china_prov[!china_prov$NAME_1 %in% c("Paracel Islands", "Spratly Islands"), ]
china_prov_dt <- merge(china_prov, prov_targets, by = "NAME_1", all.x = TRUE)

p_prov_so2 <- ggplot(china_prov_dt) +
  geom_sf(aes(fill = SO2_mean), color = "white", linewidth = 0.2) +
  scale_so2() +
  labs(title = expression(bold("SO"[2]*" Reduction Targets")),
       subtitle = "Province average") +
  theme_map() +
  guides(fill = guide_colorbar(title.position = "top", title.hjust = 0.5))

p_prov_cod <- ggplot(china_prov_dt) +
  geom_sf(aes(fill = COD_mean), color = "white", linewidth = 0.2) +
  geom_sf(data = rivers_major, color = "#4a90d9", linewidth = 0.4, alpha = 0.7) +
  scale_cod() +
  labs(title = "COD Reduction Targets",
       subtitle = "Province average") +
  theme_map() +
  guides(fill = guide_colorbar(title.position = "top", title.hjust = 0.5))

p_prov <- p_prov_so2 + p_prov_cod +
  plot_annotation(
    title = "Province-Level Pollution Reduction Targets",
    subtitle = "11th Five-Year Plan (2006–2010), city targets averaged to province",
    theme = theme(
      plot.title    = element_text(face = "bold", color = dark_gray, size = 14, hjust = 0.5),
      plot.subtitle = element_text(color = dark_gray, size = 10, hjust = 0.5)
    )
  )

outfile_prov <- file.path(figures, "map_targets_11FYP_province.png")
ggsave(outfile_prov, p_prov, width = 14, height = 7, dpi = 300, bg = "white")
cat("Saved:", outfile_prov, "\n")

# ======================================================================
# PART 2: City-level map
# ======================================================================

china_city <- st_read(file.path(data, "external/gadm_chn_shp/gadm41_CHN_2.shp"), quiet = TRUE)

# Clean GADM NL_NAME_2: take simplified Chinese (after |) or the whole string
china_city$city_name_clean <- ifelse(
  grepl("\\|", china_city$NL_NAME_2),
  sub("^.*\\|", "", china_city$NL_NAME_2),
  china_city$NL_NAME_2
)

# For municipalities, GADM stores "北京" not "北京市" — add 市 suffix
muni_rows <- china_city$NAME_1 %in% c("Beijing", "Tianjin", "Shanghai", "Chongqing") &
             !grepl("市$", china_city$city_name_clean)
china_city$city_name_clean[muni_rows] <- paste0(china_city$city_name_clean[muni_rows], "市")

# Manual fixes for remaining mismatches
china_city$city_name_clean[china_city$city_name_clean == "运城县"]   <- "运城市"
china_city$city_name_clean[china_city$city_name_clean == "滨州"]     <- "滨州市"
china_city$city_name_clean[china_city$city_name_clean == "营口"]     <- "营口市"
china_city$city_name_clean[china_city$city_name_clean == "巴音郭愣蒙古自治州"] <- "巴音郭楞蒙古自治州"

# Merge targets
china_city_dt <- merge(china_city, target[, .(city_name, SO2_Target, COD_Target)],
                       by.x = "city_name_clean", by.y = "city_name", all.x = TRUE)

cat("City-level merge: ", sum(!is.na(china_city_dt$SO2_Target)), "of",
    nrow(china_city_dt), "polygons matched\n")

# Remove disputed islands
china_city_dt <- china_city_dt[!china_city_dt$NAME_1 %in% c("Paracel Islands", "Spratly Islands"), ]

p_city_so2 <- ggplot(china_city_dt) +
  geom_sf(aes(fill = SO2_Target), color = "gray70", linewidth = 0.05) +
  scale_so2() +
  labs(title = expression(bold("SO"[2]*" Reduction Targets")),
       subtitle = "City level") +
  theme_map() +
  guides(fill = guide_colorbar(title.position = "top", title.hjust = 0.5))

p_city_cod <- ggplot(china_city_dt) +
  geom_sf(aes(fill = COD_Target), color = "gray70", linewidth = 0.05) +
  geom_sf(data = rivers_major, color = "#4a90d9", linewidth = 0.4, alpha = 0.7) +
  scale_cod() +
  labs(title = "COD Reduction Targets",
       subtitle = "City level") +
  theme_map() +
  guides(fill = guide_colorbar(title.position = "top", title.hjust = 0.5))

p_city <- p_city_so2 + p_city_cod +
  plot_annotation(
    title = "City-Level Pollution Reduction Targets",
    subtitle = "11th Five-Year Plan (2006–2010), prefecture-level city targets",
    theme = theme(
      plot.title    = element_text(face = "bold", color = dark_gray, size = 14, hjust = 0.5),
      plot.subtitle = element_text(color = dark_gray, size = 10, hjust = 0.5)
    )
  )

outfile_city <- file.path(figures, "map_targets_11FYP_city.png")
ggsave(outfile_city, p_city, width = 14, height = 7, dpi = 300, bg = "white")
cat("Saved:", outfile_city, "\n")
