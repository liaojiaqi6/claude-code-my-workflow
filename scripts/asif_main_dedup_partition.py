"""Partition the sealed full ASIF main file by verified row decisions.

No decoded values or firm IDs change. Header-derived field widths are checked;
every original row byte is reconstructed from the two outputs on readback.
"""
from pathlib import Path
import hashlib
import json
import struct
import numpy as np

ROOT = Path("output/asif_main_dedup_20261101")
SPEC = ROOT / "partition_spec.json"
CHUNK = 8192

def sha(path):
    h=hashlib.sha256()
    with Path(path).open("rb") as f:
        for block in iter(lambda:f.read(8*1024*1024),b""): h.update(block)
    return h.hexdigest()

def require(ok, message):
    if not ok: raise RuntimeError(message)

def header_info(path):
    with Path(path).open("rb") as f:
        first=f.read(4096)
        require(first.startswith(b"<stata_dta><header><release>118</release>"),"Expected Stata118")
        require(b"<byteorder>LSF</byteorder>" in first[:100],"Expected little-endian")
        map_at=first.index(b"<map>")+5
        offsets=list(struct.unpack_from("<14Q",first,map_at))
        n_at=first.index(b"<N>")+3; k_at=first.index(b"<K>")+3
        n=struct.unpack_from("<Q",first,n_at)[0]; k=struct.unpack_from("<H",first,k_at)[0]
        start=offsets[9]+6
        f.seek(0); prefix=f.read(start)
        require(prefix[offsets[9]:]==b"<data>","Data map mismatch")
        ta=offsets[2]+16; na=offsets[3]+10
        require(prefix[offsets[2]:ta]==b"<variable_types>" and prefix[offsets[3]:na]==b"<varnames>","Schema tag mismatch")
        types=struct.unpack_from(f"<{k}H",prefix,ta)
        names=[prefix[na+i*129:na+(i+1)*129].split(b"\0",1)[0].decode("utf-8") for i in range(k)]
        require(len(set(names))==k,"Duplicate column names")
        width=0
        for name,t in zip(names,types):
            if 1<=t<=2045: width+=t
            else:
                require(name=="year" and t==65527,"Unsupported non-string storage")
                width+=4
        end=start+n*width
        f.seek(end); footer=f.read()
        require(footer==b"</data><strls></strls><value_labels></value_labels></stata_dta>","Footer mismatch")
        require(offsets[10:]==[end+7,end+22,end+51,end+63],"Map/end mismatch")
        require(offsets[13]==Path(path).stat().st_size,"File length mismatch")
    return dict(prefix=prefix,footer=footer,offsets=offsets,map_at=map_at,n_at=n_at,
                n=n,k=k,start=start,width=width,types=types,names=names)

def output_header(info, n):
    prefix=bytearray(info["prefix"]); offsets=info["offsets"][:]
    delta=(n-info["n"])*info["width"]
    offsets[10:]=[x+delta for x in offsets[10:]]
    struct.pack_into("<Q",prefix,info["n_at"],n)
    struct.pack_into("<14Q",prefix,info["map_at"],*offsets)
    at=offsets[4]+len(b"<sortlist>"); length=2*(info["k"]+1)
    require(prefix[offsets[4]:at]==b"<sortlist>" and prefix[at+length:at+length+11]==b"</sortlist>","Sortlist mismatch")
    prefix[at:at+length]=bytes(length)
    return bytes(prefix),offsets[13]

def main():
    code_hash=sha(__file__); spec_hash=sha(SPEC)
    spec=json.loads(SPEC.read_text(encoding="utf-8"))
    source=Path(spec["input_path"]); original_meta=(source.stat().st_size,source.stat().st_mtime_ns)
    info=header_info(source)
    require(info["n"]==spec["original_rows"] and info["k"]==spec["columns"]==200,"Input dimensions changed")
    mask_path=Path(spec["mask_path"]); mask_hash=sha(mask_path)
    rows=np.fromfile(mask_path,dtype="<i4")
    require(mask_path.stat().st_size==4*len(rows),"Truncated or extra bytes in row mask")
    require(len(rows)==spec["set_aside_rows"] and len(rows)>0,"Invalid set-aside count")
    require(np.all(rows>0) and np.all(rows<=info["n"]) and np.all(rows[1:]>rows[:-1]),"Invalid row positions")
    remove=np.zeros(info["n"],dtype=bool); remove[rows-1]=True
    expected=dict(main=int(spec["kept_rows"]),set_aside=int(spec["set_aside_rows"]))
    require(sum(expected.values())==info["n"],"Partition total mismatch")
    paths=dict(main=ROOT/"ASIF1998_2013_main_dedup.dta",set_aside=ROOT/"ASIF1998_2013_set_aside.dta")
    partial={key:path.with_suffix(".partial.dta") for key,path in paths.items()}
    require(not any(p.exists() for p in [*paths.values(),*partial.values()]),"Output already exists")
    headers={key:output_header(info,n) for key,n in expected.items()}
    writers={}; counts={key:0 for key in paths}
    try:
        for key in paths:
            writers[key]=partial[key].open("wb"); writers[key].write(headers[key][0])
        with source.open("rb") as src:
            src.seek(info["start"])
            for start in range(0,info["n"],CHUNK):
                n=min(CHUNK,info["n"]-start); raw=src.read(n*info["width"])
                require(len(raw)==n*info["width"],"Short source read")
                a=np.frombuffer(raw,dtype=np.uint8).reshape(n,info["width"]); flag=remove[start:start+n]
                for key,selection in (("main",~flag),("set_aside",flag)):
                    writers[key].write(a[selection].tobytes()); counts[key]+=int(selection.sum())
                if start%(CHUNK*100)==0: print(f"Partitioned {start+n:,}/{info['n']:,} rows",flush=True)
        for key in paths: writers[key].write(info["footer"])
    finally:
        for f in writers.values(): f.close()
    require(counts==expected,"Output counts mismatch")
    source_hash=hashlib.sha256(); hashes={key:hashlib.sha256() for key in paths}; readers={}
    try:
        for key in paths:
            readers[key]=partial[key].open("rb")
            prefix=readers[key].read(info["start"])
            require(prefix==headers[key][0],"Output header differs")
            hashes[key].update(prefix)
        with source.open("rb") as src:
            prefix=src.read(info["start"]); require(prefix==info["prefix"],"Input header changed")
            source_hash.update(prefix)
            for start in range(0,info["n"],CHUNK):
                n=min(CHUNK,info["n"]-start); raw=src.read(n*info["width"])
                require(len(raw)==n*info["width"],"Short source verification read")
                source_hash.update(raw); original=np.frombuffer(raw,dtype=np.uint8).reshape(n,info["width"])
                restored=np.empty_like(original); flag=remove[start:start+n]
                for key,selection in (("main",~flag),("set_aside",flag)):
                    count=int(selection.sum()); data=readers[key].read(count*info["width"])
                    require(len(data)==count*info["width"],"Short output read")
                    hashes[key].update(data); restored[selection]=np.frombuffer(data,dtype=np.uint8).reshape(count,info["width"])
                require(np.array_equal(original,restored),"Original row bytes not preserved")
                if start%(CHUNK*100)==0: print(f"Verified every row byte: {start+n:,}/{info['n']:,}",flush=True)
            tail=src.read(); require(tail==info["footer"],"Input footer changed"); source_hash.update(tail)
        for key in paths:
            tail=readers[key].read(); require(tail==info["footer"],"Unexpected output footer/extra rows")
            hashes[key].update(tail); require(partial[key].stat().st_size==headers[key][1],"Output length mismatch")
    finally:
        for f in readers.values(): f.close()
    require(source_hash.hexdigest()==spec["expected_input_sha256"],"Original main differs from sealed input SHA256")
    require(original_meta==(source.stat().st_size,source.stat().st_mtime_ns),"Original main metadata changed")
    require(code_hash==sha(__file__) and spec_hash==sha(SPEC) and mask_hash==sha(mask_path),"Code/decision inputs changed")
    for key in paths:
        got=header_info(partial[key]); require(got["n"]==expected[key] and got["names"]==info["names"] and got["types"]==info["types"],"Output schema mismatch")
    for key in paths: partial[key].rename(paths[key])
    result=dict(passed=True,counts=counts,columns=info["k"],format=118,
        original_rows=info["n"],source_sha256=source_hash.hexdigest(),code_sha256=code_hash,
        spec_sha256=spec_hash,mask_sha256=mask_hash,all_original_row_bytes_verified=True,
        output_sha256={key:h.hexdigest() for key,h in hashes.items()},
        output_paths={key:str(path) for key,path in paths.items()},
        output_sizes={key:path.stat().st_size for key,path in paths.items()})
    (ROOT/"partition_verified.json").write_text(json.dumps(result,indent=2),encoding="utf-8")
    print(f"Verified partition complete: {counts}",flush=True)

if __name__=="__main__": main()
