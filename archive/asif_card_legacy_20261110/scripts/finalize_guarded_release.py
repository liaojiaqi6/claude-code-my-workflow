"""Validate the paired guarded release and adopt its three navigation files."""
from pathlib import Path
import hashlib,json,os,re,sys,time
from asif_panel_final_build import require,sha
from asif_guarded_export import publish
P=Path('output/asif_KL_guarded_20261109');C=Path('output/asif_card_guarded_20261109')
def read(p):return json.loads(Path(p).read_text(encoding='utf-8-sig'))
def md5(p):return hashlib.md5(Path(p).read_bytes()).hexdigest()
def replace_with_retry(source,target):
    for attempt in range(30):
        try:os.replace(source,target);return
        except PermissionError:
            if attempt==29:raise
            time.sleep(0.1)
def check_native_text(log):
    unwrapped=re.sub(r'\r?\n> ?', '',log)
    require('ALL GUARDED ASIF CARD CHECKS PASSED' in [z.strip() for z in log.splitlines()]
        and re.search(r'^\s*log:\s+[^\r\n]*stata_verify\.log\s*$',unwrapped,re.M),
        'Native Stata standalone success or log path missing')
    require(re.search(r'^\s*closed on:\s*\S[^\r\n]*$',log,re.M),
        'Native log not actually closed')
def recover_publication_receipt(root,verified):
    receipt=root/'published.json'
    if not receipt.exists():return
    try:
        existing=read(receipt)
    except (json.JSONDecodeError,UnicodeDecodeError):
        # Repair only this generated receipt after authenticating BOTH final data files.
        for item in verified['outputs']:
            require(Path(item['final']).exists() and sha(item['final'])==item['sha256'],
                'Malformed publication receipt has unverified final data')
        raw=receipt.read_bytes();backup=root/('published.malformed.'+hashlib.sha256(raw).hexdigest()[:16]+'.json')
        if backup.exists():require(backup.read_bytes()==raw,'Malformed receipt backup differs')
        else:
            with backup.open('xb') as f:f.write(raw)
        pending=root/'published.json.recovery.pending'
        pending.write_text(json.dumps(verified,indent=2),encoding='utf-8')
        require(read(pending)==verified,'Recovered publication receipt readback differs')
        replace_with_retry(pending,receipt)
    else:require(existing==verified,'Existing publication receipt is valid but inconsistent')
def adopt_navigation(targets,texts,backups,receipts,payload,fail_after=None):
    staged=[];pending_receipts=[];changed=[];published=[]
    require(all(not r.exists() for r in receipts),'Adoption receipts already exist')
    for t,txt in zip(targets,texts):
        pending=t.with_name(t.name+'.guarded.pending');pending.write_bytes(txt.encode('utf-8'));staged.append(pending)
    for r in receipts:
        pending=r.with_name(r.name+'.pending');pending.write_text(json.dumps(payload,indent=2),encoding='utf-8')
        pending_receipts.append(pending)
    try:
        for i,(t,p) in enumerate(zip(targets,staged),1):
            replace_with_retry(p,t);changed.append(t)
            if fail_after==i:raise RuntimeError('Injected navigation failure')
        for t,txt in zip(targets,texts):require(t.read_bytes()==txt.encode('utf-8'),'Navigation readback')
        for i,(r,p) in enumerate(zip(receipts,pending_receipts),1):
            replace_with_retry(p,r);published.append((r,p))
            if fail_after==f'receipt{i}':raise RuntimeError('Injected adoption receipt failure')
        for r in receipts:require(read(r)==payload,'Adoption receipt readback')
    except BaseException:
        for r,p in reversed(published):replace_with_retry(r,p)
        for t in changed:
            pending=t.with_name(t.name+'.rollback.pending');pending.write_bytes(backups[t]);replace_with_retry(pending,t)
        raise
def finalize():
    require(not(P/'adopted.json').exists(),'Release already adopted')
    spec=read(P/'export_spec.json');summary=read(C/'summary.json')
    run=read(P/'native_run.json');require(run['exit_code']==0,'Native Stata process failed')
    log=(P/'stata_verify.log').read_text(encoding='utf-8',errors='replace')
    check_native_text(log)
    require((P/'stata_verify.log').stat().st_mtime_ns>=run['started_ns']
        and run['started_ns']>=max(Path(f).stat().st_mtime_ns for f in
          ['scripts/Stata/asif_guarded/00_master.do',str(P/'stata_expected.do'),
           str(C/'tables_exported_verified.rds')]),'Stale native log or run')
    gate=read(P/'release_gates.json')
    require(gate['passed'] and gate['score']>=80,'Release gates incomplete')
    for f,digest in gate['artifact_sha256'].items():require(sha(f)==digest,'Gate artifact changed: '+f)
    require(gate['native_exit_code']==run['exit_code'] and gate['native_log_sha256']==sha(P/'stata_verify.log'),
        'Native evidence changed')
    oldtargets=[Path('Data/MAIN_ANALYSIS_DATA.txt'),Path('Data/CURRENT_ASIF_CARD_LINKAGE.txt'),
        Path('scripts/Stata/asif_analysis/use_analysis_panel.do')]
    for t in oldtargets:require(t.read_bytes()==(P/('previous_'+t.name)).read_bytes(),'Navigation changed during rebuild')
    recover_publication_receipt(P,read(P/'export_verified.json'))
    publish()
    newtexts=[
        f'''Current ASIF analysis — guarded KL rebuild, 2026-11-09
D:/my-project/{spec['analysis']}

{spec['analysis_rows']:,} observations; {spec['analysis_histories']:,} histories; 240 variables.
Selection: duplicate_review == 0 only. All source business bytes unchanged.
Full source: D:/my-project/{spec['full']}
Years: 1998–2009, 2011–2013; no 2010 file. Key: kl_firm_id year.
Prior relaxed IDs are reference only: pre_guarded_kl_firm_id.
Guide: D:/my-project/{P.as_posix()}/README.md
Paired CARD release: D:/my-project/{C.as_posix()}/firm_registry_links.dta
Previous data and exit results preserved. Exit regressions have not been rerun.
''',
        f'''Current ASIF–CARD linkage — fresh guarded-ID rematch, 2026-11-09
D:/my-project/{C.as_posix()}/firm_registry_links.dta

PAIR ONLY WITH: D:/my-project/{spec['analysis']}
Histories: {summary['matched_firms']:,} matched; {summary['ambiguous_firms']:,} ambiguous; {summary['unmatched_firms']:,} unmatched.
Observations: {summary['matched_observations']:,} matched; {summary['ambiguous_observations']:,} ambiguous; {summary['unmatched_observations']:,} unmatched.
Raw registry dictionary/payloads frozen at the 20261108 release (908929 entities).
Shared entities have disjoint complete source-year sets. No ASIF IDs merged by CARD matching.
Guide: D:/my-project/{C.as_posix()}/README.md
Exit results remain output/exit_KL_20261105. They were not rerun on these identities.
''',
        f'''* Current paired guarded KL analysis, verified 2026-11-09.
version 16
clear all
set more off
use "D:/my-project/{spec['analysis']}", clear
assert _N==3954113 & duplicate_review==0
isid kl_firm_id year
egen byte __guard_tag=tag(kl_firm_id)
count if __guard_tag
assert r(N)=={spec['analysis_histories']}
drop __guard_tag
xtset kl_firm_id year
* Prior identities and historical warning fields are reference metadata.
* Current review field: guarded_review; not an additional sample exclusion.
* Pair only with output/asif_card_guarded_20261109/firm_registry_links.dta.
''']
    adopted=dict(passed=True,paired_adoption=True,analysis=spec['analysis'],card_root=str(C),
        previous_navigation={str(t):str(P/('previous_'+t.name)) for t in oldtargets},
        current_sha256={str(t):hashlib.sha256(txt.encode('utf-8')).hexdigest() for t,txt in zip(oldtargets,newtexts)},
        gate_sha256=sha(P/'release_gates.json'))
    adopt_navigation(oldtargets,newtexts,{t:(P/('previous_'+t.name)).read_bytes() for t in oldtargets},
        [P/'adopted.json',C/'paired_adopted.json'],adopted)
    print('Verified guarded ASIF and CARD releases adopted together.')
if __name__=='__main__':finalize()
