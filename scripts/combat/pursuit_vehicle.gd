extends Node2D
const B=preload("res://scripts/balance.gd")
var manager
var game
var group_id=""
var passengers=[]
var route=PackedVector2Array()
var index=0
var age=0.0
var direction=Vector2.UP
var blocked_time=0.0
var deployed=false
var depart_time=0.0
var refresh=3.0
var visual:Sprite2D
func setup(owner_manager,group,ids,path):
 manager=owner_manager;game=manager.game;group_id=group;passengers=ids.duplicate();route=path
 position=route[0];index=1;z_index=2000
 visual=Sprite2D.new();visual.texture=game.assets.get_texture("cybertruck");visual.scale=Vector2.ONE*(180.0/visual.texture.get_width());add_child(visual)
func _physics_process(dt):
 if is_queued_for_deletion() or game.mode!="playing" or get_parent()!=game.world:return
 if not manager.groups.has(group_id):queue_free();return
 age+=dt;refresh-=dt
 visible=position.distance_to(game.player.position)<1600
 if age<1.2:queue_redraw();return
 if deployed:
  depart_time+=dt
  if depart_time>5:queue_free();return
 elif refresh<=0 and index<route.size():
  refresh=3
  var updated=manager.road.route(position,manager.groups[group_id].transport_target)
  if updated.size()>1 and updated[updated.size()-1].distance_to(route[route.size()-1])>500:
   route=updated;index=0
 if index>=route.size():
  if not deployed:disembark()
  else:queue_free()
  return
 var goal=route[index]
 if position.distance_to(goal)<8:index+=1;return
 direction=(goal-position).normalized()
 var next=position.move_toward(goal,B.PURSUIT_CAR_SPEED*dt)
 var clear=not game.level.blocked(next,36)
 for offset in [-24,0,24]:
  if not game.line_clear(position+direction.orthogonal()*offset,next+direction*72+direction.orthogonal()*offset):clear=false
 if not clear:
  blocked_time+=dt
  if blocked_time>3:
   if not deployed:disembark()
   else:queue_free()
  queue_redraw();return
 blocked_time=0
 var rel=game.player.position-position
 if absf(rel.cross(direction))<36 and rel.dot(direction)>-72 and rel.dot(direction)<position.distance_to(next)+72:game.player.damage(9999)
 position=next;visual.rotation=direction.angle()+PI/2
 for id in passengers:manager.members[id].position=position
 queue_redraw()
func disembark():
 # Same saved identities/HP, visible unloading is intentional and warned by the car.
 var remaining=[]
 for i in range(passengers.size()):
  var id=passengers[i]
  if manager.members[id].dead:continue
  var desired=position+direction.orthogonal()*(75 if i%2==0 else -75)+direction*(int(i/2)*48-24)
  var pos=desired if not game.level.blocked(desired,22) else game.fields.free_position(desired,22)
  var actor=null
  if pos!=Vector2.ZERO:actor=manager.materialize(id,pos,true)
  if actor:
   manager.members[id].vehicle=null;actor.cooldown=maxf(actor.cooldown,1.0)
   actor.charge_clock=maxf(actor.charge_clock,2.0)
  else:remaining.append(id)
 passengers=remaining
 if not passengers.is_empty():return # Capacity or obstructed exits: retry, never discard passengers.
 deployed=true
 game.sound.play_sfx("radio")
 var end=manager.road.graph.get_point_position(manager.road.nearest(position-direction*900))
 route=manager.road.route(position,end);index=1
func _exit_tree():
 if not is_instance_valid(manager):return
 for id in passengers:
  if manager.members.has(id):manager.members[id].vehicle=null;manager.members[id].position=position
func _draw():
 if age<2.0 or not deployed:
  draw_string(ThemeDB.fallback_font,Vector2(-80,-105),"PURSUIT — CLEAR THE ROAD",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffd394"))
 var side=direction.orthogonal()*24
 for offset in [-side,side]:
  draw_colored_polygon(PackedVector2Array([direction*70+offset,direction*185+offset+side*.7,direction*185+offset-side*.7]),Color(1,.9,.6,.12))
