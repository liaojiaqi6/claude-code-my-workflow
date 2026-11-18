"""Lossless row-aligned Stata118 export, storage gate and verified publication."""
from pathlib import Path
from contextlib import ExitStack
import hashlib
import heapq
import json
import shutil
import struct
import os
import re
import numpy as np
import stata118 as st

ROOT=Path(__file__).resolve().parents[2]


def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def save(p,x):Path(p).write_text(json.dumps(x,indent=2)+'\n',encoding='utf-8')


def verify_metadata_binding(c):
    """Bind current metadata bytes to the independently certified producer."""
    run=ROOT/c['run'];stage=Path(c['staging'])
    proof=read(run/'metadata_independently_verified.json')
    producer_path=run/'metadata_verified_by_producer.json'
    st.require(proof['passed'] and st.sha(producer_path)==proof['producer_receipt_sha256'],
               'STOP: independent scientific proof/producer binding changed')
    producer=read(producer_path);st.require(producer['passed'],'Producer proof missing')
    exports={e['name']:e for e in producer['exports']}
    for e in exports.values():
        for ext,key in [('.dta','dta_sha256'),('.rds','rds_sha256')]:
            st.require(st.sha(stage/(e['name']+ext))==e[key],
                       'STOP: scientifically certified metadata changed: '+e['name']+ext)
    return exports


def verify_latest_review(c):
    review=(ROOT/c['run']/'code_review.md').read_text(encoding='utf-8')
    verdicts=re.findall(r'(?m)^\*\*Open Critical/High: (\d+)\*\*[ \t]*$',review)
    st.require(bool(verdicts) and int(verdicts[-1])==0,
               'Latest code review has open Critical/High findings')


def layouts(c):
    stage=Path(c['staging']);source=st.read_layout(ROOT/c['source'])
    return source,{name:st.read_layout(stage/(meta+'.dta')) for name,meta in
        [('ASIF_final','asif_metadata'),('ASIF_CARD_final','asif_card_metadata')]}


def preflight(c):
    run=ROOT/c['run'];stage=Path(c['staging'])
    verify_metadata_binding(c)
    verify_latest_review(c)
    source,metas=layouts(c)
    sizes={name:st.make_append_header(source,meta)[1][13] for name,meta in metas.items()}
    sidecars=['row_crosswalk','unit_dictionary','firm_card_summary','CARD_registration_history','legacy_fill_provenance']
    sidecar_bytes=sum((stage/(n+e)).stat().st_size for n in sidecars for e in ['.dta','.rds'])
    needed=sum(sizes.values());reserve=c['reserve_bytes_per_drive']
    free_c=shutil.disk_usage(stage).free;free_d=shutil.disk_usage(ROOT/'Data').free
    st.require(free_c>=needed+reserve,'Insufficient C staging capacity; no binary export started')
    st.require(free_d>=needed+sidecar_bytes+reserve,'Insufficient D publication capacity; no binary export started')
    for name in sizes:
        st.require(not (stage/(name+'.dta.staging')).exists(),'Staging output exists')
        st.require(not (ROOT/c['outputs'][name]).exists(),'Final output already exists')
    result=dict(passed=True,exact_output_bytes=sizes,total_final_bytes=needed,sidecar_bytes=sidecar_bytes,
        free_staging_bytes=free_c,free_publication_bytes=free_d,reserve_bytes=reserve,
        staging=str(stage),publication=str(ROOT/'Data'),large_exports_authorized=True)
    save(run/'storage_preflight.json',result)
    print('Exact storage gate PASSED: '+str(sizes)+'; sidecars '+str(sidecar_bytes),flush=True)


class DigestWriter:
    def __init__(self,stream):self.stream=stream;self.digest=hashlib.sha256()
    def write(self,value):self.stream.write(value);self.digest.update(value)
    def tell(self):return self.stream.tell()


def export_one(c,name,meta_path):
    run=ROOT/c['run'];stage=Path(c['staging']);source_path=ROOT/c['source']
    target=stage/(name+'.dta.staging')
    st.require(not target.exists(),'Never overwrite a staging binary')
    source=st.read_layout(source_path);meta=st.read_layout(meta_path)
    st.require(meta['n']==source['n']==c['expected']['rows'],'Metadata row count differs')
    header,offsets=st.make_append_header(source,meta)
    before={str(p):st.stamp(p) for p in [source_path,meta_path]}
    md=np.memmap(meta_path,dtype=meta['dtype'],mode='r',offset=meta['start'],shape=meta['n'])
    longs=[field for field,t in zip(meta['names'],meta['types']) if t==32768]
    columns=[source['k']+meta['names'].index(field)+1 for field in longs]
    pointers={};source_hash=hashlib.sha256()
    with source_path.open('rb') as src,target.open('xb') as dst:
        out=DigestWriter(dst);out.write(header)
        original_prefix=src.read(source['start']);source_hash.update(original_prefix)
        for lo in range(0,source['n'],8192):
            n=min(8192,source['n']-lo);original=src.read(n*source['width'])
            st.require(len(original)==n*source['width'],'Truncated original source data')
            source_hash.update(original);extra=md[lo:lo+n].copy()
            if longs:
                flat=np.column_stack([extra[field] for field in longs]).ravel()
                unique,first,inverse=np.unique(flat,return_index=True,return_inverse=True)
                translated=np.zeros(len(unique),dtype='uint64')
                for j,(old,at) in enumerate(zip(unique,first)):
                    old=int(old)
                    if old:
                        st.require(1<=old%65536<=meta['k'],'Invalid metadata strL pointer')
                        if old not in pointers:
                            row=lo+int(at)//len(longs)+1;column=columns[int(at)%len(longs)]
                            pointers[old]=(row<<16)|column
                        translated[j]=pointers[old]
                rebased=translated[inverse].reshape(n,len(longs))
                for j,field in enumerate(longs):extra[field]=rebased[:,j]
            left=np.frombuffer(original,dtype='u1').reshape(n,source['width'])
            right=np.frombuffer(extra.tobytes(),dtype='u1').reshape(n,meta['width'])
            out.write(np.concatenate([left,right],axis=1).tobytes())
            if lo==0 or lo//8192%64==0:print(name+' rows exported: '+str(lo+n),flush=True)
        tag=src.read(14);st.require(tag==b'</data><strls>','Original data footer changed')
        source_hash.update(tag);out.write(tag)
        remaining=source['strls_length']
        while remaining:
            value=src.read(min(remaining,8<<20));st.require(bool(value),'Truncated source strings')
            source_hash.update(value);remaining-=len(value)
        closing=src.read(8);st.require(closing==b'</strls>','Original strL footer changed')
        source_hash.update(closing)
        shifted=[]
        for v,o,kind,payload in st.iter_gso(meta_path,meta):
            old=(o<<16)|v;st.require(old in pointers,'Unused metadata strL object')
            new=pointers[old];shifted.append((new%65536,new>>16,kind,payload))
        st.require(len(shifted)==len(pointers),'Metadata strL object missing')
        shifted.sort(key=lambda x:(x[1],x[0]))
        for v,o,kind,payload in heapq.merge(st.iter_gso(source_path,source),shifted,key=lambda x:(x[1],x[0])):
            out.write(struct.pack('<3sIQBI',b'GSO',v,o,kind,len(payload)));out.write(payload)
        out.write(closing)
        st.stream_copy(src,out,source['offsets'][13]-src.tell(),source_hash)
        st.require(out.tell()==offsets[13],'Output length/map mismatch')
        output_hash=out.digest.hexdigest()
    st.require(source_hash.hexdigest()==c['source_sha256'],'STOP: source integrity failed')
    st.require(all(st.stamp(p)==s for p,s in before.items()),'STOP: source/metadata changed during export')
    result=dict(passed=True,name=name,source_sha256=source_hash.hexdigest(),output_sha256=output_hash,
        output_bytes=target.stat().st_size,staging=str(target),metadata=str(meta_path),
        metadata_sha256=st.sha(meta_path),rows=source['n'],original_variables=source['k'],
        added_variables=meta['k'],new_long_strings=len(pointers))
    save(run/(name+'_built.json'),result)
    print(name+' lossless export complete.',flush=True)


def export(c):
    run=ROOT/c['run'];stage=Path(c['staging'])
    st.require(read(run/'storage_preflight.json')['passed'],'Storage gate is missing')
    verify_metadata_binding(c)
    verify_latest_review(c)
    for name,meta in [('ASIF_final','asif_metadata'),('ASIF_CARD_final','asif_card_metadata')]:
        st.require(shutil.disk_usage(stage).free>=read(run/'storage_preflight.json')['exact_output_bytes'][name]+
                   c['reserve_bytes_per_drive'],'Free staging capacity fell below reserve')
        export_one(c,name,stage/(meta+'.dta'))


def publish(c):
    run=ROOT/c['run'];stage=Path(c['staging'])
    verify_metadata_binding(c)
    verify_latest_review(c)
    verified=read(run/'binary_independently_verified.json')
    st.require(verified['passed'],'Independent final-byte verification is missing')
    st.require(st.sha(run/'metadata_independently_verified.json')==verified['metadata_proof_sha256'],
               'STOP: publication scientific proof changed')
    native=read(run/'native_passed.json')
    st.require(native['passed'] and native['binary_proof_sha256']==st.sha(run/'binary_independently_verified.json'),
               'Native Stata proof is not bound to these verified binaries')
    receipts={}
    total=sum(read(run/(n+'_built.json'))['output_bytes'] for n in c['outputs'])
    st.require(shutil.disk_usage(ROOT/'Data').free>=total+c['reserve_bytes_per_drive'],'Insufficient publication storage')
    for name,path in c['outputs'].items():
        built=read(run/(name+'_built.json'));src=Path(built['staging']);dst=ROOT/path
        temporary=dst.with_name(dst.name+'.gy-final-publishing')
        st.require(not dst.exists() and not temporary.exists(),'Never overwrite a final or partial publication')
        st.require(verified['outputs'][name]['output_sha256']==built['output_sha256'],
                   'STOP: publication output differs from independent binary proof')
        st.require(st.sha(src)==built['output_sha256'],'Validated staging binary changed')
        shutil.copy2(src,temporary)
        st.require(st.sha(temporary)==built['output_sha256'],'Publication copy checksum failed')
        temporary.rename(dst)
        receipts[name]=dict(path=str(dst),sha256=built['output_sha256'],bytes=dst.stat().st_size,stamp=st.stamp(dst))
        print('Published and SHA256-verified '+str(dst),flush=True)
    data=run/'data';data.mkdir(exist_ok=False)
    for name in ['row_crosswalk','unit_dictionary','firm_card_summary','CARD_registration_history','legacy_fill_provenance']:
        for ext in ['.dta','.rds']:
            src=stage/(name+ext);dst=data/(name+ext)
            shutil.copy2(src,dst);st.require(st.sha(src)==st.sha(dst),'Sidecar copy failed')
    save(run/'published.json',dict(passed=True,outputs=receipts,source_rows=3977346,original_variables=204,
        final_firms=921430,matched_rows=3673398,unmatched_rows=303948,all_source_rows_preserved=True,
        final_identity_basis='Approved GY Stage1-3 only',no_KL_inputs=True))


def main(mode,c):
    {'preflight':preflight,'export':export,'publish':publish}[mode](c)


if __name__=='__main__':
    import sys
    main(sys.argv[1],read(Path(os.environ.get('GY_FINAL_CONFIG',str(ROOT/'config/asif_card_gy_final.json')))))
