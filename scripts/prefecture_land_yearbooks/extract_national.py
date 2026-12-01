"""Extract published, author-constructed measures for 2003–10 from Zeng et al."""
import csv
from collections import Counter
from hashlib import sha256
from pathlib import Path

from openpyxl import load_workbook


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "output" / "prefecture_land_yearbooks" / "national"
BOOK = OUT / "zeng_2025_pone_0327433_s001.xlsx"
DIGEST = "0b34c6c5174e9d746516b906583a2d28e7c63f80dfc752d97556e49480666c69"


def main():
    if sha256(BOOK.read_bytes()).hexdigest() != DIGEST:
        raise ValueError("Workbook differs from the inspected PLOS S1 Data release.")
    book = load_workbook(BOOK, read_only=True, data_only=True)
    try:
        rows = iter(book["data"].values)
        columns = next(rows)
        keys = ("id", "year", "city", "lfd", "lpc")
        positions = [columns.index(name) for name in keys]
        records = [tuple(row[i] for i in positions) for row in rows]
    finally:
        book.close()
    if len({(row[2], row[1]) for row in records}) != 4215:
        raise ValueError("Unexpected number of unique city-years.")
    if Counter(row[1] for row in records) != {y: 281 for y in range(2003, 2018)}:
        raise ValueError("The author sample has unexpected annual coverage.")
    with (OUT / "zeng_land_proxies_2003_2010.csv").open(
        "w", encoding="utf-8-sig", newline=""
    ) as handle:
        writer = csv.writer(handle)
        writer.writerow(keys)
        writer.writerows(row for row in records if 2003 <= row[1] <= 2010)


if __name__ == "__main__":
    main()
