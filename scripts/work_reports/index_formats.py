"""Compare the three supplied editions of the city reports, restricted to 2002–2010.

Run from the project root with the archive directory as the sole argument.
Outputs are indices only. The six-digit geography is the distributor's code.
A near-copy match requires both texts' entire interiors to occur in the other
after whitespace/NFKC normalization (up to 100 characters at either edge).
"""
import csv
import hashlib
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

import pandas as pd
from openpyxl import load_workbook


YEARS = range(2002, 2011)
OUTPUT = Path(__file__).resolve().parents[2] / "output" / "prefecture_work_reports"
KEY_COLUMNS = ("年份", "地区", "所属省份")


def compact(value):
    return re.sub(r"\s+", "", value)


def digest(value):
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def unique_row(rows, key, value):
    if key in rows:
        raise ValueError(f"Duplicate source row {key!r}")
    rows[key] = value


def ascii_year(raw):
    digits = str.maketrans("〇○ＯO零一二三四五六七八九", "00000123456789")
    value = raw.translate(digits)
    return int(value) if value.isdecimal() else None


def meeting_year(text):
    # Look for the annual people's congress presentation date. Web posting
    # dates, signature dates elsewhere, and earlier dates in the reviewed year
    # do not meet this pattern.
    head = unicodedata.normalize("NFKC", compact(text)[:1000])
    pattern = (r"(?P<yr>(?:19|20)[0-9]{2}|[一二][〇○ＯO零一二三四五六七八九]{3})年"
               r"[0-9一二三四五六七八九十]{1,3}月[0-9一二三四五六七八九十]{1,3}日"
               r"[，,（(]?在[^。；！？]{0,65}?(?:人民代表大会|人大)[^。；！？]{0,40}?会议")
    years = {ascii_year(m.group("yr")) for m in re.finditer(pattern, head)}
    return next(iter(years)) if len(years) == 1 else None


def relation(plain, other):
    if plain == other:
        return "identical"
    if other in plain:
        return "other_contained_in_txt"
    if plain in other:
        return "txt_contained_in_other"
    return "differs"


def read_xlsx(file):
    book = load_workbook(file, data_only=True, read_only=True)
    indexed = {}
    try:
        sheet = book["Sheet1"]
        values = sheet.iter_rows(values_only=True)
        cols = next(values)
        pos = {key: cols.index(key) for key in (*KEY_COLUMNS, "报告全文", "行政区划代码")}
        for row in values:
            year = row[pos["年份"]]
            if year not in YEARS:
                continue
            name, province = (row[pos[key]] for key in KEY_COLUMNS[1:])
            unique_row(indexed, (int(year), name, province),
                       (int(row[pos["行政区划代码"]]), row[pos["报告全文"]]))
    finally:
        book.close()
    return indexed


def find_copies(normalized):
    """Return clusters of bidirectional interior equivalence, verifying all pairs."""
    ordered = sorted(normalized, key=lambda k: len(normalized[k]))
    edges = defaultdict(set)
    for i, key in enumerate(ordered):
        a = normalized[key]
        for neighbor in ordered[i+1:]:
            b = normalized[neighbor]
            if len(b) - len(a) > 200:
                break
            if len(a) >= 500 and a[100:-100] in b and b[100:-100] in a:
                edges[key].add(neighbor)
                edges[neighbor].add(key)
    by_key = {}
    for key in sorted(edges):
        if key in by_key:
            continue
        cluster = edges[key] | {key}
        if any((edges[member] | {member}) != cluster for member in cluster):
            raise ValueError("Non-clique near-copy chain requires review")
        ids = "|".join(f"{y}/{n}" for y, n, _ in sorted(cluster))
        for member in cluster:
            by_key[member] = ids
    return by_key


def main(source):
    all_dta = pd.read_stata(source / "中国地级市政府工作报告.dta", convert_categoricals=False)
    dta = {}
    for y, name, prov, code, text, length in all_dta.loc[
            all_dta.年份.isin(YEARS), [*KEY_COLUMNS, "行政区划代码", "报告全文", "文本总长度字"]
    ].itertuples(index=False, name=None):
        unique_row(dta, (int(y), name, prov), (int(code), text, int(length)))
    xlsx = read_xlsx(source / "中国地级市政府工作报告(无水印版).xlsx")
    rows, normalized = {}, {}
    for y in YEARS:
        for file in sorted((source / str(y)).glob("*.txt")):
            match = re.fullmatch(r"(?P<prov>.+?)-(?P<name>.+?)" + str(y), file.stem)
            if match is None:
                raise ValueError(f"Unexpected report file: {file}")
            key = (y, match["name"], match["prov"])
            raw = file.read_bytes()
            t = compact(raw.decode("utf-8-sig"))
            code, short, advertised = dta[key]
            other_code, long = xlsx[key]
            if code != other_code:
                raise ValueError(f"Geography mismatch {key}")
            d, x = compact(short), compact(long)
            parsed = meeting_year(t)
            record = dict(year=y, name=key[1], province=key[2], code6=code,
                          txt_file=file.name, txt_sha256=hashlib.sha256(raw).hexdigest(),
                          txt_compact_sha256=digest(t), txt_compact_chars=len(t),
                          xlsx_compact_sha256=digest(x), xlsx_compact_chars=len(x),
                          dta_compact_sha256=digest(d), dta_compact_chars=len(d),
                          dta_reported_length=advertised, txt_xlsx=relation(t, x),
                          txt_dta=relation(t, d), explicit_meeting_year=parsed or "",
                          explicit_year_conflict=bool(parsed and parsed != y))
            unique_row(rows, key, record)
            normalized[key] = unicodedata.normalize("NFKC", t)
    if set(rows) != set(xlsx) or set(rows) != set(dta):
        raise ValueError("Companion editions have unmatched city-years")
    near_groups = find_copies(normalized)
    strict_counts = Counter(r["txt_compact_sha256"] for r in rows.values())
    for key, row in rows.items():
        row["same_txt_hash_n"] = strict_counts[row["txt_compact_sha256"]]
        row["same_interior_group"] = near_groups.get(key, "")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    with (OUTPUT / "other_formats.csv").open("w", encoding="utf-8-sig", newline="") as out:
        writer = csv.DictWriter(out, fieldnames=list(next(iter(rows.values()))))
        writer.writeheader()
        writer.writerows(rows[k] for k in sorted(rows))
    print("Indexed", len(rows), "city-years")
    print("Internal date flags", sum(r["explicit_year_conflict"] for r in rows.values()))
    print("Near-copy clusters", len(set(near_groups.values())), "members", len(near_groups))


if __name__ == "__main__":
    main(Path(sys.argv[1]))

