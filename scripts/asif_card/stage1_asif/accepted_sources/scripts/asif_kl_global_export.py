"""Lossless separate full/analysis exports for the global-stage KL rematch.

Only named matching/history metadata are replaced. Every original business byte
is checked unchanged; old KL IDs are appended solely as reference. No current
dataset or pointer is replaced. Run build, verify, then publish after native QA.
"""
from pathlib import Path
from contextlib import ExitStack
import ctypes
import hashlib
import json
import re
import struct
import subprocess
import sys

import numpy as np
from asif_panel_final_build import read_layout, require, sha, TAGS

OUT = Path('output/asif_KL_global_priority_20261107')
SPEC = OUT/'export_spec.json'
CHUNK = 8192
CODE = [Path(__file__), Path('scripts/asif_panel_final_build.py')]


def stamp(path):
    st = Path(path).stat()
    return dict(size=st.st_size, mtime_ns=str(st.st_mtime_ns), inode=str(st.st_ino))


def digest_md5(path):
    h = hashlib.md5()
    with Path(path).open('rb') as f:
        for block in iter(lambda: f.read(8 << 20), b''):
            h.update(block)
    return h.hexdigest()


def load():
    spec = json.loads(SPEC.read_text(encoding='utf-8'))
    source = read_layout(spec['source'])
    meta = read_layout(spec['metadata'])
    require(source['n'] == meta['n'] == spec['source_rows'], 'Row alignment changed')
    require(source['k'] == 218, 'Unexpected original full-panel schema')
    require(digest_md5(spec['metadata']) == spec['metadata_md5'], 'Metadata hash differs')
    md = np.memmap(spec['metadata'], dtype=meta['dtype'], mode='r',
                   offset=meta['start'], shape=(meta['n'],))
    require(np.array_equal(md['record_id'], np.arange(1, meta['n']+1)), 'Metadata row order')
    require(np.isin(md['duplicate_only_keep'], [0, 1]).all(), 'Invalid analysis flag')
    require(int(md['duplicate_only_keep'].sum()) == spec['analysis_rows'], 'Analysis count')
    targets = [Path(spec['full']), Path(spec['analysis'])]
    for target in targets:
        require(target.resolve().is_relative_to(Path.cwd().resolve()), 'Output outside workspace')
        require(target.resolve() != Path(spec['source']).resolve(), 'Cannot replace source')
    partial = [p.with_suffix('.partial.dta') for p in targets]
    return spec, source, meta, md, targets, partial


def make_header(source, meta, rows, spec):
    """Retain source descriptors, replace authorized labels, append reference flags."""
    extra = spec['appended_fields']
    k = source['k'] + len(extra)
    header = bytearray(source['header'])
    struct.pack_into('<H', header, header.index(b'<K>')+3, k)
    struct.pack_into('<Q', header, header.index(b'<N>')+3, rows)
    offsets = [0, len(header)]
    result = header + bytearray(b'<map>'+bytes(112)+b'</map>')
    for tag in TAGS:
        offsets.append(len(result))
        if tag == 'sortlist':
            payload = bytes((k+1)*2)
        elif tag == 'characteristics':
            payload = b''
        else:
            size = dict(variable_types=2, varnames=129, formats=57,
                        value_label_names=129, variable_labels=321)[tag]
            payload = bytearray(source['sections'][tag])
            if tag == 'variable_labels':
                for name in spec['updated_fields']:
                    i, j = source['names'].index(name), meta['names'].index(name)
                    payload[i*size:(i+1)*size] = meta['sections'][tag][j*size:(j+1)*size]
            payload += b''.join(meta['sections'][tag][meta['names'].index(name)*size:
                            (meta['names'].index(name)+1)*size] for name in extra)
        result += f'<{tag}>'.encode()+payload+f'</{tag}>'.encode()
    offsets.append(len(result)); result += b'<data>'
    width = source['width'] + sum(meta['fields'][n][1] for n in extra)
    footer = source['footer']
    end = len(result) + rows*width
    offsets += [end+7, end+22, end+len(footer)-12, end+len(footer)]
    struct.pack_into('<14Q', result, offsets[1]+5, *offsets)
    return bytes(result), footer, width


def assemble(raw, current, source, meta, spec, analysis):
    changed = raw.copy()
    for name in spec['updated_fields']:
        donor = 'analysis_'+name if analysis and name in ('history_n','first_year','last_year') else name
        changed[name] = current[donor]
    extra_type = np.dtype([(n, meta['dtype'].fields[n][0]) for n in spec['appended_fields']])
    extra = np.empty(len(raw), dtype=extra_type)
    for name in spec['appended_fields']:
        extra[name] = current[name]
    if not analysis:
        extra['link_witness_dropped'] = 0
    return np.concatenate([
        np.frombuffer(changed.tobytes(), dtype='u1').reshape(len(raw), source['width']),
        np.frombuffer(extra.tobytes(), dtype='u1').reshape(len(raw), extra_type.itemsize)
    ], axis=1).tobytes()


def build():
    spec, source, meta, md, targets, partial = load()
    require(all(not p.exists() for p in targets+partial), 'Inspect existing export before reuse')
    require(not (OUT/'build_verified.json').exists(), 'Build already exists')
    protected = [Path(spec['source']), Path('Data/ASIF1998_2013_KL_analysis.dta'),
                 Path('Data/MAIN_ANALYSIS_DATA.txt'), Path('Data/CURRENT_ASIF_CARD_LINKAGE.txt')]
    protected_stamps = {str(p): stamp(p) for p in protected}
    inputs = {str(p): sha(p) for p in CODE+[SPEC, Path(spec['metadata'])]}
    headers = [make_header(source, meta, n, spec) for n in
               [spec['source_rows'], spec['analysis_rows']]]
    for path in partial:
        with path.open('xb'):
            pass
        subprocess.run(['compact.exe','/C','/Q',str(path.resolve())], check=True, capture_output=True)
        attrs = ctypes.windll.kernel32.GetFileAttributesW(str(path.resolve()))
        require(attrs != -1 and attrs & 0x800, 'NTFS compression was not enabled')
    counts = [0, 0]; source_hash = hashlib.sha256()
    with ExitStack() as stack:
        inp = stack.enter_context(Path(spec['source']).open('rb'))
        source_hash.update(inp.read(source['start']))
        streams = [stack.enter_context(p.open('r+b')) for p in partial]
        for f, h in zip(streams, headers):
            f.write(h[0])
        for lo in range(0, source['n'], CHUNK):
            n = min(CHUNK, source['n']-lo)
            payload = inp.read(n*source['width']); source_hash.update(payload)
            require(len(payload) == n*source['width'], 'Short source read')
            raw = np.frombuffer(payload, dtype=source['dtype']); cur = md[lo:lo+n]
            require(np.array_equal(raw['record_id'], cur['record_id']), 'Row identity mismatch')
            require(np.array_equal(raw['kl_firm_id'], cur['old_kl_firm_id']), 'Old-ID crosswalk differs')
            require(np.array_equal(raw['duplicate_review'] == 0, cur['duplicate_only_keep'] == 1),
                    'Selected duplicate-only sample changed')
            keep = cur['duplicate_only_keep'] == 1
            streams[0].write(assemble(raw, cur, source, meta, spec, False))
            streams[1].write(assemble(raw[keep], cur[keep], source, meta, spec, True))
            counts[0] += n; counts[1] += int(keep.sum())
            if lo == 0 or (lo//CHUNK) % 64 == 0:
                print(f'Exported {lo+n:,}/{source["n"]:,} source rows', flush=True)
        footer = inp.read(); source_hash.update(footer)
        require(footer == source['footer'], 'Original footer changed')
        for f, h in zip(streams, headers):
            f.write(h[1])
    require(counts == [spec['source_rows'], spec['analysis_rows']], 'Output row count')
    require(source_hash.hexdigest() == spec['source_sha256'], 'Original source checksum')
    require(protected_stamps == {str(p): stamp(p) for p in protected}, 'Protected input changed')
    require(inputs == {p: sha(p) for p in inputs}, 'Export code/input changed')
    result = dict(passed=True, input_sha256=inputs, protected_stamps=protected_stamps,
                  source_sha256=source_hash.hexdigest(), rows=counts,
                  staging=[str(p) for p in partial], targets=[str(p) for p in targets])
    (OUT/'build_verified.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('New panel exports staged; exhaustive readback required.', flush=True)


def verify():
    spec, source, meta, md, targets, partial = load()
    built = json.loads((OUT/'build_verified.json').read_text())
    require(built['input_sha256'] == {p: sha(p) for p in built['input_sha256']}, 'Build inputs changed')
    layouts = [read_layout(p) for p in partial]
    expected_rows = [spec['source_rows'], spec['analysis_rows']]
    thin = [dict(id=np.empty(n, dtype=np.int32), year=np.empty(n, dtype=np.int32),
                 history_n=np.empty(n, dtype=np.int32), first_year=np.empty(n, dtype=np.int32),
                 last_year=np.empty(n, dtype=np.int32)) for n in expected_rows]
    for lay in layouts:
        require(lay['names'][:source['k']] == source['names'], 'Source column names changed')
        require(lay['types'][:source['k']] == source['types'], 'Source storage types changed')
        require(lay['names'][source['k']:] == spec['appended_fields'], 'Appended schema')
        for tag, size in [('variable_labels',321),('formats',57),('value_label_names',129)]:
            require(lay['sections'][tag][17*size:source['k']*size] ==
                    source['sections'][tag][17*size:], 'Original business descriptors changed')
    cursors = [0,0]; hashes = [hashlib.sha256(),hashlib.sha256()]; source_hash = hashlib.sha256()
    with ExitStack() as stack:
        inp = stack.enter_context(Path(spec['source']).open('rb'))
        source_hash.update(inp.read(source['start']))
        streams = [stack.enter_context(p.open('rb')) for p in partial]
        for j,(f,lay,h) in enumerate(zip(streams,layouts,hashes)):
            prefix = f.read(lay['start']); h.update(prefix)
            require(prefix == make_header(source,meta,expected_rows[j],spec)[0], 'Header mismatch')
        for lo in range(0,source['n'],CHUNK):
            n = min(CHUNK,source['n']-lo)
            payload = inp.read(n*source['width']); source_hash.update(payload)
            original = np.frombuffer(payload,dtype=source['dtype']); cur = md[lo:lo+n]
            masks = [np.ones(n,dtype=bool), cur['duplicate_only_keep']==1]
            for j,(f,lay,mask) in enumerate(zip(streams,layouts,masks)):
                raw = original[mask]; cm = cur[mask]
                block = f.read(len(raw)*lay['width']); hashes[j].update(block)
                actual = np.frombuffer(block,dtype=lay['dtype'])
                require(len(actual)==len(raw),'Short output read')
                # Independently restore only authorized metadata; all other bytes must agree.
                restored = np.frombuffer(block,dtype='u1').reshape(len(raw),lay['width'])[:, :source['width']].copy()
                rv = restored.view(source['dtype']).reshape(-1)
                for name in spec['updated_fields']:
                    donor = 'analysis_'+name if j==1 and name in ('history_n','first_year','last_year') else name
                    require(np.array_equal(actual[name],cm[donor]),'Updated metadata differs: '+name)
                    rv[name] = raw[name]
                require(restored.tobytes()==raw.tobytes(),'Original business/source fields changed')
                for name in spec['appended_fields']:
                    want = np.zeros(len(raw),dtype=np.int32) if j==0 and name=='link_witness_dropped' else cm[name]
                    require(np.array_equal(actual[name],want),'Appended metadata differs: '+name)
                require(np.array_equal(actual['old_kl_firm_id'],raw['kl_firm_id']),'Old ID not preserved')
                if j==1: require(np.all(actual['duplicate_review']==0),'Analysis selection differs')
                pos = slice(cursors[j],cursors[j]+len(raw))
                thin[j]['id'][pos]=actual['kl_firm_id']; thin[j]['year'][pos]=actual['year']
                for name in ('history_n','first_year','last_year'): thin[j][name][pos]=actual[name]
                cursors[j]+=len(raw)
            if lo==0 or (lo//CHUNK)%96==0:
                print(f'Verified every source field through row {lo+n:,}',flush=True)
        tail=inp.read();source_hash.update(tail);require(tail==source['footer'],'Source footer differs')
        for f,lay,h in zip(streams,layouts,hashes):
            tail=f.read();h.update(tail);require(tail==lay['footer'],'Output footer differs')
    require(cursors==expected_rows,'Incomplete output partition')
    for j,z in enumerate(thin):
        ids=z['id']; yy=z['year']; maxid=int(ids.max())
        count=np.bincount(ids,minlength=maxid+1)
        first=np.full(maxid+1,32767,dtype=np.int32);last=np.zeros(maxid+1,dtype=np.int32)
        np.minimum.at(first,ids,yy);np.maximum.at(last,ids,yy)
        require(np.unique(ids.astype(np.int64)*10000+yy).size==len(ids),'Duplicate new firm-year')
        require(np.array_equal(z['history_n'],count[ids]),'History count wrong')
        require(np.array_equal(z['first_year'],first[ids]),'First year wrong')
        require(np.array_equal(z['last_year'],last[ids]),'Last year wrong')
        require(np.count_nonzero(count)==spec['full_ids' if j==0 else 'analysis_ids'],'History count differs')
    require(source_hash.hexdigest()==spec['source_sha256'],'Source changed during verification')
    require(built['protected_stamps']=={p:stamp(p) for p in built['protected_stamps']},'Protected file changed')
    require(built['input_sha256']=={p:sha(p) for p in built['input_sha256']},'Code/input changed')
    result=dict(passed=True, all_original_rows_verified=source['n'],
                business_bytes_unchanged=True, matching_metadata_updated=True,
                source_sha256=source_hash.hexdigest(), outputs=[dict(staging=str(p),final=str(t),
                    rows=l['n'],columns=l['k'],sha256=h.hexdigest())
                    for p,t,l,h in zip(partial,targets,layouts,hashes)])
    (OUT/'export_verified.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print('Full business-byte readback, new history summaries and firm-year checks passed.',flush=True)


def publish():
    spec,source,meta,md,targets,partial=load()
    verified=json.loads((OUT/'export_verified.json').read_text())
    require(verified['passed'],'Export not verified')
    independent=json.loads((OUT/'independent_graph_verified.json').read_text())
    require(independent['passed'],'Independent graph checks missing')
    require(independent['input_sha256']=={p:digest for p,digest in independent['input_sha256'].items()
            if sha(p)==digest},'Independent graph evidence changed')
    review=Path('quality_reports/2026-11-07_KL_global_priority_review.md')
    scores=re.findall(r'([0-9]+)/100',review.read_text(encoding='utf-8'))
    require(scores and int(scores[0])>=80,'Review quality gate not met')
    native_path=OUT/'stata_verify.log'
    native=native_path.read_text(encoding='utf-8',errors='replace')
    require('ALL GLOBAL PRIORITY PANEL CHECKS PASSED' in native,'Native checks missing')
    require(native_path.stat().st_mtime_ns>=max(p.stat().st_mtime_ns for p in
            partial+[Path('scripts/Stata/kl_global_priority/00_master.do')]),'Stale native check log')
    require(all(not t.exists() for t in targets),'Final dataset already exists')
    for p,item in zip(partial,verified['outputs']):
        require(sha(p)==item['sha256'],'Staged data changed after verification')
    for p,t in zip(partial,targets):
        p.replace(t)
    result=dict(passed=True,outputs=verified['outputs'],pointers_updated=False,
                old_datasets_preserved=True)
    (OUT/'published.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
    print('Separate dated datasets published; current pointers and earlier results unchanged.',flush=True)


if __name__=='__main__':
    require(len(sys.argv)==2 and sys.argv[1] in ('build','verify','publish'),
            'Use build, verify or publish')
    {'build':build,'verify':verify,'publish':publish}[sys.argv[1]]()
