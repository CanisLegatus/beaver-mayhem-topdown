"""Bake original room/furniture recipes with physically open dual interline portals and fitted express shaft.
Run from an isolated output directory; original review sources remain unchanged.
"""
from pathlib import Path
import sys,os,subprocess,re
T=Path(__file__).resolve().parent;ROOT=T.parent;STYLE=sys.argv[1];DST=Path(os.environ['RUIN_STAGE']);DST.mkdir(parents=True,exist_ok=True)
# Preserve original route profile and all authored motifs. Route travel frame recomputed, not reflected model.
a=(ROOT/'author.py').read_text();a=a.replace('if ROUTE=="city":path=', 'if ROUTE=="interchange_west":path=[(-20,16.18),(-20,10),(-40,10),(-40,16.18)]\nif ROUTE=="city":path=');a=a.replace('if crafts:\n import importlib.util','if ROUTE=="interchange_west":sites=[(c,-side,kind) for c,side,kind in sites]\nif crafts:\n import importlib.util');exec(compile(a,str(ROOT/'author.py'),'exec'),{'__file__':str(ROOT/'author.py'),'__name__':'__main__'})
