"""Pure Stata118 layout utilities; no matching or identity inputs.
Exact accepted helper definitions copied with AST provenance.
"""

from pathlib import Path

import hashlib,struct

import numpy as np

TAGS=['variable_types','varnames','sortlist','formats','value_label_names',
      'variable_labels','characteristics']

NUMERIC={65526:('<f8',8),65527:('<f4',4),65528:('<i4',4),65529:('<i2',2),65530:('i1',1)}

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
