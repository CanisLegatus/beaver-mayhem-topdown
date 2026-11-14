extends RefCounted
# All fleet, ticket and simulation budgets live here.
const ROAD_WIDTH=160.0
const LANE_OFFSET=36.0
const NEAR_RADIUS=1000.0
const MID_RADIUS=1700.0
const STRATEGIC_STEP=.5
const MID_AI_INTERVAL=.25
const SIDE_CAP=12
const BATTLE_CAP=24
const GLOBAL_BATTLE_CAP=40
const VEHICLE_CAP=12
const WAVE_INTERVAL=4.0
const PASS_DURATION=300.0
const PASS_FEE=35
const WARNING_TIME=18.0
const FLEET_LIMIT=3
const MODELS={
 "spacex_supply":{"name":"Tesla Semi","asset":"vehicle_spacex_supply","capacity":0,"cargo":60,"hp":300.0,"speed":90.0,"size":Vector2(50,142),"cash":230,"wood":30,"industry":45},
 "spacex_infantry":{"name":"Tesla Cybertruck","asset":"vehicle_spacex_infantry","capacity":4,"cargo":0,"hp":200.0,"speed":170.0,"size":Vector2(46,82),"cash":140,"wood":15,"industry":30},
 "redneck_supply":{"name":"Logging supply truck","asset":"vehicle_redneck_supply","capacity":0,"cargo":50,"hp":260.0,"speed":95.0,"size":Vector2(50,116),"cash":180,"wood":40,"industry":25},
 "redneck_infantry":{"name":"Lumberjack troop truck","asset":"vehicle_redneck_infantry","capacity":8,"cargo":0,"hp":220.0,"speed":135.0,"size":Vector2(50,108),"cash":160,"wood":40,"industry":20},
 "beaver_supply":{"name":"Timber supply truck","asset":"vehicle_beaver_supply","capacity":0,"cargo":45,"hp":240.0,"speed":90.0,"size":Vector2(50,108),"cash":150,"wood":80,"industry":15},
 "beaver_infantry":{"name":"Beaver log armored carrier","asset":"vehicle_beaver_infantry","capacity":6,"cargo":0,"hp":260.0,"speed":140.0,"size":Vector2(50,96),"cash":145,"wood":65,"industry":20}}
