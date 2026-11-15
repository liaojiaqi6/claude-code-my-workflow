"""Losslessly consolidate the original ASIF append and accepted metadata.

Read/write Unicode Stata118 fixed-width columns; never decode financial strings.
All input bytes, authorized changes, and preferred rows are verified on readback.
"""
from pathlib import Path
from contextlib import ExitStack
import hashlib
import json
import struct
import sys
import numpy as np

ROOT = Path('output/asif_panel_final_20261103')
CHUNK = 8192
TAGS = ['variable_types', 'varnames', 'sortlist', 'formats',
        'value_label_names', 'variable_labels', 'characteristics']
NUMERIC = {65526: ('<f8', 8), 65527: ('<f4', 4), 65528: ('<i4', 4),
           65529: ('<i2', 2), 65530: ('i1', 1)}


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        for block in iter(lambda: f.read(8*1024*1024), b''):
            h.update(block)
    return h.hexdigest()


def read_layout(path):
    """Read and strictly validate fixed-width Stata118 descriptors and offsets."""
    path = Path(path)
    with path.open('rb') as f:
        first = f.read(4096)
        require(first.startswith(b'<stata_dta><header><release>118</release>'), 'Requires Stata118')
        require(b'<byteorder>LSF</byteorder>' in first[:100], 'Requires little-endian')
        map_at = first.index(b'<map>')
        offsets = list(struct.unpack_from('<14Q', first, map_at+5))
        require(offsets[0] == 0 and offsets[1] == map_at, 'Invalid map start')
        n = struct.unpack_from('<Q', first, first.index(b'<N>')+3)[0]
        k = struct.unpack_from('<H', first, first.index(b'<K>')+3)[0]
        start = offsets[9]+6
        f.seek(0)
        prefix = f.read(start)
        require(prefix[offsets[9]:] == b'<data>', 'Invalid data start')
        sections = {}
        for j, tag in enumerate(TAGS, 2):
            a, b = f'<{tag}>'.encode(), f'</{tag}>'.encode()
            segment = prefix[offsets[j]:offsets[j+1]]
            require(segment.startswith(a) and segment.endswith(b), f'Invalid {tag} section')
            sections[tag] = segment[len(a):-len(b)]
        require(sections['characteristics'] == b'', 'Nonempty characteristics need explicit preservation')
        types = struct.unpack(f'<{k}H', sections['variable_types'])
        for tag, size in [('varnames',129),('formats',57),('value_label_names',129),('variable_labels',321)]:
            require(len(sections[tag]) == k*size, f'Incorrect {tag} width')
        require(len(sections['sortlist']) == (k+1)*2, 'Incorrect sortlist width')
        names = [sections['varnames'][j*129:(j+1)*129].split(b'\0',1)[0].decode('utf-8') for j in range(k)]
        require(len(set(names)) == k, 'Duplicate variable names')
        fields, position = {}, 0
        dtype = []
        for name, t in zip(names, types):
            if 1 <= t <= 2045:
                fmt, width = f'S{t}', t
            else:
                require(t in NUMERIC, 'Unsupported storage type (including strL)')
                fmt, width = NUMERIC[t]
            fields[name] = (position, width, t)
            dtype.append((name, fmt))
            position += width
        end = start+n*position
        f.seek(end)
        footer = f.read()
        require(footer.startswith(b'</data><strls></strls><value_labels>'), 'Invalid/nonempty strL section')
        require(footer.endswith(b'</value_labels></stata_dta>'), 'Invalid footer')
        require(offsets[10] == end+7 and offsets[11] == end+22, 'Invalid footer map')
        require(offsets[12] == path.stat().st_size-12 and offsets[13] == path.stat().st_size, 'Invalid EOF map')
        require(np.dtype(dtype).itemsize == position, 'Numpy row width mismatch')
    return dict(n=n,k=k,start=start,width=position,fields=fields,names=names,types=types,
                dtype=np.dtype(dtype),prefix=prefix,footer=footer,sections=sections,
                header=prefix[:map_at],offsets=offsets)


def make_header(raw, meta, rows):
    """Metadata first, every original column next, then original org-code copy."""
    org_index = raw['names'].index('组织机构代码')
    k = meta['k']+raw['k']+1
    header = bytearray(meta['header'])
    struct.pack_into('<H',header,header.index(b'<K>')+3,k)
    struct.pack_into('<Q',header,header.index(b'<N>')+3,rows)
    offsets = [0,len(header)]
    result = header+bytearray(b'<map>'+bytes(14*8)+b'</map>')
    def fixed(text, width):
        data = text.encode('utf-8')
        require(len(data)<width, 'Descriptor too long')
        return data.ljust(width,b'\0')
    for tag in TAGS:
        offsets.append(len(result))
        if tag == 'sortlist':
            payload = bytes(2*(k+1))
        elif tag == 'characteristics':
            payload = b''
        else:
            size = {'variable_types':2,'varnames':129,'formats':57,
                    'value_label_names':129,'variable_labels':321}[tag]
            extra = raw['sections'][tag][org_index*size:(org_index+1)*size]
            if tag == 'varnames':
                extra = fixed('org_code_original',size)
            elif tag == 'variable_labels':
                extra = fixed('Original source organization code before manual corrections',size)
            elif tag == 'value_label_names':
                extra = bytes(size)
            payload = meta['sections'][tag]+raw['sections'][tag]+extra
        result += f'<{tag}>'.encode()+payload+f'</{tag}>'.encode()
    offsets.append(len(result))
    result += b'<data>'
    org_width = raw['fields']['组织机构代码'][1]
    width = meta['width']+raw['width']+org_width
    end = len(result)+rows*width
    footer = meta['footer']
    offsets += [end+7,end+22,end+len(footer)-12,end+len(footer)]
    require(len(offsets)==14, 'Map length')
    struct.pack_into('<14Q',result,offsets[1]+5,*offsets)
    return bytes(result),footer,width


def main():
    preview_only = '--preview-only' in sys.argv
    spec_path = ROOT/'build_spec.json'
    spec = json.loads(spec_path.read_text(encoding='utf-8'))
    source_paths = [Path(s['path']) for s in spec['sources']]
    metadata = Path(spec['metadata'])
    preferred = Path(spec['preferred']['path'])
    inputs = [Path(__file__),spec_path,metadata,Path(spec['preferred_mapping'])]
    hashes = {str(p):sha(p) for p in inputs}
    protected = [*source_paths,preferred,*inputs]
    before = [(p.stat().st_size,p.stat().st_mtime_ns) for p in protected]
    layouts = [read_layout(p) for p in source_paths]
    raw, meta, pref = layouts[0],read_layout(metadata),read_layout(preferred)
    require(all(x['names']==raw['names'] and x['types']==raw['types'] for x in layouts+[pref]), 'Source schemas differ')
    require(raw['k']==spec['original_columns']==200, 'Wrong source column count')
    require(sum(x['n'] for x in layouts)==meta['n']==spec['rows'], 'Source row coverage differs')
    require(pref['n']==spec['preferred_rows'], 'Preferred source count differs')
    require(not set(raw['names']).intersection(meta['names']), 'Metadata/source column collision')
    require(raw['footer']==b'</data><strls></strls><value_labels></value_labels></stata_dta>', 'Unexpected original labels')
    md = np.memmap(metadata,mode='r',offset=meta['start'],dtype=meta['dtype'],shape=(meta['n'],))
    mapping = np.fromfile(spec['preferred_mapping'],dtype='<i4')
    require(len(mapping)==meta['n'] and np.array_equal(mapping>0,md['analysis_keep']==1), 'Preferred map differs')
    require(np.array_equal(np.sort(mapping[mapping>0]),np.arange(1,pref['n']+1)), 'Preferred map coverage')
    require(np.array_equal(md['record_id'],np.arange(1,meta['n']+1)), 'Metadata original order changed')
    require(np.isin(md['is_sz3_original'],[0,1]).all(), 'Invalid SZ3 source mask')
    require(int(md['is_sz3_original'].sum())==layouts[1]['n'], 'SZ3 row count differs')
    require(np.array_equal(md['analysis_keep']==1,md['record_status']==1), 'Selection flag disagreement')
    require(np.array_equal(md['id_changed']==1,md['firm_id']!=md['firm_id_original']), 'ID change flag disagreement')
    require(np.array_equal(md['sz3_link_accepted']==1,md['matched_firm_id']!=b''), 'Accepted match disagreement')
    require(np.array_equal(md['firm_id'][md['sz3_link_accepted']==1],md['matched_firm_id'][md['sz3_link_accepted']==1]), 'Accepted canonical IDs differ')
    mods = {int(x['record_id']):x['new_org'].encode() for x in spec['org_modifications']}
    require(len(mods)==2 and set(md['record_id'][md['org_changed']==1])==set(mods), 'Org correction mismatch')
    id_at,id_width,_ = raw['fields']['企业匹配唯一标识码']
    org_at,org_width,_ = raw['fields']['组织机构代码']
    require(id_width==10 and org_width==10, 'Unexpected identity string widths')
    unchanged_columns = np.ones(raw['width'],dtype=bool)
    unchanged_columns[id_at:id_at+id_width] = False
    unchanged_columns[org_at:org_at+org_width] = False
    output = Path(spec['output'])
    if preview_only:
        target = ROOT/'format_preview.dta'
        require(not target.exists(), 'Preview exists')
        n = 32
        header,footer,width = make_header(raw,meta,n)
        with source_paths[0].open('rb') as src, metadata.open('rb') as metaf, target.open('wb') as dst:
            src.seek(raw['start']); metaf.seek(meta['start'])
            a=np.frombuffer(src.read(n*raw['width']),dtype='u1').reshape(n,raw['width'])
            b=np.frombuffer(metaf.read(n*meta['width']),dtype='u1').reshape(n,meta['width'])
            dst.write(header);dst.write(np.concatenate([b,a,a[:,org_at:org_at+org_width]],axis=1).tobytes());dst.write(footer)
        check=read_layout(target)
        require(check['n']==n and check['k']==222 and check['width']==width, 'Preview schema')
        print(f'Preview ready: {target}, {check["k"]} columns',flush=True)
        return

    partial=output.with_suffix('.partial.dta')
    require(not output.exists() and not partial.exists(), 'Output already exists')
    header,footer,width=make_header(raw,meta,meta['n'])
    source_hashes=[hashlib.sha256(),hashlib.sha256()]
    counts=[0,0]
    with ExitStack() as stack:
        sources=[stack.enter_context(p.open('rb')) for p in source_paths]
        mf=stack.enter_context(metadata.open('rb'));mf.seek(meta['start'])
        dst=stack.enter_context(partial.open('wb'));dst.write(header)
        for f,layout,h in zip(sources,layouts,source_hashes):
            b=f.read(layout['start']);require(b==layout['prefix'],'Source header changed');h.update(b)
        for start in range(0,meta['n'],CHUNK):
            n=min(CHUNK,meta['n']-start);m=md[start:start+n]
            a=np.empty((n,raw['width']),dtype='u1')
            for j in range(2):
                mask=m['is_sz3_original']==j;c=int(mask.sum())
                data=sources[j].read(c*raw['width']);require(len(data)==c*raw['width'],'Short source read')
                source_hashes[j].update(data);counts[j]+=c
                a[mask]=np.frombuffer(data,dtype='u1').reshape(c,raw['width'])
            original_org=a[:,org_at:org_at+org_width].copy()
            original_id=np.ascontiguousarray(a[:,id_at:id_at+id_width]).view(f'S{id_width}').ravel()
            require(np.array_equal(original_id,m['firm_id_original']), 'Original ID differs from metadata')
            changed=m['id_changed']==1
            a[changed,id_at:id_at+id_width]=m['firm_id'][changed].astype(f'S{id_width}').view('u1').reshape(-1,id_width)
            for pos in np.flatnonzero(m['org_changed']==1):
                a[pos,org_at:org_at+org_width]=np.frombuffer(mods[int(m['record_id'][pos])].ljust(org_width,b'\0'),dtype='u1')
            mb=mf.read(n*meta['width']);require(len(mb)==n*meta['width'],'Short metadata read')
            result=np.concatenate([np.frombuffer(mb,dtype='u1').reshape(n,meta['width']),a,original_org],axis=1)
            require(result.shape==(n,width),'Output row width')
            dst.write(result.tobytes())
            if start%(CHUNK*100)==0:print(f'Built {start+n:,}/{meta["n"]:,} original rows',flush=True)
        for f,layout,h in zip(sources,layouts,source_hashes):
            tail=f.read();require(tail==layout['footer'],'Source footer differs');h.update(tail)
        require(mf.read()==meta['footer'],'Metadata footer changed')
        dst.write(footer)
    require(counts==[x['n'] for x in layouts], 'Source consumption differs')
    require([h.hexdigest() for h in source_hashes]==[s['sha256'] for s in spec['sources']], 'Original source SHA256 differs')
    actual=read_layout(partial)
    require(actual['n']==meta['n'] and actual['k']==222 and actual['width']==width,'Final schema differs')
    require(actual['names']==meta['names']+raw['names']+['org_code_original'],'Final variable order differs')
    # Independent readback: original bytes, raw org backup, metadata and current
    # preferred rows are all checked, rather than trusting bytes sent to write().
    pref_data=np.memmap(preferred,mode='r',dtype='u1',offset=pref['start'],shape=(pref['n'],pref['width']))
    output_hash=hashlib.sha256();preferred_checked=0
    with ExitStack() as stack:
        sources=[stack.enter_context(p.open('rb')) for p in source_paths]
        for f,layout in zip(sources,layouts):f.seek(layout['start'])
        mf=stack.enter_context(metadata.open('rb'));mf.seek(meta['start'])
        dst=stack.enter_context(partial.open('rb'));b=dst.read(len(header))
        require(b==header,'Final header differs');output_hash.update(b)
        for start in range(0,meta['n'],CHUNK):
            n=min(CHUNK,meta['n']-start);m=md[start:start+n]
            data=dst.read(n*width);require(len(data)==n*width,'Short final read');output_hash.update(data)
            a=np.frombuffer(data,dtype='u1').reshape(n,width)
            original=np.empty((n,raw['width']),dtype='u1')
            for j in range(2):
                mask=m['is_sz3_original']==j;c=int(mask.sum())
                original[mask]=np.frombuffer(sources[j].read(c*raw['width']),dtype='u1').reshape(c,raw['width'])
            final_raw=a[:,meta['width']:meta['width']+raw['width']]
            require(np.array_equal(final_raw[:,unchanged_columns],original[:,unchanged_columns]),'Unapproved original field changed')
            require(np.array_equal(a[:,-org_width:],original[:,org_at:org_at+org_width]),'Original org backup differs')
            require(np.array_equal(a[:,:meta['width']],np.frombuffer(mf.read(n*meta['width']),dtype='u1').reshape(n,meta['width'])),'Metadata bytes differ')
            require(np.array_equal(np.ascontiguousarray(final_raw[:,id_at:id_at+id_width]).view(f'S{id_width}').ravel(),m['firm_id']),'Canonical source ID differs')
            keep_org=m['org_changed']==0
            require(np.array_equal(final_raw[keep_org,org_at:org_at+org_width],original[keep_org,org_at:org_at+org_width]),'Unapproved org changed')
            for pos in np.flatnonzero(~keep_org):
                require(bytes(final_raw[pos,org_at:org_at+org_width])==mods[int(m['record_id'][pos])].ljust(org_width,b'\0'),'Org replacement differs')
            keep=mapping[start:start+n]>0
            require(np.array_equal(final_raw[keep],pref_data[mapping[start:start+n][keep]-1]),'Preferred source row bytes differ')
            preferred_checked+=int(keep.sum())
            if start%(CHUNK*100)==0:print(f'Verified all fields {start+n:,}/{meta["n"]:,}',flush=True)
        tail=dst.read();require(tail==footer,'Final footer differs');output_hash.update(tail)
        require(mf.read()==meta['footer'],'Metadata readback footer differs')
        for f,layout in zip(sources,layouts):require(f.read()==layout['footer'],'Original readback footer differs')
    require(preferred_checked==pref['n'],'Preferred coverage differs')
    require(sha(preferred)==spec['preferred']['sha256'],'Preferred release SHA256 differs')
    require(before==[(p.stat().st_size,p.stat().st_mtime_ns) for p in protected],'Inputs changed during build')
    require(hashes=={str(p):sha(p) for p in inputs},'Build inputs or code changed')
    del pref_data,md
    partial.rename(output)
    result=dict(passed=True,rows=actual['n'],columns=actual['k'],row_width=width,
                preferred_rows_verified=preferred_checked,all_original_field_bytes_checked=True,
                output=str(output),output_sha256=output_hash.hexdigest(),output_size=output.stat().st_size,
                input_sha256=hashes,source_sha256=[h.hexdigest() for h in source_hashes],
                preferred_sha256=spec['preferred']['sha256'],inputs_unchanged=True)
    (ROOT/'build_verified.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print(f'Final consolidated file verified: {actual["n"]:,} rows, {actual["k"]} variables',flush=True)


if __name__=='__main__':
    main()
