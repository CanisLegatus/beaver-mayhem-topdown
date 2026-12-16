extends SceneTree
# Automated viewport input, not a physical device. A normal generated room
# is entered through its real street HUD. Only initial street setup is fixed.
const Game=preload("res://scripts/game.gd")
const Layout=preload("res://scripts/interiors/layout.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const Projectile=preload("res://scripts/projectile.gd")
var checks:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL indoor weapon: ",what)
func _frames(n:=1)->void:
 for _i in n:await process_frame
func _physics(n:=1)->void:
 for _i in n:await physics_frame
func _touch(at:Vector2,down:bool,id:=17)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id;e.position=at;e.pressed=down
 root.push_input(e,true);await _physics()
func _drag(from:Vector2,to:Vector2,id:=17)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id;e.position=to;e.relative=to-from;e.screen_relative=e.relative
 root.push_input(e,true);await _physics()
func _room_plan_allows_lane(p:Dictionary,seed:int)->bool:
 var layout:=Layout.generate(seed,str(p.id),str(p.kind))
 var blocked:Dictionary={}
 for prop:Dictionary in layout.props:
  if prop.get("solid",true):
   for xy:Vector2i in prop.get("cells",[prop.cell]):blocked[xy]=true
 for i in range(1,5):
  var xy:Vector2i=layout.entry+Vector2i.UP*i
  if layout.floors[xy.y*layout.width+xy.x]=="" or blocked.has(xy) or xy in layout.doors:return false
 return true
func _find_street(g)->Dictionary:
 var candidates:Array=g.building_portals.by_id.values()
 candidates.sort_custom(func(a,b):return Vector2(a.door).distance_squared_to(g.player.position)<Vector2(b.door).distance_squared_to(g.player.position))
 for p:Dictionary in candidates:
  if not p.kind in ["house","cottage","workshop","barn","lodge","cabin"] or Vector2(p.door).distance_to(g.level.home_site.door)<130.:continue
  if not _room_plan_allows_lane(p,g.world_seed):continue
  g.player.position=p.approach
  g.level.stream_at(g.player.position,true)
  g.camera.reset_smoothing();g.camera.force_update_scroll()
  await _physics(2);await _frames()
  g.camera.force_update_scroll()
  g.external_action_age=0.
  var actual:Dictionary=g.nearby_building()
  if actual.get("id","")!=p.id or g.can_enter_home() or g.nearby_npc()!=null:continue
  for angle:float in [0.,-.35,.35,-.67,.67,-1.]:
   var from:Vector2=actual.approach+Vector2(actual.normal).rotated(angle)*155.
   if g._door_pursuit_segment(from,actual.approach,16.0) and g._visible_before_entry(g.player.position,from):
    var enemy=g.create_enemy("lumberjack",from)
    enemy.faction="bandits";enemy.set_physics_process(false)
    if g._pursuit_candidate(enemy):return {"portal":actual,"enemy":enemy,"from":from}
    enemy.queue_free()
 return {}
func _shot_count(n:Node,kind:String)->int:
 var count:=0
 for c:Node in n.get_children():
  if c.get_script()==Projectile and c.kind==kind:count+=1
  count+=_shot_count(c,kind)
 return count
func _mouse(at:Vector2,down:bool)->void:
 var event:=InputEventMouseButton.new()
 event.position=at;event.global_position=at;event.pressed=down;event.button_index=MOUSE_BUTTON_LEFT
 root.push_input(event,true)
func _parity_input(g,holder:Node2D,source:Vector2,aim:Vector2,world_per_unit:float,touch:=false)->Array:
 var at:Vector2=(holder.get_global_transform_with_canvas()*(source+aim*130.0/world_per_unit))
 var start:Vector2=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(true)
 if not touch:
  _check(root.get_visible_rect().has_point(at) and not g.view.blocks_gameplay(at),"desktop aim does not land on the HUD at "+str(at))
  _mouse(at,true)
 else:
  _check(not g.view.blocks_gameplay(start),"native stick center is not masked by HUD at "+str(start))
  await _touch(start,true,23);await _drag(start,start+aim*44.,23)
 var seen:Dictionary={}
 for f in 100:
  for shot:Node2D in holder.get_children():
   if shot.get_script()==Projectile and shot.kind=="log" and not seen.has(shot.get_instance_id()):
    seen[shot.get_instance_id()]=[f,shot.speed,shot.direction]
  await _physics()
 if not touch:_mouse(at,false)
 else:await _touch(start+aim*44.,false,23)
 await _physics(42)
 var all:Array=seen.values()
 _check(all.size()>=3,"same owner launched consecutive real logs with "+("touch" if touch else "mouse"))
 var gaps:Array=[]
 for i in range(1,all.size()):
  gaps.append(all[i][0]-all[i-1][0])
  _check(all[i][1]==720.0 and Vector2(all[i][2]).dot(aim)>.98,"original log speed/direction rather than room hitscan")
 return gaps

func _parity_dash(g,aim:Vector2)->float:
 # Independently reset the fixture to identical stamina/cooldown; this avoids
 # conflating the comparison with the intended 19–29 seconds of recharge.
 g.player.locomotion.stamina=g.player.locomotion.MAX_STAMINA
 g.player.locomotion.cooldown=0.0
 var start:Vector2=g.view.hud.get_global_transform_with_canvas()*g.view.hud.stick_home(false)
 await _touch(start,true,31);await _drag(start,start+aim*44.,31)
 var before:float=g.player.locomotion.stamina
 var key:=InputEventKey.new()
 key.keycode=KEY_SPACE;key.physical_keycode=KEY_SPACE;key.pressed=true
 root.push_input(key,true)
 var cost:float=before-g.player.locomotion.stamina
 if g.jigota_charge.exhausted():
  _check(g.player.locomotion.dodge_left<=0. and cost==0.,"empty charge rejects dash without spending")
 else:
  _check(g.player.locomotion.dodge_left>0. and is_equal_approx(cost,float(g.player.locomotion.DODGE_COST)),"same player dash opens and spends real stamina; actual "+str(cost))
 key.pressed=false;root.push_input(key,true)
 await _touch(start+aim*44.,false,31)
 return cost

func _wall_probe(g,room:Control,holder:Node2D)->void:
 var origin:Vector2=room.avatar
 var direction:=Vector2.ZERO
 var wall_at:=Vector2.INF
 for candidate:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
  var end:=origin+candidate*180.
  var cut:float=g.indoor_encounter._wall_fraction(room,origin,end)
  var at:=origin.lerp(end,cut)
  if origin.distance_to(at)<16.0 or origin.distance_to(at)>75.0:continue
  var blocked_before:=false
  for id:String in room.person_slots:
   var target:Vector2=room._centre(room.plan.anchors[room.person_slots[id]])
   if Geometry2D.segment_intersects_circle(origin,at,target,12.0)>=0.0:blocked_before=true
  if not blocked_before:
   direction=candidate;wall_at=at;break
 _check(direction!=Vector2.ZERO,"fixture exposes an actual wall across a clear near lane")
 if direction==Vector2.ZERO:return
 var pos:Vector2=holder.get_global_transform_with_canvas()*(origin+direction*70.)
 _check(not g.view.blocks_gameplay(pos),"wall test aims through native scene, not a HUD control")
 _mouse(pos,true);_mouse(pos,false)
 var impact:=Vector2.INF
 for _i in 28:
  if not g.indoor_encounter._marks.is_empty():
   impact=g.indoor_encounter._marks[-1].point
   break
  await _physics()
 _check(impact.is_finite() and impact.distance_to(wall_at)<1.5,"actual flying log stops at physical wall")
 _check(g.shots.get_child_count()==0,"wall impact stays in this room")
 var leaf:Dictionary=room.door_leaves[0]
 var cross:Vector2=leaf.mid
 var axis:Vector2=leaf.normal
 var closed:float=g.indoor_encounter._wall_fraction(room,cross-axis*10.,cross+axis*10.)
 var old_angle:float=leaf.angle
 leaf.angle=PI*.5
 var open:float=g.indoor_encounter._wall_fraction(room,cross-axis*10.,cross+axis*10.)
 leaf.angle=old_angle
 _check(closed<=1.0 and open>1.0,"same projectile query blocks the current closed leaf and passes the open gap")

func _parity(g,street:Dictionary)->void:
 street.enemy.queue_free()
 var aim:Vector2=street.portal.normal
 g.rate_level=2
 g.jigota_charge.refill()
 if "exhausted" in OS.get_cmdline_user_args():g.jigota_charge.expires_at=g.jigota_charge.now()-1.0
 var outside:=await _parity_input(g,g.shots,g.player.position,aim,1.0)
 var street_touch:=await _parity_input(g,g.shots,g.player.position,aim,1.0,true)
 var cost:=await _parity_dash(g,aim)
 await _physics(35)
 # Ordinary room entry uses real HUD, not the direct room mount hook.
 g.player.position=street.portal.approach
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 await _physics(9);g.external_action_age=0.;await _frames(5)
 await FieldTap.tap(g.view.hud.interact)
 _check(g.mode=="building","parity uses actual ordinary room HUD")
 if g.mode!="building":return
 var room:Control=g.separated
 await _physics(10)
 var holder:Node2D=g.indoor_room_shots
 await _wall_probe(g,room,holder)
 await _physics(42)
 var room_mouse:=await _parity_input(g,holder,room.avatar,Vector2.UP,room.WORLD_PER_UNIT)
 var room_touch:=await _parity_input(g,holder,room.avatar,Vector2.UP,room.WORLD_PER_UNIT,true)
 print("Fire gap frames street mouse ",outside," touch ",street_touch," room mouse ",room_mouse," touch ",room_touch)
 var gaps_ok:=not outside.is_empty() and not street_touch.is_empty() and not room_mouse.is_empty() and not room_touch.is_empty()
 var expected:=roundi(60.0*.52/1.2*(1.4 if g.jigota_charge.exhausted() else 1.0))
 for gaps:Array in [outside,street_touch,room_mouse,room_touch]:
  for dt:int in gaps:gaps_ok=gaps_ok and absi(dt-expected)<=1
 _check(gaps_ok,"upgraded cooldown uses the same fixed-step cycle in both spaces and input modes")
 var at:Vector2=holder.get_global_transform_with_canvas()*(Vector2(room.avatar)+Vector2.UP*65.)
 _mouse(at,true);_mouse(at,false)
 await _physics(2)
 _check(g.player.cooldown>0. and _shot_count(room,"log")==1,"zero-frame physical click creates exactly one real log")
 await _physics(70) # street dodge cooldown is .9s, independent of doors
 var home:=await _parity_dash(g,Vector2.UP)
 _check(is_equal_approx(home,cost),"identical stamina delta with mixed touch + keyboard")
 var active_outside:Vector2=g.player.position
 await _physics(28)
 _check(g.player.position.is_equal_approx(active_outside),"indoor dash never moves outdoor body")
 _check(g.shots.get_child_count()==0,"no indoor or leaked projectiles attached to the street")
 await _physics(42)
 var focus_at:Vector2=holder.get_global_transform_with_canvas()*(Vector2(room.avatar)+Vector2.UP*65.)
 _mouse(focus_at,true)
 root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
 _mouse(focus_at,false)
 await _physics(4)
 _check(not g.controls.firing() and g.player.cooldown<=0. and _shot_count(room,"log")==0,"blur cancels a stale mouse pulse without firing")


func _run()->void:
 var args:=OS.get_cmdline_user_args()
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 var g:=Game.new()
 root.add_child(g);await _frames(3)
 g.start_level(42,8);g.resume();g.sound.muted=true
 var street:=await _find_street(g)
 _check(not street.is_empty(),"ordinary generated room with live hostile line to the approach")
 if street.is_empty():quit(1);return
 if "parity" in args:
  await _parity(g,street)
  print("Indoor/outdoor weapon parity: ",checks," checks, ",failures," failures.")
  g.queue_free();await _frames();quit(1 if failures>0 else 0);return
 var from:Vector2=street.from
 print("Fixture portal ",street.portal.id," type ",street.portal.kind," street point ",street.portal.approach)
 await _physics(3)
 await FieldTap.tap(g.view.hud.interact)
 _check(g.mode=="building" and g.active_portal.id==street.portal.id,"actual field HUD enters expected ordinary room")
 if g.mode!="building":quit(1);return
 var room:Control=g.separated
 var outside:=Vector2(g.player.position)
 var initial:Vector2=room.avatar
 var start:=Vector2(185,390)
 await _touch(start,true);await _drag(start,start-Vector2(0,51))
 await _physics(42);await _touch(start-Vector2(0,51),false)
 _check(room.avatar.y<initial.y-50.,"native stick walked the real hallway")
 var max_axes:=0
 var max_distance:=0.
 var admitted:=false
 var hit_at_range:=false
 var previous_hp:int=g.player.hp
 var damage_sequence:Array[int]=[]
 for _i in 960:
  if not is_instance_valid(room) or g.mode!="building":break
  max_axes=maxi(max_axes,_shot_count(room,"axe"))
  if g.indoor_encounter!=null and not g.indoor_encounter.occupants().is_empty():
   admitted=true
   var dist:float=room.avatar.distance_to(g.indoor_encounter.occupants()[0])*room.WORLD_PER_UNIT
   max_distance=maxf(max_distance,dist)
   if g.player.hp<previous_hp:
    damage_sequence.append(g.player.last_damage)
    if g.player.last_damage==12 and dist>60.:hit_at_range=true
  previous_hp=g.player.hp
  await _physics()
 _check(admitted and from.distance_to(street.enemy.position)>80.,"the same visible hostile walked in from the street")
 _check(g.player.position.distance_to(outside)<.1,"outdoor player body never walked to interior coordinates")
 _check(max_axes>0,"at least one actual Projectile axe takes flight on the ordinary room")
 _check(hit_at_range,"an actual ranged axe deals the configured 12 damage")
 if g.player.hp<previous_hp:damage_sequence.append(g.player.last_damage)
 _check(damage_sequence==[12,12,12,12,12,12,12],"lethal outcome is seven ranged hits and no legacy melee: "+str(damage_sequence))
 _check(g.player.hp==0 and g.player.dead,"lethal ordinary damage goes through same HP and death")
 print("Indoor axe: ",checks," checks, ",failures," failures. Axes in room=",max_axes,", range=",max_distance,", hp=",g.player.hp,", mode=",g.mode)
 g.queue_free();await _frames();quit(1 if failures>0 else 0)
