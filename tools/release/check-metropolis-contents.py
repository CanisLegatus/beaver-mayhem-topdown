#!/usr/bin/env python3
"""Verify Metropolis staging or Android ZIP content against the exact stage."""
import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile

WORLD_PACKS = ('world.bmw', 'metropolis-frontage.bmc', 'frontier-transit.bmt', 'ash-street-preview.bmr',
               'neighborhood-streets.bms', 'neighborhood-curbs.bmj', 'inner-districts.bmd',
               'inner-districts-v5.bmd', 'inner-districts-v6.bmd', 'district-identity-v7.bmi')
DENIED = ('assets/world30/metropolis.bmc', 'assets/music.wav',
          'assets/audio/music/crystal.ogg', 'assets/audio/music/mysterious.ogg',
          'assets/audio/music/sirens.ogg')
ENGINES = ('lib/arm64-v8a/libdurak_foolfish.so', 'lib/arm64-v8a/libgo_katago.so', 'lib/arm64-v8a/libchess_stockfish.so')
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
    opts = parser.parse_args()
    root = opts.root.resolve()
    with ZipFile(opts.archive) as z:
        entries = z.namelist()

        def find(path):
            return [n for n in entries if n == path or n.endswith('/' + path)]

        packed = [Path(n).name for n in entries if '/world30/' in n
                  and n.endswith(('.bmw', '.bmc', '.bmt', '.bmr', '.bms', '.bmj', '.bmd', '.bmi'))]
        if sorted(packed) != sorted(WORLD_PACKS):
            raise SystemExit(f'Expected exactly the ten world packs; got {packed}')
        for p in WORLD_PACKS:
            path = f'assets/world30/{p}'
            names = find(path)
            if len(names) != 1:
                raise SystemExit(f'Expected exactly one {path}; got {names}')
            with z.open(names[0]) as actual, (root / path).open('rb') as baked:
                h = digest(actual)
                if h != digest(baked):
                    raise SystemExit(f'{p} bytes differ from this stage')
            if opts.apk_built and p in ('world.bmw','neighborhood-streets.bms','neighborhood-curbs.bmj') and z.getinfo(names[0]).compress_type != ZIP_STORED:
                raise SystemExit(f'indexed geography must use stored ZIP mode in Android APK: {p}')
            print(f'{h}  {p}')
        denied = [n for p in DENIED for n in find(p) + find(p + '.import')]
        # Imported audio may live under .godot/imported/<original-name>-<hash>.oggvorbisstr.
        excluded_names = ('music.wav-', 'crystal.ogg-', 'mysterious.ogg-', 'sirens.ogg-')
        denied += [n for n in entries if any(f'/{part}/' in '/' + n for part in ('tests', 'tools'))
                   or 'flight_recorder' in n or n.endswith(('.bmw.tmp', '.bmc.tmp', '.bmt.tmp', '.bmr.tmp', '.bmd.tmp', '.bmi.tmp'))
                   or any(Path(n).name.startswith(p) for p in excluded_names)]
        denied += [n for n in entries if Path(n).name in {
            'libbeaver_foolfish.so', 'beaver_foolfish.gdextension', 'beaver_foolfish.gdextension.remap'}]
        if opts.apk_built and 'assets/foolfish-notices/LICENSE-Foolfish' not in entries:
            raise SystemExit('Missing MIT notice for FoolFish')
        if denied:
            raise SystemExit(f'Unwanted exports: {denied}')
        # The 0.22 release must contain the actual authored station and equipment
        # resources, not just a successful editor import.
        production = root / 'assets/metro/production'
        scenes = sorted(production.rglob('*.scn'))
        if len(scenes) != 204:
            raise SystemExit(f'Expected 204 authored station scenes; got {len(scenes)}')
        native_resources = scenes + sorted(production.rglob('*.res')) + sorted(production.rglob('lights.json'))
        missing_native = [str(p.relative_to(root)) for p in native_resources
                          if len(find(p.relative_to(root).as_posix())) != 1]
        if missing_native:
            raise SystemExit(f'Missing authored metro resources: {missing_native[:20]}')
        for path in ('assets/dialogue/district_stories.json',):
            if len(find(path)) != 1:
                raise SystemExit(f'Missing narrative asset {path}')
        for name in ('modular', 'relics'):
            path = f'assets/equipment/{name}.png.import'
            imported = [n for n in entries if Path(n).name.startswith(name + '.png-')
                        and n.endswith('.ctex')]
            if len(find(path)) != 1 or len(imported) < 1:
                raise SystemExit(f'Missing imported equipment atlas {name}')
        for path in ('assets/hero_directional/classic.webp', 'assets/metro/crowd/station_actors.webp'):
            filename = Path(path).name
            texture_files = [n for n in entries if Path(n).name.startswith(filename + '-')
                             and n.endswith('.ctex')]
            if len(find(path + '.import')) != 1 or not texture_files:
                raise SystemExit(f'Missing directional imported atlas {path}')
        # Whole-sprite gait is a release asset, not a local editor cache.
        gait_path = 'assets/character_octants/manifest.json'
        gait_names = find(gait_path)
        if len(gait_names) != 1:
            raise SystemExit('Missing full character gait manifest')
        gait = json.loads((root / gait_path).read_text())
        if json.loads(z.read(gait_names[0])) != gait:
            raise SystemExit('Export character gait manifest differs from the verified stage')
        if len(gait) != 26 or gait.get('civilian_beaver', {}).get('poses') != 13:
            raise SystemExit('Expected 26 active archetypes including the approved 12-phase beaver')
        if any(not 9 <= int(row.get('poses', 0)) <= 13 for row in gait.values()):
            raise SystemExit('Incomplete walking phase roster')
        gait_files = {row['file'] for row in gait.values()} | {'metro_crowd.webp'}
        if len(gait_files) != 27:
            raise SystemExit('Duplicate character gait atlas names')
        for filename in sorted(gait_files):
            path = f'assets/character_octants/{filename}'
            imported = [n for n in entries if Path(n).name.startswith(filename + '-') and n.endswith('.ctex')]
            if len(find(path + '.import')) != 1 or not imported:
                raise SystemExit(f'Missing exported whole-sprite character atlas {path}')
        print(f'CHARACTER_GAIT_CONTENTS_OK identities={len(gait)} atlases={len(gait_files)}')
        for name in ('classic_view', 'log', 'axe', 'blueprint', 'spark', 'metro_engineer_pylon', 'metro_engineer_electric', 'metro_engineer_guard'):
            path = f'assets/interior_combat/{name}.res'
            if len(find(path)) != 1:
                raise SystemExit(f'Missing actual authored interior combat mesh {path}')
        print(f'AUTHORED_STATION_CONTENTS_OK scenes={len(scenes)} resources={len(native_resources)} equipment=2 directional=2 combat_meshes=8')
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
        for clip in ('annex_handle_open', 'annex_latch_close'):
            require_ogg(f'assets/audio/metro/{clip}.ogg')
        require_ogg('assets/audio/street/siren.ogg')
        # 0.24.3 must deliver the actual recorded power cues and modeled brew
        # objects, not successful script tests with missing Android remaps.
        for clip in ('power_off', 'power_on'):
            require_ogg(f'assets/audio/jobs/guard/{clip}.ogg')
        if len(find('assets/audio/jobs/guard/RECORDINGS.md')) != 1:
            raise SystemExit('Missing guard recording attribution')
        for model in ('keeper-drip-filter', 'keeper-enamel-kettle', 'keeper-glazed-mug'):
            path = f'assets/jobs/guard/{model}.glb'
            imported = [n for n in entries if Path(n).name.startswith(model + '.glb-')
                        and n.endswith('.scn')]
            if len(find(path + '.import')) != 1 or len(imported) != 1:
                raise SystemExit(f'Missing authored brewing mesh or import remap: {path}')
        print('GUARD_BREW_CONTENTS_OK models=3 recorded_power_cues=2')
        # The shipped delivery needs modeled items, courier, radio, and their
        # recorded sounds, not merely a working editor checkout.
        guard_models = sorted((root / 'assets/jobs/guard/supply').glob('*.glb'))
        if len(guard_models) != 24 or not {'courier_rebound.glb', 'rear_yard_extensions.glb'} <= {p.name for p in guard_models}:
            raise SystemExit(f'Expected the 24 approved supply models including rebound courier and rear yard, got {len(guard_models)}')
        for path in guard_models:
            remap = find(path.relative_to(root).as_posix() + '.import')
            meshes = [n for n in entries if Path(n).name.startswith(path.name + '-')
                      and n.endswith('.scn')]
            if len(remap) != 1 or len(meshes) != 1:
                raise SystemExit(f'Missing authored supply mesh or import remap: {path.name}')
        for clip in ('bag_zip', 'door_knock', 'metal_can', 'phone_pickup', 'radio_squelch'):
            require_ogg(f'assets/audio/jobs/guard/supply/{clip}.ogg')
        for texture in ('rear_cabinet_paint_color', 'rear_door_paint_color', 'rear_door_paint_normal', 'rear_door_paint_rough'):
            path = f'assets/jobs/guard/supply/{texture}.png'
            images = [n for n in entries if Path(n).name.startswith(texture + '.png-') and n.endswith('.ctex')]
            if len(find(path + '.import')) != 1 or not images:
                raise SystemExit(f'Missing authored oak material {path}')
        courier_maps = sorted((root / 'assets/jobs/guard/supply/courier_rebound_textures').glob('*.png'))
        if len(courier_maps) != 9:
            raise SystemExit(f'Expected the 9 original courier textures, got {len(courier_maps)}')
        for path in courier_maps:
            images = [n for n in entries if Path(n).name.startswith(path.name + '-') and n.endswith('.ctex')]
            if len(find(path.relative_to(root).as_posix() + '.import')) != 1 or not images:
                raise SystemExit(f'Missing original courier material {path.name}')
        print('GUARD_SUPPLY_CONTENTS_OK models=24 recordings=5 oak_maps=4 courier_maps=9')
        native_extras = (
            *sorted((root / 'assets/metro/tunnel_native').glob('*.scn')),
            *sorted((root / 'assets/interior_craft').rglob('*.scn')),
            *sorted((root / 'assets/interior_craft').rglob('*.res')),
            *sorted((root / 'assets/basement').glob('*.scn')),
            *(root / 'assets' / a for a in ('audio/house_alarm.res', 'audio/HOUSE-ALARM-CREDITS.md', 'audio/CREDITS.md', 'basement/PRESSURE-CREDITS.md', 'basement/pressure_mars.res', 'basement/rail_horn.res', 'basement/rail_horn_b.res', 'basement/rail_horn_c.res')),
            *(root / 'assets/jobs/guard' / a for a in ('salt_keeper.scn','salt_report.res','salt_yelp.res','salt_cry_b.res','salt_cry_c.res','chase_cry_a.res','chase_cry_b.res','chase_cry_c.res','SALT-CREDITS.md','diagnostic_body.res','diagnostic_lid.res','diagnostic_lens.res','guard_yawn.res')),
        )
        for path in native_extras:
            if len(find(path.relative_to(root).as_posix())) != 1:
                raise SystemExit(f'Missing new runtime asset {path.relative_to(root)}')
        if opts.apk_built and any(n not in entries for n in ENGINES):
            raise SystemExit('Missing package-owned ARM64 FoolFish/Stockfish/KataGo executable')
        print(f'METROPOLIS_CONTENTS_OK world_packs={len(WORLD_PACKS)} metro_resources={len(consists)}'
              f' frontier_pa={2 * len(HAMLETS)} organ_audio=4 apk_native_engines={opts.apk_built}')


if __name__ == '__main__':
    main()
