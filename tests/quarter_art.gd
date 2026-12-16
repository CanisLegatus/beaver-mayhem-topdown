extends SceneTree
const Catalog=preload("res://scripts/world/building_theme_catalog.gd")
const Quarter=preload("res://scripts/world/quarter_dressing.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
const ChunkGeometry=preload("res://scripts/world/chunk_geometry.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const Game=preload("res://scripts/game.gd")
var failures:=0
var checks:=0

class Roads:
 var edges:=[{"a":Vector2(0.,433.),"b":Vector2(426.,433.),"width":85.},
  {"a":Vector2(426.,433.),"b":Vector2(800.,433.),"width":85.},
  {"a":Vector2(426.,433.),"b":Vector2(426.,800.),"width":85.}]
 func nearby_segments(_cell):return edges

class Model:
 var world_seed:=13
 var generation:=9
 var country:=Roads.new()
 var bases={}
 var spawn:=Vector2(-900.,-500.)
 var tavern={"position":Vector2(-1000.,-400.)}
 var trump={"position":Vector2(-1100.,-300.)}
 var chunks={Vector2i.ZERO:{"cell":Vector2i.ZERO,"props":[
  {"position":Vector2(158.,202.),"type":"cart","scale":.9,"angle":0.,"district_market_stall":true},
  {"position":Vector2(260.,202.),"type":"cart","scale":.9,"angle":0.,"district_market_stall":true}],"buildings":[]}}
 var district_plans={"zone":{"parcels": [
  {"id":"square","use":"plaza","cell":Vector2i.ZERO,"footprint":Rect2(104,158,210,146),
   "path":PackedVector2Array([Vector2(209,303),Vector2(209,433)]),
   "stalls":[Vector2(158.,202.),Vector2(260.,202.)],"workpoint":Vector2(209.,237.),"approach":Vector2(209.,303.)},
  {"id":"dwelling","use":"building","cell":Vector2i.ZERO,"footprint":Rect2(500,175,160,145),
   "path":PackedVector2Array([Vector2(580,320),Vector2(580,433)])}]}}
 func province(_c):return "zone"
 func flooded(_r):return false
 func cell_seed(cell,n):return world_seed*1378907+cell.x*15237+cell.y*7751+n*23711

func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures+=1
  if failures<=20:printerr("FAIL quarter-art: ",label)

func _initialize():run.call_deferred()

func test_specs():
 for faction in ["beaver","redneck"]:
  var base:=Catalog.footprint(faction,"hospital")
  check(base.has_entry and base.served_type=="hospital" and base.clear_apron.position.y==base.size.y,"serviced hospital parcel faces south")
  check(ResourceLoader.exists("res://assets/"+Catalog.ART+base.render_variant+".png"),"generated image imported")
  for source in [Vector2(200,160),Vector2(160,120),Vector2(120,80)]:
   for turn in 4:
    var dim=Orientation.size_of(source,turn)
    var info={"rect":Rect2(Vector2(300,500),dim),"cells":Layouts.make(dim,"rectangle"),
     "form":"rectangle","civic_kind":"hospital","type":"hospital","regional_style":faction,"seed":13}
    Orientation.configure(info,source,turn,false)
    var used:=Catalog.native_geometry(info)
    var geo:=Geometry.new();geo.setup(info)
    check(geo.door_position.is_equal_approx(used.local_door),"native threshold anchored")
    check((Orientation.transform_of(source,turn)*used.canonical_door).is_equal_approx(geo.door_position),"rotation inherits inset")
    check(not geo.blocked(info.rect.position+info.entrance_local+info.entrance_normal*32.,18.),"solid shell does not invade approach")
    var regions:=Catalog.roof_regions(source,used.canonical_door.x,Vector2(640,430))
    check(regions[0][0].end.x==regions[1][0].position.x and regions[0][0].end.x==used.canonical_door.x,"art entry split matches portal")
    check(regions[0][0].position==Vector2.ZERO and regions[1][0].end==source,"paint cannot leave occupied lot")
 for label in ["market_square","suburb","park","garden","flowerbed","pavement","trash"]:
  var asset:=Catalog.footprint("redneck",label)
  check(not asset.has_entry and asset.served_type=="" and not asset.clear_apron.has_area(),"decor not a false doorway")

func test_quarters():
 var square_count:=0
 var quiet_count:=0
 for seed_ in range(65):
  var m:=Model.new();m.world_seed=seed_
  var stops:=[{"position":Vector2(698.,212.)}]
  var target:=m.district_plans.zone.parcels[0].footprint as Rect2
  var stable:=Quarter.mark(m,Vector2i.ZERO,"centre",stops)
  var market:Dictionary={}
  var bins:=0
  var flowers:=0
  for s:Dictionary in stable:
   check(Quarter.fits(m,Vector2i.ZERO,s,stops),"lots avoid foot and road, seed %d"%seed_)
   if s.render_variant=="market_square":market=s
   if s.render_variant=="trash":bins+=1
   if s.render_variant=="flowerbed":flowers+=1
  check(bins<=1 and flowers<=2,"central planting and bin limits")
  check(not market.is_empty() and market.rect==target,"only actual planned plaza")
  square_count+=int(not market.is_empty())
  check(stable==Quarter.mark(m,Vector2i.ZERO,"town",stops),"centre is seeded")
  var quiet:=Quarter.mark(m,Vector2i.ZERO,"suburb",stops)
  check(not quiet.any(func(row):return row.render_variant=="market_square"),"no synthetic market in quiet district")
  quiet_count+=int(quiet.any(func(row):return row.render_variant=="suburb"))
  var sites:=Quarter.install(m,Vector2i.ZERO,"centre",stops)
  var data:Dictionary=m.chunks[Vector2i.ZERO]
  var prop_count:int=data.props.size()
  var boxes=ChunkGeometry.prepare(data,1)
  check(sites==Quarter.install(m,Vector2i.ZERO,"centre",stops) and data.props.size()==prop_count,"idempotent decoration")
  var faces:Array=boxes.props.map(func(prop):return prop.regional_art)
  check(faces.has(Catalog.ART+"stall_red") and faces.has(Catalog.ART+"stall_green"),"plaza geometry retains both physical carts")
  for native:Dictionary in boxes.props:
   check(Obstacles.solid_prop(native.type) and native.rect.has_area(),"monument/stalls use real obstacles")
   check(Catalog.ART in native.regional_art and ResourceLoader.exists("res://assets/"+native.regional_art+".png"),"authored graphic present")
  m.generation=8
  check(Quarter.mark(m,Vector2i.ZERO,"centre",stops).is_empty(),"published v8 topology unchanged")
 print("Quarter fixtures ",square_count," centres, ",quiet_count," residential sites.")

func live():
 root.size=Vector2i(960,540)
 var game=Game.new();root.add_child(game);await process_frame
 if game.level.model.generation!=8:game.start_level(42,8)
 game.resume();game.sound.muted=true;game.set_immortal(true)
 # Base has only Gen8. Activate graphics gate on this untouched real world.
 # Synthetic centre tests above cover the Gen9 planner data contract.
 game.level.model.generation=9
 for faction:String in ["beaver","redneck"]:
  var h:Dictionary={}
  for region in game.level.model.civic_sites.values():
   var candidate:Dictionary=region.get("hospital",{})
   if candidate.is_empty() or game.level.model.owner_at(candidate.cell)!=faction or game.level.loaded.has(candidate.cell):continue
   h=candidate;break
  check(not h.is_empty(),"actual "+faction+" hospital site")
  if h.is_empty():continue
  game.strategy.state.security.record(str(h.province)).permit_until=game.strategy.state.time+180.
  game.player.position=h.approach;game.player.velocity=Vector2.ZERO
  game.level.stream_at(h.approach,true)
  game.external_action_age=0.0;game.camera.reset_smoothing();game.camera.force_update_scroll()
  await physics_frame;await physics_frame;await process_frame
  var live_node
  for shell in game.level.loaded[h.cell].buildings:
   if shell.data.get("id","")==h.id:live_node=shell;break
  check(is_instance_valid(live_node) and live_node.textures.has("themed_civic") and not live_node.has_node("CivicInsignia"),"authored hospital replaces generic decorations")
  check(game.nearby_building().get("id","")==h.id,"same real building door")
  if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("/tmp/quarter-hospital-"+faction+".png")
  var key:=InputEventKey.new();key.keycode=KEY_G;key.physical_keycode=KEY_G;key.pressed=true
  game._input(key);await process_frame
  check(game.mode=="building" and game.active_portal.id==h.id and game.separated!=null,"G opens native hospital")
  if game.mode!="building":continue
  check(not game.separated.at_service(),"threshold does not grant service")
  game._close_separate();await process_frame
  check(game.mode=="playing" and game.player.position.distance_to(h.approach)<56.,"native egress remains clear")
 game.queue_free();await process_frame

func run():
 test_specs()
 test_quarters()
 if not OS.get_cmdline_user_args().has("--model-only"):await live()
 print("Quarter art ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
