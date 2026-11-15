"""Independent event-order replay of the guarded forest from Stata verifier keys."""
from pathlib import Path
import json, sys
import numpy as np
from asif_panel_final_build import read_layout, require, sha
OUT=Path('output/asif_KL_guarded_20261109')
def data(name):
    p=OUT/(name+'.dta');l=read_layout(p)
    return np.memmap(p,dtype=l['dtype'],mode='r',offset=l['start'],shape=l['n'])
def verify():
    k=data('graph_verifier_keys');edges=data('accepted_edges');meta=data('export_metadata')
    cert=data('continuity_certificates');prior=data('approved_pair_decisions');n=len(k)
    require(np.array_equal(k['record_id'],np.arange(1,n+1)),'Replay source order')
    year=k['year'].astype('int32');codes=k['code_id'].astype('int32');fd=k['full_founding'].astype('int32')
    parent=np.arange(n,dtype='int32');minimum=parent.copy();size=np.ones(n,dtype='int32')
    mask=np.left_shift(1,year-1998).astype('int32');profile=fd.copy();code=codes.copy()
    cp=np.arange(int(codes.max())+1,dtype='int32')
    def find(i):
        r=i
        while parent[r]!=r:r=int(parent[r])
        while parent[i]!=i:j=int(parent[i]);parent[i]=r;i=j
        return r
    def cf(i):
        r=i
        while cp[r]!=r:r=int(cp[r])
        while cp[i]!=i:j=int(cp[i]);cp[i]=r;i=j
        return r
    certmap={int(z['certificate_id']):z for z in cert}
    priormap={int(z['pair_id']):z for z in prior}
    phases=edges['priority_phase'].astype('int32');require(np.all(np.diff(phases)>=0),'Stage priority reversal')
    stage_counts={};different_code_certificates=0
    for i,e in enumerate(edges):
        a,b,st=int(e['a'])-1,int(e['b'])-1,int(e['stage']);ra,rb=find(a),find(b)
        require(0<=a<n and 0<=b<n and ra!=rb,'Invalid/redundant edge')
        require(not(mask[ra]&mask[rb]),'Accepted components overlap in complete source years')
        ca,cb=cf(int(code[ra])),cf(int(code[rb]));w=int(e['certificate_id'])
        if st==7:
            c=certmap[w];require({int(c['a'])-1,int(c['b'])-1}=={a,b},'Raw certificate endpoint differs')
            require(c['scope_reason'].decode().strip('\x00')=='eligible','Ineligible raw certificate used')
            if ca and cb and ca!=cb:cp[max(ca,cb)]=min(ca,cb);different_code_certificates+=1
        else:
            require(not(ca and cb and ca!=cb),'Unexplained valid-code class union')
        if st<=5:
            require(k['g'+str(st)][a]>0 and k['g'+str(st)][a]==k['g'+str(st)][b],'Stage key mismatch')
        if 3<=st<=5:
            require(profile[ra]>=0 and profile[rb]>=0 and not(
                profile[ra] and profile[rb] and profile[ra]!=profile[rb]),'Weak mixed/date conflict')
            eq=lambda col: bool(k[col][a]>0 and k[col][a]==k[col][b])
            name=eq('strict_name_id') or eq('short_name_id');ph=eq('phone_id');ad=eq('address_id')
            full=eq('full_founding');place=not(k['county_id'][a] and k['county_id'][b]) or k['county_id'][a]==k['county_id'][b]
            corroborated=(ph and full and place) or (ad and full)
            require(corroborated if st==3 else (name and corroborated if st==4 else ph and name and(full or ad)),
                'Weak positive evidence missing')
        if st==6:
            p=priormap[w];require({int(p['record_id_1'])-1,int(p['record_id_2'])-1}=={a,b},'Unapproved prior edge')
        if size[ra]<size[rb]:ra,rb=rb,ra
        parent[rb]=ra;size[ra]+=size[rb];mask[ra]|=mask[rb];minimum[ra]=min(minimum[ra],minimum[rb])
        code[ra]=cf(int(code[ra])) or cf(int(code[rb]))
        da,db=int(profile[ra]),int(profile[rb])
        profile[ra]=db if da==0 else (-1 if db<0 or (db>0 and da!=db) else da)
        stage_counts[st]=stage_counts.get(st,0)+1
        if i%500000==0:print(f'Independently replayed {i:,}/{len(edges):,} accepted unions',flush=True)
    final=np.fromiter((int(minimum[find(i)])+1 for i in range(n)),dtype='int32',count=n)
    require(np.array_equal(final,meta['kl_firm_id']),'Independent components differ')
    require(len(edges)==n-np.unique(final).size,'Forest size')
    for p in prior:
        connected=final[int(p['record_id_1'])-1]==final[int(p['record_id_2'])-1]
        require(connected==(p['guarded_status']<2),'Prior approved decision mismatch')
    # Requested diagnostic examples: no representative-only merger, retain legitimate code chain.
    require(final[661828-1]!=final[1156790-1],'Known questionable KL1379 representative bridge persisted')
    cw=data('record_id_crosswalk');sel=cw['pre_guarded_kl_firm_id']==1633
    require(np.unique(final[sel]).size==1,'Known legitimate code-only continuation split')
    result=dict(passed=True,source_rows=n,accepted_unions=len(edges),histories=int(np.unique(final).size),
        accepted_by_stage=stage_counts,cross_code_certificate_unions=different_code_certificates,
        known_examples_passed=True,input_sha256={str(OUT/(z+'.dta')):sha(OUT/(z+'.dta')) for z in
            ['graph_verifier_keys','accepted_edges','export_metadata','continuity_certificates','approved_pair_decisions']},
        code_sha256=sha(__file__))
    (OUT/'independent_graph_verified.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print('Independent source-wide guarded graph replay PASSED.',flush=True)
if __name__=='__main__':verify()
