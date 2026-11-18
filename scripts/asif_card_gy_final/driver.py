"""GY-only final-release phase driver. No matching or historical entry points."""
from pathlib import Path
import json
import hashlib
import shutil
import subprocess
import sys
import os
from datetime import datetime,timezone,timedelta

ROOT=Path(__file__).resolve().parents[2]
CONFIG=Path(os.environ.get('GY_FINAL_CONFIG',str(ROOT/'config/asif_card_gy_final.json')))


def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def save(p,x):Path(p).write_text(json.dumps(x,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def sha(p):
    h=hashlib.sha256()
    with Path(p).open('rb') as stream:
        for b in iter(lambda:stream.read(8<<20),b''):h.update(b)
    return h.hexdigest()


def initialize(c):
    """Checkpoint a future fresh run; never alter an existing release or branch."""
    run=ROOT/c['run'];stage=Path(c['staging'])
    assert not run.exists() and not stage.exists()
    for path in c['outputs'].values():assert not (ROOT/path).exists()
    def git(*args):return subprocess.check_output(['git','--no-optional-locks',*args],cwd=ROOT)
    branch=git('branch','--show-current').decode().strip()
    assert branch.startswith('codex/'),'Create the reviewed task branch first'
    def existing_parent(p):
        p=Path(p)
        while not p.exists():p=p.parent
        return p
    assert shutil.disk_usage(existing_parent(stage)).free>80_000_000_000
    assert shutil.disk_usage(existing_parent(ROOT/next(iter(c['outputs'].values())))).free>35_000_000_000
    frozen_path='scripts/asif_card/stage1_asif/sources.json'
    trusted=git('cat-file','blob','8d38af0042abdc811a289ef4a46a107ba9903d88:'+frozen_path)
    assert trusted==(ROOT/frozen_path).read_bytes()
    frozen=json.loads(trusted)
    for f in frozen.values():assert sha(ROOT/f['path'])==f['sha256']
    now=datetime.now(timezone(timedelta(hours=8))).strftime('%Y%m%d_%H%M%S')
    external=Path('D:/codex-task-checkpoints')/('gy-final-'+now)
    external.mkdir(parents=True,exist_ok=False)
    log='quality_reports/session_logs/2026-10-24_industry_2002_audit.md'
    shutil.copy2(ROOT/log,external/'session_log_before.md')
    for name,args in {'head':('rev-parse','HEAD'),'branch':('branch','--show-current'),
        'index':('ls-files','--stage','-z'),'status':('status','--porcelain=v1','-z'),
        'working.diff':('diff','--binary','--no-ext-diff'),
        'staged.diff':('diff','--cached','--binary','--no-ext-diff')}.items():
        (external/name).write_bytes(git(*args))
    tracked={}
    for raw in git('ls-files','-z').split(b'\0'):
        if raw:
            p=raw.decode('utf-8');tracked[p]=sha(ROOT/p) if (ROOT/p).is_file() else None
    inventory={}
    for directory,dirs,files in os.walk(ROOT):
        dirs[:]=[d for d in dirs if d!='.git']
        for name in files:
            p=Path(directory)/name;k=p.relative_to(ROOT).as_posix()
            if k!=log:
                info=p.stat();inventory[k]=[info.st_size,info.st_mtime_ns]
    save(external/'manifest.json',dict(start_HEAD=git('rev-parse','HEAD').decode().strip(),
        start_branch=branch,task_branch=branch,frozen=frozen,tracked=tracked,inventory=inventory,
        allowed_append=log,external=str(external),staging=str(stage)))
    stage.mkdir(parents=True);run.mkdir(parents=True)
    save(run/'checkpoint.json',dict(external=str(external),staging=str(stage),branch=branch,
        manifest_sha256=sha(external/'manifest.json')))
    assert sha(ROOT/c['source'])==c['source_sha256'],'STOP: source checksum mismatch'
    save(run/'raw_authenticated.json',dict(passed=True,source=c['source'],source_sha256=c['source_sha256'],
        rows=c['expected']['rows'],variables=c['expected']['original_variables']))


def authenticate(c):
    run=ROOT/c['run'];assert not (run/'inputs_authenticated.json').exists()
    assert read(run/'raw_authenticated.json')['source_sha256']==c['source_sha256']
    # Approved current ledgers are authenticated by their own completed receipts.
    sources=[('output/asif_card_boundary_approved_20261116','delivery_verified.json'),
             ('output/asif_card_manual_review_20261117','delivery_verified.json'),
             ('output/stage3_accepted_links_20261118','verified.json'),
             ('output/stage3_overlap_decisions_20261118','verified.json'),
             ('output/same_GY_year_exclusions_20261118','verified.json')]
    pins={}
    for directory,receipt_name in sources:
        base=ROOT/directory;s=read(base/'summary.json');r=read(base/receipt_name)
        assert r['passed']
        if 'summary_sha256' in r:assert sha(base/'summary.json')==r['summary_sha256']
        for name in ('summary.json',receipt_name):pins[(base/name).relative_to(ROOT).as_posix()]=sha(base/name)
        ex=s['exports'];ex=ex.values() if isinstance(ex,dict) else ex
        for e in ex:
            if 'name' in e:
                name=e['name']
            else:
                name=next(k for k,v in s['exports'].items() if v is e)
            for ext,key in (('dta','sha256'),('rds','rds_sha256')):
                p=base/'data'/f'{name}.{ext}'
                if key in e and p.is_file():
                    assert sha(p)==e[key],str(p)
    for key,path in c['inputs'].items():
        assert 'kl_' not in path.lower() and '/kl/' not in path.lower(),key
        p=ROOT/path;assert p.is_file(),path;pins[path]=sha(p)
    assert shutil.disk_usage(c['staging']).free>80_000_000_000
    assert shutil.disk_usage(ROOT/'Data').free>35_000_000_000
    save(run/'inputs_authenticated.json',dict(passed=True,input_sha256=pins,source_sha256=c['source_sha256'],config_sha256=sha(CONFIG)))
    save(run/'storage_location_established.json',dict(passed=True,staging=c['staging'],publication=str(ROOT/'Data'),
        free_staging_bytes=shutil.disk_usage(c['staging']).free,free_publication_bytes=shutil.disk_usage(ROOT/'Data').free,
        reserve_bytes=c['reserve_bytes_per_drive'],large_binary_exports_started=False))
    print('Phase 1 passed: approved GY inputs authenticated; C staging/D publication established.',flush=True)


def main():
    c=read(CONFIG);mode=sys.argv[1]
    if mode=='init':initialize(c);return
    if mode=='authenticate':authenticate(c);return
    modules={'verify-metadata':'verify_metadata.py','preflight':'binary.py',
             'export':'binary.py','verify-binaries':'verify_binaries.py',
             'publish':'binary.py','verify-preservation':'verify_preservation.py'}
    assert mode in modules
    args=[sys.executable,'-B',str(Path(__file__).parent/modules[mode])]
    if mode in ('preflight','export','publish'):args.append(mode)
    subprocess.check_call(args,cwd=ROOT)


if __name__=='__main__':main()
