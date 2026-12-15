extends SceneTree

const Adapter=preload("res://scripts/interiors/pursuit_room.gd")
const Room=preload("res://scripts/interiors/room.gd")
const Home=preload("res://scripts/home/room.gd")
const House=preload("res://scripts/home/state.gd")
const Balance=preload("res://scripts/balance.gd")
class Enemy extends Node2D:
 var kind:="lumberjack"
 var hp:=150
 var dead:=false
 var frames:Array[Texture2D]=[]
 var outfit_texture:Texture2D
class SilentSound:
 var doors:=0
 func play_sfx(name:String)->void:
  if name=="door":doors+=1
class Fixture:
 var sound:=SilentSound.new()
var checks:=0
var failures:=0
var hit:Array=[]
var shots:=0
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  push_error(what)
func _initialize()->void:call_deferred("run")
func hit_player(source:Node2D,damage:int)->void:hit.append([source,damage])
func spend()->bool:
 shots+=1
 return true
func hurt(actor:Enemy,amount:int)->void:actor.hp-=amount
func advance(adapter,seconds:float)->void:
 for i in range(ceili(seconds*40.0)):adapter.advance(.025)
func run()->void:
 var room:=Room.new()
 room.game=Fixture.new()
 room.plan={"width":4,"height":3,"entry":Vector2i(0,1),"floors":[]}
 for i in range(12):room.plan.floors.append("floor")
 room.solids[Vector2i(1,1)]=true
 var inside:=Adapter.new()
 inside.mount(room,false,hit_player)
 var a:=Enemy.new();root.add_child(a)
 var b:=Enemy.new();root.add_child(b)
 room.avatar=room._centre(Vector2i(2,1))
 check(inside.admit(a) and not inside.admit(b),"Only one original actor can occupy the real inside threshold")
 check(inside.admit(a) and inside.occupants()==[room._centre(room.plan.entry)],"Repeated admit can't duplicate an actor")
 advance(inside,.18)
 check(hit.is_empty() and inside.occupants()[0].distance_to(room.avatar)>75.0,"Crossing doesn't deal instant damage or move the actor to the player")
 check(inside.shoot(inside.occupants()[0],spend,hurt) and shots==1 and a.hp==150,"Furniture blocks damage but misses consume cooldown")
 advance(inside,.80)
 var before:Vector2=inside.occupants()[0]
 check(before.y!=room._centre(room.plan.entry).y and before.x>room._centre(room.plan.entry).x,"Generic room path visibly turns around furniture")
 advance(inside,1.30)
 check(hit.size()==1 and hit[0]==[a,Balance.ENEMIES.lumberjack.melee],"Approach and telegraph land original enemy's melee")
 var health:=a.hp
 check(inside.shoot(inside.occupants()[0],spend,hurt) and shots==2 and a.hp==health-Balance.LOG_DAMAGE,"Counterattack spends once and damages the original actor")
 var toward:=Vector2(room.avatar).direction_to(inside.occupants()[0])
 check(inside.shoot_direction(-toward,spend,hurt) and shots==3 and a.hp==health-Balance.LOG_DAMAGE,"Touch stick pointed away misses")
 check(inside.shoot_direction(toward,spend,hurt) and shots==4 and a.hp==health-2*Balance.LOG_DAMAGE,"Touch stick uses the same actual enemy health, ammo and damage")
 inside.mount(room,false,hit_player,true)
 check(inside.occupants().size()==1,"Same-interior panel remount can preserve its active chaser")
 a.dead=true
 advance(inside,.10)
 check(inside.occupants().is_empty(),"Death removes local presentation without respawning")
 room.plan.entry=Vector2i(0,1)
 room.solids.clear()
 room.avatar=room._centre(Vector2i(1,1))
 var pivot:=Vector2(Room.TILE,Room.TILE)
 var leaf:={"pivot":pivot,"closed":Vector2(0,Room.TILE),"normal":Vector2.RIGHT,"mid":pivot+Vector2(0,Room.TILE/2.0),"goal":0.0,"angle":0.0,"held":0.0}
 room.door_leaves=[leaf]
 hit.clear()
 check(inside.admit(b),"Next actor can now enter at the free threshold")
 advance(inside,.9)
 check(hit.is_empty() and absf(leaf.goal)>1.0 and room.game.sound.doors==1,"Approaching pursuer opens the real door leaf but can't hit through it")
 leaf.angle=leaf.goal
 advance(inside,1.3)
 check(hit.size()==1 and hit[0][0]==b,"Pursuer passes the opened doorway, then attacks")
 inside.clear();room.free();a.free();b.free()
 var home:=Home.new()
 home.avatar=home.cell_center(House.ENTRY)
 var house_actor:=Enemy.new();root.add_child(house_actor)
 inside.mount(home,true,hit_player)
 check(inside.admit(house_actor),"Player occupying the house entry does not block all legal arrival")
 var admitted:Vector2=inside.occupants()[0]
 check(admitted.distance_to(home.avatar)>=Adapter.MIN_SPACING and House.connects(House.ENTRY,home._cell(admitted)),"Family home arrival stays adjacent and never overlaps the player")
 check(inside.shoot(admitted,spend,hurt) and house_actor.hp<150,"The actual occupied threshold allows an immediate clear counterattack")
 var valid:=false
 for d:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
  var to:=House.ENTRY+d
  if House.connects(House.ENTRY,to):
   var path:PackedVector2Array=inside._house_route(home,House.ENTRY,to)
   valid=path==PackedVector2Array([home.cell_center(to)])
   break
 check(valid,"Family home route obeys the actual floor graph")
 inside.clear();home.free();house_actor.free()
 print("INTERIOR_PURSUIT_ROOM checks=",checks," failures=",failures)
 quit(1 if failures else 0)
