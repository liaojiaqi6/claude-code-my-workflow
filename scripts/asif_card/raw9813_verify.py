"""Independent original-byte, metadata, strL and appended-payload readback."""
from pathlib import Path
import argparse,hashlib,json,struct
import numpy as np
import raw9813_io as io

def equal_ranges(left,la,right,ra,count):
    with Path(left).open('rb') as a,Path(right).open('rb') as b:
        a.seek(la);b.seek(ra)
        while count:
            n=min(count,8<<20);x=a.read(n);y=b.read(n)
            io.require(len(x)==n and x==y,'Original footer/string objects changed');count-=n

def long_object_hashes(path,layout,shift=0,minimum_variable=0,maximum_variable=None):
    objects={}
    for v,o,kind,payload in io.iter_gso(path,layout):
        if v<=minimum_variable:continue
        if maximum_variable is not None and v>maximum_variable:continue
        key=(v-shift,o)
        io.require(key not in objects,'Duplicate new strL object identifier')
        objects[key]=(kind,hashlib.sha256(payload).hexdigest())
    return objects

def verify(source_path,meta_path,map_path,target_path,expected_source_sha):
    source=io.read_layout(source_path);meta=io.read_layout(meta_path);out=io.read_layout(target_path)
    mapping=io.read_layout(map_path)
    io.require(out['n']==source['n'] and out['k']==source['k']+meta['k'],'Enriched dimensions differ')
    io.require(out['names']==source['names']+meta['names'],'Original column names/order changed')
    restored=bytearray(out['header']);struct.pack_into('<H',restored,restored.index(b'<K>')+3,source['k'])
    io.require(bytes(restored)==source['header'],'Original header changed beyond variable count')
    for tag,size in [('variable_types',2),('varnames',129),('formats',57),
                     ('value_label_names',129),('variable_labels',321)]:
        io.require(out['sections'][tag][:source['k']*size]==source['sections'][tag],
            'Original descriptor changed: '+tag)
    io.require(out['sections']['characteristics']==source['sections']['characteristics'],
        'Original characteristics changed')
    io.require(out['sections']['sortlist'][:len(source['sections']['sortlist'])]==
        source['sections']['sortlist'],'Original sort metadata changed')
    expected_objects=long_object_hashes(meta_path,meta)
    actual_objects=long_object_hashes(target_path,out,minimum_variable=source['k'])
    long_fields=[v for v,t in zip(meta['names'],meta['types']) if t==32768]
    long_positions=[out['names'].index(v)+1 for v in long_fields]
    object_translation={};actual_first_seen=set()
    md=np.memmap(meta_path,dtype=meta['dtype'],mode='r',offset=meta['start'],shape=meta['n'])
    rowmap=np.memmap(map_path,dtype=mapping['dtype'],mode='r',offset=mapping['start'],shape=mapping['n'])
    io.require(np.array_equal(rowmap['card_source_row'],np.arange(1,source['n']+1)),'Row-map order changed')
    io.require(np.array_equal(md['card_firm_id'],np.arange(1,meta['n']+1)),'Metadata order changed')
    source_hash=hashlib.sha256();out_hash=hashlib.sha256()
    with Path(source_path).open('rb') as a,Path(target_path).open('rb') as b:
        source_hash.update(a.read(source['start']));out_hash.update(b.read(out['start']))
        for lo in range(0,source['n'],8192):
            n=min(8192,source['n']-lo);original=a.read(n*source['width']);combined=b.read(n*out['width'])
            io.require(len(original)==n*source['width'] and len(combined)==n*out['width'],'Truncated row readback')
            source_hash.update(original);out_hash.update(combined)
            original_bytes=np.frombuffer(original,dtype='u1').reshape(n,source['width'])
            combined_bytes=np.frombuffer(combined,dtype='u1').reshape(n,out['width'])
            io.require(np.array_equal(original_bytes,combined_bytes[:,:source['width']]),
                'An original source cell/storage byte was changed')
            actual=np.frombuffer(combined,dtype=out['dtype'])
            lookup=rowmap['card_firm_id'][lo:lo+n].astype('int64')-1
            io.require(np.all((lookup>=0)&(lookup<meta['n'])),'Metadata mapping escaped bounds')
            expected=md[lookup]
            for name,t in zip(meta['names'],meta['types']):
                if name=='card_source_row':
                    io.require(np.array_equal(actual[name],np.arange(lo+1,lo+n+1)),'Source row identifier changed')
                elif t==32768:
                    x=actual[name].astype('uint64');y=expected[name].astype('uint64')
                    io.require(np.array_equal(x==0,y==0),'New strL missingness changed')
                    for old,new in np.unique(np.column_stack([y,x]),axis=0):
                        old=int(old);new=int(new)
                        if old==0:continue
                        io.require((old%65536,old>>16) in expected_objects,'Unknown metadata strL')
                        io.require((new%65536,new>>16) in actual_objects,'Unknown output strL')
                        io.require(expected_objects[(old%65536,old>>16)]==
                            actual_objects[(new%65536,new>>16)],'Appended long-string payload differs')
                        io.require(old not in object_translation or object_translation[old]==new,
                            'One metadata object changed across source rows')
                        object_translation[old]=new
                else:
                    io.require(np.array_equal(actual[name],expected[name]),'Registry payload field changed: '+name)
            if '工业企业标识码' in source['names']:
                io.require(np.array_equal(actual['工业企业标识码'],actual['card_gy_id']),
                    'Registry metadata attached to the wrong authoritative GY firm')
            if long_fields:
                # Check physical first use independently of the writer's mapping.
                flat=np.column_stack([actual[v] for v in long_fields]).ravel()
                for pointer,at in zip(*np.unique(flat,return_index=True)):
                    pointer=int(pointer)
                    if pointer==0 or pointer in actual_first_seen:continue
                    first_row=lo+int(at)//len(long_fields)+1
                    first_column=long_positions[int(at)%len(long_fields)]
                    io.require(pointer==first_row*65536+first_column,
                        'New strL was not defined at its first actual cell')
                    actual_first_seen.add(pointer)
            if lo==0 or lo//8192%64==0:print(f'Independently verified every source/payload byte through {lo+n:,}',flush=True)
        for block in iter(lambda:a.read(8<<20),b''):source_hash.update(block)
        for block in iter(lambda:b.read(8<<20),b''):out_hash.update(block)
    io.require(source_hash.hexdigest()==expected_source_sha,'Original source changed during readback')
    original_objects=long_object_hashes(source_path,source)
    preserved_objects=long_object_hashes(target_path,out,maximum_variable=source['k'])
    io.require(original_objects==preserved_objects,'Original long-string objects changed')
    io.require(out['labels_length']==source['labels_length'],'Original value-label body size changed')
    equal_ranges(source_path,source['labels_start'],target_path,out['labels_start'],source['labels_length'])
    io.require(len(object_translation)==len(expected_objects)==len(actual_objects),
        'Unused or missing appended long-string object')
    io.require(len(actual_first_seen)==len(actual_objects),'Unreferenced output strL')
    return dict(passed=True,source_sha256=source_hash.hexdigest(),output_sha256=out_hash.hexdigest(),
        source_rows=source['n'],source_variables=source['k'],output_variables=out['k'],
        every_original_row_byte_unchanged=True,source_characteristics_unchanged=True,
        source_long_strings_unchanged=True,source_value_labels_unchanged=True,
        every_appended_registry_value_verified=True,GY_row_alignment_verified=True,
        new_long_string_objects=len(expected_objects))

def main():
    p=argparse.ArgumentParser();p.add_argument('--workdir',default=str(io.OUT));a=p.parse_args()
    work=Path(a.workdir).resolve();base=io.OUT.resolve()
    io.require(work==base or work.is_relative_to(base),'Verification work directory escaped release')
    built=json.loads((work/'binary_built.json').read_text(encoding='utf-8'))
    spec=json.loads((work/'append_inputs_verified.json').read_text(encoding='utf-8'))
    result=verify(io.SOURCE,work/'append_metadata.dta',work/'source_firm_map.dta',
        built['staging'],spec['source_sha256'])
    io.require(result['output_sha256']==built['output_sha256'],'Build/readback output SHA mismatch')
    result['code_sha256']={str(Path(__file__)):io.sha(__file__),
        str(Path(io.__file__)):io.sha(io.__file__)}
    (work/'binary_verified.json').write_bytes((json.dumps(result,indent=2)+'\n').encode())
    print('Independent all-row original/payload/long-string verification PASSED.',flush=True)

if __name__=='__main__':main()
