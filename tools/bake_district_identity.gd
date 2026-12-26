extends "res://tools/bake_inner_districts.gd"
const Identity=preload("res://scripts/world/district_identity.gd")
const Inner=preload("res://scripts/world/inner_district_pack.gd")
const Site=preload("res://scripts/world/campaign_districts.gd")
const Shape=preload("res://scripts/world/building_geometry.gd")
const Placement=preload("res://scripts/social_dialogue/placements.gd")
var profiles={}
var program:Array=[]
var household={}
var stock={}
var workloads={}
var jobs={}
var capacity={}
var rehomes={}
var fields={}
var serial:=0
var v6:Dictionary={}
var preserved={}
var extents={}
var current_zone:String

func prep()->void:
 for p:Dictionary in m.investigation.people.values():
  var home:String=p.get("home_building","")
  if home.is_empty():continue
  if not household.has(home):household[home]=[]
  household[home].append(p)
  if p.has("workplace"):
   var work:String=p.workplace
   jobs[work]=int(jobs.get(work,0))+1
   if not Identity.native_person(m,p):protected[work]=true
 for h:Dictionary in Placement.SITES:
  protected[str(h.site)]=true
 for zone:String in m.owners:
  var b:Dictionary=m.district_blueprints[zone]
  var name=Identity.kind(b.role,b.template_id,b.faction)
  profiles[zone]={"template":b.template_id,"role":b.role,"kind":name,"faction":b.faction,"site_count":0,"retired":0,"rehomed":0,"keep_crowded":0}
  preserved[zone]=[]
 for plan:Dictionary in m.district_plans.values():
  for p:Dictionary in plan.get("parcels",[]):
   if p.has("footprint"):index_box(p.footprint.grow(5.))
   if p.has("path"):reserve_path(p.path,19.)
 for row in v6.paths.values():
  for w:Dictionary in row:reserve_path([w.a,w.b],8.)

func reset_rural(zone:String)->void:
 var z:=Vector2i(int(zone.get_slice("-",1)),int(zone.get_slice("-",2)))
 var main:Rect2=m.topology.bounds(z)
 var candidates=[]
 var omitted=[]
 for id:String in m.civilians.buildings:
  var b:Dictionary=m.civilians.buildings[id]
  if b.type!="house" or not main.has_point(b.rect.position):continue
  var c:=cell(b.rect.position)
  var people:Array=household.get(id,[])
  var road_dist:float=distance_to_road(m.civilians.door(b),345.)
  var rural_margin:=posmod(c.x+3*c.y+(z.x+z.y)*2,7)
  var preserve:bool=v6.lots.has(id) or protected.has(id) or not id.begins_with("building-") or m.chunks[c].has("campaign_district") or m.chunks[c].has("metropolis_role") or m.chunks[c].get("district_sites",[]).size()>0 or b.has("district_use") or b.has("civic_kind") or people.is_empty() or people.any(func(p):return not Identity.native_person(m,p))
  var item={"id":id,"pos":b.rect.get_center(),"cell":c,"road":road_dist,"size":people.size(),"keep":preserve}
  if preserve or (road_dist<165. and rural_margin in [0,1,2,3]):candidates.append(item)
  else:omitted.append(item)
 if candidates.size()<6:return
 # Do not converge into one homogeneous core; allocate independent clusters,
 # and retain a farm household when it is too far from the next destination.
 omitted.sort_custom(func(a,b):return a.road>b.road if a.road!=b.road else a.id<b.id)
 var retired:=[]
 for src:Dictionary in omitted:
  var best:Dictionary={}
  var distance:=INF
  for dst:Dictionary in candidates:
   if dst.road>200. or dst.pos.distance_squared_to(src.pos)>2350.*2350.:continue
   var crowded:int=stock.get(dst.id,int(m.civilians.home_counts.get(dst.id,0)))
   if crowded+src.size>Identity.MAX_AT_HOME or int(workloads.get(dst.id,jobs.get(dst.id,0)))+int(jobs.get(src.id,0))>8:continue
   if not capacity.has(dst.id):
    m.civilians.inside(dst.id,0);capacity[dst.id]=m.civilians.rooms[dst.id].size()
   if crowded+src.size>capacity[dst.id]:continue
   var cost:float=dst.pos.distance_squared_to(src.pos)+float(crowded)*60000.
   if cost<distance:distance=cost;best=dst
  if best.is_empty():
   if src.road<=200.:candidates.append(src)
   continue
  rehomes[src.id]=best.id
  stock[best.id]=int(stock.get(best.id,int(m.civilians.home_counts.get(best.id,0))))+src.size
  workloads[best.id]=int(workloads.get(best.id,jobs.get(best.id,0)))+int(jobs.get(src.id,0))
  profiles[zone].rehomed+=src.size;profiles[zone].retired+=1
  var old:Rect2=m.civilians.buildings[src.id].rect.grow(8.)
  for c:Vector2i in area(old):
   if reservations.has(c):reservations[c].erase(old)
  retired.append(src.cell)
 fields[zone]=retired

func check_pad(rect:Rect2,join:Vector2=Vector2.INF)->bool:
 if cell(rect.position)!=cell(rect.end-Vector2.ONE) or m.province(cell(rect.position))!=current_zone:return false
 if m.flooded(rect.grow(8.)):return false
 for c:Vector2i in area(rect.grow(120.)):
  for other:Rect2 in reservations.get(c,[]):
   if rect.grow(5.).intersects(other):return false
  for edge:Dictionary in roads.get(c,[]):
   if hits_rect(edge.a,edge.b,rect.grow(edge.w*.5+11.)):return false
 return true

func point_list(z:Vector2i,aim:Vector2)->Array:
 var x:Array=anchors.get(z,[]).filter(func(p):return aim.distance_squared_to(p)<12600.*12600.)
 x.sort_custom(func(a,b):return aim.distance_squared_to(a)<aim.distance_squared_to(b))
 return x

func turn_for(facing:Vector2)->int:
 return 0 if facing==Vector2.DOWN else 1 if facing==Vector2.LEFT else 2 if facing==Vector2.UP else 3

func asset_prop(at:Vector2,art:String,extent:float,shape:String)->Dictionary:
 return {"position":at,"type":shape,"scale":1.0,"angle":0.0,"regional_art":"district_world/"+art,"regional_extent":extent}

func estate(zone:String,kind:String,anchor:Vector2,dir:Vector2,dist:float,sign_:float)->Dictionary:
 var industrial:=kind in ["freight","sawmill"]
 var w:=104. if industrial else 58.
 var end:=anchor+dir*dist
 var spine:Vector2=dir.orthogonal()
 var points:Array=[anchor,end]
 if not industrial:
  var mid=anchor+dir*(dist*.47)+spine*sign_*39.
  if not clear_road(anchor,mid,w,anchor) or not clear_road(mid,end,w):return {}
  points=[anchor,mid,end]
 elif not clear_road(anchor,end,w,anchor):return {}
 if m.province(cell(end))!=zone:return {}
 var axis:int=1 if absf(dir.x)>.5 else 0
 var dir_side=spine*sign_
 var psize:=Vector2(350,181) if industrial else Vector2(365,214)
 var size:=Vector2(psize.y,psize.x) if axis==1 else psize
 var at:Vector2=end+dir*50.+dir_side*(float(w*.5)+size.dot(dir_side.abs())*.5+7.)
 var pad:=Rect2(at-size*.5,size)
 if not check_pad(pad):return {}
 # End at the apron, rather than at an arbitrary isolated terminus.
 var turn:=turn_for(-dir_side)
 var roles:=["sx_hangar","sx_lab"] if kind=="freight" else ["sawmill","shed"] if kind=="sawmill" else ["farmhouse","shed"]
 var built=[]
 for i in roles.size():
  if not industrial and i==1 and serial%2==0:break
  var role:String=roles[i]
  var source:Vector2=Site.SIZES[role]
  var lsize:=Orientation.size_of(source,turn)
  var offsets:Array=[17.,-320.] if industrial else [-210.,172.]
  var loc:Vector2=end+dir*offsets[i]+dir_side*(w*.5+psize.y+lsize.dot(dir_side.abs())*.5+17.)
  if not industrial:loc=end+dir*offsets[i]-dir_side*(w*.5+lsize.dot(dir_side.abs())*.5+38.)
  var rect:=Rect2((loc-lsize*.5).round(),lsize)
  if not check_pad(rect):continue
  var cfg={"rect":rect}
  Orientation.configure(cfg,source,turn if industrial else turn_for(dir_side),false)
  var door:Vector2=rect.position+cfg.entrance_local
  var link:Vector2=Geometry2D.get_closest_point_to_segment(door,points[-2],end)
  if door.distance_to(link)>280. or built.any(func(b):return b.rect.grow(19.).intersects(rect)):continue
  # Keep the short physical threshold and door-to-apron strip unobstructed.
  var clear=true
  for c in area(box(door,link,24.)):
   for b:Rect2 in reservations.get(c,[]):
    if hits_rect(door,link,b.grow(15.)):clear=false;break
   if not clear:break
  if not clear:continue
  built.append({"rect":rect,"role":role,"turn":cfg.district_turn,"door":door,"link":link})
 if industrial and built.is_empty():return {}
 var props=[]
 var textures:Array=Identity.ART[kind]
 if industrial:
  for i in 3:
   var y:Vector2=spine*sign_*size.dot(spine.abs())*(.27 if i%2==0 else -.23)
   var x:Vector2=dir*size.dot(dir.abs())*(-.29+.27*i)
   props.append(asset_prop(at+x+y,textures[i%textures.size()],55.,"crate"))
 else:
  for i in 4:
   for j in 2:
    var x:Vector2=dir*size.dot(dir.abs())*(-.36+.24*i)
    var y:Vector2=spine*sign_*size.dot(spine.abs())*(-.24+.48*j)
    props.append(asset_prop(at+x+y,textures[(i/2+j)%textures.size()],86.,"garden"))
 return {"zone":zone,"kind":kind,"pad":pad,"axis":axis,"road":points,"width":w,"lots":built,"props":props}

func park(zone:String,kind:String,at:Vector2,axis:int)->Dictionary:
 var size:=Vector2(230,136) if kind in ["civic","trade","solar"] else Vector2(176,110) if kind in ["green","watch"] else Vector2(255,154)
 if axis==1:size=Vector2(size.y,size.x)
 var area_rect:=Rect2(at-size*.5,size)
 if not check_pad(area_rect):return {}
 var d:=distance_to_road(at,295.)
 if d<46. or d>220.:return {}
 var props=[]
 var textures:Array=Identity.ART.get(kind,[])
 var tangent:=Vector2.RIGHT if axis==0 else Vector2.DOWN
 var side:=tangent.orthogonal()
 if kind in Identity.FIELD:
  for k in range(5):props.append(asset_prop(at+tangent*float(-84+42*k),textures[k%textures.size()],96.,"garden"))
 elif not textures.is_empty():
  for i in [0,1,2]:
   var p:=at+tangent*float(-63+63*i)+side*float(32 if i%2==0 else -28)
   props.append(asset_prop(p,textures[i],67.,"tree_v3_0" if kind=="green" else "garden"))
 return {"zone":zone,"kind":kind,"pad":area_rect,"axis":axis,"road":[],"width":0.,"lots":[],"props":props}

func accept(s:Dictionary)->void:
 index_box(s.pad.grow(8.))
 for i in range(1,s.road.size()):
  var e={"a":s.road[i-1],"b":s.road[i],"w":s.width}
  index_road(e)
 for j in s.lots.size():
  var b:Dictionary=s.lots[j]
  b["id"]="v7-estate-%s-%d-%d"%[s.zone,serial,j]
  index_box(b.rect.grow(8.));reserve_path([b.door,b.link],16.)
 if not extents.has(s.zone):extents[s.zone]=[]
 extents[s.zone].append(s.pad.get_center())
 profiles[s.zone].site_count+=1
 program.append(s);serial+=1

func spread(zone:String,mn:Rect2)->void:
 current_zone=zone
 var z:=Vector2i(int(zone.get_slice("-",1)),int(zone.get_slice("-",2)))
 var kind:String=profiles[zone].kind
 var settings=[Vector2(.45,.44),Vector2(.29,.30),Vector2(.63,.62),Vector2(.62,.27),Vector2(.28,.65),Vector2(.52,.75),Vector2(.72,.49),Vector2(.26,.46),Vector2(.45,.2)]
 var group:=kind in Identity.FIELD or kind in ["freight","sawmill"]
 var wide:=kind in ["freight","sawmill"]
 var max_sites:=7 if wide else 5 if kind in Identity.FIELD else 4
 for uvx:Vector2 in settings:
  if profiles[zone].site_count>=max_sites:break
  var aim=mn.position+mn.size*uvx
  var pts:=point_list(z,aim)
  var plan:Dictionary={}
  for a:Vector2 in pts.slice(0,46):
   if extents.get(zone,[]).any(func(p):return p.distance_to(a)<1250.):continue
   for dir:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
    if not plan.is_empty():break
    for side in [-1.,1.]:
     if group:
      for dist in [430.,370.,310.]:
       plan=estate(zone,kind,a,dir,dist,side)
       if not plan.is_empty():break
     else:plan=park(zone,kind,a+dir*185.+dir.orthogonal()*side*108.,0 if absf(dir.y)>.5 else 1)
     if not plan.is_empty():break
   if not plan.is_empty():break
  if not plan.is_empty():accept(plan)
 print("PROGRAM ",zone," ",kind," sites=",profiles[zone].site_count," retired=",profiles[zone].retired," people=",profiles[zone].rehomed)

func run()->void:
 var result=Loader.new().prepare_fixed(true,Inner.V6_ID)
 if not result.has("model"):printerr(result);quit(2);return
 m=result.model;v6=Inner.read_pack(Inner.V6_PATH)
 index_world()
 prep()
 var keys:Array=m.owners.keys();keys.sort()
 for zone:String in keys:
  if profiles[zone].kind in Identity.FIELD:reset_rural(zone)
 for zone:String in keys:
  var z:=Vector2i(int(zone.get_slice("-",1)),int(zone.get_slice("-",2)))
  spread(zone,m.topology.bounds(z))
 if program.is_empty():quit(2);return
 var rec={"base":Inner.V6_ID,"seed":m.world_seed,"stamp":m.world_pack.root_stamp,"plans":profiles,"rehomes":rehomes,"sites":program}
 var bytes=var_to_bytes(rec)
 var f=FileAccess.open(Identity.PATH+".tmp",FileAccess.WRITE)
 f.store_32(Identity.MAGIC);f.store_32(bytes.size());f.store_32(hash(bytes)&0xffffffff);f.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD));f.flush()
 if f.get_error()!=OK:quit(3);return
 f.close()
 var error=DirAccess.rename_absolute(ProjectSettings.globalize_path(Identity.PATH+".tmp"),ProjectSettings.globalize_path(Identity.PATH))
 print("IDENTITY programs=",program.size()," districts=",profiles.size()," retired=",rehomes.size()," bytes=",FileAccess.get_file_as_bytes(Identity.PATH).size())
 quit(0 if error==OK else 3)
