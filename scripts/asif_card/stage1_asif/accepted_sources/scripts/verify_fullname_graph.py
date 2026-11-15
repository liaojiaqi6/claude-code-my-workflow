"""Independent full-universe name/scope/year/forest replay for stage-9 bridges."""
from pathlib import Path
import csv,hashlib,json,re,unicodedata
import numpy as np
from asif_panel_final_build import read_layout,require,sha
from asif_fullname_export import load,graph
OUT=Path('output/asif_fullname_code_only_20261110')
BASE=Path('output/asif_name_date_continuity_checked_20261109')

def md5(p):
    h=hashlib.md5()
    with Path(p).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''):h.update(b)
    return h.hexdigest()
def mapped(p):
    l=read_layout(p)
    return np.memmap(p,dtype=l['dtype'],mode='r',offset=l['start'],shape=l['n'])
def text(x):return bytes(x).split(b'\0',1)[0].decode('utf-8')
def full_name(raw):
    s=unicodedata.normalize('NFKC',raw).upper()
    s=''.join(c for c in s if not c.isspace() and c not in '\u200b\ufeff')
    if len(s)<4 or re.fullmatch('[0-9]+',s) or s in {
        '无','暂无','未知','不详','未公开','暂未公开','未提供','NULL','NONE','NA','N/A','.','-','--','***'}:return ''
    depth=0
    for c in s:
        depth+=(c=='(')-(c==')')
        if depth<0:return ''
    return '' if depth else s
def components(nodes,edges):
    parent={i:i for i in nodes}
    def root(i):
        while parent[i]!=i:parent[i]=parent[parent[i]];i=parent[i]
        return i
    for a,b in edges:
        a,b=root(a),root(b)
        if a!=b:parent[max(a,b)]=min(a,b)
    return {i:root(i) for i in nodes}
def decide(pairs,masks,targets):
    # Overlapping witnesses remain in guard components; they never disappear.
    groups=components(set(v for e in pairs for v in e),pairs)
    seen={};bad=set()
    for i,g in groups.items():
        if seen.get(g,0)&masks[i]:bad.add(g)
        seen[g]=seen.get(g,0)|masks[i]
    decisions={}
    for a,b in pairs:
        decisions[(a,b)]=('guard_only' if not(a in targets or b in targets) else
            'full_source_year_overlap' if masks[a]&masks[b] else
            'competing_complete_source_years' if groups[a] in bad else 'accepted_full_name')
    approved=[p for p,d in decisions.items() if d=='accepted_full_name']
    merges=components(set(v for e in approved for v in e),approved)
    return decisions,groups,merges
def fixtures():
    d,g,m=decide([(1,2),(1,3),(2,3)],{1:1,2:2,3:3},{1})
    require(d[(1,2)]=='competing_complete_source_years' and not m,'Spanning competitor fixture')
    d,g,m=decide([(1,2)],{1:1,2:2},{1})
    require(m=={1:1,2:1},'Disjoint full-name positive fixture')
    d,g,m=decide([(1,2)],{1:1,2:2},set())
    require(d[(1,2)]=='guard_only' and not m,'Out-of-scope union fixture')
    for a,b in [('甲乙公司','甲乙公司(分厂)'),('甲乙有限公司','甲乙有限责任公司'),
                ('甲乙第一厂','甲乙第十厂'),('甲乙．公司','甲乙公司')]:
        require(full_name(a)!=full_name(b),'Substantive full-name fixture')
    require(full_name(' 甲乙有限公司 ')==full_name('甲乙有限公司'),'Presentation fixture')

def main():
    fixtures();own=sha(__file__)
    t=json.loads((OUT/'tables_verified.json').read_text(encoding='utf-8'))
    paths={r['file']:r['md5'] for r in t['exports']};paths.update(t['input_md5']);paths.update(t['code_md5'])
    for p in [OUT/'export_metadata.dta',OUT/'export_spec.json',
              Path('scripts/asif_fullname_export.py'),Path('scripts/asif_panel_final_build.py'),
              Path('scripts/asif_kl_global_export.py')]:paths[str(p)]=md5(p)
    for p,h in paths.items():require(md5(p)==h,'Input changed: '+p)
    s,src,meta,new,targets_path,partials=load();graph(new,s)
    old=mapped(BASE/'export_metadata.dta');n=len(old)
    ri=mapped(OUT/'record_name_index.dta')
    for v,oldv in [('record_id','record_id'),('year','year'),('firm_id','kl_firm_id'),
                  ('keep','duplicate_only_keep')]:
        require(np.array_equal(ri[v],old[oldv]),'Raw-name source index differs: '+v)
    scope=mapped('output/asif_card_ambiguity_20261110/firm_blocker_classification.dta')
    targets=set(map(int,scope['kl_firm_id'][scope['blocker_type']==b'recorded_code_conflict_only']))
    require(len(targets)==27593,'Wrong authorized target population')
    names=[0];name_codes={'':0}
    with (OUT/'raw_names.csv').open(encoding='utf-8',newline='') as f:
        for row in csv.DictReader(f):
            require(int(row['name_index'])==len(names),'Raw dictionary ordering changed')
            key=full_name(row['name_raw']);names.append(name_codes.setdefault(key,len(name_codes)))
    keys=np.array(names,dtype=np.int32)[ri['name_index']]
    is_target=np.isin(ri['firm_id'],list(targets));keep=ri['keep']==1
    target_keys=np.unique(keys[is_target&keep&(keys>0)])
    take=np.flatnonzero(keep&(keys>0)&np.isin(keys,target_keys))
    order=np.lexsort((ri['record_id'][take],ri['firm_id'][take],keys[take]))
    take=take[order];representatives=[];grouped={};last=None
    for pos in take:
        item=(int(keys[pos]),int(ri['firm_id'][pos]))
        if item!=last:
            grouped.setdefault(item[0],[]).append((item[1],int(ri['record_id'][pos])))
            representatives.append((item[0],item[1],int(ri['record_id'][pos])))
            last=item
    grouped={k:v for k,v in grouped.items() if len(v)>1}
    # Reconstruct all pair witnesses, including guard-only and overlapping pairs.
    expected_witness=set();expected_pairs=set()
    reverse_names={i:k for k,i in name_codes.items()}
    for key,items in grouped.items():
        for i,(a,u) in enumerate(items):
            for b,v in items[i+1:]:
                expected_pairs.add((a,b));expected_witness.add((a,b,u,v,reverse_names[key]))
    witnesses=mapped(OUT/'representative_witnesses.dta')
    actual_witness={(int(r['firm_a']),int(r['firm_b']),int(r['record_a']),int(r['record_b']),
        text(r['full_name'])) for r in witnesses}
    require(actual_witness==expected_witness,'Entire raw full-name witness universe differs')
    support=mapped(OUT/'full_name_support.dta')
    expected_support={(int(ri['firm_id'][pos]),int(ri['record_id'][pos]),reverse_names[int(keys[pos])])
        for pos in take if int(keys[pos]) in grouped}
    require({(int(r['firm_id']),int(r['record_id']),text(r['full_name'])) for r in support}==
        expected_support,'Complete raw name-record membership differs')
    pairs=mapped(OUT/'candidate_pairs.dta')
    require({(int(r['firm_a']),int(r['firm_b'])) for r in pairs}==expected_pairs,'Candidate pair universe differs')
    masks_array=np.zeros(n+1,dtype=np.int64)
    np.bitwise_or.at(masks_array,old['kl_firm_id'],1<<(old['year'].astype('int64')-1998))
    masks={v:int(masks_array[v]) for v in set(x for e in expected_pairs for x in e)}
    expected,guard_groups,merges=decide(sorted(expected_pairs),masks,targets)
    approved_proofs=set()
    for r in pairs:
        a,b=int(r['firm_a']),int(r['firm_b']);proof=(a,b,int(r['record_a']),int(r['record_b']),text(r['full_name']))
        require(proof in expected_witness,'Pair representative lacks a real raw witness')
        require(text(r['decision'])==expected[(a,b)],'Independent complete-group decision differs')
        require(bool(r['scope_edge'])==(a in targets or b in targets),'Authorized scope differs')
        require(int(r['guard_group'])==guard_groups[a],'Complete competition component differs')
        if expected[(a,b)]=='accepted_full_name':approved_proofs.add(proof)
    remap=np.arange(n+1,dtype=np.int32)
    for a,b in merges.items():remap[a]=b
    require(np.array_equal(new['pre_fullname_kl_firm_id'],old['kl_firm_id']),'Previous ID reference differs')
    require(np.array_equal(new['kl_firm_id'],remap[old['kl_firm_id']]),'All-source mapping differs')
    require(np.array_equal(new['fn_merge_applied'],np.isin(old['kl_firm_id'],list(merges))),
        'Current merged-history flag differs')
    require(np.array_equal(new['nd_merge_applied'],old['nd_merge_applied']),
        'Historical prior-merge flags changed')
    def edge_keys(m,select=None):
        take=m['link_record_id']>0
        if select is not None:take&=select
        a=m['record_id'][take].astype('int64');b=m['link_record_id'][take].astype('int64')
        return (np.minimum(a,b)*(n+1)+np.maximum(a,b))*16+m['link_stage'][take]
    require(np.array_equal(np.sort(edge_keys(old)),np.sort(edge_keys(new,new['link_stage']!=9))),
        'Original undirected edges/stages changed')
    bridges=mapped(OUT/'accepted_bridges.dta')
    for r in bridges:
        proof=(int(r['firm_a']),int(r['firm_b']),int(r['record_a']),int(r['record_b']),text(r['full_name']))
        require(proof in approved_proofs,'Stage-9 edge is not an accepted scoped name witness')
    a=bridges['record_a'].astype('int64');b=bridges['record_b'].astype('int64')
    bk=(np.minimum(a,b)*(n+1)+np.maximum(a,b))*16+9
    require(np.array_equal(np.sort(bk),np.sort(edge_keys(new,new['link_stage']==9))),
        'Stage-9 forest bridge membership differs')
    require(len(bridges)==s['full_rows']-s['full_histories']-(n-len(set(old['kl_firm_id']))),
        'Stage-9 edge/count reconciliation failed')
    for p,h in paths.items():require(md5(p)==h,'Input changed during replay: '+p)
    require(sha(__file__)==own,'Verifier changed during execution')
    result=dict(passed=True,known_examples_passed=True,fixtures_passed=True,
        full_raw_name_pair_universe_rebuilt=True,complete_source_competition_passed=True,
        original_forest_stages_preserved=True,code_sha256=own,
        input_sha256={p:sha(p) for p in paths},target_histories=len(targets),approved_bridges=len(bridges))
    (OUT/'independent_graph_verified.json').write_bytes(json.dumps(result,indent=2).encode())
    print('Independent complete raw-name, scope, competition, ID and stage forest replay PASSED.',flush=True)

if __name__=='__main__':main()
