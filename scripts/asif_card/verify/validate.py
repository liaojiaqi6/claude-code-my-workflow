"""Validate immutable accepted data and relocated dependencies; no matching."""
from pathlib import Path
import argparse,hashlib,json,sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from common.paths import ROOT,config,resolve
from common.stata import read_layout,sha,require

def stamp(p):
    s=p.stat();return dict(size=s.st_size,mtime_ns=s.st_mtime_ns,inode=s.st_ino)

def validate(phase,hash_data=False):
    c=config();report=ROOT/c['report'];report.mkdir(parents=True,exist_ok=True)
    gate=json.loads((ROOT/c['card']/'delivery_verified.json').read_text(encoding='utf-8'))
    missing=[]
    for p,h in gate['artifact_sha256'].items():
        q=resolve(p)
        if sha(q)!=h:missing.append(p)
    require(not missing,'Sealed dependency changed: '+repr(missing))
    final=[]
    for name,expected in c['dataset_sha256'].items():
        p=ROOT/name;l=read_layout(p)
        rows=c['expected']['source_rows' if name==c['final_full'] else 'analysis_rows']
        require(l['n']==rows and l['k']==248,'Accepted data header changed')
        before=report/'accepted_data_before.json'
        previous=json.loads(before.read_text(encoding='utf-8')) if before.exists() else {}
        if hash_data:
            require(sha(p)==expected,'Accepted data SHA256 changed: '+name)
            evidence='full_sha256'
        else:
            old=previous.get(name)
            require(old is not None and old['stamp']==stamp(p) and old['sha256']==expected,
                'Initial complete accepted-data hash required; use --hash-data')
            evidence='unchanged_file_identity_after_complete_sha256'
        final.append(dict(path=name,sha256=expected,stamp=stamp(p),evidence=evidence))
    if phase=='before':
        (report/'accepted_data_before.json').write_bytes(json.dumps(
            {x['path']:x for x in final},indent=2).encode())
    for raw in c['raw']:
        require(stamp(ROOT/raw['path'])=={k:raw[k] for k in ['size','mtime_ns','inode']},
            'Original raw input changed: '+raw['path'])
    rel=json.loads((report/f'relationships_{phase}.json').read_text(encoding='utf-8'))
    require(rel['passed'] and not rel['full_matching_executed'],'Relationship verification missing')
    inv=json.loads((report/'inventory.json').read_text(encoding='utf-8'))
    for item in inv['items']:
        p=resolve(item['original']);require(stamp(p)=={k:item[k] for k in ['size','mtime_ns','inode']},
            'Inventory identity changed: '+item['original'])
        if 'sha256' in item:require(sha(p)==item['sha256'],'Inventory small-file hash changed')
    receipt=dict(passed=True,phase=phase,accepted_data=final,
        accepted_sealed_bindings=len(gate['artifact_sha256']),relocated_dependencies=len(inv['items']),
        relationship_receipt_sha256=sha(report/f'relationships_{phase}.json'),
        raw_inputs_unchanged=True,full_matching_executed=False,
        inventory_sha256=sha(report/'inventory.json'),
        config_sha256=sha(ROOT/'config/asif_card_reference.json'))
    path=report/('prearchive_verified.json' if phase=='before' else 'postarchive_verified.json')
    path.write_bytes((json.dumps(receipt,indent=2)+'\n').encode())
    print('Accepted-release data, relationships and dependency bindings PASSED ('+phase+').')

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--phase',choices=['before','after'],default='after')
    p.add_argument('--hash-data',action='store_true');a=p.parse_args();validate(a.phase,a.hash_data)
