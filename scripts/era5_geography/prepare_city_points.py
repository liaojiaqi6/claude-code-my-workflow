"""Construct city-seat settlement coordinates for the project's 2005 city register."""
import csv
import hashlib
import json
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT / "output/era5_ventilation_20261201/geography"
SOURCES = HERE / "sources"
SERVICE = "https://services1.arcgis.com/oC086ufSSQ6Avnw2/ArcGIS/rest/services/china/FeatureServer"

# These named seats have a different urban-settlement label in the historical
# map. Keys refer to the project's 2005 prefectures, values to point ADCODE99.
LEGACY = {
    "1100": 110100, "1200": 120100, "3100": 310100, "5000": 500100,
    "1407": 142401, "1411": 142331, "1506": 152701, "1507": 152101,
    "1508": 152801, "1509": 152601, "3417": 342901, "3418": 342501,
    "4211": 422103, "5117": 513021, "5307": 533221, "6110": 612501,
    "6210": 622801, "6540": 654101, "3610": 362502,
}

# Independently selected populated-place entries for seats absent from the
# prefectural point layers or where an earlier settlement is inappropriate.
GEONAMES = {
    "2207": 2035399, "3212": 1793505, "3213": 1793771, "3310": 8400694,
    "3416": 1816234, "3712": 1804591, "4210": 1805540, "4213": 1793879,
    "4451": 1815395, "4452": 1797121, "4453": 1785725, "4506": 12269572,
    "4508": 1809532, "4511": 7576887, "4513": 1804609, "4514": 12159964,
    "5114": 1800818, "5116": 1799194, "5119": 11995100, "5120": 1783683,
    "6212": 11778484, "6405": 1784285, "6542": 1529167, "6543": 1529651,
    "2301": 12462972, "3602": 1805680, "4106": 13257948, "4311": 1786217,
    "5325": 13512502, "5333": 1280703, "6102": 7064006,
    "6230": 1808181, "6322": 13512504,
}

OSM_BUILDINGS = {
    "3601": ("nanchang", "way", "222091065", "222091065"),
    "3704": ("zaozhuang", "way", "323038662", "323038662"),
    "3705": ("dongying", "way", "978347770", "978347770"),
    "4103": ("luoyang", "way", "975460214", "975460214"),
    "4301": ("changsha", "way", "757298188", "757298188"),
    "4403": ("shenzhen", "relation", "10837975", ""),
    "5201": ("guiyang", "relation", "16142881", "1193319629"),
}


def mapped_building(city):
    label, objtype, object_id, outerway = OSM_BUILDINGS[city]
    data = ET.parse(SOURCES / f"osm_{label}.xml").getroot()
    entity = data.find(f"{objtype}[@id='{object_id}']")
    tags = {tag.get("k"): tag.get("v") for tag in entity.findall("tag")}
    outer_ids = [outerway] if objtype == "way" else [
        member.get("ref") for member in entity.findall("member") if member.get("role") == "outer"]
    coordinates = {n.get("id"): (float(n.get("lon")), float(n.get("lat"))) for n in data.findall("node")}
    perimeter = [coordinates[n.get("ref")] for outer_id in outer_ids
                 for n in data.find(f"way[@id='{outer_id}']").findall("nd")]
    xs, ys = zip(*perimeter)
    return {"point_code": object_id, "seat_name": tags["name"], "point_pinyin": "",
            "latitude": (min(ys) + max(ys)) / 2, "longitude": (min(xs) + max(xs)) / 2,
            "source_ref": f"https://www.openstreetmap.org/{objtype}/{object_id}",
            "source_vintage": "OSM snapshot 2026-12-01; seat history separately cited",
            "coordinate_source": "Midpoint of city-government building footprint bounds (OpenStreetMap contributors)"}


def csv_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def historical_map():
    records = {}
    for layer in (0, 1):
        raw = json.loads((SOURCES / f"res{layer+1}_4m.geojson").read_text(encoding="utf-8"))
        for feature in raw["features"]:
            row = feature["properties"]
            code = row["ADCODE99"]
            name = (row["NAME"] or "").encode("latin1", errors="replace").decode("gbk", errors="replace")
            lon, lat = feature["geometry"]["coordinates"]
            records[code] = {
                "point_code": str(code), "seat_name": name, "point_pinyin": row["PINYIN"],
                "latitude": lat, "longitude": lon,
                "source_ref": f"{SERVICE}/{layer}/{row['FID']}",
                "source_vintage": "Historical 1:4m seat layer; ADCODE93/ADCODE99. Individual survey year unspecified.",
                "coordinate_source": "National 1:4m historical government-seat settlement point",
            }
    return records


def gazetteer():
    wanted = set(GEONAMES.values())
    result = {}
    with zipfile.ZipFile(SOURCES / "geonames_CN.zip") as archive, archive.open("CN.txt") as stream:
        for line in stream:
            row = line.decode("utf-8").rstrip("\r\n").split("\t")
            if int(row[0]) not in wanted:
                continue
            assert row[6] == "P" and row[8] == "CN"
            result[int(row[0])] = {
                "point_code": row[0], "seat_name": row[1], "point_pinyin": row[2],
                "latitude": float(row[4]), "longitude": float(row[5]),
                "source_ref": f"https://www.geonames.org/{row[0]}/",
                "source_vintage": f"GeoNames snapshot 2026-12-01; record last edited {row[18]}",
                "coordinate_source": "GeoNames seat settlement (" + row[7] + ")",
            }
    assert result.keys() == wanted
    return result


def build():
    register = csv_rows(ROOT / "output/geography_2005_audit/preparation/target_register_verified.csv")
    history, towns = historical_map(), gazetteer()
    notes = {r["city"]: r for r in csv_rows(Path(__file__).with_name("seat_exceptions.csv"))}
    output = []
    for target in register:
        city = target["city"]
        historical = target["city_name_2005"]
        if city in OSM_BUILDINGS:
            point = mapped_building(city)
            method = "mapped building at documented historical seat"
        elif city in GEONAMES:
            point = towns[GEONAMES[city]]
            method = "named seat settlement in external gazetteer"
        elif city in LEGACY:
            point = history[LEGACY[city]]
            method = "historical seat name or code concordance"
        else:
            candidates = [rec for code, rec in history.items() if str(code)[:4] == city]
            method = "historical prefecture code"
            if not candidates:
                candidates = [rec for code, rec in history.items() if str(code)[:2] == city[:2]
                              and rec["seat_name"] in (historical, historical.removesuffix("市"))]
                method = "historical seat name and province"
            if len(candidates) != 1:
                raise ValueError(f"{city} {historical}: {candidates!r}")
            point = candidates[0]
        if not (73 < point["longitude"] < 135 and 18 < point["latitude"] < 54):
            raise ValueError((city, point))
        extra = notes.get(city, {})
        output.append(dict(city=city, city_name=target["city_name"], latitude=round(point["latitude"], 7),
                           longitude=round(point["longitude"], 7), source_ref=point["source_ref"],
                           city_name_2005=historical, seat_name=point["seat_name"], point_pinyin=point["point_pinyin"],
                           point_code=point["point_code"], match_method=method, coordinate_source=point["coordinate_source"],
                           source_vintage=point["source_vintage"], seat_note=extra.get("seat_note", ""),
                           seat_history_ref=extra.get("seat_history_ref", "")))
    assert len(output) == len({r["city"] for r in output}) == 330
    assert len({(r["latitude"], r["longitude"]) for r in output}) == 330
    with (HERE / "city_points.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(output[0]))
        writer.writeheader()
        writer.writerows(output)
    print(dict(Counter(rec["match_method"] for rec in output)))
    print("city_points.csv SHA256", hashlib.sha256((HERE / "city_points.csv").read_bytes()).hexdigest())


if __name__ == "__main__":
    build()
