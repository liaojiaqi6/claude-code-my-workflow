# ASIF–CARD matching

Accepted KL reference: **2026-11-10**. The separate retained GY enrichment is
**2026-11-14**. The identity-split experiment was withdrawn on **2026-11-15**.
The Git baseline records existing sources and reconciles guidance; matching
rules, firm IDs, observations and registry payloads are unchanged.

## Accepted datasets

- Full ASIF panel: `Data/ASIF1998_2013_KL_panel_fullname_20261110.dta` —
  3,977,347 source observations, 891,402 histories, 248 variables.
- Analysis panel: `Data/ASIF1998_2013_KL_analysis_fullname_20261110.dta` —
  3,954,113 observations, 876,197 histories, 248 variables.
- CARD links: `output/asif_card_fullname_20261110/firm_registry_links.dta`.
- Matched: **740,971 histories / 3,570,360 observations**.
- Ambiguous: **14,796 / 54,070**. Unmatched: **120,430 / 329,683**.

The analysis selection is only `duplicate_review == 0`. Available years are
1998–2009 and 2011–2013; there is no 2010 source file. `record_id` identifies the
original source observation; `kl_firm_id` identifies the accepted history.
The November 9 name/date files are archived predecessors, not a second final
release. Never attach another release's links by numeric KL ID alone.

## Inputs and organization

The original workflow used annual `Data/pkugq*.dta` files and
`Data/1998～2014年工企数据与工商注册数据匹配结果.dta`.
All 15 configured annual files are present. Their sizes, timestamps and file
identities match both the historical configuration and the external pre-baseline
snapshot. An earlier missing-path finding was incorrect and is superseded by
this verified inventory. Large raw-file hashes were not repeated; the historical
configuration remains unchanged. EPS, TFP, CESD, policy-target data and regression
results are outside this baseline.

- `Data/asif_card_inputs/asif/`: frozen raw identity/key/selection extracts and
  retained identity records. These are documented derived inputs, not raw files.
- `Data/asif_card_inputs/registry/`: accepted canonical entities, raw supplier
  records and current/former-name and organization-code aliases.
- `Data/asif_card_inputs/decisions/`: approved 1,291 continuations and the
  diagnostic scope underlying the 27,593-case full-name supplement.
- `scripts/asif_card/`: one master, Stage 1 replay, one active CARD engine,
  path helpers and verification.
- `stage1_asif/accepted_sources/` inside that directory retains the unmodified
  necessary Stage 1 producer/helper source closure. `sources.json` records every
  original filename, current location and digest; the archive is not its sole
  code copy. The runner restores their expected relative names in isolation.
- `scripts/R/`: shared deterministic helper libraries retained here because
  other research workflows use them too.
- `archive/asif_card_legacy_20261110/`: immutable predecessor scripts, datasets,
  experiments and provenance. No file is permanently deleted in this cleanup.
- `config/asif_card_reference.json`: accepted counts/checksums and the complete
  original-to-current path map. `common/paths.py` and `common/paths.R` resolve it.
- `quality_reports/asif_card_cleanup_20261110/`: inventory, original docs,
  source-equivalence proof, tests and before/after validation receipts.

## Stage 1 — ASIF cross-year histories

The accepted construction uses original observations rather than supplier
enterprise panel IDs. The guarded engine exhausts strong organization-code
matches across all years, then strict full names, then the accepted corroborated
weaker keys. Source-year overlap and competing histories are assessed over full
source histories, including observations excluded from the analysis sample.
Only the explicitly approved 1,291 relaxed pairs receive their recorded waiver.

The checked name/date supplement adds the accepted same-name, founding-month,
county and phone/address continuations. The final full-name supplement is
restricted to the approved 27,593-case scope and allows code changes without a
new date/phone condition. Every relevant same-name competitor, including
overlapping and guard-only pairs, remains in the competition graph. Guard-only
pairs may block a union but cannot authorize an out-of-scope union.

Preserve original fields, source order, all prior reference IDs and accepted
edge stages. Review/continuity flags add no sample exclusion. Registration-source
preparation also supplies some explicit continuity evidence to Stage 1; it is not
an additional ASIF–CARD endpoint match. See `PROVENANCE.md` for the exact chain.

## Stage 2 — registration information

`stage2_card/engine.R` contains the identical accepted core previously repeated
in three dated CARD scripts. It uses all retained historical ASIF codes/names
and the unchanged dictionary: 908,929 entities / 920,945 supplier IDs.

Organization-code claims have global priority; same-record full-name/code proof
may refine them. The sequence remains organization code, full name, cleaned
name/location, name/province and name only. Municipality city/district alignment,
current/former aliases, placeholder rejection and code validation are unchanged.
Do not replace the distinct name-normalization functions with a single cleaner.

Sharing a CARD entity requires disjoint complete source years and compatible
recorded codes. Competing and multiple candidates remain unresolved. Registry
payloads come from the selected intact source record. Candidate status/date
values are not accepted endpoints. Unmatched/ambiguous histories retain blank
accepted payloads and must not be coded as surviving firms.

## Execution

Run from the project root in PowerShell. The master validates by default:

```powershell
.\scripts\asif_card\00_master.ps1
.\scripts\asif_card\00_master.ps1 -Mode plan
```

Validation reads the accepted data and writes verification receipts. It never
matches firms or changes accepted datasets, but is not strictly read-only.
Input authentication and reproduction must remain separate from source checks.
It checks every record/history/entity relationship, every selected
payload, complete principal Stata export cells, source-year uniqueness and
sealed dependency hashes. After the initial full SHA256 validation, unchanged
filesystem identity/size/time is checked against that receipt. To explicitly
repeat the two large data-file hashes, add `-HashData`.

**Do not execute matching without separate user approval.** Once approved:

```powershell
.\scripts\asif_card\00_master.ps1 -Mode stage1 -ExecuteMatching
.\scripts\asif_card\00_master.ps1 -Mode stage2 -ExecuteMatching
.\scripts\asif_card\00_master.ps1 -Mode all -ExecuteMatching
```

Stage 1 runs the sealed scientific producers, in their accepted order, inside
a new child of `output/asif_card_reproduction/`. Frozen predecessor inputs are
linked read-only in intent; generated output directories/names are excluded from
those links. Code and navigation files are copied. Each actually executed source
digest is logged, and rebuilt final data must match the accepted SHA256 values.
Stage 2 reads the Stage 1 index (or the accepted index when run alone), then runs
the consolidated engine. A standalone index can be supplied with `-PanelIndex`.
All newly computed results stay isolated; production pointers are never adopted
by these reproduction commands.

Python, Rscript paths can be supplied with `-Python` and `-Rscript`. Production
matching requires the R packages used by the original code, Rcpp/Rtools for
Stage 1, and enough time/storage for full data exports. Bounded tests require
Python/numpy and R data.table, haven, jsonlite and stringi.

## Reproduction boundary and validation status

The cleaned Stage 1 runner is **approved-checkpoint reproduction**, not a
certified raw-only rebuild. It recomputes the accepted guarded/name-date/full-name
matching from frozen source features, decisions and an archived relaxed business-
column input. It does not adopt that predecessor's supplier IDs as matching keys.

The original exporter references the intentionally deleted
`Data/ASIF1998_2013_final.dta` and deleted supplier-ID append files. Those historical
programs are provenance, not runnable raw build commands. A new raw-business
adapter still requires independent source-value validation before a raw-only
build can be certified. This baseline does not recreate or endorse the retired
supplier-ID/SZ3 matching workflow.

The cleaned entry points have bounded guard/source-equivalence tests and the
accepted data have before/after relationship/payload checks. **No full matching
rerun was performed as part of cleanup.** A future execution must compare new
results against the reference before any adoption. Existing exit regressions
remain `output/exit_KL_20261105` and have not been rerun on the November 10 pair.

Manual review: use `ambiguous_firms.dta` for one row per unresolved history and
`ambiguous_candidates.dta` for stage-specific proposals. Candidate rows repeat;
the latter is not an approved merge table. Manual decisions need a new reviewed
release and must never silently edit the frozen accepted files.

## Separate retained November 14 GY workflow

Source: `Data/ASIF9813_raw.dta`; industrial enterprise identifier 工业企业标识码
is authoritative. Retained output: `Data/ASIF9813_CARD_GY_current_20261114.dta`;
review files and receipts: `output/asif9813_card_GY_current_20261114`.
All 3,977,346 rows / 204 source variables remain, with 227 total variables and
917,394 original GYs. Twenty extra repeated GY-year rows are retained.

- Matched: 780,363 GYs / 3,428,958 rows.
- Ambiguous: 29,096 GYs / 254,105 rows.
- Unmatched: 107,935 GYs / 294,283 rows.

All historical organization codes and exact current/former names supply
candidates; approved cleaned-name fallback and validated registration evidence
are preserved. Multiple GYs may share a CARD record even in the same year.
Within each GY, known normalized status, approval date, registration number and
credit code must agree. Missing values may be filled from agreeing candidates,
with donor provenance. Names and organization-code changes remain aliases.
These rules belong to the retained GY release, not the KL engine.

The sealed execution order is preparation, matching, independent verification,
the companion `verify_asif9813_card_GY_rosters.R` check, export, lossless build,
binary verification, native Stata main validation, and publication. The exact
entry points are `prepare_asif9813_card_GY_current.R`,
`match_asif9813_card_GY_current.R`, `verify_asif9813_card_GY_current.R`,
`export_asif9813_card_GY_current.R` under `scripts/R/`,
`raw9813_gy_current_release.py` and `run_raw9813_gy_current_native.ps1` under
`scripts/asif_card/`, and the GY-specific Stata master.
The publisher also authenticates the frozen production review. Prior GY-text
rosters, seals and the registry dictionary remain required external inputs.

These dated entry points refuse to overwrite completed paths. A new run requires
separate authorization and an isolation/input plan; this Git baseline did not
run them. The native wrapper's unused fixture-phase interface remains a known
Low finding in the historical review; the accepted main validation passed.

## Withdrawn identity-split workflow

The global identity-split release reporting 779,330 matched corrected histories
exceeded the intended audit scope. It was rolled back on 2026-11-15: 19 source
paths and 189 additional stage files were removed after verified external backup.
Its dataset, scripts and output root are not current inputs or baseline sources.
The two rollback backups remain at
`D:/codex-rollback-backups/20261115_133326_Edited19_01a1dab7` and
`C:/Users/liaoj/CodexRollbackBackups/20261115_134052_identity_split_stage_01a1dab7`.
Historical publication statements remain historical evidence, not adoption.
Any future latest-profile/identity correction must start from the original
29,096 conflict GYs / 254,105 rows and receive its own reviewed release.

## Git baseline and future checkpoints

Local reference: `codex/asif-card-baseline-20261115`. The literal 119-file
allowlist, pre-baseline snapshot and Git bundle are external at
`D:/codex-baseline-backups/20261115_170027_asif_card_git_baseline`.
Each commit has a complete staged patch and SHA256/path/exclusion checks there.
The six current guides may be edited; scientific sources, configurations and
frozen receipts are preserved exactly. Forty-two packaged source digests are
defined in `scripts/asif_card/stage1_asif/sources.json`.

### Start a task

The reviewed baseline commit is
`8d38af0042abdc811a289ef4a46a107ba9903d88`. Treat that commit as the fixed
reference; the branch name alone is not an immutable checkpoint. Keep baseline
history unchanged and use `codex/<topic>-YYYYMMDD` task branches. A later starting
commit must be explicitly reviewed and recorded.

Prefer an isolated worktree, especially when the original checkout is dirty:

```powershell
git -C D:/my-project worktree add -b codex/task-topic-20261115 D:/my-project-worktrees/task-topic-20261115 8d38af0042abdc811a289ef4a46a107ba9903d88
```

Use a new branch name and absent destination for each task. This leaves the
original index and unrelated working files alone. An alternative is
`git switch -c codex/task-topic-20261115 <reviewed-start-SHA>` in a clean checkout;
replace the placeholder before execution. Do not carry dirty work with a blanket
stash. A new worktree does not contain ignored data/results; any authorized
research execution needs its own explicit input and output plan. Do not give
experiments writable links to accepted data or result files. Existing scripts
include fixed/absolute paths: a worktree alone does not isolate execution writes.

### Pre-task record

In the task worktree, require an empty index and no pre-existing edits within
the task scope. Record the task ID/objective, baseline and actual start HEAD,
branch, literal allowed paths and permitted add/edit/delete actions. For research
also record the approved cohort, identifiers, specification and KL/GY release.
The baseline's 119-file tracking list is not blanket editing permission.

Save a timestamped checkpoint outside the repository before editing. It must
contain each allowed file's exact bytes or recorded absence, SHA256, encoding,
line endings, and original Git status; also record index/working diffs and
unrelated-work fingerprints. Do not overwrite older checkpoints. A file with
pre-existing edits needs its real preimage, not an assumed copy from HEAD.
Resolve the index with `git rev-parse --git-path index`; linked worktrees use a
`.git` file, so do not assume an index at `.git/index`.

Use these read-only checks both before and after the task:

```powershell
git --no-optional-locks status --short --untracked-files=all
git --no-optional-locks diff --name-status
git --no-optional-locks diff --cached --name-status
git --no-optional-locks diff --binary --no-ext-diff --no-textconv
git --no-optional-locks diff --cached --binary --no-ext-diff --no-textconv
```

Capture patches as bytes with Git's `--output=<new-external-file>` or Python
subprocess output; capture Git blobs as bytes too. Windows PowerShell text
redirection can change their encoding. Record
ignored data/results separately using existing trusted release receipts and file
metadata. Metadata equality is a preservation check, not a new content hash;
changed/new inputs need fresh authentication before authorized analysis.

Verify the 42 frozen sources before and after every task. From the task root,
the following Python 3 snippet performs reads only (use an available Python
executable). It authenticates the manifest against the fixed baseline first:

```powershell
@'
from pathlib import Path
import hashlib, json, subprocess
base = "8d38af0042abdc811a289ef4a46a107ba9903d88"
path = "scripts/asif_card/stage1_asif/sources.json"
trusted = subprocess.check_output(
    ["git", "--no-optional-locks", "cat-file", "blob", base + ":" + path])
assert Path(path).read_bytes() == trusted, "Frozen manifest changed"
sources = json.loads(trusted)
assert len(sources) == 42
for item in sources.values():
    actual = hashlib.sha256(Path(item["path"]).read_bytes()).hexdigest()
    assert actual == item["sha256"], item["path"]
print("42 frozen source SHA256 checks passed")
'@ | python -B -
```

Also record hashes of relevant dependencies/configurations and the other sealed
paths listed in `.gitattributes`. That file prevents line-ending conversion; it
does not prevent edits. Accepted sources/manifests/receipts remain immutable;
an approved scientific revision needs separate versioned candidate files.

### During and after the task

Prefer recorded patch edits. Inspect the complete diff immediately after any
necessary scripted rewrite. Preserve existing encodings/line endings; do not
mass-normalize. Check changed, new and missing files against the pre-task scope,
including untracked/ignored artifacts, and compare unrelated-work fingerprints.
Read new in-scope files separately; ordinary Git diffs omit untracked contents.
Inspect complete diffs, not only counts or a truncated summary. Run only checks
appropriate to the authorized task; the matching master writes receipts and is
not a read-only smoke test. Research execution needs separate approval.
Even without a commit, save task postimages/hashes and staged-versus-working
state so a later rollback can distinguish task changes from subsequent edits.

When a commit is authorized, stage literal approved paths only. Check the full
staged list and patch, `git diff --check`, `git diff --cached --check`, exclusions,
and relevant working/staged SHA256 values. Account explicitly for normal text
filters; hash-bound blobs must retain exact bytes. Preserve documented historical
whitespace rather than rewriting sealed files. Unexpected staged paths stop the
commit. Never use blanket staging or force-add a directory; the 15 existing
navigation/provenance exceptions do not authorize any others.

After committing, verify its parent, exact changed paths and committed blob
hashes, then record the new SHA and remaining dirty work. A finished task can
leave unrelated changes intact. Authorized analysis writes a new run directory
and records code/input hashes, sample flags, identifiers, matching relationships,
selected payloads and validation receipts before result adoption. Code commits
do not automatically adopt a dataset or authorize publication/pushing.

### Targeted rollback

Back up the current target files and index state before rollback. Inspect their
current hashes and later edits against the task record. Leave uncertain files
unchanged and report the uncertainty. Never infer pre-task state from today's
HEAD, overwrite later work, or rely on Desktop Undo.

For uncommitted work, restore only an exclusively task-owned file from its saved
preimage, then verify the original SHA256. A path-specific
`git restore --source=TASK_START_SHA --worktree -- path` is valid only when the
record proves that commit equals the file's actual pre-task bytes and there are
no later edits. Restore index entries separately to their recorded pre-task
state; do not disturb other staged work. If the same file contains other work,
reverse only the task's proven hunks against the saved pre/postimages and review
the merged result. A new file may be removed from the task tree only with proof
of pre-task absence and exclusive ownership; hash-verified external quarantine
is preferred. Resolve exact source/destination paths first; never move/delete
recursively. Data, results and existing backups are outside code rollback.

For committed work, preserve history with a new compensating commit. After
reviewing its complete file list, `git revert --no-commit BAD_SHA` is appropriate
only for a wholly in-scope, single-parent commit in a clean task worktree/index.
For selected paths of a mixed commit, capture the byte-preserving inverse patch:

```powershell
git diff --binary --no-ext-diff --no-textconv --no-renames --output=D:/codex-task-checkpoints/task-topic-20261115/inverse.patch BAD_SHA BAD_SHA^ -- path1 path2
git apply --check --index D:/codex-task-checkpoints/task-topic-20261115/inverse.patch
git apply --index D:/codex-task-checkpoints/task-topic-20261115/inverse.patch
```

Use an existing external checkpoint directory and a new patch filename; do not
overwrite earlier backups. Git writes this patch directly, avoiding shell text
conversion. Replace the example SHA/paths with the reviewed task values.
Confirm the correct parent first; merge commits need explicit parent review.
Include both old and
new paths of a rename. Reverse multiple task commits newest first, without
including intervening unrelated commits. If a patch conflicts or a target has
later edits, stop and review the precise inverse
hunks; do not force it or use `--reject`. Inspect the resulting diff and hashes,
verify unrelated/frozen/data fingerprints, and commit only the approved inverse.
Whole-file restores must match saved preimage hashes; merged hunk rollbacks need
their own reviewed content/hash and proof that later changes survive. No hard
reset, blanket restore, clean, history rewrite or backup deletion is part of
this workflow. Never reuse the baseline's one-run helper as a generic runner.

Datasets, generated artifacts, logs and backups remain ignored. Only the two
navigation text files and 13 required archived source proofs are tracked within
their otherwise ignored directories. `organize.py` is retained for imported
safety fixtures, not as a new cleanup command. The capital-stock rename is
equivalent; the separate cleaning-script change (`>= 2003` to `== 2003`) remains
uncommitted. No exit estimates were rerun, and no remote push is part of baseline
creation. Historical receipts keep their original bytes and validation dates;
they do not certify new execution or the revised guidance.
