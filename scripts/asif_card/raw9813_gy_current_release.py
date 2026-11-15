"""Run frozen lossless I/O and publication code for the separate GY-only policy."""
from pathlib import Path
import argparse,json
import raw9813_io as io
import raw9813_verify as verification
import publish_raw9813 as publication

ROOT=Path(__file__).resolve().parents[2]
POLICY=ROOT/'config/asif9813_card_GY_current_20261114.json'
WORK=ROOT/'output/asif9813_card_GY_current_20261114'
TARGET=ROOT/'Data/ASIF9813_CARD_GY_current_20261114.dta'
REVIEW=ROOT/'quality_reports/2026-11-14_ASIF9813_CARD_GY_consistent_review.md'

def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('mode',choices=['build','verify','publish'])
    args=parser.parse_args()
    policy=read_json(POLICY)
    io.require((ROOT/policy['output']).resolve()==WORK.resolve(),'Unexpected policy output')
    io.require((ROOT/policy['enriched']).resolve()==TARGET.resolve(),'Unexpected enriched path')
    io.OUT=WORK;io.TARGET=TARGET;io.SOURCE=ROOT/'Data/ASIF9813_raw.dta'
    sources=[Path(__file__),Path(io.__file__),Path(verification.__file__),
        Path(publication.__file__),POLICY]
    code_hashes={str(p):io.sha(p) for p in sources}
    independent=read_json(WORK/'independent_verified.json')
    io.require(independent['passed'],'Independent matching verification required')
    if args.mode=='build':
        io.require((WORK/'exports_verified.rds').exists(),'Missing checked exports')
        io.build()
    elif args.mode=='verify':
        built=read_json(WORK/'binary_built.json')
        spec=read_json(WORK/'append_inputs_verified.json')
        io.require(built['code_sha256']==io.sha(io.__file__),'Frozen writer changed')
        result=verification.verify(io.SOURCE,WORK/'append_metadata.dta',
            WORK/'source_firm_map.dta',built['staging'],spec['source_sha256'])
        io.require(result['output_sha256']==built['output_sha256'],'Build/readback SHA differs')
        result['code_sha256']=code_hashes
        (WORK/'binary_verified.json').write_text(
            json.dumps(result,indent=2)+'\n',encoding='utf-8')
        print('Independent GY-release byte/payload readback PASSED.',flush=True)
    else:
        publication.WORK=WORK;publication.REVIEW=REVIEW
        publication.main()
    io.require(all(io.sha(p)==v for p,v in code_hashes.items()),'Adapter code changed during run')
    receipt=WORK/('adapter_'+args.mode+'_verified.json')
    io.require(not receipt.exists(),'Adapter receipt already exists')
    receipt.write_text(json.dumps(dict(passed=True,mode=args.mode,
        code_sha256=code_hashes,work=str(WORK),target=str(TARGET)),indent=2)+'\n',
        encoding='utf-8')

if __name__=='__main__':main()
