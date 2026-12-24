extends SceneTree
# Campaign-level proof. All casts are ordinary HUD tap/release, not driver.cast().
var game
var failures:=0
var checks:=0
var hub
func _initialize():run.call_deferred()
func ck(ok:bool,msg:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL ",msg)
 else:print("PASS ",msg)
func tap_at(p:Vector2):
 for down in [true,false]:
  var e:=InputEventScreenTouch.new()
  e.index=5;e.position=p;e.pressed=down
  root.push_input(e,true)
func slot(name_:String)->void:
 var view=game.view.hud
 view.refresh(0);view.arc.update_layout()
 hub=view.arc
 tap_at(hub.get_global_transform()*Vector2(hub.centers[name_]))
func frames(n:int):
 for i in n:await physics_frame
func deploy_cycle(label:String):
 # The standard launcher now occupies an ordinary quick slot. Select
 # a real configured relic before exercising all ten relic-specific casts.
 var relic_slot:=0
 for i in game.equipment.quick.size():
  if game.equipment.quick[i]>=0:
   relic_slot=i;break
 slot("s%d"%relic_slot)
 var seen:Dictionary={}
 for i in 10:
  var id:String=game.equipment.held_id()
  var deadline:=Time.get_ticks_msec()+6000
  while game.player.cooldown>0.0001 and Time.get_ticks_msec()<deadline:await physics_frame
  slot("primary")
  await frames(4)
  var driver=game.player.get_node_or_null("FieldRelics")
  var ok:bool=driver!=null and driver.core.ready_at.has(id) and is_instance_valid(driver.paint) and driver.paint.is_inside_tree()
  ck(ok,label+": physical touch casts "+id)
  if ok:seen[id]=true
  game.change_kit("item") # Same authoritative handler as a wardrobe item row.
 ck(seen.size()==10,label+": ten different accepted physical items")
func resident_probe():
 # Place a fixture at an existing occupied civic doorway; the production room,
 # resident ID, aim gesture, damage ledger and field HUD are not replaced.
 var sites:Array=game.building_portals.by_id.values()
 sites.sort_custom(func(a,b):return Vector2(a.approach).distance_squared_to(game.player.position)<Vector2(b.approach).distance_squared_to(game.player.position))
 var selected:Dictionary={}
 for p:Dictionary in sites:
  if p.kind not in ["civil_admin","hq","shop","house","hospital","police"] or game.building_occupants(p).is_empty():continue
  if game._enter_resolved_building(p,false):
   selected=p;break
 ck(not selected.is_empty(),"known occupied building staged in current district")
 if selected.is_empty():return
 await frames(6)
 var room=game.separated;room._refresh_people()
 var id:="";var aim:=Vector2.ZERO
 for t:String in room.person_slots:
  if not game.indoor_civilian_targetable(t):continue
  var at:Vector2=room._centre(room.plan.anchors[room.person_slots[t]])
  for dir:Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
   var start:=at-dir*16.
   if room._clear(start) and game.indoor_encounter._wall_fraction(room,start,at)>1.:
    room.avatar=start;id=t;aim=dir;break
  if not id.is_empty():break
 ck(not id.is_empty(),"identifiable resident in an unobstructed indoor lane")
 if id.is_empty():return
 while game.player.cooldown>0:await physics_frame
 if not game.equipment.combat:slot("mode")
 while game.equipment.held_id()!="arc":game.change_kit("item")
 var data=game.level.model.investigation
 var vitals=preload("res://scripts/combat/civilian_vitals.gd")
 var before:int=vitals.hp(data.people.get(id,data.room_vitals.get(id,{})))
 game.player.aim=aim
 slot("primary")
 await frames(4)
 var after:int=vitals.hp(data.people.get(id,data.room_vitals.get(id,{})))
 ck(after<before,"indoor world: field gesture reduced authoritative HP for existing resident")
func run():
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 var timeout:=Time.get_ticks_msec()+180000
 await process_frame
 while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<timeout:await process_frame
 if not is_instance_valid(game.player):ck(false,"shipped campaign ready");quit(1);return
 game.resume();game.immortal=true;game.sound.muted=true
 await frames(4)
 if game.equipment.combat:slot("mode")
 slot("mode");ck(game.equipment.combat,"ordinary HUD draws equipment")
 await deploy_cycle("street")
 # Enter via the field's context button at the actual home door.
 slot("mode")
 game.player.global_position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();game.camera.force_update_scroll();game.external_action_age=0.
 await frames(4)
 slot("primary");await frames(6)
 ck(game.mode=="home","context touch entered player home")
 if game.mode=="home":
  var outside:Vector2=game.player.position
  slot("mode");ck(game.equipment.combat,"home: combat HUD can draw equipment")
  await deploy_cycle("home")
  ck(outside.is_equal_approx(game.player.position),"all indoor attacks keep exterior body fixed")
  slot("mode");ck(not game.firing(),"stowed weapon cannot fire in home")
  game.home_room.exited.emit();await frames(6)
 if game.mode=="playing":await resident_probe()
 print("FIELD RELIC CAMPAIGN: ",checks-failures,"/",checks)
 quit(1 if failures else 0)

