extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
# Full game entry points, not a separately mounted lobby or law model.
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0
var game

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL civic playthrough: ",what)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _has_button(node:Node,needle:String)->bool:
 if node is Button and needle in node.text:return true
 for child in node.get_children():
  if _has_button(child,needle):return true
 return false

func _has_label(node:Node,needle:String)->bool:
 if node is Label and needle in node.text:return true
 for child in node.get_children():
  if _has_label(child,needle):return true
 return false

func _enter(site:Dictionary)->bool:
 var place:Vector2=site.approach
 game.player.position=place;game.level.stream_at(place,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 game.external_action_age=0.0
 await _frames()
 var p:Dictionary=game.nearby_building()
 if p.get("id","")!=site.id:return false
 game.enter_building()
 await _frames()
 return game.mode=="building" and game.active_portal.id==site.id and is_instance_valid(game.separated)

func _run()->void:
 root.size=Vector2i(960,540)
 game=Game.new();root.add_child(game)
 await process_frame
 game.start_level(42,8);game.resume();game.sound.muted=true
 var sites:Dictionary=game.level.model.civic_sites
 _check(sites.size()>30,"real generated populated sectors get civic addresses")
 if sites.is_empty():quit(1);return
 var s=game.strategy.state
 var area:Dictionary={}
 for sector:Dictionary in sites.values():
  if sector.has("civil_admin") and sector.has("hospital") and sector.has("police"):
   area=sector;break
 _check(not area.is_empty(),"a district has all public services")
 if area.is_empty():quit(1);return
 _check(not game.can_issue_civic_orders(),"the street does not give administrative permissions")
 game.view.strategy_menu()
 game.view.strategy_view.computer(str(area.civil_admin.province))
 _check(not _has_button(game.view.panel,"бойцов ·") and not _has_button(game.view.panel,"Захватить штаб") and not _has_label(game.view.panel,"ДОСТУПНЫЕ ЗАДАНИЯ"),"the exterior tablet cannot issue orders")
 game.resume()
 _check(await _enter(area.police),"physical police entrance mounts public room at the right address")
 if game.mode=="building":
  _check(game.separated.at_service()==false,"police counter is not at the door")
  var walk=game.separated
  for zoom_preset in range(3):
   game.graphics.camera_index=zoom_preset
   game.update_camera_zoom()
   walk._place()
   var ui_scale:float=walk.get_global_transform_with_canvas().get_scale().x
   _check(is_equal_approx(walk.layer.scale.x*ui_scale/walk.WORLD_PER_UNIT,game.camera.zoom.x),"indoor art and player project at street scale (preset %d)"%zoom_preset)
  game.graphics.camera_index=0
  game.update_camera_zoom()
  walk._place()
  var open_cell:=Vector2i(-1,-1)
  for y in range(1,int(walk.plan.height)-2):
   for x in range(1,int(walk.plan.width)-2):
    var c:=Vector2i(x,y)
    if walk._free(c) and walk._free(c+Vector2i.RIGHT) and walk._free(c+Vector2i.RIGHT*2):
     open_cell=c;break
   if open_cell.x>=0:break
  _check(open_cell.x>=0,"room has a straight floor strip for locomotion comparison")
  if open_cell.x>=0:
   walk.avatar=walk._centre(open_cell)
   var initial:Vector2=walk.avatar
   var field_motion:RefCounted=preload("res://scripts/combat/player_motion.gd").new()
   field_motion.restore(walk.motion.snapshot())
   # Exercise the same captured left stick as the live shared FieldHUD.
   var hud:Control=game.view.hud
   var origin:Vector2=hud.get_global_transform_with_canvas()*hud.stick_home(false)
   var offset:=Vector2.RIGHT*float(game.controls.stick_radius)*.8
   var press:=InputEventScreenTouch.new()
   press.index=8;press.position=origin;press.pressed=true
   root.push_input(press,true)
   var drag:=InputEventScreenDrag.new()
   drag.index=press.index;drag.position=origin+offset;drag.relative=offset
   root.push_input(drag,true)
   var routed:Vector2=game.move_input()
   var captured:bool=game.controls.left_id==press.index and routed.is_equal_approx(Vector2.RIGHT*.8)
   var street_distance:=0.0
   for i in range(18):
    walk._physics_process(1.0/60.0)
    var v:Vector2=field_motion.advance(Vector2.RIGHT*.8,game.player_walk_speed(),1.0/60.0)
    street_distance+=v.x/60.0
   var room_distance:float=(walk.avatar.x-initial.x)*walk.WORLD_PER_UNIT
   press.position=drag.position;press.pressed=false
   root.push_input(press,true)
   var released:bool=game.controls.left_id<0 and game.move_input().is_zero_approx()
   var error:=absf(room_distance-street_distance)
   print("Civic analog parity: axis ",routed," · street ",street_distance," · room ",room_distance," · diff ",error)
   _check(captured and released and street_distance>0.0 and error<.02,"street and room advance identical distance with the same analog input")
   walk.clear_controls()

  game.separated.request_exit(true);await _frames()
 _check(await _enter(area.hospital),"physical hospital entrance mounts ward at the right address")
 if game.mode=="building":game.separated.request_exit(true);await _frames()
 _check(await _enter(area.civil_admin),"physical administration entrance mounts the correct room")
 if game.mode!="building":quit(1);return
 var room=game.separated
 _check(room.plan.rooms.any(func(r):return r.kind=="civil_registry"),"administration has the registry layout")
 var desk:=Vector2.INF
 for plan_room:Dictionary in room.plan.rooms:
  if plan_room.kind!=room.plan.service_room:continue
  var rect:Rect2i=plan_room.rect
  for x in range(rect.position.x,rect.end.x):
   for y in range(rect.position.y,rect.end.y):
    var cell:=Vector2i(x,y)
    if room._free(cell):desk=room._centre(cell);break
   if desk.is_finite():break
 if not desk.is_finite():
  _check(false,"administrative desk offers a free service cell");quit(1);return
 room.avatar=desk
 await _frames()
 _check(room.at_service() and game.view.hud.interact.visible and "Управлять сектором" in game.view.hud.interact.text,"the shared field button exposes the administrative desk")
 await FieldTap.tap(game.view.hud.interact);await _frames()
 _check(game.administration_open and game.can_issue_civic_orders() and not game.simulating(),"administrative console is authorized while tactical exterior remains paused")
 _check(game.world.process_mode==Node.PROCESS_MODE_DISABLED and not game.display.picture.visible,"the player is not running outside inside the administrative console")
 _check(_has_button(game.view.panel,"бойцов ·") and not _has_button(game.view.panel,"Отправить снабжение"),"military orders are separated from logistics")
 game.view.strategy_view.set_section("supply")
 _check(_has_button(game.view.panel,"Отправить снабжение") and not _has_button(game.view.panel,"бойцов ·"),"supply tab keeps original logistics actions")
 game.view.strategy_view.set_section("build")
 _check(_has_button(game.view.panel,"Ремонт укрепления"),"construction tab exposes repair")
 game.view.strategy_view.open("overview")
 _check(game.view.panel.find_child("DossierOrders",true,false)!=null,"faction dossier provides access to administrative contracts")
 game.view.strategy_view.open("orders")
 _check(_has_label(game.view.panel,"ДОСТУПНЫЕ ЗАДАНИЯ"),"mission desk is offered from administration")
 game.resume()
 await _frames()
 _check(game.mode=="building" and not game.administration_open and game.separated.avatar.distance_to(desk)<5,"closing terminal returns to the same indoor desk")
 game.separated.request_exit(true);await _frames()
 _check(game.mode=="playing" and not game.can_issue_civic_orders() and game.world.process_mode!=Node.PROCESS_MODE_DISABLED,"exiting restores outdoor process and revokes command access")

 if bool(s.get("civic_enabled")):
  var clinic:Dictionary=area.hospital
  var owner:String=s.territories[clinic.province].owner
  _check(int(s.reputation[owner])==0,"new civic campaign begins with neutral standing")
  s.reputation[owner]=-65
  var candidate:Dictionary=game.strategy.civic_hospital_for(clinic.approach)
  _check(not candidate.is_empty() and candidate.id!=clinic.id,"nearest prohibited hospital is excluded")
  s.reputation[owner]=0
  s.territories[clinic.province].status="Contested"
  candidate=game.strategy.civic_hospital_for(clinic.approach)
  _check(not candidate.is_empty() and candidate.id!=clinic.id,"nearest contested hospital is excluded")
  s.territories[clinic.province].status="Secure"
  game.player.position=clinic.approach
  s.record_player_crime(clinic.province,"trespass",true,false,owner,"civic-service-fixture")
  var old_standing:int=s.reputation[owner]
  _check(s.civic_law.level(owner)>0,"confirmed incident records a warrant")
  game.player.dead=true
  game.actor_died(game.player)
  _check(s.civic_law.level(owner)==0 and s.reputation[owner]==old_standing,"death clears pursuit, not standing")
  game.restart();await _frames()
  _check(game.mode=="building" and game.active_portal.kind=="hospital" and not game.player.dead,"real respawn arrives inside a permitted hospital")
 else:_check(false,"generated civic sites activate the separate security model")
 game.queue_free();await process_frame
 print("Civic service playthrough: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
