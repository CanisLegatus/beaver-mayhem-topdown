extends SceneTree

const DATA=preload("res://scripts/world/world_data.gd")
const GAME=preload("res://scripts/game.gd")
const STATE=preload("res://scripts/strategy/world_state.gd")
const MAP=preload("res://scripts/strategy/live_map.gd")
const SAVE=preload("res://scripts/investigation/save_store.gd")
var failures=0
var game

func _initialize():
 call_deferred("run")

func check(condition:bool,message:String):
 if condition:print("PASS ",message)
 else:
  failures+=1
  push_error("FAIL "+message)

func run():
 root.size=Vector2i(960,540)
 for seed_value in [7,8,42,195]:
  var data=DATA.new();data.generate(seed_value,3)
  var state=STATE.new();state.setup(data)
  print("SEED ",seed_value," roads=",data.country.segments.size()," road_chunks=",data.country.cells.size())
  check(state.validate().is_empty() and data.investigation.validate().is_empty(),"strategy and case references valid for seed %d"%seed_value)
  check(state.key(Vector2i(data.spawn/800))=="frontier" and data.tavern.cell==Vector2i(data.spawn/800),"player and starter tavern on neutral border seed %d"%seed_value)
  var roads=data.country
  var widths={}
  var fields=0
  var crossings=0
  var all_bases_connected=true
  var start=state.logistics.nearest(data.spawn)
  var network=state.logistics.reachable(start,"")
  for segment in roads.segments.values():
   widths[segment.width]=true
   if Vector2i(segment.a/800)!=Vector2i(segment.b/800):crossings+=1
  for cell in data.chunks:
   if data.chunks[cell].biome=="field" and not roads.cells.has(cell) and data.chunks[cell].buildings.is_empty():fields+=1
  for base in data.bases.values():
   var id=state.logistics.nearest(base.road_entry)
   all_bases_connected=all_bases_connected and network.has(id) and state.logistics.points[id].distance_to(base.road_entry)<350
  check(widths.size()==3 and fields>20 and crossings>0,"roads have three scales, fields without roads, and cross-chunk joins")
  check(network.size()==state.logistics.points.size() and all_bases_connected,"shared transport graph reaches every headquarters")
 game=GAME.new();root.add_child(game);game.start_level(42,3);game.resume()
 game.sound.muted=true
 var state=game.strategy.state
 check(game.player.position==game.level.model.spawn and not game.level.blocked(game.player.position,20),"actual player starts on a clear neutral tile")
 game.view.toggle_map()
 var atlas
 for node in game.view.panel.get_children():
  if node.get_script()==MAP:atlas=node;break
 if atlas!=null:
  var target=state.territories["zone-2-3"]
  var point=target.bounds.get_center()*atlas.MAP_SCALE
  atlas.zoom_at(point,2.0)
  var previous=atlas.offset
  atlas.select_at(point*atlas.zoom+atlas.offset)
  var ui=game.view.strategy_view
  check(ui.selected==target.id and ui.current_tab=="territory" and atlas.offset==previous and atlas.zoom==2,"map selects inline with zoom and position intact")
  check("Гарнизон" in ui.live_label.text and "Подкрепления" in ui.live_label.text and "Снабжение" in ui.live_label.text and not ("Технологии" in ui.live_label.text),"selected province supplies concise strategic details")
  ui.toggle_map_details()
  check("Технологии" in ui.live_label.text,"expanded province supplies strategic details")
  ui.toggle_map_details()
  ui.show_legend()
  check(ui.legend_scroll.visible and not ui.details_scroll.visible,"legend opens beside the same map")
  ui.show_legend()
  check(ui.details_scroll.visible and ui.selected==target.id,"returning from legend keeps selected province")
 else:check(false,"atlas exists")
 game.resume()
 state.time=450
 game.atmosphere.refresh=0;game.atmosphere._process(.2);game.atmosphere._process(.2)
 var shadow_count=0
 var lamp_count=0
 for light in game.atmosphere.lights:
  if light.node.shadow_enabled:shadow_count+=1
  if light.node.visible:lamp_count+=1
 check(shadow_count==0 and lamp_count>0,"night lamps render with zero shadow casters")
 var save=SAVE.new()
 var path="user://country-atlas-test.dat"
 for generation in [2,3,4,5,6]:
  print("RELOAD generation ",generation)
  await process_frame
  game.start_level(42,generation);game.resume()
  await process_frame
  var spawn=game.level.model.spawn
  var wrote=save.save_game(game,path)
  var read=save.load_game(game,path) if wrote==OK else wrote
  check(wrote==OK and read==OK and game.level.model.generation==generation and game.player.position.is_equal_approx(spawn),"campaign reload preserves its version and spawn %d"%generation)
 DirAccess.remove_absolute(path)
 game.queue_free()
 await process_frame
 await process_frame
 print("COUNTRY_ATLAS failures=",failures)
 quit(1 if failures else 0)
