"""Single shared fixed-width reader; legacy build main is never invoked here."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from asif_panel_final_build import read_layout,require,sha,NUMERIC,TAGS
