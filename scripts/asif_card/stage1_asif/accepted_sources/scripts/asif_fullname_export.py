"""Separate lossless name/date continuity panel export; preserves adopted files."""
from pathlib import Path
from contextlib import ExitStack
import ctypes, hashlib, json, subprocess, sys, time
import numpy as np
from asif_panel_final_build import read_layout, require, sha
from asif_kl_global_export import make_header
OUT=Path('output/asif_fullname_code_only_20261110')
SPEC=OUT/'export_spec.json'
CHUNK=8192
CODE=[Path(__file__),Path('scripts/asif_panel_final_build.py'),Path('scripts/asif_kl_global_export.py')]
PERMITTED={'kl_firm_id','link_record_id','link_stage','link_year_gap','history_n','first_year',
 'last_year','source_history_n','source_first_year','source_last_year','link_witness_dropped',
 'guarded_founding_profile','guarded_code_class','nd_code_change','nd_date_noise','nd_merge_applied'}

def md5(p):
    h=hashlib.md5()
    with Path(p).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''):h.update(b)
    return h.hexdigest()

def check_business_bytes(before,after,untouched):
    require(np.array_equal(before[:,untouched],after[:,untouched]),
        'Independent original business-byte invariant failed')

def promote(source,target):
    for attempt in range(30):
        try:source.replace(target);return
        except PermissionError:
            if attempt==29:raise
            time.sleep(0.1)

def load():
    s=json.loads(SPEC.read_text(encoding='utf-8'))
    src=read_layout(s['source']);meta=read_layout(s['metadata'])
    require(src['k']==s['source_columns']==245,'Full-name source schema differs')
    require(set(s['updated_fields'])==PERMITTED,'Unauthorized field-change specification')
    require(src['n']==meta['n']==s['full_rows']==3977347,'Source count/alignment')
    require(md5(s['metadata'])==s['metadata_md5'],'Metadata changed')
    m=np.memmap(s['metadata'],dtype=meta['dtype'],mode='r',offset=meta['start'],shape=meta['n'])
    require(np.array_equal(m['record_id'],np.arange(1,len(m)+1)),'Record order')
    require(int(m['duplicate_only_keep'].sum())==s['analysis_rows']==3954113,'Fixed sample')
    targets=[Path(s[k]) for k in ('full','analysis')]
    for p in targets:
        require(p.resolve().is_relative_to(Path.cwd().resolve()),'Target outside workspace')
        require(p.resolve()!=Path(s['source']).resolve(),'Protected source')
    return s,src,meta,m,targets,[p.with_suffix('.partial.dta') for p in targets]

def assemble(raw,m,s,src,meta,analysis):
    z=raw.copy()
    for v in s['updated_fields']:
        donor='analysis_'+v if analysis and v in ('history_n','first_year','last_year') else v
        z[v]=0 if v=='link_witness_dropped' and not analysis else m[donor]
    dt=np.dtype([(v,meta['dtype'].fields[v][0]) for v in s['appended_fields']])
    extra=np.empty(len(m),dtype=dt)
    for v in s['appended_fields']:extra[v]=m[v]
    return np.concatenate([np.frombuffer(z.tobytes(),dtype='u1').reshape(len(z),src['width']),
        np.frombuffer(extra.tobytes(),dtype='u1').reshape(len(z),dt.itemsize)],axis=1).tobytes()

def graph(m,s):
    ids=m['kl_firm_id'].astype('int64');yr=m['year'].astype('int32')
    require(np.unique(ids*100+yr-1998).size==len(m),'Full source overlapping years')
    require(np.unique(ids).size==s['full_histories'],'Full history count')
    keep=m['duplicate_only_keep']==1
    require(np.unique(ids[keep]).size==s['analysis_histories'],'Retained history count')
    parent=m['link_record_id'].astype('int64');non=parent>0
    require(((parent>=0)&(parent<=len(m))).all(),'Parent bounds')
    require(np.array_equal(ids[non],ids[parent[non]-1]),'Parent component differs')
    require(np.array_equal(m['link_year_gap'][non],np.abs(yr[non]-yr[parent[non]-1])),'Parent gap')
    require(np.array_equal(m['record_id'][~non],ids[~non]),'Source minimum roots')
    require(int((~non).sum())==s['full_histories'],'Forest roots count')
    # Parent ancestry must terminate at its claimed minimum, not in cycles.
    ancestry=np.where(non,parent,np.arange(1,len(m)+1)).astype('int64')-1
    for _ in range(5):ancestry=ancestry[ancestry]
    require(np.array_equal(ancestry+1,ids),'Parent forest has cycle/wrong root')
    return dict(passed=True,rows=len(m),full_histories=s['full_histories'])

def build():
    s,src,meta,m,targets,partials=load();graph(m,s)
    require(not (OUT/'build_verified.json').exists(),'Completed build exists')
    require(all(not p.exists() for p in targets+partials),'Existing export requires inspection')
    inputs={str(p):sha(p) for p in CODE+[SPEC,Path(s['metadata'])]}
    hs=[make_header(src,meta,n,s) for n in (s['full_rows'],s['analysis_rows'])]
    for p in partials:
        with p.open('xb'):pass
        subprocess.run(['compact.exe','/C','/Q',str(p.resolve())],check=True,capture_output=True)
        require(ctypes.windll.kernel32.GetFileAttributesW(str(p.resolve()))&0x800,'Compression')
    h=hashlib.sha256();counts=[0,0]
    with ExitStack() as stack:
        f=stack.enter_context(Path(s['source']).open('rb'));h.update(f.read(src['start']))
        outs=[stack.enter_context(p.open('r+b')) for p in partials]
        for o,head in zip(outs,hs):o.write(head[0])
        for lo in range(0,len(m),CHUNK):
            n=min(CHUNK,len(m)-lo);data=f.read(n*src['width']);h.update(data)
            raw=np.frombuffer(data,dtype=src['dtype']);cur=m[lo:lo+n]
            require(len(raw)==n and np.array_equal(raw['record_id'],cur['record_id']),'Source alignment')
            require(np.array_equal(raw['kl_firm_id'],cur['pre_fullname_kl_firm_id']),'Reference identity')
            keep=cur['duplicate_only_keep']==1
            require(np.array_equal(raw['duplicate_review']==0,keep),'Duplicate sample differs')
            outs[0].write(assemble(raw,cur,s,src,meta,False))
            outs[1].write(assemble(raw[keep],cur[keep],s,src,meta,True))
            counts[0]+=n;counts[1]+=int(keep.sum())
            if lo==0 or (lo//CHUNK)%64==0:print(f'Exported {lo+n:,}/{len(m):,}',flush=True)
        tail=f.read();h.update(tail);require(tail==src['footer'],'Source footer')
        for o,head in zip(outs,hs):o.write(head[1])
    require(h.hexdigest()==s['source_sha256'],'Protected source hash differs')
    require(counts==[s['full_rows'],s['analysis_rows']],'Output rows')
    require(inputs=={p:sha(p) for p in inputs},'Build inputs changed')
    (OUT/'build_verified.json').write_text(json.dumps(dict(passed=True,input_sha256=inputs,
        source_sha256=h.hexdigest(),rows=counts),indent=2),encoding='utf-8')

def verify():
    s,src,meta,m,targets,partials=load();graph(m,s)
    built=json.loads((OUT/'build_verified.json').read_text(encoding='utf-8'))
    require(built['input_sha256']=={p:sha(p) for p in built['input_sha256']},'Build inputs changed')
    ls=[read_layout(p) for p in partials];hs=[make_header(src,meta,n,s) for n in (s['full_rows'],s['analysis_rows'])]
    cursors=[0,0];hashes=[hashlib.sha256(),hashlib.sha256()];original=hashlib.sha256()
    untouched=np.ones(src['width'],dtype=bool)
    for v in PERMITTED:
        dt,offset=src['dtype'].fields[v][:2];untouched[offset:offset+dt.itemsize]=False
    with ExitStack() as stack:
        f=stack.enter_context(Path(s['source']).open('rb'));original.update(f.read(src['start']))
        ins=[stack.enter_context(p.open('rb')) for p in partials]
        for g,l,h,head in zip(ins,ls,hashes,hs):
            pre=g.read(l['start']);h.update(pre);require(pre==head[0],'Header changed')
        for lo in range(0,len(m),CHUNK):
            n=min(CHUNK,len(m)-lo);b=f.read(n*src['width']);original.update(b)
            raw=np.frombuffer(b,dtype=src['dtype']);cur=m[lo:lo+n];keep=cur['duplicate_only_keep']==1
            for j in (0,1):
                rr,mm=(raw[keep],cur[keep]) if j else (raw,cur)
                b=ins[j].read(len(rr)*ls[j]['width']);hashes[j].update(b)
                before=np.frombuffer(rr.tobytes(),dtype='u1').reshape(len(rr),src['width'])
                after=np.frombuffer(b,dtype='u1').reshape(len(rr),ls[j]['width'])[:,:src['width']]
                check_business_bytes(before,after,untouched)
                require(b==assemble(rr,mm,s,src,meta,bool(j)),'All-field byte readback differs')
                cursors[j]+=len(rr)
            if lo==0 or (lo//CHUNK)%64==0:print(f'Verified all business bytes through {lo+n:,}',flush=True)
        tail=f.read();original.update(tail)
        for g,h,head in zip(ins,hashes,hs):
            tail=g.read();h.update(tail);require(tail==head[1],'Output footer')
    require(original.hexdigest()==s['source_sha256'],'Source changed during readback')
    require(cursors==[s['full_rows'],s['analysis_rows']],'Readback rows')
    result=dict(passed=True,all_business_bytes_unchanged=True,source_sha256=original.hexdigest(),
        outputs=[dict(staging=str(p),final=str(t),sha256=h.hexdigest(),rows=n)
            for p,t,h,n in zip(partials,targets,hashes,cursors)])
    (OUT/'export_verified.json').write_text(json.dumps(result,indent=2),encoding='utf-8')

def publish():
    s,src,meta,m,targets,partials=load()
    v=json.loads((OUT/'export_verified.json').read_text(encoding='utf-8'))
    require(v['passed'] and v['all_business_bytes_unchanged'],'Incomplete readback')
    replay=json.loads((OUT/'independent_graph_verified.json').read_text(encoding='utf-8'))
    require(replay['passed'] is True and replay['known_examples_passed'] is True,'Replay failed')
    require(replay['code_sha256']==sha('scripts/verify_fullname_graph.py'),'Verifier changed')
    require(replay['input_sha256']=={p:sha(p) for p in replay['input_sha256']},'Replay inputs changed')
    if (OUT/'published.json').exists():
        require(json.loads((OUT/'published.json').read_text(encoding='utf-8'))==v,'Published receipt differs')
        for t,o in zip(targets,v['outputs']):require(sha(t)==o['sha256'],'Published output changed')
        return
    pending=[]
    for p,t,o in zip(partials,targets,v['outputs']):
        require(p.exists()!=t.exists(),'Ambiguous staging/final publication state')
        current=t if t.exists() else p
        require(sha(current)==o['sha256'],'Verified staging/final output changed')
        if p.exists():pending.append((p,t))
    promoted=[]
    try:
        for p,t in pending:promote(p,t);promoted.append((p,t))
    except BaseException:
        for p,t in reversed(promoted):promote(t,p)
        raise
    (OUT/'published.json').write_text(json.dumps(v,indent=2),encoding='utf-8')

if __name__=='__main__':
    dict(build=build,verify=verify,publish=publish)[sys.argv[1]]()
