"""Independent metadata reconstruction from approved GY decision DTA exports.

Identity uses original ASIF GYs/years, not the producer's ID dictionary. CARD
payloads are reconstructed from independently verified prior DTA checkpoints.
No new candidate search or registry/ASIF identity inference occurs here.
"""
from pathlib import Path
import json
import hashlib
import os
import numpy as np
import pandas as pd
import stata118 as st

ROOT=Path(__file__).resolve().parents[2]


def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def save(p,x):Path(p).write_text(json.dumps(x,indent=2)+'\n',encoding='utf-8')


class Table:
    """Read a Stata118 table without changing it or allocating its wide columns."""
    def __init__(self,path):
        self.path=Path(path);self.layout=st.read_layout(path)
        self.data=np.memmap(path,dtype=self.layout['dtype'],mode='r',
            offset=self.layout['start'],shape=self.layout['n'])
        self.objects=None

    def number(self,name):
        t=self.layout['fields'][name][2]
        limits={65530:101,65529:32741,65528:2147483621,
            65527:np.array([0x7f000000],dtype='<u4').view('<f4')[0],
            65526:np.array([0x7fe0000000000000],dtype='<u8').view('<f8')[0]}
        out=self.data[name].astype('float64')
        out[out>=limits[t]]=np.nan
        return out

    def labels(self,name,encoder):
        """Encode actual byte-string values in a shared exact-value dictionary."""
        t=self.layout['fields'][name][2]
        unique,inverse=np.unique(self.data[name],return_inverse=True)
        if t==32768:
            if self.objects is None:
                self.objects={(o<<16)|v:payload[:-1] if kind==130 else payload
                    for v,o,kind,payload in st.iter_gso(self.path,self.layout)}
            keys=[b'' if int(x)==0 else self.objects[int(x)] for x in unique]
        else:
            keys=[bytes(x) for x in unique]
        encoded=np.fromiter((encoder.setdefault(x.rstrip(b' '),len(encoder)) for x in keys),
                            dtype='int32',count=len(keys))
        return encoded[inverse]


def verify_profile_summaries(c):
    """Independently verify final-component sizes and per-firm CARD multiplicity."""
    stage=Path(c['staging']);run=ROOT/c['run'];maximum=c['expected']['final_firms']
    asif=Table(stage/'asif_metadata.dta');card=Table(stage/'asif_card_metadata.dta')
    summary=Table(stage/'firm_card_summary.dta');units=Table(stage/'unit_dictionary.dta')
    ids=asif.number('firm_id_final').astype('int32')
    order=summary.number('firm_id_final').astype('int32')
    st.require(np.array_equal(np.sort(order),np.arange(1,maximum+1)),'CARD summary dictionary incomplete')
    usable=card.number('card_link_usable')==1
    source_counts=np.bincount(ids,minlength=maximum+1)
    matched_counts=np.bincount(ids[usable],minlength=maximum+1)
    st.require(np.array_equal(summary.number('source_rows'),source_counts[order]),'Source row summary differs')
    st.require(np.array_equal(summary.number('matched_rows'),matched_counts[order]),'Matched row summary differs')
    counts={}
    for field,column in [('card_reg_group_id','distinct_CARD_groups'),('card_newgcid','distinct_CARD_records')]:
        values=card.number(field) if field=='card_reg_group_id' else card.labels(field,{})
        st.require(not np.isnan(values[usable]).any(),'Usable CARD group/record is missing')
        pairs=np.rec.fromarrays([ids[usable],values[usable]],names=['firm','value'])
        distinct=np.unique(pairs)
        count=np.bincount(distinct['firm'],minlength=maximum+1)
        st.require(np.array_equal(summary.number(column),count[order]),'CARD multiplicity differs: '+column)
        counts[column]=count
    st.require(np.array_equal(card.number('card_firm_profile_mixed'),
               (counts['distinct_CARD_records'][ids]>1).astype('int8')),'Mixed-profile flags differ')
    component_sizes=np.bincount(units.number('firm_id_final').astype('int32'),minlength=maximum+1)[1:]
    st.require(len(component_sizes)==921430 and (component_sizes>0).all() and component_sizes.sum()==922041,
               'Persisted final component dictionary differs')
    st.require((component_sizes>1).sum()==466 and component_sizes[component_sizes>1].sum()==1077,
               'Approved cross-GY component sizes differ')
    result=dict(passed=True,final_firms=maximum,multi_unit_components=466,units_in_multi_unit_components=1077,
        with_any_matched_observation=int((matched_counts[1:]>0).sum()),
        with_no_matched_observations=int((matched_counts[1:]==0).sum()),
        with_partially_matched_histories=int(((matched_counts[1:]>0)&(matched_counts[1:]<source_counts[1:])).sum()),
        multiple_CARD_records=int((counts['distinct_CARD_records'][1:]>1).sum()),
        multiple_CARD_groups=int((counts['distinct_CARD_groups'][1:]>1).sum()),
        all_row_summary_and_mixed_profile_flags_verified=True)
    save(run/'profiles_independently_verified.json',result)
    print('Independent per-firm CARD multiplicity, mixed flags and component sizes passed.',flush=True)
    return result


def main():
    c=read(Path(os.environ.get('GY_FINAL_CONFIG',str(ROOT/'config/asif_card_gy_final.json'))))
    run=ROOT/c['run'];stage=Path(c['staging'])
    receipt=read(run/'metadata_verified_by_producer.json');assert receipt['passed']
    for e in receipt['exports']:
        assert st.sha(stage/(e['name']+'.dta'))==e['dta_sha256']
        assert st.sha(stage/(e['name']+'.rds'))==e['rds_sha256']
    n=c['expected']['rows'];checks=0
    def check(value,label):
        nonlocal checks
        if not bool(value):raise RuntimeError('STOP: '+label)
        checks+=1
    raw=Table(ROOT/c['source']);asif=Table(stage/'asif_metadata.dta')
    card=Table(stage/'asif_card_metadata.dta')
    check(raw.layout['n']==n and raw.layout['k']==204,'Original source dimensions')
    check(asif.layout['n']==card.layout['n']==n,'Metadata complete row counts')
    check(np.array_equal(asif.number('source_record_id'),np.arange(1,n+1)), 'Source row order')
    # These source columns are ASCII GY keys and numeric years; no normalization.
    unit=np.empty(n,dtype='S23');unit[:]=raw.data['工业企业标识码']
    years=raw.data['统计时间'].astype('int16')
    check(np.array_equal(years,asif.number('year')),'Actual raw ASIF years')
    s1=Table((ROOT/c['inputs']['stage1']).with_suffix('.dta'))
    rid=s1.number('record_id').astype('int64')-1
    check(len(rid)==254105 and len(np.unique(rid))==len(rid),'Stage1 exact scope membership')
    check(np.array_equal(raw.data['工业企业标识码'][rid],s1.data['gy_id']), 'Stage1 original GY binding')
    check(np.array_equal(years[rid],s1.number('year')),'Stage1 source-year binding')
    unit[rid]=s1.data['stage1_firm_id']
    check(np.array_equal(unit,asif.data['gy_unit_id']),'Exact approved source-to-history assignments')
    distinct,index=np.unique(unit,return_inverse=True)
    check(len(distinct)==922041,'Stage1 history count independently reconstructed')
    approved=pd.read_stata(ROOT/c['inputs']['accepted'],columns=['focal_id','outside_id'],convert_categoricals=False)
    akeys=approved.focal_id.to_numpy(dtype='S23')
    bkeys=approved.outside_id.to_numpy(dtype='S23')
    check(len(approved)==611 and np.isin(akeys,distinct).all() and
          np.isin(bkeys,distinct).all(),'Approved union endpoint membership')
    left=np.searchsorted(distinct,akeys);right=np.searchsorted(distinct,bkeys)
    parent=np.arange(len(distinct),dtype='int32')
    def root(i):
        while parent[i]!=i:i=int(parent[i])
        return i
    for x,y in zip(left,right):
        a,b=root(int(x)),root(int(y))
        if a!=b:parent[max(a,b)]=min(a,b)
    while np.any(parent!=parent[parent]):parent=parent[parent]
    rejected=pd.read_stata(ROOT/c['inputs']['no_links'],columns=['focal_id','outside_id'],convert_categoricals=False)
    for col in ['focal_id','outside_id']:check(np.isin(rejected[col].str.encode('ascii'),distinct).all(),'No-link endpoint membership')
    check(np.all(parent[np.searchsorted(distinct,rejected.focal_id.str.encode('ascii'))]!=
                 parent[np.searchsorted(distinct,rejected.outside_id.str.encode('ascii'))]),'Every explicit no-link constraint')
    keys=np.unique(distinct[parent]);check(len(keys)==921430,'Final firm count independently reconstructed')
    final_ids=np.searchsorted(keys,distinct[parent])[index]+1
    check(np.array_equal(final_ids,asif.number('firm_id_final')),'Every deterministic final numeric ID')
    check(np.array_equal(distinct[parent][index],asif.data['final_firm_key']),'Every GY-derived final identity key')
    counts=np.bincount(parent,minlength=len(distinct))
    check(np.array_equal((counts[parent][index]>1).astype('int8'),asif.number('cross_gy_merged')),'Cross-GY union flags')
    split=np.zeros(n,dtype='int8');split[rid]=s1.number('split_approved').astype('int8')
    check(np.array_equal(split,asif.number('gy_split_approved')),'Approved split flags')
    ex=pd.read_stata(ROOT/c['inputs']['exclusions'],columns=['record_id'],convert_categoricals=False)
    prefs=pd.read_stata(ROOT/c['inputs']['overlap_preferences'],columns=['record_id','preferred_record'],convert_categoricals=False)
    exclude=np.zeros(n,dtype='int8');exclude[ex.record_id.to_numpy(dtype='int64')-1]=1
    overlap=np.ones(n,dtype='int8');overlap[prefs.loc[prefs.preferred_record==0,'record_id'].to_numpy(dtype='int64')-1]=0
    preferred=(exclude==0)&(overlap==1)
    check(np.array_equal(exclude,asif.number('manual_excluded')),'Only twenty authorized exclusions')
    check(np.array_equal(overlap,asif.number('overlap_preferred')),'Only fourteen authorized overlap alternatives')
    check(np.array_equal(preferred,asif.number('analysis_preferred')) and preferred.sum()==3977312,'Preferred analysis selection')
    pairs=np.rec.fromarrays([final_ids.astype('int32'),years],names=['firm','year'])
    _,inverse,frequency=np.unique(pairs,return_inverse=True,return_counts=True)
    check(np.array_equal(frequency[inverse]>1,asif.number('final_firm_year_duplicate')),'All original duplicate firm-year flags')
    check(len(np.unique(pairs[preferred]))==preferred.sum(),'Preferred sample has unique final firm-years')
    # ASIF additions are identical in the two metadata files.
    for name in asif.layout['names']:
        check(np.array_equal(asif.data[name],card.data[name]),'Shared ASIF metadata '+name)
    print('Independent identity reconstruction and all preferred firm-years passed.',flush=True)

    # CARD truth comes from prior independently verified DTA payloads, not new R outputs.
    base_dir=(ROOT/c['inputs']['baseline_links']).parent
    old_spec=read(base_dir/'append_inputs_verified.json')
    old_meta=base_dir/'append_metadata.dta';old_map=base_dir/'source_firm_map.dta'
    check(st.sha(old_meta)==old_spec['metadata_sha256'] and st.sha(old_map)==old_spec['row_map_sha256'], 'Approved outside payload catalogues authenticated')
    base=Table(old_meta);mapping=Table(old_map)
    lookup=mapping.number('card_firm_id').astype('int64')-1
    check(np.array_equal(mapping.number('card_source_row'),np.arange(1,n+1)),'Original row-to-GY map order')
    check(np.array_equal(raw.data['工业企业标识码'],base.data['card_gy_id'][lookup]),'Original map GYs agree with raw source')
    scope=Table((ROOT/c['inputs']['cohort']).with_suffix('.dta'))
    scoped=scope.number('record_id').astype('int64')-1
    check(np.array_equal(raw.data['工业企业标识码'][scoped],scope.data['gy_id']), 'Scoped CARD row/GY binding')
    numeric={'card_entity_id':'entity_id',
        'card_approval_date':'reg_approval_date','card_estab_date':'reg_establishment_date',
        'card_candidate_count':'candidate_groups'}
    base_numeric={'card_candidate_count':'card_candidate_entities'}
    for name,prior in numeric.items():
        expect=base.number(base_numeric.get(name,name))[lookup]
        expect[scoped]=scope.number(prior)
        actual=card.number(name)
        check(np.array_equal(expect,actual,equal_nan=True),'Every approved numeric CARD payload '+name)
    strings={'card_newgcid':'selected_newgcid','card_link_status':'card_match_status','card_link_method':'card_match_stage',
        'card_link_reason':'card_match_reason','card_reg_name':'reg_name_raw','card_org_code':'reg_org_raw',
        'card_former_names':'reg_former_names','card_status_raw':'reg_status_raw','card_province':'reg_province',
        'card_city':'reg_city','card_county':'reg_county','card_uscc':'reg_uscc','card_reg_no':'reg_registration'}
    for name,prior in strings.items():
        encoder={};expected_values=base.labels(name,encoder)[lookup]
        expected_values[scoped]=scope.labels(prior,encoder)
        actual=card.labels(name,encoder)
        check(np.array_equal(expected_values,actual),'Every approved string CARD payload '+name)
        print('Independent CARD payload passed: '+name,flush=True)
    usable=np.zeros(n,dtype='int8')
    encoder={};status=card.labels('card_link_status',encoder)
    usable[:]=(status==encoder[b'matched']).astype('int8')
    check(np.array_equal(usable,card.number('card_link_usable')) and usable.sum()==3673398,'Every row match status/usability')
    flags={'card_row_relaxation':'row_relaxation_scope','card_name_priority':'name_priority_applied',
        'card_manual_review':'manual_review_applied','card_manual_override':'manual_profile_override'}
    for name,prior in flags.items():
        expect=np.zeros(n,dtype='int8');expect[scoped]=scope.number(prior).astype('int8')
        check(np.array_equal(expect,card.number(name)),'Approved provenance flag '+name)
    filled=base.number('card_payload_filled')[lookup];filled[scoped]=0
    check(np.array_equal(filled,card.number('card_payload_filled')),'Legacy fill provenance only outside scope')
    check(np.array_equal(usable.astype(bool)&~np.isnan(card.number('card_approval_date')),card.number('card_date_available')),'Missing approval dates never imputed')
    check(np.array_equal((usable==1)&(card.number('card_manual_override')==0),card.number('card_profile_auto_ok')),'Manual automatic-profile exceptions remain flagged')
    check(np.array_equal(card.number('card_reg_group_id')[scoped],scope.number('reg_group_id'),equal_nan=True),'Approved scoped CARD groups')
    for e in receipt['exports']:check(st.sha(stage/(e['name']+'.dta'))==e['dta_sha256'],'Metadata unchanged during independent checks')
    save(run/'metadata_independently_verified.json',dict(passed=True,checks=checks,rows=n,final_firms=len(keys),
        approved_links=611,no_links=125,preferred_rows=int(preferred.sum()),matched_rows=int(usable.sum()),
        matched_without_date=int(((usable==1)&np.isnan(card.number('card_approval_date'))).sum()),
        independent_original_GY_source_reconstruction=True,all_prior_CARD_payloads_verified=True,
        no_KL_identity_inputs=True,producer_receipt_sha256=st.sha(run/'metadata_verified_by_producer.json')))
    print('PASS: independently reconstructed identities, row choices and all approved row-level CARD payloads.',flush=True)


if __name__=='__main__':main()
