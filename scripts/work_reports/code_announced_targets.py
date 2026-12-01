"""Build the programme-year panel of prospective growth targets from local source receipts.

Run from the project root with Python. Use --inventory to produce the dating audit
and source manifest separately. Outcome extractors retain their own coding evidence.
"""
import argparse
import csv
import hashlib
import re
import unicodedata
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "output/prefecture_work_reports"
DEST = BASE / "target_coding"
WINDOW = {2003, 2004, 2005, 2007, 2008, 2009, 2010}
SERIES = {"general_budget": "fiscal_budget", "local_fiscal": "fiscal_local",
          "total_fiscal": "fiscal_total", "generic_fiscal": "fiscal_generic",
          "local_total_fiscal": "fiscal_local_total"}
ABSTRACTS = {
    "3201": ("anthology/3201_2003_peoples_database_abstract.txt","1570b347cb1745e8f0f4b6e3af23f9d2c3afbd5d66fb5b651738964c2814c2a9"),
    "3604": ("north_south/3604_2003_published_abstract.txt","d74a2045a8ff6f0b541be20c608b5868c8838200a07188526d0ce462fe3f4310"),
    "5301": ("coastal_west/5301_2003_peoples_database_abstract.txt","2e52967d0be0c45363ffd23e3dbe818faa31e4c4c1a8b2d60c7ed17c14c5d4c3"),
}
HEAD = re.compile(r"(?<![\d至到])(20(?:0\d|1[01]))年(?:度)?(?:全市|全市政府|我市|市政府)?(?:的)?"
                  r"(?:政府工作(?:的)?(?:总体要求|主要任务|安排|目标)|"
                  r"(?:国民)?经济(?:和社会|社会)发展(?:的)?(?:主要(?:预期)?目标|预期目标)|"
                  r"主要工作(?:任务|安排)|工作(?:的)?(?:安排|总体要求)|是(?:实施|全面|贯彻|我国|我市|实现|完成|深入|推进|新一届|关键))")
REVIEW = re.compile(r"(20(?:0\d|10))年(?:的|及过去[五四三]年|和过去[五四三]年)?(?:全市|政府|经济社会)?工作(?:的)?回顾")


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def write_csv(path, rows):
    fields = list(dict.fromkeys(k for row in rows for k in row))
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        wr = csv.DictWriter(f, fields)
        wr.writeheader()
        wr.writerows(rows)


def compact(text):
    return re.sub(r"\s+", "", unicodedata.normalize("NFKC", text))


def read_body(doc, archive):
    raw = (ROOT / doc["source"]).read_bytes() if doc["local"] else archive.read(doc["source"])
    if hashlib.sha256(raw).hexdigest() != doc["sha256"]:
        raise ValueError(f"Source checksum changed: {doc['source']}")
    return raw.decode("utf-8-sig")


def inventory():
    panel = read_csv(BASE / "report_land_panel.csv")
    file_hash = {r["archive_member"]: r["txt_sha256"] for r in read_csv(BASE / "screened_inventory.csv")}
    receipts = {r["text_path"]: r for name in ("recovered/manifest.csv", "priority_2003/manifest.csv")
                for r in read_csv(BASE / name)}
    supplements = {r["primary_member"]: r for r in read_csv(BASE / "local_supplement/comparison.csv")
                   if r["alternative_text_path"]}
    manual = {r["archive_member"]: r for r in read_csv(Path(__file__).with_name("programme_dates.csv"))}
    documents = []
    with ZipFile(BASE / "source_txt_2002_2010.zip") as archive:
        for r in panel:
            if r["available"] != "TRUE":
                continue
            label = int(r["year"])
            member = r["archive_member"]
            source = r["local_evidence"] or member
            local = bool(r["local_evidence"])
            receipt = receipts.get(source, {})
            digest = receipt.get("text_sha256") or file_hash.get(member)
            date_basis = "archive assignment"
            year = label
            if receipt.get("agenda_year"):
                year, date_basis = int(receipt["agenda_year"]), "source-verified programme year"
            elif receipt.get("report_date"):
                date_basis = "verified delivery date"
            if member in supplements and not local:
                alt = supplements[member]
                source = (BASE / "local_supplement" / alt["alternative_text_path"]).relative_to(ROOT).as_posix()
                digest, local = alt["alternative_text_sha256"], True
            if member in manual and not receipt.get("agenda_year"):
                d = manual[member]
                year = int(d["programme_year"]) if d["programme_year"] else 0
                date_basis = d["basis"]
            doc = dict(city_code_2005=r["city_code_2005"], city_name=r["city_name"], label_year=label,
                       year=year, source=source, local=int(local), sha256=digest, public_url=r["public_url"],
                       archive_member=member, date_basis=date_basis, source_type="screened speech")
            body = compact(read_body(doc, archive))
            speaker = re.search(r"我(?:谨)?代表[\u4e00-\u9fff]{0,6}?(?:县|区)(?:人民)?政府|"
                                r"(?:县|区)第[一二三四五六七八九十0-9]+届人民代表大会", body[:750])
            if speaker:
                doc["year"] = year = 0
                doc["date_basis"] = "Excluded county/district speaker or congress: " + speaker[0]
            candidates = list(HEAD.finditer(body))
            doc["programme_clues"] = " | ".join(body[max(0,m.start()-12):m.end()+18] for m in candidates)
            doc["review_clues"] = " | ".join(m[0] for m in REVIEW.finditer(body[:850]))
            doc["suspect_year"] = int(any(int(m[1]) != year for m in candidates if m.start() > 700)
                                      or any(int(m[1])+1 != year for m in REVIEW.finditer(body[:850])))
            documents.append(doc)
        for code, (name, digest) in ABSTRACTS.items():
            r = next(r for r in panel if r["city_code_2005"]==code and r["year"]=="2003")
            source = (BASE / "priority_2003/round2" / name).relative_to(ROOT).as_posix()
            d = dict(city_code_2005=code,city_name=r["city_name"],label_year=2003,year=2003,
                     source=source,local=1,sha256=digest,public_url="",archive_member="",
                     date_basis="Dated 2003 programme from published abstract",
                     source_type="dated abstract",programme_clues="",review_clues="",suspect_year=0)
            read_body(d,archive)
            documents.append(d)
    groups = defaultdict(list)
    for doc in documents:
        groups[(doc["city_code_2005"],doc["year"])].append(doc)
    for (_,y), items in groups.items():
        for doc in items:
            doc["selected"] = int(y in WINDOW and len(items)==1)
            if len(items)>1:
                doc["date_basis"] += " / multiple texts for programme; held"
    return panel, documents


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", action="store_true")
    args = parser.parse_args()
    DEST.mkdir(parents=True, exist_ok=True)
    panel, docs = inventory()
    write_csv(DEST / "source_manifest.csv", docs)
    if args.inventory:
        return
    from code_gdp_targets import extract_gdp
    from code_fiscal_targets import extract_fiscal
    manual = defaultdict(list)
    for rec in read_csv(Path(__file__).with_name("announced_targets_transcriptions.csv")):
        manual[rec["city_code_2005"],int(rec["year"])].append(rec)

    rows = {}
    for p in panel:
        y = int(p["year"])
        if y in WINDOW:
            code = p["city_code_2005"]
            rows[code,y] = dict(city_code_2005=code, city_name=p["city_name"], year=y, province_code=p["province"],
                                so2_dose=float(p["so2_target"])/10, cod_dose=float(p["cod_target"])/10,
                                available=0, source="", source_type="", gdp="", **{v:"" for v in SERIES.values()},
                                gdp_rule="", fiscal_local_rule="", fiscal_budget_rule="")
    evidence = []
    with ZipFile(BASE / "source_txt_2002_2010.zip") as archive:
        for doc in docs:
            if not doc["selected"]:
                continue
            row = rows[doc["city_code_2005"], doc["year"]]
            row.update(available=1, source=doc["source"], source_type=doc["source_type"])
            t = read_body(doc, archive)
            findings = [dict(extract_gdp(t, doc["year"]), series="gdp")] + extract_fiscal(t, doc["year"])
            prefix = dict(city_code_2005=doc["city_code_2005"], city_name=doc["city_name"],year=doc["year"],
                          label_year=doc["label_year"], source=doc["source"])
            for item in findings:
                series = item.get("series", "")
                name = "gdp" if series=="gdp" else SERIES.get(series)
                evidence.append(dict(**prefix, method="text rule",**item))
                if item["status"] == "accepted" and name and item.get("basis") != "prior_budget":
                    if row[name] != "":
                        raise ValueError(f"Multiple accepted values for {doc['source']} / {name}")
                    if item["value"] is None:
                        raise ValueError(f"Empty accepted value for {doc['source']}")
                    row[name] = item["value"]
            for name in ("gdp","fiscal_local","fiscal_budget"):
                row[name+"_rule"] = row[name]
            for rec in manual[doc["city_code_2005"],doc["year"]]:
                s, needle = compact(t), rec["literal"]
                idx = s.index(needle)
                name = "gdp" if rec["series"]=="gdp" else SERIES[rec["series"]]
                value = float(rec["value"])
                if row[name]!="":
                    if row[name]!=value:
                        raise ValueError(f"Conflicting reading of {doc['source']} / {name}")
                    continue
                row[name] = value
                evidence.append(dict(**prefix,method="direct reading",series=rec["series"],value=value,
                                     status="accepted", reason="",qualifier=rec["qualifier"],basis=rec["basis"],
                                     excerpt=s[max(0,idx-65):idx+len(needle)+50]))
    assert len(rows)==282*7 and len({(d["city_code_2005"],d["year"]) for d in docs if d["selected"]})==sum(r["available"] for r in rows.values())
    write_csv(DEST / "passages.csv", evidence)
    write_csv(DEST / "coded_panel.csv", list(rows.values()))


if __name__ == "__main__":
    main()
