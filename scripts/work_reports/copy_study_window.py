"""Snapshot just the annual TXT inputs for the 2002–2010 report audit."""
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def main():
    source = Path(sys.argv[1])
    project = Path(__file__).resolve().parents[2]
    target = project / "output/prefecture_work_reports/source_txt_2002_2010.zip"
    target.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(target, "x", compression=ZIP_DEFLATED) as archive:
        for year in range(2002, 2011):
            year_folder = source / str(year)
            if not year_folder.is_dir():
                raise ValueError(f"Missing source folder {year_folder}")
            for path in sorted(year_folder.rglob("*.txt")):
                archive.write(path, path.relative_to(source).as_posix())
    with ZipFile(target) as archive:
        assert archive.testzip() is None
        print(f"{len(archive.namelist())} TXT files in {target}")


if __name__ == "__main__":
    main()
