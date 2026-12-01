"""Compare the published land-finance ratio with independently transcribed Henan budgets."""
from pathlib import Path

import numpy as np
import pandas as pd


PROJECT = Path(__file__).resolve().parents[2]
OUTPUT = PROJECT / "output/prefecture_land_yearbooks"

# Total revenue column for the 17 prefecture rows, in official code order.
# The 2010 table separately shows selected counties after a # under their
# prefecture. Those figures are already included in the prefecture totals.
BUDGETS = {
    2005: ("16-9", "各市财政收入", "万元", 466,
           "1361261 139830 609566 290776 290142 81107 253681 302486 153498 "
           "199572 132124 166300 288288 165572 134370 133409 125321"),
    2007: ("8-6", "各市财政一般预算收入", "万元", 250,
           "2195183 203160 1001745 501028 424749 140021 411351 465258 231540 "
           "337625 181789 293586 448269 267114 203629 196481 212669"),
    2010: ("9-7", "各市财政一般预算收入", "亿元", 329,
           "386.80 37.03 142.02 80.58 65.05 22.15 70.46 63.34 30.17 57.45 "
           "26.13 49.74 69.07 43.00 34.10 38.31 36.44"),
}


def main():
    grants = pd.read_csv(OUTPUT / "henan/henan_land_grants.csv")
    published = pd.read_csv(OUTPUT / "national/zeng_land_proxies_2003_2010.csv")
    # Preserve the socioecon source's scope labels as written.
    fiscal_fields = {
        "city_code": "city_code_2005",
        "地方一般公共预算收入_全市_万元": "socioecon_label_whole_10k",
        "地方一般公共预算收入_市辖区_万元": "socioecon_label_districts_10k",
    }
    socioeconomic = pd.read_stata(PROJECT / "Data/city_socioecon_2001_2010.dta",
                                  columns=["year", *fiscal_fields]).rename(columns=fiscal_fields)
    checked = []
    for year, (table, title, unit, page, values) in BUDGETS.items():
        cols = ["year", "city_code_2005", "city_name", "grant_amount_10k_yuan",
                "edition", "source_url", "pdf_page"]
        city = grants.loc[(grants.year == year) & (grants.geo_level == "prefecture"), cols]
        city = city.sort_values("city_code_2005").rename(columns={"pdf_page": "grant_pdf_page"})
        assert city.city_code_2005.tolist() == list(range(4101, 4118))
        city["city_code_2005"] = city.city_code_2005.astype(int)
        city["fiscal_table"] = table
        city["fiscal_table_title"] = title
        city["fiscal_pdf_page"] = page
        city["fiscal_total_printed"] = values.split()
        city["fiscal_unit_printed"] = unit
        scale = 10000 if unit == "亿元" else 1
        city["fiscal_total_10k_yuan"] = (pd.to_numeric(city.fiscal_total_printed) * scale).round().astype(int)
        city = city.merge(published[["year", "city", "lfd"]], left_on=["year", "city_name"],
                          right_on=["year", "city"], validate="1:1").drop(columns="city")
        city = city.merge(socioeconomic, on=["year", "city_code_2005"], validate="1:1")
        assert len(city) == 17 and city.lfd.notna().all()
        city["official_grant_to_budget"] = city.grant_amount_10k_yuan / city.fiscal_total_10k_yuan
        city["implied_grant_10k_yuan"] = city.lfd * city.fiscal_total_10k_yuan
        city["relative_error"] = city.implied_grant_10k_yuan / city.grant_amount_10k_yuan - 1
        assert np.all(np.abs(city.socioecon_label_districts_10k - city.fiscal_total_10k_yuan)
                      <= (50 if unit == "亿元" else 1))
        checked.append(city)
    frame = pd.concat(checked, ignore_index=True)
    frame.to_csv(OUTPUT / "henan/henan_official_budget_checks.csv", index=False,
                 float_format="%.12g", encoding="utf-8-sig")


if __name__ == "__main__":
    main()
