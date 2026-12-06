extends SceneTree
const Game=preload("res://scripts/game.gd")
const Preview=preload("res://scripts/world/district_preview.gd")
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
 await frames(28)
 await RenderingServer.frame_post_draw
 var picture=game.display.viewport.get_texture().get_image()
 check(picture!=null and not picture.is_empty() and picture.save_png(capture_path+"/"+name+".png")==OK,"real Godot capture: "+name)

func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_path=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1540,900);root.content_scale_size=root.size
 game=Game.new();root.add_child(game);game.sound.muted=true
 check(game.level.model.district_preview.is_empty(),"normal campaign startup has no pilot changes")
 game.open_district_preview()
 var m=game.level.model
 check(game.mode=="playing" and m.district_preview.get("zone","")==Preview.ZONE,"pilot opens as a real playable map from the game entry point")
 if m.district_preview.is_empty():
  game.queue_free();await frames(3);quit(1);return
 var active=m.chunks.values().filter(func(chunk):return chunk.get("district_preview",false))
 check(active.size()==2,"only the two pilot chunks get this architecture and roadside treatment")
 var o:Vector2=m.district_preview.origin
 var s=game.strategy.state
 var plot=m.chunks[Preview.FARM]
 var heavy=plot.props.filter(func(prop):return prop.type=="tractor")
 check(heavy.size()==1 and Rect2(o+Vector2(1310,132),Vector2(240,232)).has_point(heavy[0].position),"one tractor is placed on the farm's working yard, not scattered across fields")
 game.strategy.update_structures()
 game.strategy.update_presence()
 game.strategy.update_civilians()
 await frames(4)
 var graph=m.country.graph
 for local in [Vector2(350,450),Vector2(650,440),Vector2(800,450),Vector2(1350,350)]:
  var node=graph.get_closest_point(o+local)
  check(node>=0 and graph.get_point_position(node).distance_to(o+local)<1.1,"gameplay road graph contains "+str(local))
 var duplicate_street=m.country.segments.values().any(func(edge):
  return is_equal_approx(edge.a.y,o.y+350) and is_equal_approx(edge.b.y,o.y+350) and minf(edge.a.x,edge.b.x)>=o.x and maxf(edge.a.x,edge.b.x)<=o.x+1600)
 check(not duplicate_street,"front yards do not contain a second parallel generated street")
 var route=s.logistics.route(o+Vector2(650,440),o+Vector2(1350,350),"redneck")
 check(route.size()>2 and route[0].distance_to(o+Vector2(650,440))<15 and route[-1].distance_to(o+Vector2(1350,350))<15,"front gate, seam and farm spur form a real route")
 var tile=game.level.loaded.get(Preview.VILLAGE)
 if tile==null:
  check(false,"pilot chunk loaded at spawn")
  game.queue_free();await frames(3);quit(failures);return
 var houses={}
 for home in tile.buildings:houses[home.data.get("district_role","")]=home
 check(houses.has("cottage") and houses.has("farmhouse"),"both custom houses materialize")
 for role in ["cottage","farmhouse"]:
  if not houses.has(role):continue
  var home=houses[role]
  var door=home.position+home.door_position
  check(home.contains_floor(door-Vector2(0,34)) and game.level.planner.clear_body(game.level,door+Vector2(0,35),door-Vector2(0,34)),"walkable entrance for "+role)
  var kinds={}
  for furnishing in home.furniture:kinds[furnishing.type]=true
  check(kinds.size()>=3,"distinct furnishings for "+role)
 check(game.strategy.bases.has(Preview.ZONE) and s.territories[Preview.ZONE].base.get("district_preview",false) and s.territories[Preview.ZONE].base.slots.size()==3,"real marked HQ retains all three fleet bays")
 check(SaveStore.new().save_game(game,"user://district-audit-should-not-write.dat")==ERR_UNAVAILABLE and not FileAccess.file_exists("user://district-audit-should-not-write.dat"),"pilot cannot overwrite a campaign save")
 if not capture_path.is_empty() and failures==0:
  DirAccess.make_dir_recursive_absolute(capture_path)
  game.player.set_physics_process(false)
  game.strategy.set_process(false)
  game.strategy.set_physics_process(false)
  game.atmosphere.set_process(false)
  game.atmosphere._atmosphere_step(0.0)
  await capture("pine-creek-overview",o+Vector2(790,409),.98)
  await capture("pine-creek-street-and-hq",o+Vector2(392,360),1.27)
  for role in ["cottage","farmhouse"]:
   var home=houses[role]
   game.player.position=home.position+home.door_position-Vector2(0,32)
   await capture("pine-creek-"+role,home.position+home.data.rect.size*.5,2.95)
 print("DISTRICT_PREVIEW checks=",checks," failures=",failures)
 game.queue_free();await frames(4);quit(failures)
