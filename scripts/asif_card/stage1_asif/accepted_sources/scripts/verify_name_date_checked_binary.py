"""Independent row-major verification; authenticate the unchanged completed build."""
from pathlib import Path
from contextlib import ExitStack
import json,hashlib,sys
import numpy as np
from asif_name_date_checked_export import load,graph,PERMITTED,OUT,make_header
from asif_panel_final_build import read_layout,require,sha

def business_equal(before,after,allowed_spans):
    # Copy in row order; mask only explicitly authorized metadata byte spans.
    left=before.copy(order='C');right=after.copy(order='C')
    for lo,hi in allowed_spans:left[:,lo:hi]=0;right[:,lo:hi]=0
    return np.array_equal(left,right)

def fixtures():
    rng=np.random.default_rng(20261109)
    a=rng.integers(0,256,size=(31,150),dtype='u1');b=a.copy();spans=[(4,8),(70,77)]
    mask=np.ones(150,dtype=bool)
    for lo,hi in spans:mask[lo:hi]=False;b[:,lo:hi]^=1
    require(business_equal(a,b,spans)==np.array_equal(a[:,mask],b[:,mask]),'Mask equivalence')
    b[3,21]^=1
    require(not business_equal(a,b,spans) and not np.array_equal(a[:,mask],b[:,mask]),'Corruption rejection')

def verify():
    fixtures();s,src,meta,m,targets,partials=load();graph(m,s)
    built=json.loads((OUT/'build_verified.json').read_text(encoding='utf-8'))
    require(built['input_sha256']=={p:sha(p) for p in built['input_sha256']},'Build input changed')
    own=sha(__file__);ls=[read_layout(p) for p in partials]
    heads=[make_header(src,meta,n,s) for n in (s['full_rows'],s['analysis_rows'])]
    spans=[]
    for v in PERMITTED:
        dt,offset=src['dtype'].fields[v][:2];spans.append((offset,offset+dt.itemsize))
    cursors=[0,0];hashes=[hashlib.sha256(),hashlib.sha256()];original=hashlib.sha256()
    with ExitStack() as stack:
        f=stack.enter_context(Path(s['source']).open('rb'));original.update(f.read(src['start']))
        ins=[stack.enter_context(p.open('rb')) for p in partials]
        for g,l,h,head in zip(ins,ls,hashes,heads):
            pre=g.read(l['start']);h.update(pre);require(pre==head[0],'Header differs')
        for lo in range(0,len(m),8192):
            n=min(8192,len(m)-lo);data=f.read(n*src['width']);original.update(data)
            raw=np.frombuffer(data,dtype=src['dtype']);cur=m[lo:lo+n]
            require(len(raw)==n,'Source short read');keep=cur['duplicate_only_keep']==1
            require(np.array_equal(raw['record_id'],cur['record_id']),'Source alignment')
            require(np.array_equal(keep,raw['duplicate_review']==0),'Sample selection changed')
            for j in (0,1):
                rr,mm=(raw[keep],cur[keep]) if j else (raw,cur)
                data=ins[j].read(len(rr)*ls[j]['width']);hashes[j].update(data)
                require(len(data)==len(rr)*ls[j]['width'],'Output short read')
                obs=np.frombuffer(data,dtype=ls[j]['dtype'])
                before=np.frombuffer(rr.tobytes(),dtype='u1').reshape(len(rr),src['width'])
                after=np.frombuffer(data,dtype='u1').reshape(len(rr),ls[j]['width'])[:,:src['width']]
                require(business_equal(before,after,spans),'Original business-byte mismatch')
                for v in s['updated_fields']:
                    donor='analysis_'+v if j and v in ('history_n','first_year','last_year') else v
                    expected=np.zeros(len(mm)) if v=='link_witness_dropped' and not j else mm[donor]
                    require(np.array_equal(obs[v],expected),'Changed metadata differs: '+v)
                for v in s['appended_fields']:require(np.array_equal(obs[v],mm[v]),'New metadata differs: '+v)
                cursors[j]+=len(rr)
            if lo==0 or (lo//8192)%64==0:print(f'Independently verified original bytes and metadata through {lo+n:,}',flush=True)
        original.update(f.read())
        for g,h,head in zip(ins,hashes,heads):
            tail=g.read();h.update(tail);require(tail==head[1],'Footer differs')
    require(original.hexdigest()==s['source_sha256'],'Source SHA differs')
    require(cursors==[s['full_rows'],s['analysis_rows']],'Readback rows differ')
    require(sha(__file__)==own,'Verifier changed during execution')
    result=dict(passed=True,all_business_bytes_unchanged=True,source_sha256=original.hexdigest(),
        independent_metadata_readback=True,row_major_equivalence_fixture=True,verification_code_sha256={str(Path(__file__)):own},
        outputs=[dict(staging=str(p),final=str(t),sha256=h.hexdigest(),rows=n)
            for p,t,h,n in zip(partials,targets,hashes,cursors)])
    (OUT/'export_verified.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print('Independent complete name/date binary readback PASSED.',flush=True)
if __name__=='__main__':verify()
