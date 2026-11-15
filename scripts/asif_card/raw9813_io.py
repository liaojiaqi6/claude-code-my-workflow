"""Lossless Stata118 append adapter, including characteristics and strL objects.

Original columns remain in their original positions. Their data bytes, string
objects, characteristics and value-label bodies are preserved. New registry
strL objects are assigned to their first actual use in the expanded row order.
"""
from pathlib import Path
from contextlib import ExitStack
import argparse,hashlib,heapq,json,struct,subprocess
import numpy as np

TAGS=['variable_types','varnames','sortlist','formats','value_label_names',
      'variable_labels','characteristics']
NUMERIC={65526:('<f8',8),65527:('<f4',4),65528:('<i4',4),65529:('<i2',2),65530:('i1',1)}
OUT=Path('output/asif9813_card_20261114')
SOURCE=Path('Data/ASIF9813_raw.dta')
TARGET=Path('Data/ASIF9813_CARD_20261114.dta')

def require(ok,message):
    if not ok:raise RuntimeError(message)

def sha(path):
    h=hashlib.sha256()
    with Path(path).open('rb') as f:
        for b in iter(lambda:f.read(8<<20),b''):h.update(b)
    return h.hexdigest()

def stamp(path):
    s=Path(path).stat();return dict(size=s.st_size,mtime_ns=s.st_mtime_ns,inode=s.st_ino)

def read_layout(path):
    path=Path(path)
    with path.open('rb') as f:
        first=f.read(4096)
        require(first.startswith(b'<stata_dta><header><release>118</release>'),'Requires Stata118')
        require(b'<byteorder>LSF</byteorder>' in first[:100],'Requires little endian')
        map_at=first.index(b'<map>');offsets=list(struct.unpack_from('<14Q',first,map_at+5))
        require(offsets[:2]==[0,map_at],'Invalid map start')
        n=struct.unpack_from('<Q',first,first.index(b'<N>')+3)[0]
        k=struct.unpack_from('<H',first,first.index(b'<K>')+3)[0]
        start=offsets[9]+6;f.seek(0);prefix=f.read(start)
        require(prefix[offsets[9]:]==b'<data>','Invalid data tag')
        sections={}
        for j,tag in enumerate(TAGS,2):
            a,b=f'<{tag}>'.encode(),f'</{tag}>'.encode()
            segment=prefix[offsets[j]:offsets[j+1]]
            require(segment.startswith(a) and segment.endswith(b),'Bad section '+tag)
            sections[tag]=segment[len(a):-len(b)]
        types=struct.unpack('<'+str(k)+'H',sections['variable_types'])
        for tag,size in [('varnames',129),('formats',57),('value_label_names',129),('variable_labels',321)]:
            require(len(sections[tag])==k*size,'Bad descriptor size '+tag)
        require(len(sections['sortlist'])==(k+1)*2,'Bad sortlist')
        names=[sections['varnames'][j*129:(j+1)*129].split(b'\0',1)[0].decode('utf-8') for j in range(k)]
        require(len(set(names))==k,'Duplicate variable names')
        dtype=[];fields={};position=0
        for name,t in zip(names,types):
            if 1<=t<=2045:fmt,width=f'S{t}',t
            elif t==32768:fmt,width='<u8',8
            else:
                require(t in NUMERIC,'Unsupported storage type');fmt,width=NUMERIC[t]
            dtype.append((name,fmt));fields[name]=(position,width,t);position+=width
        end=start+n*position
        require(offsets[10]==end+7,'Data section length mismatch')
        tests=[(end,b'</data>'),(offsets[10],b'<strls>'),
          (offsets[11]-8,b'</strls>'),(offsets[11],b'<value_labels>'),
          (offsets[12]-15,b'</value_labels>'),(offsets[12],b'</stata_dta>')]
        for at,tag in tests:f.seek(at);require(f.read(len(tag))==tag,'Invalid footer tag')
        require(offsets[13]==path.stat().st_size==offsets[12]+12,'File length mismatch')
    return dict(path=str(path),n=n,k=k,start=start,end=end,width=position,
        prefix=prefix,header=prefix[:map_at],offsets=offsets,sections=sections,
        names=names,types=types,dtype=np.dtype(dtype),fields=fields,
        strls_start=offsets[10]+7,strls_length=offsets[11]-8-offsets[10]-7,
        labels_start=offsets[11]+14,labels_length=offsets[12]-15-offsets[11]-14)

def make_append_header(source,meta):
    require(not set(source['names'])&set(meta['names']),'Registry/source column collision')
    require(not meta['sections']['characteristics'],'Auxiliary characteristics not supported')
    require(meta['labels_length']==0 and not meta['sections']['value_label_names'].strip(b'\0'),
        'Auxiliary value labels need explicit merging')
    k=source['k']+meta['k'];require(k<2048,'Output exceeds StataSE variable limit')
    head=bytearray(source['header']);at=head.index(b'<K>')+3;struct.pack_into('<H',head,at,k)
    result=bytearray(head);map_at=len(result);result+=b'<map>'+b'\0'*112+b'</map>'
    offsets=[0,map_at]
    for tag in TAGS:
        offsets.append(len(result))
        if tag=='characteristics':payload=source['sections'][tag]
        elif tag=='sortlist':payload=source['sections'][tag]+b'\0'*(2*meta['k'])
        else:payload=source['sections'][tag]+meta['sections'][tag]
        result+=f'<{tag}>'.encode()+payload+f'</{tag}>'.encode()
    offsets.append(len(result));result+=b'<data>'
    end=len(result)+source['n']*(source['width']+meta['width'])
    offsets+=[end+7,end+7+7+source['strls_length']+meta['strls_length']+8]
    offsets+=[offsets[-1]+14+source['labels_length']+15]
    offsets+=[offsets[-1]+12]
    require(len(offsets)==14,'Append map length')
    struct.pack_into('<14Q',result,map_at+5,*offsets)
    return bytes(result),offsets

def stream_copy(src,dst,count,hasher=None):
    while count:
        data=src.read(min(count,8<<20));require(data,'Unexpected EOF')
        if hasher is not None:hasher.update(data)
        dst.write(data);count-=len(data)

def iter_gso(path,layout):
    with Path(path).open('rb') as f:
        f.seek(layout['strls_start']);end=f.tell()+layout['strls_length']
        previous=(0,0)
        while f.tell()<end:
            h=f.read(20);require(len(h)==20 and h[:3]==b'GSO','Invalid strL record')
            _,v,o,kind,length=struct.unpack('<3sIQBI',h)
            require(v>0 and o>0 and f.tell()+length<=end,'Invalid strL key/length')
            require((o,v)>previous,'strL objects are not in observation/variable order')
            previous=(o,v)
            payload=f.read(length);require(len(payload)==length,'Truncated strL payload')
            yield v,o,kind,payload
        require(f.tell()==end,'strL boundary mismatch')

class HashWriter:
    def __init__(self,fp):self.fp=fp;self.hash=hashlib.sha256()
    def write(self,data):
        self.fp.write(data);self.hash.update(data)
    def tell(self):return self.fp.tell()

def build():
    require(not (OUT/'binary_built.json').exists(),'Completed append build already exists')
    spec=json.loads((OUT/'append_inputs_verified.json').read_text(encoding='utf-8'))
    meta_path=OUT/'append_metadata.dta';map_path=OUT/'source_firm_map.dta'
    source=read_layout(SOURCE);meta=read_layout(meta_path);mapping=read_layout(map_path)
    require(source['n']==spec['source_rows'] and meta['n']==spec['firms'],'Append input counts')
    require(mapping['n']==source['n'],'Missing source mapping rows')
    require(sha(meta_path)==spec['metadata_sha256'] and sha(map_path)==spec['row_map_sha256'],
        'Append input hashes changed')
    mi=np.memmap(map_path,dtype=mapping['dtype'],mode='r',offset=mapping['start'],shape=mapping['n'])
    md=np.memmap(meta_path,dtype=meta['dtype'],mode='r',offset=meta['start'],shape=meta['n'])
    require(np.array_equal(mi['card_source_row'],np.arange(1,source['n']+1)),'Source row-map order')
    require(np.array_equal(md['card_firm_id'],np.arange(1,meta['n']+1)),'GY metadata order')
    require(np.all(md['card_source_row']==0),'Source row placeholder differs')
    require(np.all((mi['card_firm_id']>=1)&(mi['card_firm_id']<=meta['n'])),'Firm map bounds')
    before={str(p):stamp(p) for p in [SOURCE,meta_path,map_path]}
    header,offsets=make_append_header(source,meta);partial=TARGET.with_suffix('.partial.dta')
    require(not TARGET.exists() and not partial.exists(),'Existing enriched output needs inspection')
    with partial.open('xb'):pass
    subprocess.run(['compact.exe','/C','/Q',str(partial.resolve())],check=True,capture_output=True)
    source_hash=hashlib.sha256();long_fields=[v for v,t in zip(meta['names'],meta['types']) if t==32768]
    long_positions=[meta['names'].index(v)+source['k']+1 for v in long_fields]
    pointer_map={}
    with SOURCE.open('rb') as src,partial.open('r+b') as fp:
        writer=HashWriter(fp);writer.write(header);source_hash.update(src.read(source['start']))
        for lo in range(0,source['n'],8192):
            n=min(8192,source['n']-lo);raw=src.read(n*source['width'])
            require(len(raw)==n*source['width'],'Short original source row read');source_hash.update(raw)
            extra=md[mi['card_firm_id'][lo:lo+n].astype('int64')-1].copy()
            extra['card_source_row']=np.arange(lo+1,lo+n+1)
            if long_fields:
                # The metadata is in GY order; source rows are not. Rebase each
                # shared object at its first actual cell, forbidding forward refs.
                flat=np.column_stack([extra[name] for name in long_fields]).ravel()
                unique,first=np.unique(flat,return_index=True)
                translated=np.zeros(len(unique),dtype='uint64')
                for j,(old,at) in enumerate(zip(unique,first)):
                    old=int(old)
                    if old:
                        require(1<=old%65536<=meta['k'],'Bad auxiliary strL reference')
                        if old not in pointer_map:
                            row=lo+int(at)//len(long_fields)+1
                            column=long_positions[int(at)%len(long_fields)]
                            pointer_map[old]=(row<<16)|column
                        translated[j]=pointer_map[old]
                rebased=translated[np.searchsorted(unique,flat)].reshape(n,len(long_fields))
                for j,name in enumerate(long_fields):extra[name]=rebased[:,j]
            left=np.frombuffer(raw,dtype='u1').reshape(n,source['width'])
            right=np.frombuffer(extra.tobytes(),dtype='u1').reshape(n,meta['width'])
            writer.write(np.concatenate([left,right],axis=1).tobytes())
            if lo==0 or lo//8192%64==0:print(f'Appended registry fields through {lo+n:,}/{source["n"]:,}',flush=True)
        tag=src.read(14);require(tag==b'</data><strls>','Source footer start changed')
        source_hash.update(tag);writer.write(tag)
        remaining=source['strls_length']
        while remaining:
            block=src.read(min(remaining,8<<20));require(block,'Truncated source strL section')
            source_hash.update(block);remaining-=len(block)
        closing=src.read(8);require(closing==b'</strls>','Source strL closing changed');source_hash.update(closing)
        shifted=[]
        for v,o,kind,payload in iter_gso(meta_path,meta):
            old=(o<<16)|v;require(old in pointer_map,'Unused auxiliary long-string object')
            new=pointer_map[old];shifted.append((new%65536,new>>16,kind,payload))
        require(len(shifted)==len(pointer_map),'Missing auxiliary long-string object')
        shifted.sort(key=lambda x:(x[1],x[0]))
        # Stata118 section 5.11.2: objects must follow data order (observation,
        # then variable), including objects shared by different cells/columns.
        for v,o,kind,payload in heapq.merge(iter_gso(SOURCE,source),shifted,key=lambda x:(x[1],x[0])):
            require(v<=source['k']+meta['k'],'strL variable outside schema')
            writer.write(struct.pack('<3sIQBI',b'GSO',v,o,kind,len(payload)));writer.write(payload)
        writer.write(closing)
        tail=source['offsets'][13]-src.tell();stream_copy(src,writer,tail,source_hash)
        require(writer.tell()==offsets[13],'Enriched file/map size mismatch')
        output_sha=writer.hash.hexdigest()
    require(source_hash.hexdigest()==spec['source_sha256'],'Original source SHA changed')
    require(all(stamp(p)==v for p,v in before.items()),'Append input changed during writing')
    result=dict(passed=True,source_sha256=source_hash.hexdigest(),
      source_rows=source['n'],source_variables=source['k'],added_variables=meta['k'],
      source_characteristics_bytes=len(source['sections']['characteristics']),
      original_strl_variables=sum(t==32768 for t in source['types']),
      output_sha256=output_sha,staging=str(partial),final=str(TARGET),
      source_stamps=before,code_sha256=sha(__file__))
    (OUT/'binary_built.json').write_bytes((json.dumps(result,indent=2)+'\n').encode())
    print('Lossless registry append build complete.',flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['inspect','build'])
    p.add_argument('--workdir');a=p.parse_args()
    if a.workdir:
        candidate=Path(a.workdir).resolve();base=OUT.resolve()
        require(candidate==base or candidate.is_relative_to(base),'Work directory escaped new release')
        OUT=candidate
    if a.mode=='build':build()
    else:
        z=read_layout(SOURCE)
        print(json.dumps({k:z[k] for k in ['n','k','width','strls_length','labels_length']},indent=2))
