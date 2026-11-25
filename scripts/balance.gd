extends RefCounted
const ROADSTER_WIDTH=170.0
const PLAYER_HP=75
const PLAYER_SPEED=230.0
const LOG_DAMAGE=44
const FIRE_INTERVAL=0.52
const ENEMIES={
 "beaver":{"hp":75,"speed":155.0,"range":380.0,"damage":32,"melee":30,"cooldown":1.0,"windup":0.3,"vision":540.0},
 "lumberjack":{"hp":150,"speed":158.0,"range":315.0,"damage":12,"melee":80,"cooldown":1.25,"windup":0.7,"vision":480.0},
 "engineer":{"hp":84,"speed":139.0,"range":440.0,"damage":8,"cooldown":.71,"windup":.24,"vision":520.0},
 "elder":{"hp":850,"speed":190.0,"range":500.0,"damage":55,"melee":65,"cooldown":2.0,"windup":.8,"vision":600.0},
 "raskolnikov":{"hp":750,"speed":205.0,"range":500.0,"damage":60,"melee":75,"cooldown":2.0,"windup":.8,"vision":600.0},
 "outcast":{"hp":85,"speed":210.0,"range":58.0,"damage":13,"cooldown":.46,"windup":.23,"vision":630.0},
 "outcast_leader":{"hp":480,"speed":242.0,"range":495.0,"damage":25,"cooldown":1.12,"windup":.30,"vision":650.0},
 "musk":{"hp":190,"speed":100.0,"range":480.0,"damage":62,"cooldown":2.25,"windup":0.6,"vision":540.0}
}
const SHOT_DAMAGE={"log":LOG_DAMAGE,"axe":12,"blueprint":8,"rocket":62,"mist":ENEMIES.outcast_leader.damage}
# Physical faction combat. Player-facing weapon damage remains on SHOT_DAMAGE.
const TROOP_SHOT_DAMAGE={"log":23,"axe":17,"blueprint":16}
const TROOP_BLUEPRINT_FAN=9
const TROOP_LUMBER_MELEE=39
const TROOP_LUMBER_CHARGE=36
const TROOP_OUTCAST_CLAW=20
const SPEEDS={"log":720.0,"axe":650.0,"blueprint":640.0,"rocket":55.0,"mist":515.0}
const TURN_RATE=6.0
const ROCKET_IGNITE=0.12
const ROCKET_GUIDE=0.22
const ROCKET_LOCK=1.10
const ROCKET_SPEED=490.0
const ROCKET_ACCEL=650.0
const PRICES={"heal":15,"damage":25,"rate":30}
const MAX_UPGRADES=4

# All v0.3 combat budgets and timing live here.
const CAMERA_ZOOM=0.82
const LOG_IMPULSE=470.0
const RECOIL_IMPULSE=95.0
const RATE_STEP=0.10
const DASH_SPEED=460.0
const DASH_TIME=0.22
const EVADE_COOLDOWN=2.5
const REFLECT_CHANCE=0.32
const REFLECT_COOLDOWN=4.0
const CHARGE_WINDUP=0.60
const TROOP_CHARGE_WINDUP=0.65
const CHARGE_SPEED=750.0
const CHARGE_TIME=0.40
const CHARGE_RECOVER=0.85
const CHARGE_COOLDOWN=8.0
const TURRET_COOLDOWN=8.0
const DRONE_COOLDOWN=10.0
const BLUEPRINT_FAN_DAMAGE=4
const AXE_WINDUP=.38
const TURRET_RANGE=650.0
const TURRET_ABANDON_RANGE=800.0
const TURRET_ABANDON_TIME=12.0
const DEPLOYABLE_CAP=28
const HAZARD_CAP=32
const ENEMY_CAP=64
const REINFORCEMENT_CARS=2
const REINFORCEMENT_WAVES=2
const REINFORCEMENT_COOLDOWN=30.0
const ORBITAL_COOLDOWN=17.0
const SHIELD_COOLDOWN=19.0
const FIRE_LIFETIME=4.0
const FIRE_TICK=0.6
const FIRE_DAMAGE=5

# v0.4 persistent squads and pursuit budgets.
const SPRINT_SPEED=315.0
const SPRINT_ATTACK_RECOVERY=.45
const PATROL_SPEED=70.0
const ALARM_RADIUS=550.0
const NEAR_MISS_RADIUS=105.0
const CAR_DISTANCE=1250.0
const PURSUIT_TICK=.25
const PURSUIT_CAR_CAP=2
const PURSUIT_CAR_SPEED=440.0
const PURSUIT_CAR_COOLDOWN=24.0
const PURSUIT_RIDES_PER_GROUP=2

const PLAYER_HIT_GRACE=.18

const GROUP_SIZES=[Vector2i(1,3),Vector2i(4,7),Vector2i(8,12)]
const GROUP_WEIGHTS=[.50,.35,.15]
const ENCOUNTER_CHANCE={"forest":.18,"field":.28,"town":.35,"suburb":.55,"camp":.65,"junkyard":.60,"spacex":.85}
