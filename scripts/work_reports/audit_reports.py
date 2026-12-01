"""Build the annual report coverage, collection queue, and target-selection diagnostics.

Run after index_formats.py and copy_study_window.py. Re-run after adding verified
public recoveries. All city and year keys refer to the project's 2005 roster and
the year of delivery. A retained document is a candidate for manual coding.
"""
import hashlib
import re
import unicodedata
from pathlib import Path
from urllib.parse import urlsplit
from zipfile import ZipFile

import pandas as pd


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "output/prefecture_work_reports"
KEY = ["city_code_2005", "year"]
ALIAS = {"普洱市": "思茅市"}
YEARS = list(range(2002, 2011))
# Inspected in the original TXT. A decision fixes only assignment of a duplicate,
# not OCR quality or independent publication provenance.
REVIEWED_DUPLICATE = {
    ("安阳市", 2006): "Reviews 2005 and the tenth plan in Anyang, then gives the 2006 programme.",
    ("东莞市", 2005): "Reviews 2004 and introduces the 2005 work programme.",
    ("吉安市", 2010): "Reviews 2009 and introduces work goals for 2010.",
    ("扬州市", 2006): "Mayor speaks for Yangzhou and reviews 2005 and the tenth plan.",
    ("成都市", 2007): "Chengdu mayor dated 26 March 2007, with 2006 review and 2007 programme.",
}
DATED_DUPLICATES = {
    "益阳市": (2003, "Yiyang's archived opening coverage dates this transcript to 30 December 2003."),
    "九江市": (2004, "Jiujiang's 2004 yearbook, printed pp. 8–13, dates this transcript to 28 February 2004."),
}
KNOWN_REVIEW = {
    ("张掖市", 2004): "Municipal original dates this speech to 26 December 2003. Counted once in 2003.",
    ("重庆市", 2002): "Planning commission director presents the annual plan and draft.",
    ("保山市", 2003): "Substantial OCR corruption in the opening and in economic figures.",
    ("成都市", 2009): "Body dates delivery to March 2011 and reviews 2010.",
    ("成都市", 2010): "Body dates delivery to March 2011 and reviews 2010.",
    ("盐城市", 2006): "Substantial OCR corruption in the title and surrounding prose.",
    ("盐城市", 2008): "Substantial OCR corruption in the heading.",
    ("商丘市", 2005): "Closing sentence is cut off before a publisher watermark.",
    ("安阳市", 2008): "Ends during the tourism project agenda; check completeness.",
    **{("漯河市", y): "Ends during a policy agenda; check completeness." for y in range(2007, 2011)},
}
TITLE = re.compile(r"(?<!\d)(20\d\d)年(?:[\u4e00-\u9fff]{0,9}市)?(?:人民)?政府(?:政府)?工作报告")
REVIEW = re.compile(r"(?<![\d至到—－-])(20\d\d)年(?:政府)?工作(?:的)?回顾")


def write_table(frame, name):
    frame.to_csv(OUT / name, index=False, encoding="utf-8-sig")


def inspect_text(r, raw, city_pattern):
    if hashlib.sha256(raw).hexdigest() != r.txt_sha256:
        raise ValueError(f"TXT snapshot differs from format index: {r.txt_file}")
    body = re.sub(r"\s+", "", unicodedata.normalize("NFKC", raw.decode("utf-8-sig")))
    head = body[:500]
    preamble = head.split("各位代表")[0][:260]
    key = (r.name, r.year)
    flags = []
    city_in_header = sorted({m.group(1) for m in city_pattern.finditer(head)})
    if any(ALIAS.get(c, c) != ALIAS.get(r.name, r.name) for c in city_in_header):
        flags.append("opening names another city")
    if r.explicit_year_conflict:
        flags.append("congress year differs")
    titles = sorted(set(map(int, TITLE.findall(preamble))))
    if titles and r.year not in titles:
        flags.append("title year differs")
    review_years = sorted(set(map(int, REVIEW.findall(head))))
    if len(review_years) == 1 and review_years[0] != r.year - 1:
        flags.append("review year differs from preceding year")
    if r.txt_compact_chars < 3500:
        flags.append("under 3500 nonspace characters")
    if key in KNOWN_REVIEW:
        flags.append(KNOWN_REVIEW[key])
    duplicate = pd.notna(r.same_interior_group)
    supported_by_header = False
    if duplicate and r.explicit_meeting_year == r.year:
        group_cities = {x.split("/")[1] for x in r.same_interior_group.split("|")}
        supported_by_header = city_in_header == [r.name] or len(group_cities) == 1
    evidence = REVIEWED_DUPLICATE.get(key, "")
    if duplicate and r.name in DATED_DUPLICATES and r.year in (2003, 2004):
        year, evidence = DATED_DUPLICATES[r.name]
        flags.append("use dated source receipt" if r.year == year else f"duplicate of verified {year} speech")
    elif duplicate and supported_by_header:
        evidence = "Delivery date and city identity within the duplicate group support this label."
    elif duplicate and key not in REVIEWED_DUPLICATE:
        flags.append("unresolved duplicate body")
    return dict(archive_member=f"{r.year}/{r.txt_file}", flags=" | ".join(flags),
                opening_city="|".join(city_in_header), opening_title_years="|".join(map(str, titles)),
                opening_review_years="|".join(map(str, review_years)), duplicate_assignment_note=evidence)


def add_recoveries(panel):
    sources = []
    for path in [OUT / "recovered/manifest.csv", OUT / "henan_recovery/manifest.csv",
                 OUT / "priority_2003/manifest.csv"]:
        if not path.exists():
            continue
        receipts = pd.read_csv(path)
        required = {"city_name", "report_year", "source_url", "status", "text_path"}
        if not required.issubset(receipts):
            raise ValueError(f"Recovery receipt has missing columns: {path}")
        receipts = receipts[receipts.status.isin(["verified_full_text", "verified_scan_with_draft_ocr",
                                                   "verified_archive"])]
        for r in receipts.itertuples():
            local = r.text_path if pd.notna(r.text_path) else r.scan_path
            sources.append(dict(city_name=r.city_name, year=r.report_year, public_url=r.source_url,
                                local_evidence=local, source_format=r.status))
    if not sources:
        for c in ["public_url", "local_evidence", "source_format"]:
            panel[c] = ""
        return panel
    recovery = pd.DataFrame(sources).merge(panel[["city_name", "city_code_2005"]].drop_duplicates(),
                                           on="city_name", how="left", validate="many_to_one")
    assert not recovery.duplicated(KEY).any()
    assert set(map(tuple, recovery[KEY].values)) <= set(map(tuple, panel[KEY].values))
    for r in recovery.itertuples():
        address = urlsplit(str(r.public_url))
        assert address.scheme in {"http", "https"} and address.hostname and (ROOT / r.local_evidence).is_file()
    return panel.merge(recovery[KEY + ["public_url", "local_evidence", "source_format"]],
                       on=KEY, how="left", validate="one_to_one")


def priority(r):
    if r.henan_land and 2003 <= r.year <= 2005:
        return (1, "Henan land panel: repair 2003–05 baseline")
    if r.henan_land and r.year >= 2007:
        return (2, "Henan land panel: complete follow-up")
    if 2003 <= r.year <= 2005 and r.n_pre0305 == 1 and r.n_post >= 2:
        return (3, "One recovery gives this city a second 2003–05 report")
    if 2003 <= r.year <= 2005 and r.n_pre0305 == 0 and r.n_post >= 2:
        return (4, "Establish a 2003–05 baseline for a city with follow-up")
    if r.year == 2005:
        return (5, "Complete common 2005 reference")
    if r.year in [2003, 2004] or r.year >= 2007:
        return (6, "Complete national 2003–05 or 2007–10 series")
    if r.year == 2002:
        return (7, "Extend pre-period in 2002; check historical jurisdiction")
    return (8, "Transition year: establish assignment and presentation dates")


def main():
    folder = ROOT / "output/prefecture_so2_cod/preflight/tables"
    cities = pd.read_csv(folder / "city_samples.csv")
    geography = pd.read_csv(folder / "city_geography_audit.csv")
    land = pd.read_csv(ROOT / "output/prefecture_land_yearbooks/analysis/matched_henan_yearbook.csv")
    keys = cities[["city_code_2005", "city_name", "province", "so2_target", "cod_target",
                   "complete_targets", "boundary_flag"]].copy()
    assert keys.city_name.is_unique and keys.city_code_2005.is_unique
    keys = keys.merge(geography[["city_code_2005", "retrospective_preformation_series"]],
                      on="city_code_2005", validate="one_to_one")
    keys["henan_land"] = keys.city_code_2005.isin(land.city_code_2005.unique())
    formats = pd.read_csv(OUT / "other_formats.csv")
    names = set(keys.city_name) | set(ALIAS)
    city_pattern = re.compile("(" + "|".join(map(re.escape, sorted(names, key=lambda n: (-len(n), n))))
                              + ")(?=第|市长|代市长|人民政府)")
    items = []
    with ZipFile(OUT / "source_txt_2002_2010.zip") as archive:
        assert len(archive.namelist()) == len(formats)
        for r in formats.itertuples():
            items.append(inspect_text(r, archive.read(f"{r.year}/{r.txt_file}"), city_pattern))
    inventory = pd.concat([formats, pd.DataFrame(items)], axis=1)
    inventory["city_name"] = inventory.name.replace(ALIAS)
    inventory = inventory.merge(keys, on="city_name", validate="many_to_one", how="left",
                                suffixes=("_archive", ""))
    assert inventory.city_code_2005.notna().all()
    assert (inventory.code6 // 100 == inventory.city_code_2005).all()
    assert not inventory.duplicated(KEY).any()
    write_table(inventory.sort_values(KEY), "screened_inventory.csv")
    skeleton = keys[keys.complete_targets].merge(pd.DataFrame({"year": YEARS}), how="cross")
    panel = skeleton.merge(inventory[KEY + ["archive_member", "explicit_meeting_year", "flags",
                                            "same_interior_group"]], on=KEY, how="left",
                           validate="one_to_one")
    panel = add_recoveries(panel)
    panel["file_present"] = panel.archive_member.notna()
    panel["flagged_original"] = panel["flags"].fillna("").ne("")
    panel["archive_candidate"] = panel.file_present & ~panel.flagged_original
    panel["reassigned_archive"] = panel.source_format.eq("verified_archive")
    panel["public_recovery"] = panel.public_url.fillna("").ne("") & ~panel.reassigned_archive
    panel["available"] = panel.archive_candidate | panel.public_recovery | panel.reassigned_archive
    panel["date_matches_heading"] = panel.archive_candidate & panel.explicit_meeting_year.eq(panel.year)
    panel["status"] = "missing"
    panel.loc[panel.flagged_original, "status"] = "review or replace original"
    panel.loc[panel.archive_candidate, "status"] = "archive candidate"
    panel.loc[panel.public_recovery, "status"] = "full public source recovered"
    panel.loc[panel.reassigned_archive, "status"] = "verified archive text assigned by delivery date"
    panel["phase"] = panel.year.map(lambda y: "pre" if y < 2006 else "transition" if y == 2006 else "post")
    panel.sort_values(KEY, inplace=True)
    write_table(panel, "target_city_years.csv")
    fields = ["file_present", "flagged_original", "archive_candidate", "public_recovery", "reassigned_archive", "available",
              "date_matches_heading"]
    groups = []
    for sample, frame in [("all assigned cities", panel), ("Henan land panel", panel[panel.henan_land])]:
        agg = frame.groupby("year")[fields].sum().astype(int)
        agg.insert(0, "eligible", frame.groupby("year").size())
        groups.append(agg.reset_index().assign(sample=sample))
    write_table(pd.concat(groups), "annual_coverage.csv")
    avail = panel.pivot(index="city_code_2005", columns="year", values="available").astype(int)
    totals = pd.DataFrame(dict(n_pre0305=avail[[2003,2004,2005]].sum(axis=1),
                               n_pre0205=avail[[2002,2003,2004,2005]].sum(axis=1),
                               n_post=avail[[2007,2008,2009,2010]].sum(axis=1),
                               ref2005=avail[2005], transition2006=avail[2006])).reset_index()
    totals = totals.merge(keys[keys.complete_targets], on="city_code_2005", validate="one_to_one")
    write_table(totals, "city_support.csv")
    queue = panel[~panel.available].merge(totals[["city_code_2005","n_pre0305","n_post"]],
                                          on="city_code_2005", validate="many_to_one")
    queue["tier"], queue["collection_reason"] = zip(*(priority(r) for r in queue.itertuples()))
    queue["action"] = queue.file_present.map({True:"verify original against official source or replace",
                                               False:"locate full city government work report"})
    # These are catalogue/retrieval leads, not source receipts or recovered speeches.
    leads = {
        (4115, 2003): ("信阳统计年鉴 2003, 特载, 王铁, 市二届人大一次会议",
                       "https://lscangku.com/book_detail?id=110161"),
        (4105, 2005): ("安阳年鉴 2005 / 2006, 董永安. Verify 市十一届人大二次会议.",
                       "https://lscangku.com/book_detail?id=111694"),
        (4111, 2009): ("漯河统计年鉴 2009, 特载, 市五届人大三次会议. Check complete report.",
                       "https://www.tjnjdata.com/Yearbook/luohe-tongji-nianjian-2009.html"),
    }
    queue["retrieval_lead"], queue["catalogue_url"] = zip(*(
        leads.get((r.city_code_2005, r.year), ("", "")) for r in queue.itertuples()
    ))
    search_path = OUT / "priority_2003/collection_status.csv"
    if search_path.exists():
        search = pd.read_csv(search_path)[KEY + ["status", "next_step", "source_url", "delivery_search_open"]]
        search = search.rename(columns={"status": "collection_status"})
        queue = queue.merge(search, on=KEY, how="left", validate="one_to_one")
        searched = queue.collection_status.notna()
        queue.loc[searched, "action"] = queue.loc[searched, "next_step"]
        queue.loc[searched, "catalogue_url"] = queue.loc[searched, "source_url"]
        closed = queue.collection_status.isin(["jurisdiction", "agenda_2003"]) & queue.delivery_search_open.eq(False)
        queue.loc[closed, "tier"] = 9
        queue.loc[closed, "collection_reason"] = queue.loc[closed, "collection_status"].map({
            "jurisdiction": "Later-formed prefecture-level municipality",
            "agenda_2003": "2003 programme recovered from previous year's annual meeting"})
        queue.drop(columns=["next_step", "source_url"], inplace=True)
    write_table(queue.sort_values(["tier","year","province","city_code_2005"]), "collection_queue.csv")
    bins = []
    for target in ["so2_target", "cod_target"]:
        q1, q3 = totals[target].quantile([0.25, 0.75])
        for label, subset in [("lowest quartile", totals[totals[target] <= q1]),
                              ("highest quartile", totals[totals[target] >= q3])]:
            bins.append(dict(target=target, group=label, cities=len(subset), cutoff=q1 if "lowest" in label else q3,
                             available_pre=int(subset.n_pre0305.sum()), eligible_pre=len(subset)*3,
                             available_post=int(subset.n_post.sum()), eligible_post=len(subset)*4,
                             pre_pct=subset.n_pre0305.mean()/3*100, post_pct=subset.n_post.mean()/4*100))
    write_table(pd.DataFrame(bins), "target_selection.csv")
    province = totals.groupby("province").agg(cities=("city_code_2005","size"), candidates_pre=("n_pre0305","sum"),
                                              candidates_post=("n_post","sum")).reset_index()
    province["pre_pct"] = 100*province.candidates_pre/(3*province.cities)
    province["post_pct"] = 100*province.candidates_post/(4*province.cities)
    write_table(province, "province_coverage.csv")
    assert len(panel)==9*len(totals) and int(panel.available.sum())+len(queue)==len(panel)
    print(pd.concat(groups).to_string(index=False))
    print(pd.DataFrame(bins).round(1).to_string(index=False))
    print("Support: 2+ pre03–05, 2+ post; complete 7 years; available 2005, any post:",
          ((totals.n_pre0305>=2)&(totals.n_post>=2)).sum(),
          ((totals.n_pre0305==3)&(totals.n_post==4)).sum(),
          ((totals.ref2005==1)&(totals.n_post>0)).sum())
    print("Henan baseline queue:", queue[(queue.henan_land) & queue.year.between(2003,2005)][KEY+["city_name","flags"]].to_dict("records"))


if __name__ == "__main__":
    main()
