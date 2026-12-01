"""Build Liao and Zhang industry flags from three-year, national sector totals."""

import csv
import hashlib
import json
import math
from pathlib import Path
from statistics import correlation, mean, quantiles, stdev


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output" / "liao_zhang_2024_employment_run" / "exposure"
SOURCE = OUT / "published_industry_inputs.csv"
POLICY = ROOT / "output/liao_zhang_2024_reconstruction_20261127/preflight/provincial_targets.csv"
PAPER = "https://doi.org/10.1016/j.chieco.2024.102226"
STATE_COUNCIL = "https://www.mee.gov.cn/zcwj/gwywj/201811/t20181129_676412.shtml"
NBS = "https://www.stats.gov.cn/zt_18555/ztsj/hjtjzl"
COD_SOURCES = {
    2003: f"{NBS}/2003/202303/t20230302_1923064.html",
    2004: f"{NBS}/2004/202303/t20230302_1922966.html",
    2005: f"{NBS}/2005/202303/t20230302_1922846.html",
}


def cutoffs(values):
    ordered = sorted(values)
    empirical = ordered[math.ceil(0.75 * len(ordered)) - 1]
    interpolated = quantiles(ordered, n=4, method="inclusive")[2]
    return {7: empirical, 8: interpolated}


def read_rows(path):
    with path.open(encoding="utf-8-sig", newline="") as source:
        return list(csv.DictReader(source))


def main():
    rows = read_rows(SOURCE)
    divisions = [int(row["ind2"]) for row in rows]
    if divisions != [*range(13, 38), *range(39, 44)]:
        raise ValueError("Expected 30 unique 2002 manufacturing divisions in code order")
    values = {"so2": [], "cod": []}
    for row in rows:
        values["so2"].append(float(row["so2_2003_2005_mean_10k_t"]))
        values["cod"].append(mean(float(row[f"cod_{year}_t"]) for year in COD_SOURCES))
    threshold = {pollutant: cutoffs(data) for pollutant, data in values.items()}
    for i, row in enumerate(rows):
        row["cod_2003_2005_mean_t"] = round(values["cod"][i], 6)
        for n in (7, 8):
            for pollutant in values:
                row[f"{pollutant}_high{n}"] = int(values[pollutant][i] > threshold[pollutant][n])
            flags = (row[f"so2_high{n}"], row[f"cod_high{n}"])
            row[f"group{n}"] = {(0, 0): "N", (1, 0): "S", (0, 1): "C", (1, 1): "B"}[flags]
    flag_counts = {
        f"{p}_high{n}": sum(row[f"{p}_high{n}"] for row in rows)
        for p in values for n in (7, 8)
    }
    if any(count != int(field[-1]) for field, count in flag_counts.items()):
        raise ValueError(f"Unexpected numbers of high industries: {flag_counts}")
    with (OUT / "industry_exposure.csv").open("w", encoding="utf-8", newline="") as dest:
        writer = csv.DictWriter(dest, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)

    provinces = read_rows(POLICY)
    if len(provinces) != 29 or len({p["province_code"] for p in provinces}) != 29:
        raise ValueError("Expected 29 distinct provincial jurisdictions")
    so2 = [float(p["so2_reduction_pp"]) for p in provinces]
    cod = [float(p["cod_reduction_pp"]) for p in provinces]
    audit = {
        "sources": {
            "so2": {"paper": PAPER, "table": "Appendix Table 2", "unit": "10,000 tons per year, 2003–2005 mean"},
            "cod": {"tables": COD_SOURCES, "column": "COD discharged in industrial wastewater, tons, excluding nested cement subtotals"},
            "provincial_policy": {"official": STATE_COUNCIL, "tables": "1 (COD) and 2 (SO2)", "published_so2_comparison": f"Appendix Table 1, {PAPER}", "unit": "percentage points of reduction"},
        },
        "policy_csv": POLICY.relative_to(ROOT).as_posix(),
        "policy_csv_sha256": hashlib.sha256(POLICY.read_bytes()).hexdigest(),
        "industry_inputs_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        "n_provinces": len(provinces),
        "unweighted_so2_mean": mean(so2),
        "unweighted_so2_sd": stdev(so2),
        "unweighted_target_correlation": correlation(so2, cod),
        "n_industries": len(rows),
        "so2_industry_mean": mean(values["so2"]),
        "so2_industry_sd": stdev(values["so2"]),
        "comparison_with_published_table_1": {
            "published_so2_industry_mean": 22.35,
            "published_so2_industry_sd": 40.23,
            "unit": "10,000 tons per year",
            "interpretation": "The 30 means printed in Appendix Table 2 reproduce the mean. Their sample SD rounds to 40.69. The rankings use the division-specific Appendix Table 2 entries.",
        },
        "cutoffs": {p: {n: round(v, 6) for n, v in thresholds.items()} for p, thresholds in threshold.items()},
        "rule": {"7": "strictly above the inverse empirical CDF at 0.75", "8": "strictly above the linearly interpolated 0.75 quantile"},
        "high_counts": flag_counts,
        "high_so2_share_of_emissions": {n: sum(v for v in values["so2"] if v > threshold["so2"][n]) / sum(values["so2"]) for n in (7, 8)},
    }
    (OUT / "exposure_receipt.json").write_text(json.dumps(audit, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
