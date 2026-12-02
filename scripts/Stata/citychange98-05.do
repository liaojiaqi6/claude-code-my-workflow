
*transfer city in 1998 to 2005

replace city =	1407 if city == 1424 //晋中地区
replace city =	1408 if city == 1427 //运城地区
replace city =	1409 if city == 1422 //忻州地区 
replace city =	1410 if city == 1426 //临汾地区
replace city =	1411 if city == 1423 //吕梁地区
replace city =	1505 if city == 1523 //哲里木盟改通辽市
replace city =	1506 if city == 1527 //伊克昭盟改鄂尔多斯市
replace city =	1507 if city == 1521 //呼伦贝尔
replace city =	1508 if city == 1528 //巴彦淖尔
replace city =	1509 if city == 1526 //乌兰察布
replace city =	2312 if city == 2323 //绥化地区
replace city =	3311 if city == 3325 //丽水地区
replace city =	3413 if city == 3422 //宿县地区
replace city =	3414 if city == 3426 //巢湖市
replace city =	3415 if city == 3424 //六安地区
replace city =	3417 if city == 3429 //池州地区
replace city =	3418 if city == 3425 //宣城地区
replace city =	3509 if city == 3522 //宁德地区
replace city =	3607 if city == 3621 //赣州地区
replace city =	3608 if city == 3624 //吉安地区
replace city =	3609 if city == 3622 //宜春地区
replace city =	3610 if city == 3625 //抚州地区
replace city =	3611 if city == 3623 //上饶地区
replace city =	3716 if city == 3723 //滨州地区
replace city =	3717 if city == 3729 //菏泽地区
replace city =	4115 if city == 4130 //信阳地区
replace city =	4116 if city == 4127 //周口地区
replace city =	4117 if city == 4128 //驻马店地区
replace city =	4212 if city == 4223 //咸宁地区
replace city =	4313 if city == 4325 //娄底地区
drop if city == 4523 //桂林地区并入桂林市
replace city =	4510 if city == 4526 //百色地区
replace city =	4511 if city == 4524 //贺州地区
replace city =	4512 if city == 4527 //河池地区
* Former Liuzhou prefecture split in 2002; preserve the original region_6.
* Verified crosswalk: scripts/R/geography_liuzhou_crosswalk.R
* Evidence: quality_reports/geography_liuzhou_correction.md
replace city = 4502 if inlist(region_6, "452223", "452227", "452228", "452229")
replace city = 4513 if inlist(region_6, "452201", "452224", "452225", ///
    "452226", "452230", "452231")
assert city != 4522
assert inlist(region_6, "452223", "452227", "452228", "452229") | ///
    inlist(region_6, "452201", "452224", "452225", "452226", "452230", "452231") ///
    if substr(region_6, 1, 4) == "4522"
replace city =	4514 if city == 4521 //南宁地区
replace city =	5114 if city == 5138 //眉山地区
replace city =	5116 if city == 5136 //广安地区
replace city =	5117 if city == 5130 //达川地区
replace city =	5118 if city == 5131 //雅安地区
replace city =	5119 if city == 5137 //巴中地区
replace city =	5120 if city == 5139 //资阳地区
replace city =	5204 if city == 5225 //安顺地区
drop if city == 5302 //东川市并入昆明市
replace city =	5305 if city == 5333 //保山地区
replace city =	5306 if city == 5321 //昭通地区
replace city =	5307 if city == 5332 //丽江地区
replace city =	5308 if city == 5327 //思茅地区
replace city =	5309 if city == 5335 //临沧地区
replace city =	6108 if city == 6127 //榆林地区
replace city =	6109 if city == 6124 //安康地区
replace city =	6110 if city == 6125 //商洛地区
replace city =	6206 if city == 6223 //武威地区
replace city =	6207 if city == 6222 //张掖地区
replace city =	6208 if city == 6227 //平凉地区
replace city =	6209 if city == 6221 //酒泉地区
replace city =	6210 if city == 6228 //庆阳地区
replace city =	6211 if city == 6224 //定西地区
replace city =	6212 if city == 6226 //陇南地区
replace city =	6403 if city == 6421 //银南地区改吴忠市
replace city =	6404 if city == 6422 //固原地区
replace city =	6405 if region_6 == "640321" | region_6 == "640322" | region_6 == "640421" //中卫市


***city without city code but has city name
replace city =	1100 if prov_name == "北京市"
replace city =	1200 if prov_name == "天津市"
replace city =	3100 if prov_name == "上海市"
replace city =	5000 if prov_name == "重庆市"
replace city =	1301 if city_name == "石家庄市"
replace city =	1302 if city_name == "唐山市"
replace city =	1303 if city_name == "秦皇岛市"
replace city =	1304 if city_name == "邯郸市"
replace city =	1401 if city_name == "太原市"
replace city =	1402 if city_name == "大同市"
replace city =	1403 if city_name == "阳泉市"
replace city =	1404 if city_name == "长治市"
replace city =	1501 if city_name == "呼和浩特市"
replace city =	1502 if city_name == "包头市"
replace city =	1503 if city_name == "乌海市"
replace city =	1504 if city_name == "赤峰市"
replace city =	1507 if city_name == "呼伦贝尔市"
replace city =	1507 if city_name == "呼伦贝尔盟"
replace city =	1508 if city_name == "巴彦淖尔市"
replace city =	1509 if city_name == "乌兰察布市"
replace city =	1522 if city_name == "兴安盟"
replace city =	1525 if city_name == "锡林郭勒盟"
replace city =	2101 if city_name == "沈阳市"
replace city =	2102 if city_name == "大连市"
replace city =	2103 if city_name == "鞍山市"
replace city =	2104 if city_name == "抚顺市"
replace city =	2201 if city_name == "长春市"
replace city =	2202 if city_name == "吉林市"
replace city =	2203 if city_name == "四平市"
replace city =	2204 if city_name == "辽源市"
replace city =	2205 if city_name == "通化市"
replace city =	2206 if city_name == "白山市"
replace city =	2207 if city_name == "松原市"
replace city =	2224 if city_name == "延边朝鲜族自治州"
replace city =	2301 if city_name == "哈尔滨市"
replace city =	2302 if city_name == "齐齐哈尔市"
replace city =	2303 if city_name == "鸡西市"
replace city =	2304 if city_name == "鹤岗市"
replace city =	3201 if city_name == "南京市"
replace city =	3202 if city_name == "无锡市"
replace city =	3203 if city_name == "徐州市"
replace city =	3204 if city_name == "常州市"
replace city =	3205 if city_name == "苏州市"
replace city =	3206 if city_name == "南通市"
replace city =	3207 if city_name == "连云港市"
replace city =	3208 if city_name == "淮阴市"
replace city =	3209 if city_name == "盐城市"
replace city =	3210 if city_name == "扬州市"
replace city =	3211 if city_name == "镇江市"
replace city =	3212 if city_name == "泰州市"
replace city =	3213 if city_name == "宿迁市"
replace city =	3301 if city_name == "杭州市"
replace city =	3302 if city_name == "宁波市"
replace city =	3303 if city_name == "温州市"
replace city =	3304 if city_name == "嘉兴市"
replace city =	3305 if city_name == "湖州市"
replace city =	3306 if city_name == "绍兴市"
replace city =	3307 if city_name == "金华市"
replace city =	3308 if city_name == "衢州市"
replace city =	3309 if city_name == "舟山市"
replace city =	3310 if city_name == "台州市"
replace city =	3311 if city_name == "丽水市"
replace city =	3401 if city_name == "合肥市"
replace city =	3402 if city_name == "芜湖市"
replace city =	3403 if city_name == "蚌埠市"
replace city =	3404 if city_name == "淮南市"
replace city =	3415 if city_name == "六安市"
replace city =	3416 if city_name == "亳州市"
replace city =	3417 if city_name == "池州市"
replace city =	3418 if city_name == "宣城市"
replace city =	3501 if city_name == "福州市"
replace city =	3502 if city_name == "厦门市"
replace city =	3503 if city_name == "莆田市"
replace city =	3504 if city_name == "三明市"
replace city =	3505 if city_name == "泉州市"
replace city =	3506 if city_name == "漳州市"
replace city =	3507 if city_name == "南平市"
replace city =	3508 if city_name == "龙岩市"
replace city =	3509 if city_name == "宁德市"
replace city =	3601 if city_name == "南昌市"
replace city =	3602 if city_name == "景德镇市"
replace city =	3603 if city_name == "萍乡市"
replace city =	3604 if city_name == "九江市"
replace city =	3701 if city_name == "济南市"
replace city =	3702 if city_name == "青岛市"
replace city =	3703 if city_name == "淄博市"
replace city =	3704 if city_name == "枣庄市"
replace city =	3715 if city_name == "聊城市"
replace city =	3716 if city_name == "滨州市"
replace city =	3717 if city_name == "菏泽市"
replace city =	4101 if city_name == "郑州市"
replace city =	4102 if city_name == "开封市"
replace city =	4103 if city_name == "洛阳市"
replace city =	4104 if city_name == "平顶山市"
replace city =	4108 if city_name == "焦作市"
replace city =	4115 if city_name == "信阳市"
replace city =	4116 if city_name == "周口市"
replace city =	4117 if city_name == "驻马店市"
replace city =	4201 if city_name == "武汉市"
replace city =	4202 if city_name == "黄石市"
replace city =	4203 if city_name == "十堰市"
replace city =	4228 if city_name == "恩施土家族苗族自治州"
replace city =	4301 if city_name == "长沙市"
replace city =	4302 if city_name == "株洲市"
replace city =	4303 if city_name == "湘潭市"
replace city =	4304 if city_name == "衡阳市"
replace city =	4331 if city_name == "湘西土家族苗族自治州"
replace city =	4401 if city_name == "广州市"
replace city =	4402 if city_name == "韶关市"
replace city =	4403 if city_name == "深圳市"
replace city =	4404 if city_name == "珠海市"
replace city =	4405 if city_name == "汕头市"
replace city =	4406 if city_name == "佛山市"
replace city =	4407 if city_name == "江门市"
replace city =	4408 if city_name == "湛江市"
replace city =	4409 if city_name == "茂名市"
replace city =	4412 if city_name == "肇庆市"
replace city =	4413 if city_name == "惠州市"
replace city =	4414 if city_name == "梅州市"
replace city =	4451 if city_name == "潮州市"
replace city =	4452 if city_name == "揭阳市"
replace city =	4453 if city_name == "云浮市"
replace city =	4501 if city_name == "南宁市"
replace city =	4502 if city_name == "柳州市"
replace city =	4503 if city_name == "桂林市"
replace city =	4504 if city_name == "梧州市"
replace city =	4601 if city_name == "海口市"
replace city =	4602 if city_name == "三亚市"
replace city =	5101 if city_name == "成都市"
replace city =	5103 if city_name == "自贡市"
replace city =	5104 if city_name == "攀枝花市"
replace city =	5132 if city_name == "阿坝藏族羌族自治州"
replace city =	5133 if city_name == "甘孜藏族自治州"
replace city =	5134 if city_name == "凉山彝族自治州"
replace city =	5201 if city_name == "贵阳市"
replace city =	5202 if city_name == "六盘水市"
replace city =	5203 if city_name == "遵义市"
replace city =	5204 if city_name == "安顺市"
replace city =	5223 if city_name == "黔西南布依族苗族自治州"
replace city =	5224 if city_name == "毕节地区"
replace city =	5226 if city_name == "黔东南苗族侗族自治州"
replace city =	5227 if city_name == "黔南布依族苗族自治州"
replace city =	5301 if city_name == "昆明市"
replace city =	5303 if city_name == "曲靖市"
replace city =	5304 if city_name == "玉溪市"
replace city =	5305 if city_name == "保山市"
replace city =	5306 if city_name == "昭通市"
replace city =	5307 if city_name == "丽江市"
replace city =	5308 if city_name == "普洱市"
replace city =	5309 if city_name == "临沧市"
replace city =	5309 if city_name == "临沧地区"
replace city =	5323 if city_name == "楚雄彝族自治州"
replace city =	5325 if city_name == "红河哈尼族彝族自治州"
replace city =	5326 if city_name == "文山壮族苗族自治州"
replace city =	5328 if city_name == "西双版纳傣族自治州"
replace city =	5329 if city_name == "大理白族自治州"
replace city =	5331 if city_name == "德宏傣族景颇族自治州"
replace city =	5333 if city_name == "怒江傈僳族自治州"
replace city =	6101 if city_name == "西安市"
replace city =	6102 if city_name == "铜川市"
replace city =	6103 if city_name == "宝鸡市"
replace city =	6104 if city_name == "咸阳市"
replace city =	6106 if city_name == "延安地区"
replace city =	6201 if city_name == "兰州市"
replace city =	6202 if city_name == "嘉峪关市"
replace city =	6203 if city_name == "金昌市"
replace city =	6204 if city_name == "白银市"
replace city =	6301 if city_name == "西宁市"
replace city =	6321 if city_name == "海东地区"
replace city =	6322 if city_name == "海北藏族自治州"
replace city =	6325 if city_name == "海南藏族自治州"
replace city =	6326 if city_name == "果洛藏族自治州"
replace city =	6328 if city_name == "海西蒙古族藏族自治州"
replace city =	6401 if city_name == "银川市"
replace city =	6402 if city_name == "石嘴山市"
replace city =	6403 if city_name == "吴忠市"
replace city =	6404 if city_name == "固原市"
replace city =	6405 if city_name == "中卫市"

* County assignments must survive all legacy name-based recodes above.
assert city == 4502 if inlist(region_6, "452223", "452227", "452228", "452229")
assert city == 4513 if inlist(region_6, "452201", "452224", "452225", ///
    "452226", "452230", "452231")

