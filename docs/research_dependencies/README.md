# Reproducing the research workflows

Use the [input and source register](inputs.json) to identify what belongs to a Git checkout and what an authorized researcher must obtain separately. Each local file has an expected path, byte count, SHA-256, checksum source and access category. Some hashes come from the published release or author-package receipt. Others identify the copy inventoried on December 2. Paths are relative to the repository except for the land files under `LAND_DATA_DIR`.

The [December 2 verification record](../../quality_reports/research_dependency_closure_20261202.md) reports the committed-tree checks, four presentation builds and remaining gaps.

## Verify a commit

```sh
python scripts/maintenance/verify_research_tree.py HEAD
```

Supply a commit hash in place of `HEAD` to inspect a particular version. The verifier reads Git trees and blobs. It follows literal R source calls, checks the work-report supplements, authenticates the frozen matching code and historical audit records, and resolves each graphic in the four historical decks. It checks the declarations for private inputs. An authorized researcher can compare the SHA-256 of a retrieved file with its entry using `Get-FileHash -Algorithm SHA256`. A successful tree check does not establish that a researcher holds those inputs or that an estimate has been reproduced.

## Firm data and historical audits

| Workflow | Starting material and access |
|---|---|
| Final-GY release replay | Request the original GY ASIF file, approved identity and registry ledgers, verification copies and staging materials from the ASIF–CARD custodian. The sealed inventory specifies 110 paths and their roles. The supplementary register supplies the checksum of the original October session log required by the initializer. The original contains named firms and registry identifiers. [Release inventory](../../config/asif_card_gy_final.inputs.json) · [Public October audit record](../../quality_reports/2026-10-24_industry_audit_public_record.md) |
| Final-GY ASIF production, investment and exit | Start from the delivered `Data/ASIF_final.dta` or `Data/ASIF_CARD_final.dta` and retain the delivery receipt. The CESD specifications also require the appropriate approved pollution panels. Both delivered ASIF files have SHA-256 pins in the release record. [Delivery provenance](../asif_card_gy_final/provenance.json) · [Firm-outcomes handoff](../../quality_reports/session_logs/2026-12-01_11fyp_firm_outcomes_replication_handoff_01a1c470.md) |
| October industry preparation | Stage 37 consumes `Data/derived/industry_harmonization_work/asif_activity_approved_decisions.rds`. Rebuilding preliminary activity evidence requires the annual ASIF inputs at their historical `Data/gqYYYY.dta` and `Data/mYYYY.dta` paths. The register pins both 1998–2009 series from the custodian's `11thFYP/Data` archive. The activity probe itself uses 1998–2002. It fingerprints the legacy cleaner. Adoption and validation of that cleaner remain deferred. [Activity builder](../../scripts/R/industry_asif_activity_probe.R) · [Approval step](../../scripts/R/industry_activity_approve.R) · [Panel preparation](../../scripts/R/37_prepare_industry_2002_panels.R) |
| Historical KL and CARD | The earlier I1 and strict-sample studies use the paired November 10 KL files and their saved sample or exit checkpoints. The register pins those inputs separately from final GY. The November 14 publisher reads the independent review at its literal project path. The committed bytes match the original publication receipt. [Publication review](../../quality_reports/2026-11-14_ASIF9813_CARD_review.md) · [Historical matching guide](../asif_card/README.md) |

## Legacy R stages

The default master runs 01–13. For an authorized analysis, use the following standalone commands from a checkout with the required inputs and R packages.

| Stage | Entry point | Inputs |
|---|---|---|
| 14, city and province maps | `Rscript --vanilla scripts/R/14_target_map.R` | `Data/Target_11FYP.dta`, both GADM 4.1 China shapefiles and sidecars, and the Natural Earth 1:10m river layer fetched by `rnaturalearth`. The precise historical download is unpinned. |
| 15, quartile I1 | `Rscript --vanilla scripts/R/_run15.R` | `Data/analysis_sample.rds` from legacy stage 01. The launcher sets the input, output and figure directories and loads the packages used by the existing estimator. |
| 16, total emissions I3 | `Rscript --vanilla scripts/R/_run16.R` | The same legacy analysis sample, with the total-emissions classification in stage 16. |

Stages 15 and 16 use `data.table`, `fixest`, `ggplot2` and `patchwork`. Stage 14 also uses `sf`, `rnaturalearth` and `haven`. The two historical advisor plots for the COD five-percent trim have their own [figure builder](../../scripts/R/_es_a3b_cod5.R).

## Replications, prefectures and ventilation

- **Paper replications.** Obtain the Fan et al. Borealis v1.1 files under `output/fan_cje_2025_replication_20261126/sources/`. Liao and Zhang's author package uses `output/liao_zhang_author_20261127/source/`, including its original data, code and benchmark workbooks. Shi and Xu's reconstruction also uses the project ASIF data, industry crosswalk and the specified policy and industry source files. The register identifies specific file versions. [Replication handoff](../../quality_reports/session_logs/2026-12-01_11fyp_firm_outcomes_replication_handoff_01a1c470.md)
- **Government work reports.** Obtain the source corpus and local supplements from the project custodian. Restore `announced_targets_transcriptions.csv`, `land_revenue_supplements.csv`, `land_industrial_supplements.csv`, `land_pledge_decisions.csv` and `land_pledges_audit_readings.tsv` under `scripts/work_reports/`. These inputs contain literal passages used to match and verify decisions. Their hashes are public in the register. [Target coding](../../scripts/work_reports/code_announced_targets.py) · [Land coding](../../scripts/work_reports/build_land_panel.py)
- **Land contracts.** Set `LAND_DATA_DIR` to the directory holding the pinned `land1.dta`, `land2.dta` and `land3.dta`. The screening script produces the city roster used for land-industry analysis. The separately archived transaction-level unit check contains buyer evidence and requires restricted access. [Screening script](../../scripts/prefecture_land_use_screen.py) · [Industry aggregation](../../scripts/prefecture_land_industry_cells.py)
- **Ventilation.** The city-seat builder uses the committed city exceptions, target register and archived geography snapshots. Restore the monthly ERA5 file to `Data/ERA5 monthly NC 2000-2011/`. The first stage also uses saved common-sample records and the continuous-model industry reference. [City-seat builder](../../scripts/era5_geography/prepare_city_points.py) · [Ventilation construction](../../scripts/R/era5_city_ventilation.R) · [First-stage report source](../../quality_reports/ventilation_first_stage.qmd)

## Presentations and manuscript

The historical DDD, robustness, continuous-DDD and advisor decks can be compiled with XeLaTeX from `Slides/` using the tracked logo and 31 aggregate PNG files. The figure register maps each image to its original output path and exact SHA-256. Updating an analysis output leaves these historical slide snapshots intact. The joint SO₂/COD presentation has its own build instructions. [Figure register](../../Slides/pic/legacy_results/figure_sources.json) · [Joint presentation guide](../../Slides/separating_so2_cod_README.txt)

`Paper/main.tex` and `Preambles/header.tex` are planned locations. Neither source was found in the checkout, its reachable Git history or the inspected 11th FYP archive. Article reproduction requires an author-confirmed manuscript, its preamble and the dependencies it actually uses.
