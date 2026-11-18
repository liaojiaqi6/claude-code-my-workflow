"""Independent complete source-byte and appended-payload readback.

Does not call writer transformation code. Original data bytes, descriptors,
characteristics, labels and strL payloads are checked for both staged files.
"""
from pathlib import Path
import hashlib
import json
import struct
import os
import re
import numpy as np
import stata118 as st

ROOT=Path(__file__).resolve().parents[2]


def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def save(p,x):Path(p).write_text(json.dumps(x,indent=2)+'\n',encoding='utf-8')


def objects(path,layout,minimum=0,maximum=None):
    result={}
    for v,o,kind,payload in st.iter_gso(path,layout):
        if v<=minimum or maximum is not None and v>maximum:continue
        key=(v,o)
        if key in result:raise RuntimeError('STOP: duplicate long-string object')
        result[key]=(kind,hashlib.sha256(payload).hexdigest())
    return result


def equal_ranges(a,start_a,b,start_b,length):
    with Path(a).open('rb') as left,Path(b).open('rb') as right:
        left.seek(start_a);right.seek(start_b)
        while length:
            n=min(length,8<<20);x=left.read(n);y=right.read(n)
            if len(x)!=n or x!=y:raise RuntimeError('STOP: original metadata/footer bytes changed')
            length-=n


def verify_one(c,name):
    run=ROOT/c['run'];built=read(run/(name+'_built.json'))
    source_path=ROOT/c['source'];target_path=Path(built['staging']);meta_path=Path(built['metadata'])
    st.require(st.sha(meta_path)==built['metadata_sha256'],'Metadata changed after export')
    source=st.read_layout(source_path);meta=st.read_layout(meta_path);out=st.read_layout(target_path)
    st.require(out['n']==source['n'] and out['k']==source['k']+meta['k'],'Output dimensions')
    st.require(out['names']==source['names']+meta['names'],'Original names/order')
    header=bytearray(out['header'])
    struct.pack_into('<H',header,header.index(b'<K>')+3,source['k'])
    st.require(bytes(header)==source['header'],'Original header changed beyond appended count')
    for tag,width in [('variable_types',2),('varnames',129),('formats',57),
                      ('value_label_names',129),('variable_labels',321)]:
        st.require(out['sections'][tag][:source['k']*width]==source['sections'][tag],
                   'Original descriptor changed: '+tag)
    st.require(out['sections']['characteristics']==source['sections']['characteristics'],
               'Original characteristics changed')
    st.require(out['sections']['sortlist'][:len(source['sections']['sortlist'])]==source['sections']['sortlist'],
               'Original sort metadata changed')
    expected_objects=objects(meta_path,meta)
    actual_objects=objects(target_path,out,minimum=source['k'])
    metadata=np.memmap(meta_path,dtype=meta['dtype'],mode='r',offset=meta['start'],shape=meta['n'])
    long_fields=[n for n,t in zip(meta['names'],meta['types']) if t==32768]
    long_columns=[out['names'].index(n)+1 for n in long_fields]
    translation={};first_seen=set();source_hash=hashlib.sha256();output_hash=hashlib.sha256()
    with source_path.open('rb') as source_stream,target_path.open('rb') as output_stream:
        source_hash.update(source_stream.read(source['start']))
        output_hash.update(output_stream.read(out['start']))
        for lo in range(0,source['n'],8192):
            n=min(8192,source['n']-lo)
            original=source_stream.read(n*source['width']);combined=output_stream.read(n*out['width'])
            st.require(len(original)==n*source['width'] and len(combined)==n*out['width'],'Truncated data')
            source_hash.update(original);output_hash.update(combined)
            left=np.frombuffer(original,dtype='u1').reshape(n,source['width'])
            right=np.frombuffer(combined,dtype='u1').reshape(n,out['width'])
            st.require(np.array_equal(left,right[:,:source['width']]),'STOP: original source storage byte changed')
            actual=np.frombuffer(combined,dtype=out['dtype']);expected=metadata[lo:lo+n]
            for field,t in zip(meta['names'],meta['types']):
                if t!=32768:
                    st.require(np.array_equal(actual[field],expected[field]),'Appended payload differs: '+field)
                else:
                    a=expected[field].astype('uint64');b=actual[field].astype('uint64')
                    st.require(np.array_equal(a==0,b==0),'Long-string missingness changed')
                    for old,new in np.unique(np.column_stack([a,b]),axis=0):
                        old,new=int(old),int(new)
                        if not old:continue
                        oldkey=(old%65536,old>>16);newkey=(new%65536,new>>16)
                        st.require(oldkey in expected_objects and newkey in actual_objects,'Unknown string reference')
                        st.require(expected_objects[oldkey]==actual_objects[newkey],'Appended strL content changed')
                        st.require(old not in translation or translation[old]==new,'Inconsistent string translation')
                        translation[old]=new
            st.require(np.array_equal(actual['source_record_id'],np.arange(lo+1,lo+n+1)),
                       'Source record order changed')
            if long_fields:
                flat=np.column_stack([actual[f] for f in long_fields]).ravel()
                unique,first=np.unique(flat,return_index=True)
                for pointer,at in zip(unique,first):
                    pointer=int(pointer)
                    if pointer and pointer not in first_seen:
                        row=lo+int(at)//len(long_fields)+1;col=long_columns[int(at)%len(long_fields)]
                        st.require(pointer==(row<<16)|col,'strL object not defined at first actual use')
                        first_seen.add(pointer)
            if lo==0 or lo//8192%64==0:
                print(name+' independent byte/payload readback: '+str(lo+n),flush=True)
        for value in iter(lambda:source_stream.read(8<<20),b''):source_hash.update(value)
        for value in iter(lambda:output_stream.read(8<<20),b''):output_hash.update(value)
    st.require(source_hash.hexdigest()==c['source_sha256'],'STOP: raw source hash mismatch')
    st.require(output_hash.hexdigest()==built['output_sha256'],'STOP: output hash mismatch')
    st.require(objects(source_path,source)==objects(target_path,out,maximum=source['k']),
               'Original long-string values/storage objects changed')
    st.require(source['labels_length']==out['labels_length'],'Original value labels changed size')
    equal_ranges(source_path,source['labels_start'],target_path,out['labels_start'],source['labels_length'])
    st.require(len(translation)==len(expected_objects)==len(actual_objects)==len(first_seen),
               'Missing or unreferenced appended strings')
    return dict(passed=True,name=name,rows=source['n'],original_variables=source['k'],
        total_variables=out['k'],every_original_storage_byte_verified=True,
        original_metadata_and_strL_unchanged=True,every_appended_payload_value_verified=True,
        output_sha256=output_hash.hexdigest(),source_sha256=source_hash.hexdigest())


def main():
    c=read(Path(os.environ.get('GY_FINAL_CONFIG',str(ROOT/'config/asif_card_gy_final.json'))));run=ROOT/c['run']
    proof=read(run/'metadata_independently_verified.json')
    producer_path=run/'metadata_verified_by_producer.json'
    st.require(proof['passed'] and st.sha(producer_path)==proof['producer_receipt_sha256'],
               'STOP: certified producer/independent proof changed')
    producer=read(producer_path);st.require(producer['passed'],'Producer proof missing')
    exports={e['name']:e for e in producer['exports']}
    for e in exports.values():
        for ext,key in [('.dta','dta_sha256'),('.rds','rds_sha256')]:
            st.require(st.sha(Path(c['staging'])/(e['name']+ext))==e[key],
                       'STOP: scientifically certified metadata bytes changed')
    for name,meta in [('ASIF_final','asif_metadata'),('ASIF_CARD_final','asif_card_metadata')]:
        built=read(run/(name+'_built.json'))
        st.require(Path(built['metadata']).resolve()==(Path(c['staging'])/(meta+'.dta')).resolve()
                   and built['metadata_sha256']==exports[meta]['dta_sha256'],
                   'STOP: exported binary used uncertified metadata')
    review=(run/'code_review.md').read_text(encoding='utf-8')
    verdicts=re.findall(r'(?m)^\*\*Open Critical/High: (\d+)\*\*[ \t]*$',review)
    st.require(bool(verdicts) and int(verdicts[-1])==0,'Latest code review has open Critical/High findings')
    from verify_metadata import verify_profile_summaries
    verify_profile_summaries(c)
    results={name:verify_one(c,name) for name in c['outputs']}
    save(run/'binary_independently_verified.json',dict(passed=True,outputs=results,
        all_original_rows_preserved=True,original_variables=204,source_rows=3977346,
        metadata_proof_sha256=st.sha(run/'metadata_independently_verified.json'),
        producer_receipt_sha256=st.sha(producer_path),review_sha256=st.sha(run/'code_review.md'),
        profile_summary_proof_sha256=st.sha(run/'profiles_independently_verified.json')))
    print('PASS: both full datasets preserve every original byte/metadata value and every appended payload.',flush=True)


if __name__=='__main__':main()
