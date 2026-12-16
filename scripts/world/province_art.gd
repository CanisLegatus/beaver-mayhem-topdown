extends RefCounted

const District=preload("res://scripts/world/campaign_districts.gd")
const Shapes=preload("res://scripts/world/beaver_dam_preview.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const ART="district_world/"
const ASSETS={
 "redneck":["farm_maples","farm_timber","farm_crop","farm_tractor"],
 "spacex":["sx_panels","sx_cargo","sx_dishes","sx_vents"],
 "beaver":["dam_willow","dam_tangle","dam_pier","dam_reeds"],
 "neutral":["ham_birches","ham_fence","ham_rows","ham_well"]
}
const SHAPES={
 "redneck":[["tree_v3_1",130.0],["timber",102.0],["garden",122.0],["tractor",91.0]],
 "spacex":[["garden",120.0],["cart",90.0],["workbench",95.0],["crate",91.0]],
 "beaver":[["tree_v3_0",132.0],["logs",103.0],["timber",120.0],["wheat",102.0]],
 "neutral":[["tree_v3_0",128.0],["fence",100.0],["garden",126.0],["well",85.0]]
}
const TERRAIN={
 "redneck":[Color("8a9363"),Color("b6a36f"),Color("9b8f71"),Color("9d9a74")],
 "spacex":[Color("6d8188"),Color("929c9c"),Color("869ca1"),Color("8faaa9")],
 "beaver":[Color("5d7e66"),Color("71875f"),Color("88836a"),Color("647e72")],
 "neutral":[Color("737b65"),Color("979371"),Color("89846f"),Color("807d65")]
}
const ROOFS={
 "redneck":["roof_v3_0","roof_v3_2"],"spacex":["district_sx_dispatch_roof","roof_v3_2"],
 "beaver":["district_beaver/lodge","district_beaver/bunkhouse"],
 "neutral":["district_hamlet/izba","district_hamlet/shed"]
}

static func assign(model):
 var protected={model.tavern.cell:true,model.trump.cell:true}
 for p in model.investigation.people.values():
  if p.id.begins_with("witness-"):protected[p.cell]=true
 var base_at={}
 for b in model.bases.values():base_at[b.cell]=b
 for data in model.chunks.values():
  if model.generation_cancelled():return
  var cell:Vector2i=data.cell
  var style:String=model.owner_at(cell)
  var roads:Array=model.country.nearby_segments(cell)
  var base:Dictionary=base_at.get(cell,{})
  var o=Vector2(cell)*800
  var inner=Rect2(o+Vector2.ONE*55,Vector2.ONE*690)
  var use="wild"
  var near_street=roads.any(func(r):return District.collision_with_route(inner,r,0.0))
  if data.has("campaign_district") or not base.is_empty():use="center"
  elif style=="spacex" and near_street:use="works"
  elif data.biome=="field":use="field"
  elif near_street and data.biome!="forest":use="verge"
  data["regional_style"]=style;data["regional_use"]=use
  var rng=RandomNumberGenerator.new()
  rng.seed=model.cell_seed(cell,1671)
  data["regional_variant"]=rng.randi_range(0,29)
  for b in data.buildings:
   b["regional_style"]=style
   b["regional_variant"]=rng.randi_range(0,11)
   if model.generation>=8:
    b["visible_entrance"]=true
    if style=="spacex" and b.get("district_role","") not in ["sx_lab","sx_hangar"]:
     b["sx_support_v8"]=true
   if b.has("district_use") or b.has("campaign_role") or protected.has(cell) or b.type in ["shop","workshop","tavern"]:continue
   adapt_building(model,data,b,style,rng)
  var populated=[]
  var landform=""
  var grove_center=o+Vector2(400,400)
  if model.generation>=8:
   var relief=model.terrain_noise.get_noise_2d(o.x*.74+4109,o.y*.74-329)
   var near_water=model.flooded(Rect2(o-Vector2.ONE*170,Vector2.ONE*1140))
   landform="streetfront" if use in ["center","verge"] else "utility" if use=="works" or style=="spacex" else "marsh" if (near_water or relief<-.27) and style in ["beaver","neutral"] else "farmland" if use=="field" else "grove" if relief>.025 else "clearing"
   data["regional_landform"]=landform
   if landform in ["grove","marsh"]:
    grove_center=o+Vector2(250+posmod(model.cell_seed(cell,191),300),240+posmod(model.cell_seed(cell,193),316))
  var built_area=Rect2(o+Vector2.ONE*15,Vector2.ONE*770)
  # Retain underlying biome where it makes sense, remove scattered artifacts
  # and use authored regional material kits through the entire map.
  var keep=[]
  for prop in model.chunk_props(data):
   if prop.get("district_market_stall",false):
    keep.append(prop);continue
   var name:String=prop.type
   var natural=name.begins_with("tree") or name in ["rock","bush","undergrowth","roots","stump"]
   if not natural:continue
   var chance=.16 if use=="center" else .21 if use=="works" else .21 if use=="field" else .34
   if style=="spacex" and name.begins_with("tree"):chance*=.18
   if landform=="clearing":chance*=.58
   elif landform in ["grove","marsh"]:
    chance*=1.24 if prop.position.distance_to(grove_center)<246 else .55
   if rng.randf()<chance:
    if name.begins_with("tree") and style!="spacex" and rng.randf()<.46:
     prop["regional_art"]=ART+ASSETS[style][0]
     prop["regional_extent"]=rng.randf_range(89,134)
    keep.append(prop)
  model.pack_props(data,keep)
  var sites=[]
  if use in ["field","works"] or style=="spacex":
   var limit=1 if style=="spacex" and use in ["wild","center"] else 2
   var centers=[Vector2(201,193),Vector2(572,192),Vector2(209,549),Vector2(568,573),Vector2(393,395)]
   while not centers.is_empty() and sites.size()<limit:
    var center=o+centers.pop_at(rng.randi_range(0,centers.size()-1))+Vector2(rng.randf_range(-32,32),rng.randf_range(-28,28))
    var size=Vector2(192,146) if style=="spacex" and use=="wild" else Vector2(241,183) if style=="spacex" else Vector2(231,171)
    var area=Rect2(center-size*.5,size)
    if not fits(model,data,base,roads,populated,area,built_area):continue
    var style_set=["solar","freight","tracking"][rng.randi_range(0,2)] if style=="spacex" else "plots"
    sites.append({"rect":area,"kind":style_set})
    var entries:Array=[[0,Vector2(-56,-39)],[0,Vector2(57,-39)],[3,Vector2(0,39)]] if style_set=="solar" else [[1,Vector2(-59,-37)],[1,Vector2(59,-37)],[3,Vector2(0,40)]] if style_set=="freight" else [[2,Vector2(-62,-37)],[2,Vector2(54,-37)],[3,Vector2(10,40)]] if style_set=="tracking" else [[3,Vector2(-54,-33)],[3,Vector2(46,8)],[0,Vector2(-35,44)]] if style=="beaver" else [[2,Vector2(-58,-9)],[2,Vector2(58,-9)]]
    for e in entries:
     var point:Vector2=center+e[1]*.83 if style=="spacex" and use=="wild" else center+e[1]
     add_piece(data,populated,e[0],point,79.0 if style=="spacex" and use=="wild" else 99.0 if style=="spacex" else 105.0,0.0,style)
  if style=="spacex" and sites.is_empty():
   # A constrained verge gets one compact, paved utility station, not
   # random equipment strewn across undeveloped ground.
   for offset in [Vector2(174,157),Vector2(606,199),Vector2(567,599),Vector2(190,602),Vector2(344,356)]:
    var center=o+offset
    var pad=Rect2(center-Vector2(64,46),Vector2(128,92))
    if not fits(model,data,base,roads,populated,pad,built_area):continue
    sites.append({"rect":pad,"kind":"relay"})
    add_piece(data,populated,2,center,79.0,0.0,style)
    break
  data["regional_yards"]=sites
  var component_count=clampi(5+posmod(data.regional_variant,5)+(3 if use=="wild" and style!="spacex" else 0),4,13)
  if style=="spacex":component_count=populated.size()
  elif use in ["field","works"]:component_count=populated.size()+(4 if sites.is_empty() else 2)
  for i in 35:
   if populated.size()>=component_count:break
   var point=o+Vector2(rng.randf_range(87,713),rng.randf_range(87,713))
   if landform in ["grove","marsh"] and i%5!=0:
    var radius=sqrt(rng.randf())*236
    point=grove_center+Vector2.from_angle(rng.randf()*TAU)*radius
   var index=category(style,use,rng)
   if landform=="grove" and i%3!=0:index=0
   if landform=="marsh" and style=="beaver" and i%3!=0:index=3
   if not sites.is_empty():
    if style=="spacex":break
    index=0
   var diameter:float=SHAPES[style][index][1]*rng.randf_range(.76,1.12)
   var art_rect=Rect2(point-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
   if not fits(model,data,base,roads,populated,art_rect,built_area):continue
   if sites.any(func(site):return site.rect.grow(10).intersects(art_rect)):continue
   add_piece(data,populated,index,point,diameter,rng.randf_range(-.29,.29),style)
  data["regional_details"]=populated.filter(func(p):return not Obstacles.solid_prop(SHAPES[style][p.index][0]))
  var patches=[]
  for i in range(3 if use in ["field","works"] else 2):
   var at=o+Vector2(rng.randf_range(130,670),rng.randf_range(130,670))
   var extent=Vector2(rng.randf_range(100,185),rng.randf_range(70,143))
   var area=Rect2(at-extent,extent*2.0)
   if model.flooded(area) or data.buildings.any(func(b):return b.rect.grow(16).intersects(area)):continue
   if roads.any(func(r):return District.collision_with_route(area,r,r.width*.5)):continue
   patches.append({"center":at,"extent":extent})
  if landform in ["grove","marsh"]:
   var footprint=Rect2(grove_center-Vector2(168,101),Vector2(336,202))
   if data.buildings.all(func(b):return not b.rect.grow(21).intersects(footprint)) and not roads.any(func(r):return District.collision_with_route(footprint,r,r.width*.5)):
    patches.append({"center":grove_center,"extent":Vector2(168,101),"landform":landform})
  data["regional_patches"]=patches

static func add_piece(data,pieces:Array,index:int,point:Vector2,diameter:float,rotation:float,style:String):
 var area=Rect2(point-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
 pieces.append({"rect":area,"index":index,"rotation":rotation})
 var type:String=SHAPES[style][index][0]
 if Obstacles.solid_prop(type):
  data.props.append({"position":point,"type":type,"scale":.92,"angle":rotation,"regional_art":ART+ASSETS[style][index],"regional_extent":diameter})

static func fits(model,data,base:Dictionary,roads:Array,pieces:Array,area:Rect2,bounds:Rect2)->bool:
 if not bounds.encloses(area) or model.flooded(area):return false
 if not base.is_empty() and [base.parking.grow(41),base.driveway.grow(48),base.rect.grow(46)].any(func(b):return b.intersects(area)):return false
 if data.buildings.any(func(b):return b.rect.grow(27).intersects(area) or (District.entrance_apron(b) if b.has("visible_entrance") else District.approach(b.rect)).grow(6).intersects(area)):return false
 for site:Dictionary in data.get("planned_parcels",[]):
  if site.footprint.grow(12.).intersects(area):return false
  if District.collision_with_route(area,{"a":site.path[0],"b":site.path[1]},24.):return false
 if data.get("campaign_walks",[]).any(func(w):return District.collision_with_route(area,{"a":w.path[0],"b":w.path[1]},21.0)):return false
 if pieces.any(func(p):return area.grow(27).intersects(p.rect)):return false
 if roads.any(func(r):return District.collision_with_route(area,r,r.width*.5+14.0)):return false
 return true

static func adapt_building(model,data,b,style:String,rng:RandomNumberGenerator):
 var sizes=District.SIZES
 var candidates: Array
 if b.type in ["house","cabin","mansion"]:
  if model.generation>=8 and style=="spacex" and posmod(int(b.seed),4)!=0:return
  candidates={"beaver":["lodge","bunkhouse"],"spacex":["sx_lab"],"redneck":["farmhouse","cottage"],"neutral":["izba"]}[style].duplicate()
 else:
  candidates={"beaver":["sawmill","bunkhouse"],"spacex":["sx_hangar","sx_lab"],"redneck":["cottage"],"neutral":["shed"]}[style].duplicate()
 if rng.randf()<.5:candidates.reverse()
 for role in candidates:
  var size:Vector2=sizes[role]
  if b.rect.size.x<size.x or b.rect.size.y<size.y:continue
  var rect=Rect2(b.rect.position+Vector2(0,b.rect.size.y-size.y),size)
  if model.flooded(rect) or data.buildings.any(func(other):return not is_same(b,other) and other.rect.intersects(rect.grow(2))):continue
  var a=District.building(model,data.cell,rect,style,role,b.seed,rng.randf()<.5)
  b.merge(a,true)
  if b.get("district_role","") in ["sx_lab","sx_hangar"]:b.erase("sx_support_v8")
  b["regional_style"]=style
  break

static func category(style:String,use:String,rng:RandomNumberGenerator)->int:
 var roll=rng.randi_range(0,99)
 if style=="spacex":
  if use=="wild":return 2 if roll<63 else 0
  if use=="works":return 0 if roll<39 else 3 if roll<80 else 1
  return 1 if roll<41 else 0 if roll<68 else 2
 if style=="redneck":
  if use=="wild":return 0 if roll<84 else 1
  if use=="field":return 2 if roll<69 else 0 if roll<93 else 3
  return 0 if roll<50 else 1 if roll<77 else 2 if roll<94 else 3
 if style=="beaver":
  if use=="wild":return 0 if roll<57 else 3
  if use=="field":return 3 if roll<61 else 0 if roll<88 else 1
  return 0 if roll<39 else 3 if roll<71 else 1 if roll<89 else 2
 if use=="wild":return 0 if roll<89 else 1
 if use=="field":return 2 if roll<65 else 0 if roll<92 else 1
 return 0 if roll<44 else 1 if roll<73 else 2 if roll<93 else 3

static func swatch(data,base:Color,world_position:Vector2,occupied:bool)->Color:
 var style:String=data.regional_style
 if occupied:return base.lerp(Color("495452"),.81)
 var layer:int=["wild","field","center","works","verge"].find(data.regional_use)
 var tone:Color=TERRAIN[style][clampi(layer,0,3)]
 return base.lerp(tone,.53+.07*sin(world_position.x*.0017+world_position.y*.0011+data.regional_variant))

static func draw_ground(canvas,data):
 var occupied=District.active_occupation(canvas.game,data.cell)
 for patch in data.regional_patches:
  var color=Color(.13,.25,.18,.32) if occupied else Color(TERRAIN[data.regional_style][1].darkened(.14),.20)
  if not occupied and patch.get("landform","")=="marsh":color=Color(.23,.41,.29,.30)
  elif not occupied and patch.get("landform","")=="grove":color=Color(.29,.34,.22,.28)
  for band in [1.12,1.0,.89]:
   canvas.draw_colored_polygon(Shapes.shore_shape(patch.center,patch.extent*band),Color(color,color.a*.64))
 for yard in data.regional_yards:
  var r:Rect2=yard.rect
  if data.regional_style=="spacex" and not occupied:
   canvas.draw_rect(r.grow(4),Color(.23,.29,.30,.71))
   canvas.draw_rect(r,Color("667674"))
   canvas.draw_rect(r.grow(-5),Color("8da19a"),false,1.6)
   for i in range(18,int(r.size.x)-14,35):
    canvas.draw_line(r.position+Vector2(i,7),r.position+Vector2(i,34),Color(.76,.80,.69,.59),1.4)
   for i in range(23,int(r.size.x)-17,18):
    canvas.draw_line(r.position+Vector2(i,r.size.y-18),r.position+Vector2(i+7,r.size.y-18),Color(.82,.71,.43,.54),2.5)
  else:
   var soil=Color(.17,.28,.19,.24) if data.regional_style=="beaver" or occupied else Color(.36,.29,.17,.28)
   for f in [1.12,1.0,.9]:
    canvas.draw_colored_polygon(Shapes.shore_shape(r.get_center(),r.size*.51*f),soil)

static func draw_low(canvas,data):
 var occupied=District.active_occupation(canvas.game,data.cell)
 for p in data.regional_details:
  var texture=canvas.game.assets.get_texture("district_outcast/growth" if occupied else ART+ASSETS[data.regional_style][p.index])
  if not texture:continue
  var aspect:Vector2=texture.get_size()
  var extent=aspect/maxf(aspect.x,aspect.y)*p.rect.size.x
  canvas.draw_set_transform(p.rect.get_center(),p.rotation)
  canvas.draw_texture_rect(texture,Rect2(-extent*.5,extent),false)
  canvas.draw_set_transform(Vector2.ZERO)

static func draw_roof(roof,info:Dictionary,bank,occupied:bool)->bool:
 if not info.has("regional_style"):return false
 var key="district_outcast/archive" if occupied else ROOFS[info.regional_style][posmod(info.regional_variant,2)]
 var texture=preload("res://assets/district_sx_dispatch_roof.svg") if key=="district_sx_dispatch_roof" else bank.get_texture(key)
 if not texture:return false
 var bounds=Rect2(Vector2.ZERO,info.rect.size)
 roof.draw_rect(bounds.grow(5),Color(.15,.16,.12,.43))
 if occupied or info.get("cells",[]).is_empty():
  roof.draw_texture_rect(texture,bounds.grow(9 if occupied else 0),false)
 else:
  for cell in info.cells:
   var tile=Rect2(Vector2(cell)*40,Vector2(40,40))
   roof.draw_texture_rect_region(texture,tile,Rect2(tile.position/info.rect.size*texture.get_size(),tile.size/info.rect.size*texture.get_size()))
 return true
