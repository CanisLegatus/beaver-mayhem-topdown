extends SceneTree
const Game=preload("res://scripts/game.gd")
const Preview=preload("res://scripts/world/district_spacex_preview.gd")
const SaveStore=preload("res://scripts/investigation/save_store.gd")
var game
var failures=0
var checks=0
var capture_path=""
func _initialize():run.call_deferred()

func check(ok:bool,message:String):
 checks+=1
 if ok:print("PASS ",message)
 else:failures+=1;push_error("FAIL "+message)

func frames(n:int):
 for i in n:await process_frame

func capture(name:String,center:Vector2,zoom:float):
 game.camera.zoom=Vector2.ONE*zoom
 game.camera.offset=center-game.player.position
 game.camera.reset_smoothing();game.camera.force_update_scroll()
 await frames(30)
 await RenderingServer.frame_post_draw
 var picture=game.display.viewport.get_texture().get_image()
 check(picture!=null and not picture.is_empty() and picture.save_png(capture_path+"/"+name+".png")==OK,"real Godot capture: "+name)

func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_path=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 check(game.level.model.district_preview.is_empty(),"ordinary campaign does not start in a prototype district")
 game.open_spacex_preview()
 var m=game.level.model
 check(game.mode=="playing" and m.district_preview.get("theme","")=="spacex" and m.district_preview.get("zone","")==Preview.ZONE,"SpaceX campus starts in the actual game")
 if m.district_preview.is_empty():
  game.queue_free();await frames(3);quit(1);return
 var active=m.chunks.values().filter(func(chunk):return chunk.get("district_theme","")=="spacex")
 check(active.size()==2,"only the two test-campus chunks get the new treatment")
 var o:Vector2=m.district_preview.origin
 var s=game.strategy.state
 var graph=m.country.graph
 game.strategy.update_structures()
 game.strategy.update_presence()
 game.strategy.update_civilians()
 game.strategy.update_transport()
 await frames(4)
 for p in [Vector2(350,450),Vector2(650,440),Vector2(800,450),Vector2(1350,350)]:
  var id=graph.get_closest_point(o+p)
  check(id>=0 and graph.get_point_position(id).distance_to(o+p)<1.1,"gameplay road node "+str(p))
 var route=s.logistics.route(o+Vector2(650,440),o+Vector2(1350,350),"spacex")
 check(route.size()>2 and route[0].distance_to(o+Vector2(650,440))<15 and route[-1].distance_to(o+Vector2(1350,350))<15,"real freight route from HQ through seam to test apron")
 var parallel=m.country.segments.values().any(func(edge):
  return is_equal_approx(edge.a.y,o.y+350) and is_equal_approx(edge.b.y,o.y+350) and minf(edge.a.x,edge.b.x)>=o.x and maxf(edge.a.x,edge.b.x)<=o.x+1600)
 check(not parallel,"no second arterial on the forecourt")
 var calibration=o+Vector2(1093,218)
 check(not game.level.blocked(calibration,18) and game.level.planner.clear_body(game.level,calibration-Vector2(85,0),calibration+Vector2(85,0)),"test apron stays open for actual movement")
 var equipment=m.chunks[Preview.APRON].props.filter(func(p):return p.type.begins_with("tech_campus_"))
 check(equipment.size()>=2 and equipment.all(func(p):return p.position.distance_to(calibration)>130),"research equipment stays off the open apron")
 var tile=game.level.loaded.get(Preview.CAMPUS)
 if tile==null:
  check(false,"campus chunk was not loaded at spawn")
  game.queue_free();await frames(3);quit(failures);return
 var buildings={}
 for home in tile.buildings:buildings[home.data.get("district_role","")]=home
 check(buildings.has("sx_hangar") and buildings.has("sx_lab"),"both custom buildings materialize")
 for role in ["sx_hangar","sx_lab"]:
  if not buildings.has(role):continue
  var home=buildings[role]
  var door=home.position+home.door_position
  check(home.contains_floor(door-Vector2(0,34)) and game.level.planner.clear_body(game.level,door+Vector2(0,39),door-Vector2(0,34)),"walkable entrance for "+role)
  check(home.furniture.size()>=3,"usable work equipment for "+role)
 var hq=game.strategy.bases.get(Preview.ZONE)
 check(is_instance_valid(hq) and is_instance_valid(hq.dispatch_art) and s.territories[Preview.ZONE].base.get("district_theme","")=="spacex","actual SpaceX operations HQ with distinct art")
 if is_instance_valid(hq):
  var entry=hq.global_position+Vector2(90,115)
  check(s.territories[Preview.ZONE].base.slots.size()==3 and game.level.planner.clear_body(game.level,entry,hq.terminal_position()),"terminal is physically reachable and three fleet bays are retained")
 check(SaveStore.new().save_game(game,"user://sx-campus-audit-no-save.dat")==ERR_UNAVAILABLE and not FileAccess.file_exists("user://sx-campus-audit-no-save.dat"),"pilot cannot overwrite a campaign save")
 if not capture_path.is_empty() and failures==0:
  DirAccess.make_dir_recursive_absolute(capture_path)
  game.player.set_physics_process(false)
  game.strategy.set_process(false)
  game.strategy.set_physics_process(false)
  game.atmosphere.set_process(false)
  game.atmosphere._atmosphere_step(0.0)
  await capture("campus-overview",o+Vector2(788,413),.98)
  for role in ["sx_hangar","sx_lab"]:
   var home=buildings[role]
   game.player.position=home.position+home.door_position-Vector2(0,31)
   await capture("campus-"+role,home.position+home.data.rect.size*.5,2.4)
  game.player.position=hq.terminal_position()+Vector2(0,20)
  await capture("campus-operations",hq.global_position+Vector2(111,68),2.65)
 print("SPACEX_CAMPUS checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
