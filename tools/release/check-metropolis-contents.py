#!/usr/bin/env python3
"""Verify Metropolis staging or Android ZIP content against the exact stage."""
import argparse
import hashlib
import json
import re
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile

WORLD_PACKS = ('world.bmw', 'metropolis-frontage.bmc', 'frontier-transit.bmt', 'ash-street-preview.bmr',
               'neighborhood-streets.bms', 'neighborhood-curbs.bmj', 'inner-districts.bmd',
               'inner-districts-v5.bmd', 'inner-districts-v6.bmd', 'district-identity-v7.bmi')
DENIED = ('assets/world30/metropolis.bmc', 'assets/music.wav',
          'assets/audio/music/crystal.ogg', 'assets/audio/music/mysterious.ogg',
          'assets/audio/music/sirens.ogg')
# These replaced models and orphaned material imports are preserved in source
# but are not part of the current Metropolis runtime.
RETIRED_RESOURCES = (
    'assets/jobs/fashion/atelier.glb',
    'assets/jobs/guard/keeper-ceiling-lamp.glb',
    'assets/jobs/guard/keeper-cup.glb',
    'assets/jobs/guard/keeper-dressing.glb',
    'assets/jobs/guard/keeper-kettle.glb',
    'assets/jobs/guard/keeper-neighborhood.glb',
    'assets/jobs/guard/keeper-roof.glb',
    'assets/jobs/guard/keeper-window.glb',
    'assets/jobs/guard/supply/cabinet.glb',
    'assets/jobs/guard/supply/cabinet_bluewood.png',
    'assets/jobs/guard/supply/cabinet_pine.png',
    'assets/jobs/guard/supply/courier.glb',
    'assets/jobs/guard/supply/courier_cap.glb',
    'assets/jobs/guard/supply/courier_depot-courier-workwear.png',
    'assets/jobs/guard/supply/courier_head.glb',
    'assets/jobs/guard/supply/courier_raincoat-wet-roughness.png',
    'assets/jobs/guard/supply/court_R10 asphalt aggregate.png',
    'assets/jobs/guard/supply/court_R10 darkcon aggregate.png',
    'assets/jobs/guard/supply/court_asphalt.png',
    'assets/jobs/guard/supply/court_bluewood.png',
    'assets/jobs/guard/supply/court_detail_asphalt.png',
    'assets/jobs/guard/supply/court_detail_pine.png',
    'assets/jobs/guard/supply/court_pine.png',
    'assets/jobs/guard/supply/drawer.glb',
    'assets/jobs/guard/supply/drawer_bluewood.png',
    'assets/jobs/guard/supply/drawer_pine.png',
    'assets/jobs/guard/supply/radio.glb',
    'assets/jobs/guard/supply/radio_bluewood.png',
    'assets/jobs/guard/supply/radio_radio.png',
    'assets/jobs/guard/supply/rear_cabinet_paint_color.png',
    'assets/jobs/guard/tin.png',
    'assets/jobs/guard/yard-ground-sack_raincoat-atlas.png',
    'assets/jobs/guard/yard-ground-sack_raincoat-wet-roughness.png',
    'assets/jobs/guard/keeper-exterior-r10.glb',
    'assets/jobs/guard/keeper-exterior-r10_oak.png',
    'assets/jobs/guard/keeper-exterior-r10_paint.png',
    'assets/jobs/guard/keeper-exterior-r10_plinth.png',
    'assets/jobs/guard/keeper-exterior-r10_roof.png',
    'assets/jobs/guard/keeper-exterior-r10_trim.png',
    'scripts/jobs/guard_hut_exterior_r10.gd',
)
ENGINES = ('lib/arm64-v8a/libdurak_foolfish.so', 'lib/arm64-v8a/libgo_katago.so', 'lib/arm64-v8a/libchess_stockfish.so',
           'lib/arm64-v8a/libstrategy_yaneuraou.so', 'lib/arm64-v8a/libstrategy_fairy_stockfish.so')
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


def require_recorded_ogg(z, root, path):
    """Resolve the actual resource remap, not the basename of a recording."""
    entries = z.namelist()
    def exact(resource):
        return [n for n in entries if n == resource or n.endswith('/' + resource)]
    meta = exact(path + '.import')
    if len(meta) != 1:
        raise SystemExit(f'Missing or duplicate exported audio remap: {path}')
    remap = z.read(meta[0]).decode('utf-8')
    targets = re.findall(r'^path="res://(\.godot/imported/[^"\n]+\.oggvorbisstr)"$', remap, re.M)
    if len(targets) != 1 or not Path(targets[0]).name.startswith(Path(path).name + '-'):
        raise SystemExit(f'Invalid compiled audio remap: {path}')
    local_meta = root / (path + '.import')
    if not local_meta.is_file() or targets[0] not in local_meta.read_text(encoding='utf-8'):
        raise SystemExit(f'Exported audio remap differs from exact stage: {path}')
    audio = exact(targets[0])
    local = root / targets[0]
    if len(audio) != 1 or not local.is_file():
        raise SystemExit(f'Missing compiled audio referenced by remap: {path}')
    with z.open(audio[0]) as actual, local.open('rb') as baked:
        if digest(actual) != digest(baked):
            raise SystemExit(f'Packed recording differs from verified stage: {path}')


def check_guard_physical_pack(z, root):
    """Check actual same-stage authored cabin, supply assets, and dispatch remaps."""
    entries = z.namelist()

    def find(path):
        return [n for n in entries if n == path or n.endswith('/' + path)]

    retired = [n for n in entries if Path(n).name == 'booth_threshold.glb'
               or Path(n).name == 'booth_threshold.glb.import'
               or Path(n).name.startswith(('booth_threshold.glb-', 'booth_threshold_'))]
    if retired or (root / 'assets/jobs/guard/supply/booth_threshold.glb').exists():
        raise SystemExit(f'Obsolete compact booth threshold must not ship: {retired}')

    def require_scene(path):
        model = Path(path).stem
        meta = find(path + '.import')
        scenes = [n for n in entries if Path(n).name.startswith(model + '.glb-')
                  and n.endswith('.scn')]
        if len(meta) != 1 or len(scenes) != 1:
            raise SystemExit(f'Missing authored guard geometry or remap: {path}')
        local = root / '.godot/imported' / Path(scenes[0]).name
        if not local.is_file():
            raise SystemExit(f'Exact stage is missing compiled guard scene: {local.name}')
        with z.open(scenes[0]) as actual, local.open('rb') as baked:
            if digest(actual) != digest(baked):
                raise SystemExit(f'Packed guard geometry/material differs from this stage: {path}')

    # Require the live cabin and yard assets; retired compact-cabin models
    # must not be required by the release checker or shipped.
    cabin_models = ('keeper-walk-site', 'keeper-shell-r11', 'keeper-furnishings-r11',
                    'keeper-roof-r11', 'keeper-dressing-r12',
                    'keeper-anglepoise-r11', 'keeper-caged-plafon-r11',
                    'keeper-tea-counter-r11', 'keeper-tea-utensils-r11',
                    'waste-yard', 'waste-yard-r11-foliage', 'yard-ground-sack', 'yard-raincoat',
                    'r13/keeper-neighborhood-r13', 'keeper-perimeter-r14', 'keeper-outdoor-breakers-r15', 'r13/street-tenement-r13-a',
                    'r13/street-tenement-r13-b')
    for model in cabin_models:
        require_scene(f'assets/jobs/guard/{model}.glb')
    print(f'GUARD_CABIN_CONTENTS_OK models={len(cabin_models)} materials=embedded old_threshold=absent')

    def require_ogg(path):
        require_recorded_ogg(z, root, path)

    # The shipped delivery needs modeled items, courier, radio, and their
    # recorded sounds, not merely a working editor checkout.
    guard_models = sorted((root / 'assets/jobs/guard/supply').glob('*.glb'))
    approved_supply = {name + '.glb' for name in (
        'bag', 'cabinet', 'cabinet-r11', 'can', 'coffee_carton', 'coffee_packet',
        'courier', 'courier_cap', 'courier_head', 'courier_rebound', 'court',
        'court_backdrop', 'court_detail', 'door', 'drawer', 'drawer-r11', 'jug',
        'phone', 'phone-r11', 'portion', 'radio', 'radio-r11', 'rear_yard_extensions',
        'service_van', 'tea_carton', 'tea_packet', 'token', 'workshop-r13', 'vehicle-gate-r14')}
    actual_supply = {p.name for p in guard_models}
    if actual_supply != approved_supply:
        raise SystemExit(f'Approved guard supply set differs: missing={sorted(approved_supply-actual_supply)}, '
                         f'unexpected={sorted(actual_supply-approved_supply)}')
    active_supply = [path for path in guard_models if path.relative_to(root).as_posix() not in RETIRED_RESOURCES]
    for path in active_supply:
        require_scene(path.relative_to(root).as_posix())

    # These are runtime-loaded materials, not merely authoring source files.
    r12_maps = [f'{material}_{suffix}' for material in ('asphalt', 'concrete', 'green', 'red', 'teal')
                for suffix in ('albedo.jpg', 'normal.png', 'rough.png')] + ['foliage_atlas.png']
    r13_maps = [f'{material}_{suffix}' for material in ('brick', 'ochre', 'plaster', 'roof')
                for suffix in ('albedo.jpg', 'normal.png', 'rough.png')]
    material_paths = ([f'assets/jobs/guard/r12/{name}' for name in r12_maps]
                      + [f'assets/jobs/guard/r13/{name}' for name in r13_maps]
                      + ['assets/jobs/guard/keeper-felt-r11_albedo.png',
                         'assets/jobs/guard/keeper-felt-r11_normal.png',
                         'assets/jobs/guard/keeper-furnishings-r11_hardware-labels-r14.png',
                         'assets/jobs/guard/keeper-dressing-r12_keeper-wall-atlas-r14.png',
                         'assets/jobs/guard/keeper-dressing-r12_keeper-coat-twill-r14.png',
                         'assets/jobs/guard/keeper-dressing-r12_keeper-coat-normal-r14.png'])
    # Duplicate basenames between R12/R13 direct assets are disambiguated by
    # source .import remap and the imported hash named therein.
    for path in material_paths:
        remaps = find(path + '.import')
        if len(remaps) != 1 or not (root / path).is_file():
            raise SystemExit(f'Missing approved guard material or import remap: {path}')
        local_import = root / (path + '.import')
        if not local_import.is_file():
            raise SystemExit(f'Missing exact-stage texture import: {path}')
        compiled = re.findall(r'"res://(\.godot/imported/[^"\n]+\.ctex)"', local_import.read_text(encoding='utf-8'))
        if not compiled or not any(find(name) for name in compiled):
            raise SystemExit(f'Missing compiled approved guard material: {path}')
    for script in ('scripts/jobs/guard_yard_finish_r12.gd', 'scripts/jobs/guard_urban_finish_r13.gd', 'scripts/jobs/guard_portals.gd', 'scripts/jobs/guard_render_budget.gd'):
        if len(find(script + '.remap')) != 1:
            raise SystemExit(f'Missing approved guard runtime: {script}')
    print(f'GUARD_R13_MATERIALS_OK maps={len(material_paths)} runtime=4')
    supply_recordings = ('bag_zip', 'door_knock', 'metal_can', 'phone_pickup', 'thrashers_nasa_01', 'thrashers_nasa_02', 'thrashers_nasa_03')
    for clip in supply_recordings:
        require_ogg(f'assets/audio/jobs/guard/supply/{clip}.ogg')
    for clip in ('keeper_call_whistle', 'keeper_dog_whine', 'keeper_dog_refusal'):
        require_ogg(f'assets/audio/jobs/guard/{clip}.ogg')
    for clip in ('checkout_phone_ring', 'checkout_phone_voice'):
        require_ogg(f'assets/audio/jobs/guard/supply/{clip}.ogg')
    foley = tuple(f'{door}_{kind}' for door in ('front', 'rear', 'window', 'gate', 'vehicle', 'cabinet')
                  for kind in ('open', 'close_move', 'latch')) + tuple(f'step_wood_{i}' for i in range(1, 7))
    foley += ('breaker_1', 'breaker_2', 'breaker_3', 'button_1', 'button_2',
              'terminal_1', 'terminal_2', 'chair_sit', 'chair_stand',
              'drawer_open', 'drawer_close_move', 'drawer_contact',
              'jug_move', 'jug_set', 'kettle_switch', 'phone_hangup', 'phone_dial', 'repair_open', 'repair_close')
    for clip in foley:
        require_ogg(f'assets/audio/jobs/guard/foley/{clip}.ogg')
    for source in ('freecell_bank_r15.gd', 'guard_breaker_bank.gd', 'guard_power_grid.gd', 'guard_room_isolation.gd'):
        if len(find(f'scripts/jobs/{source}.remap')) != 1:
            raise SystemExit(f'Missing R15 guard runtime: {source}')
    print(f'GUARD_R15_FOLEY_OK recordings={len(foley)} shuffled_bank=present')
    for model in ('raccoon', 'raccoon-low'):
        require_scene(f'assets/jobs/guard/raccoon/{model}.glb')
    for model in ('response-comic-prop', 'response-helmet', 'response-vest', 'torn-refuse'):
        require_scene(f'assets/jobs/guard/raccoon/response/{model}.glb')
    for clip in ('chitter_1', 'chitter_2', 'chitter_3', 'agitated_1', 'agitated_2', 'dog_growl_1', 'dog_growl_2', 'dog_snarl_1'):
        require_ogg(f'assets/audio/jobs/guard/raccoon/{clip}.ogg')
    for clip in ('shot_near', 'shot_far', 'burst_film', 'burst_range', 'flash_report', 'metal_clang', 'wood_crack', 'whip_whoosh', 'ricochet_field', 'shout_fire_in_hole', 'shout_help', 'shout_to_war', 'shout_whoo', 'shout_call_for_backup', 'shout_get_down', 'shout_everywhere'):
        require_ogg(f'assets/audio/jobs/guard/raccoon/response/{clip}.ogg')
    for clip in ('scratch_a', 'scratch_b', 'metal_knock', 'wood_knock_a', 'wood_knock_b', 'snap', 'glass_a', 'glass_b', 'frame_a', 'frame_b'):
        require_ogg(f'assets/audio/jobs/guard/raccoon/pressure/{clip}.ogg')
    for source in ('guard_raccoon_state.gd', 'guard_raccoons.gd', 'guard_radio_chatter.gd', 'guard_raccoon_fight.gd', 'guard_raccoon_service_team.gd', 'guard_raccoon_trophy_helmet.gd'):
        if len(find(f'scripts/jobs/{source}.remap')) != 1:
            raise SystemExit(f'Missing guard encounter runtime: {source}')
    coat = 'assets/jobs/guard/raccoon/raccoon_raccoon-fur-normal.png'
    coat_import = root / (coat + '.import')
    if not coat_import.is_file() or len(find(coat + '.import')) != 1:
        raise SystemExit('Missing raccoon fur normal texture remap')
    compiled_coat = re.findall(r'"res://(\.godot/imported/[^"\n]+\.ctex)"', coat_import.read_text(encoding='utf-8'))
    if not compiled_coat or not any(find(name) for name in compiled_coat):
        raise SystemExit('Missing compiled raccoon fur normal texture')
    if len(find('assets/audio/jobs/guard/raccoon/RECORDINGS.md')) != 1:
        raise SystemExit('Missing raccoon recordings attribution')
    print('GUARD_RACCOON_CONTENTS_OK models=6 clips=30 runtime=6 fur_normal=present')
    for source in ('guard_shift_ledger.gd', 'guard_summer_ephemeris.gd', 'guard_neighborhood_lights.gd'):
        path = f'scripts/jobs/{source}'
        if len(find(path + '.remap')) != 1:
            raise SystemExit(f'Missing R9 guard runtime {path}')
    print('GUARD_R9_CONTENTS_OK five_recorded_calls_and_phone_cues')
    for bank, variants in (('wood', 'abc'), ('stone', 'abcde'), ('grass', 'abc')):
        for variant in variants:
            require_ogg(f'assets/audio/street/step_{bank}_{variant}.ogg')
    for texture in ('rear_door_paint_color', 'rear_door_paint_normal', 'rear_door_paint_rough'):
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
    print(f'GUARD_SUPPLY_CONTENTS_OK models={len(active_supply)} recordings={len(supply_recordings)} oak_maps=3 courier_maps=9')


def check_atmosphere_pack(z, root):
    """Keep the star catalogue notice in the distributed binary and verify runtime data."""
    entries = z.namelist()
    notice = 'assets/jobs/guard/SCIENCE-CREDITS.txt'
    found = [n for n in entries if n == notice or n.endswith('/' + notice)]
    if len(found) != 1:
        raise SystemExit('Missing redistributed star catalogue notice')
    with z.open(found[0]) as actual, (root / notice).open('rb') as expected:
        if digest(actual) != digest(expected):
            raise SystemExit('Atmosphere notice differs from source')
    for script in ('scripts/jobs/guard_science_data.gd', 'scripts/jobs/guard_sky.gd', 'scripts/atmosphere/renderer.gd'):
        if not any(n == script + '.remap' or n.endswith('/' + script + '.remap') for n in entries):
            raise SystemExit('Missing atmosphere runtime: ' + script)
    for shader in ('scripts/atmosphere/sky_composite.gdshader', 'scripts/atmosphere/sky_integrator.gdshader', 'scripts/jobs/guard_splash.gdshader'):
        if not any(n == shader or n.endswith('/' + shader) or n == shader + '.remap' or n.endswith('/' + shader + '.remap') for n in entries):
            raise SystemExit('Missing atmosphere shader: ' + shader)
    print('ATMOSPHERE_CONTENTS_OK runtime=3 shaders=3 notice=exact')

def check_fashion_pack(z, root):
    """Use actual imported authored meshes and audio, not script-only success."""
    entries = z.namelist()
    def find(path):
        return [n for n in entries if n == path or n.endswith('/' + path)]
    for model in ('wardrobe', 'beaver-runway', 'tailoring', 'wigs', 'atelier-nocturne', 'spectators-seated'):
        path = f'assets/jobs/fashion/{model}.glb'
        imported = [n for n in entries if Path(n).name.startswith(model + '.glb-') and n.endswith('.scn')]
        if len(find(path + '.import')) != 1 or len(imported) != 1:
            raise SystemExit(f'Missing authored fashion model or import remap: {path}')
        with z.open(imported[0]) as actual, (root / '.godot/imported' / Path(imported[0]).name).open('rb') as baked:
            if digest(actual) != digest(baked):
                raise SystemExit(f'Fashion model differs from verified stage: {path}')
    # glTF importer externalizes the embedded named PBR maps. Ensure
    # all ten color/normal resources follow the exact authored hero.
    for surface in ('cloth', 'fur', 'hair', 'leather', 'tail'):
        for channel in ('color', 'normal'):
            name = f'beaver-runway_{surface}-{channel}.png'
            path = f'assets/jobs/fashion/{name}'
            images = [n for n in entries if Path(n).name.startswith(name + '-') and n.endswith('.ctex')]
            if len(find(path + '.import')) != 1 or len(images) != 1:
                raise SystemExit(f'Missing fashion PBR map/remap: {path}')
            with z.open(images[0]) as actual, (root / '.godot/imported' / Path(images[0]).name).open('rb') as baked:
                if digest(actual) != digest(baked):
                    raise SystemExit(f'Fashion PBR map differs from verified stage: {path}')
    for clip in ('itsallthesame', 'goth-rave', 'edgy-game-music', 'applause', 'boo', 'splat'):
        path = f'assets/jobs/fashion/{clip}.ogg'
        imported = [n for n in entries if Path(n).name.startswith(clip + '.ogg-') and n.endswith('.oggvorbisstr')]
        if len(find(path + '.import')) != 1 or len(imported) != 1:
            raise SystemExit(f'Missing fashion recorded audio or remap: {path}')
        with z.open(imported[0]) as actual, (root / '.godot/imported' / Path(imported[0]).name).open('rb') as baked:
            if digest(actual) != digest(baked):
                raise SystemExit(f'Fashion recording differs from verified stage: {path}')
    notice = 'assets/jobs/fashion/CREDITS.txt'
    found = find(notice)
    if len(found) != 1:
        raise SystemExit('Missing fashion CC0 audio attribution')
    with z.open(found[0]) as actual, (root / notice).open('rb') as expected:
        if digest(actual) != digest(expected):
            raise SystemExit('Fashion attribution differs from staged credits')
    for script in ('lab','contest','model'):
        if len(find(f'scripts/jobs/fashion/{script}.gd.remap')) != 1:
            raise SystemExit(f'Missing fashion runtime: {script}')
    print('FASHION_CONTENTS_OK models=6 maps=10 recordings=6 credits=exact runtime=3')

def check_mining_pack(z, root):
    """The test profession needs actual modeled assets and recorded shovel cues."""
    entries = z.namelist()
    def find(path):
        return [n for n in entries if n == path or n.endswith('/' + path)]
    for model in ('digger-hut', 'digger-door', 'digger-shovel', 'digger-site', 'check-in-terminal', 'digger-diesel-stash', 'digger-excavator', 'digger-fuel-can', 'digger-ore-bin', 'digger-ore-pile', 'digger-radar', 'digger-site-upgrade', 'digger-auger'):
        path = f'assets/jobs/mining/{model}.glb'
        meta = find(path + '.import')
        scenes = [n for n in entries if Path(n).name.startswith(model + '.glb-') and n.endswith('.scn')]
        if len(meta) != 1 or len(scenes) != 1:
            raise SystemExit(f'Missing Digger modeled asset or remap: {path}')
        local = root / '.godot/imported' / Path(scenes[0]).name
        if not local.is_file():
            raise SystemExit(f'Missing compiled Digger model: {local}')
        with z.open(scenes[0]) as actual, local.open('rb') as baked:
            if digest(actual) != digest(baked):
                raise SystemExit(f'Digger model does not match verified stage: {path}')
    for clip in ('soft_a','soft_b','soft_c','hard_a','hard_b','hard_c','excavator_idle','excavator_load','drill_motor','drill_load'):
        path=f'assets/audio/jobs/mining/{clip}.ogg'
        audio=[n for n in entries if Path(n).name.startswith(clip+'.ogg-') and n.endswith('.oggvorbisstr')]
        if len(find(path+'.import'))!=1 or len(audio)!=1:
            raise SystemExit(f'Missing Digger physical shovel recording: {path}')
    for name in ('oak_diff','oak_nor_gl','oak_rough'):
        path=f'assets/jobs/mining/shared/{name}.jpg'
        images=[n for n in entries if Path(n).name.startswith(name+'.jpg-') and n.endswith('.ctex')]
        if len(find(path+'.import'))!=1 or not images:
            raise SystemExit(f'Missing Digger shared material map: {path}')
    for suffix in ('desk-top','enamel-gray','floor-grip','panel-dark','panel-finish','tool-enamel'):
        name=f'digger-hut_{suffix}.jpg'
        path=f'assets/jobs/mining/{name}'
        images=[n for n in entries if Path(n).name.startswith(name+'-') and n.endswith('.ctex')]
        if len(find(path+'.import'))!=1 or len(images)!=1:
            raise SystemExit(f'Missing Digger hut material: {path}')
        with z.open(images[0]) as actual, (root / '.godot/imported' / Path(images[0]).name).open('rb') as baked:
            if digest(actual)!=digest(baked):
                raise SystemExit(f'Digger hut material differs from verified stage: {path}')
    for notice in ('assets/jobs/mining/CREDITS.md','assets/jobs/mining/QUARRY-ART-CREDITS.md','assets/audio/jobs/mining/DIESEL-RECORDINGS.md'):
        found=find(notice)
        if len(found)!=1:
            raise SystemExit(f'Missing Digger art/audio license credits: {notice}')
        with z.open(found[0]) as actual, (root / notice).open('rb') as expected:
            if digest(actual)!=digest(expected):
                raise SystemExit(f'Digger credits differ from verified stage: {notice}')
    print('DIGGER_CONTENTS_OK models=13 shared_oak_maps=3 hut_maps=6 recordings=10 credits=present')


def check_port_redesign_pack(z, root):
    entries=z.namelist()
    for model in ('terminal-concourse','terminal-exterior','harbor-yard'):
        path=f'assets/jobs/port_hub/{model}.glb'
        scenes=[n for n in entries if Path(n).name.startswith(model+'.glb-') and n.endswith('.scn')]
        meta=[n for n in entries if n==path+'.import' or n.endswith('/'+path+'.import')]
        if len(meta)!=1 or len(scenes)!=1:
            raise SystemExit(f'Missing redesigned waterfront mesh: {path}')
        with z.open(scenes[0]) as actual, (root / '.godot/imported' / Path(scenes[0]).name).open('rb') as baked:
            if digest(actual)!=digest(baked):
                raise SystemExit(f'Port model differs from verified stage: {path}')
    print('PORT_REDESIGN_CONTENTS_OK models=3')

def check_north_harbor_pack(z, root):
    """Check all authored harbor/audio assets, raw credits and book, exact import targets."""
    entries = z.namelist()
    def find(path):
        return [n for n in entries if n == path or n.endswith('/' + path)]
    assets = []
    for directory in ('assets/port', 'assets/jobs/port_hub', 'assets/audio/jobs/maritime'):
        assets.extend(p for p in (root / directory).rglob('*')
                      if p.is_file() and p.suffix.lower() in ('.glb', '.png', '.webp', '.ogg'))
    # Existing base recordings referenced by R5 audio, not duplicated in the new source.
    assets.extend(root / x for x in ('assets/audio/jobs/guard/watch_rain.ogg',
        'assets/audio/jobs/guard/watch_thunder.ogg',
        *(f'assets/audio/sfx/{x}.ogg' for x in ('latch','page','cloth','door')),
        *(f'assets/audio/street/step_wood_{x}.ogg' for x in 'abcdef')))
    if len(assets) < 100:
        raise SystemExit(f'Incomplete authored North Harbor asset set: {len(assets)}')
    for asset in assets:
        path = asset.relative_to(root).as_posix()
        if not asset.is_file():
            raise SystemExit('Missing approved source asset: ' + path)
        meta = find(path + '.import')
        if len(meta) != 1:
            raise SystemExit('Missing/ambiguous import metadata: ' + path)
        targets = re.findall(r'"res://([^"]+)"', z.read(meta[0]).decode('utf-8'))
        matches = [(target, entry) for target in targets if target.startswith('.godot/imported/')
                   for entry in find(target)]
        if not matches:
            raise SystemExit('Missing compiled import target: ' + path)
        for target, entry in set(matches):
            bake = root / target
            if not bake.is_file():
                raise SystemExit('Expected exact-stage imported resource absent: ' + target)
            with z.open(entry) as actual, bake.open('rb') as expected:
                if digest(actual) != digest(expected):
                    raise SystemExit('Harbor compiled asset differs from same-stage import: ' + path)
    raw = ('assets/port/CREDITS.md','assets/jobs/port_hub/CREDITS.md',
           'assets/audio/jobs/maritime/RECORDINGS.md','assets/audio/jobs/maritime/R5-AUDIO-MANIFEST.json',
           'assets/books/navigation.txt','assets/audio/CREDITS.md','assets/audio/jobs/guard/RECORDINGS.md')
    for path in raw:
        found = find(path)
        if len(found) != 1 or z.read(found[0]) != (root / path).read_bytes():
            raise SystemExit('Missing/altered raw North Harbor source notice or text: ' + path)
    scripts = [p for d in ('scripts/jobs/port_hub','scripts/jobs/maritime') for p in (root / d).rglob('*.gd')]
    scripts.extend(root / p for p in ('scripts/world/north_coast.gd','scripts/books/catalog.gd',
                                     'scripts/books/cover.gd','scripts/books/library.gd'))
    for script in scripts:
        path = script.relative_to(root).as_posix()
        if not find(path) and len(find(path + '.remap')) != 1:
            raise SystemExit('Missing actual North Harbor runtime script: ' + path)
    for shader in [p for d in ('scripts/jobs/maritime','assets/jobs/port_hub')
                   for p in (root / d).rglob('*.gdshader')]:
        path = shader.relative_to(root).as_posix()
        if not find(path) and not find(path + '.remap'):
            raise SystemExit('Missing actual North Harbor shader: ' + path)
    [project] = [n for n in entries if Path(n).name == 'project.binary']
    if b'world_30x_metropolis' not in z.read(project):
        raise SystemExit('Production package has no Metropolis world feature')
    print(f'NORTH_HARBOR_CONTENTS_OK imports={len(assets)} raw={len(raw)} runtime={len(scripts)}')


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
        for path in RETIRED_RESOURCES:
            denied.extend(find(path) + find(path + '.import') + find(path + '.remap'))
            # No other asset in the project has the same retired import name
            # and hash; assert neither metadata nor its imported payload ships.
            if path.endswith('.gd'):
                denied.extend(find(path + 'c'))
                continue
            # A generated, previously imported GLB texture may no longer
            # exist at all on a clean runner. Godot names compiled imports
            # with MD5(res://source_path); deny those exact payloads even
            # when no .import metadata exists, not other same-named assets.
            source_hash = hashlib.md5(('res://' + path).encode('utf-8')).hexdigest()
            prefix = Path(path).name + '-' + source_hash
            denied.extend(n for n in entries
                          if '/.godot/imported/' in '/' + n and Path(n).name.startswith(prefix + '.'))
            remap = root / (path + '.import')
            if remap.is_file():
                compiled = re.findall(r'"res://([.]godot/imported/[^"]+)"', remap.read_text(encoding='utf-8'))
                for target in compiled:
                    denied.extend(find(target))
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
        check_fashion_pack(z, root)
        check_guard_physical_pack(z, root)
        check_atmosphere_pack(z, root)
        check_mining_pack(z, root)
        check_port_redesign_pack(z, root)
        check_north_harbor_pack(z, root)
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
            raise SystemExit('Missing package-owned ARM64 FoolFish/Stockfish/KataGo/YaneuraOu/Fairy-Stockfish executable')
        print(f'METROPOLIS_CONTENTS_OK world_packs={len(WORLD_PACKS)} metro_resources={len(consists)}'
              f' frontier_pa={2 * len(HAMLETS)} organ_audio=4 apk_native_engines={opts.apk_built}')


if __name__ == '__main__':
    main()
