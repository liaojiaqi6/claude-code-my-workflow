#=====================================================#
# 01_sample_prep.R
# Build analysis sample
# Inputs:  ${data}/ASIF0109.dta
#          ${data}/Target_11FYP.dta
#          ${data}/pollution.dta
# Output:  ${data}/analysis_sample.rds
#=====================================================#

cat("\n--- 01_sample_prep.R ---\n")
t0 <- proc.time()

# ---- Load ASIF ----
# zap_labels strips Stata value-label attributes → plain atomic types
dt <- as.data.table(zap_labels(read_dta(file.path(data, "ASIF0109.dta"))))

# ---- City code construction ----
dt[, city := as.integer(substr(region_6, 1, 4))]
dt[, prov  := as.integer(prov)]   # already in data

# Municipality sub-districts → municipality code
dt[city %in% c(1101L, 1102L), city := 1100L]
dt[city %in% c(1201L, 1202L), city := 1200L]
dt[city %in% c(3101L, 3102L), city := 3100L]
dt[city %in% c(5001L, 5002L, 5003L), city := 5000L]

# Drop prefecture-level cities without targets
dt <- dt[!city %in% c(4290L, 4690L)]

# ---- City harmonisation (citychange98-05) ----
# Code changes from old (pre-2005) codes to post-2005 unified codes
city_recode <- c(
  "1424" = 1407L, "1427" = 1408L, "1422" = 1409L, "1426" = 1410L,
  "1423" = 1411L, "1523" = 1505L, "1527" = 1506L, "1521" = 1507L,
  "1528" = 1508L, "1526" = 1509L, "2323" = 2312L, "3325" = 3311L,
  "3422" = 3413L, "3426" = 3414L, "3424" = 3415L, "3429" = 3417L,
  "3425" = 3418L, "3522" = 3509L, "3621" = 3607L, "3624" = 3608L,
  "3622" = 3609L, "3625" = 3610L, "3623" = 3611L, "3723" = 3716L,
  "3729" = 3717L, "4130" = 4115L, "4127" = 4116L, "4128" = 4117L,
  "4223" = 4212L, "4325" = 4313L, "4526" = 4510L, "4524" = 4511L,
  "4527" = 4512L, "4521" = 4514L, "5138" = 5114L,
  "5136" = 5116L, "5130" = 5117L, "5131" = 5118L, "5137" = 5119L,
  "5139" = 5120L, "5225" = 5204L, "5333" = 5305L, "5321" = 5306L,
  "5332" = 5307L, "5327" = 5308L, "5335" = 5309L, "6127" = 6108L,
  "6124" = 6109L, "6125" = 6110L, "6223" = 6206L, "6222" = 6207L,
  "6227" = 6208L, "6221" = 6209L, "6228" = 6210L, "6224" = 6211L,
  "6226" = 6212L, "6421" = 6403L, "6422" = 6404L
)
old_codes <- as.integer(names(city_recode))
for (i in seq_along(old_codes)) {
  dt[city == old_codes[i], city := city_recode[[i]]]
}
# Former Liuzhou prefecture split between Liuzhou and Laibin in 2002.
# A prefecture-wide recode (including 4522 -> 4513) is therefore incorrect.
source(file.path(dirname(data), "scripts", "R", "geography_liuzhou_crosswalk.R"),
       local = TRUE, encoding = "UTF-8")
dt[, city := harmonize_liuzhou_city(city, region_6)]
stopifnot(!any(dt$city == 4522L, na.rm = TRUE))
# Drop cities merged into others
dt <- dt[!city %in% c(4523L, 5302L)]

# City-name based recodes (for observations without numeric code)
if ("city_name" %in% names(dt)) {
  name_recode <- list(
    "石家庄市" = 1301L, "唐山市" = 1302L, "秦皇岛市" = 1303L, "邯郸市" = 1304L,
    "太原市" = 1401L,  "大同市" = 1402L,  "阳泉市" = 1403L,  "长治市" = 1404L,
    "呼和浩特市" = 1501L, "包头市" = 1502L, "乌海市" = 1503L, "赤峰市" = 1504L,
    "呼伦贝尔市" = 1507L, "呼伦贝尔盟" = 1507L,
    "巴彦淖尔市" = 1508L, "乌兰察布市" = 1509L,
    "沈阳市" = 2101L, "大连市" = 2102L, "鞍山市" = 2103L, "抚顺市" = 2104L,
    "长春市" = 2201L, "吉林市" = 2202L, "四平市" = 2203L, "辽源市" = 2204L,
    "通化市" = 2205L, "白山市" = 2206L, "松原市" = 2207L,
    "哈尔滨市" = 2301L, "齐齐哈尔市" = 2302L, "鸡西市" = 2303L, "鹤岗市" = 2304L,
    "南京市" = 3201L, "无锡市" = 3202L, "徐州市" = 3203L, "常州市" = 3204L,
    "苏州市" = 3205L, "南通市" = 3206L, "连云港市" = 3207L, "淮阴市" = 3208L,
    "盐城市" = 3209L, "扬州市" = 3210L, "镇江市" = 3211L, "泰州市" = 3212L,
    "宿迁市" = 3213L,
    "杭州市" = 3301L, "宁波市" = 3302L, "温州市" = 3303L, "嘉兴市" = 3304L,
    "湖州市" = 3305L, "绍兴市" = 3306L, "金华市" = 3307L, "衢州市" = 3308L,
    "舟山市" = 3309L, "台州市" = 3310L, "丽水市" = 3311L,
    "合肥市" = 3401L, "芜湖市" = 3402L, "蚌埠市" = 3403L, "淮南市" = 3404L,
    "六安市" = 3415L, "亳州市" = 3416L, "池州市" = 3417L, "宣城市" = 3418L,
    "福州市" = 3501L, "厦门市" = 3502L, "莆田市" = 3503L, "三明市" = 3504L,
    "泉州市" = 3505L, "漳州市" = 3506L, "南平市" = 3507L, "龙岩市" = 3508L,
    "宁德市" = 3509L,
    "南昌市" = 3601L, "景德镇市" = 3602L, "萍乡市" = 3603L, "九江市" = 3604L,
    "济南市" = 3701L, "青岛市" = 3702L, "淄博市" = 3703L, "枣庄市" = 3704L,
    "聊城市" = 3715L, "滨州市" = 3716L, "菏泽市" = 3717L,
    "郑州市" = 4101L, "开封市" = 4102L, "洛阳市" = 4103L, "平顶山市" = 4104L,
    "焦作市" = 4108L, "信阳市" = 4115L, "周口市" = 4116L, "驻马店市" = 4117L,
    "武汉市" = 4201L, "黄石市" = 4202L, "十堰市" = 4203L,
    "长沙市" = 4301L, "株洲市" = 4302L, "湘潭市" = 4303L, "衡阳市" = 4304L,
    "广州市" = 4401L, "韶关市" = 4402L, "深圳市" = 4403L, "珠海市" = 4404L,
    "汕头市" = 4405L, "佛山市" = 4406L, "江门市" = 4407L, "湛江市" = 4408L,
    "茂名市" = 4409L, "肇庆市" = 4412L, "惠州市" = 4413L, "梅州市" = 4414L,
    "潮州市" = 4451L, "揭阳市" = 4452L, "云浮市" = 4453L,
    "南宁市" = 4501L, "柳州市" = 4502L, "桂林市" = 4503L, "梧州市" = 4504L,
    "海口市" = 4601L, "三亚市" = 4602L,
    "成都市" = 5101L, "自贡市" = 5103L, "攀枝花市" = 5104L,
    "贵阳市" = 5201L, "六盘水市" = 5202L, "遵义市" = 5203L, "安顺市" = 5204L,
    "昆明市" = 5301L, "曲靖市" = 5303L, "玉溪市" = 5304L,
    "保山市" = 5305L, "昭通市" = 5306L, "丽江市" = 5307L,
    "普洱市" = 5308L, "临沧市" = 5309L, "临沧地区" = 5309L,
    "西安市" = 6101L, "铜川市" = 6102L, "宝鸡市" = 6103L, "咸阳市" = 6104L,
    "兰州市" = 6201L, "嘉峪关市" = 6202L, "金昌市" = 6203L, "白银市" = 6204L,
    "西宁市" = 6301L,
    "银川市" = 6401L, "石嘴山市" = 6402L, "吴忠市" = 6403L,
    "固原市" = 6404L, "中卫市" = 6405L
  )
  for (nm in names(name_recode)) {
    dt[city_name == nm & is.na(city), city := name_recode[[nm]]]
  }
}

# Special: 中卫市 via region_6 prefix
dt[region_6 %in% c("640321", "640322", "640421"), city := 6405L]

# Province-name based (for direct municipalities where city may be missing)
if ("prov_name" %in% names(dt)) {
  dt[prov_name == "北京市",  city := 1100L]
  dt[prov_name == "天津市",  city := 1200L]
  dt[prov_name == "上海市",  city := 3100L]
  dt[prov_name == "重庆市",  city := 5000L]
}

# ---- Merge treatment intensity (11th FYP city-level SO2/COD targets) ----
target <- as.data.table(zap_labels(read_dta(file.path(data, "Target_11FYP.dta"))))
stopifnot(!anyDuplicated(target$city))
dt <- merge(dt, target, by = "city", all = FALSE)
# Fail before saving if a city-target join crosses the recorded province.
stopifnot(!anyNA(dt$prov), all(dt$city %/% 100L == dt$prov))

# ---- Merge industry pollution classification ----
dt[, cic2 := as.integer(ind2)]
pollution <- as.data.table(zap_labels(read_dta(file.path(data, "pollution.dta"))))
pollution[, year := NULL]   # constant 2005 label — drop to avoid collision with ASIF year
dt <- merge(dt, pollution, by = "cic2", all = FALSE)

# ---- Post indicator ----
dt[, Post := as.integer(year > 2005)]

# ---- Treatment intensity ----
dt[, SO2Target := SO2_Target]
dt[, CODTarget := COD_Target]

# ---- Industry pollution type (data-driven from pollution.dta) ----
# SO2_emis_4 / COD_emis_4: quartile rank of total sectoral emissions in 2005
# Top quartile (==4) identifies heavy polluters targeted by the 11th FYP
# SO2 = {17,22,25,26,31,32,33}  (adds 17-textiles vs old hardcoded list)
# COD = {13,14,15,17,22,26,32}  (adds 32-ferrous metals; drops 27-pharma)
# Both = {17,22,26,32} — 4 industries vs old single-industry {26}
dt[, SO2      := as.integer(SO2_emis_4 == 4L)]
dt[, COD      := as.integer(COD_emis_4 == 4L)]
dt[, COD_only := as.integer(COD == 1L & SO2 == 0L)]
dt[, SO2_only := as.integer(SO2 == 1L & COD == 0L)]
dt[, both     := as.integer(COD == 1L & SO2 == 1L)]
cat(sprintf("Groups: SO2={%s}  COD={%s}  both={%s}  COD_only={%s}  SO2_only={%s}\n",
  paste(sort(unique(dt[SO2==1, cic2])), collapse=","),
  paste(sort(unique(dt[COD==1, cic2])), collapse=","),
  paste(sort(unique(dt[both==1, cic2])), collapse=","),
  paste(sort(unique(dt[COD_only==1, cic2])), collapse=","),
  paste(sort(unique(dt[SO2_only==1, cic2])), collapse=",")))

# ---- DDD treatment interactions ----
dt[, CODTarget_Post_both     := CODTarget * Post * both]
dt[, SO2Target_Post_both     := SO2Target * Post * both]
dt[, CODTarget_Post_COD_only := CODTarget * Post * COD_only]
dt[, SO2Target_Post_SO2_only := SO2Target * Post * SO2_only]

# ---- Year indicator dummies (x1=2001 … x9=2009) ----
years_seq <- 2001:2009
for (i in seq_along(years_seq)) {
  dt[[paste0("x", i)]] <- as.integer(dt$year == years_seq[i])
}

# ---- Event-time dummies for all four groups ----
make_event_dummies <- function(dt, tgt_var, grp_var, prefix) {
  # Reference: t = -1 (2005, x5). Set to zero.
  # x1=2001(pre5), x2=2002(pre4), x3=2003(pre3), x4=2004(pre2), x5=2005(pre1)
  # x6=2006(post1), x7=2007(post2), x8=2008(post3), x9=2009(post4)
  T <- dt[[tgt_var]]
  G <- dt[[grp_var]]
  dt[[paste0(prefix, "pre5")]]  <- T * dt$x1 * G
  dt[[paste0(prefix, "pre4")]]  <- T * dt$x2 * G
  dt[[paste0(prefix, "pre3")]]  <- T * dt$x3 * G
  dt[[paste0(prefix, "pre2")]]  <- T * dt$x4 * G
  dt[[paste0(prefix, "pre1")]]  <- 0  # reference period
  dt[[paste0(prefix, "post1")]] <- T * dt$x6 * G
  dt[[paste0(prefix, "post2")]] <- T * dt$x7 * G
  dt[[paste0(prefix, "post3")]] <- T * dt$x8 * G
  dt[[paste0(prefix, "post4")]] <- T * dt$x9 * G
  dt  # return modified copy
}

dt <- make_event_dummies(dt, "CODTarget", "both",     "COD_both")
dt <- make_event_dummies(dt, "SO2Target", "both",     "SO2_both")
dt <- make_event_dummies(dt, "CODTarget", "COD_only", "COD_only")
dt <- make_event_dummies(dt, "SO2Target", "SO2_only", "SO2_only")

# ---- Year centered at 2001 (for province-group linear trend controls) ----
dt[, year_c := year - 2001L]

# ---- Log outcomes ----
dt[, lnemp    := log(employment)]
dt[, lnoutput := log(routput)]
dt[, lnsales  := log(rsales)]
# rva and rprofit already constructed in clean_ASIF step

# ---- Factor variables for fixest ----
dt[, city_f  := factor(city)]
dt[, year_f  := factor(year)]
dt[, cic2_f  := factor(cic2)]
dt[, prov_f  := factor(prov)]

# ---- Save ----
# A validation runner may stage a rebuild without replacing the active sample.
if (!exists("sample_output_path", inherits = FALSE)) {
  sample_output_path <- file.path(data, "analysis_sample.rds")
}
saveRDS(dt, sample_output_path)
cat(sprintf("Saved analysis_sample.rds: %d obs, %d variables (%.1f s)\n",
            nrow(dt), ncol(dt), (proc.time() - t0)["elapsed"]))
