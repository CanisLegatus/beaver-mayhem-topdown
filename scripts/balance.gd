extends RefCounted
const PLAYER_HP = 75
const PLAYER_SPEED = 230.0
const LOG_DAMAGE = 28
const FIRE_INTERVAL = 0.22
const ENEMIES = {
 "lumberjack": {"hp":24,"speed":105.0,"range":210.0,"damage":22,"cooldown":1.6,"windup":0.65},
 "engineer": {"hp":55,"speed":85.0,"range":390.0,"damage":18,"cooldown":2.0,"windup":0.7},
 "musk": {"hp":120,"speed":75.0,"range":450.0,"damage":32,"cooldown":3.4,"windup":0.95}
}
