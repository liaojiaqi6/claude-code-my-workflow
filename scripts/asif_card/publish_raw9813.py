"""Publish the separately verified GY-ID ASIF–CARD file without overwriting data."""
from pathlib import Path
import hashlib,json,re
import raw9813_io as io

ROOT=Path(__file__).resolve().parents[2]
WORK=ROOT/'output/asif9813_card_20261114/final'
REVIEW=ROOT/'quality_reports/2026-11-14_ASIF9813_CARD_review.md'

def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))

def main():
    receipt=WORK/'delivery_verified.json'
    io.require(not receipt.exists(),'Delivery already exists')
    built=read_json(WORK/'binary_built.json')
    verified=read_json(WORK/'binary_verified.json')
    native=read_json(WORK/'native_main.json')
    independent=read_json(WORK/'independent_verified.json')
    review=REVIEW.read_text(encoding='utf-8')
    score=re.search(r'\*\*Score:\*\*\s*(\d+)\s*/\s*100',review)
    io.require(score is not None and int(score.group(1))>=80,'Passing independent review required')
    io.require(re.search(r'\*\*Open Critical/High/Medium:\*\*\s*0\s*/\s*0\s*/\s*0',review)
        is not None,'Independent review has blocking findings')
    io.require(all(x['passed'] for x in [built,verified,native,independent]),'Missing verification gate')
    for path,expected in verified['code_sha256'].items():
        io.require(io.sha(path)==expected,'Verified binary code changed')
    io.require(io.sha(ROOT/'scripts/asif_card/raw9813_io.py')==built['code_sha256'],
        'Build producer changed')
    for group in ['input_sha256','data_sha256']:
        for path,expected in native[group].items():
            io.require(io.sha(path)==expected,'Native tested dependency changed: '+path)
    log=WORK/'stata_main.log'
    io.require(io.sha(log)==native['log_sha256'],'Native validation log changed')
    text=log.read_text(encoding='utf-8',errors='replace')
    io.require(re.search(r'^ASIF9813 CARD NATIVE VALIDATION PASSED\s*$',text,re.M)
        is not None and 'closed on:' in text,'Native success/closed log missing')
    staging=ROOT/Path(built['staging'])
    target=ROOT/Path(built['final'])
    io.require(staging.resolve().parent==target.resolve().parent==ROOT/'Data',
        'Publication escaped Data directory')
    io.require(staging.exists() and not target.exists(),'Publication would overwrite existing data')
    # The native dependency hash scan above covers the complete staging dataset.
    native_data_key=next((p for p in native['data_sha256']
        if Path(p).resolve()==staging.resolve()),None)
    io.require(native_data_key is not None,'Native receipt did not bind the staging dataset')
    output_sha=native['data_sha256'][native_data_key]
    io.require(output_sha==verified['output_sha256']==built['output_sha256'],
        'Build, independent readback and native dataset differ')
    for path,expected in built['source_stamps'].items():
        io.require(io.stamp(path)==expected,'Raw/append source changed since verified build')
    bindings={str(p.relative_to(ROOT)):io.sha(p) for p in [
        WORK/'binary_built.json',WORK/'binary_verified.json',WORK/'native_main.json',
        WORK/'matching_verified.rds',WORK/'independent_verified.json',
        WORK/'exports_verified.rds',WORK/'exports_verified.json',WORK/'summary.json',
        REVIEW,Path(__file__)]}
    before=io.stamp(staging)
    staging.rename(target)
    after=io.stamp(target)
    io.require(before==after,'Publication changed file identity/content metadata')
    summary=read_json(WORK/'summary.json')
    result=dict(passed=True,final=str(target),output_sha256=output_sha,
        final_stamp=after,source_sha256=verified['source_sha256'],
        original_rows=verified['source_rows'],original_variables=verified['source_variables'],
        output_variables=verified['output_variables'],summary=summary,
        score=int(score.group(1)),proof_sha256=bindings,
        all_raw_rows_and_variables_preserved=True,authoritative_id='工业企业标识码',
        old_release_or_current_pointers_changed=False)
    receipt.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Published independently verified enriched file:',target,flush=True)

if __name__=='__main__':main()
