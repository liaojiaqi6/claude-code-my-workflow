"""Resolve sealed historical paths after reversible archive moves."""
from pathlib import Path
import json
ROOT=Path(__file__).resolve().parents[3]

def config():
    return json.loads((ROOT/'config/asif_card_reference.json').read_text(encoding='utf-8'))

def resolve(original):
    key=str(original).replace('\\','/')
    candidate=Path(key)
    src=(candidate if candidate.is_absolute() else ROOT/candidate).resolve()
    if not src.is_relative_to(ROOT):raise RuntimeError('Nonproject dependency: '+key)
    key=src.relative_to(ROOT).as_posix()
    cfg=config();dest=(ROOT/cfg['path_map'].get(key,key)).resolve()
    if not dest.is_relative_to(ROOT):raise RuntimeError('Mapped dependency escaped project: '+key)
    if dest.is_file():return dest
    if src.is_file():return src
    source=cfg.get('source_map',{}).get(key)
    if source:
        live=(ROOT/source).resolve()
        if not live.is_relative_to(ROOT):raise RuntimeError('Source dependency escaped project')
        if live.is_file():return live
    raise FileNotFoundError('Unresolved historical dependency: '+key)
