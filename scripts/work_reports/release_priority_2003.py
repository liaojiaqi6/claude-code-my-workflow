"""Reconcile the 26-city search and catalogue full documents by actual delivery date."""
import csv
import hashlib
import io
from datetime import date
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "output/prefecture_work_reports/priority_2003"
DELIVERED = {"verified_full_text", "verified_archive"}
FULL = DELIVERED | {"agenda_2003"}
STATUS = FULL | {"lead_only", "jurisdiction", "unresolved"}
SAVED_REFERENCES = {"1302": "1302_congress_chronicle.html", "3201": "2003_anthology_notice.pdf",
                    "5301": "5301_session_excerpt.html", "6205": "6205_yearbook_entry.html"}
ROUND2 = BASE / "round2"


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def write(name, rows, fields):
    with (BASE / name).open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def original_bytes(row):
    path = ROOT / row["raw_path"]
    if path.suffix.lower() == ".zip":
        with ZipFile(path) as archive:
            return archive.read(row["archive_member"]), Path(row["archive_member"]).suffix
    return path.read_bytes(), path.suffix


def csv_bytes(fields, rows):
    stream = io.StringIO(newline="")
    writer = csv.DictWriter(stream, fieldnames=fields, extrasaction="ignore")
    writer.writeheader()
    writer.writerows(rows)
    return stream.getvalue().encode("utf-8-sig")


def package_documents(docs, destination):
    """Include each source beside its transcript, including the original misfiled archive member."""
    package_rows = []
    payload = {}
    for r in docs:
        prefix = f"{r['city_code_2005']}_{r.get('delivery_date') or r['report_year']}"
        raw, suffix = original_bytes(r)
        src, txt = f"sources/{prefix}{suffix}", f"transcripts/{prefix}.txt"
        payload[src], payload[txt] = raw, (ROOT / r["text_path"]).read_bytes()
        packed = {**r, "raw_path": src, "text_path": txt}
        if r.get("corroboration_path"):
            evidence = ROOT / r["corroboration_path"]
            packed["corroboration_path"] = f"corroboration/{prefix}/{evidence.name}"
            payload[packed["corroboration_path"]] = evidence.read_bytes()
        if r.get("excerpt_comparison_path"):
            index_path = ROOT / r["excerpt_comparison_path"]
            excerpts = read(index_path)
            for excerpt in excerpts:
                item = ROOT / excerpt["local_record"]
                data = item.read_bytes()
                assert digest(data) == excerpt["raw_record_sha256"]
                excerpt["local_record"] = f"corroboration/{prefix}/{item.name}"
                payload[excerpt["local_record"]] = data
            packed["excerpt_comparison_path"] = f"corroboration/{prefix}/{index_path.name}"
            payload[packed["excerpt_comparison_path"]] = csv_bytes(excerpts[0].keys(), excerpts)
        package_rows.append(packed)
    with (BASE / "manifest.csv").open(encoding="utf-8-sig", newline="") as handle:
        fields = next(csv.reader(handle))
    payload["manifest.csv"] = csv_bytes(fields, package_rows)
    with ZipFile(destination, "w") as package:
        for name, data in sorted(payload.items()):
            package.writestr(ZipInfo(name), data, compress_type=ZIP_DEFLATED)


def main():
    roster = read(BASE / "original_26.csv")
    cases = [r for region in ("north", "east", "south", "west")
             for r in read(BASE / region / "ledger.csv")]
    by_code = {r["city_code_2005"]: r for r in cases}
    assert len(cases) == len(by_code) == len(roster) == 26
    assert set(by_code) == {r["city_code_2005"] for r in roster}
    first_open = {code for code, r in by_code.items() if r["status"] in {"lead_only", "unresolved"}}
    revisits = [r for region in ("anthology", "central_west", "coastal_west", "north_south")
                for r in read(ROUND2 / region / "ledger.csv")]
    updated = {r["city_code_2005"]: r for r in revisits}
    assert len(revisits) == len(updated) == len(first_open) == 21 and set(updated) == first_open
    ordered = []
    for original in roster:
        r = by_code[original["city_code_2005"]]
        assert r["city_name"] == original["city_name"] and r["status"] in STATUS
        assert r["evidence"] and r["next_step"]
        r["supporting_url"] = r.get("supporting_url") or r.get("secondary_source_url", "")
        name = SAVED_REFERENCES.get(r["city_code_2005"])
        if name:
            r["reference_path"] = (BASE / "references" / name).relative_to(ROOT).as_posix()
        elif r["status"] not in FULL:
            r["reference_path"] = r.get("raw_path", "")
        if r["city_code_2005"] in updated:
            follow = updated[r["city_code_2005"]]
            assert follow["city_name"] == r["city_name"] and follow["evidence"] and follow["next_step"]
            assert follow["status"] in STATUS
            r["first_search_status"], r["first_source_url"] = r["status"], r.get("source_url", "")
            r["first_source_title"], r["first_reference_path"] = r.get("source_title", ""), r.get("reference_path", "")
            r.update({k: v for k, v in follow.items() if v})
            if follow.get("raw_path") and r["status"] not in FULL:
                r["reference_path"] = follow["raw_path"]
        # Sanming's municipal archive dates the adjacent regular sittings to Dec 2002 and Feb 2004.
        # An early programme elsewhere can coexist with a later speech delivered during 2003.
        r["delivery_search_open"] = (r["status"] in {"unresolved", "lead_only"} or
                                     (r["status"] == "agenda_2003" and r["city_code_2005"] != "3504"
                                      and r.get("adjacent_sittings_verified") != "true"))
        if r.get("reference_path"):
            r["reference_sha256"] = digest((ROOT / r["reference_path"]).read_bytes())
        ordered.append({**original, **r})
    docs = [dict(r) for r in ordered if r["status"] in FULL]
    docs += read(BASE / "west/companions.csv")
    for companion_file in sorted(ROUND2.glob("*/companions.csv")):
        docs.extend(read(companion_file))
    for r in docs:
        r["agenda_year"] = int(r["agenda_year"])
        if r.get("delivery_date"):
            r["report_year"] = date.fromisoformat(r["delivery_date"]).year
        else:
            first = date.fromisoformat(r["delivery_earliest"])
            last = date.fromisoformat(r["delivery_latest"])
            assert first <= last and first.year == last.year
            r["report_year"] = first.year
        if r["status"] == "agenda_2003":
            assert r["agenda_year"] == 2003 and r["report_year"] != 2003
            r["status"] = "verified_full_text"
        text = (ROOT / r["text_path"]).read_bytes()
        decoded = text.decode("utf-8-sig")
        assert r["speaker"]
        if r["speaker"] not in "".join(decoded[:500].split()):
            assert r["status"] == "verified_archive" and r.get("corroboration_path")
            assert (ROOT / r["corroboration_path"]).is_file()
        source_bytes, _ = original_bytes(r)
        if r["status"] == "verified_archive":
            r["source_role"] = r.get("source_role") or "Archive member supplies speech. Linked catalogue corroborates meeting."
        else:
            r["source_role"] = r.get("source_role") or "Municipal publication supplies full speech."
        for field, data in (("raw_sha256", source_bytes), ("text_sha256", text)):
            if r.get(field) and r[field] != digest(data):
                raise ValueError(f"Checksum changed for {r['text_path']}")
            r[field] = digest(data)
        r["nonspace_chars"] = len("".join(decoded.split()))
        assert r["nonspace_chars"] > 3500
    assert len({(r["city_code_2005"], r["report_year"]) for r in docs}) == len(docs)
    assert len({r["text_sha256"] for r in docs}) == len(docs)
    fields = ["city_code_2005", "city_name", "year", "status", "delivery_date", "agenda_year",
              "source_title", "source_url", "supporting_url", "holding_url", "evidence", "next_step",
              "raw_path", "text_path", "reference_path", "reference_sha256",
              "speaker", "delivery_earliest", "delivery_latest", "delivery_search_open",
              "first_search_status", "first_source_url", "first_source_title", "first_reference_path",
              "file_present", "flags", "n_pre0305", "n_post"]
    for r in ordered:
        if r["status"] in DELIVERED:
            doc = next(d for d in docs if d["text_path"] == r["text_path"])
            assert doc["report_year"] == 2003
            r.update(delivery_date=doc.get("delivery_date", ""), agenda_year=doc["agenda_year"])
    write("collection_status.csv", ordered, fields)
    write("round2/collection_results.csv", [r for r in ordered if r["city_code_2005"] in first_open], fields)
    write("open_requests.csv", [r for r in ordered if r["delivery_search_open"]], fields)
    docs.sort(key=lambda r: (r["city_code_2005"], r["report_year"]))
    write("manifest.csv", docs,
          ["city_code_2005", "city_name", "report_year", "delivery_date", "agenda_year", "speaker",
           "status", "source_title", "source_url", "source_role", "raw_path", "archive_member",
           "raw_sha256", "text_path", "text_sha256", "nonspace_chars", "delivery_earliest", "delivery_latest",
           "corroboration_path", "excerpt_comparison_path", "evidence"])
    package_documents(docs, BASE / "collected_reports.zip")
    package_documents([r for r in docs if r["city_code_2005"] in first_open], ROUND2 / "recovered_documents.zip")
    print(f"{len(ordered)} cities, {len(docs)} verified documents across delivery years.")


if __name__ == "__main__":
    main()
