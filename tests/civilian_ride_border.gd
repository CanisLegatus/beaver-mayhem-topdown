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
 for _frame in 410:
  await physics_frame
  if best.status=="Traveling" and best.physical and best.has("officers"):break
 if not best.has("officers") or not rt.vehicle_nodes.has(best.id):print("NO_CREW");quit(1);return
 var crew:Array=best.passengers.duplicate()
 var want_same:bool="same" in OS.get_cmdline_user_args()
 var candidates=[]
 for e in g.level.model.country.segments.values():
  var aa:Vector2=e.a;var bb:Vector2=e.b
  var za:String=s.key(Vector2i(aa/800.));var zb:String=s.key(Vector2i(bb/800.))
  if za==zb or za=="frontier" or zb=="frontier" or e.width<128.:continue
  if c.jurisdiction(aa)!=f:
   var swap:=aa;aa=bb;bb=swap
   var zswap:=za;za=zb;zb=zswap
  if c.jurisdiction(aa)!=f or (c.jurisdiction(bb)==f)!=want_same:continue
  candidates.append([aa,bb,za,zb])
 candidates.sort_custom(func(x,y):return x[0].distance_squared_to(best.position)<y[0].distance_squared_to(best.position))
 for candidate in candidates:
  var left:Vector2=candidate[0];var right:Vector2=candidate[1];var direction:=left.direction_to(right)
  var za:String=candidate[2];var zb:String=candidate[3]
  for k in 18:
   var mid:=left.lerp(right,.5)
   if s.key(Vector2i(mid/800.))==za:left=mid
   else:right=mid
  var border:=left
  var origin:=border-direction*90.;var watcher:=origin-direction*155.
  if s.key(Vector2i((border+direction*35.)/800.))!=zb:continue
  g.level.stream_at(origin,true)
  if g.level.blocked(origin,35.) or g.level.blocked(watcher,35.) or g.level.blocked(border+direction*65.,35.):continue
  # The only fixture operation: relocate the existing pair to a signed road seam.
  # From there the normal gas button, physics, crew and jurisdiction are untouched.
  c.position=origin;c.rotation=direction.angle();c.speed=260.;g.player.position=origin
  best.position=watcher;best.heading=direction.angle()+PI*.5;g.camera.reset_smoothing();g.camera.force_update_scroll()
  if not rt.vehicle_nodes.has(best.id):rt.update_transport()
  if not rt.vehicle_nodes.has(best.id):continue
  var officer_car=rt.vehicle_nodes[best.id];officer_car.position=watcher;officer_car.rotation=best.heading;officer_car.drive_speed=280.;officer_car.navigation.goal=Vector2.INF
  c.hud.held.gas=true
  var crossed:=false;var crossed_police:=false;var sustained:=false;var stop_seen:=false
  for k in 115:
   await physics_frame
   if s.key(Vector2i(c.position/800.))==zb:crossed=true
   if s.key(Vector2i(best.position/800.))==zb:crossed_police=true
   if crossed and best.status=="Traveling" and best.passengers==crew:sustained=true
   if crossed and best.status in ["Unloading","Returning","Parked"]:stop_seen=true
   if (want_same and crossed and crossed_police and sustained) or (not want_same and stop_seen):break
  print("BORDER ",za," -> ",zb," owners=",s.territories[za].owner,"/",s.territories[zb].owner," playerCross=",crossed," policeCross=",crossed_police," continuous=",sustained," stop=",stop_seen," id=",best.id," passengers=",crew)
  quit(0 if crossed and ((want_same and sustained and crossed_police) or (not want_same and stop_seen and not crossed_police)) else 1);return
 print("NO_TRAVERSABLE_BORDER");quit(1)
