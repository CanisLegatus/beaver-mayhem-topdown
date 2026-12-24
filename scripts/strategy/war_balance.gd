extends RefCounted
# All fleet, ticket and simulation budgets live here.
const ROAD_WIDTH=192.0
const LANE_OFFSET=46.0
const NEAR_RADIUS=1000.0
const MID_RADIUS=1700.0
const STRATEGIC_STEP=.5
const MID_AI_INTERVAL=.25
const REINFORCEMENT_THRESHOLD=15
const OUTCAST_NON_BATTLE_CAP=12
const VEHICLE_CAP=12
const PASS_DURATION=300.0
const PASS_FEE=35
const WARNING_TIME=18.0
const BORDER_RESPONSE_DEPTH=160.0
const BORDER_RESPONSE_RANGE=340.0
const RESERVE_DELAY=30.0
const RESERVE_RETRY=15.0
const PLAYER_DEFENSE_LOSS_FRACTION=.25
const DEFENSE_QUIET=90.0
const FLEET_ACCELERATION=520.0
const FLEET_BRAKING=650.0
const FLEET_LIMIT=3
const MODELS={
 "spacex_supply":{"name":"Tesla Semi","asset":"vehicle_spacex_supply","capacity":0,"cargo":60,"hp":300.0,"speed":350.0,"size":Vector2(68,176),"cash":230,"wood":30,"industry":45},
 "spacex_infantry":{"name":"Tesla Cybertruck","asset":"vehicle_spacex_infantry","capacity":4,"cargo":0,"hp":200.0,"speed":380.0,"size":Vector2(60,112),"cash":140,"wood":15,"industry":30},
 "redneck_supply":{"name":"Logging supply truck","asset":"vehicle_redneck_supply","capacity":0,"cargo":50,"hp":260.0,"speed":350.0,"size":Vector2(66,150),"cash":180,"wood":40,"industry":25},
 "redneck_infantry":{"name":"Lumberjack troop truck","asset":"vehicle_redneck_infantry","capacity":8,"cargo":0,"hp":220.0,"speed":355.0,"size":Vector2(66,142),"cash":160,"wood":40,"industry":20},
 "beaver_supply":{"name":"Timber supply truck","asset":"vehicle_beaver_supply","capacity":0,"cargo":45,"hp":240.0,"speed":350.0,"size":Vector2(66,142),"cash":150,"wood":80,"industry":15},
 "beaver_infantry":{"name":"Beaver log armored carrier","asset":"vehicle_beaver_infantry","capacity":6,"cargo":0,"hp":260.0,"speed":365.0,"size":Vector2(68,130),"cash":145,"wood":65,"industry":20}}

# v0.9.1 motion budgets: commands, impulses and emergency movement are independent.
const IMPACT_LIMIT=320.0
const IMPACT_DECELERATION=850.0
const LOG_KNOCKBACK=220.0
const CIVILIAN_ESCAPE_SPEED=235.0
const UNIT_MOTION={
 "beaver":{"patrol":70.0,"combat":170.0,"sprint":280.0,"dodge":365.0},
 "lumberjack":{"patrol":70.0,"combat":158.0,"sprint":275.0,"dodge":330.0},
 "engineer":{"patrol":72.0,"combat":139.0,"sprint":207.0,"dodge":245.0},
 "musk":{"patrol":60.0,"combat":100.0,"sprint":175.0,"dodge":230.0},
 "outcast":{"patrol":92.0,"combat":210.0,"sprint":220.0,"dodge":310.0},
 "outcast_leader":{"patrol":105.0,"combat":242.0,"sprint":265.0,"dodge":310.0},
 "elder":{"patrol":110.0,"combat":190.0,"sprint":260.0,"dodge":300.0},
 "raskolnikov":{"patrol":115.0,"combat":205.0,"sprint":280.0,"dodge":325.0}}

# Cooperative main-thread work limits; one indivisible step may exceed the time slice.
const STREAM_BUDGET_US=2000
const PRESENTATION_BUDGET_US=1200
const PRESENTATION_SPAWN_CAP=4
const NAV_QUERY_CAP=6
const VEHICLE_SHOVE_SPEED=180.0
const VEHICLE_SHOVE_IMPULSE=160.0
const ABSTRACT_ROUTE_CAP=4
# Leave CPU capacity for the scene, rendering and audio on mobile.
const CHUNK_WORKERS=2
const CIVIL_ROUTE_WORKERS=3
const ARMY_ROUTE_WORKERS=ABSTRACT_ROUTE_CAP
# Deferred strategic work shares one main-thread slice; local collision,
# navigation, chunk streaming, and presentation retain their own budgets.
const STRATEGY_BACKGROUND_FRAME_US=1600
const SOLDIER_ROUTE_FRAME_US=950
const CIVIL_ROUTE_FRAME_US=1100
const FLEET_ROUTE_FRAME_US=650
const RESERVE_ROUTE_FRAME_US=850
const SUPPLY_FRAME_US=650
const PATROL_FRAME_US=650
const RESIDENT_FRAME_US=850
