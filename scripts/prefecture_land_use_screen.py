"""Aggregate completed paid grants for coverage checks. Run from the project root."""
from pathlib import Path
import os
import numpy as np
import pandas as pd
import pyreadstat

OUT = Path(__file__).resolve().parents[1] / "output/land_use_target_screen_2001_2010"
OUT.mkdir(parents=True, exist_ok=True)
RAW = Path(os.getenv("LAND_DATA_DIR", "D:/PhDPaper/shared/data"))
BASE = Path("output/prefecture_land_yearbooks")
targets = pd.read_csv("output/prefecture_so2_cod/preflight/tables/city_samples.csv")
targets = targets.loc[targets.complete_targets, [
    "city_code_2005", "city_name", "province", "so2_target", "cod_target", "boundary_flag"
]].copy()
assert len(targets) == 282 and targets.city_code_2005.is_unique
uses = ["industrial", "residential", "commercial_service", "other_or_unresolved"]
commercial = set("商服用地 其他商服用地 批发零售用地 商务金融用地 住宿餐饮用地 零售商业用地 旅馆用地 批发市场用地 餐饮用地 娱乐用地".split())
methods = ["招标出让", "拍卖出让", "挂牌出让", "协议出让"]
columns = ["city_code", "contract_date", "purpose", "supply", "area", "price", "supervise_number"]
parts = []
for path in sorted(RAW.glob("land[123].dta")):
    # UTF-8 strings were stored in legacy Stata files without reliable encoding labels.
    data, meta = pyreadstat.read_dta(path, encoding="UTF-8", usecols=columns)
    date = pd.to_datetime(data.contract_date, format="mixed", errors="coerce")
    data["year"] = date.dt.year
    data["city_code_2005"] = pd.to_numeric(data.city_code, errors="coerce").floordiv(100)
    data = data.loc[data.year.between(2001, 2010)
                    & data.city_code_2005.isin(targets.city_code_2005)].copy()
    p = data.purpose.fillna("").str.strip()
    data["use"] = np.select([p.eq("工业用地"), p.str.contains("住宅|住房"), p.isin(commercial)],
                            uses[:3], default=uses[3])
    parts.append(data.drop(columns=["contract_date","city_code"]))
    print(path.name, len(data), flush=True)

assert len(parts) == 3
data = pd.concat(parts, ignore_index=True)
assert data.supervise_number.notna().all() and data.supervise_number.is_unique
data.year = data.year.astype(int)
data.city_code_2005 = data.city_code_2005.astype(int)
for var in ["area", "price"]:
    data[var] = data[var].where(np.isfinite(data[var]) & data[var].gt(0))
group = ["city_code_2005", "year", "use"]
def save(df, name):
    df.to_csv(OUT/name, index=False, encoding="utf-8-sig",float_format="%.10g")

# Explicitly distinguish land supplied via every method from four paid grant methods.
idx_supply = pd.MultiIndex.from_product([targets.city_code_2005, range(2001,2011), uses+["all_uses"]],names=group)
sup = pd.concat([data,data.assign(use="all_uses")],ignore_index=True).groupby(group)
supply = sup.agg(observed_records=("supply","size"),positive_areas=("area","count"))
supply["observed_supply_area_ha"] = sup.area.sum(min_count=1)
supply = supply.reindex(idx_supply).reset_index().merge(targets,validate="many_to_one")
for c in ["observed_records","positive_areas"]:
    supply[c]=supply[c].fillna(0).astype(int)
save(supply,"parcel_supply_all_methods.csv")
data = data.loc[data.supply.isin(methods)].copy()
all_uses = data.assign(use="all_paid")
long = pd.concat([data, all_uses], ignore_index=True)
g = long.groupby(group, observed=True)
out = g.agg(observed_contracts=("supply", "size"), positive_areas=("area", "count"),
            positive_amounts=("price", "count"))
out["observed_grant_area_ha"] = g.area.sum(min_count=1)
out["observed_grant_amount_10k_yuan"] = g.price.sum(min_count=1)
out["complete_fields_on_observed_records"] = (
    out.observed_contracts.eq(out.positive_areas) & out.observed_contracts.eq(out.positive_amounts))
idx = pd.MultiIndex.from_product([targets.city_code_2005, range(2001,2011), uses+["all_paid"]],names=group)
out = out.reindex(idx).reset_index().merge(targets,validate="many_to_one")
for col in ["observed_contracts", "positive_areas", "positive_amounts"]:
    out[col] = out[col].fillna(0).astype(int)
out["complete_fields_on_observed_records"] = out.complete_fields_on_observed_records.eq(True)
assert not out.duplicated(group).any() and len(out)==282*10*5
save(out, "parcel_observed_by_use.csv")

three = out[out.use.isin(uses[:3])].copy()
coverage = three.groupby(["city_code_2005","year"]).agg(
    all_three_recorded=("observed_contracts",lambda n:n.gt(0).all()),
    all_six_fields_observed=("complete_fields_on_observed_records","all"))
coverage = coverage.reset_index()
def years(col):
    return ",".join(map(str, col))
entries = []
for city_id, frame in coverage.groupby("city_code_2005"):
    o = frame.loc[frame.all_three_recorded, "year"]
    s = frame.loc[frame.all_six_fields_observed, "year"]
    entries.append([city_id,years(o[o<2006]),years(o[o>=2006]),years(s[s<2006]),years(s[s>=2006]),
                    len(s[s<2006]),len(s[s>=2006]),len(s)==10])
screen = pd.DataFrame(entries,columns=["city_code_2005","three_uses_pre_years","three_uses_post_years",
    "six_fields_pre_years","six_fields_post_years","n_pre_six","n_post_six","all_10_years_six"])
screen = targets.merge(screen,validate="one_to_one")
save(screen,"city_screen.csv")
henan = pd.read_csv(BASE/"analysis/matched_henan_yearbook.csv")
hn = henan.merge(out[out.use.eq("all_paid")],on=["city_code_2005","year"],validate="one_to_one",suffixes=("","_parcel"))
hn["recorded_to_yearbook_count"] = hn.observed_contracts/hn.grants_n.replace(0,np.nan)
save(hn[["city_code_2005","city_name","year","so2_target","cod_target","grants_n","grant_area_ha",
    "grant_amount_10k_yuan","amount_label","observed_contracts","recorded_to_yearbook_count",
    "observed_grant_area_ha","observed_grant_amount_10k_yuan","source_url","printed_page"]],"henan_denominator_checks.csv")
assert len(hn)==170 and hn.loc[hn.year<2006,"grants_n"].sum()==16462 and hn.loc[hn.year<2006,"observed_contracts"].sum()==51
annual = coverage.groupby("year")[["all_three_recorded","all_six_fields_observed"]].sum().reset_index()
save(annual, "coverage_by_year.csv")
print(annual.to_string(index=False))
print(screen.loc[(screen.n_pre_six>0)&(screen.n_post_six>0),["city_code_2005","six_fields_pre_years","n_post_six"]].to_string(index=False))
