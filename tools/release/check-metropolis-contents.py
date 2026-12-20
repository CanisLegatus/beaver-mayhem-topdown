#!/usr/bin/env python3
"""Verify Metropolis V2 staging or Android ZIP content against the exact stage."""
import argparse
import hashlib
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile

TRIO = ('world.bmw', 'metropolis-frontage.bmc', 'frontier-transit.bmt')
DENIED = ('assets/world30/metropolis.bmc', 'assets/music.wav',
          'assets/audio/music/crystal.ogg', 'assets/audio/music/mysterious.ogg',
          'assets/audio/music/sirens.ogg')
ENGINES = ('lib/arm64-v8a/libbeaver_foolfish.so', 'lib/arm64-v8a/libgo_katago.so', 'lib/arm64-v8a/libchess_stockfish.so')
CONSISTS = ('zap', 'kedr', 'r3', 'neutral', 'oss')
PARTS = ('', 'Pioneer', 'Service', 'Door', 'Gangway')
HAMLETS = ('wilddam', 'wildroad', 'wildspit', 'wildquarry', 'wildmarket', 'wildpine',
           'wildmeadow', 'wildford', 'wildfarm', 'wildbed', 'wildbirch', 'wildmill',
           'wildport', 'wildgully')


def digest(stream):
    sha = hashlib.sha256()
    for block in iter(lambda: stream.read(1024 * 1024), b''):
        sha.update(block)
    return sha.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--root', type=Path, default=Path('.'))
    parser.add_argument('--apk-built', action='store_true',
                        help='also enforce stored world and native ARM64 engines in signed APK')
    parser.add_argument('--without-foolfish', action='store_true',
                        help='must not ship the native FoolFish binary or extension descriptor')
    opts = parser.parse_args()
    root = opts.root.resolve()
    with ZipFile(opts.archive) as z:
        entries = z.namelist()

        def find(path):
            return [n for n in entries if n == path or n.endswith('/' + path)]

        packed = [Path(n).name for n in entries if '/world30/' in n
                  and n.endswith(('.bmw', '.bmc', '.bmt'))]
        if sorted(packed) != sorted(TRIO):
            raise SystemExit(f'Expected exactly the three world packs; got {packed}')
        for p in TRIO:
            path = f'assets/world30/{p}'
            names = find(path)
            if len(names) != 1:
                raise SystemExit(f'Expected exactly one {path}; got {names}')
            with z.open(names[0]) as actual, (root / path).open('rb') as baked:
                h = digest(actual)
                if h != digest(baked):
                    raise SystemExit(f'{p} bytes differ from this stage')
            if opts.apk_built and p == 'world.bmw' and z.getinfo(names[0]).compress_type != ZIP_STORED:
                raise SystemExit('world.bmw must use stored ZIP mode in Android APK')
            print(f'{h}  {p}')
        denied = [n for p in DENIED for n in find(p) + find(p + '.import')]
        # Imported audio may live under .godot/imported/<original-name>-<hash>.oggvorbisstr.
        excluded_names = ('music.wav-', 'crystal.ogg-', 'mysterious.ogg-', 'sirens.ogg-')
        denied += [n for n in entries if any(f'/{part}/' in '/' + n for part in ('tests', 'tools'))
                   or 'flight_recorder' in n or n.endswith(('.bmw.tmp', '.bmc.tmp', '.bmt.tmp'))
                   or any(Path(n).name.startswith(p) for p in excluded_names)]
        if denied:
            raise SystemExit(f'Unwanted exports: {denied}')
        consists = sorted((root / 'assets/metro_consists').glob('*.res'))
        minimum = {train + part + '.res' for train in CONSISTS for part in PARTS}
        incomplete = sorted(minimum - {p.name for p in consists})
        if incomplete:
            raise SystemExit(f'Stage lacks required faction or neutral resources: {incomplete}')
        missing = [p.name for p in consists if len(find('assets/metro_consists/' + p.name)) != 1]
        if missing:
            raise SystemExit(f'Missing metro resources: {missing}')
        def require_ogg(path):
            clip = Path(path).name
            meta = find(path + '.import')
            audio = [n for n in entries if Path(n).name.startswith(clip + '-')
                     and n.endswith('.oggvorbisstr')]
            if len(meta) != 1 or len(audio) != 1:
                raise SystemExit(f'Missing exported audio or import remap: {path}')

        for station in HAMLETS:
            for call in ('arrival', 'next'):
                require_ogg(f'assets/audio/metro/pa_ru/{call}_{station}.ogg')
        for note in range(4):
            require_ogg(f'assets/metro_consists/ossuary_audio/chord_{note}.ogg')
        required_engines = ENGINES[1:] if opts.without_foolfish else ENGINES
        if opts.apk_built and any(n not in entries for n in required_engines):
            raise SystemExit('Missing required native ARM64 board game engine')
        if opts.without_foolfish:
            stale = [p for p in entries if Path(p).name in
                     ('libbeaver_foolfish.so', 'beaver_foolfish.gdextension',
                      'beaver_foolfish.gdextension.remap')]
            if stale:
                raise SystemExit(f'Native FoolFish must not ship in this build: {stale}')
        print(f'METROPOLIS_CONTENTS_OK world_packs={len(TRIO)} metro_resources={len(consists)}'
              f' frontier_pa={2 * len(HAMLETS)} organ_audio=4 apk_native_engines={opts.apk_built}')


if __name__ == '__main__':
    main()
