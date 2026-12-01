"""Compare local CnOpenData Word files with the study's annual TXT snapshot."""

import argparse
import csv
import hashlib
import io
import re
import struct
import unicodedata
from pathlib import Path
from xml.etree import ElementTree
from zipfile import ZipFile

import olefile


PROJECT = Path(__file__).resolve().parents[2]
OUTPUT = PROJECT / "output/prefecture_work_reports"
SOURCE = Path.home() / "Downloads/CnOpenData中国各地区政府工作报告文本数据.zip"
WORD = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
# Manually compared mentions in the Yan'an corpus. Each pair is checked before export.
EVIDENCE = {
    2005: ("2005年3月26日在延安市第二届人民代表大会第五次会议上", "气体分懈", "气体分馏"),
    2006: ("2006年2月22日在延安市第二届人民代表大会第六次会议上", "生产总值达到1370.62亿元", "生产总值达到370.62亿元"),
    2007: ("2007年4月10日在延安市第三届人民代表大会第一次会议上", "移动和固定—4—电话用户", "移动和固定电话用户"),
    2008: ("2008年经济社会发展的主要目标任务", "煤肝石电厂", "煤矸石电厂"),
    2009: ("2009年2月23日在延安市第三届人民代表大会第四次会议上", "一批王业项目开工", "一批工业项目开工"),
}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def doc_text(raw):
    # Word 97-2003 FIB, CLX, PlcPcd. Read the main story, in logical piece
    # order. Reject compression or alternate record layouts outside this sample.
    with olefile.OleFileIO(io.BytesIO(raw)) as ole:
        word = ole.openstream("WordDocument").read()
        if struct.unpack_from("<HH", word) != (0xA5EC, 0xC1):
            raise ValueError("Unsupported Word FIB")
        table_name = "1Table" if word[11] & 2 else "0Table"
        table = ole.openstream(table_name).read()
    offset, size = struct.unpack_from("<II", word, 418)
    clx = table[offset:offset + size]
    if clx[:1] != b"\x02" or struct.unpack_from("<I", clx, 1)[0] != size - 5:
        raise ValueError("Unsupported Word piece-table layout")
    table = clx[5:]
    count, remainder = divmod(len(table) - 4, 12)
    if remainder:
        raise ValueError("Malformed Word piece table")
    edges = struct.unpack_from(f"<{count + 1}I", table)
    total = struct.unpack_from("<I", word, 76)[0]
    chunks = []
    for i in range(count):
        nchar = min(total, edges[i + 1]) - edges[i]
        if nchar <= 0:
            break
        start = struct.unpack_from("<I", table, 4 * len(edges) + 8 * i + 2)[0]
        if start & 0xC0000000:
            raise ValueError("Expected uncompressed UTF-16LE Word piece")
        chunks.append(word[start:start + 2 * nchar])
    body = b"".join(chunks)
    if len(body) != 2 * total:
        raise ValueError("Incomplete main story")
    return body.decode("utf-16le")


def docx_text(raw):
    with ZipFile(io.BytesIO(raw)) as doc:
        xml = ElementTree.fromstring(doc.read("word/document.xml"))
    paragraphs = []
    for paragraph in xml.iter(WORD + "p"):
        parts = []
        for part in paragraph.iter():
            if part.tag == WORD + "t":
                parts.append(part.text or "")
            elif part.tag in (WORD + "br", WORD + "cr"):
                parts.append("\n")
            elif part.tag == WORD + "tab":
                parts.append("\t")
        paragraphs.append("".join(parts))
    return "\n".join(paragraphs)


def compact(text):
    return "".join(unicodedata.normalize("NFKC", text).split())


def shingles(text):
    characters = re.sub(r"[^\u3400-\u9fff0-9]", "", compact(text))
    return {characters[i:i + 12] for i in range(len(characters) - 11)}


def run(source, snapshot, dest):
    dest.mkdir(parents=True, exist_ok=True)
    texts = dest / "texts"
    texts.mkdir(exist_ok=True)
    archives = {
        "supplement": (source, digest(source.read_bytes())),
        "primary": (snapshot, digest(snapshot.read_bytes())),
    }
    rows = []
    with ZipFile(source) as supplement, ZipFile(snapshot) as primary:
        for member in sorted(supplement.namelist()):
            match = re.search(r"/市级/([^/]+)/(200[2-9]|2010)\.(docx?)$", member)
            if not match:
                continue
            city, label, fmt = match.groups()
            year = int(label)
            matches = [n for n in primary.namelist() if n.endswith(f"-{city}{year}.txt") and n.startswith(f"{year}/")]
            if len(matches) > 1:
                raise ValueError(f"Multiple primary candidates for {city} {year}")
            raw = supplement.read(member)
            base = primary.read(matches[0]) if matches else b""
            base_text = base.decode("utf-8-sig")
            body = doc_text(raw) if fmt == "doc" else docx_text(raw)
            body = "\n".join(line.strip() for line in body.splitlines() if line.strip())
            a, b = shingles(base_text), shingles(body)
            overlap = len(a & b) / len(b) if b else None
            status = "near_identical_existing_text"
            identity = city_evidence = meeting_date = old = new = relative = body_sha = ""
            if not matches:
                status = "unmatched_source_requires_identity_review"
            elif not b:
                status = "image_only_companion_primary_text_exists"
            elif city == "延安市" and year in EVIDENCE:
                identity, old, new = EVIDENCE[year]
                city_evidence = "建设富裕延安、实力延安、生态延安" if year == 2008 else "延安市"
                primary_date = re.search(rf"{year}年\d{{1,2}}月\d{{1,2}}日在延安市", compact(base_text))
                if not primary_date:
                    raise ValueError(f"Missing meeting date from primary copy for {city} {year}")
                meeting_date = primary_date.group().split("日")[0] + "日"
                if not all((compact(identity) in compact(body), compact(old) in compact(base_text),
                            compact(new) in compact(body), city_evidence in compact(body),
                            "各位代表" in body, "向大会" in body)):
                    raise ValueError(f"Check reviewed evidence for {city} {year}")
                status = "alternative_transcription_for_passage_review"
                path = texts / f"{city}_{year}.txt"
                encoded = (body + "\n").encode("utf-8")
                path.write_bytes(encoded)
                relative, body_sha = path.relative_to(dest).as_posix(), digest(encoded)
            elif (city, year) in {("盘锦市", 2010), ("延安市", 2010)}:
                status = "minor_wording_variants_keep_primary"
            elif overlap < .999:
                status = "review_unresolved_variant"
            rows.append(dict(city=city, year=year, status=status, primary_member=matches[0] if matches else "",
                             supplement_member=member, primary_member_sha256=digest(base) if matches else "",
                             supplement_member_sha256=digest(raw), overlap_fraction_12grams=f"{overlap:.6f}" if b else "",
                             city_year_evidence=identity, city_evidence=city_evidence,
                             meeting_date_from_primary_header=meeting_date, primary_reading=old, supplement_reading=new,
                             alternative_text_path=relative, alternative_text_sha256=body_sha))
    if not rows:
        raise ValueError("No municipal Word reports found")
    with (dest / "comparison.csv").open("w", encoding="utf-8-sig", newline="") as csvfile:
        writer = csv.DictWriter(csvfile, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    with (dest / "sources.csv").open("w", encoding="utf-8-sig", newline="") as csvfile:
        writer = csv.writer(csvfile)
        writer.writerow(["collection", "archive_path", "archive_sha256"])
        for key, (path, fingerprint) in archives.items():
            writer.writerow([key, path.resolve(), fingerprint])
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--supplement", type=Path, default=SOURCE)
    parser.add_argument("--snapshot", type=Path, default=OUTPUT / "source_txt_2002_2010.zip")
    parser.add_argument("--out", type=Path, default=OUTPUT / "local_supplement")
    args = parser.parse_args()
    results = run(args.supplement, args.snapshot, args.out)
    for flag in sorted({row["status"] for row in results}):
        print(flag, sum(row["status"] == flag for row in results))
