"""Build a reversible full-variable ASIF panel from approved record decisions.

Only authorized ID/code fields change. All other bytes, including every financial
field, are compared on readback. Set-aside and unresolved rows retain raw IDs.
"""
from pathlib import Path
import hashlib
import importlib.util
import json
import numpy as np

ROOT = Path('output/asif_identity_manual_20261103')
HELPER = Path('scripts/asif_main_dedup_partition.py')
spec_module = importlib.util.spec_from_file_location('layout', HELPER)
layout = importlib.util.module_from_spec(spec_module)
spec_module.loader.exec_module(layout)
CHUNK = 8192


def main():
    """Partition both source files and verify every output byte against its source."""
    spec_path = ROOT / 'build_spec.json'
    spec_hash = layout.sha(spec_path)
    code_hash, helper_hash = layout.sha(__file__), layout.sha(HELPER)
    spec = json.loads(spec_path.read_text(encoding='utf-8'))
    paths = [Path(spec['main_path']), Path(spec['sz3_path'])]
    before = [(p.stat().st_size, p.stat().st_mtime_ns) for p in paths]
    infos = [layout.header_info(p) for p in paths]
    info = infos[0]
    assert info['k'] == 200
    assert all(v['names'] == info['names'] and v['types'] == info['types'] for v in infos)
    masks = [np.fromfile(ROOT / p, dtype='u1') for p in ('main_actions.bin', 'sz3_actions.bin')]
    assert all(len(m) == v['n'] and np.isin(m, [1, 2, 3]).all() for m, v in zip(masks, infos))
    mask_hashes = {p: layout.sha(ROOT / p) for p in ('main_actions.bin', 'sz3_actions.bin')}
    counts = {r['action']: r['rows'] for r in spec['counts']}
    names = {1: 'main', 2: 'set_aside', 3: 'unresolved'}
    outputs = {
        1: ROOT / 'ASIF1998_2013_main.dta',
        2: ROOT / 'ASIF_manual_set_aside.dta',
        3: ROOT / 'SZ3_unresolved.dta',
    }
    assert all(sum(int((m == key).sum()) for m in masks) == counts[name] for key, name in names.items())
    partials = {key: p.with_suffix('.partial.dta') for key, p in outputs.items()}
    assert not any(p.exists() for p in [*outputs.values(), *partials.values()])
    offsets, at = [], 0
    for t in info['types']:
        offsets.append(at)
        at += t if t <= 2045 else 4
    id_col = info['names'].index('企业匹配唯一标识码')
    org_col = info['names'].index('组织机构代码')
    changes = [{}, {}]
    for row in spec['modifications']:
        segment = int(row['is_sz3'])
        pos = int(row['partition_row']) - 1
        assert pos not in changes[segment] and masks[segment][pos] == 1
        changes[segment][pos] = row

    def patch(data, segment, start):
        """Change only explicitly listed fixed-width identity cells."""
        a = np.frombuffer(data, dtype=np.uint8).reshape(-1, info['width']).copy()
        for local in range(len(a)):
            row = changes[segment].get(start + local)
            if row is None:
                continue
            old_id = bytes(a[local, offsets[id_col]:offsets[id_col]+info['types'][id_col]])
            assert old_id.split(b'\0', 1)[0].decode('utf-8').rstrip(' ') == row['old_id']
            for col, val in ((id_col, row['new_id']), (org_col, row['new_org'])):
                if not val or (col == id_col and val == row['old_id']):
                    continue
                encoded = val.encode('utf-8')
                width = info['types'][col]
                assert 0 < len(encoded) <= width <= 2045
                a[local, offsets[col]:offsets[col]+width] = np.frombuffer(encoded.ljust(width, b'\0'), dtype='u1')
        return a

    headers = {key: layout.output_header(info, counts[name]) for key, name in names.items()}
    writers = {key: p.open('wb') for key, p in partials.items()}
    source_hashes = []
    try:
        for key, out in writers.items():
            out.write(headers[key][0])
        for segment, (path, si, mask) in enumerate(zip(paths, infos, masks)):
            source_hash = hashlib.sha256()
            with path.open('rb') as src:
                prefix = src.read(si['start'])
                assert prefix == si['prefix']
                source_hash.update(prefix)
                for start in range(0, si['n'], CHUNK):
                    n = min(CHUNK, si['n']-start)
                    raw = src.read(n*si['width'])
                    assert len(raw) == n*si['width']
                    source_hash.update(raw)
                    a = patch(raw, segment, start)
                    flags = mask[start:start+n]
                    for key, out in writers.items():
                        out.write(a[flags == key].tobytes())
                    if start % (CHUNK*100) == 0:
                        print(f'Built segment {segment}: {start+n:,}/{si["n"]:,}', flush=True)
                tail = src.read()
                assert tail == si['footer']
                source_hash.update(tail)
            source_hashes.append(source_hash.hexdigest())
        for out in writers.values():
            out.write(info['footer'])
    finally:
        for out in writers.values():
            out.close()
    assert source_hashes == [spec['main_sha256'], spec['sz3_sha256']]

    readers = {key: p.open('rb') for key, p in partials.items()}
    output_hashes = {key: hashlib.sha256() for key in readers}
    try:
        for key, reader in readers.items():
            prefix = reader.read(info['start'])
            assert prefix == headers[key][0]
            output_hashes[key].update(prefix)
        for segment, (path, si, mask) in enumerate(zip(paths, infos, masks)):
            with path.open('rb') as src:
                src.seek(si['start'])
                for start in range(0, si['n'], CHUNK):
                    n = min(CHUNK, si['n']-start)
                    raw = src.read(n*si['width'])
                    a = patch(raw, segment, start)
                    flags = mask[start:start+n]
                    for key, reader in readers.items():
                        expected = a[flags == key].tobytes()
                        actual = reader.read(len(expected))
                        assert actual == expected, f'Unapproved cell change in segment {segment}, row {start}'
                        output_hashes[key].update(actual)
                    if start % (CHUNK*100) == 0:
                        print(f'Verified all cells segment {segment}: {start+n:,}/{si["n"]:,}', flush=True)
        for key, reader in readers.items():
            tail = reader.read()
            assert tail == info['footer']
            output_hashes[key].update(tail)
            assert partials[key].stat().st_size == headers[key][1]
            assert layout.header_info(partials[key])['n'] == counts[names[key]]
    finally:
        for reader in readers.values():
            reader.close()
    assert before == [(p.stat().st_size, p.stat().st_mtime_ns) for p in paths]
    assert spec_hash == layout.sha(spec_path) and code_hash == layout.sha(__file__)
    assert helper_hash == layout.sha(HELPER)
    assert mask_hashes == {p: layout.sha(ROOT / p) for p in mask_hashes}
    for key, p in partials.items():
        p.rename(outputs[key])
    result = dict(passed=True, counts=counts, columns=200, format=118,
                  all_output_bytes_verified=True, source_sha256=source_hashes,
                  code_sha256=code_hash, helper_sha256=helper_hash, spec_sha256=spec_hash,
                  masks_sha256=mask_hashes,
                  output_sha256={names[key]: h.hexdigest() for key, h in output_hashes.items()})
    (ROOT/'build_verified.json').write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('Full-panel build and cell preservation verified', counts, flush=True)


if __name__ == '__main__':
    main()
