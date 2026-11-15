"""Reversible organization of the approved ASIF/CARD release; never match firms."""
from pathlib import Path
import argparse, hashlib, json, os, re, shutil, sys
ROOT = Path(__file__).resolve().parents[2]
ARCHIVE = ROOT / 'archive/asif_card_legacy_20261110'
REPORT = ROOT / 'quality_reports/asif_card_cleanup_20261110'
CONFIG = ROOT / 'config/asif_card_reference.json'

def require(ok, message):
    if not ok: raise RuntimeError(message)

def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        for block in iter(lambda: f.read(8 << 20), b''): h.update(block)
    return h.hexdigest()

def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    pending=path.with_name(path.name+'.pending')
    payload=(json.dumps(value, ensure_ascii=False, indent=2)+'\n').encode('utf-8')
    pending.write_bytes(payload)
    require(pending.read_bytes()==payload,'Manifest readback failed')
    pending.replace(path)

def relative(path): return Path(path).resolve().relative_to(ROOT).as_posix()

def safe(path):
    require(Path(path).resolve().is_relative_to(ROOT), 'Path escaped project: ' + str(path))
    return Path(path)

def classify():
    """Explicit matching scope; shared libraries and unrelated research stay live."""
    keep_outputs = {'asif_card_fullname_20261110', 'asif_fullname_code_only_20261110'}
    output_prefix = ('asif_card_', 'asif_CARD_', 'asif_KL_', 'asif_kou_',
        'asif_name_date_', 'asif_fullname_', 'asif_held_phone_', 'asif_presence_',
        'asif_panel_final_', 'asif_analysis_', 'asif_2009_coded_', 'registry_duplicate_',
        'registry_same_org_', 'unique_registry_', 'supplier_status_date_')
    # Named dated producers; generic library files are retained in scripts/R.
    r_prefix = ('asif_kl_', 'asif_presence_', 'asif_analysis_', 'asif_2009_',
        'audit_kl_', 'audit_card_', 'check_card_', 'correct_kl_', 'diagnose_card_',
        'export_card_', 'export_kl_', 'export_guarded_', 'export_fullname_',
        'export_name_date_', 'export_relaxed_kl_', 'export_updated_kl_',
        'extract_updated_kl_', 'finalize_card_', 'finalize_kl_', 'finalize_relaxed_kl_',
        'finalize_updated_kl_', 'guard_kl_', 'kl_all_', 'kl_name_',
        'match_card_', 'match_fullname_', 'match_guarded_', 'match_name_date_',
        'match_relaxed_kl_', 'match_updated_kl_', 'prepare_card_', 'prepare_guarded_',
        'prepare_kl_', 'prepare_relaxed_kl_', 'prepare_apply_relaxed_',
        'present_kl_', 'probe_guarded_', 'profile_card_', 'profile_kl_',
        'record_kl_', 'recheck_kl_', 'rebuild_kl_', 'reuse_card_',
        'screen_fullname_', 'screen_name_date_', 'apply_fullname_', 'apply_name_date_',
        'seal_fullname_', 'seal_guarded_', 'seal_name_date_', 'summarize_fullname_',
        'summarize_guarded_', 'summarize_name_date_', 'test_card_', 'test_fullname_',
        'test_guarded_', 'test_name_date_', 'test_relaxed_', 'verify_card_',
        'verify_export_kl_', 'verify_fullname_', 'verify_guarded_', 'verify_kl_',
        'verify_name_date_', 'verify_relaxed_', 'verify_updated_kl_')
    py_prefix = ('asif_2009_', 'asif_analysis_', 'asif_fullname_', 'asif_guarded_',
        'asif_kl_', 'asif_name_date_', 'adopt_asif_', 'diagnose_card_', 'document_fullname_',
        'document_guarded_', 'document_name_date_', 'finalize_fullname_',
        'finalize_guarded_', 'finalize_kl_card_', 'finalize_name_date_',
        'guarded_extract_', 'inspect_name_date_', 'prepare_fullname_',
        'prepare_name_date_', 'publish_establishment_card_', 'publish_exact_card_',
        'publish_missing_establishment_card_', 'publish_registration_card_',
        'publish_relaxed_card_', 'publish_temporal_card_', 'run_fullname_card_',
        'run_name_date_', 'seal_fullname_', 'seal_name_date_', 'test_establishment_card_',
        'test_exact_card_', 'test_fullname_', 'test_guarded_', 'test_missing_establishment_card_',
        'test_name_date_', 'test_registration_card_', 'verify_fullname_',
        'verify_guarded_', 'verify_kl_global_', 'verify_name_date_', 'write_guarded_')
    candidates = set()
    for d in (ROOT/'output').iterdir():
        if d.is_dir() and d.name.startswith(output_prefix) and d.name not in keep_outputs:
            candidates.update(p for p in d.rglob('*') if p.is_file())
        elif d.is_file() and 'cleanup' not in d.name.lower() and d.name.lower().startswith(
                ('fullname_','name_date_','guarded_','asif_card_','asif_kl_','card_','kl_')):
            candidates.add(d)
    final_data = {'ASIF1998_2013_KL_panel_fullname_20261110.dta',
                  'ASIF1998_2013_KL_analysis_fullname_20261110.dta'}
    for p in (ROOT/'Data').glob('ASIF1998_2013_KL_*.dta'):
        # The unchanged 2026-11-05 exit pipeline still reads this historical base.
        if p.name not in final_data and p.name!='ASIF1998_2013_KL_analysis.dta': candidates.add(p)
    for p in (ROOT/'scripts/R').glob('*.R'):
        if p.name.startswith(r_prefix) or p.name.startswith(('50_inspect_prematched_',
                '52_profile_prematched_','53_count_prematched_')) or re.match(r'^(78|79|80|81|82|83|84|85|86)_.*registry',p.name):
            candidates.add(p)
    for p in (ROOT/'scripts').iterdir():
        if p.is_file() and p.suffix in ('.py', '.ps1', '.cpp', '.h', '.o') and p.name.startswith(py_prefix):
            candidates.add(p)
    for p in (ROOT/'scripts/__pycache__').glob('*.pyc'):
        original=p.name.split('.cpython-',1)[0]+'.py'
        if ROOT/'scripts'/original in candidates:candidates.add(p)
    for name in ['native_invocation.log','run_registry_resolutions.log',
                 'excluded_conflicting_observations.log']:
        p=ROOT/name
        if p.exists():candidates.add(p)
    for d in (ROOT/'scripts/Stata').iterdir():
        if d.is_dir() and d.name != 'asif_analysis' and (
                d.name.startswith(('asif_card_', 'asif_name_date', 'asif_guarded',
                    'asif_kou_', 'asif_KL_', 'kl_global_', 'kl_telephone_'))):
            candidates.update(p for p in d.rglob('*') if p.is_file())
    for name in ['78_unique_registry_exact_merge.do','86_apply_registry_resolutions.do',
                 'run_unique_registry_merge.do','run_registry_resolutions.do']:
        p=ROOT/'scripts/Stata'/name
        if p.exists():candidates.add(p)
    # Helpers still read by the approved engines remain in one common library location.
    for name in ('guarded_identity_helpers.R', 'name_date_continuity_checked_helpers.R',
                 'fullname_code_only_helpers.R', 'card_temporal_helpers.R',
                 'guarded_card_helpers.R', 'card_exact_name_helpers.R'):
        candidates.discard(ROOT/'scripts/R'/name)
    # Do not break unrelated analysis scripts importing an old generic utility.
    candidates.discard(ROOT/'scripts/asif_panel_final_build.py')
    return sorted(candidates)

def prepare():
    require(not CONFIG.exists(), 'Cleanup configuration already exists')
    REPORT.mkdir(parents=True, exist_ok=True)
    originals = ['AGENTS.md', 'MEMORY.md', 'README.md', 'scripts/ASIF_KL_WORKFLOW.md', '.gitignore']
    for name in originals:
        p=ROOT/name
        if p.exists():
            b=REPORT/'before'/name; b.parent.mkdir(parents=True, exist_ok=True); shutil.copy2(p,b)
    pair=json.loads((ROOT/'output/asif_card_fullname_20261110/pairing.json').read_text())
    selected={
      'output/asif_kou_liu_20261103/raw_identity.rds':'Data/asif_card_inputs/asif/raw_identity.rds',
      'output/asif_kou_liu_20261103/keys.rds':'Data/asif_card_inputs/asif/keys.rds',
      'output/asif_kou_liu_20261103/dedup_index.rds':'Data/asif_card_inputs/asif/dedup_index.rds',
      'output/asif_card_name_date_20261109/asif_histories.rds':'Data/asif_card_inputs/asif/identity_records.rds',
      'output/asif_card_missing_establishment_20261108/registry_entities.rds':'Data/asif_card_inputs/registry/entities.rds',
      'output/asif_card_missing_establishment_20261108/registry_org_aliases.rds':'Data/asif_card_inputs/registry/organization_aliases.rds',
      'output/asif_card_missing_establishment_20261108/registry_full_name_aliases.rds':'Data/asif_card_inputs/registry/full_name_aliases.rds',
      'output/asif_card_missing_establishment_20261108/registry_source_records.rds':'Data/asif_card_inputs/registry/source_records.rds',
      'output/asif_KL_relaxed_applied_20261107/accepted_pairs.rds':'Data/asif_card_inputs/decisions/approved_1291_pairs.rds',
      'output/asif_card_ambiguity_20261110/firm_blocker_classification.dta':'Data/asif_card_inputs/decisions/fullname_scope_classification.dta',
    }
    items=[]
    for p in classify():
        old=relative(p); dest=selected.get(old,relative(ARCHIVE/old)); st=p.stat()
        require(old not in [x['original'] for x in items], 'Duplicate source')
        item=dict(original=old,destination=dest,size=st.st_size,mtime_ns=st.st_mtime_ns,
                  inode=st.st_ino,role='input' if old in selected else 'archive')
        if st.st_size < 2 << 20: item['sha256']=sha(p)
        items.append(item)
    raw=[p for p in (ROOT/'Data').glob('*') if p.is_file() and
        (re.fullmatch(r'pkugq\d{4}\.dta',p.name) or '工商注册' in p.name)]
    raw_manifest=[dict(path=relative(p),size=p.stat().st_size,mtime_ns=p.stat().st_mtime_ns,
                       inode=p.stat().st_ino) for p in raw]
    config=dict(version='20261110',archive=relative(ARCHIVE),report=relative(REPORT),
        final_full=pair['paired_full'],final_analysis=pair['paired_analysis'],
        card='output/asif_card_fullname_20261110',stage1='output/asif_fullname_code_only_20261110',
        expected=dict(source_rows=3977347,source_histories=891402,analysis_rows=3954113,
                      analysis_histories=876197,matched=740971,matched_rows=3570360,
                      ambiguous=14796,ambiguous_rows=54070,unmatched=120430,unmatched_rows=329683),
        dataset_sha256={x['path']:x['sha256'] for x in pair['files']},
        path_map={x['original']:x['destination'] for x in items},raw=raw_manifest,
        full_matching_executed=False)
    write(REPORT/'inventory.json',dict(status='prepared',items=items))
    write(CONFIG,config)
    print(f'Prepared {len(items)} reversible moves; {len(raw_manifest)} raw inputs protected.')

def archive():
    config=json.loads(CONFIG.read_text(encoding='utf-8')); inv=json.loads((REPORT/'inventory.json').read_text(encoding='utf-8'))
    gate=REPORT/'prearchive_verified.json'
    require(gate.exists(), 'Prearchive validation required')
    verified=json.loads(gate.read_text(encoding='utf-8'))
    require(verified['passed'] and verified['inventory_sha256']==sha(REPORT/'inventory.json')
        and verified['config_sha256']==sha(CONFIG), 'Prearchive inventory/config changed')
    review=ROOT/'quality_reports/2026-11-10_ASIF_CARD_cleanup_review.md'
    text=review.read_text(encoding='utf-8') if review.exists() else ''
    score=re.search(r'\*\*Score:\*\*\s*(\d+)/100',text)
    require(score is not None and int(score.group(1))>=80 and
        'Open Critical/High/Medium: 0' in text, 'Independent review required')
    require(all(digest in text for digest in [sha(CONFIG),sha(REPORT/'inventory.json'),sha(__file__)]),
        'Review must bind the current configuration, inventory and organizer')
    protected={config['final_full'],config['final_analysis']}|{r['path'] for r in config['raw']}
    require(not protected.intersection(x['original'] for x in inv['items']), 'Protected input scheduled for move')
    receipt=REPORT/'archive_verified.json'
    require(not receipt.exists(),'Archive already adopted')
    moved=[]
    try:
        for x in inv['items']:
            src=safe(ROOT/x['original']); dst=safe(ROOT/x['destination'])
            require(not dst.exists(), 'Archive destination exists: '+str(dst))
            st=src.stat(); require((st.st_size,st.st_mtime_ns,st.st_ino)==
                (x['size'],x['mtime_ns'],x['inode']), 'Source changed before move: '+str(src))
            if 'sha256' in x: require(sha(src)==x['sha256'], 'Source hash changed')
            dst.parent.mkdir(parents=True,exist_ok=True); src.rename(dst); moved.append((src,dst,x))
            require(dst.stat().st_ino==x['inode'], 'Move changed file identity')
        for raw in config['raw']:
            st=(ROOT/raw['path']).stat();require((st.st_size,st.st_mtime_ns,st.st_ino)==
                (raw['size'],raw['mtime_ns'],raw['inode']), 'Protected raw input changed')
        write(receipt,dict(passed=True,files=len(moved),
            logical_bytes=sum(x['size'] for _,_,x in moved),permanent_deletions=0,
            raw_inputs_unchanged=True,inventory_sha256=sha(REPORT/'inventory.json')))
        require(json.loads(receipt.read_text(encoding='utf-8'))['files']==len(moved),
            'Archive receipt readback failed')
    except BaseException:
        errors=[]
        if receipt.exists():
            try:
                prefix=receipt.name+'.withdrawn.'+sha(receipt)[:16]
                diagnostic=receipt.with_name(prefix);counter=0
                while diagnostic.exists():
                    counter+=1;diagnostic=receipt.with_name(prefix+'.'+str(counter))
                receipt.rename(diagnostic)
            except BaseException as error:errors.append(error)
        for src,dst,x in reversed(moved):
            try:
                src.parent.mkdir(parents=True,exist_ok=True);dst.rename(src)
            except BaseException as error:errors.append(error)
        require(not errors,'Archive rollback errors: '+repr(errors))
        raise
    print(f'Archived/organized {len(moved)} files; no permanent deletions.')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('mode',choices=['prepare','archive'])
    args=parser.parse_args();globals()[args.mode]()
