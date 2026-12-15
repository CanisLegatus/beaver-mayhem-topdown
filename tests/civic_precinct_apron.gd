extends SceneTree
## P0: streamed collisions + live parked body, not generated metadata alone.
const Game=preload("res://scripts/game.gd")
var g
var checks:=0
var failures:=0
var surveyed:=0
var parked:=0
var shell_hits:=[]
var one_sided:=[]
var tight:=[]
var walked:=0
func _initialize()->void:_run.call_deferred()
func verify(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL apron: ",what)
func frames(n:=2)->void:
 for i in n:await physics_frame
func stream_at(p:Vector2)->void:
 g.player.position=p;g.player.velocity=Vector2.ZERO
 g.level.stream_at(p,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.
 g.strategy.update_transport()
 await frames()
func pointer(at:Vector2,down:bool)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=at;ev.pressed=down;ev.index=7
 root.push_input(ev,true)
func key(code:Key)->void:
 for pressed in [true,false]:
  var ev:=InputEventKey.new()
  ev.keycode=code;ev.physical_keycode=code;ev.pressed=pressed
  root.push_input(ev,true)
func _walk(site:Dictionary,start:Vector2,goal:Vector2)->void:
 await stream_at(start)
 var hud=g.view.hud
 var at:Vector2=hud.get_global_transform()*hud.stick_home(false)
 pointer(at,true)
 var max_step:=0.
 var old:=start
 for f in 180:
  var p:Vector2=g.player.position
  max_step=maxf(max_step,p.distance_to(old));old=p
  if p.distance_to(goal)<9.:break
  var ev:=InputEventScreenDrag.new()
  ev.position=at+p.direction_to(goal)*54.;ev.index=7
  root.push_input(ev,true)
  await frames(1)
 pointer(at,false);await frames(4)
 var tag:String=site.province
 verify(g.player.position.distance_to(goal)<13. and max_step<13.,"physically walked apron "+tag)
 verify(g.nearby_building().get("id","")==site.id,"correct door at actual arrival "+tag)
 key(KEY_G);await frames(4)
 verify(g.mode=="building" and g.active_portal.id==site.id and is_instance_valid(g.separated),"G at reached entrance "+tag)
 if g.mode!="building":return
 var exit:Button=hud.interact
 verify(exit.visible and exit.text.contains("Выйти"),"usable indoor exit at spawn "+tag)
 var point:=exit.get_global_rect().get_center()
 pointer(point,true);await frames(1);pointer(point,false);await frames(4)
 verify(g.mode=="playing" and g.nearby_building().get("id","")==site.id,"physical touch exit to usable same door "+tag)
 if g.mode=="building":key(KEY_ESCAPE);await frames(4)
 walked+=1

func _probe(seed_value:int,site:Dictionary)->void:
 surveyed+=1
 var tag:String=str(seed_value)+"/"+str(site.province)
 await stream_at(site.road_entry)
 var car:Dictionary
 for row in g.strategy.state.fleet.vehicles.values():
  if row.get("station","")==site.province:
   car=row;break
 var body:Node2D=g.strategy.vehicle_nodes.get(car.get("id",""))
 verify(is_instance_valid(body),"real vehicle streamed at station "+tag)
 if not is_instance_valid(body):return
 parked+=1
 var normal:Vector2=site.normal
 var lateral:=normal.orthogonal()
 verify(car.status=="Parked" and car.position.distance_to(site.vehicle_access[0])<1. and absf(absf(Vector2.from_angle(car.heading).dot(lateral))-1.)<.012,"parked body actually aligned with bay "+tag)
 if not body.navigation.orientation_clear(body,body.rotation):shell_hits.append([seed_value,site.province,car.model,car.position])
 var usable:=[]
 for sign_value in [-1.,1.]:
  var entry:Dictionary=g.building_portals.resolve(g.level,site.id,Vector2(site.door)+lateral*(sign_value*80.))
  if entry.is_empty():continue
  var p:Vector2=entry.approach
  if g.level.blocked(p,19.) or g.building_portals.nearby(g.level,p).get("id","")!=site.id:continue
  var pad:Vector2=sign_value*lateral
  var start:=Vector2.INF
  for candidate:Vector2 in [p+normal*123.,p+pad*114.,p+normal*75.+pad*38.,Vector2(site.road_entry)+pad*73.,p+normal*75.]:
   if g.level.blocked(candidate,19.) or candidate.distance_to(p)<62.:continue
   if g.player.test_move(Transform2D(0.,candidate),p-candidate):continue
   start=candidate;break
  if start.is_finite():usable.append([start,p])
 verify(not usable.is_empty(),"walkable player path from pavement past car "+tag+" static "+str(site.approach))
 if usable.is_empty():return
 if usable.size()==1:one_sided.append(tag)
 if seed_value==42 and (site.province in ["zone-0-0","zone-2-2","zone-4-4","zone-6-6"] or usable.size()==1 and walked<10):
  var row:Array=usable.back()
  await _walk(site,row[0],row[1])

func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 var args:=OS.get_cmdline_user_args()
 var seeds:Array=[42,1,18,77,149] if "full" in args else [42]
 for seed_value:int in seeds:
  g.start_level(seed_value,8);g.resume();g.sound.muted=true;g.set_immortal(true)
  await frames(3)
  var sites:Array=g.level.model.civic_sites.values()
  for kinds:Dictionary in sites:
   if not kinds.has("police"):verify(false,"site missing on "+str(seed_value));continue
   await _probe(seed_value,kinds.police)
  print("Seed ",seed_value," -> total surveyed ",surveyed," parked ",parked," live walks ",walked," failures ",failures)
 print("Only one pedestrian side: ",one_sided)
 print("Vehicle nose already intersects solid geometry: ",shell_hits)
 print("Precinct apron ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame
 quit(1 if failures>0 else 0)
