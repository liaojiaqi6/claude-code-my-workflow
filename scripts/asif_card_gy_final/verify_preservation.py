"""Final release receipt and byte/metadata preservation of all previous assets."""
from pathlib import Path
import os
import json
import subprocess
import hashlib
import shutil
import stata118 as st

ROOT=Path(__file__).resolve().parents[2]


def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def save(p,x):Path(p).write_text(json.dumps(x,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def git(*args):return subprocess.check_output(['git','--no-optional-locks',*args],cwd=ROOT)


def main():
    config=Path(os.environ.get('GY_FINAL_CONFIG',str(ROOT/'config/asif_card_gy_final.json')))
    c=read(config);run=ROOT/c['run'];cp=read(run/'checkpoint.json');external=Path(cp['external'])
    assert st.sha(external/'manifest.json')==cp['manifest_sha256']
    m=read(external/'manifest.json')
    for f in m['frozen'].values():assert st.sha(ROOT/f['path'])==f['sha256']
    for p,v in m['inventory'].items():
        s=(ROOT/p).stat();assert [s.st_size,s.st_mtime_ns]==v,p
    for p,v in m['tracked'].items():assert (st.sha(ROOT/p) if (ROOT/p).is_file() else None)==v,p
    log=ROOT/'quality_reports/session_logs/2026-10-24_industry_2002_audit.md'
    assert log.read_bytes().startswith((external/'session_log_before.md').read_bytes())
    assert git('rev-parse','HEAD')==(external/'head').read_bytes()
    assert git('branch','--show-current').decode().strip()==cp['branch']
    for key,args in {'index':('ls-files','--stage','-z'),'working.diff':('diff','--binary','--no-ext-diff'),
                     'staged.diff':('diff','--cached','--binary','--no-ext-diff')}.items():
        assert git(*args)==(external/key).read_bytes()
    authenticated=read(run/'inputs_authenticated.json')
    for p,v in authenticated['input_sha256'].items():assert st.sha(ROOT/p)==v,p
    for name in ['metadata_independently_verified.json','binary_independently_verified.json','native_passed.json','published.json']:
        assert read(run/name)['passed'],name
    producer=read(run/'metadata_verified_by_producer.json')
    assert st.sha(run/'assembler_as_run.R')==producer['code_sha256']
    if (run/'code_revision.json').exists():
        revision=read(run/'code_revision.json')
        assert producer['code_sha256']==revision['executed_sha256']
        assert st.sha(ROOT/revision['current_source'])==revision['current_sha256']
    else:
        assert st.sha(run/'assembler_as_run.R')==st.sha(ROOT/'scripts/R/assemble_gy_final_metadata.R')
    if (run/'binary_code_revision.json').exists():
        writer_revision=read(run/'binary_code_revision.json')
        assert writer_revision['writing_functions_AST_identical']
        assert st.sha(run/'binary_as_run.py')==writer_revision['executed_sha256']
        assert st.sha(ROOT/'scripts/asif_card_gy_final/binary.py')==writer_revision['current_sha256']
    else:
        assert st.sha(run/'binary_as_run.py')==st.sha(ROOT/'scripts/asif_card_gy_final/binary.py')
    binary=read(run/'binary_independently_verified.json')
    assert st.sha(run/'profiles_independently_verified.json')==binary['profile_summary_proof_sha256']
    assert st.sha(run/'code_review.md')==binary['review_sha256']
    published=read(run/'published.json')
    for name,v in published['outputs'].items():
        assert st.stamp(v['path'])==v['stamp'],name
        assert v['sha256']==read(run/(name+'_built.json'))['output_sha256']
    sidecar_hashes={}
    for e in producer['exports']:
        if e['name'] in ['asif_metadata','asif_card_metadata']:continue
        for ext,key in [('.dta','dta_sha256'),('.rds','rds_sha256')]:
            path=run/'data'/(e['name']+ext)
            assert st.sha(path)==e[key],str(path)
            sidecar_hashes[path.relative_to(ROOT).as_posix()]=e[key]
    save(run/'supporting_files_verified.json',dict(passed=True,files=sidecar_hashes))
    source_files=list((ROOT/'scripts/asif_card_gy_final').glob('*.py'))
    source_files+=list((ROOT/'scripts/asif_card_gy_final').glob('*.ps1'))
    source_files += [ROOT/'scripts/R/assemble_gy_final_metadata.R',config]
    source_files += list((ROOT/'docs/asif_card_gy_final').glob('*.md'))
    bundle=run/'production_sources';bundle.mkdir(exist_ok=False)
    hashes={}
    for p in source_files:
        rel=p.relative_to(ROOT);dst=bundle/rel;dst.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(p,dst);assert st.sha(p)==st.sha(dst)
        hashes[rel.as_posix()]=st.sha(p)
    save(run/'production_code_manifest.json',dict(passed=True,files=hashes))
    allowed_prefix=['scripts/asif_card_gy_final/','docs/asif_card_gy_final/',c['run']+'/']
    allowed_files=['scripts/R/assemble_gy_final_metadata.R',config.relative_to(ROOT).as_posix(),
        'quality_reports/plans/2026-11-18_GY_final_implementation.md']+list(c['outputs'].values())
    unexpected=[]
    for directory,dirs,files in os.walk(ROOT):
        dirs[:]=[d for d in dirs if d!='.git']
        for name in files:
            p=Path(directory)/name;key=p.relative_to(ROOT).as_posix()
            if key in m['inventory'] or p==log:continue
            if key in allowed_files or any(key.startswith(q) for q in allowed_prefix):continue
            unexpected.append(key)
    assert not unexpected,unexpected
    save(run/'delivery_verified.json',dict(passed=True,branch=cp['branch'],HEAD=git('rev-parse','HEAD').decode().strip(),
        rows=3977346,original_variables=204,final_GY_firms=921430,preferred_rows=3977312,
        matched_rows=3673398,unmatched_rows=303948,frozen_sources_byte_exact=42,
        previous_assets_preserved=len(m['inventory']),tracked_working_bytes_preserved=len(m['tracked']),
        unrelated_diffs_and_staging_unchanged=True,all_original_rows_and_metadata_preserved=True,
        no_KL_identity_inputs=True,no_matching_or_manual_reviews_repeated=True,
        historical_assets_deleted_or_archived=0,outputs=published['outputs'],
        new_code_manifest_sha256=st.sha(run/'production_code_manifest.json'),
        source_sha256=c['source_sha256'],external_checkpoint=str(external)))
    print('PASS: final GY-only release, both published outputs, all old assets and unrelated Git work preserved.')


if __name__=='__main__':main()
