extends RefCounted

const Layouts=preload("res://scripts/world/layouts.gd")
const Timber=preload("res://scripts/world/district_lumber_architecture.gd")
const Materials=preload("res://scripts/world/beaver_dam_preview.gd")
const ART="district_outcast/"
const VERSION=7
const CELL=800.0
const ROLE_SETS={
 "beaver":[["lodge","sawmill","bunkhouse"],["bunkhouse","sawmill","lodge"]],
 "redneck":[["farmhouse","cottage","cottage"],["cottage","farmhouse","cottage"]],
 "spacex":[["sx_hangar","sx_lab","sx_lab"],["sx_lab","sx_hangar","sx_lab"]],
 "neutral":[["izba","shop","shed"],["izba","shed","shop"]]
}
const SIZES={
 "lodge":Vector2(240,200),"sawmill":Vector2(280,200),"bunkhouse":Vector2(200,160),
 "farmhouse":Vector2(240,200),"cottage":Vector2(200,160),
 "sx_hangar":Vector2(280,200),"sx_lab":Vector2(240,200),
 "izba":Vector2(240,200),"shop":Vector2(240,160),"shed":Vector2(200,160)
}
const NAMES=["Берёзовка","Ключи","Осиново","Липки","Дубки","Заречье","Глинки","Тихоновка","Луговое","Ельники","Болотово","Ручьи"]

static func populate(model):
 model.campaign_districts.clear()
 var protected={model.tavern.cell:true,model.trump.cell:true,Vector2i(model.spawn/CELL):true}
 for p in model.investigation.people.values():
  if p.id.begins_with("witness-"):protected[p.cell]=true
 var base_ids:Array=model.bases.keys()
 base_ids.sort()
 for id in base_ids:
  var base:Dictionary=model.bases[id]
  var faction:String=model.owners[id]
  var area=[]
  for y in range(-1,2):
   for x in range(-1,2):
    if x==0 and y==0:continue
    area.append(base.cell+Vector2i(x,y))
  var layout=pick(model,area,faction,protected,base.road_entry)
  if not layout.is_empty():install(model,id,layout)
 # On the frontier the four sides each have a separate, dispersed cluster.
 # No captured faction land is ever used to seed neutral village ownership.
 var peripheral=[]
 var start:int=model.province_offset
 var end:int=start+model.province_count*model.province_cells-1
 var side_band=2
 for side in range(4):
  var candidates=[]
  for radius in range(1,side_band+1):
   for i in range(start+1,end):
    var cell=Vector2i(i,start-radius) if side==0 else Vector2i(end+radius,i) if side==1 else Vector2i(i,end+radius) if side==2 else Vector2i(start-radius,i)
    if model.chunks.has(cell) and model.province(cell)=="frontier":candidates.append(cell)
  var rng=RandomNumberGenerator.new()
  rng.seed=model.cell_seed(Vector2i(side+2,side+11),723)
  var span=float(end-start)
  var desired=(start+span*rng.randf_range(.24,.76))*CELL
  var target=Vector2(desired,(start-1)*CELL) if side==0 else Vector2((end+1)*CELL,desired) if side==1 else Vector2(desired,(end+1)*CELL) if side==2 else Vector2((start-1)*CELL,desired)
  var layout=pick(model,candidates,"neutral",protected,target)
  if layout.is_empty():continue
  var id="frontier-%d"%side
  install(model,id,layout)
  peripheral.append(layout.cell)
  for point in peripheral:
   for y in range(-1,2):
    for x in range(-1,2):protected[point+Vector2i(x,y)]=true

static func pick(model,cells:Array,faction:String,protected:Dictionary,center:Vector2)->Dictionary:
 var candidates=[]
 for cell in cells:
  var data:Dictionary=model.chunks[cell]
  if protected.has(cell):continue
  var roads:Array=model.country.nearby_segments(cell)
  if roads.is_empty():continue
  # Pick places on roads, not the geometrical center of the province.
  var origin=Vector2(cell)*CELL
  if not roads.any(func(r):return Rect2(origin+Vector2.ONE*36,Vector2.ONE*728).has_point((r.a+r.b)*.5)):continue
  var score=(origin+Vector2.ONE*400).distance_to(center)*.22
  score+=posmod(model.cell_seed(cell,1019),485)
  if data.biome=="forest":score+=125
  candidates.append({"cell":cell,"roads":roads,"score":score})
 candidates.sort_custom(func(a,b):return a.score<b.score)
 var best={}
 for candidate in candidates:
  var layout=lots(model,candidate.cell,candidate.roads,faction)
  if layout.buildings.size()>=2:return layout
  if layout.buildings.size()==1 and best.is_empty():best=layout
 return best

static func lots(model,cell:Vector2i,roads:Array,faction:String)->Dictionary:
 var rng=RandomNumberGenerator.new()
 rng.seed=model.cell_seed(cell,171)
 var origin=Vector2(cell)*CELL
 var roles:Array=ROLE_SETS[faction][rng.randi_range(0,ROLE_SETS[faction].size()-1)]
 var buildings:Array=[]
 var yards:Array=[]
 var locked:Array=model.chunks[cell].buildings.filter(func(b):return b.type in ["shop","workshop","tavern"])
 var terrain_fits=Rect2(origin+Vector2.ONE*27,Vector2.ONE*746)
 var nearby=[]
 for r in roads:
  if collision_with_route(terrain_fits.grow(140),r,0.0):nearby.append(r)
 for role in roles:
  var size:Vector2=SIZES[role]
  var matches=[]
  if model.generation>=8:
   matches=street_lots(model,cell,size,terrain_fits,nearby,locked,buildings,yards,rng)
  else:
   for iy in range(5):
    for ix in range(5):
     var at=origin+Vector2(32+ix*125+rng.randf_range(-13,15),35+iy*125+rng.randf_range(-14,18))
     var rect=Rect2(at,size)
     if not terrain_fits.encloses(rect.grow(10)) or model.flooded(rect.grow(34)):continue
     if locked.any(func(b):return rect.grow(47).intersects(b.rect) or approach(rect).intersects(b.rect.grow(13)) or approach(b.rect).intersects(rect.grow(13))):continue
     if buildings.any(func(b):return rect.grow(50).intersects(b.rect) or approach(rect).intersects(b.rect.grow(13)) or approach(b.rect).intersects(rect.grow(13))):continue
     if nearby.any(func(r):return collision_with_route(rect,r,r.width*.5+17.0)):continue
     var access=rect.position+Layouts.door({"rect":rect,"cells":Layouts.make(size,"rectangle")})+Vector2(0,28)
     var nearest=INF
     var join=Vector2.INF
     for r in nearby:
      var point=Geometry2D.get_closest_point_to_segment(access,r.a,r.b)
      var d=access.distance_squared_to(point)
      if d>=nearest:continue
      if model.flooded(Rect2(access,Vector2.ZERO).expand(point).grow(18)):continue
      if locked.any(func(b):return collision_with_route(b.rect,{"a":access,"b":point},19.0)):continue
      if buildings.any(func(b):return collision_with_route(b.rect,{"a":access,"b":point},19.0)):continue
      nearest=d;join=point
     if nearest>260.0*260.0:continue
     matches.append({"rect":rect,"access":access,"join":join,"score":sqrt(nearest)+rng.randf_range(0,130)})
  if matches.is_empty():continue
  matches.sort_custom(func(a,b):return a.score<b.score)
  var selected:Dictionary=matches[0]
  buildings.append(building(model,cell,selected.rect,faction,role,rng.randi(),bool(selected.mirror) if selected.has("mirror") else rng.randf()<.5,selected.get("turn",0)))
  yards.append({"type":role,"path":PackedVector2Array([selected.access,selected.join])})
 return {"cell":cell,"style":faction,"buildings":buildings,"locked":locked,"walks":yards,"variant":rng.randi_range(0,2147483646)}

static func collision_with_route(rect:Rect2,r:Dictionary,padding:float)->bool:
 var box=rect.grow(padding)
 var a:Vector2=r.a
 var b:Vector2=r.b
 if not box.intersects(Rect2(a,Vector2.ZERO).expand(b).grow(.05)):return false
 if box.has_point(a) or box.has_point(b):return true
 for pair in [[box.position,Vector2(box.end.x,box.position.y)],[Vector2(box.end.x,box.position.y),box.end],[box.end,Vector2(box.position.x,box.end.y)],[Vector2(box.position.x,box.end.y),box.position]]:
  if Geometry2D.segment_intersects_segment(a,b,pair[0],pair[1])!=null:return true
 return false

static func street_lots(model,cell:Vector2i,size:Vector2,bounds:Rect2,roads:Array,locked:Array,buildings:Array,yards:Array,rng:RandomNumberGenerator)->Array:
 var orient=preload("res://scripts/world/lot_orientation.gd")
 var candidates=[]
 var origin=Vector2(cell)*800
 for iy in range(5):
  for ix in range(5):
   var at=origin+Vector2(29+ix*126+rng.randf_range(-18,20),30+iy*126+rng.randf_range(-16,21))
   for turn in [0,1,3,2]:
    var rect=Rect2(at,orient.size_of(size,turn))
    if not bounds.encloses(rect.grow(10)) or model.flooded(rect.grow(30)):continue
    if roads.any(func(r):return collision_with_route(rect,r,r.width*.5+14.0)):continue
    var lot={"rect":rect}
    orient.configure(lot,size,turn,rng.randf()<.5)
    var normal:Vector2=lot.entrance_normal
    var threshold:Vector2=rect.position+lot.entrance_local
    var access=threshold+normal*31
    var porch=entrance_apron(lot)
    if not bounds.encloses(porch):continue
    if locked.any(func(b):return rect.grow(40).intersects(b.rect) or porch.intersects(b.rect.grow(13)) or entrance_apron(b).intersects(rect.grow(13))):continue
    if buildings.any(func(b):return rect.grow(44).intersects(b.rect) or porch.intersects(b.rect.grow(13)) or entrance_apron(b).intersects(rect.grow(13))):continue
    if yards.any(func(w):return collision_with_route(rect,{"a":w.path[0],"b":w.path[1]},16.0)):continue
    if model.flooded(porch):continue
    var nearest=INF
    var join=Vector2.INF
    for road in roads:
     var point=Geometry2D.get_closest_point_to_segment(access,road.a,road.b)
     var delta=point-access
     if delta.dot(normal)<24 or delta.normalized().dot(normal)<.48:continue
     var distance=delta.length_squared()
     if distance>=nearest or model.flooded(Rect2(access,Vector2.ZERO).expand(point).grow(16)):continue
     if locked.any(func(b):return collision_with_route(b.rect,{"a":access,"b":point},17.0)):continue
     if buildings.any(func(b):return collision_with_route(b.rect,{"a":access,"b":point},17.0)):continue
     nearest=distance;join=point
    if nearest>260.0*260.0:continue
    var canonical=orient.transform_of(size,turn).affine_inverse()*lot.entrance_local
    var default_x=Layouts.door({"rect":Rect2(Vector2.ZERO,size),"cells":Layouts.make(size,"rectangle")}).x
    candidates.append({"rect":rect,"access":access,"join":join,"mirror":absf(canonical.x-default_x)>1,"turn":turn,"score":sqrt(nearest)+rng.randf_range(0,83)-(16 if turn%2 else 0)})
 return candidates

static func entrance_apron(info:Dictionary)->Rect2:
 var orient=preload("res://scripts/world/lot_orientation.gd")
 var at:Vector2=info.rect.position+orient.local_door(info)
 var normal:Vector2=orient.facing(info)
 var center=at+normal*26
 var size=Vector2(87,63) if normal.x==0 else Vector2(63,87)
 return Rect2(center-size*.5,size)

static func approach(rect:Rect2)->Rect2:
 return Rect2(Vector2(rect.get_center().x-42,rect.end.y-7),Vector2(84,75))

static func building(model,cell:Vector2i,rect:Rect2,faction:String,role:String,salt:int,mirror:bool,turn:int=0)->Dictionary:
 var kind="house" if role in ["lodge","bunkhouse","farmhouse","cottage","izba"] else "barn"
 var b=model.building(rect.position,kind,salt)
 b.rect=rect;b.form="rectangle";b.cells=Layouts.make(rect.size,"rectangle")
 b["campaign_district"]=faction
 b["campaign_role"]=role;b["district_mirror"]=mirror
 if model.generation>=8:
  preload("res://scripts/world/lot_orientation.gd").configure(b,SIZES[role],turn,mirror)
 b["occupation_role"]="chapel" if role in ["sawmill","sx_hangar","shop"] else "archive" if role in ["sx_lab","shed","farmhouse"] else ["lodge","archive","lodge"][posmod(salt,3)]
 if faction=="beaver":b["beaver_dam_role"]=role
 elif faction=="neutral":b["hamlet_role"]=role
 else:b["district_role"]=role
 return b

static func install(model,id:String,layout:Dictionary):
 var cell:Vector2i=layout.cell
 var data:Dictionary=model.chunks[cell]
 data.buildings=layout.locked+layout.buildings
 data["campaign_district"]=id
 data["campaign_style"]=layout.style
 data["campaign_walks"]=layout.walks
 data["campaign_variant"]=layout.variant
 if layout.style=="neutral":
  data["campaign_name"]=NAMES[posmod(model.world_seed+int(id.get_slice("-",1))*3,NAMES.size())]
 data.props=data.props.filter(func(p):
  for b in layout.buildings:
   if b.rect.grow(25).has_point(p.position):return false
  for walk in layout.walks:
   if Geometry2D.get_closest_point_to_segment(p.position,walk.path[0],walk.path[1]).distance_squared_to(p.position)<65.0*65.0:return false
  return true)
 model.campaign_districts[id]={"cell":cell,"faction":layout.style,"variant":layout.variant,"lots":layout.buildings.size()}

static func active_occupation(game,cell:Vector2i)->bool:
 return is_instance_valid(game.strategy) and game.strategy.state.has_outcast_occupation(game.level.model.province(cell))

static func draw_ground(canvas,data):
 var faction:String=data.campaign_style
 var occupied=active_occupation(canvas.game,data.cell)
 for b in data.buildings:
  if not b.has("campaign_role"):continue
  var pad:Rect2=b.rect.grow(19)
  var color=Color(.09,.16,.13,.64) if occupied else {
   "beaver":Color(.41,.34,.23,.46),"spacex":Color(.21,.32,.38,.77),
   "redneck":Color(.56,.48,.30,.40),"neutral":Color(.42,.43,.28,.45)
  }[faction]
  if faction=="spacex" and not occupied:
   canvas.draw_rect(pad,color)
   canvas.draw_rect(pad.grow(-6),Color(.51,.68,.69,.66),false,2)
  else:
   for edge in [.64,.59,.53]:
    canvas.draw_colored_polygon(Materials.shore_shape(pad.get_center(),pad.size*edge),Color(color,.16))
 for walk in data.campaign_walks:
  var ink=Color("4b5c53") if occupied else Color("8c9a9b") if faction=="spacex" else Color("9d896b")
  canvas.draw_line(walk.path[0],walk.path[1],Color(ink,.55),20,true)
  canvas.draw_circle(walk.path[0],16,Color(ink,.65),true,-1,true)

static func draw_planned(canvas,data:Dictionary)->void:
 # Fallback geometry for the pilot, until theme artwork is wired. The
 # market courtyard is permanently car-free; no vehicle surface is drawn.
 for path:Dictionary in data.get("pedestrian_streets",[]):
  var a:Vector2=path.a;var b:Vector2=path.b
  var tone:=Color("afb08e") if not active_occupation(canvas.game,data.cell) else Color("687462")
  canvas.draw_line(a,b,tone.darkened(.28),path.width+3.,true)
  canvas.draw_line(a,b,tone,path.width-3.,true)
  var n:Vector2=a.direction_to(b).orthogonal()*(path.width*.5-5.)
  for slot in range(1,maxi(2,int(a.distance_to(b)/14.))):
   var at:=a+ a.direction_to(b)*float(slot)*14.
   if at.distance_squared_to(a)>a.distance_squared_to(b):break
   canvas.draw_line(at-n,at+n,tone.darkened(.17),.85)
 for site:Dictionary in data.get("planned_parcels",[]):
  if site.has("render_variant"):
   if site.building_kind=="":draw_atlas_ground(canvas,site)
   continue
  if site.use!="plaza":continue
  var dressed:bool=data.get("quarter_art_sites",[]).any(func(row):return row.get("render_variant","")=="market_square" and row.get("parcel_id","")==site.id)
  if dressed:continue
  var court:Rect2=site.footprint
  var occupied:=active_occupation(canvas.game,data.cell)
  var pavement:=Color("666c5b") if occupied else Color("bdab84")
  canvas.draw_rect(court.grow(3.),Color("4d584b"))
  canvas.draw_rect(court,pavement)
  for col in range(1,6):
   var x:float=court.position.x+court.size.x*col/6.
   canvas.draw_line(Vector2(x,court.position.y+9.),Vector2(x,court.end.y-9.),pavement.darkened(.19),1.8)
  for row in range(1,5):
   var y:float=court.position.y+court.size.y*row/5.
   canvas.draw_line(Vector2(court.position.x+9.,y),Vector2(court.end.x-9.,y),pavement.darkened(.19),1.8)
  canvas.draw_line(site.position,site.approach,pavement,34.,true)
  var off_road:Vector2=Vector2(site.road_join).lerp(site.approach,.60)
  canvas.draw_line(site.approach,off_road,pavement,34.,true)
  if site.has("market_landmark"):
   var emblem:Vector2=site.market_landmark.position
   var metal:=Color("a57149") if not occupied else Color("79816b")
   canvas.draw_circle(emblem,16.,metal.darkened(.38),true,-1.,true)
   canvas.draw_arc(emblem,12.5,0.,TAU,20,metal.lightened(.32),1.7,true)
   for q:int in 4:
    var ray:=Vector2.RIGHT.rotated(float(q)*PI*.5)
    canvas.draw_line(emblem+ray*8.,emblem+ray*10.5,metal.lightened(.28),1.2,true)
   canvas.draw_line(emblem,emblem+Vector2(-3.,-7.),Color("f2d9a2"),1.5,true)
   canvas.draw_line(emblem,emblem+Vector2(6.,2.),Color("f2d9a2"),1.5,true)

static func draw_atlas_ground(canvas,site:Dictionary)->void:
 # Non-building parcels are real reserved, off-road geometries with their
 # own shape and route. These are drawn as ground uses, not simulated stock.
 var area:Rect2=site.footprint
 var key:String=site.render_variant
 var occupied:=active_occupation(canvas.game,site.cell)
 var color:=Color("b49e78") if not occupied else Color("6c7360")
 if key in ["terraces","orchard","green","clinic","reeds","rings","medical","watch","hamlet"]:color=Color("778467")
 elif key in ["orbital","solar","test_grid","recovery","buffer"]:color=Color("65777e")
 elif key in ["berth","lock","river_market"]:color=Color("8d8070")
 var dark:=color.darkened(.29)
 var pale:=color.lightened(.26)
 if occupied:color=color.lerp(Color("555b52"),.57);dark=dark.lerp(Color("393e38"),.62);pale=pale.lerp(color,.48)
 canvas.draw_rect(area.grow(2.),dark)
 canvas.draw_rect(area,color)
 canvas.draw_rect(area.grow(-5.),pale,false,1.0)
 match key:
  "solar","terraces","reeds":
   for row in range(1,6):
    var at:=Vector2(area.position.x+11.,area.position.y+area.size.y*row/6.)
    canvas.draw_rect(Rect2(at,Vector2(area.size.x-22.,maxf(5.,area.size.y/11.))),dark)
    canvas.draw_line(at,at+Vector2(area.size.x-22.,0.),pale,1.7)
  "rings","orchard","clinic","green","medical","hamlet":
   var c:=area.get_center()
   for factor:float in [.19,.33]:
    canvas.draw_arc(c,minf(area.size.x,area.size.y)*factor,0.,TAU,22,pale,2.,true)
   for d:Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
    canvas.draw_line(c+d*10.,c+d*minf(area.size.x,area.size.y)*.42,dark,1.8,true)
  "orbital","buffer","test_grid":
   var c:=area.get_center()
   var r:float=minf(area.size.x,area.size.y)*.36
   canvas.draw_arc(c,r,0.,TAU,24,pale,2.1,true)
   canvas.draw_line(Vector2(area.position.x+9.,c.y),Vector2(area.end.x-9.,c.y),pale,3.,true)
   canvas.draw_line(Vector2(c.x,area.position.y+9.),Vector2(c.x,area.end.y-9.),dark,2.,true)
  "lock","berth","river_market","frontier_market":
   for col in range(1,7):
    var x:float=area.position.x+area.size.x*col/7.
    canvas.draw_line(Vector2(x,area.position.y+8.),Vector2(x,area.end.y-8.),dark,1.6)
  _:
   for k in range(1,4):
    var y:float=area.position.y+area.size.y*k/4.
    canvas.draw_line(Vector2(area.position.x+9.,y),Vector2(area.end.x-9.,y),dark,1.9)
 # Continuous local entrance without covering the street with court paint.
 var verge:Vector2=Vector2(site.approach).lerp(site.road_join,.50)
 canvas.draw_line(site.position,site.approach,color,26.,true)
 canvas.draw_line(site.approach,verge,color,26.,true)

static func draw_details(canvas,data):
 var occupied=active_occupation(canvas.game,data.cell)
 var style:String=data.campaign_style
 var bank=canvas.game.assets
 for b in data.buildings:
  if not b.has("campaign_role"):continue
  var center:Vector2=b.rect.position+Vector2(b.rect.size.x-22,13)
  if occupied:
   var growth=bank.get_texture(ART+"growth")
   if growth:canvas.draw_texture_rect(growth,Rect2(center-Vector2(53,45),Vector2(95,65)),false)
  elif style=="neutral":
   var tree=bank.get_texture("district_hamlet/orchard")
   if tree:canvas.draw_texture_rect(tree,Rect2(center-Vector2(41,40),Vector2(76,68)),false,Color("d9d4ad"))
  elif style=="beaver":
   var prop=bank.get_texture("district_beaver/wheel" if b.campaign_role=="sawmill" else "logs")
   if prop:canvas.draw_texture_rect(prop,Rect2(center-Vector2(27,30),Vector2(51,48)),false)
  elif style=="spacex":
   var pad=Rect2(center-Vector2(42,43),Vector2(68,31))
   canvas.draw_rect(pad,Color("526871"))
   canvas.draw_rect(pad.grow(-4),Color("8aa2a4"),false,1)
  elif style=="redneck":
   var pad=Rect2(center-Vector2(31,36),Vector2(57,25))
   canvas.draw_rect(pad,Color("665842"))
   for x in range(4,55,7):
    canvas.draw_line(pad.position+Vector2(x,3),pad.position+Vector2(x,22),Color("8d925f"),2,true)
