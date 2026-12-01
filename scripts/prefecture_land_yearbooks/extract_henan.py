"""Build the Henan grant series from transcriptions of the indicated yearbook pages.

Each block follows its printed table order. The first observation is the provincial
total. The following records are the 17 prefectures and the directly administered
county-level city of Jiyuan. Rows contain grant count, hectares and the printed
amount, in nominal 10,000 yuan through 2008 and 100 million yuan from 2009.
"""
import csv
from decimal import Decimal
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "output/prefecture_land_yearbooks/henan"
LINK = "https://xcoss.henan.gov.cn/typtfile/"
NAMES = "全省 郑州市 开封市 洛阳市 平顶山市 安阳市 鹤壁市 新乡市 焦作市 濮阳市 许昌市 漯河市 三门峡市 南阳市 商丘市 信阳市 周口市 驻马店市 济源市".split()
CODES = [""] + list(range(4101, 4118)) + [""]

# Data year: printed table number, PDF page, printed page, amount label,
# official file path, transcription. One row per line.
TABLES = {
    2001: ("19-2", 622, 585, "出让收入", "20250915/6729f00fffa74ca4bfc2be1fd165d706.pdf", """
3559 2083.01 184172.34
635 900.84 71321.06
38 62.69 10225.12
189 274.62 17546.36
57 43.15 3520.41
60 57.13 15291.41
71 72.29 8383.59
141 91.21 9008.19
49 47.62 4078.98
123 47.04 4059.33
40 24.13 2121.14
22 21.84 2040.89
53 58.08 3036.34
779 57.20 6560.51
66 10.52 806.21
676 73.72 4722.23
356 151.71 19028.84
192 50.22 2206.13
12 39.00 215.60
"""),
    2002: ("20-2", 644, 607, "出让收入", "20250915/1540ffdccbbd44db8648083260bc0f00.pdf", """
3547 3349.53 358202
835 1331.62 100385
39 65.45 7637
239 179.31 27889
73 56.44 16938
105 71.63 35607
58 82.68 9196
229 130.75 9599
61 59.80 9883
275 502.42 17762
92 111.93 15050
14 25.54 3239
54 21.56 1115
243 106.96 20712
163 94.72 15118
498 68.80 20561
287 273.67 34933
266 143.07 11095
16 23.18 1483
"""),
    2003: ("20-2", 637, 601, "出让收入", "20250915/b3b841c60c3640d8ac6b3e081b16837a.pdf", """
3306 4828 774422
352 757 129387
62 87 38652
156 573 97069
85 51 14429
96 130 38012
25 34 5749
227 1215 78437
133 349 63998
74 130 35004
148 233 54525
72 117 17874
83 174 13030
429 157 64014
112 82 10638
593 105 39159
511 393 45793
134 92 20768
14 149 7886
"""),
    2004: ("20-3", 599, 564, "出让收入", "20250915/8b875a33ab354cab83345d6fc8453afc.pdf", """
3449 6198 1213658
476 1405 333188
119 255 81684
288 995 129048
149 96 32244
101 241 72876
63 83 12701
248 437 97292
83 155 24894
50 161 46462
238 254 42955
92 227 42705
135 248 25453
322 204 49015
113 375 62495
352 200 53547
287 476 58728
300 193 35035
33 193 13336
"""),
    2005: ("6-31", 190, 155, "出让收入", "20250915/d17d27d3aa4843b38e2e4b86c0b92f6e.pdf", """
2711 4503.20 1281016.66
351 914.31 392935.62
97 269.28 52889.43
175 432.29 153009.44
72 117.68 23905.45
151 436.87 126650.03
111 168.60 27657.61
169 337.80 58567.21
83 206.39 31003.20
19 28.22 9461.78
110 239.45 81881.54
57 150.01 45179.21
114 83.92 26594.36
261 198.75 44928.46
159 187.81 43101.71
347 207.20 63026.48
126 192.57 48569.20
274 208.27 35119.10
35 123.78 16536.83
"""),
    2006: ("6-24", 213, 175, "出让收入", "20250915/766cea51e52c46e2bf0e26346706d1a9.pdf", """
3251 7047 2055289
448 1413 503316
76 180 58649
221 472 278370
137 201 67875
170 412 102245
95 237 58792
356 534 119603
127 389 92921
35 83 32700
170 428 100064
58 66 16093
105 280 68377
152 198 69667
138 400 98544
319 625 178788
216 668 128437
360 275 58443
68 187 22406
"""),
    2007: ("6-25", 216, 177, "出让收入", "20250915/acb6c112458e4a3a8e79129f69fd0f3f.pdf", """
3190 8207 2388401
510 1318 559123
98 249 106249
254 969 174658
141 343 73343
170 550 147355
84 295 86149
193 686 155012
108 408 94755
115 171 74513
74 119 51041
69 186 57491
102 213 53760
170 438 120789
184 363 96376
339 502 151885
230 706 186923
335 679 188026
14 13 10953
"""),
    2008: ("6-31", 239, 200, "出让收入", "20250915/e1ee6a8375e64a1fb62192fad5cde14b.pdf", """
2722 7255 3355488
395 1139 1291658
70 400 228448
190 589 219416
133 248 68535
63 418 149432
74 281 56002
133 643 173525
109 462 117071
77 224 61795
134 240 122555
97 181 44145
149 340 80350
144 264 88229
144 376 129967
200 398 216054
196 630 221341
391 292 67510
23 132 19455
"""),
    2009: ("6-36", 255, 214, "出让收入", "20260413/4b45233ccf6a4115aa9f203d3e184558.pdf", """
3717 7720 347.68
346 1070 122.47
125 300 14.83
178 598 15.04
142 324 13.04
178 396 17.16
516 304 8.36
231 549 10.68
125 475 9.78
120 239 6.96
148 417 25.18
114 254 8.54
123 246 11.08
228 679 19.08
203 403 12.89
315 257 15.11
285 521 13.66
295 561 19.22
45 127 4.60
"""),
    2010: ("6-36", 255, 212, "出让收入", "20250915/d7c8b4fe234b4fc09a0eec125b87ad5f.pdf", """
4035 12018 652.20
418 1468 163.95
170 719 46.65
212 1358 57.70
215 738 30.81
188 665 55.82
391 501 19.13
288 847 21.79
140 587 20.75
162 265 13.37
223 796 40.99
105 290 9.85
155 556 22.51
315 831 42.56
258 628 26.68
226 446 33.21
193 394 11.98
342 795 27.98
34 135 6.46
"""),
}


def build():
    DEST.mkdir(parents=True, exist_ok=True)
    fields = ["year", "city_code_2005", "city_name", "geo_level", "grants_n",
              "grant_area_ha", "grant_amount_10k_yuan", "amount_label", "table_number",
              "edition", "source_url", "pdf_page", "printed_page",
              "amount_printed", "amount_unit_printed"]
    output = []
    totals = []
    for year, (table_no, page, printed, label, url, block) in sorted(TABLES.items()):
        parsed = [line.split() for line in block.strip().splitlines()]
        assert len(parsed) == len(NAMES) and all(len(row) == 3 for row in parsed), year
        amount_unit = "亿元" if year >= 2009 else "万元"
        amount_multiplier = Decimal(10000) if year >= 2009 else Decimal(1)
        for idx, (name, code, row) in enumerate(zip(NAMES, CODES, parsed, strict=True)):
            level = "province" if idx == 0 else "county_city" if name == "济源市" else "prefecture"
            count, area, amount = row
            output.append([year, code, name, level, count, area, Decimal(amount) * amount_multiplier,
                           label, table_no, year + 1, LINK + url, page, printed, amount, amount_unit])
        for j, variable in enumerate(fields[4:7]):
            multiplier = amount_multiplier if j == 2 else Decimal(1)
            total = Decimal(parsed[0][j]) * multiplier
            rows_sum = sum(Decimal(row[j]) for row in parsed[1:]) * multiplier
            if j == 0:
                assert total == rows_sum, year
            else:
                quantum = 10 ** Decimal(parsed[0][j]).as_tuple().exponent
                assert abs(rows_sum - total) <= Decimal(str(quantum)) * 10 * multiplier, (year, variable)
            totals.append([year, variable, total, rows_sum, rows_sum - total])
    for file_name, names, data in [
        ("henan_land_grants.csv", fields, output),
        ("henan_total_checks.csv", ["year", "variable", "printed_province", "sum_of_18_localities",
                                    "sum_minus_printed"], totals),
    ]:
        with (DEST / file_name).open("w", newline="", encoding="utf-8-sig") as stream:
            writer = csv.writer(stream)
            writer.writerow(names)
            writer.writerows(data)


if __name__ == "__main__":
    build()
