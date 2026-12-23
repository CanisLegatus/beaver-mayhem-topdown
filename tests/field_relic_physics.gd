extends SceneTree
# Integration with real Godot Area2D/StaticBody2D/CharacterBody2D and a rendered VFX layer.
const Driver=preload("res://scripts/equipment/relic_driver.gd")
class Sound:
 extends RefCounted
 var played:=0
 func play_sfx(_s):played+=1
class Session:
 extends Node2D
 var selected_room;var mode:="playing";var world;var strategy;var indoor_room_shots;var indoor_encounter;var damage_level:=0;var sound=Sound.new()
 func physics_space():return get_world_2d().direct_space_state
 func indoor_field_room():return selected_room
 func simulating():return true
 func line_clear(a,b,inside):
  var q=PhysicsRayQueryParameters2D.create(a,b,1);q.hit_from_inside=inside
  return physics_space().intersect_ray(q).is_empty()
class TestRoom:
 extends Control
 const WORLD_PER_UNIT=2.
 var avatar:=Vector2(95,65)
class TestEncounter:
 extends RefCounted
 var _inside:Dictionary={}
 func _wall_fraction(_room,_a,_b):return 2.
 func _walkable(_room,_at):return true
class Hero:
 extends CharacterBody2D
 var game;var dead:=false;var faction:="player";var operation_id:=""
class Rival:
 extends StaticBody2D
 var hp:=200;var shove:=Vector2.ZERO;var who:="";var hurt_radius:=9.
 func damage(n):hp-=n
 func can_take_hit(n):return hp>0 and n>0
 func targetable():return hp>0
 func record_attacker(s):who=s
 func receive_impulse(v):shove=v
var fails:=0;var checks:=0
func ck(v,t):
 checks+=1
 if not v:fails+=1;printerr("FAIL ",t)
func shape(body,rad):
 var s=CollisionShape2D.new();s.shape=CircleShape2D.new();s.shape.radius=rad;body.add_child(s)
func _initialize():call_deferred("run")
func run():
 var g=Session.new();root.add_child(g);g.world=g
 var hero=Hero.new();hero.game=g;hero.collision_layer=2;hero.collision_mask=1;shape(hero,10);g.add_child(hero)
 var near=Rival.new();near.collision_layer=4;near.position=Vector2(70,0);shape(near,9);g.add_child(near)
 var wall=StaticBody2D.new();wall.collision_layer=1;wall.position=Vector2(100,0);shape(wall,11);g.add_child(wall)
 var behind=Rival.new();behind.collision_layer=4;behind.position=Vector2(128,0);shape(behind,9);g.add_child(behind)
 await physics_frame;await physics_frame
 var fx=Driver.for_player(hero)
 ck(fx.cast("horn",Vector2.RIGHT),"arc HUD action accepted")
 ck(near.hp<200 and near.shove.length()>0 and near.who=="player","real collider registers shove + damage")
 ck(behind.hp==200,"wall protects second collider")
 ck(fx.paint.get_parent()==g and fx.paint.z_index==8,"visible effect in actual world layer")
 ck(fx.cast("arc",Vector2.RIGHT) and not fx.cast("arc",Vector2.RIGHT),"repeat input blocked per relic")
 ck(behind.hp==200,"arc cannot chain across wall")
 var adjusted:float=fx.adjust_recovery("arc",.10,2,1.4)
 ck(is_equal_approx(adjusted,.52/1.2*1.4) and is_equal_approx(fx.core.ready_at.arc-fx.core.clock,adjusted),"upgrades and Jigota exhaustion share one cooldown")
 ck(g.sound.played==2,"no double sound for rejected input")
 ck(Driver.for_player(hero)==fx,"one actor-owned controller")
 fx.cast("willow",Vector2.RIGHT);for i in 18:await physics_frame
 ck(fx.core.anchor!=null,"tether physically attaches")
 fx.cast("willow",Vector2.RIGHT);for i in 20:await physics_frame
 ck(hero.position.x>10 and hero.position.x<89,"player collider advances but never crosses blocker")
 var interior=TestRoom.new();g.add_child(interior)
 var plane=Node2D.new();interior.add_child(plane)
 var effects=Node2D.new();plane.add_child(effects);effects.scale=Vector2(1.5,1.5)
 g.indoor_room_shots=effects;g.selected_room=interior;g.indoor_encounter=TestEncounter.new();g.mode="home"
 hero.process_mode=Node.PROCESS_MODE_DISABLED
 var outdoors:Vector2=hero.position
 ck(fx.cast("willow",Vector2.UP),"real driver casts in room while street actor suspended")
 for i in 28:await physics_frame
 ck(fx.core.anchor!=null and fx.paint.get_parent()==plane and fx.paint.scale.is_equal_approx(Vector2.ONE*.75),"room time runs, scene transform matches shot layer")
 ck(fx.cast("willow",Vector2.UP),"second activation works while world is disabled")
 for i in 12:await physics_frame
 ck(interior.avatar.y<65 and outdoors.is_equal_approx(hero.position),"room yank moves room avatar only")
 g.mode="playing";g.selected_room=null;hero.process_mode=Node.PROCESS_MODE_INHERIT
 await physics_frame;await physics_frame
 ck(fx.core.active.is_empty() and not is_instance_valid(fx.paint),"leaving interior discards room effects")
 fx.cast("horn",Vector2.RIGHT)
 hero.dead=true;await physics_frame;await physics_frame
 ck(not fx.is_physics_processing() and fx.core.active.is_empty(),"no lingering attack on death")
 print("FIELD RELIC PHYSICS: ",checks-fails,"/",checks)
 g.queue_free();quit(1 if fails else 0)

