extends RefCounted
const PLAYER_HP=75
const PLAYER_SPEED=230.0
const LOG_DAMAGE=28
const FIRE_INTERVAL=0.22
const ENEMIES={
 "lumberjack":{"hp":44,"speed":158.0,"range":255.0,"damage":38,"melee":90,"cooldown":0.9,"windup":0.38,"vision":480.0},
 "engineer":{"hp":84,"speed":125.0,"range":440.0,"damage":34,"cooldown":1.15,"windup":0.34,"vision":520.0},
 "musk":{"hp":190,"speed":100.0,"range":480.0,"damage":62,"cooldown":2.25,"windup":0.6,"vision":540.0}
}
const SPEEDS={"log":720.0,"axe":480.0,"blueprint":590.0,"rocket":55.0}
const TURN_RATE=6.0
const ROCKET_IGNITE=0.12
const ROCKET_GUIDE=0.22
const ROCKET_LOCK=1.10
const ROCKET_SPEED=490.0
const ROCKET_ACCEL=650.0
const PRICES={"heal":15,"damage":25,"rate":30}
const MAX_UPGRADES=4
