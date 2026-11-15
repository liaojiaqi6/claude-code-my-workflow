"""Authenticate CARD rematch receipts before paired pointer publication."""
from pathlib import Path
from datetime import datetime
import hashlib,json,re
from asif_panel_final_build import require,sha
OUT=Path('output/asif_card_fullname_20261110')
PASS='ALL FULLNAME ASIF CARD CHECKS PASSED'

def read(p):return json.loads(Path(p).read_text(encoding='utf-8-sig'))

def md5(p):
    h=hashlib.md5()
    with Path(p).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''):h.update(b)
    return h.hexdigest()

def stamp(p):
    s=Path(p).stat()
    return dict(size=s.st_size,mtime_ns=s.st_mtime_ns,inode=s.st_ino)

def physical_path(obj):
    final=Path(obj['path']);staging=Path(obj['staging'])
    require(final.exists()!=staging.exists(),'Ambiguous staged/final ASIF state')
    return final if final.exists() else staging

def check_byte_checker(binary):
    identities=binary.get('verification_code_sha256',{})
    expected=Path('scripts/verify_fullname_binary.py').resolve()
    normalized={Path(p).resolve():h for p,h in identities.items()}
    require(expected in normalized and normalized[expected]==sha(expected),
        'Expected independent binary checker missing or stale')
    for p,h in identities.items():require(sha(p)==h,'Byte verifier changed: '+p)

def check_native(text):
    require(len(re.findall(r'(?m)^'+PASS+r'\s*$',text))==1,'Native printed PASS missing')
    found=re.findall(r'(?m)^\s*closed on:\s+(\d{1,2}\s+[A-Za-z]{3}\s+\d{4},\s+\d{2}:\d{2}:\d{2})\s*$',text)
    require(len(found)==1,'Native closed-log marker missing')
    return datetime.strptime(found[0],'%d %b %Y, %H:%M:%S')

def seal():
    require(not(OUT/'delivery_verified.json').exists(),'Delivery gate already exists')
    pair=read(OUT/'pairing.json');require(pair['passed'],'Pairing incomplete')
    for obj in pair['files']:require(stamp(physical_path(obj))==obj['stamp'],'Paired ASIF file changed')
    for p,h in pair['input_sha256'].items():require(sha(p)==h,'Pairing source changed')
    for p,o in pair['navigation'].items():
        require(sha(p)==o['sha256']==sha(o['backup']),'Previous navigation changed')
    receipts=read(OUT/'r_gates_verified.json')
    require(receipts['passed'],'Independent R/export gates incomplete')
    bound={str(OUT/'r_gates_verified.json'):sha(OUT/'r_gates_verified.json')}
    for p,h in receipts['artifact_sha256'].items():require(sha(p)==h,'R gate changed: '+p)
    bound.update(receipts['artifact_sha256'])
    panel=Path('output/asif_fullname_code_only_20261110')
    graph=read(panel/'independent_graph_verified.json')
    require(graph['passed'] and graph['full_raw_name_pair_universe_rebuilt']
        and graph['complete_source_competition_passed'],'Full-name graph replay missing')
    require(graph['code_sha256']==sha('scripts/verify_fullname_graph.py'),'Graph verifier changed')
    for p,h in graph['input_sha256'].items():require(sha(p)==h,'Graph replay input changed: '+p)
    bound.update(graph['input_sha256'])
    binary=read(panel/'export_verified.json')
    require(binary['passed'] and binary['all_business_bytes_unchanged'] and
        binary['independent_metadata_readback'],'Independent business-byte readback incomplete')
    verified_outputs={Path(x['final']).resolve():x['sha256'] for x in binary['outputs']}
    for obj in pair['files']:
        require(obj['sha256']==verified_outputs[Path(obj['path']).resolve()],
            'Native-tested panel differs from independent byte readback')
    check_byte_checker(binary)
    bound.update(binary['verification_code_sha256'])
    bound.update({str(p):sha(p) for p in [panel/'independent_graph_verified.json',
        panel/'export_verified.json',panel/'build_verified.json',panel/'export_spec.json']})
    native=read(OUT/'native_exit.json')
    require(native['passed'] and native['exit_code']==0,'Native Stata process failed')
    require(sha(OUT/'stata_verify.log')==native['log_sha256'],'Native log changed')
    for p,h in native['input_sha256'].items():require(sha(p)==h,'Native tested source/input changed')
    closed=check_native((OUT/'stata_verify.log').read_text(encoding='utf-8'))
    start=datetime.fromisoformat(native['started']);finish=datetime.fromisoformat(native['finished'])
    closed=closed.replace(tzinfo=start.tzinfo)
    require(start.replace(microsecond=0)<=closed<=finish,'Native closure time stale')
    require((OUT/'stata_verify.log').stat().st_mtime>=start.timestamp(),'Native log predates run')
    report=Path('quality_reports/2026-11-10_fullname_merge_CARD_review.md')
    text=report.read_text(encoding='utf-8');score=re.search(r'\*\*Score:\*\*\s*(\d+)/100',text)
    require(score is not None and int(score.group(1))>=80,'Quality gate incomplete')
    require('Open Critical/High/Medium: 0' in text,'Open blocking review findings')
    fixture=read(OUT/'publication_fixtures_verified.json');require(fixture['passed'],'Publication fixtures missing')
    for p,h in fixture['input_sha256'].items():require(sha(p)==h,'Fixture source changed')
    bound.update(fixture['input_sha256'])
    files=[OUT/'pairing.json',OUT/'native_exit.json',OUT/'stata_verify.log',report,
        OUT/'summary.json',OUT/'coverage.json',OUT/'README.md',OUT/'delivery_examples.json',
        OUT/'publication_fixtures_verified.json',Path('scripts/document_fullname_release.py'),
        Path(__file__),Path('scripts/finalize_fullname_card.py')]
    bound.update({str(p):sha(p) for p in files})
    result=dict(passed=True,quality_score=int(score.group(1)),analysis=pair['paired_analysis'],
        card_root=str(OUT),artifact_sha256=bound,asif_business_values_changed=False,
        asif_identities_changed=True,regressions_rerun=False)
    (OUT/'delivery_verified.json').write_bytes(json.dumps(result,indent=2).encode())
    print('CARD delivery gates sealed at '+str(score.group(1))+'/100.',flush=True)

if __name__=='__main__':seal()
