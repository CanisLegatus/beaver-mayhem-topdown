extends SceneTree
const Game=preload("res://scripts/game.gd")
var g
func _initialize():run.call_deferred()
func press(k):
 var ev:=InputEventKey.new();ev.keycode=k;ev.physical_keycode=k;ev.pressed=true;g._input(ev)
func shot(tag:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 if image!=null and not image.is_empty():print("SHOT ",tag," ",image.save_png("/tmp/beaver-ride-proof/"+tag+".png"))
func run():
 root.size=Vector2i(960,540);root.gui_embed_subwindows=true
 g=Game.new();root.add_child(g);await process_frame
 while not is_instance_valid(g.level) or g.mode=="loading":await process_frame
 g.mode="residence";g._confirm_residence("beaver-bank-127");g._close_home()
 for i in 5:await physics_frame
 var c=g.personal_car;var rt=g.strategy;var s=rt.state;var t=g.street_traffic
 var best:Dictionary={};var dist:=INF
 for v in s.fleet.vehicles.values():
  if v.has("station") and s.territories[v.home].militia.size()>=4 and v.faction=="beaver" and g.player.position.distance_to(v.position)<dist:best=v;dist=g.player.position.distance_to(v.position)
 print("META world=",g.level.model.generation," fleet=",s.fleet.vehicles.size()," staged=",s.fleet.vehicles.values().filter(func(v):return v.has("station")).size()," best=",best.get("id","")," factions=",s.territories.values().map(func(v):return v.owner).slice(0,10))
 if best.is_empty():
  for v in s.fleet.vehicles.values():
   if v.has("station") and s.territories[v.home].militia.size()>=4:best=v;break
 if best.is_empty():quit(1);return
 var f:String=best.faction;var door=s.civic_sites[best.home].police
 print("STATION ",best.id," ",f," ",best.home," at ",best.position," door ",door.road_entry)
 var p:Vector2=door.road_entry;g.player.position=p;g.level.stream_at(p,true);g.camera.reset_smoothing();g.camera.force_update_scroll();rt.update_transport()
 var selected
 var nearest:=INF
 var visible_rect:Rect2=t._screen(p)
 for i in 180:
  t._perform_maintenance(p,visible_rect)
  for a in t.cars:
   var d=p.distance_to(a.pos)
   if c.jurisdiction(a.pos)==f and d<nearest:nearest=d;selected=a
  if t.cars.size()>=t.LIMIT:break
 if not selected:print("NO_CIVILIANS");quit(1);return
 print("CIVILIAN natural id=",selected.token," distance to station=",nearest," parked=",selected.parked)
 p=selected.pos;g.player.position=p+Vector2(3,0);g.level.stream_at(p,true);g.camera.reset_smoothing();g.camera.force_update_scroll();rt.update_transport()
 press(KEY_E)
 if not is_instance_valid(c.pending_dialog):print("NO PROMPT ",g.mode," ",c._target(true));quit(1);return
 await shot("01-confirm")
 c.pending_dialog.get_ok_button().pressed.emit()
 var id:String=c.current_id
 var health:float=c.hp;var rammed:=false;var ids=[]
 for i in 2100:
  await physics_frame
  if ids.is_empty() and best.has("officers"):ids=best.passengers.duplicate();print("CREW ",ids)
  if i%240==0:print("FRAME ",i," ",best.status," phys=",best.physical," loaded=",rt.soldiers.size()," mode=",g.mode," dist=",c.position.distance_to(best.position)," hp=",c.hp)
  if c.hp<health and not rammed:rammed=true;await shot("03-contact")
  if i==230:await shot("02-pursuit")
  if c.locked.has(id):
   print("EJECT key=",id," remaining=",c.locked[id]," ram=",rammed," carHP=",c.hp," crew=",ids," car=",best.id)
   await shot("04-ejected")
   var lock_ok:bool=c._target(true).get("id","")!=id
   var other=null
   for a in t.cars:
    if c.jurisdiction(a.pos)==f and "road:%d"%a.token!=id:other=a;break
   var without_modal:=false
   if other!=null:
    g.player.position=other.pos+Vector2(3,0);g.level.stream_at(other.pos,true)
    press(KEY_E);without_modal=c.driving and c.current_id=="road:%d"%other.token and g.mode=="playing"
   print("OTHER_CAR while locked=",without_modal," lock_target=",lock_ok)
   s.clear_player_warrants()
   for frame in 604:await physics_frame
   print("UNLOCK ",not c.locked.has(id)," original=",id)
   quit(0 if rammed and not ids.is_empty() and lock_ok and without_modal and not c.locked.has(id) else 1);return
 print("END no eject, wanted=",s.civic_law.level(f)," police=",best.status," soldiers=",rt.soldiers.keys())
 quit(1)
