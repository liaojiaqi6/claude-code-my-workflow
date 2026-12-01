"""Collect the printed employment benchmarks from the supplied package and journal.

The three supplied .xls files are SpreadsheetML exports from Stata's outreg2.
Numeric cells below retain their displayed precision for rounding checks.
Run from any directory with Python 3.
"""

import csv
import re
from pathlib import Path
from xml.etree import ElementTree as ET


PROJECT = Path(__file__).resolve().parents[1]
RUN = PROJECT / "output" / "liao_zhang_author_20261127"
RESULTS = RUN / "source" / "Results"
DOI = "https://doi.org/10.1016/j.chieco.2024.102226"
NS = "{urn:schemas-microsoft-com:office:spreadsheet}"
YEARS = range(2001, 2010)
TERMS = ["pre5", "pre4", "pre3", "pre2", "o.pre1", "post1", "post2", "post3", "post4"]


def read_export(name):
    """Read SpreadsheetML preserving sparse cell indices in archived output."""
    rows = []
    for r in ET.parse(RESULTS / name).getroot().findall(f".//{NS}Row"):
        values = []
        for c in r.findall(f"{NS}Cell"):
            index = int(c.attrib.get(f"{NS}Index", len(values) + 1))
            values.extend([""] * (index - len(values) - 1))
            values.append(c.findtext(f"{NS}Data", default="").strip())
        rows.append(values)
    return rows


def find_row(rows, label):
    hits = [k for k, r in enumerate(rows) if r and r[0] == label]
    if len(hits) != 1:
        raise ValueError(f"Expected one row for {label}; found {len(hits)}")
    return hits[0]


def record(source, model, number, col, term, year, raw_b, se, n, r2, locator):
    status = "omitted_reference" if year == 2005 else "reported" if raw_b else "not_reported"
    stars = len(raw_b) - len(raw_b.rstrip("*")) if raw_b else ""
    b = raw_b.rstrip("*") if raw_b else ""
    se = se.strip("()")
    if status == "reported" and not (re.fullmatch(r"-?\d+\.\d+", b) and re.fullmatch(r"\d+\.\d+", se)):
        raise ValueError(f"Unexpected numeric cells: {b}, {se}")
    return dict(source=source, model=model, table_number=number, column=col,
                term=term, year=year, estimate=b, se=se, stars=stars,
                observations=int(str(n).replace(",", "")), r2=r2, status=status, locator=locator)


def extract(rows, name, model, number, col, term, original_term, year=""):
    k = find_row(rows, original_term)
    b, se = rows[k][col], rows[k + 1][col]
    if year == 2005:
        if b != "-" or se:
            raise ValueError("Unexpected 2005 normalization")
        b = "0"
    n = rows[find_row(rows, "Observations")][col]
    r2 = rows[find_row(rows, "R-squared")][col]
    return record("package", model, number, col, term, year, b, se, n, r2, name)


def main():
    archive_baseline = "Table 2. Baseline results.xls"
    archive_joint = "Table 3. Robustness.xls"
    archive_event = "Table A4. Event Study for Employment.xls"
    baseline, joint, event = map(read_export, [archive_baseline, archive_joint, archive_event])
    if joint[find_row(joint, "VARIABLES")][3] != "COD":
        raise ValueError("COD specification is not in the expected package column")
    records = []
    published_static = ["-0.0035**", "-0.0023*", "-0.0035***", "-0.0031***"]
    published_r2 = ["0.117", "0.795", "0.804", "0.809"]
    for i, (effect, r2) in enumerate(zip(published_static, published_r2), 1):
        records.append(extract(baseline, archive_baseline, "baseline", "2", i, "so2", "Target_Post_SO2"))
        records.append(record("journal", "baseline", "3", i, "so2", "", effect,
                              "0.001", 859267, r2, DOI))
    for term, source_term in [("so2", "Target_Post_SO2"), ("cod", "Target_Post_COD")]:
        records.append(extract(joint, archive_joint, "additive", "3", 3, term, source_term))
    records.append(record("journal", "additive", "4", 4, "so2", "", "-0.0034***", "0.001",
                          859267, "0.809", DOI))
    records.append(record("journal", "additive", "4", 4, "cod", "", "", "", 859267, "0.809", DOI))
    published_event = ["-0.0002", "0.0006", "0.0008", "0.0002", "0", "-0.0017***",
                       "-0.0021***", "-0.0044***", "-0.0042***"]
    for year, variable, effect in zip(YEARS, TERMS, published_event):
        records.append(extract(event, archive_event, "event", "A4", 1, "so2", variable, year))
        records.append(record("journal", "event", "A4", 1, "so2", year, effect,
                              "" if year == 2005 else "0.001", 859267, "0.809", DOI))
    assert len(records) == 30 and all(v["observations"] == 859267 for v in records)
    assert len({(v["source"], v["model"], v["column"], v["term"], v["year"]) for v in records}) == len(records)
    output = RUN / "benchmarks" / "reported_employment.csv"
    output.parent.mkdir(exist_ok=True)
    with output.open("w", encoding="utf-8", newline="") as f:
        out = csv.DictWriter(f, records[0].keys())
        out.writeheader()
        out.writerows(records)
    print(f"Verified {len(records)} source rows including references and the unprinted journal COD slope.")


if __name__ == "__main__":
    main()
