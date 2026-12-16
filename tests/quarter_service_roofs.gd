extends SceneTree
## Native top-down shutters and threshold checks for real Gen9 map seeds.
## godot --headless --path . --fixed-fps 60 --script tests/quarter_service_roofs.gd -- --district-world-next --seed=42
const Art=preload("res://scripts/world/service_roof_art.gd")
const BaseArt=preload("res://scripts/world/building_theme_catalog.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Geom=preload("res://scripts/world/building_geometry.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
const Game=preload("res://scripts/game.gd")
var n:=0
var bad:=0

func _initialize():run.call_deferred()

func check(ok:bool,message:String)->void:
 n+=1
 if not ok:
  bad+=1;printerr("FAIL civic art: ",message)

func _unit(g)->void:
 var all_positions = []
 var atlas:Texture2D=g.assets.get_texture(Art.ATLAS)
 check(atlas!=null and atlas.get_size()==Vector2(384,384),"one small actual shared atlas")
 if atlas==null:return
 var pixels:=atlas.get_image()
 for test_kind:String in ["hospital","police","civil_admin","shop"]:
  for f:String in Art.FACTIONS:
   var part:=Art.region(test_kind,f)
   if test_kind=="hospital":
    check(not part.has_area(),"medical plus not confused with tower")
   else:
    check(part.has_area() and not all_positions.has(part.position),"unique silhouette atlas region")
    check(pixels.get_region(Rect2i(part)).get_used_rect().has_area(),"sprite contains actual opaque pixels")
    check(not part.grow(4.).intersects(Rect2(-1.,0.,1.,384.)),"valid atlas texture coordinates")
    all_positions.append(part.position)
   for turn:int in range(4):
    var source:=Vector2(140,120)
    var dim:=Orientation.size_of(source,turn)
    var mock={"rect":Rect2(Vector2(120,390),dim),
     "cells":Layouts.make(dim,"rectangle"),"form":"rectangle","seed":3,
     "type":test_kind,"civic_kind":test_kind if test_kind!="shop" else "","regional_style":f}
    Orientation.configure(mock,source,turn,false)
    var spec:=Art.spec(mock,f)
    var geo:=Geom.new();geo.setup(mock)
    check(spec.role==test_kind and spec.faction==f and spec.size==source,"native themed spec "+f+"/"+test_kind)
    check((geo.visual_transform*spec.door).is_equal_approx(geo.door_position),"painted portal matches real threshold in rotations")
 check(Art.spec({"type":"sawmill"},"beaver").is_empty(),"no theme steals other buildings")
 check(Art.spec({"type":"shop","form":"wings"},"beaver").is_empty(),"do not fill a visibly open court")

func _check_first(g,data:Dictionary,kind:String,faction:String,enter:bool)->bool:
 var cell:Vector2i=data.get("cell",Vector2i((Vector2(data.rect.position)/800.).floor()))
 var door:Vector2=Vector2(data.rect.position)+Orientation.local_door(data)
 var approach:Vector2=data.get("approach",door+Orientation.facing(data)*35.)
 if not str(data.get("id","")).is_empty():
  # Police raw markers overlap the reserved car. Use the actual game-side
  # pavement apron, using its validate-before-entry path, not raw coordinates.
  var sidewalk:Dictionary=g.building_portals.resolve(g.level,data.id,approach)
  if not sidewalk.is_empty():approach=sidewalk.approach
 g.player.position=approach;g.player.velocity=Vector2.ZERO
 g.level.stream_at(approach,true)
 g.external_action_age=0.;g.camera.reset_smoothing();g.camera.force_update_scroll()
 await physics_frame;await physics_frame;await process_frame
 if not g.level.loaded.has(cell):return false
 for b in g.level.loaded[cell].buildings:
  if b.data.rect!=data.rect or b.data.get("id","")!=data.get("id",""):continue
  var label:=faction+"/"+kind
  if kind=="hospital" and faction!="spacex":
   check(b.textures.has("themed_civic") and b.service_style.is_empty(),"retains native authored hospital: "+label)
  else:
   check(b.service_style.get("role","")==kind and b.service_style.get("faction","")==faction,"streamed native roof in "+label)
   if kind!="hospital":check(b.textures.get("service_roof_kit")==g.assets.get_texture(Art.ATLAS),"atlas shared with live roof")
   check((b.roof.transform*Vector2(b.service_style.get("door",Vector2.INF))).is_equal_approx(b.door_position),"rotation places actual door stripe")
  check(not b.has_node("CivicInsignia"),"no duplicated old generic insignia roof")
  check(b.roof.visible and b.roof_alpha>.96 and not b.reveal,"frontage keeps rooftop visible: "+label+" approach="+str(approach)+" position="+str(g.player.position)+" rect="+str(b.data.rect))
  b.roof.queue_redraw();await process_frame
  if DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args():
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("/tmp/q2-seed%d-%s-%s.png"%[g.world_seed,faction,kind])
  if not enter:return true
  var near:Dictionary=g.nearby_building()
  check(near.get("id","")==data.id and near.get("kind","")==kind,"same working portal resolves in "+label+" near="+str(near))
  if near.get("id","")!=data.id:return true
  var evt:=InputEventKey.new();evt.keycode=KEY_G;evt.physical_keycode=KEY_G;evt.pressed=true
  g._input(evt);await process_frame
  check(g.mode=="building" and g.active_portal.id==data.id,"keyboard uses original real door: "+label)
  if g.mode=="building":
   g._close_separate();await process_frame
   check(g.mode=="playing" and g.player.position.distance_to(approach)<58.,"matching clear egress")
  return true
 return false

func run()->void:
 root.size=Vector2i(960,540)
 var game=Game.new();root.add_child(game)
 await process_frame
 game.sound.muted=true;game.set_immortal(true)
 _unit(game)
 if "--unit-only" in OS.get_cmdline_user_args():
  print("Quarter services unit n=",n," failures=",bad)
  game.queue_free();await process_frame;quit(1 if bad else 0);return
 var m=game.level.model
 check(m.generation==9,"real Gen9 world, no fixture override")
 if m.generation!=9 or m.district_pilot.is_empty():
  game.queue_free();await process_frame;quit(1);return
 var seen: Dictionary={}
 for kind:String in ["hospital","police","civil_admin","shop"]:
  for faction:String in Art.FACTIONS:
   var choices:Array=[]
   if kind=="shop":
    if faction=="redneck":
     var shop:Dictionary=m.district_pilot.shop
     for b:Dictionary in m.chunks[shop.cell].buildings:
      if b.get("id","")==shop.portal_id:
       var home:=b.duplicate()
       home.merge({"cell":shop.cell,"approach":shop.approach})
       choices.append(home);break
    else:
     for chunk:Dictionary in m.chunks.values():
      if m.owner_at(chunk.cell)!=faction:continue
      for info:Dictionary in chunk.buildings:
       if Art.role(info)=="shop":choices.append(info)
   else:
    for regional in m.civic_sites.values():
     var info:Dictionary=regional.get(kind,{})
     if info.is_empty() or info.get("shared_hq",false) or m.owner_at(info.cell)!=faction:continue
     choices.append(info)
   var found:=false
   for site:Dictionary in choices:
    var city:Vector2i=site.get("cell",Vector2i((Vector2(site.rect.position)/800.).floor()))
    if not m.chunks.has(city):continue
    var record=game.strategy.state.security.record(m.province(city))
    record.permit_until=game.strategy.state.time+3600.
    if await _check_first(game,site,kind,faction,kind!="shop" or faction=="redneck"):
     found=true;break
   if found:seen[faction+"/"+kind]=true
 print("Roof seed ",game.world_seed," native streamed skins=",seen.keys())
 check(seen.size()>=8,"diverse actual services from all factions")
 for f:String in Art.FACTIONS:
  check(seen.has(f+"/hospital") and seen.has(f+"/police"),"live med/police in "+f)
 check(seen.has("redneck/shop"),"real generator's plaza shop")
 game.queue_free();await process_frame
 print("Quarter service live n=",n," failures=",bad)
 quit(1 if bad else 0)
