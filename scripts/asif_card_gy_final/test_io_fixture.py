"""Small independent I/O fixture: Unicode strL, labels and extended missingness."""
from pathlib import Path
import json
import numpy as np
import pandas as pd
import binary
import verify_binaries
import stata118 as st

ROOT=Path(__file__).resolve().parents[2]
c=json.loads((ROOT/'config/asif_card_gy_final.json').read_text(encoding='utf-8'))
folder=Path(c['staging'])/'io_fixture';folder.mkdir(exist_ok=False)
run=ROOT/c['run']/'io_fixture';run.mkdir(exist_ok=False)
source=folder/'source.dta';metadata=folder/'metadata.dta'
pd.DataFrame({'工业企业标识码':['GY_A','GY_B','GY_A'],'year':np.array([2009,2011,2013],dtype='int16'),
    'amount':[0.0,np.nan,-5.5],'category':np.array([1,2,1],dtype='int8'),
    'long_note':['原始资料'*600,'different','原始资料'*600]}).to_stata(source,write_index=False,
        version=118,convert_strl=['long_note'],data_label='Original source fixture',
        variable_labels={'amount':'Must preserve numeric bytes'},value_labels={'category':{1:'first',2:'second'}})
layout=st.read_layout(source)
data=np.memmap(source,dtype=layout['dtype'],mode='r+',offset=layout['start'],shape=3)
data['amount'][1]=np.array([0x7fe0010000000000],dtype='<u8').view('<f8')[0]
data.flush();del data
pd.DataFrame({'source_record_id':np.arange(1,4,dtype='int32'),
    'gy_unit_id':['GY_A','GY_B','GY_A'],
    'card_newgcid':['000000000123','000000000124','000000000123'],
    'profile_text':['监管档案'*700,'other','监管档案'*700]}).to_stata(metadata,write_index=False,
        version=118,convert_strl=['profile_text'])
fixture=dict(source=str(source),staging=str(folder),run=str(run.relative_to(ROOT)),
             source_sha256=st.sha(source),expected={'rows':3})
binary.export_one(fixture,'fixture',metadata)
receipt=verify_binaries.verify_one(fixture,'fixture')
receipt['fixture_features']=['Unicode strL reuse','fixed leading-zero IDs','source value/variable labels',
                             'extended numeric missing .a','all original data/header bytes']
(ROOT/c['run']/'io_fixture_verified.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
print('PASS: independent tiny lossless I/O fixture; no actual ASIF binary exported.')
