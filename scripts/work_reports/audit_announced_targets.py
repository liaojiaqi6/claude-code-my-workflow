"""Produce independent reading prompts and compare a fixed manual sample to coded rates."""
import random
import re
from pathlib import Path
from zipfile import ZipFile

from code_announced_targets import BASE, DEST, WINDOW, compact, read_body, read_csv, write_csv


def main():
    docs = read_csv(DEST / "source_manifest.csv")
    rng = random.Random(11282026)
    manual_path = Path(__file__).with_name("announced_targets_manual_audit.csv")
    audit = read_csv(manual_path) if manual_path.exists() else []
    frozen = {(r["city_code_2005"],int(r["year"])) for r in audit}
    sample = []
    with ZipFile(BASE / "source_txt_2002_2010.zip") as z:
        for y in sorted(WINDOW):
            eligible = sorted((d for d in docs if int(d["year"])==y and d["selected"]=="1"),
                              key=lambda d:d["city_code_2005"])
            selected = [d for d in eligible if (d["city_code_2005"],y) in frozen] if frozen else rng.sample(eligible, 6)
            for d in selected:
                d["local"] = int(d["local"])
                s = compact(read_body(d,z))
                markers = list(re.finditer(r"预期目标|奋斗目标|预期调控目标|主要(?:发展)?目标|主要预期指标|"
                                           r"(?:今年|全年|20\d\d年)(?:全市)?(?:地区|国内)?生产总值",s))
                def score(m):
                    context=s[max(0,m.start()-40):m.start()+300]
                    return (2*bool(re.search("生产总值|GDP",context)) + 2*bool(re.search("财政|预算收入",context))
                            + bool(re.search("今年|"+str(y)+"年",context)) - 3*bool(re.search("年均|年平均",context)))
                choices = sorted(markers,key=score,reverse=True)[:3]
                excerpts = [s[max(0,m.start()-48):m.start()+350] for m in choices]
                sample.append(dict(city_code_2005=d["city_code_2005"], city_name=d["city_name"],year=y,
                                   source=d["source"],reading_passages=" […] ".join(excerpts)))
    write_csv(DEST / "audit_reading_sample.csv",sample)
    panel_path = DEST / "coded_panel.csv"
    if not (manual_path.exists() and panel_path.exists()):
        return
    panel = {(r["city_code_2005"],r["year"]):r for r in read_csv(panel_path)}
    assert {(r["city_code_2005"],int(r["year"])) for r in audit} == {(r["city_code_2005"],r["year"]) for r in sample}
    results = []
    for a in audit:
        row = panel[a["city_code_2005"],a["year"]]
        for series in ["gdp","fiscal_local","fiscal_budget"]:
            human, coded = a[series], row[series+"_rule"]
            if human=="?":
                match = "indeterminate"
            elif not human and not coded:
                match = "neither coded"
            elif not human:
                match = "extra coded"
            elif not coded:
                match = "missed"
            else:
                match = "agree" if float(human)==float(coded) else "different rate"
            results.append(dict(city_code_2005=a["city_code_2005"],city_name=row["city_name"],year=a["year"],
                                series=series,manual=human,coded=coded,comparison=match,
                                reading_note=a["reading_note"], source=row["source"]))
    write_csv(DEST / "audit_comparison.csv",results)


if __name__ == "__main__":
    main()
