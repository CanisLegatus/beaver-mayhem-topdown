extends RefCounted
## Public transport uses its own station IDs and palette. Lots come only from
## the physical portal index and explored chunks; never use the plan's wish list.
const Signs=preload("res://scripts/strategy/atlas_service_markers.gd")
const TINTS=preload("res://scripts/transit/metro_map.gd").TINTS
const DARK:=Color("10222b")
const INK:=Color("fff4d4")
const ROUTE:=Color("ffe085")
const BUS:=Color("a2c9ff")
const EXPRESS_INK:=Color("f7ad72")
const NAMES:={"centre":"Центр","suburb":"Пригород","industry":"Промзона","waterworks":"У воды","woodland":"Лес","exchange":"Торговля","food":"Фермы","hamlet":"Деревня","civic":"Службы","works":"Мастерские","workers":"Рабочий квартал","frontier":"Рубеж","research":"Наука","utility":"Энергия"}
const SERVICE:={"hospital":Color("ffa499"),"civil_admin":Color("ffe193"),"police":Color("9dcfff"),"shop":Color("d5eca3"),"home":Color("9debd3")}
var bins:={}
var captions:=0
var connections:=0
var services:={}
var index:={}
var routes:=[]
var metro_routes:=[]
var bus_sections:=[]
var overview_buses:Array[PackedVector2Array]=[]
var districts:=[]
var live:={}
var labels:Array[Rect2]=[]
var candidates:=[]
var lod:=0
var cells:=0
var lots:=0
var strokes:=0
var leg:=PackedVector2Array()
var pin:={}
var ready:=false
var layer:="all"
var visible_layers:={"zones":true,"battles":true,"bus":true,"metro":true}
var world_per_px:=0.
var meter:=0.
var last_origin:=Vector2.INF
var last_owners:={}
var last_explored:=-1
var live_labels:={}

func bucket(m:Dictionary):
 var cell:=Vector2i(m.pos/800.)
 if not bins.has(cell):bins[cell]=[]
 bins[cell].append(m)

func query(area:Rect2,scale:float):
 if lod<2:
  for m in services.values():
   if area.has_point(m.pos*scale):candidates.append(m)
  return
 var first:=Vector2i((area.position/scale/800.).floor())
 var last:=Vector2i((area.end/scale/800.).floor())
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   for m in bins.get(Vector2i(x,y),[]):
    if area.has_point(m.pos*scale):candidates.append(m)

func setup(g)->void:
 var net=g.transit_network
 var n:=0
 for line in net.lines:
  var ids:Array=line.stop_ids
  if ids.size()<2:continue
  var metro:bool=line.mode=="metro"
  var express:bool=line.get("service_class","")=="express"
  if not metro and not net._line_index.has(line.id):continue
  var tint:Color=EXPRESS_INK if express else (TINTS[n%TINTS.size()] if metro else BUS)
  if line.has("tint"):tint=line.tint
  if metro and not express:n+=1
  var path:=PackedVector2Array()
  for i in ids.size():
   var stop:Dictionary=net.stop(ids[i])
   var p:Vector2=stop.get("street_entrance",stop.position)
   if not index.has(stop.id):
    index[stop.id]={"id":stop.id,"kind":stop.mode,"pos":p,"district":stop.zone,"label":stop.name,"visible":true,"lines":[],"transfer":stop.get("transfer_lines",[]).size()>1,"tint":tint}
   var label:String="Большое кольцо" if line.id=="metro:БК" else "Кольцо" if line.get("circular",false) else line.id.get_slice(":",1)+(" экспресс" if express else "")
   if label not in index[stop.id].lines:index[stop.id].lines.append(label)
   if metro:path.append(p)
   elif i>0:path.append_array(net._bus_legs.get(str(ids[i-1])+">"+str(ids[i]),PackedVector2Array()))
  if metro and line.get("circular",false) and path[0]!=path[-1]:path.append(path[0])
  if not metro and path.size()>1:overview_buses.append(path)
  # Break long paths into overlapping runs; skip distant runs at street zoom.
  for start in range(0,path.size()-1,14):
   var part:=path.slice(start,mini(path.size(),start+15))
   var bounds:=Rect2(part[0],Vector2.ZERO)
   for path_pt in part:bounds=bounds.expand(path_pt)
   var section:={"id":line.id,"metro":metro,"express":express,"path":part,"tint":tint,"bounds":bounds.grow(1.)}
   routes.append(section)
   if metro:metro_routes.append(section)
   else:bus_sections.append(section)
 var model=g.level.model
 for plan in model.district_plans.values():
  if plan.parcels.is_empty():continue
  var at:Vector2=plan.parcels[0].footprint.get_center()
  districts.append({"id":plan.id,"label":NAMES.get(plan.role,plan.role),"pos":at})
 pin=g.level.get_meta("atlas_pin",{}).duplicate()
 if not pin.is_empty():
  if not valid(g,pin):clear_pin(g)
  else:set_pin(g,pin)

func refresh_services(g)->void:
 services.clear();bins.clear();last_explored=g.level.explored.size()
 for item in Signs.collect(g):
  if not item.visible:continue
  services[item.id]=item;bucket(item)
 for id in g.strategy.state.territories:last_owners[id]=g.strategy.state.territories[id].owner
 ready=true
 if not pin.is_empty() and pin.kind in SERVICE and not valid(g,pin):
  clear_pin(g)

func valid(g,m:Dictionary)->bool:
 if m.is_empty() or not m.get("visible",true):return false
 if m.kind in ["metro","bus"]:
  var stop:Dictionary=g.transit_network.stop(m.id)
  return not stop.is_empty() and stop.get("street_entrance",stop.position)==m.pos
 if m.kind=="home":return not g.level.home_site.is_empty() and g.level.explored.get(g.level.home_site.cell,false) and not g.level.home_site.get("destroyed",false)
 if m.kind=="point":return true
 var source:Dictionary=g.building_portals.at(m.id)
 return not source.is_empty() and source.door==m.pos and g.level.explored.get(source.cell,false)

func clear_pin(g):
 pin={};leg.clear();g.level.remove_meta("atlas_pin")

func set_pin(g,m):
 if not valid(g,m):return
 var picked:Dictionary=m.duplicate()
 if m.kind in SERVICE and m.kind!="home":
  var step:Dictionary=g.building_portals.resolve(g.level,m.id,g.player.position)
  if step.is_empty():return
  picked["access"]=step.approach
 pin=picked
 g.level.set_meta("atlas_pin",pin.duplicate())
 plan_route(g)

func plan_route(g):
 # Roads, not a straight line through buildings. Only the graph part is a
 # solid line. Access to its endpoints isn't a promised collision-free path.
 last_origin=g.player.position
 leg=g.strategy.state.logistics.route(last_origin,pin.get("access",pin.pos))
 meter=0.
 var previous:=last_origin
 for p:Vector2 in leg:
  meter+=p.distance_to(previous)
  previous=p
 meter+=previous.distance_to(pin.get("access",pin.pos))

func pin_visible()->bool:
 if pin.is_empty():return false
 if pin.kind in ["bus","metro"]:return visible_layers[pin.kind]
 if pin.kind in SERVICE:return layer in ["all","services"]
 return true

func info()->String:
 if pin.is_empty():return "Касание: метка   ·   Двойное: ближе"
 if not pin_visible():return "Метка сохранена · слой скрыт"
 var line_codes:String=" / ".join(pin.get("lines",[]))
 var how:="по дорогам" if leg.size()>=2 else "напрямую"
 return "%s %s\n≈%d м %s"%[pin.label,line_codes,roundi(meter/18.),how]

func update(g):
 if not pin.is_empty():
  if not valid(g,pin):clear_pin(g)
  elif last_origin.distance_squared_to(g.player.position)>80.*80.:plan_route(g)
 if ready and last_explored!=g.level.explored.size():ready=false
 if ready:
  for t in g.strategy.state.territories.values():
   if last_owners.get(t.id)!=t.owner:
    ready=false;break

func pick(pos:Vector2)->Dictionary:
 # Labels never overlap icons. An explicit label tap beats the generous
 # 24 px catchment around a nearby icon.
 for key in live_labels:
  if live.has(key) and live_labels[key].has_point(pos):return live[key].record
 var result:={}
 var best:=24.*24.
 for m in live.values():
  var d:float=pos.distance_squared_to(m.center)
  if d<best:best=d;result=m.record
 return result

static func glyph(c,kind,p,tint,rad:=9.):
 if kind in SERVICE:
  c.draw_circle(p,rad+1.,DARK)
  Signs.draw_symbol(c,kind,p,rad,SERVICE[kind]);return
 var metro:bool=kind=="metro"
 if metro:
  c.draw_circle(p,rad+1.5,DARK)
  c.draw_circle(p,rad,tint)
  c.draw_circle(p,rad-3.,DARK)
 else:
  var box:=Rect2(p-Vector2.ONE*rad,Vector2.ONE*rad*2.)
  c.draw_rect(box.grow(1.5),DARK);c.draw_rect(box,tint)
  c.draw_rect(box.grow(-2.),DARK)
 c.draw_string(ThemeDB.fallback_font,p+Vector2(-5,4),"М" if metro else "А",HORIZONTAL_ALIGNMENT_CENTER,10,11,INK)

func ground(c,scale:float,area:Rect2):
 cells=0;lots=0;strokes=0
 var model=c.game.level.model
 var first:=Vector2i((area.position/scale/800.).floor())-Vector2i.ONE
 var last:=Vector2i((area.end/scale/800.).floor())+Vector2i.ONE
 var major:=PackedVector2Array()
 var minor:=PackedVector2Array()
 for x in range(first.x,last.x+1):
  for y in range(first.y,last.y+1):
   var cell:=Vector2i(x,y)
   if not model.chunks.has(cell):continue
   cells+=1
   for edge in model.country.cells.get(cell,[]):
    var a:Vector2=edge.a*scale;var b:Vector2=edge.b*scale
    if not Rect2(a,Vector2.ZERO).expand(b).grow(9.).intersects(area):continue
    var corridor:PackedVector2Array=major if edge.width>=150 else minor
    corridor.append(a);corridor.append(b);strokes+=1
   if not c.game.level.explored.has(cell):continue
   for b in model.chunks[cell].buildings:
    if b.get("destroyed",false):continue
    var rect:=Rect2(b.rect.position*scale,b.rect.size*scale)
    if not rect.intersects(area):continue
    c.draw_rect(rect,Color("263b3e"));c.draw_rect(rect.grow(-1.),Color("68807a"))
    lots+=1
 for road in [minor,major]:
  if road.is_empty():continue
  var w:=clampf(scale*(52. if is_same(road,major) else 28.),2.,17.)
  c.draw_multiline(road,Color("23353c"),w+2.)
  c.draw_multiline(road,Color("b7b6a0") if is_same(road,major) else Color("909887"),w)

func tag(c,text:String,at:Vector2,tint:Color,area:Rect2)->bool:
 if captions>=12:return false
 var font=ThemeDB.fallback_font
 var width:=ceilf(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)+12.
 var box:=Rect2(at.round(),Vector2(width,20.))
 if not area.encloses(box):return false
 for other in labels:
  if other.intersects(box):return false
 labels.append(box.grow(2.));captions+=1
 c.draw_rect(box,Color(DARK,.94));c.draw_string(font,box.position+Vector2(6,15),text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,tint)
 return true

func details(c,scale:float,area:Rect2):
 live.clear();live_labels.clear();labels.clear();candidates.clear();captions=0;connections=0
 world_per_px=1./scale
 lod=2 if scale>=.145 else 1 if c.zoom>=1.82 else 0
 var street:=lod==2
 if street:ground(c,scale,area)
 else:cells=0;lots=0;strokes=0
 if lod>0:
  for id in c.battle_signals:
   var mark:Vector2=c.game.strategy.state.territories[id].bounds.get_center()*scale
   labels.append(Rect2(mark-Vector2(37,15),Vector2(74,30)))
 var transport:bool=visible_layers.metro or visible_layers.bus
 if transport:
  var bounds:=Rect2(area.position/scale,area.size/scale).grow(6./scale)
  # No point traversing hundreds of street buckets in a world view.
  if visible_layers.bus:
   c.draw_set_transform(c.offset,0,Vector2.ONE*scale)
   if lod==0:
    for road in overview_buses:
     c.draw_polyline(road,Color(BUS,.48),1./scale)
     connections+=road.size()-1
   else:
    for section in bus_sections:
     if not bounds.intersects(section.bounds):continue
     c.draw_polyline(section.path,Color(BUS,.68),1.7/scale)
     connections+=section.path.size()-1
   c.draw_set_transform(c.offset)
  if visible_layers.metro:
   for r in metro_routes:
    if not bounds.intersects(r.bounds):continue
    var path:PackedVector2Array=r.path
    if r.express:
     if lod>0:
      _draw_express(c,path,scale,area)
      connections+=path.size()-1
     continue
    connections+=path.size()-1
    c.draw_set_transform(c.offset,0,Vector2.ONE*scale)
    c.draw_polyline(path,Color(DARK,.92),(6. if lod>0 else 3.)/scale)
    c.draw_polyline(path,r.tint,(3. if lod>0 else 1.5)/scale)
    c.draw_set_transform(c.offset)
  for m in index.values():
   if not visible_layers[m.kind] or (m.kind=="bus" and lod==0) or not area.has_point(m.pos*scale):continue
   candidates.append(m)
 if layer in ["all","services"] and lod>0:
  if not ready:refresh_services(c.game)
  query(area,scale)
  candidates=candidates.filter(func(record):return valid(c.game,record))
 labels.append(Rect2(area.position,Vector2(200,27)))
 labels.append(Rect2(area.position+Vector2(384,0),Vector2(66,27)))
 for m in candidates:
  var center:Vector2=m.pos*scale
  var radius:=4.0 if lod==0 else 9.0 if street or m.kind=="metro" else 6.0
  if m.get("transfer",false):
   c.draw_circle(center,radius+3.,DARK,false,3.)
   c.draw_circle(center,radius+3.,INK,false,1.5)
  if lod>0 and (street or m.kind=="metro" or layer!="all"):
   glyph(c,m.kind,center,m.get("tint",INK),maxf(8.,radius))
  elif m.kind=="metro":
   c.draw_circle(center,5.,DARK);c.draw_circle(center,3.,m.tint)
  elif m.kind=="bus":c.draw_rect(Rect2(center-Vector2(3,3),Vector2(6,6)),BUS)
  else:glyph(c,m.kind,center,INK,6.)
  var padding:=radius+4. if m.get("transfer",false) else maxf(8.,radius)+2.
  labels.append(Rect2(center-Vector2.ONE*padding,Vector2.ONE*2.*padding))
  if lod>0:live[m.id]={"center":center+c.offset,"record":m}
 for m in candidates:
  if lod==0 or not street and m.kind!="metro" and layer=="all":continue
  var text:String=m.label
  if m.kind in ["metro","bus"]:text+=" · "+" / ".join(m.lines)
  var p:Vector2=m.pos*scale
  if tag(c,text,p+Vector2(13,-10),m.get("tint",INK),area) or tag(c,text,p+Vector2(-12,13),m.get("tint",INK),area):
   var hit:=labels.back() as Rect2
   live_labels[m.id]=Rect2(hit.position+c.offset,hit.size)
 if lod==1 and visible_layers.zones:
  for district in districts:
   var at:Vector2=district.pos*scale
   if area.has_point(at):tag(c,district.label,at+Vector2(6,13),INK,area)

func _draw_express(c,path:PackedVector2Array,scale:float,area:Rect2):
 # Offset the express overlay by a few logical pixels and clip its phase
 # to a visible run; no new stop symbols and no work along distant pixels.
 c.draw_set_transform(c.offset)
 for i in range(1,path.size()):
  var start:=path[i-1]*scale
  var end:=path[i]*scale
  var axis:=start.direction_to(end)
  if axis==Vector2.ZERO:continue
  start+=axis.orthogonal()*5.
  end+=axis.orthogonal()*5.
  var lo:=INF;var hi:=-INF
  for corner:Vector2 in [area.position,area.end,Vector2(area.position.x,area.end.y),Vector2(area.end.x,area.position.y)]:
   var along:=axis.dot(corner-start)
   lo=minf(lo,along);hi=maxf(hi,along)
  lo=maxf(0.,floorf(lo/14.)*14.-14.)
  hi=minf(start.distance_to(end),hi+14.)
  if hi>lo:c.draw_dashed_line(start+axis*lo,start+axis*hi,EXPRESS_INK,2.,7.,true)

func draw_pin(c,scale:float):
 if not pin_visible():return
 var dst:Vector2=pin.get("access",pin.pos)*scale
 if leg.size()>=2:
  c.draw_set_transform(c.offset,0,Vector2.ONE*scale)
  c.draw_polyline(leg,DARK,5./scale)
  c.draw_polyline(leg,ROUTE,2.5/scale)
  c.draw_set_transform(c.offset)
  c.draw_dashed_line(last_origin*scale,leg[0]*scale,ROUTE,1.6,5.)
  c.draw_dashed_line(leg[-1]*scale,dst,ROUTE,1.6,5.)
 c.draw_circle(dst,16.,DARK,false,4.,true);c.draw_circle(dst,16.,ROUTE,false,2.,true)
 c.draw_line(dst+Vector2(0,-17),dst+Vector2(0,-24),ROUTE,3.)

func legend(c):
 var step:=1
 for candidate in [5,10,20,50,100,200,500,1000]:
  step=candidate
  if step*18./world_per_px>=42.:break
 var length:float=step*18./world_per_px
 c.draw_rect(Rect2(5,4,194,23),Color(DARK,.94))
 c.draw_string(ThemeDB.fallback_font,Vector2(10,20),["Обзор","Районы","Улицы"][lod],HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
 c.draw_line(Vector2(68,12),Vector2(68+length,12),INK,2)
 c.draw_string(ThemeDB.fallback_font,Vector2(68,24),"%d м"%step,HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)
