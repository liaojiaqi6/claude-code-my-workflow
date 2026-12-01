"""Build reproducible 2007–2010 industrial land contract cells from the three Stata partitions."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import unicodedata

import numpy as np
import pandas as pd
import pyreadstat


ROOT = Path(__file__).resolve().parents[1]
ROSTER = ROOT / "output/land_use_target_screen_2001_2010/city_screen.csv"
DICTIONARY = ROOT / "Data/reference/industry_2002/gb2002_official_codes.csv"
OUT = ROOT / "output/prefecture_land_industry/cells"
CITY = "city_code_2005"
YEARS = list(range(2007, 2011))
YEAR_KEYS = [CITY, "year"]
MONTH_KEYS = [CITY, "year", "month"]
GENERIC = {"", "其它", "其他", "制造业", "其他制造业", "行业分类", "-1"}
PAID = {"协议出让", "挂牌出让", "拍卖出让", "招标出让"}
# Each right-hand name is an official GB/T 4754–2002 division title.
ALIASES = {
    "造纸及纸质品业": "造纸及纸制品业",
    "通讯设备、计算机及其他电子设备制造业": "通信设备、计算机及其他电子设备制造业",
    "皮革、毛皮、羽毛(绒)及其制造业": "皮革、毛皮、羽毛(绒)及其制品业",
    "印刷业和记录媒体的复制": "印刷业和记录媒介的复制",
}


def normalize(label):
    return "".join(unicodedata.normalize("NFKC", label).split())


def repair(series):
    # The Latin-1-labelled Stata strings transport UTF-8 bytes unchanged.
    labels = {s: s.encode("latin1").decode("utf8") for s in series.dropna().unique()}
    return series.map(labels).fillna("")


def official_divisions():
    ref = pd.read_csv(DICTIONARY, dtype={"code": str})
    ref["normalized"] = ref.name.map(normalize)
    ref["division"] = ref.code.str[:2].astype(int)
    index = ref.groupby("normalized").division
    mapping = index.first()[index.nunique().eq(1)].to_dict()
    label_levels = ref.groupby("normalized")["level"].min().to_dict()
    divisions = ref.loc[ref.level.eq(2)].set_index("division").name.to_dict()
    for raw, name in ALIASES.items():
        assert raw not in mapping and divisions[mapping[normalize(name)]] == name
    return mapping, divisions, label_levels


def read_part(path, roster):
    cols = ["contract_date", "city_code", "purpose", "purposeclassification", "classification",
            "supply", "area", "supervise_number"]
    raw, _ = pyreadstat.read_dta(str(path), usecols=cols, encoding="latin1")
    date_text = raw.contract_date.fillna("").str.split(" ", n=1).str[0].str.replace("-", "/", regex=False)
    select = date_text.str[:4].isin([str(y) for y in YEARS])
    city = pd.to_numeric(raw.city_code, errors="coerce").floordiv(100)
    select &= city.isin(roster[CITY])
    data = raw.loc[select].copy()
    date = pd.to_datetime(date_text[select], format="%Y/%m/%d", errors="raise")
    data[CITY] = city[select].astype(int)
    data["year"], data["month"] = date.dt.year, date.dt.month
    monthly = data.groupby(MONTH_KEYS).size().rename("all_contracts").reset_index()
    use = repair(data.purpose).str.contains("工业用地", regex=False)
    use |= repair(data.purposeclassification).str.contains("工业用地", regex=False)
    ind = data.loc[use, MONTH_KEYS + ["supervise_number", "area"]].copy()
    ind["buyer_label"] = repair(data.loc[use, "classification"])
    ind["supply"] = repair(data.loc[use, "supply"])
    return monthly, ind, {"path": str(path), "bytes": path.stat().st_size, "raw_rows": len(raw),
                          "matched_rows": len(data), "industrial_rows": len(ind)}


def link_buyers(ind, mapping, divisions, label_levels):
    labels = ind[["buyer_label"]].drop_duplicates().copy()
    labels["normalized"] = labels.buyer_label.map(normalize)
    labels["alias_target"] = labels.normalized.map(ALIASES)
    labels["code_key"] = labels.alias_target.fillna(labels.normalized)
    labels["industry"] = labels.code_key.map(mapping).astype("Int64")
    labels.loc[labels.normalized.isin(GENERIC), "industry"] = pd.NA
    labels["official_division_name"] = labels.industry.map(divisions)
    labels["coarsest_official_label_level"] = labels.code_key.map(label_levels).where(labels.industry.notna())
    labels["method"] = np.select([labels.normalized.isin(GENERIC), labels.alias_target.notna(),
                                  labels.industry.notna()], ["generic", "reviewed alias", "exact"],
                                 default="unmatched")
    result = ind.merge(labels, on="buyer_label", validate="many_to_one")
    result["is_manufacturing"] = result.industry.between(13, 43).fillna(False)
    result["is_nonmanufacturing"] = result.industry.notna() & ~result.is_manufacturing
    result["is_paper_alias"] = result.normalized.eq("造纸及纸质品业")
    result["is_valid_area"] = np.isfinite(result.area) & result.area.gt(0)
    result["area_observed"] = result.area.where(result.is_valid_area, 0.0)
    assert result.supervise_number.notna().all() and result.supervise_number.is_unique
    use_summary = result.groupby("buyer_label", dropna=False).agg(
        contracts=("year", "size"), area_observed=("area_observed", "sum")).reset_index()
    return result, labels.merge(use_summary, on="buyer_label").sort_values("contracts", ascending=False)


def coverage(data, all_month, roster):
    x = data.copy()
    x["unknown"] = x.industry.isna()
    x["unknown_area"] = x.area_observed.where(x.unknown, 0)
    x["mfg_area"] = x.area_observed.where(x.is_manufacturing, 0)
    x["invalid"] = ~x.is_valid_area
    metrics = {"industrial_contracts": ("year", "size"), "industrial_area_observed": ("area_observed", "sum"),
               "mapped_manufacturing": ("is_manufacturing", "sum"),
               "mapped_manufacturing_area_observed": ("mfg_area", "sum"),
               "known_nonmanufacturing": ("is_nonmanufacturing", "sum"), "unknown_contracts": ("unknown", "sum"),
               "unknown_area_observed": ("unknown_area", "sum"), "paper_alias_contracts": ("is_paper_alias", "sum"),
               "area_missing_n": ("invalid", "sum")}
    months = pd.MultiIndex.from_product([roster[CITY], YEARS, range(1, 13)], names=MONTH_KEYS)
    by_month = x.groupby(MONTH_KEYS).agg(**metrics).join(all_month, how="outer").reindex(months).fillna(0)
    for col in by_month:
        if col not in ["industrial_area_observed", "mapped_manufacturing_area_observed", "unknown_area_observed"]:
            by_month[col] = by_month[col].astype(int)
    by_year = by_month.groupby(level=YEAR_KEYS).sum()
    for metric in ["all_contracts", "industrial_contracts", "mapped_manufacturing"]:
        by_year["months_" + metric] = by_month[metric].gt(0).groupby(level=YEAR_KEYS).sum()
    by_year["balanced_industry_reporting"] = by_year.mapped_manufacturing.gt(0).groupby(level=CITY).transform("all")
    assert (by_year.industrial_contracts == by_year.mapped_manufacturing + by_year.known_nonmanufacturing
            + by_year.unknown_contracts).all()
    return by_year.reset_index().merge(roster, on=CITY, validate="many_to_one"), by_month.reset_index()


def build_cells(data, city_year, divisions):
    mfg = data.loc[data.is_manufacturing].copy()
    mfg["industry"] = mfg.industry.astype(int)
    mfg["count"] = 1
    mfg["invalid"] = ~mfg.is_valid_area
    positive = mfg.area.where(mfg.is_valid_area)
    cap = positive.groupby(mfg.year).quantile(.99)
    mfg["winsor"] = positive.clip(upper=mfg.year.map(cap)).fillna(0)
    metrics = {"contracts": ("count", "sum"), "area": ("area_observed", "sum"),
               "area_missing_n": ("invalid", "sum"), "area_winsor": ("winsor", "sum")}
    alternatives = {"paid": mfg.supply.isin(PAID), "exact": mfg.method.eq("exact"),
                    "paper_unfixed": ~mfg.is_paper_alias}
    for name, mask in alternatives.items():
        mfg[name + "_contracts"] = mask.astype(int)
        mfg[name + "_area"] = mfg.area_observed.where(mask, 0)
        mfg[name + "_area_missing_n"] = mask & mfg.invalid
        for suffix in ["_contracts", "_area", "_area_missing_n"]:
            metrics[name + suffix] = (name + suffix, "sum")
    supported = city_year.loc[city_year.mapped_manufacturing.gt(0)].drop(
        columns=["all_contracts", "area_missing_n"])
    grid = supported.merge(pd.DataFrame({"industry": [i for i in divisions if 13 <= i <= 43]}), how="cross")
    annual = grid.merge(mfg.groupby(YEAR_KEYS + ["industry"]).agg(**metrics).reset_index(),
                        on=YEAR_KEYS + ["industry"], how="left", validate="one_to_one")
    annual[list(metrics)] = annual[list(metrics)].fillna(0)
    for col in metrics:
        if col.endswith("contracts") or col.endswith("_n"):
            annual[col] = annual[col].astype(int)
    monthly = mfg.groupby(MONTH_KEYS + ["industry"]).agg(
        contracts=("count", "sum"), area=("area_observed", "sum"), area_missing_n=("invalid", "sum"),
        paid_contracts=("paid_contracts", "sum"), paid_area=("paid_area", "sum"),
        paid_area_missing_n=("paid_area_missing_n", "sum")).reset_index()
    assert monthly.contracts.sum() == annual.contracts.sum() == len(mfg)
    assert np.isclose(monthly.area.sum(), annual.area.sum())
    annual["area_positive_sum"] = annual.area
    annual.loc[annual.area_missing_n.gt(0), ["area", "area_winsor"]] = np.nan
    monthly.loc[monthly.area_missing_n.gt(0), "area"] = np.nan
    monthly.loc[monthly.paid_area_missing_n.gt(0), "paid_area"] = np.nan
    for name in alternatives:
        annual.loc[annual[name + "_area_missing_n"].gt(0), name + "_area"] = np.nan
    return annual.sort_values(YEAR_KEYS + ["industry"]), monthly, cap.rename("parcel_area_p99").reset_index()


def write_csv(data, name):
    dest = OUT / (name + ".csv")
    staged = OUT / (name + ".csv.tmp")
    data.to_csv(staged, index=False, encoding="utf-8-sig")
    os.replace(staged, dest)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--land-dir", type=Path, default=Path(os.environ.get("LAND_DATA_DIR", "D:/PhDPaper/shared/data")))
    args = parser.parse_args()
    mapping, divisions, label_levels = official_divisions()
    roster = pd.read_csv(ROSTER, usecols=[CITY, "province", "so2_target", "cod_target", "boundary_flag"])
    assert roster[CITY].is_unique and roster.notna().all().all()
    rows, months, inputs = [], [], []
    for i in range(1, 4):
        path = args.land_dir / f"land{i}.dta"
        month, row, meta = read_part(path, roster)
        print(f"{path.name}: {meta['matched_rows']} matched, {len(row)} industrial", flush=True)
        rows.append(row)
        months.append(month)
        inputs.append(meta)
    industrial, crosswalk = link_buyers(pd.concat(rows, ignore_index=True), mapping, divisions, label_levels)
    city_year, city_month = coverage(industrial, pd.concat(months).groupby(MONTH_KEYS).all_contracts.sum(), roster)
    annual, monthly, caps = build_cells(industrial, city_year, divisions)
    yearly = city_year.groupby("year").sum(numeric_only=True)[[
        "all_contracts", "industrial_contracts", "mapped_manufacturing", "known_nonmanufacturing",
        "unknown_contracts", "unknown_area_observed", "industrial_area_observed",
        "mapped_manufacturing_area_observed", "paper_alias_contracts", "area_missing_n"]].reset_index()
    assert annual.contracts.sum() == yearly.mapped_manufacturing.sum()
    assert annual.contracts.sum() - annual.paper_unfixed_contracts.sum() == yearly.paper_alias_contracts.sum()
    industry_year = annual.groupby(["year","industry"], as_index=False).agg(
        contracts=("contracts","sum"), paid_contracts=("paid_contracts","sum"),
        missing_area_records=("area_missing_n","sum"), observed_positive_area=("area_positive_sum","sum"),
        cells_with_missing_area=("area", lambda values: int(values.isna().sum())))
    # Distinguish a division label from four-digit project eligibility under the 2009 price rule.
    discount_granularity = crosswalk.loc[crosswalk.industry.isin([13,14,15,17,18,19,20])].groupby(
        ["industry","coarsest_official_label_level"],as_index=False).agg(
        contracts=("contracts","sum"), area_observed=("area_observed","sum"))
    historical = pd.read_csv(ROOT / "output/prefecture_land_listing/audit/tables/target_city_year_coverage.csv")
    historic_counts = historical.set_index("year").loc[YEARS, "contracts"].to_numpy()
    assert np.array_equal(yearly.all_contracts, historic_counts)
    OUT.mkdir(exist_ok=True, parents=True)
    for frame, name in [(annual,"city_industry_year"), (monthly,"city_industry_month_sparse"),
                        (city_month,"city_month_coverage"), (city_year,"city_year_coverage"),
                        (crosswalk,"industry_crosswalk"), (yearly,"coverage_by_year"), (caps,"area_winsor_caps"),
                        (industry_year,"industry_year_coverage"), (discount_granularity,"discount_label_granularity")]:
        write_csv(frame, name)
    manifest = {"source": inputs, "GB_sha256": hashlib.sha256(DICTIONARY.read_bytes()).hexdigest(),
                "roster_sha256": hashlib.sha256(ROSTER.read_bytes()).hexdigest(),
                "pyreadstat": pyreadstat.__version__, "pandas": pd.__version__, "numpy": np.__version__,
                "manufacturing_contracts": len(industrial.loc[industrial.is_manufacturing]),
                "supported_city_years": int(city_year.mapped_manufacturing.gt(0).sum()),
                "balanced_cities": int(city_year.loc[city_year.balanced_industry_reporting,CITY].nunique())}
    (OUT / "input_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2),encoding="utf8")
    print(yearly.to_string(index=False))
    print(json.dumps({k: v for k, v in manifest.items() if k != "source"}, ensure_ascii=False))


if __name__ == "__main__":
    main()
