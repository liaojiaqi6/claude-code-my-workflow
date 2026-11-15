"""Extract exact ASIF registration-number witnesses without using assigned IDs."""
from pathlib import Path
import csv
import hashlib
import json
import re
import sys
from asif_panel_final_build import read_layout, require
import numpy as np

sys.stdout.reconfigure(encoding='utf-8')
ROOT=Path(__file__).resolve().parents[1]
SOURCE=ROOT/'Data/ASIF1998_2013_KL_panel_relaxed_20261107.dta'
OUT=ROOT/'output/asif_KL_guarded_20261109'
CHUNK=8192


def stamp(p):
    s=p.stat()
    return dict(size=s.st_size,mtime_ns=str(s.st_mtime_ns))


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    target=OUT/'asif_registration_witnesses.csv'
    receipt=OUT/'registration_extract_verified.json'
    require(not target.exists() and not receipt.exists(),'Existing extraction requires inspection')
    layout=read_layout(SOURCE)
    field='登记注册号_工商行政管理部门'
    require(field in layout['names'],'Required original registration field missing')
    published=json.loads((ROOT/'output/asif_KL_relaxed_applied_20261107/published.json').read_text())
    expected=published['outputs'][0]['sha256']
    before=stamp(SOURCE)
    h=hashlib.sha256();rows=0
    with SOURCE.open('rb') as src,target.open('x',encoding='utf-8',newline='') as dst:
        w=csv.writer(dst);w.writerow(['record_id','registration'])
        h.update(src.read(layout['start']))
        for lo in range(0,layout['n'],CHUNK):
            n=min(CHUNK,layout['n']-lo)
            raw=src.read(n*layout['width']);h.update(raw)
            require(len(raw)==n*layout['width'],'Short source read')
            block=np.frombuffer(raw,dtype=layout['dtype'])
            for rid,value in zip(block['record_id'],block[field]):
                s=bytes(value).split(b'\x00',1)[0].decode('utf-8').strip().upper()
                if re.fullmatch(r'(?:[0-9]{13}|[0-9]{15}|[0-9A-Z]{18})',s) and len(set(s))>1:
                    w.writerow([int(rid),s]);rows+=1
        h.update(src.read())
    require(h.hexdigest()==expected and stamp(SOURCE)==before,'Source checksum/metadata changed')
    proof=dict(passed=True,source=str(SOURCE),source_sha256=h.hexdigest(),source_metadata=before,
               source_field=field,rows=rows,source_rows=layout['n'],output=str(target),
               output_sha256=hashlib.sha256(target.read_bytes()).hexdigest(),
               code_sha256=hashlib.sha256(Path(__file__).read_bytes()).hexdigest())
    receipt.write_text(json.dumps(proof,indent=2,ensure_ascii=False),encoding='utf-8')
    print(f'Authenticated registration extraction: {rows:,} source-record witnesses.')


if __name__=='__main__':
    main()
