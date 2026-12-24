extends SceneTree
# Boot shipped M30, press the real field HUD, and observe real projectile nodes.
const Balance=preload("res://scripts/balance.gd")
const Shot=preload("res://scripts/projectile.gd")
var game
var arc
var frame_id:=0
var checks:=0
var failed:=0
var trace:Array[Dictionary]=[]
var capture:=""
func _initialize()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL ",msg)
 else:print("PASS ",msg)
func frames(n:int)->void:
 for i in n:
  await physics_frame
  frame_id+=1
func inspect(node:Node)->void:
 if node is Shot and node.friendly:
  trace.append({"kind":node.kind,"speed":node.speed,"frame":frame_id,"inside":node.room_adapter!=null,"pos":node.position,"vec":node.direction})
func refresh()->void:
 game.view.refresh_values()
 game.view.hud.refresh(0.)
 arc.update_layout()
 game.camera.force_update_scroll()
func p(key:String)->Vector2:return arc.get_global_transform()*Vector2(arc.centers[key])
func finger(pos:Vector2,down:bool,id:=5)->void:
 var e:=InputEventScreenTouch.new()
 e.index=id;e.position=pos;e.pressed=down
 root.push_input(e,true)
func tap(key:String,id:=5)->void:
 finger(p(key),true,id);finger(p(key),false,id)
func drag(pos:Vector2,id:=5)->void:
 var e:=InputEventScreenDrag.new()
 e.index=id;e.position=pos
 root.push_input(e,true)
func screenshot(file:String)->void:
 if capture.is_empty():return
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(capture+"/"+file+".png")==OK,"real Godot viewport "+file)
func until_cool()->void:
 for i in 180:
  if game.player.cooldown<=0.0:return
  await frames(1)
func test_hold(label:String,inside:bool,dir:Vector2,shot_scale:=1.0)->void:
 trace.clear()
 await until_cool()
 var start:=p("primary")
 finger(start,true)
 var targeted:=start+dir*27.
 drag(targeted)
 await frames(72)
 var before:=trace.size()
 finger(targeted,false)
 ck(before>=2,label+": held aim repeats the classic shot")
 ck(not game.firing(),label+": original shot stops on release, with no tail shot")
 # The previous real game had 0.52 s at base, 10% fire rate per upgrade.
 if before>=2:
  var spacing:float=(float(trace[1].frame)-float(trace[0].frame))/60.
  print("Classic ",label," burst: ",before," shots; cycle ",spacing," seconds")
  ck(absf(spacing-0.52*shot_scale)<.035,label+": original fired cadence")
  var same:=true
  for s in trace:
   same=same and s.kind=="log" and s.speed==Balance.SPEEDS.log and s.inside==inside and dir.dot(s.vec)>.99
  ck(same,label+": real original logs with correct world, speed and aim")
 await frames(40)
 ck(trace.size()==before,label+": no queued shot or stuck trigger")
func occupied_building()->void:
 # Pick a real occupied door in the loaded neighborhood, then use its HUD action.
 var doors:Array=game.building_portals.by_id.values()
 doors.sort_custom(func(a,b):return Vector2(a.approach).distance_squared_to(game.player.position)<Vector2(b.approach).distance_squared_to(game.player.position))
 for site:Dictionary in doors:
  if site.kind not in ["civil_admin","hq","shop","house","hospital","police"] or game.building_occupants(site).is_empty():continue
  if game.house_access.locked(game,site):continue
  game.player.global_position=site.approach
  game.level.stream_at(game.player.position,true)
  game.camera.reset_smoothing();game.external_action_age=0.;refresh();await frames(3)
  if game.nearby_building().get("id","")!=site.id:continue
  # The dialogue-enabled HUD exposes an explicit door action whenever
  # a resident is also in range. Use that actual control, not conversation.
  var door_button:Button=game.view.hud.building_button
  if door_button.is_visible_in_tree():
   var at:=door_button.get_global_rect().get_center()
   finger(at,true);finger(at,false)
  else:tap("primary")
  await frames(6)
  if game.mode=="building":break
 ck(game.mode=="building","actual occupied building opens from the street HUD")
 if game.mode!="building":return
 var room=game.separated;room._refresh_people()
 var id:="";var aim:=Vector2.ZERO
 for t:String in room.person_slots:
  if not game.indoor_civilian_targetable(t):continue
  var at:Vector2=room._centre(room.plan.anchors[room.person_slots[t]])
  for d:Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
   var start:=at-d*16.
   if room._clear(start) and game.indoor_encounter._wall_fraction(room,start,at)>1.:
    room.avatar=start;id=t;aim=d;break
  if not id.is_empty():break
 ck(not id.is_empty(),"real resident in unobstructed indoor lane")
 if id.is_empty():return
 var data=game.level.model.investigation
 var vitals=preload("res://scripts/combat/civilian_vitals.gd")
 var before:int=vitals.hp(data.people.get(id,data.room_vitals.get(id,{})))
 # The fixture relocates the avatar instantly; align the real room camera
 # before firing so the visible-projectile bounds match this test position.
 room._place()
 await frames(3)
 game.damage_level=1
 tap("mode");game.player.aim=aim
 await until_cool()
 tap("primary");await frames(12)
 var after:int=vitals.hp(data.people.get(id,data.room_vitals.get(id,{})))
 print("CLASSIC_INDOOR_TRACE ",id," before=",before," after=",after," aim=",game.player.aim," armed=",game.equipment.uses_classic()," cooldown=",game.player.cooldown," mode=",game.mode)
 ck(after==maxi(0,before-int(Balance.LOG_DAMAGE*1.25)),"real indoor classic hit keeps original 44 HP and +25% upgrade")
 tap("mode");await frames(2)
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture=arg.get_slice("=",1)
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 var timeout:=Time.get_ticks_msec()+150000
 while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<timeout:await process_frame
 if not is_instance_valid(game.player):ck(false,"shipped campaign ready");quit(1);return
 game.resume();game.immortal=true;game.sound.muted=true
 game.jigota_charge.refill()
 await frames(4)
 arc=game.view.hud.arc
 game.shots.child_entered_tree.connect(inspect)
 game.player.position=Vector2(game.level.home_site.door)+Vector2(250,110)
 game.player.body_direction=Vector2.DOWN
 game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();refresh();await frames(3)
 ck(game.equipment.held_id()=="" and game.equipment.classic_selected,"spawn peaceful; primary selection is classic")
 await screenshot("01-peaceful")
 tap("mode");await frames(4)
 ck(game.equipment.uses_classic() and trace.is_empty(),"draw button equips original only; does not fire")
 ck(arc.hit(arc.centers.s0)=="s0","classic is the first of four physical arc slots")
 ck(game.equipment.quick==[-1,0,1,2],"classic and three alternative items occupy all four slots")
 var dir:=Vector2.RIGHT
 for d:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
  if game.line_clear(game.player.position,game.player.position+d*100.0):dir=d;break
 game.player.aim=dir
 await screenshot("02-classic")
 if not capture.is_empty():
  var old_zoom:Vector2=game.camera.zoom
  game.camera.zoom=old_zoom*1.8
  game.camera.reset_smoothing();refresh()
  await screenshot("05-classic-detail")
  game.camera.zoom=old_zoom
  game.camera.reset_smoothing();refresh()
 await test_hold("street",false,dir)
 tap("s2")
 ck(game.equipment.held_id()=="perigee","bonus slot still switches weapon immediately")
 await screenshot("03-bonus")
 tap("s0");ck(game.equipment.uses_classic() and not game.firing(),"back to primary, no shot")
 await until_cool()
 var before_tap:=trace.size()
 tap("primary");await frames(3)
 ck(trace.size()==before_tap+1 and trace[-1].kind=="log" and game.player.cooldown>=.45 and game.player.cooldown<=.521,"short tap fires exactly one real primary at old recovery")
 # Stow while trigger held before the delay, and try lifting the former trigger afterward.
 var prev:=trace.size()
 finger(p("primary"),true,9);tap("mode",8);finger(p("primary"),false,9);await frames(35)
 ck(trace.size()==prev and not game.firing(),"stow cancels an outstanding touch without any extra primary shot")
 game.player.global_position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();game.external_action_age=0.;refresh();await frames(5)
 tap("primary");await frames(8)
 ck(game.mode=="home","walk into actual home through ordinary action button")
 if game.mode=="home" and is_instance_valid(game.indoor_room_shots):
  game.indoor_room_shots.child_entered_tree.connect(inspect)
  tap("mode");await frames(3)
  var room=game.home_room
  dir=Vector2.RIGHT
  for d:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
   if game.indoor_encounter._wall_fraction(room,room.avatar,room.avatar+d*44.)>1.:dir=d;break
  game.player.aim=dir
  if not capture.is_empty():
   var entry:Vector2=room.avatar
   var showcase:Vector2=room.cell_center(Vector2i(11,7))
   if room._can_step(showcase):room.avatar=showcase
   await screenshot("04-indoor-classic")
   room.avatar=entry
  var outside:Vector2=game.player.global_position
  await test_hold("home",true,dir)
  ck(game.player.global_position==outside,"stationary outdoor body while shooting inside")
  tap("mode");await frames(2)
  ck(game.equipment.held_id()=="" and not game.firing(),"stow still works in actual home")
  tap("primary");await frames(6)
  if game.mode=="playing":await occupied_building()
  else:ck(false,"actual home exit from peaceful HUD")
 print("CLASSIC LOG PLAYTHROUGH: ",checks-failed,"/",checks)
 quit(1 if failed else 0)
