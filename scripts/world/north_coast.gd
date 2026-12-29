extends RefCounted
## Production Metropolis coast. Signed V7 pages remain unmodified.
const FLAG:="--north-coast-preview"
const CHUNK:=800.
const MIN_ROW:=-28
# Main berth y=-1360. 20km north is -21360, with 1.04km atlas buffer.
const BERTH_WORLD:=Vector2(103200.,-1360.)
const OFFSHORE_RANGE:=20000.
const OPEN_WATER_END:=-2400.
const NORTH:=MIN_ROW*CHUNK
const SAMPLE:=100.
const TERMINAL_ID:="north-harbor-authority"
const TERMINAL_LOT:=Rect2(103006.,-1092.,388.,150.)
const TERMINAL_ART:=Rect2(102980.,-1345.,440.,440.)
const TERMINAL_PAGE:=Vector2i(129,-2)
const TERMINAL_TEXTURE:="res://assets/port/north_terminal.webp"
const SEA:=Color("183447")
const SURF:=Color("4e7378")
const SAND:=Color("a08869")
const LAND:=Color("576752")
static var quay_texture:Texture2D

static func requested()->bool:
 var args:=OS.get_cmdline_user_args()
 # Explicit legacy V7 launch remains available to developers and old saves.
 if "--district-identity-v7" in args:return false
 # The real Android Metropolis preset ships this feature. Existing arbitrary
 # editor/legacy CLI tests stay on their original V7 slot unless opted in.
 return OS.has_feature("world_30x_metropolis") or FLAG in args

const HARBOURS:= [
 {"id":"north-thread-cape","name":"Мыс Нитей","kind":"jetty","x":21100.,"pier":32.},
 {"id":"north-claw","name":"Клешня","kind":"village","x":51300.,"pier":54.},
 {"id":"north-harbor-authority","name":"Северная гавань","kind":"main","x":103200.,"pier":136.},
 {"id":"north-salt-log","name":"Солёный Лог","kind":"village","x":154100.,"pier":60.},
 {"id":"north-east-cape","name":"Восточный мыс","kind":"jetty","x":187900.,"pier":45.},
]

static func shoreline(x:float)->float:
 var natural:=-1290.+252.*sin(x/6371.)+145.*sin((x+1200.)/2117.)+74.*sin(x/574.)
 # A working main harbor has an engineered quay, not a random beach.
 var factor:=1.-smoothstep(350.,1600.,absf(x-103200.))
 return lerpf(natural,-1240.,factor)

static func coast_y(x:float)->float:
 var left:=floorf(x/SAMPLE)*SAMPLE
 return lerpf(shoreline(left),shoreline(left+SAMPLE),(x-left)/SAMPLE)

static func ports()->Array:
 var result:=[]
 for source:Dictionary in HARBOURS:
  var port:=source.duplicate()
  var x:float=port.x
  var y:=coast_y(x)
  var main:bool=port.kind=="main"
  port.land=Vector2(x,-900. if main else y+270.)
  port.berth=Vector2(x,-1360. if main else y-148.)
  port.entry=port.land+Vector2(0.,65.)
  if main:
   port.door=Vector2(103200.,-914.)
   port.footprint=TERMINAL_LOT
  port.deck=Rect2(x-float(port.pier)*.5,port.berth.y-36.,port.pier,y-port.berth.y+140.)
  result.append(port)
 return result

static func port(id:String)->Dictionary:
 for row:Dictionary in ports():
  if row.id==id:return row
 return {}

static func decks()->Array:
 var result:=[]
 for row:Dictionary in ports():result.append(row.deck)
 # Independent working berths flanking the monumental terminal.
 for row:Array in [[102380.,92.,260.],[102730.,72.,200.],[103790.,134.,325.],[104305.,116.,240.]]:
  var x:float=row[0]
  var y:=coast_y(x)
  var w:float=row[1];var l:float=row[2]
  result.append(Rect2(x-w*.5,y-l,w,l+90.))
 return result

# Shoreline and building footprints are immutable authored data. Precompute only
# rectangle values, never expose these shared arrays to callers or modify them
# from chunk workers; ports()/landmarks() still return caller-owned dictionaries.
static var _walk_decks:Array=decks()
static var _solid_lots:Array[Rect2]=_build_solid_lots()

static func _static_init()->void:
 _walk_decks.make_read_only()
 _solid_lots.make_read_only()

static func _build_solid_lots()->Array[Rect2]:
 var rects:Array[Rect2]=[]
 for item:Dictionary in landmarks():rects.append(item.lot)
 return rects

static func water(pos:Vector2,padding:=0.)->bool:
 if pos.y<OPEN_WATER_END-padding:return true
 if pos.y>=0. or pos.y>=coast_y(pos.x)+padding:return false
 for deck:Rect2 in _walk_decks:
  var dry:=deck.grow(-padding)
  if dry.has_area() and dry.has_point(pos):return false
 return true

static func landmark(kind:String,key:String,at:Vector2,width:float,height:float,physical_depth:float)->Dictionary:
 var box:=Rect2(at-Vector2(width*.44,physical_depth+12),Vector2(width*.88,physical_depth))
 var art:=Rect2(at-Vector2(width*.5,height),Vector2(width,height))
 return {"kind":kind,"id":key,"lot":box,"art":art,"door":at+Vector2(0,8.)}

static func landmarks()->Array:
 var result:=[]
 result.append({"kind":"north_terminal","id":TERMINAL_ID,"lot":TERMINAL_LOT,"art":TERMINAL_ART,"door":Vector2(103200.,-914.)})
 # Approved art: working west side, administration centered, industrial
 # freight to the east. Coordinates are deliberately away from the access lane.
 for item:Array in [
  ["market","north-fish-market",102560.,-930.,192.,137.,75.],
  ["shipyard","north-shipyard",102090.,-935.,262.,238.,110.],
  ["crane","north-freight-crane-a",103840.,-980.,176.,177.,45.],
  ["crane","north-freight-crane-b",104110.,-982.,176.,177.,45.],
  ["fuel","north-fuel",104580.,-910.,190.,160.,80.]]:
  var x:float=item[2]
  var y:=maxf(float(item[3]),coast_y(x)+float(item[6])+55.)
  result.append(landmark(item[0],item[1],Vector2(x,y),item[4],item[5],item[6]))
 for site:Dictionary in ports():
  if site.kind=="main":continue
  var x:float=site.x
  var land:Vector2=site.land
  if site.kind=="village":
   # Houses flank the service lane with a market and separate fuel depot.
   for i in 6:
    var px:=x+([-310.,-178.,178.,310.,-450.,450.][i] as float)
    var y:=maxf(coast_y(px)+152.,land.y-30.)
    result.append(landmark("village",site.id+"-home-"+str(i),Vector2(px,y),108.,108.,48.))
   result.append(landmark("market",site.id+"-market",Vector2(x-570.,maxf(coast_y(x-570.)+180.,land.y-15.)),148.,106.,65.))
   result.append(landmark("fuel",site.id+"-fuel",Vector2(x+570.,maxf(coast_y(x+570.)+184.,land.y-15.)),138.,116.,65.))
  else:
   var lx:=x+140.
   result.append(landmark("lighthouse",site.id+"-light",Vector2(lx,coast_y(lx)+130.),90.,166.,55.))
   result.append(landmark("village",site.id+"-keeper",Vector2(x-140.,coast_y(x-140.)+180.),100.,100.,47.))
 return result

static func structure_blocked(p:Vector2,padding:=0.)->bool:
 if p.y>0. or p.y<-1600.:return false
 var near:=false
 for site:Dictionary in HARBOURS:
  if absf(p.x-float(site.x))<2000.:near=true;break
 if not near:return false
 for lot:Rect2 in _solid_lots:
  if lot.grow(padding).has_point(p):return true
 return false

static func place_landmark(canvas,item:Dictionary)->void:
 var walls:=StaticBody2D.new();walls.name="NorthHarborFootprint" if item.id==TERMINAL_ID else item.id+"-wall"
 var lot:Rect2=item.lot
 walls.position=lot.get_center();walls.collision_layer=1;walls.collision_mask=0
 var box:=CollisionShape2D.new()
 var shape:=RectangleShape2D.new();shape.size=lot.size;box.shape=shape;walls.add_child(box);canvas.add_child(walls)
 var texture:=load("res://assets/port/"+item.kind+".webp") as Texture2D
 if texture==null:return
 var facade:=Sprite2D.new();facade.name="NorthHarborAuthority" if item.id==TERMINAL_ID else item.id
 var art:Rect2=item.art
 facade.texture=texture;facade.centered=false;facade.position=art.position
 facade.scale=art.size/texture.get_size();facade.z_as_relative=false;facade.z_index=int(art.end.y/64.)+20
 canvas.add_child(facade)

static func place_terminal(canvas)->void:
 for item:Dictionary in landmarks():
  var owner:=Vector2i((item.lot.get_center()/CHUNK).floor())
  if owner==canvas.data.cell:place_landmark(canvas,item)

static func open_water_page(cell:Vector2i)->bool:
 return float(cell.y+1)*CHUNK<=OPEN_WATER_END

static func page(cell:Vector2i)->Dictionary:
 return {"cell":cell,"biome":"coast","buildings":[],"props":[],"enemy_spawns":[],
  "coastal":true,"water_only":open_water_page(cell)}

static func clip_polygon(poly:PackedVector2Array,rect:Rect2)->Array[PackedVector2Array]:
 return Geometry2D.intersect_polygons(poly,PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]))

static func strip(rect:Rect2,offset:float,landward:bool)->Array[PackedVector2Array]:
 var p:=PackedVector2Array()
 var x:=rect.position.x
 while x<rect.end.x:
  p.append(Vector2(x,coast_y(x)+offset));x+=SAMPLE
 p.append(Vector2(rect.end.x,coast_y(rect.end.x)+offset))
 p.append(Vector2(rect.end.x,rect.end.y+2500. if landward else rect.position.y-2500.))
 p.append(Vector2(rect.position.x,rect.end.y+2500. if landward else rect.position.y-2500.))
 # Fast reject avoids triangulating collinear outlines in ocean-only chunks.
 var low:=INF;var high:=-INF
 for i in p.size()-2:low=minf(low,p[i].y);high=maxf(high,p[i].y)
 if landward and low>=rect.end.y or not landward and high<=rect.position.y:return []
 if landward and high<=rect.position.y or not landward and low>=rect.end.y:
  return [PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])]
 return clip_polygon(p,rect)

static func barriers(cell:Vector2i)->Array[PackedVector2Array]:
 var rect:=Rect2(Vector2(cell)*CHUNK,Vector2.ONE*CHUNK)
 if open_water_page(cell):
  return [PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])]
 var pieces:=strip(rect,0.,false)
 for deck:Rect2 in decks():
  if not deck.intersects(rect):continue
  var cutter:=PackedVector2Array([deck.position,deck.position+Vector2(deck.size.x,0),deck.end,deck.position+Vector2(0,deck.size.y)])
  var next:Array[PackedVector2Array]=[]
  for polygon:PackedVector2Array in pieces:next.append_array(Geometry2D.clip_polygons(polygon,cutter))
  pieces=next
 return pieces

static func draw_chunk(canvas,model,cell:Vector2i)->void:
 var rect:=Rect2(Vector2(cell)*CHUNK,Vector2.ONE*CHUNK)
 canvas.draw_rect(rect,SEA)
 var texture:Texture2D=canvas.game.assets.get_texture("water")
 # World-space UVs avoid restarting the wave pattern at each 800m border.
 if texture:draw_area(canvas,rect,texture,Color(.42,.60,.77,.34),512.)
 # Deep ocean is a pure streamed two-layer surface. No port/shore geometry.
 if open_water_page(cell):return
 var soil:Texture2D=canvas.game.assets.get_texture("terrain_v3")
 for layer:Array in [[-55.,SURF],[-13.,SAND],[28.,LAND]]:
  for poly:PackedVector2Array in strip(rect,layer[0],true):
   if soil and layer[0]>=-13.:
    var uv:=PackedVector2Array();var colors:=PackedColorArray()
    for p:Vector2 in poly:uv.append(p/230.);colors.append(layer[1].lightened(.20))
    canvas.draw_polygon(poly,colors,uv,soil)
   else:canvas.draw_colored_polygon(poly,layer[1])
 # Paving is real ground geometry, not a rectangular sprite backdrop.
 if quay_texture==null:quay_texture=load("res://assets/port/quay.webp") as Texture2D
 var quay:Texture2D=quay_texture
 if quay==null:quay=canvas.game.assets.get_texture("floor_stone")
 var stone:Texture2D=canvas.game.assets.get_texture("floor_stone")
 var yard:=Rect2(101750.,-1800.,3150.,1170.)
 if yard.intersects(rect):
  for polygon:PackedVector2Array in strip(rect.intersection(yard),14.,true):
   draw_tile(canvas,polygon,quay,Color(.94,.94,.96),190.)
 for row:Dictionary in ports():
  if row.kind=="main":continue
  var land:Vector2=row.land
  var apron:=Rect2(land-Vector2(70,50),Vector2(140,126))
  if apron.intersects(rect):draw_area(canvas,apron.intersection(rect),stone,Color(.83,.82,.77),130.)
 for deck:Rect2 in decks():
  if deck.intersects(rect):draw_area(canvas,deck.intersection(rect),quay,Color(1.03,1.05,1.07),180.)
 for item:Dictionary in landmarks():
  var padded:Rect2=item.lot.grow(34.)
  if not padded.intersects(rect):continue
  var tile:=padded.intersection(rect)
  if item.id==TERMINAL_ID:draw_area(canvas,tile,stone,Color(.98,.96,.93),170.)
  elif item.kind in ["village","lighthouse"]:draw_area(canvas,tile,stone,Color(.83,.84,.79),160.)
 if not model.country.nearby_segments(cell).is_empty():
  load("res://scripts/world/district_roads.gd").draw(canvas,model,cell,"metropolis")

static func draw_tile(canvas,points:PackedVector2Array,texture:Texture2D,tint:Color,repeat:float)->void:
 var uv:=PackedVector2Array();var colors:=PackedColorArray()
 for p:Vector2 in points:uv.append(p/repeat);colors.append(tint)
 if texture:canvas.draw_polygon(points,colors,uv,texture)
 else:canvas.draw_colored_polygon(points,tint)

static func draw_area(canvas,rect:Rect2,texture:Texture2D,tint:Color,repeat:float)->void:
 draw_tile(canvas,PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]),texture,tint,repeat)

static func draw_atlas(canvas,world_width:float,multiplier:float)->void:
 var rect:=Rect2(0,NORTH,world_width,-NORTH)
 canvas.draw_rect(Rect2(rect.position*multiplier,rect.size*multiplier),Color("244558"))
 # An inexpensive overview: 515 coastline samples across 205.6 km.
 var p:=PackedVector2Array()
 for i in range(0,ceili(world_width/400.)+1):
  var x:=minf(world_width,i*400.)
  p.append(Vector2(x,coast_y(x))*multiplier)
 p.append(Vector2(world_width,0.)*multiplier);p.append(Vector2.ZERO)
 canvas.draw_colored_polygon(p,Color("65705b"))
 p.resize(p.size()-2);canvas.draw_polyline(p,Color("8b9b8b"),1.1,true)

## Find access through actual dry, unoccupied V7 terrain. Never rewrite a
## baked road or move an occupant to force the planned port locations.
static func attach_roads(model)->Dictionary:
 var country=model.country
 var original_ids:PackedInt64Array=country.graph.get_point_ids()
 var report:={}
 for row:Dictionary in ports():
  var entry:Vector2=row.entry
  var candidates:=[]
  for id:int in original_ids:
   var p:Vector2=country.graph.get_point_position(id)
   if p.y>=0. and p.y<15500. and absf(p.x-entry.x)<7000.:
    candidates.append({"id":id,"pos":p,"cost":p.distance_squared_to(entry)})
  candidates.sort_custom(func(a,b):return a.cost<b.cost)
  var route:=PackedVector2Array()
  var anchor:=-1
  for candidate:Dictionary in candidates.slice(0,12):
   route=land_route(model,entry,candidate.pos)
   if route.size()>1:anchor=candidate.id;break
  report[row.id]={"connected":anchor>=0,"anchor":anchor,"route":route}
  if anchor<0:continue
  var last:int=country._preview_point(route[0])
  for i in range(1,route.size()):
   var next:int=anchor if i==route.size()-1 else country._preview_point(route[i])
   if last!=next:
    var key:=Vector2i(mini(last,next),maxi(last,next))
    if not country.segments.has(key):
     country._preview_add_edge(last,next,158. if row.kind=="main" else 80.,true)
     country.segments[key]["north_access"]=true
   last=next
  # Parallel local service lanes link the access node to actual market/shipyard
  # frontage. Existing inland route authority is not replaced.
  var center:int=country._preview_point(entry)
  var span:=1500. if row.kind=="main" else 690. if row.kind=="village" else 250.
  var service_width:=130. if row.kind=="main" else 64.
  for side:float in [-1.,1.]:
   var prev:=center
   for distance in range(100,int(span)+1,100):
    var at:=entry+Vector2(side*distance,0.)
    var previous:Vector2=country.graph.get_point_position(prev)
    var valid:=true
    for j in 10:
     var p:Vector2=previous.lerp(at,float(j+1)/10.)
     if water(p,service_width*.5+8.) or structure_blocked(p,service_width*.5+8.):valid=false;break
    if not valid:break
    var node:int=country._preview_point(at)
    var key:=Vector2i(mini(prev,node),maxi(prev,node))
    if prev!=node and not country.segments.has(key):
     country._preview_add_edge(prev,node,service_width,true)
     country.segments[key]["north_access"]=true
    prev=node
 return report

static func land_route(model,a:Vector2,b:Vector2)->PackedVector2Array:
 var step:=100.
 var bounds:=Rect2(a,Vector2.ZERO).expand(b).grow(1600.)
 var low:=Vector2i((bounds.position/step).floor())
 var high:=Vector2i((bounds.end/step).ceil())
 var grid:=AStarGrid2D.new()
 grid.region=Rect2i(low,high-low+Vector2i.ONE);grid.cell_size=Vector2.ONE*step;grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER;grid.update()
 var i0:=Vector2i((a/step).round())
 var i1:=Vector2i((b/step).round())
 var base:=Vector2i((bounds.position/CHUNK).floor())
 var end:=Vector2i((bounds.end/CHUNK).ceil())
 for cy in range(maxi(0,base.y),end.y+1):
  for cx in range(base.x,end.x+1):
   for lot:Dictionary in model.chunks.get(Vector2i(cx,cy),{}).get("buildings",[]):
    var avoid:Rect2=lot.rect.grow(180.)
    var lo:=Vector2i((avoid.position/step).ceil()).max(low)
    var hi:=Vector2i((avoid.end/step).floor()).min(high)
    for y in range(lo.y,hi.y+1):
     for x in range(lo.x,hi.x+1):grid.set_point_solid(Vector2i(x,y),true)
 for y in range(low.y,mini(0,high.y)+1):
  for x in range(low.x,high.x+1):
   var p:=Vector2(x,y)*step
   if p.y<coast_y(p.x)+180.:grid.set_point_solid(Vector2i(x,y),true)
 # Exact V7 road anchors sometimes lie on the margin of a padded lot.
 if grid.is_point_solid(i0) or grid.is_point_solid(i1):return PackedVector2Array()
 var points:=grid.get_point_path(i0,i1)
 if points.size()<2:return PackedVector2Array()
 var route:=PackedVector2Array([a])
 for p in points:
  if p.distance_to(route[-1])>.1:route.append(p)
 if b.distance_to(route[-1])>.1:route.append(b)
 return route
