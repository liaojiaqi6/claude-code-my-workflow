"""Build an evidence-bound GB94 -> GB02 manufacturing concordance.

The GitHub CSV is only a transcription aid. Adopted pairs were compared with
Appendix B of the original scanned standard; explicit corrections are below.
No firm data or analytical panel is read or modified by this script.
"""
from pathlib import Path
import csv
import hashlib
import json

ROOT = Path(__file__).resolve().parents[1]
REF = ROOT / "Data/reference/industry_2002"
OUT = REF / "validated"
OUT.mkdir(exist_ok=True)

# Original-standard visual verification, PDF page = printed page + 5.
corrections = [
    ("remove", 1922, 1922, 63, "No old-1922 row; old1923 supplies new1922"),
    ("remove", 1923, 1923, 63, "New1923 receives old1924 and1925, not1923"),
    ("add", 1923, 1922, 63, "Leather clothing: old1923 -> new1922"),
    ("remove", 3124, 3124, 67, "Old3124 asbestos cement supplies new3123"),
    ("add", 3134, 3124, 67, "Lightweight building materials: old3134 -> new3124"),
    ("remove", 3515, 3515, 70, "3515 is not a GB2002 leaf"),
    ("add", 3515, 3512, 70, "Old3515 engine parts merges into new3512"),
    ("remove", 3572, 3591, 71, "Forgings do not map to ferrous castings"),
    ("add", 3572, 3592, 71, "Old3572 forgings and3564 powder metallurgy ->3592"),
]
with (REF / "validation/manual_pages_75_78.json").open(encoding="utf-8") as h:
    for r in json.load(h):
        corrections.append((r["action"], int(r["old_code"]), int(r["new_code"]),
                            r["pdf_page"], r["evidence"]))
with (REF / "candidate_crosswalk_mirror.csv").open(encoding="utf-8-sig") as h:
    pairs = {(int(r["GB94"]), int(r["GB02"])) for r in csv.DictReader(h)
             if r["GB94"].isdigit() and r["GB02"].isdigit()}
for action, old, new, page, evidence in corrections:
    if action == "remove":
        assert (old, new) in pairs, (old, new)
        pairs.remove((old, new))
    else:
        assert (old, new) not in pairs, (old, new)
        pairs.add((old, new))

# Every new manufacturing leaf on PDF59-78 was inspected, including headings,
# continuations, and the candidate/OCR disagreements. Old manufacturing exits
# are separately anchored below. Utility rows on page78 were also inspected.
page_ranges = [(1310, 1310, 59), (1320, 1452, 60), (1453, 1690, 61),
    (1711, 1762, 62), (1763, 2130, 63), (2140, 2511, 64),
    (2512, 2661, 65), (2662, 2911, 66), (2912, 3143, 67),
    (3144, 3319, 68), (3321, 3479, 69), (3481, 3560, 70),
    (3571, 3615, 71), (3621, 3669, 72), (3671, 3712, 73),
    (3713, 3799, 74), (3911, 3999, 75), (4011, 4111, 76),
    (4112, 4217, 77), (4218, 4690, 78)]
exits = {(o, 512): 58 for o in (1711, 1712, 1713, 1714, 1719)}
exits.update({(3765, 4723): 78, (3782, 8311): 87, (3783, 8311): 87,
              (4183, 6130): 76, (4280, 8312): 76})

official = list(csv.DictReader((REF / "gb2002_official_codes.csv").open(
    encoding="utf-8-sig")))
names = {int(r["code"]): r["name"] for r in official if r["level"] == "4"}
rows = []
for old, new in sorted(pairs):
    if not (1300 <= new < 4400 or (old, new) in exits or 4411 <= new <= 4690):
        continue
    assert new in names, (old, new)
    page = exits.get((old, new))
    if page is None:
        page = next(p for a, b, p in page_ranges if a <= new <= b)
    pages = str(page)
    if new == 2511:
        pages = "64;65"
    if new == 3319:
        pages = "68;69"
    rows.append(dict(old_code=old, new_code=new, new_cic2=new // 100,
        new_name=names[new], pdf_pages=pages,
        evidence="GB/T4754-2002 Appendix B, visually checked original scan",
        caveat=("Partial transfer; full old6290 universe not certified here"
                if old == 6290 else "Semantic qualification; see source caveats"
                if old in (3420, 3563) else "")))

assert len({r["new_code"] for r in rows if 1300 <= r["new_code"] < 4400}) == 482
assert len({r["old_code"] for r in rows if 1300 <= r["old_code"] < 4400}) == 544
assert {(r["old_code"], r["new_code"]) for r in rows
        if 1300 <= r["old_code"] < 4400 and not 1300 <= r["new_code"] < 4400} == set(exits)

def write_csv(path, records):
    with path.open("w", encoding="utf-8-sig", newline="") as h:
        w = csv.DictWriter(h, fieldnames=list(records[0]))
        w.writeheader()
        w.writerows(records)

write_csv(OUT / "gb1994_to_2002_pairs.csv", rows)
write_csv(OUT / "transcription_corrections.csv", [dict(zip(
    ("action", "old_code", "new_code", "pdf_page", "evidence"), r)) for r in corrections])
inputs = [REF / f for f in ("candidate_crosswalk_mirror.csv",
    "gb4754_2002_standard_mirror.pdf", "gb4754_2002_beijing.doc",
    "gb2002_official_codes.csv", "validation/manual_pages_75_78.json")]
inputs.append(Path(__file__).resolve())
metadata = dict(
    status="validated_printed_manufacturing_pairs_with_explicit_semantic_caveats",
    old_manufacturing_leaves=544, new_manufacturing_leaves=482,
    pair_count=len(rows), correction_actions=len(corrections),
    official_code_list_url="https://tjj.beijing.gov.cn/zwgkai/tjbz_31390/xyhcyfl_31392/"
        "gmjjxyfl_31675/202002/t20200214_1631920.html",
    standard_registry_url="https://openstd.samr.gov.cn/bzgk/std/newGbInfo?"
        "hcno=954CC27DCFFB68FE3912D98CC2D305B1",
    original_standard_mirror_url="https://raw.githubusercontent.com/robin621/gbcrosswalk/"
        "58869bfdb4c834f9c928b3df2a05c72e34131c31/inst/raw-crosswalks/GB_T_4754_2002.pdf",
    mirror_note="Original standard document hosted by a third party, not an official download",
    scope="All printed manufacturing destinations, all old-manufacturing exits, page78 utilities. "
        "Not a nationally complete nonmanufacturing crosswalk. Counts do not certify every partial branch.",
    semantic_caveats={"3420": "Individual3210 row versus heading359 transfer: activity required",
        "3563": "New3581 explicitly excludes nonmetal seals, which follow their material",
        "6290": "Two manufacturing entries are only part of the old wholesale class"},
    hashes={str(p.relative_to(ROOT)).replace("\\", "/"):
            hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs})
(OUT / "manifest.json").write_text(json.dumps(metadata, ensure_ascii=False, indent=2),
                                   encoding="utf-8")
print({k: metadata[k] for k in ("status", "old_manufacturing_leaves",
    "new_manufacturing_leaves", "pair_count", "correction_actions")})
