"""Build city-year outcomes, retaining the source passage behind each positive code.

Run from the repository root. --screen writes a second, deliberately permissive
candidate list for reviewing missed motives in the annual agendas.
"""
import argparse
import csv
import hashlib
import re
from collections import defaultdict
from pathlib import Path
from zipfile import ZipFile

from code_announced_targets import BASE, ROOT, compact, read_body, read_csv, write_csv

OUT = BASE / "land_pledges"
ORIGINAL = BASE / "target_coding"
MOTIVES = ("revenue","industrial")
LAND = re.compile(r"土地|地价|供地|工业用地|项目用地|厂房|地块|收储|出让金|以地")
MONEY = re.compile(r"资金|融资|筹资|筹措|财力|财源|财政收入|财政收益|土地收益|土地.{0,5}收益|土地.{0,5}收入|出让(?:收益|金|收入)|以地(?:生财|养城|聚财)|经营收益|增值收益")
IND = re.compile(r"招商|引资|外商|客商|投资者|投资商|招引|入驻|入园|落地|落户|引进|招徕|吸引")
OFFER = re.compile(r"地价|供地|用地(?:指标|需求|计划|优惠)|工业用地|供给土地|项目用地|标准厂房|厂房.{0,4}(?:出租|租赁)|土地(?:优惠|价格|供应|指标|出让)|提供.{0,4}(?:土地|用地)|保障.{0,8}用地|征地|零地价")


def key_for(source, start, end):
    return hashlib.sha256(f"{source}|{start}|{end}".encode()).hexdigest()[:14]


def screen(doc, text):
    s = compact(text)
    screens = []
    for m in re.finditer(r"[^。！？!?;]{3,}",s):
        term = m[0]
        if not LAND.search(term):
            continue
        for motive, words, land in (("revenue",MONEY,LAND),("industrial",IND,OFFER)):
            spans = [(a,b) for a in words.finditer(term) for b in land.finditer(term)
                     if abs(a.start()-b.start())<=60]
            if spans:
                a,b = min(spans,key=lambda pair:abs(pair[0].start()-pair[1].start()))
                begin = max(m.start(),m.start()+min(a.start(),b.start())-65)
                end = min(m.end(),m.start()+max(a.end(),b.end())+75)
                screens.append(dict(city_code_2005=doc["city_code_2005"],city_name=doc["city_name"],year=doc["year"],
                                    motive=motive,source=doc["source"],key=key_for(doc["source"],begin,end),
                                    start=begin,end=end,position=round(begin/len(s),3),excerpt=s[begin:end]))
    return screens


def build():
    from code_land_pledges import extract_land
    docs = [r for r in read_csv(ORIGINAL/"source_manifest.csv") if r["selected"]=="1"]
    prior = read_csv(ORIGINAL/"coded_panel.csv")
    rows = {(r["city_code_2005"],r["year"]):
            {k:r[k] for k in ("city_code_2005","city_name","year","province_code","so2_dose","cod_dose","source","source_type","available")}
            for r in prior}
    for row in rows.values():
        row.update(eligible=0,eligible_rule=0,revenue_cash="",mixed_horizon="",reason="no selected programme",agenda_start="",agenda_end="",
                   agenda_anchor="",**{m+s:"" for m in MOTIVES for s in ("","_broad","_plus","_rule","_broad_rule")})
    decisions = defaultdict(list)
    for name in ("land_revenue_supplements.csv","land_industrial_supplements.csv","land_pledge_decisions.csv"):
        file = Path(__file__).with_name(name)
        for rec in read_csv(file):
            decisions[rec["city_code_2005"],rec["year"]].append(rec)
    with Path(__file__).with_name("land_pledges_audit_readings.tsv").open(encoding="utf-8-sig") as f:
        reviewed_docs = {(r["city_code_2005"],r["year"]):r for r in csv.DictReader(f,delimiter="\t")}
    reviewfile = Path(__file__).with_name("land_strict_review.csv")
    reviews = {(r["city_code_2005"],r["year"],r["motive"],int(r["start"]),int(r["end"])):r
               for r in read_csv(reviewfile)}
    selected_keys={(doc["city_code_2005"],doc["year"]) for doc in docs}
    assert set(decisions)<=selected_keys and set(reviewed_docs)<=selected_keys and reviews
    applied = set()
    passages = []
    with ZipFile(BASE/"source_txt_2002_2010.zip") as arc:
        for doc in docs:
            doc["local"] = int(doc["local"])
            row = rows[doc["city_code_2005"],doc["year"]]
            t = read_body(doc,arc)
            s = compact(t)
            row["mixed_horizon"]=int(bool(re.search(
                r"(?:今后|未来)[四五]年[^。;]{0,16}(?:和|与|及|暨|、)"
                r"(?:今年|20\d\d年)(?:的)?(?:预期目标|工作|主要任务|目标任务)",s[500:])))
            out = extract_land(t,int(doc["year"]))
            eligibility = bool(out["agenda_ok"] and doc["source_type"]!="dated abstract")
            row.update(eligible=int(eligibility),eligible_rule=int(eligibility),reason=out["reason"],
                       **{k:out.get(k,"") for k in ("agenda_start","agenda_end","agenda_anchor")})
            hits = [dict(hit,method="text rule",keep=1,tier_rule=hit["tier"],cash=0) for hit in out["hits"]]
            for h in hits:
                key = (row["city_code_2005"],row["year"],h["motive"],h["start"],h["end"])
                if h["tier"]=="strict" and reviews:
                    result=reviews[key]
                    applied.add(key)
                    h.update(keep=int(result["decision"]!="drop"),cash=int(result["cash"] or 0),decision=result["note"])
                    if result["decision"]=="downgrade":
                        h["tier"]="broad"
                    assert result["decision"] in ("keep","downgrade","drop")
            key=(row["city_code_2005"],row["year"])
            augment=list(decisions[key])
            audit=reviewed_docs.get(key)
            if audit:
                eligibility=bool(int(audit["readable_agenda"])) and doc["source_type"]!="dated abstract"
                row.update(eligible=int(eligibility),reason="Independent reading: "+audit["reading_note"])
                for motive,short,quote_field in (("revenue","rev","revenue_quote"),("industrial","ind","industry_quote")):
                    tier = "strict" if audit[short+"_strict"]=="1" else "broad" if audit[short+"_broad"]=="1" else ""
                    if tier:
                        assert audit[quote_field]
                        cash = int(motive=="revenue" and tier=="strict" and bool(re.search("土地招标拍卖|挂牌拍卖|土地出让、抵押|挂牌方式出让",audit[quote_field])))
                        augment.append(dict(action="accept",motive=motive,tier=tier,literal=compact(audit[quote_field]),
                                            reason=audit["reading_note"],cash=cash))
            for rec in augment:
                action, motive, needle = rec["action"],rec["motive"],rec["literal"]
                if needle not in s:
                    raise ValueError(f"Passage not found in {doc['source']}: {needle}")
                if action in ("hold source","accept source"):
                    eligibility = action=="accept source"
                    row.update(eligible=int(eligibility),reason=rec["reason"])
                    if action=="accept source" and not out["agenda_ok"]:
                        row.update(agenda_start=s.index(needle),agenda_end=len(s),agenda_anchor=needle)
                elif action=="reject":
                    found = [h for h in hits if h["motive"]==motive and needle in h["excerpt"] and (not rec["tier"] or h["tier"]==rec["tier"])]
                    if not found:
                        continue  # A subsequent rule version may have removed this hit.
                    for h in found:
                        h.update(keep=0,decision=rec["reason"])
                elif action=="accept":
                    existing=[h for h in hits if h["keep"] and h["motive"]==motive and h["tier"]==rec["tier"]
                              and needle in h["excerpt"]]
                    if existing:
                        if rec.get("cash") in (1,"1"):
                            existing[0]["cash"]=1
                        continue
                    start=s.index(needle)
                    hits.append(dict(motive=motive,tier=rec["tier"],excerpt=needle,start=start,end=start+len(needle),
                                     rule=rec["reason"],method="direct reading",keep=1,tier_rule="",cash=int(rec.get("cash") or 0)))
                else:
                    raise ValueError(action)
            for motive in MOTIVES:
                h = [v for v in hits if v["motive"]==motive]
                for suf, is_broad in (("",False),("_broad",True)):
                    matching = [v for v in h if is_broad or v["tier"]=="strict"]
                    positive = any(v["keep"] for v in matching)
                    rule_positive = any(v["method"]=="text rule" and (is_broad or v["tier_rule"]=="strict") for v in h)
                    row[motive+suf]=int(positive) if eligibility else ""
                    row[motive+suf+"_rule"]=int(rule_positive) if row["eligible_rule"] and eligibility else ""
                    if not is_broad:
                        row[motive+"_plus"]=int(positive) if eligibility or positive else ""
            row["revenue_cash"]=int(any(h["keep"] and h["motive"]=="revenue" and h["tier"]=="strict" and h["cash"] for h in hits)) if eligibility else ""
            for h in hits:
                assert s[h["start"]:h["end"]]==h["excerpt"]
                passages.append({**{k:doc[k] for k in ("city_code_2005","city_name","year","source","source_type","sha256")},
                                 "eligible":row["eligible"],**h})
    assert applied==set(reviews)
    assert len(rows)==282*7 and sum(int(r["available"]) for r in rows.values())==len(docs)
    for row in rows.values():
        for m in MOTIVES:
            if row["eligible"]:
                assert row[m] <= row[m+"_broad"] and row[m]==row[m+"_plus"] and row["revenue_cash"]<=row["revenue"]
            else:
                assert row[m]==row[m+"_broad"]=="" and row[m+"_plus"] in ("",1)
    write_csv(OUT/"passages.csv",passages)
    write_csv(OUT/"coded_panel.csv",list(rows.values()))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--screen",action="store_true")
    args=p.parse_args()
    OUT.mkdir(parents=True,exist_ok=True)
    if args.screen:
        found = []
        with ZipFile(BASE/"source_txt_2002_2010.zip") as z:
            for doc in read_csv(ORIGINAL/"source_manifest.csv"):
                if doc["selected"]=="1":
                    doc["local"]=int(doc["local"])
                    found.extend(screen(doc,read_body(doc,z)))
        write_csv(OUT/"screen_candidates.csv",found)
    else:
        build()
