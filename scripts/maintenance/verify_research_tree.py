"""Verify the source and input declarations in one Git commit without opening research data."""
import argparse
import hashlib
import json
import posixpath
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath


def verify(repo, revision):
    def git(*args):
        return subprocess.check_output(["git", "--no-optional-locks", "-C", str(repo), *args])

    commit = git("rev-parse", "--verify", "--end-of-options", revision + "^{commit}").decode().strip()
    entries = {}
    for line in git("ls-tree", "-r", "-z", commit).split(b"\0"):
        if line:
            header, path = line.split(b"\t", 1)
            _, kind, oid = header.split()
            if kind == b"blob":
                entries[path.decode("utf-8")] = oid.decode()

    errors = []
    cache = {}

    def blob(path):
        if path not in entries:
            raise ValueError(f"Required Git file is missing: {path}")
        if path not in cache:
            cache[path] = git("cat-file", "blob", entries[path])
        return cache[path]

    def require(condition, message):
        if not condition:
            errors.append(message)

    def digest(path):
        return hashlib.sha256(blob(path)).hexdigest()

    def text(path):
        return blob(path).decode("utf-8-sig")

    catalog = json.loads(blob("docs/research_dependencies/inputs.json"))
    required = {p for paths in catalog["required_git"].values() for p in paths}
    for path in sorted(required):
        require(path in entries, f"Missing declared source or record: {path}")
    private = {}
    for row in catalog["inputs"]:
        path = row["path"]
        require(path not in private and path not in entries, f"Local-input classification conflict: {path}")
        require(row["access"] in catalog["access"] and bool(row["checksum_source"])
                and row["bytes"] > 0 and re.fullmatch("[0-9a-f]{64}", row["sha256"]),
                f"Incomplete access or checksum declaration: {path}")
        private[path] = row

    release = json.loads(blob(catalog["release_manifest"]))["files"]
    for item in release:
        path = item["path"]
        if path in entries:
            require(digest(path) == item["sha256"], f"Sealed Git source differs: {path}")
        else:
            require(path.startswith(("Data/", "output/")) or path in private,
                    f"Unclassified replay input: {path}")
            pin = item["sha256"] or private.get(path, {}).get("sha256", "")
            require(bool(re.fullmatch("[0-9a-f]{64}", pin)), f"Missing replay checksum: {path}")
    for row in json.loads(blob(catalog["release_outputs"]))["outputs"].values():
        path = "Data/" + row["path"].replace("\\", "/").split("/")[-1]
        require(private.get(path, {}).get("sha256") == row["sha256"], f"Delivery pin mismatch: {path}")
    historical = json.loads(blob(catalog["historical_matching_manifest"]))
    for path, pin in historical["dataset_sha256"].items():
        require(private.get(path, {}).get("sha256") == pin, f"Historical KL delivery pin mismatch: {path}")
    frozen = json.loads(blob("scripts/asif_card/stage1_asif/sources.json"))
    require(len(frozen) == 42, "Unexpected frozen matching source count")
    for item in frozen.values():
        require(digest(item["path"]) == item["sha256"], f"Frozen matching source differs: {item['path']}")
    for path, pin in catalog["audit_pins"].items():
        require(digest(path) == pin, f"Publication or historical source pin differs: {path}")

    # Resolve literal R sources recursively, including the master's numbered stages.
    queue = [p for p in required if p.endswith(".R")]
    seen = set()
    while queue:
        path = queue.pop()
        if path in seen:
            continue
        seen.add(path)
        src = text(path)
        children = re.findall(r'''(?m)^\s*source\(\s*["'](scripts/[^"']+\.R)["']''', src)
        siblings = re.findall(
            r'''source\(file\.path\((?:scripts|root,\s*"scripts",\s*"R"),\s*"([^"]+\.R)"''', src)
        queue.extend(children + ["scripts/R/" + name for name in siblings])

    # Direct Data/ literals use repository paths, except inside the Liao–Zhang
    # author package. The historical deflator inventory expands two annual series.
    data_paths = set()
    local_literal = re.compile(
        r"""(file\.path\(source_dir,\s*)?["'](Data/[^"'\n]+\.(?:csv|dta|rds|json|xlsx?|nc|tsv))["']""")
    for script in sorted(seen | required):
        if not script.endswith((".R", ".py", ".do")):
            continue
        for prefix, path in local_literal.findall(text(script)):
            if prefix and script == "scripts/R/liao_zhang_author_audit.R":
                path = "output/liao_zhang_author_20261127/source/" + path
            if script.endswith("40_prepare_industry_nearest_prepolicy.R") and "/~$" in path:
                continue  # This exact guard excludes the transient Excel owner lock.
            if "%d" in path and script.endswith("industry_deflator_probe.R"):
                data_paths.update(path % year for year in range(1998, 2010))
            else:
                data_paths.add(path)
    optional = {x["expected"] for x in catalog["exceptions"]}
    replay_paths = {x["path"] for x in release}
    for path in sorted(data_paths):
        require(path in private or path in entries or path in replay_paths or path in optional,
                f"Unregistered direct research input: {path}")

    # These are inputs read next to the Python modules. Both manual supplements
    # and versioned coding decisions must resolve from the same declaration.
    for script in ["code_announced_targets.py", "build_land_panel.py", "audit_land_pledges.py"]:
        directory = "scripts/work_reports/"
        src = text(directory + script)
        names = re.findall(r'with_name\("([^"]+\.(?:csv|tsv))"\)', src)
        for group in re.findall(r"for name in \(([^)]*)\):\s*file = Path\(__file__\)\.with_name\(name\)", src):
            names.extend(re.findall(r'"([^"]+\.(?:csv|tsv))"', group))
        for name in names:
            path = directory + name
            require(path in entries or path in private, f"Missing work-report input: {path}")
        for module in re.findall(r"(?m)^\s*from (code_\w+) import ", src):
            blob(directory + module + ".py")
        report_root = "output/prefecture_work_reports/"
        roots = {"BASE": report_root, "DEST": report_root + "target_coding/",
                 "ORIGINAL": report_root + "target_coding/"}
        for base, name in re.findall(r'(?:read_csv|ZipFile)\((BASE|DEST|ORIGINAL)\s*/\s*"([^"]+)"', src):
            require(roots[base] + name in private, f"Missing corpus input: {roots[base]}{name}")
        for group in re.findall(r"for name in \(([^)]*)\)\s+for r in read_csv\(BASE / name\)", src):
            for name in re.findall(r'"([^"]+)"', group):
                require(report_root + name in private, f"Missing corpus receipt: {name}")

    # Cross-check actual graphic references against the committed image bytes.
    assets = json.loads(blob("Slides/pic/legacy_results/figure_sources.json"))
    used = set()
    for deck in sorted(p for p in required if p.endswith(".tex")):
        src = re.sub(r"%[^\n]*", "", text(deck))
        for ref in re.findall(r"\\includegraphics(?:\s*\[[^\]]*\])?\s*\{([^}]+)\}", src):
            path = posixpath.normpath(posixpath.join(str(PurePosixPath(deck).parent), ref))
            blob(path)
            if path.endswith(".png"):
                used.add(path)
    require(used == {a["asset"] for a in assets} and len(assets) == len(used),
            "The presentation bundle and actual graphic references disagree")
    for row in assets:
        require(digest(row["asset"]) == row["sha256"], f"Figure checksum mismatch: {row['asset']}")
    for path in ["README.md", "AGENTS.md", "docs/research_dependencies/README.md",
                 "quality_reports/2026-10-24_industry_audit_public_record.md",
                 "quality_reports/ventilation_first_stage.qmd"]:
        # Repository-relative links must resolve to a blob or a named local input.
        for target in re.findall(r"\[[^\]]+\]\(([^ )]+)\)", text(path)):
            target = target.split("#", 1)[0]
            if not target or re.match(r"^[a-z][a-z0-9+.-]*:", target, re.I):
                continue
            resolved = posixpath.normpath(posixpath.join(posixpath.dirname(path), target))
            require(resolved in entries or resolved in private, f"Unresolved link in {path}: {target}")
    if errors:
        raise ValueError("\n".join(errors))
    print(f"{commit}: {len(required)} declared Git files, {len(seen)} R sources traced, "
          f"{len(data_paths)} direct data paths, "
          f"{len(used)} figures, {len(frozen)} frozen source hashes, "
          f"{len(release)} replay entries and {len(private)} fingerprinted local inputs.")
    print("External files and analyses were not opened. See the catalog for access and exceptions.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("revision", nargs="?", default="HEAD")
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[2])
    options = parser.parse_args()
    try:
        verify(options.repo, options.revision)
    except (ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
