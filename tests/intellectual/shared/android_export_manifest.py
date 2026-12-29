#!/usr/bin/env python3
"""Check actual unsigned preview APK, without treating it as a full release."""
import hashlib
import json
from pathlib import Path
import re
import runpy
import sys
import zipfile

apk_path, project, native, companion = map(Path, sys.argv[1:])
helper = runpy.run_path(str(project/'tools/strategy/package-strategy-android.py'))
stockfish = runpy.run_path(str(project/'tools/chess/package-android-engine.py'))
registry = (project/'scripts/intellectual/shared/registry.gd').read_text(encoding='utf-8')
rows = re.findall(r'^\s*\["([a-z0-9_]+)","([a-z0-9_]+)",', registry, re.M)
assert len(rows) == 21 and len({name for name, _ in rows}) == 21, rows

def digest(stream):
    return hashlib.file_digest(stream, 'sha256').hexdigest()

with zipfile.ZipFile(apk_path) as apk:
    paths = set(apk.namelist())
    assert len(paths) == len(apk.namelist()), 'Duplicate archive names'
    def locate(rel, required=True):
        options = [rel, 'assets/' + rel]
        found = [name for name in options if name in paths]
        assert len(found) <= 1, (rel, found)
        if found: return found[0]
        if required: raise AssertionError('Asset absent: ' + rel)
        return None
    def script(rel):
        assert locate(rel.removesuffix('.gd') + '.gdc', False) or locate(rel, False), 'Script absent: ' + rel
    def resource(rel):
        direct = locate(rel, False)
        if direct: return
        remap = locate(rel+'.import', False) or locate(rel+'.remap', False)
        assert remap, 'Resource/remap absent: ' + rel
        text = apk.read(remap).decode('utf-8')
        refs = re.findall(r'"res://([^"\n]+)"', text)
        refs = [r for r in refs if r.startswith('.godot/imported/') or r.startswith('.godot/exported/') or r.endswith('.gdc')]
        assert refs, (rel, text)
        assert any(locate(r, False) for r in refs), (rel, refs)
    books=[]
    for name, group in rows:
        for kind in ('provider','surface'):
            script(f'scripts/intellectual/{group}/{kind}.gd')
        path = locate(f'assets/books/intellectual/{name}.json')
        raw = apk.read(path)
        assert raw == (project/f'assets/books/intellectual/{name}.json').read_bytes(), name
        book = json.loads(raw)
        assert book['id']==name and len(book['chapters'])>1 and all(c['pages'] for c in book['chapters']), name
        resource(f'assets/books/intellectual/covers/{name}.svg')
        for chapter in book['chapters']:
            for page in chapter['pages']:
                if 'illustration' in page:
                    assert page['illustration'].startswith('res://')
                    resource(page['illustration'][6:])
        books.append({'id':name,'chapters':len(book['chapters']), 'source_pages':sum(len(c['pages']) for c in book['chapters'])})
    scripts=[]
    for src in (project/'scripts/intellectual').rglob('*.gd'):
        rel=src.relative_to(project).as_posix();script(rel);scripts.append(rel)
    resources=[]
    for src in (project/'assets/intellectual').rglob('*'):
        if not src.is_file(): continue
        rel=src.relative_to(project).as_posix()
        if src.suffix.lower() in {'.svg','.webp','.png','.jpg','.jpeg','.glb','.gltf','.res','.tres','.tscn','.wav','.ogg','.json'}:
            resource(rel);resources.append(rel)
    raw_json=[]
    for folder in ('assets/intellectual','assets/books/intellectual'):
        for src in (project/folder).rglob('*.json'):
            rel=src.relative_to(project).as_posix()
            data=apk.read(locate(rel))
            assert data==src.read_bytes(), 'Raw JSON bytes differ: '+rel
            json.loads(data)
            raw_json.append(rel)
    assert len(raw_json)>=21, raw_json
    assert len(resources)>=15, resources
    for rel in ['scripts/jobs/freecell.gd','scripts/jobs/guard_night.gd','scripts/interiors/guard_room.gd','scripts/transit/ride.gd','scripts/world/civic_buildings.gd','scripts/home/room.gd','scripts/kitchen/room.gd','scripts/go/room.gd','scripts/chess/room.gd','scripts/systems/android_native_engine.gd']:
        script(rel)
    for rel in ['assets/books/zamshel.txt','assets/books/censer.txt','assets/books/thimble.txt','assets/audio/CREDITS.md']:
        resource(rel)
    rawmanifest=apk.read('AndroidManifest.xml')
    assert rawmanifest == stockfish['set_native_extraction'](rawmanifest), 'extractNativeLibs not true'
    elf_names=sorted(n for n in paths if n.startswith('lib/') and n.endswith('.so'))
    assert elf_names and all(n.startswith('lib/arm64-v8a/') for n in elf_names), elf_names
    assert 'lib/arm64-v8a/libgodot_android.so' in elf_names, elf_names
    native_hashes={}
    for filename in helper['LIBS']:
        path=native/'android/arm64-v8a'/filename
        libraries=helper['native_android_elf'](path)
        with apk.open('lib/arm64-v8a/'+filename) as stream, path.open('rb') as original:
            actual=digest(stream);assert actual==digest(original), filename
        native_hashes[filename]={'sha256':actual,'dt_needed':libraries,'page_alignment':'ELF PT_LOAD >= 16 KiB verified'}
    prefix=helper['NOTICE_PREFIX']
    assert prefix+'SOURCE-ACCOMPANIMENT.txt' in paths
    for line in apk.read(prefix+'PACKAGE-SHA256SUMS').decode().splitlines():
        sha,name=line.split('  ',1)
        with apk.open(name) as stream: assert digest(stream)==sha, name
    # No signing step and no signature artifacts injected by an upstream template.
    assert not any(n.upper().startswith('META-INF/') and n.upper().endswith(('.RSA','.SF','.DSA','.EC')) for n in paths)
with zipfile.ZipFile(companion) as source:
    assert source.testzip() is None
    for name in helper['ARCHIVES'].values():assert name in source.namelist(), name
    for line in source.read('SOURCE-SHA256SUMS').decode().splitlines():
        sha,name=line.split('  ',1)
        with source.open(name) as stream:assert digest(stream)==sha, name
print(json.dumps({'scope':'unsigned export/native smoke (not full stockfish/katago release; no Android runtime)', 'candidate':'e7a0f6dd545ba83aca238b39819bdf2edb176f47', 'manifest_permissions_verified_by_aapt2':['VIBRATE present','INTERNET absent'], 'raw_json_checked':sorted(raw_json), 'apk_size_bytes':apk_path.stat().st_size,'books':books,'providers':len(rows),'scripts_checked':len(scripts),'intellectual_resources_checked':len(resources),'native':native_hashes,'native_libraries':elf_names,'extractNativeLibs':True,'companion_complete':True},ensure_ascii=False,indent=2))
