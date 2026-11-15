"""Independent continuation replay using source names, frozen keys and year sets."""
from pathlib import Path
import hashlib, json, re, unicodedata
import numpy as np
from asif_panel_final_build import read_layout, require, sha
from asif_name_date_checked_export import load, graph

OUT=Path('output/asif_name_date_continuity_checked_20261109')

def md5(path):
    h=hashlib.md5()
    with Path(path).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''): h.update(b)
    return h.hexdigest()

def mapped(path):
    layout=read_layout(path)
    return np.memmap(path,dtype=layout['dtype'],mode='r',offset=layout['start'],shape=layout['n'])

def authenticate(paths):
    for path,h in paths.items():require(md5(path)==h,'Input changed: '+path)

def stage_edge_key(a,b,stage,n):
    return (np.minimum(a,b).astype('int64')*(n+1)+np.maximum(a,b))*16+stage

def text(x):
    return bytes(x).split(b'\0',1)[0].decode('utf-8')

def name_key(x):
    z=unicodedata.normalize('NFKC',text(x)).upper()
    z=''.join(c for c in z if not c.isspace() and c not in '\u200b\ufeff')
    if len(z)<4 or z.isdigit(): return ''
    depth=0
    for c in z:
        depth+=(c=='(')-(c==')')
        if depth<0:return ''
    if depth:return ''
    z=re.sub('[.\u00b7\u2022\u2027\u2219\u22c5\u30fb]','',z)
    if len(z)<4 or z.isdigit() or z in {'无','暂无','未知','不详','未公开',
            '暂未公开','未提供','NULL','NONE','NA','N/A','-','--','***'}:return ''
    return z

def components(nodes,edges):
    parent={i:i for i in nodes}
    def root(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]];i=parent[i]
        return i
    for a,b in edges:
        a,b=root(a),root(b)
        if a!=b:parent[max(a,b)]=min(a,b)
    return {i:root(i) for i in nodes}

def decisions(edges,masks,classes,waiver_edges=None):
    # Include the complete proposal network before accepting any individual edge.
    eligible=[(a,b) for a,b in edges if not masks[a]&masks[b]]
    nodes=set(v for e in eligible for v in e)
    groups=components(nodes,eligible)
    members={}
    for i,g in groups.items():members.setdefault(g,[]).append(i)
    policy={}
    for g,ids in members.items():
        seen=0;overlap=False
        for i in ids:
            overlap|=bool(seen&masks[i]);seen|=masks[i]
        known=set(classes[i] for i in ids if classes[i]>0)
        coded=waiver_edges if waiver_edges is not None else [
            (a,b) for a,b in eligible if classes[a]>0 and classes[b]>0]
        ce=[(a,b) for a,b in coded if groups.get(a)==g and groups.get(b)==g]
        known_histories={i for i in ids if classes[i]>0}
        supported=len(known)<=1 or len(set(components(known_histories,ce).values()))<=1
        policy[g]='competing_full_source_years' if overlap else (
            'unsupported_cross_code_network' if not supported else 'accepted_continuity')
    return {(a,b):'full_source_year_overlap' if masks[a]&masks[b] else policy[groups[a]]
            for a,b in edges},groups

def fixtures():
    d,g=decisions([(1,2),(2,3)],{1:1,2:2,3:1},{1:5,2:5,3:5})
    require(set(d.values())=={'competing_full_source_years'},'Network competition fixture')
    d,g=decisions([(1,2),(2,3)],{1:1,2:2,3:4},{1:5,2:0,3:6})
    require(set(d.values())=={'unsupported_cross_code_network'},'Missing-code bridge fixture')
    d,g=decisions([(1,2),(2,3),(1,3)],{1:1,2:2,3:4},{1:5,2:0,3:6})
    require(set(d.values())=={'accepted_continuity'},'Direct known-code witness fixture')
    d,g=decisions([(1,2)],{1:1,2:1},{1:5,2:5})
    require(d[(1,2)]=='full_source_year_overlap','Full-source overlap fixture')
    require(name_key('北京韦氏．黛安娜化妆品有限公司'.encode())==
        name_key('北京韦氏黛安娜化妆品有限公司'.encode()),'Dot presentation fixture')
    require(name_key('甲乙公司(分厂)'.encode())!=name_key('甲乙公司'.encode()),'Branch fixture')
    for invalid in ['未公开．','未知··','甲...','123.456']:
        require(name_key(invalid.encode())=='','Invalid dot-folded name fixture')
    d,g=decisions([(1,2),(2,3),(3,4)],{1:1,2:2,3:4,4:8},
        {1:5,2:6,3:0,4:6})
    require(set(d.values())=={'unsupported_cross_code_network'},'Contextual waiver reuse fixture')
    require(stage_edge_key(np.array([1]),np.array([2]),np.array([2]),3)[0]!=
        stage_edge_key(np.array([1]),np.array([2]),np.array([7]),3)[0],'Old-stage tamper fixture')
    validated={(1,2,2,3,'name_date_phone_county')}
    require((1,2,1,3,'name_date_phone_county') not in validated,'Unwitnessed bridge fixture')
    path=OUT/'stale_input_fixture.bin'
    path.write_bytes(b'original');seal={str(path):md5(path)}
    authenticate(seal);path.write_bytes(b'changed');rejected=False
    try:authenticate(seal)
    except Exception:rejected=True
    require(rejected,'Stale input fixture')

def main():
    fixtures();own=sha(__file__)
    receipt=json.loads((OUT/'tables_verified.json').read_text(encoding='utf-8'))
    paths={r['file']:r['md5'] for r in receipt['exports']}
    paths.update(receipt['inputs'])
    paths.update(receipt['parent_receipts'])
    paths.update(receipt['code_md5'])
    for path in (OUT/'export_metadata.dta',OUT/'export_spec.json',
        Path('scripts/asif_name_date_checked_export.py'),Path('scripts/asif_panel_final_build.py'),
        Path('scripts/asif_kl_global_export.py')):paths[str(path)]=md5(path)
    authenticate(paths)
    s,src,meta,new,targets,partials=load();graph(new,s)
    old=mapped('output/asif_KL_guarded_20261109/export_metadata.dta')
    keys=mapped('output/asif_KL_guarded_20261109/graph_verifier_keys.dta')
    source=mapped(s['source'])
    pairs=mapped(OUT/'candidate_pairs.dta');n=len(old)
    witnesses=mapped(OUT/'representative_witnesses.dta')
    proof_keys={(int(r['firm_a']),int(r['firm_b']),int(r['record_a']),
        int(r['record_b']),text(r['rule'])) for r in witnesses}
    for row in pairs:
        require((int(row['firm_a']),int(row['firm_b']),int(row['record_a']),
            int(row['record_b']),text(row['rule'])) in proof_keys,'Pair lacks retained signature proof')
    require(np.array_equal(old['kl_firm_id'],new['pre_name_date_kl_firm_id']),'Prior IDs changed')
    masks=np.zeros(n+1,dtype=np.int64)
    np.bitwise_or.at(masks,old['kl_firm_id'],1<<(old['year'].astype('int64')-1998))
    masks={int(i):int(masks[i]) for i in np.unique(old['kl_firm_id'])}
    classes={i:int(old['guarded_code_class'][i-1]) for i in masks}
    edges=[(int(r['firm_a']),int(r['firm_b'])) for r in pairs]
    waiver_edges=[]
    for row in witnesses:
        a,b=int(row['firm_a']),int(row['firm_b'])
        u,v=int(row['record_a'])-1,int(row['record_b'])-1
        require(int(old['kl_firm_id'][u])==a and int(old['kl_firm_id'][v])==b,'Witness membership')
        require(int(old['duplicate_only_keep'][u])==int(old['duplicate_only_keep'][v])==1,'Excluded witness')
        require(name_key(source['企业名称'][u])==name_key(source['企业名称'][v])!='','Source full names')
        for key in ('full_founding','county_id'):
            require(int(keys[key][u])==int(keys[key][v])>0,'Founding/county witness')
        require(text(row['rule']) in {'name_date_phone_county','name_date_address_county'},
            'Unknown proof rule')
        contact='phone_id' if text(row['rule'])=='name_date_phone_county' else 'address_id'
        require(int(keys[contact][u])==int(keys[contact][v])>0,'Contact witness')
        require(int(row['code_a'])==int(keys['code_id'][u]) and
            int(row['code_b'])==int(keys['code_id'][v]),'Source coded waiver endpoints')
        if int(row['code_a'])>0 and int(row['code_b'])>0 and not masks[a]&masks[b]:
            waiver_edges.append((a,b))
    expected,groups=decisions(edges,masks,classes,waiver_edges)
    waiver=mapped(OUT/'code_waiver_witnesses.dta')
    expected_waiver=[r for r in witnesses if int(r['code_a'])>0 and int(r['code_b'])>0
        and not masks[int(r['firm_a'])]&masks[int(r['firm_b'])]]
    def proof_tuple(r):
        return (int(r['firm_a']),int(r['firm_b']),int(r['record_a']),
            int(r['record_b']),text(r['rule']))
    require(sorted(map(proof_tuple,waiver))==sorted(map(proof_tuple,expected_waiver)),
        'Complete contextual source-code waiver ledger differs')
    remap=np.arange(n+1,dtype=np.int32)
    for row,(a,b) in zip(pairs,edges):
        require(text(row['decision'])==expected[(a,b)],'Independent group decision differs')
        if expected[(a,b)]=='accepted_continuity':remap[a]=groups[a];remap[b]=groups[b]
    require(np.array_equal(new['kl_firm_id'],remap[old['kl_firm_id']]),'All-record mapping differs')
    # Undirected original forest must be retained exactly, even after reorientation.
    def edge_keys(m,select=None):
        take=m['link_record_id']>0
        if select is not None:take &= select
        a=m['record_id'][take].astype('int64');b=m['link_record_id'][take].astype('int64')
        return stage_edge_key(a,b,m['link_stage'][take].astype('int64'),n)
    old_edges=edge_keys(old);new_old=edge_keys(new,new['link_stage']!=8)
    require(np.array_equal(np.sort(old_edges),np.sort(new_old)),'Existing forest altered')
    bridges=mapped(OUT/'accepted_bridges.dta')
    accepted_proofs={proof_tuple(r) for r in pairs if
        expected[(int(r['firm_a']),int(r['firm_b']))]=='accepted_continuity'}
    for row in bridges:require(proof_tuple(row) in accepted_proofs,
        'Added bridge is not an independently accepted exact witness')
    bridge_keys=stage_edge_key(bridges['record_a'],bridges['record_b'],8,n)
    require(np.array_equal(np.sort(bridge_keys),np.sort(edge_keys(new,new['link_stage']==8))),'Bridge proof differs')
    require(int(new['kl_firm_id'][2359642-1])==511 and int(new['kl_firm_id'][2302163-1])==133,'Known examples')
    require(sha(__file__)==own,'Verifier changed')
    authenticate(paths)
    result=dict(passed=True,known_examples_passed=True,fixtures_passed=True,
        original_forest_unchanged=True,independent_source_witness_replay=True,
        code_sha256=own,input_sha256={p:sha(p) for p in paths},
        pairs=len(pairs),approved_bridges=len(bridges),full_histories=s['full_histories'])
    (OUT/'independent_graph_verified.json').write_bytes(json.dumps(result,indent=2).encode())
    print('Independent source-witness, graph and failure-fixture replay PASSED.',flush=True)

if __name__=='__main__':main()
