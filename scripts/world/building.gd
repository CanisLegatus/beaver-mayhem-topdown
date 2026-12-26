extends Node2D
const MetropolisArt=preload("res://scripts/world/metropolis_art.gd")
const MetropolisOverlay=preload("res://scripts/world/metropolis_overlay.gd")
const ServiceRoofs=preload("res://scripts/world/service_roof_art.gd")
const BuildingTheme=preload("res://scripts/world/building_theme_catalog.gd")
const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Support=preload("res://scripts/world/campus_support_art.gd")
const ProvinceArt=preload("res://scripts/world/province_art.gd")
const Hamlet=preload("res://scripts/world/old_hamlet_architecture.gd")
const Outcast=preload("res://scripts/world/outcast_district_architecture.gd")
const Dam=preload("res://scripts/world/beaver_dam_architecture.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Lumber=preload("res://scripts/world/district_lumber_architecture.gd")
const SpaceX=preload("res://scripts/world/district_spacex_architecture.gd")
var game
var data={}
var walls=[]
var furniture=[]
var dividers=[]
var roof:Node2D
var roof_alpha=1.0
var exterior_only:=false
var lumber_shell_only:=false
var lumber_can_cull:=false
var tower_active:=false
var tower_info:Dictionary={}
var tower_occupied:=false
var tower_wide:=false
var tower_taller:=false
var skyline_bounds:=Rect2()
var reveal=false
var textures={}
var modular=false
var door_position=Vector2(120,290)
var resident_positions=[]
var district_plan={}
var oriented_art
var service_style:Dictionary={}
var porch_art:Node2D
var door_normal=Vector2.DOWN
class RotatedArt extends Node2D:
 var data:Dictionary
 var walls:Array
 var dividers:Array
 var furniture:Array
 var textures:Dictionary
 var game
 var blueprint:Dictionary

func setup(g,info,geometry=null):
 game=g
 data=info
 position=data.rect.position
 texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 # Registered ordinary lots have a separate playable room and one-way exterior threshold.
 # Keep true open arcade estates, non-portal preview and unregistered scenery unchanged.
 exterior_only=game!=null and data.has("id") and not data.has("civic_kind") and data.get("type","")!="mansion" and game.level.model.district_preview.is_empty() and not "--show-legacy-planar-interiors" in OS.get_cmdline_user_args()
 for type in (["shed"] if exterior_only else ["shed","bed","table","bar","wardrobe","chair","stove"]):
  if game!=null and ResourceLoader.exists("res://assets/"+type+".png"):textures[type]=game.assets.get_texture(type)
 if geometry==null:
  geometry=preload("res://scripts/world/building_geometry.gd").new()
  geometry.setup(info)
 modular=geometry.modular
 door_position=geometry.door_position
 door_normal=Orientation.facing(data)
 walls=geometry.walls
 furniture=geometry.furniture
 dividers=geometry.dividers
 resident_positions=geometry.resident_positions
 district_plan=geometry.district_plan
 if ((not district_plan.is_empty() and not is_spacex_architecture()) or data.get("district_service",false)) and game!=null:
  for key in ["floor_wood","floor_workshop","roof_v3_0","roof_v3_2"]:
   var texture=game.assets.get_texture(key)
   if texture!=null:textures[key]=texture
 if district_plan.get("architecture","")=="beaver_dam" and game!=null:
  for key in Dam.KEYS:
   var texture=game.assets.get_texture(key)
   if texture!=null:textures[key]=texture
 if (data.has("outcast_role") or data.has("regional_style")) and game!=null:
  for key in Outcast.KEYS:
   var texture=game.assets.get_texture(key)
   if texture!=null:textures[key]=texture
 if data.has("hamlet_role") and game!=null:
  for key in Hamlet.KEYS:
   var texture=game.assets.get_texture(key)
   if texture!=null:textures[key]=texture
 for rect in walls:add_solid(rect)
 for item in furniture:add_solid(item.rect)
 if data.has("id"):add_portal_threshold()
 var civic_asset:=BuildingTheme.hospital_asset(data)
 if game!=null and game.level.model.generation>=9 and not civic_asset.is_empty():
  var custom=game.assets.get_texture(civic_asset)
  if custom!=null:textures["themed_civic"]=custom
 if game!=null and game.level.model.generation>=9 and not textures.has("themed_civic"):
  if ServiceRoofs.role(data)!="":
   var faction:String=data.get("regional_style","")
   if faction=="":faction=game.level.model.owner_at(Vector2i((position/800.).floor()))
   service_style=ServiceRoofs.spec(data,faction)
   if not service_style.is_empty():
    service_style["door"]=geometry.visual_transform.affine_inverse()*door_position
    if service_style.ornament.has_area():textures["service_roof_kit"]=game.assets.get_texture(ServiceRoofs.ATLAS)

 # New atlas only: keep the exact visible porch and silhouette, skip fully occluded interior.
 lumber_can_cull=not exterior_only and game!=null and game.level.model.world_pack!=null and game.level.model.world_pack.layout_id in [MetropolisOverlay.NEIGHBORHOOD_ID,MetropolisOverlay.INNER_DISTRICTS_ID,MetropolisOverlay.INNER_THROUGH_STREETS_ID,MetropolisOverlay.INNER_REPLAN_ID,MetropolisOverlay.DISTRICT_IDENTITY_ID] and district_plan.has("farm") and district_plan.has("rooms") and not data.has("civic_kind") and service_style.is_empty() and textures.has("roof_v3_0" if district_plan.farm else "roof_v3_2") and not "--neighborhood-full-interiors" in OS.get_cmdline_user_args()
 lumber_shell_only=lumber_can_cull
 roof=Node2D.new()
 roof.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
 roof.z_index=3500
 if game!=null and game.level!=null:
  tower_info=MetropolisArt.profile(game.level.model,data)
 tower_active=not tower_info.is_empty()
 if tower_active:
  # Physical collision and draw depth derive from the real ground footprint.
  roof.z_index=int((position.y+data.rect.size.y)/64.)+19
  tower_wide=MetropolisArt.wants_terrace(tower_info)
  tower_taller=game.level.model.world_pack!=null and MetropolisOverlay.has_frontage(game.level.model.world_pack.layout_id)
  skyline_bounds=MetropolisArt.dimensions(tower_info,door_position,tower_wide,tower_taller)
 add_child(roof)
 roof.draw.connect(draw_roof)
 if data.has("civic_kind") and not textures.has("themed_civic") and service_style.is_empty():
  var insignia:=Node2D.new();insignia.name="CivicInsignia";insignia.z_index=3501
  add_child(insignia);insignia.draw.connect(func():_draw_civic_insignia(insignia))
 if data.get("visible_entrance",false):
  porch_art=Node2D.new();porch_art.name="Doorstep";porch_art.position=door_position
  porch_art.rotation=door_normal.angle()-PI*.5
  add_child(porch_art);porch_art.draw.connect(draw_porch_sprite)
 if data.get("district_turn",0)!=0:
  oriented_art=RotatedArt.new()
  oriented_art.game=game;oriented_art.data=geometry.canonical_info;oriented_art.textures=textures
  oriented_art.transform=geometry.visual_transform;oriented_art.texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
  var inverse:Transform2D=geometry.visual_transform.affine_inverse()
  # Exterior art uses only perimeter walls; canonical navigation retains all shapes.
  oriented_art.walls=Orientation.rects(_perimeter_walls(walls,dividers,data.rect.size,modular) if exterior_only else walls,inverse)
  if not exterior_only:
   oriented_art.dividers=Orientation.rects(dividers,inverse)
   oriented_art.furniture=Orientation.pieces(furniture,inverse)
  oriented_art.blueprint=geometry.canonical_plan
  add_child(oriented_art);oriented_art.draw.connect(draw_turned_interior)
  roof.transform=geometry.visual_transform

func add_portal_threshold()->void:
 # Player-only and one-way out, so older saves already inside a legacy shell
 # never become trapped. Civilians can still use their scheduled door route.
 var gate:=StaticBody2D.new()
 gate.position=door_position
 gate.collision_layer=256
 gate.collision_mask=0
 gate.rotation=door_normal.angle()+PI*.5
 var shape:=RectangleShape2D.new()
 shape.size=Vector2(133,9)
 var barrier:=CollisionShape2D.new()
 barrier.shape=shape;barrier.one_way_collision=true
 barrier.one_way_collision_margin=3.0
 gate.add_child(barrier);add_child(gate)
func add_solid(rect:Rect2):
 var body=StaticBody2D.new();body.set_meta("solid_rect",rect);body.position=rect.get_center();body.collision_layer=1;body.collision_mask=0
 var collision=CollisionShape2D.new();var shape=RectangleShape2D.new();shape.size=rect.size;collision.shape=shape;body.add_child(collision);add_child(body)
func blocked(world_pos:Vector2,padding=18.0)->bool:
 var p=world_pos-position
 for rect in walls:
  if rect.grow(padding).has_point(p):return true
 for f in furniture:
  if f.rect.grow(padding).has_point(p):return true
 return false
func _process(dt):
 if not is_instance_valid(game.player):return
 var rect=Rect2(position,data.rect.size)
 var distance=game.player.position.distance_to(rect.get_center())
 var was_revealed=reveal
 if data.has("id") and not contains_floor(game.player.position):reveal=false
 elif not district_plan.is_empty() or data.get("district_service",false) or data.has("frontier_art_role") or data.has("regional_style"):reveal=contains_floor(game.player.position)
 elif (contains_floor(game.player.position) if modular else rect.grow(40).has_point(game.player.position)) or distance<185:reveal=true
 elif not rect.grow(90).has_point(game.player.position) and distance>230:reveal=false
 roof_alpha=move_toward(roof_alpha,0.0 if reveal else 1.0,dt*3.2)
 if tower_active:
  var target:=1.0
  var local:Vector2=game.player.position-position
  if reveal:target=0.0
  elif game.player.z_index<=roof.z_index and skyline_bounds.grow(17.).has_point(local) and not tower_taller:target=.32
  if tower_taller:
   var material:ShaderMaterial
   var reveal_context=game.get("metropolis_street_reveal")
   if not reveal and is_visible_in_tree() and game.mode=="playing" and reveal_context!=null and not game.player.dead and game.player.status.blind<=0.0:
    var projection:=Rect2(position+skyline_bounds.position,skyline_bounds.size)
    material=reveal_context.material_for(projection,game.player.position)
   if roof.material!=material:roof.material=material
  roof_alpha=move_toward(float(roof.modulate.a),target,dt*4.5)
  var occupied:=is_occupied_site()
  if tower_occupied!=occupied:
   tower_occupied=occupied
   roof.queue_redraw()
 roof.modulate.a=roof_alpha
 if lumber_can_cull:
  var shell=not is_occupied_site() and roof_alpha>=1.0 and not reveal
  if shell!=lumber_shell_only:
   lumber_shell_only=shell
   queue_redraw()
   if is_instance_valid(oriented_art):oriented_art.queue_redraw()
 if not exterior_only and (data.has("outcast_role") or data.has("regional_style")) and was_revealed!=reveal:refresh_district_art()
func is_spacex_architecture()->bool:
 return district_plan.get("architecture","")=="spacex"
func is_occupied_site()->bool:
 var cell=Vector2i(position/800)
 return is_instance_valid(game.strategy) and game.strategy.state.has_outcast_occupation(game.level.model.province(cell))
func refresh_district_art():
 queue_redraw()
 if is_instance_valid(oriented_art):oriented_art.queue_redraw()
 if is_instance_valid(porch_art):porch_art.queue_redraw()

func draw_porch_sprite():
 var key:String={"beaver":"porch_dam","redneck":"porch_farm","spacex":"porch_sx","neutral":"porch_hamlet"}.get(data.get("regional_style",""),"porch_hamlet")
 var tex=game.assets.get_texture("district_streets/"+key)
 var extent=Vector2(83,32) if data.type!="barn" else Vector2(94,35)
 var pad=Rect2(Vector2(-extent.x*.5,1),extent)
 if is_occupied_site():
  var shell=game.assets.get_texture("district_outcast/bunk")
  if shell:porch_art.draw_texture_rect(shell,pad,false,Color("9bab91"))
  return
 if tex:porch_art.draw_texture_rect(tex,pad,false)

func draw_turned_interior():
 if data.has("civic_kind"):return
 var art=oriented_art
 var plan:Dictionary=art.blueprint
 if exterior_only:
  _draw_portal_exterior(art,art.data,plan,art.walls)
  return
 if is_occupied_site():
  if not reveal:return
  var echo=occupied_plan()
  echo.door=plan.get("door",art.transform.affine_inverse()*door_position)
  echo.rooms=Orientation.pieces(echo.rooms,art.transform.affine_inverse())
  echo.lamps=[Vector2(28,28),Vector2(art.data.rect.size.x-29,29)]
  Outcast.draw_interior(art,echo,true)
 elif art.data.has("hamlet_role"):Hamlet.draw_interior(art,plan)
 elif art.data.has("beaver_dam_role"):Dam.draw_interior(art,plan)
 elif plan.get("architecture","")=="spacex":SpaceX.draw_interior(art,plan)
 elif plan.has("farm") and plan.has("rooms"):Lumber.draw_interior(art,plan,lumber_shell_only)
 else:_draw_turned_generic(art)

func _draw_turned_generic(art)->void:
 # Compact normal shops and houses still rotate but have no bespoke lumber
 # blueprint. Use their own canonical floor, collision walls and furniture.
 var info:Dictionary=art.data
 var floor_key:="floor_stone" if info.type=="shop" else "floor_wood"
 var floor_tex=game.assets.get_texture(floor_key)
 for cell:Vector2i in info.cells:
  var p:=Vector2(cell)*40.
  Lumber.plank(art,Rect2(p,Vector2.ONE*40.),floor_tex,Color("cfba9e"),Color("765b49"))
 for item:Dictionary in art.furniture:
  if art.textures.has(item.type):art.draw_texture_rect(art.textures[item.type],item.rect.grow(3.),false)
  else:art.draw_rect(item.rect,Color("705644"))
 for wall:Rect2 in art.walls:
  art.draw_rect(wall.grow(1.),Color("354239"))
  art.draw_rect(wall,Color("ae8968"),false,1.0)

func draw_turned_roof():
 var art=oriented_art
 var plan:Dictionary=art.blueprint
 var size:Vector2=art.data.rect.size
 if is_occupied_site():
  Outcast.draw_roof(roof,size,{"role":data.get("occupation_role","archive"),"door":plan.get("door",art.transform.affine_inverse()*door_position)},game.assets,true)
 elif _draw_identity_roof(size):pass
 elif art.data.has("hamlet_role"):Hamlet.draw_roof(roof,size,plan,game.assets)
 elif art.data.has("beaver_dam_role"):Dam.draw_roof(roof,size,plan,game.assets)
 elif plan.get("architecture","")=="spacex":SpaceX.draw_roof(roof,size,plan)
 elif plan.has("farm"):Lumber.draw_roof(roof,size,plan,textures.get("roof_v3_0" if plan.farm else "roof_v3_2"))
 elif not ProvinceArt.draw_roof(roof,art.data,game.assets,false):
  for cell:Vector2i in art.data.cells:
   var tile:=Rect2(Vector2(cell)*40.,Vector2.ONE*40.)
   roof.draw_rect(tile,Color("846c5e"))
   roof.draw_rect(tile.grow(-1.5),Color("ae9984"),false,1.0)

func _draw():
 if data.has("civic_kind"):_draw_civic_apron();return
 if is_instance_valid(oriented_art):return
 if exterior_only:
  _draw_portal_exterior(self,data,district_plan,_perimeter_walls(walls,dividers,data.rect.size,modular))
  return
 if data.has("regional_style") and is_occupied_site():
  if reveal:Outcast.draw_interior(self,occupied_plan(),true)
  return
 if data.get("sx_support_v8",false):
  Support.interior(self,data,walls,furniture,game.assets);return
 if data.has("hamlet_role"):
  Hamlet.draw_interior(self,district_plan);return
 if data.has("outcast_role"):
  var occupied=is_occupied_site()
  if reveal or not occupied:Outcast.draw_interior(self,district_plan,occupied)
  return
 if district_plan.get("architecture","")=="beaver_dam":
  Dam.draw_interior(self,district_plan);return
 if data.has("frontier_art_role"):
  draw_frontier_interior();return
 if is_spacex_architecture():
  SpaceX.draw_interior(self,district_plan);return
 if not district_plan.is_empty():
  Lumber.draw_interior(self,district_plan,lumber_shell_only);return
 if modular:
  draw_modular();return
 draw_floor(Rect2(Vector2.ZERO,data.rect.size))
 for f in furniture:
  if textures.has(f.type):draw_texture_rect(textures[f.type],f.rect.grow(4),false)
  else:draw_style_box(game.log_style,f.rect)
 for rect in walls:
  draw_wall(rect)
 draw_rect(Rect2(230,90,10,37),Color("edc780"))
 draw_line(Vector2(80,282),Vector2(160,282),Color("e5c58b"),3)
func draw_frontier_interior():
 var data_chunk:Dictionary=game.level.model.chunks[Vector2i(position/800)]
 var theme=preload("res://scripts/world/district_frontier_preview.gd").active_theme(game,data_chunk)
 var finish:Color={"beaver":Color("c89c6b"),"neutral":Color("b1ac9a"),"outcast":Color("766b87")}[theme]
 var floor_key="floor_stone" if theme=="outcast" else "floor_wood"
 var floor_tex=game.assets.get_texture(floor_key)
 var bounds=Rect2(Vector2.ZERO,data.rect.size)
 if floor_tex:draw_texture_rect_region(floor_tex,bounds,bounds,finish,false,false)
 else:draw_rect(bounds,finish.darkened(.32))
 if theme=="outcast":
  var center=bounds.get_center()
  draw_arc(center,37,0,TAU,32,Color("968aa0"),2,true)
  draw_arc(center,28,0,TAU,16,Color("796882"),1.5,true)
 else:
  var runner=Rect2(door_position-Vector2(24,60),Vector2(48,55))
  draw_rect(runner,Color("73523a") if theme=="beaver" else Color("506469"))
  for row in 6:draw_line(runner.position+Vector2(4,5+row*8),runner.position+Vector2(44,5+row*8),finish.darkened(.14),1)
 for item in furniture:
  if textures.has(item.type):draw_texture_rect(textures[item.type],item.rect.grow(3),false,finish.lightened(.21))
  else:draw_rect(item.rect,finish.darkened(.31))
 for wall in walls:
  draw_rect(wall.grow(1),Color("29282d"))
  draw_rect(wall,finish.darkened(.36))
 draw_line(door_position+Vector2(-45,0),door_position+Vector2(45,0),finish,3)

func occupied_plan()->Dictionary:
 var rooms=[]
 var surfaces=["plank","mosaic","slate","ash"]
 for i in district_plan.get("rooms",[]).size():
  rooms.append({"rect":district_plan.rooms[i].rect,"surface":surfaces[i%surfaces.size()]})
 if rooms.is_empty():rooms.append({"rect":Rect2(Vector2.ONE*9,data.rect.size-Vector2.ONE*18),"surface":"slate"})
 return {"rooms":rooms,"role":data.get("occupation_role","archive"),"door":door_position,"lamps":[Vector2(39,31),Vector2(data.rect.size.x-39,31)]}
func _civic_tint()->Color:
 return {"hospital":Color("#a1dbc3"),"police":Color("#7fa8de"),"civil_admin":Color("#e2bd78")}.get(data.get("civic_kind",""),Color("#c1bbab"))

func _draw_civic_roof()->void:
 if textures.has("themed_civic"):
  BuildingTheme.draw_hospital(roof,data,textures.themed_civic)
  return
 var dim:Vector2=data.get("district_source_size",data.rect.size)
 var ink:=_civic_tint()
 var hue:Color={"beaver":Color("#605748"),"redneck":Color("#6a4c44"),"spacex":Color("#4b6166"),"neutral":Color("#595c51")}.get(data.get("regional_style","neutral"),Color("#575b53"))
 var rect:=Rect2(Vector2.ZERO,dim)
 roof.draw_rect(rect.grow(6.0),Color(.045,.07,.07,.48))
 roof.draw_rect(rect,Color("#242d2b"))
 roof.draw_rect(rect.grow(-5.),hue)
 roof.draw_rect(rect.grow(-10.),hue.lightened(.14))
 roof.draw_line(Vector2(8,dim.y*.46),Vector2(dim.x-8,dim.y*.46),hue.darkened(.29),3.0)
 var bands:=6 if data.civic_kind=="hospital" else 4
 for i in bands:
  var left:=14.0+i*(dim.x-28.0)/float(bands)
  var span:=(dim.x-38.0)/float(bands)
  roof.draw_rect(Rect2(left,16,span,dim.y*.25),Color("#203439"))
  roof.draw_rect(Rect2(left+2,18,span-4,dim.y*.25-5),hue.lerp(ink,.55).darkened(.14))
  roof.draw_line(Vector2(left+3,19),Vector2(left+span-4,19),ink.lightened(.10),1.25)
 for i in 2:
  var at:=Vector2((.22+.56*i)*dim.x,dim.y*.66)
  roof.draw_rect(Rect2(at-Vector2(12,10),Vector2(24,21)),Color("#333b38"))
  for j in 3:roof.draw_line(at+Vector2(-8,j*4-4),at+Vector2(8,j*4-4),hue.lightened(.21),1.5)
 var canonical_door:Vector2=roof.transform.affine_inverse()*Vector2(door_position)
 var door_x:float=canonical_door.x
 var stair:=Rect2(door_x-34.0,dim.y-12.0,68.0,18.0)
 roof.draw_rect(stair,Color("#243937"))
 roof.draw_line(stair.position+Vector2(5,13),stair.position+Vector2(63,13),ink,2.1)

func _draw_civic_insignia(canvas:Node2D)->void:
 var ink:=_civic_tint()
 var at:Vector2=data.rect.size*.61
 canvas.draw_circle(at,21.,Color("#1b2728"))
 canvas.draw_arc(at,21.,0.0,TAU,22,ink,1.8,true)
 match data.civic_kind:
  "hospital":
   canvas.draw_rect(Rect2(at-Vector2(12,3),Vector2(24,6)),ink)
   canvas.draw_rect(Rect2(at-Vector2(3,12),Vector2(6,24)),ink)
  "police":
   canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(-10,-9),at+Vector2(10,-9),at+Vector2(10,4),at+Vector2(0,12),at+Vector2(-10,4)]),ink)
   canvas.draw_circle(at,4.0,Color("#233338"))
  _:
   canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(-13,-5),at+Vector2(0,-12),at+Vector2(13,-5)]),ink)
   canvas.draw_line(at+Vector2(-13,10),at+Vector2(13,10),ink,2.0)
   for x in [-8.,0.,8.]:canvas.draw_line(at+Vector2(x,-2),at+Vector2(x,7),ink,2.0)

func _draw_civic_apron()->void:
 var site:Dictionary=data.civic_site
 var p:Vector2=site.approach
 var point:Vector2=site.road_entry
 var verge:=point+point.direction_to(p)*(float(site.road_width)*.5+3.0)
 var start:Vector2=site.door-position
 var finish:=verge-position
 draw_line(start,finish,Color("#5e6459"),29.0,true)
 draw_line(start,finish,Color("#878c79"),24.0,true)
 var mouth:Rect2=site.get("metropolis_mouth",Rect2())
 if mouth.has_area():
  mouth.position-=position
  draw_rect(mouth,Color("#646c64"))
 var park:Rect2=site.parking
 if park.has_area():
  park.position-=position
  draw_rect(park,Color("#646c64"))
  draw_rect(park.grow(-1.5),Color("#a39874"),false,1.8)

func _draw_identity_roof(size:Vector2)->bool:
 var custom:String=data.get("identity_roof","")
 if custom.is_empty():return false
 var material=game.assets.get_texture(custom)
 if material==null:return false
 roof.draw_texture_rect(material,Rect2(Vector2.ZERO,size),false)
 return true

func draw_roof():
 if not service_style.is_empty():
  ServiceRoofs.draw(roof,service_style,textures.get("service_roof_kit"))
  return
 if data.has("civic_kind"):
  _draw_civic_roof()
  return
 if is_instance_valid(oriented_art):
  draw_turned_roof();return
 if tower_active and MetropolisArt.paint(roof,game.assets,tower_info,door_position,tower_occupied,tower_wide,tower_taller):return
 if data.has("regional_style") and is_occupied_site():
  Outcast.draw_roof(roof,data.rect.size,{"role":data.get("occupation_role","archive"),"door":door_position},game.assets,true);return
 if _draw_identity_roof(data.rect.size):return
 if data.get("sx_support_v8",false):
  if not Support.roof(roof,data,game.assets):draw_campus_roof("house")
  return
 if data.has("hamlet_role"):
  Hamlet.draw_roof(roof,data.rect.size,district_plan,game.assets);return
 if data.has("outcast_role"):
  Outcast.draw_roof(roof,data.rect.size,district_plan,game.assets,is_occupied_site());return
 if district_plan.get("architecture","")=="beaver_dam":
  Dam.draw_roof(roof,data.rect.size,district_plan,game.assets);return
 var pilot_role:String=data.get("frontier_art_role","")
 if pilot_role!="":
  var district=preload("res://scripts/world/district_frontier_preview.gd")
  var cell=Vector2i(position/800)
  var theme=district.active_theme(game,game.level.model.chunks[cell])
  var custom=game.assets.get_texture(district.texture(theme,pilot_role))
  if custom:
   roof.draw_texture_rect(custom,Rect2(Vector2.ZERO,data.rect.size).grow(6),false)
   return
 if is_spacex_architecture():
  SpaceX.draw_roof(roof,data.rect.size,district_plan);return
 if not district_plan.is_empty():
  Lumber.draw_roof(roof,data.rect.size,district_plan,textures.get("roof_v3_0" if district_plan.farm else "roof_v3_2"))
  return
 if data.get("district_service",false):
  Lumber.draw_roof(roof,data.rect.size,{"farm":false,"door":door_position},textures.get("roof_v3_2"))
  roof.draw_rect(Rect2(24,22,122,22),Color("534430"))
  var sign={"tavern":"TAVERN","shop":"ARMORY","workshop":"WORKSHOP"}.get(data.type,"SERVICE")
  roof.draw_string(ThemeDB.fallback_font,Vector2(32,38),sign,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("f4d8ac"))
  return
 if data.has("regional_style") and ProvinceArt.draw_roof(roof,data,game.assets,false):return
 var f=preload("res://scripts/world/terrain.gd").style(self,position+data.rect.size*.5)
 var category={"tavern":"tavern","workshop":"workshop","shop":"armory"}.get(data.type,"house")
 if f=="spacex" and game.level.model.generation>=4:
  draw_campus_roof(category)
  return
 var art=game.assets.get_texture("building_"+f+"_"+category)
 if art!=null:
  if modular:
   # Clip the generated roof material to the existing footprint to retain readable walls.
   for cell in data.cells:
    var tile=Rect2(Vector2(cell)*40,Vector2(40,40))
    var source=Rect2(tile.position/data.rect.size*art.get_size(),tile.size/data.rect.size*art.get_size())
    roof.draw_texture_rect_region(art,tile,source)
  else:roof.draw_texture_rect(art,Rect2(Vector2.ZERO,data.rect.size),false)
  roof.draw_string(ThemeDB.fallback_font,Vector2(18,55),category.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("fff0cf"))
  return
 if modular:
  draw_modular_roof();return
 if textures.has("shed"):roof.draw_texture_rect(textures.shed,Rect2(-10,-10,260,310),false,Color("a3b9b1") if data.type=="tavern" else Color.WHITE)
 roof.draw_string(ThemeDB.fallback_font,Vector2(48,165),data.type.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("f2cd91"))

func draw_campus_roof(category:String):
 var area=Rect2(Vector2.ZERO,data.rect.size)
 if modular and data.form!="rectangle":
  for cell in data.cells:
   var tile=Rect2(Vector2(cell)*40,Vector2.ONE*40)
   roof.draw_rect(tile,Color("3f5260"))
   roof.draw_rect(tile.grow(-2),Color("526671"),false,1)
  return
 roof.draw_rect(area,Color("25313a"))
 roof.draw_rect(area.grow(-7),Color("b4bfbe"))
 roof.draw_rect(area.grow(-16),Color("435663"))
 var center=area.get_center()
 var panels=Rect2(center-Vector2(54,33),Vector2(108,66))
 roof.draw_rect(panels,Color("2a3846"))
 for i in range(3):
  var strip=Rect2(panels.position+Vector2(7+i*33,7),Vector2(28,52))
  roof.draw_rect(strip,Color("477281"))
  roof.draw_rect(strip,Color("6ba0aa"),false,1)
 var led=Color("48d6e9") if category!="tavern" else Color("ef70cb")
 roof.draw_line(Vector2(18,20),Vector2(80,20),led,3)
 roof.draw_line(area.end-Vector2(18,20),area.end-Vector2(80,20),led,3)
 if category!="house":roof.draw_string(ThemeDB.fallback_font,Vector2(28,54),category.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ecfcff"))

func contains_floor(p:Vector2)->bool:
 return Orientation.contains(data,p-position) if modular else data.rect.has_point(p)
func draw_modular():
 for cell in data.cells:
  var p=Vector2(cell)*40
  draw_floor(Rect2(p,Vector2(40,40)))
 for f in furniture:
  if textures.has(f.type):draw_texture_rect(textures[f.type],f.rect.grow(3),false)
 for r in walls:
  draw_wall(r)
 for r in walls:
  if r.size.x>=70:
   for x in range(int(r.position.x)+24,int(r.end.x)-12,80):
    draw_window(Vector2(x+12,r.position.y+4),0)
  elif r.size.y>=70:
   for y in range(int(r.position.y)+25,int(r.end.y)-12,80):draw_window(Vector2(r.position.x+4,y+12),PI/2)
 for step in range(3):draw_line(door_position+Vector2(-43,step*5),door_position+Vector2(43,step*5),Color("c2a371"),3)
 draw_line(door_position+Vector2(-35,-6),door_position+Vector2(35,-6),Color("f4d291"),3)
func draw_modular_roof():
 var tex=game.assets.get_texture("roof_v3_"+str(data.roof))
 if not tex:return
 # Continuous shingle UVs over each occupied footprint tile; no roof over courtyards.
 for c in data.cells:
  var p=Vector2(c)*40
  roof.draw_texture_rect_region(tex,Rect2(p,Vector2(40,40)),Rect2(p,Vector2(40,40)),Color.WHITE,false,false)
 for r in walls:roof.draw_rect(r.grow(3),Color("b29b70"))
 roof.draw_string(ThemeDB.fallback_font,door_position+Vector2(-46,-26),data.type.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("ffe3b0"))

func draw_floor(rect:Rect2):
 if data.has("regional_style"):
  var palette:Array={
   "redneck":["floor_wood","c8b090","876d55"],"spacex":["floor_workshop","96abae","586f77"],
   "beaver":["floor_wood","be9e72","7d654a"],"neutral":["floor_wood","a69d80","706a59"]
  }[data.regional_style]
  Lumber.plank(self,rect,game.assets.get_texture(palette[0]),Color(palette[1]),Color(palette[2]))
  return
 var name="floor_workshop" if data.type in ["workshop","barn"] else "floor_stone" if data.type=="shop" else "floor_wood"
 var tex=game.assets.get_texture(name)
 if tex:draw_texture_rect_region(tex,rect,rect,Color.WHITE,false,false)
func draw_wall(rect:Rect2):
 var tex=game.assets.get_texture("wall_wood")
 draw_rect(rect.grow(1),Color("26382f"))
 if tex:draw_texture_rect_region(tex,rect,Rect2(rect.position,rect.size),Color.WHITE,false,false)
 draw_rect(rect,Color("bd9969"),false,1)

func draw_window(p:Vector2,angle:float):
 var tex=game.assets.get_texture("window_lamp")
 if not tex:return
 draw_set_transform(p,angle)
 draw_texture_rect(tex,Rect2(-17,-17,34,34),false)
 draw_set_transform(Vector2.ZERO)


# Only visible shell/apron art is emitted for accessible portal buildings. The
# colliders, resident slots and separate interior scene are intentionally not changed.
func _draw_portal_exterior(canvas,info:Dictionary,plan:Dictionary,perimeter:Array)->void:
 var rotated:bool=canvas!=self
 if (rotated or info.has("regional_style") or info.has("outcast_role")) and is_occupied_site():return
 if info.has("hamlet_role"):Hamlet.draw_exterior(canvas,plan);return
 if info.has("outcast_role"):Outcast.draw_exterior(canvas,plan);return
 if info.has("beaver_dam_role"):Dam.draw_exterior(canvas,plan);return
 if plan.get("architecture","")=="spacex":SpaceX.draw_exterior(canvas,plan);return
 if plan.has("farm") and plan.has("rooms"):Lumber.draw_exterior(canvas,plan);return
 # No interior painting for campus support buildings or frontier themed shells.
 # Their roof already covers the actual footprint; keep the original doorway mark.
 if info.get("sx_support_v8",false):return
 if info.has("frontier_art_role"):
  var palette={"beaver":Color("c89c6b"),"neutral":Color("b1ac9a"),"outcast":Color("766b87")}
  var theme=preload("res://scripts/world/district_frontier_preview.gd").active_theme(game,game.level.model.chunks[Vector2i(position/800)])
  draw_line(door_position+Vector2(-45,0),door_position+Vector2(45,0),palette[theme],3.)
  return
 # Generic visible edge walls/windows, never partitions or furnishings.
 if rotated:
  for wall:Rect2 in perimeter:
   canvas.draw_rect(wall.grow(1.),Color("354239"))
   canvas.draw_rect(wall,Color("ae8968"),false,1.0)
  return
 for wall:Rect2 in perimeter:draw_wall(wall)
 if modular:
  for wall:Rect2 in perimeter:
   if wall.size.x>=70:
    for x in range(int(wall.position.x)+24,int(wall.end.x)-12,80):draw_window(Vector2(x+12,wall.position.y+4),0)
   elif wall.size.y>=70:
    for y in range(int(wall.position.y)+25,int(wall.end.y)-12,80):draw_window(Vector2(wall.position.x+4,y+12),PI/2)
  for step in range(3):draw_line(door_position+Vector2(-43,step*5),door_position+Vector2(43,step*5),Color("c2a371"),3)
  draw_line(door_position+Vector2(-35,-6),door_position+Vector2(35,-6),Color("f4d291"),3)
 else:
  draw_rect(Rect2(230,90,10,37),Color("edc780"))
  draw_line(Vector2(80,282),Vector2(160,282),Color("e5c58b"),3)

static func _perimeter_walls(source:Array,inner:Array,extent:Vector2,is_modular:bool)->Array:
 var result=[]
 for wall:Rect2 in source:
  if wall in inner:continue
  if is_modular or wall.position.x<1. or wall.position.y<1. or wall.end.x>extent.x-1. or wall.end.y>extent.y-1.:
   result.append(wall)
 return result
