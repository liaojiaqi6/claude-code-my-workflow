"""Draw an independent, year-stratified land-policy audit and verify manually read spans.

Run from the project root. Assignment data, regression outputs and the land classifier
are not inputs to the reading sample. Offsets use normalized, whitespace-free text.
"""
import random
import re
import csv
from pathlib import Path
from zipfile import ZipFile

from code_announced_targets import BASE, DEST, WINDOW, compact, read_body, read_csv, write_csv

OUT = BASE / "land_pledges"
DECISIONS = Path(__file__).with_name("land_pledges_audit_readings.tsv")
LAND_WORDS = re.compile("土地|供地|用地|地价|征地|地块|地租|地款|地皮|地金|熟地|生地|"
                        "场地|厂房|招拍挂|招标拍卖|挂牌出让|出让收入|出让收益|出让金|储备地|土储")
CASES = {("3506", "2003"), ("4210", "2003"), ("3604", "2003"), ("4313", "2003")}
INFLUENCE_CHECKS = {("4506","2003"),("4413","2004")}
POSITIVE_AUDIT = Path(__file__).with_name("land_pledges_positive_readings.tsv")


def select_sources():
    docs = [d for d in read_csv(DEST / "source_manifest.csv") if d["selected"]=="1"]
    rng = random.Random(20261129)
    random_draw = []
    for year in sorted(WINDOW):
        frame = sorted((d for d in docs if int(d["year"])==year), key=lambda d:d["city_code_2005"])
        random_draw.extend(rng.sample(frame, 5))
    chosen = [(d, "year-stratified random") for d in random_draw]
    for d in docs:
        if (d["city_code_2005"],d["year"]) in CASES and d not in random_draw:
            chosen.append((d,"known example"))
        elif (d["city_code_2005"],d["year"]) in INFLUENCE_CHECKS and d not in random_draw:
            chosen.append((d,"province-influence follow-up"))
    return chosen


def main():
    OUT.mkdir(exist_ok=True,parents=True)
    decisions = {}
    if DECISIONS.is_file():
        with DECISIONS.open(encoding="utf-8-sig", newline="") as src:
            decisions = {(r["city_code_2005"],r["year"]):r for r in csv.DictReader(src,delimiter="\t")}
    report_list, passages, verified = [], [], []
    with ZipFile(BASE / "source_txt_2002_2010.zip") as archive:
        for doc, group in select_sources():
            doc["local"] = int(doc["local"])
            text = compact(read_body(doc,archive))
            key = (doc["city_code_2005"],doc["year"])
            meta = {k:doc[k] for k in ("city_code_2005","city_name","year","source","source_type","sha256")}
            meta["selection"] = group
            report_list.append(meta)
            for i,sent in enumerate(re.finditer(r"[^。!！？]+(?:[。!！？]|$)",text)):
                if LAND_WORDS.search(sent.group()):
                    passages.append(dict(**meta,position=sent.start(),sentence=sent.group()))
            if decisions:
                r = decisions[key].copy()
                for field in ["revenue_quote","industry_quote"]:
                    if r[field]:
                        span = compact(r[field])
                        if span not in text:
                            raise ValueError(f"{key} {field} absent: {span}")
                        r[field+"_offset"] = text.index(span)
                verified.append(dict(**meta,**{k:v for k,v in r.items() if k not in meta}))
    write_csv(OUT / "independent_sample.csv",report_list)
    write_csv(OUT / "independent_reading_passages.csv",passages)
    if decisions:
        assert set(decisions)=={(r["city_code_2005"],r["year"]) for r in verified}
        write_csv(OUT / "independent_readings.csv",verified)
        panel_file = OUT / "coded_panel.csv"
        if panel_file.is_file():
            panel = {(r["city_code_2005"],r["year"]):r for r in read_csv(panel_file)}
            comparisons = []
            for row in verified:
                model = panel[row["city_code_2005"],row["year"]]
                for manual, automated in [("rev_strict","revenue_rule"),("ind_strict","industrial_rule"),
                                         ("rev_broad","revenue_broad_rule"),("ind_broad","industrial_broad_rule")]:
                    gold, found = row[manual], model[automated]
                    if gold=="" or found=="":
                        result = "indeterminate or unavailable"
                    elif gold==found:
                        result = "agreed positive" if gold=="1" else "agreed negative"
                    else:
                        result = "manual only" if gold=="1" else "rule only"
                    comparisons.append(dict(city_code_2005=row["city_code_2005"],city_name=row["city_name"],
                                            year=row["year"],selection=row["selection"],manual_agenda=row["readable_agenda"],
                                            rule_agenda=model.get("eligible_rule",model["eligible"]),outcome=manual,manual=gold,rule=found,
                                            comparison=result))
            write_csv(OUT / "independent_rule_comparison.csv",comparisons)
    if POSITIVE_AUDIT.is_file():
        # Five rule-positive city-years per motive and period were sampled with
        # Random(2026112902) before the final rules/overrides. Freeze their source
        # offsets so a correction to the classifier cannot alter the audit draw.
        docs = {(d["city_code_2005"],d["year"]):d for d in read_csv(DEST/"source_manifest.csv")
                if d["selected"]=="1"}
        with POSITIVE_AUDIT.open(encoding="utf-8-sig",newline="") as f:
            cases = list(csv.DictReader(f,delimiter="\t"))
        positives = []
        with ZipFile(BASE / "source_txt_2002_2010.zip") as archive:
            for r in cases:
                d = docs[r["city_code_2005"],r["year"]]
                d["local"] = int(d["local"])
                text = compact(read_body(d,archive))
                lo,hi = int(r["start"]),int(r["end"])
                assert 0 <= lo < hi <= len(text)
                positives.append(dict(**r,city_name=d["city_name"],excerpt=text[lo:hi],
                                      context=text[max(0,lo-100):hi+125],source=d["source"],sha256=d["sha256"]))
        assert len(positives)==20
        write_csv(OUT/"independent_positive_readings.csv",positives)


if __name__ == "__main__":
    main()
