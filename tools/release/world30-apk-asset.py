#!/usr/bin/env python3
"""The pack already has page compression: outer ZIP compression would make Android random seeks expensive."""
import argparse, hashlib, shutil, tempfile, zipfile, copy
from pathlib import Path
parser=argparse.ArgumentParser()
parser.add_argument('action',choices=['prepare','verify'])
parser.add_argument('apk',type=Path)
parser.add_argument('baked',type=Path)
parser.add_argument('output',type=Path,nargs='?')
parser.add_argument('--companion',type=Path,action='append',default=[])
def digest(stream):
    h=hashlib.sha256()
    for block in iter(lambda:stream.read(1024*1024),b''): h.update(block)
    return h.digest()
def main(args):
    with zipfile.ZipFile(args.apk) as z:
        packs=[]
        for baked in [args.baked, *args.companion]:
            names=[n for n in z.namelist() if n.endswith('/world30/'+baked.name)]
            if len(names)!=1 or not names[0].startswith('assets/'):
                raise ValueError('Expected exactly one exported '+baked.name+' asset: %r' % names)
            pack=z.getinfo(names[0]); packs.append(pack.filename)
            with z.open(pack) as a, baked.open('rb') as b:
                if digest(a)!=digest(b): raise ValueError('Pack differs from tested bake: '+baked.name)
            if args.action=='verify' and pack.compress_type!=zipfile.ZIP_STORED:
                raise ValueError('Nested deflation would defeat random-access reads: '+baked.name)
        if args.action=='verify': return
        if not args.output or args.output.resolve()==args.apk.resolve(): raise ValueError('Need a separate output')
        with zipfile.ZipFile(args.output,'w') as dst:
            for info in z.infolist():
                copyinfo=copy.copy(info)
                if info.filename in packs: copyinfo.compress_type=zipfile.ZIP_STORED
                with z.open(info) as inp, dst.open(copyinfo,'w') as out: shutil.copyfileobj(inp,out,1024*1024)
if __name__=='__main__': main(parser.parse_args())
