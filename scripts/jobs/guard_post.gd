extends Node2D
## Re-skin selected existing non-residential sheds as working landfill posts.
## The source building, portal key, roads and collision bodies are authoritative.
const BuildingGeometry=preload("res://scripts/world/building_geometry.gd")
const Obstacles=preload("res://scripts/world/obstacles.gd")
const CivilCalendar=preload("res://scripts/strategy/civilian_life.gd")
const CELL:=800.
const KIND:="waste_post"
const LABEL:="Будка охраны полигона"
const REGISTRY:="WasteGuardPosts"
const DISTANCE_TO_WALK:=14.
const DOOR_CLEARANCE:=19.
var game
var selected:Array[Dictionary]=[]
var by_cell:Dictionary={}
var mounted:Dictionary={}
var update_clock:=0.0

static func install(owner)->Node2D:
 if not is_instance_valid(owner) or not is_instance_valid(owner.world):return null
 var existing:=owner.world.get_node_or_null(NodePath(REGISTRY)) as Node2D
 if existing!=null:return existing
 var node:Node2D=load("res://scripts/jobs/guard_post.gd").new()
 node.name=REGISTRY
 node._configure(owner)
 owner.world.add_child(node)
 node._update()
 return node

func _configure(owner)->void:
 game=owner
 var model=game.level.model
 if model.generation<7 or not model.district_preview.is_empty():return
 if model.get("world_pack")!=null:
  for row in model.world_pack.guard_plots:
   var entry:Dictionary=game.building_portals.at(row.id)
   if not entry.is_empty():_register({"e":entry,"walk":row.walk,"salt":row.salt})
  return
 var candidates:Array[Dictionary]=[]
 for e:Dictionary in game.building_portals.by_id.values():
  # Require both identities: not a civic branch using a barn-shaped footprint,
  # a shop inside a barn, or a residence with the name «Сарай».
  if e.kind!="barn" or e.role!="shed" or e.building.get("campaign_role","")!="shed":continue
  if e.building.has("civic_kind") or e.building.get("type","")!="barn":continue
  var footprint:Rect2=e.rect
  if footprint.size.x<150. or footprint.size.y<145.:continue
  var home:Dictionary=game.level.home_site
  if not home.is_empty() and footprint.grow(40.).intersects(home.rect):continue
  var route:=_walk_to_street(model,e)
  if route.is_empty() or not _walk_clear(model,e,route):continue
  var random_rank:=("%d|waste-guard|%s"%[model.world_seed,e.id]).sha256_buffer().decode_u32(0)
  candidates.append({"e":e,"walk":route,"spawn_distance":Vector2(e.approach).distance_squared_to(model.spawn),"salt":random_rank})
 if candidates.is_empty():return
 # Guarantee the nearest reachable site, then choose a small, seed-stable
 # spread of the unused sheds. The street-side candidates retain their IDs.
 candidates.sort_custom(func(a,b):
  if not is_equal_approx(a.spawn_distance,b.spawn_distance):return a.spawn_distance<b.spawn_distance
  if a.salt==b.salt:return str(a.e.id)<str(b.e.id)
  return a.salt<b.salt)
 _register(candidates.pop_front())
 var remaining:=mini(2,mini(ceili(float(candidates.size())*.25),maxi(0,candidates.size()-1)))
 candidates.sort_custom(func(a,b):return a.salt<b.salt if a.salt!=b.salt else str(a.e.id)<str(b.e.id))
 var provinces:=[selected[0].province]
 for row in candidates:
  if remaining<=0:break
  if row.e.province in provinces:continue
  provinces.append(row.e.province)
  _register(row)
  remaining-=1

func _register(row:Dictionary)->void:
 var entry:Dictionary=row.e
 # Mutate the existing shared dictionary; Portal.nearby and Portal.resolve
 # index the same object. Never rewrite its source data or actor threshold.
 entry.kind=KIND
 entry.role="guard"
 entry.label=LABEL
 entry["guard_walk"]=row.walk
 entry["guard_palette"]=int(row.salt)%3
 selected.append(entry)
 if not by_cell.has(entry.cell):by_cell[entry.cell]=[]
 by_cell[entry.cell].append(entry)

static func _walk_to_street(model,entry:Dictionary)->PackedVector2Array:
 var best:=DISTANCE_TO_WALK*DISTANCE_TO_WALK
 var corridor:=PackedVector2Array()
 var data:Dictionary=model.chunks.get(entry.cell,{})
 for one:Dictionary in data.get("campaign_walks",[]):
  if one.get("type")!="shed":continue
  var path:PackedVector2Array=one.get("path",PackedVector2Array())
  if path.size()<2:continue
  var d:float=path[0].distance_squared_to(entry.approach)
  if d>best or (path[-1]-path[0]).dot(entry.normal)<=0.:continue
  best=d;corridor=path
 return corridor

func _walk_clear(model,e:Dictionary,route:PackedVector2Array)->bool:
 # Check real static collision data even for chunks not loaded at this time.
 # The entry apron and steps already belong to the original lot.
 var from:Vector2=e.approach
 var to:Vector2=route[-1]
 var candidate_area:=Rect2(from,Vector2.ZERO).expand(to).grow(DOOR_CLEARANCE)
 if model.flooded(candidate_area):return false
 var shapes:Array[Rect2]=[]
 var lo:=Vector2i((candidate_area.position/CELL).floor())
 var hi:=Vector2i((candidate_area.end/CELL).floor())
 for y in range(lo.y-1,hi.y+2):
  for x in range(lo.x-1,hi.x+2):
   var data:Dictionary=model.chunks.get(Vector2i(x,y),{})
   for b:Dictionary in data.get("buildings",[]):
    if not b.rect.grow(24.).intersects(candidate_area):continue
    var g:=BuildingGeometry.new();g.setup(b)
    for r:Rect2 in g.walls:shapes.append(Rect2(g.position+r.position,r.size))
    for f:Dictionary in g.furniture:shapes.append(Rect2(g.position+f.rect.position,f.rect.size))
   for prop:Dictionary in model.chunk_props(data):
    if not Obstacles.solid_prop(prop.type):continue
    var rect:Rect2=Obstacles.prop_bounds(prop)
    if rect.grow(DOOR_CLEARANCE).intersects(candidate_area):shapes.append(rect)
 var home:Dictionary=game.level.home_site
 if not home.is_empty() and Rect2(home.rect).intersects(candidate_area):shapes.append(home.rect)
 for base:Dictionary in model.bases.values():
  if Rect2(base.rect).intersects(candidate_area):shapes.append(base.rect)
 var samples:=maxi(1,ceili(from.distance_to(to)/7.))
 for i in range(samples+1):
  var at:=from.lerp(to,float(i)/float(samples))
  if not Rect2(Vector2.ZERO,Vector2.ONE*model.world_size()).grow(-DOOR_CLEARANCE).has_point(at):return false
  if game.level.river_blocked(at,DOOR_CLEARANCE):return false
  for r in shapes:
   if r.grow(DOOR_CLEARANCE).has_point(at):return false
 return true

func _process(dt:float)->void:
 update_clock+=dt
 if update_clock<.20:return
 update_clock=0.
 _update()

func _update()->void:
 for e:Dictionary in selected:
  var post=mounted.get(e.id)
  if is_instance_valid(post) and post.is_queued_for_deletion():post=null
  var chunk=game.level.loaded.get(e.cell)
  var alive:bool=not bool(e.building.get("destroyed",false))
  if is_instance_valid(post):
   if post.get_parent()!=null and post.get_parent().get_parent() not in [null,chunk]:
    post.queue_free();mounted.erase(e.id);post=null
   else:
    post.refresh(alive,_night_amount())
    continue
  if not is_instance_valid(chunk):continue
  for building in chunk.buildings:
   if not is_instance_valid(building) or not is_same(building.data,e.building):continue
   if building.roof.draw.is_connected(building.draw_roof):building.roof.draw.disconnect(building.draw_roof)
   if is_instance_valid(building.porch_art):building.porch_art.hide()
   building.roof.queue_redraw()
   var art:=GuardArt.new()
   art.name="LandfillGuardArt"
   building.add_child(art)
   art.set_up(building,e)
   art.refresh(alive,_night_amount())
   mounted[e.id]=art
   break

func _night_amount()->float:
 if not is_instance_valid(game.strategy):return 0.
 # The ambience's clock has a 24h cycle; the counter schedule is a
 # separate system. No opening/closing side effects from turning a lamp on.
 var tod:float=fposmod(float(game.strategy.state.time)+CivilCalendar.OPEN,CivilCalendar.DAY)*24.0/CivilCalendar.DAY
 return maxf(1.-smoothstep(5.1,7.3,tod),smoothstep(18.5,20.0,tod))

class GuardArt extends Node2D:
 const DARK:=Color("293539")
 const SLAB:=Color("56605b")
 const EDGE:=Color("172629")
 const MARK:=Color("dfaf63")
 const SILVER:=Color("9faea1")
 const GLOW:=Color("ffd88a")
 const DUMPSTERS:=[Color("4e7067"),Color("6d7256"),Color("526b74"),Color("73564b")]
 var bounds:=Rect2()
 var booth:=Rect2()
 var source
 var wall_lines:Array[Rect2]=[]
 var bins:Array[Rect2]=[]
 var night:=0.
 var intact:=true
 var entrance:=Vector2.ZERO
 var variant:=0
 var roof_cover:Node2D
 var lamp:Node2D
 var roof_panel:=Rect2()

 func set_up(building,e:Dictionary)->void:
  source=building
  entrance=Vector2(e.door)-Vector2(e.rect.position)
  variant=e.guard_palette
  # Local +Y exits the real doorway. Rotated sheds get the same yard:
  # weathered sorting containers, weighbridge lane, lit watch booth.
  position=entrance
  rotation=Vector2.DOWN.angle_to(e.normal)
  var to_face:=transform.affine_inverse()
  bounds=_rebase(Rect2(Vector2.ZERO,e.rect.size),to_face)
  for wall:Rect2 in source.walls:
   if Rect2(Vector2.ZERO,e.rect.size).encloses(wall):wall_lines.append(_rebase(wall,to_face))
  for f:Dictionary in source.furniture:
   if Rect2(Vector2.ZERO,e.rect.size).encloses(f.rect):bins.append(_rebase(f.rect,to_face))
  var inner_left:=maxf(bounds.position.x+9.,-47.)
  var inner_right:=minf(bounds.end.x-9.,47.)
  booth=Rect2(inner_left,-67.,inner_right-inner_left,63.)
  roof_panel=Rect2(booth.position+Vector2(4.,4.),booth.size-Vector2(8.,17.))
  roof_cover=Node2D.new()
  roof_cover.name="WasteCanopy"
  roof_cover.z_index=3500
  roof_cover.draw.connect(_draw_cover)
  add_child(roof_cover)
  lamp=Node2D.new()
  lamp.name="GateLamp"
  lamp.z_index=3501
  var lit:=CanvasItemMaterial.new()
  lit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
  lamp.material=lit
  lamp.draw.connect(_draw_lamp)
  add_child(lamp)

 static func _rebase(r:Rect2,tr:Transform2D)->Rect2:
  return Rect2(tr*r.position,Vector2.ZERO).expand(tr*r.end).expand(tr*Vector2(r.end.x,r.position.y)).expand(tr*Vector2(r.position.x,r.end.y))

 func refresh(alive:bool,illum:float)->void:
  var changed:=intact!=alive
  if changed:intact=alive;queue_redraw();roof_cover.queue_redraw()
  roof_cover.modulate.a=source.roof_alpha if intact else .0
  var target:=snappedf(illum,.14)
  if changed or not is_equal_approx(night,target):
   night=target;lamp.queue_redraw()
  lamp.modulate.a=roof_cover.modulate.a

 func _draw()->void:
  # For a destroyed source, retain the actual collision footprint as visible
  # broken slab/pallets. Real portal destruction is owned by BuildingPortals.
  draw_rect(bounds,DARK)
  draw_rect(bounds.grow(-8.0),SLAB if intact else SLAB.darkened(.21))
  var gutter:=bounds.grow(-13.)
  var rng:=RandomNumberGenerator.new()
  rng.seed=6649+variant*1237
  for i in 48:
   var p:=Vector2(rng.randf_range(gutter.position.x,gutter.end.x),rng.randf_range(gutter.position.y,gutter.end.y))
   if absf(p.x)<52.:continue
   var edge:=(p+Vector2(rng.randf_range(2.,11.),rng.randf_range(-4.,5.))).clamp(gutter.position,gutter.end)
   draw_line(p,edge,Color("798076") if i%4==0 else Color("485854"),1.7,true)
  var lane:=Rect2(Vector2(maxf(-39.,bounds.position.x+10.),bounds.position.y+13.),Vector2(minf(78.,bounds.size.x-24.),bounds.size.y-16.))
  draw_rect(lane,Color("63716b"))
  draw_rect(lane.grow(-5.),Color("5a6864"),false,1.3)
  for y in range(ceili(lane.position.y+10.),floori(lane.end.y-7.),17):
   draw_line(Vector2(-4.,y),Vector2(-4.,y+7.),Color("a29a7a"),2.4)
  for w in wall_lines:
   draw_rect(w,EDGE)
   draw_rect(w.grow(-1.3),Color("516567") if intact else Color("4a4b41"))
   if w.size.x>w.size.y:draw_line(w.position+Vector2(2.,2.),Vector2(w.end.x-2.,w.position.y+2.),Color("8b9690"),1.)
   else:draw_line(w.position+Vector2(2.,2.),Vector2(w.position.x+2.,w.end.y-2.),Color("8b9690"),1.)
  for i in bins.size():_container(bins[i],i)
  var caution:=[Vector2(bounds.position.x+12.,-12.),Vector2(bounds.end.x-20.,-12.)]
  for p:Vector2 in caution:
   for j in 3:draw_line(p+Vector2(j*4.,-7.),p+Vector2(j*4.+3.,0.),MARK.darkened(.24),1.9,true)
  draw_line(Vector2(-35.,-2.),Vector2(35.,-2.),MARK if intact else MARK.darkened(.3),3.7)
  if not intact:return
  draw_rect(booth,EDGE,false,3.)
  draw_rect(booth.grow(-5.),Color("465458"))
  # The entrance passage itself remains open: no sprite or bin covers the sill.
  draw_rect(Rect2(booth.end.x-19.,booth.position.y+10.,11.,22.),Color("959374"))
  draw_rect(Rect2(booth.position.x+6.,booth.position.y+15.,14.,27.),Color("7e6750"))
  draw_line(Vector2(booth.position.x+7.,-20.),Vector2(-21.,-20.),SILVER,2.0)

 func _container(r:Rect2,i:int)->void:
  var tint:Color=DUMPSTERS[(variant+i)%DUMPSTERS.size()]
  draw_rect(r,EDGE)
  draw_rect(r.grow(-2.2),tint if intact else tint.darkened(.26))
  var horizontal:=r.size.x>r.size.y
  var count:=maxi(2,int(maxf(r.size.x,r.size.y)/9.))
  for j in range(1,count):
   var f:=float(j)/count
   if horizontal:
    var x:=lerpf(r.position.x,r.end.x,f)
    draw_line(Vector2(x,r.position.y+4.),Vector2(x,r.end.y-5.),tint.darkened(.3),1.2)
   else:
    var y:=lerpf(r.position.y,r.end.y,f)
    draw_line(Vector2(r.position.x+4.,y),Vector2(r.end.x-5.,y),tint.darkened(.3),1.2)
  var name_:String=["МЕТАЛЛ","ТАРА","ЛОМ","ПЛАСТИК"][i%4]
  draw_rect(Rect2(r.position+Vector2(3.,3.),Vector2(r.size.x-6.,minf(8.,r.size.y-5.))),tint.darkened(.37))
  if r.size.x>=27. and intact:
   draw_string(ThemeDB.fallback_font,r.position+Vector2(4.,10.),name_,HORIZONTAL_ALIGNMENT_LEFT,r.size.x-8.,6,SILVER)

 func _draw_cover()->void:
  if not intact:return
  var coat:Color=[Color("3e5855"),Color("465d61"),Color("54605c")][variant]
  roof_cover.draw_rect(roof_panel,EDGE)
  roof_cover.draw_rect(roof_panel.grow(-3.),coat)
  for x in range(ceili(roof_panel.position.x+6.),floori(roof_panel.end.x-4.),8):
   roof_cover.draw_line(Vector2(x,roof_panel.position.y+4.),Vector2(x,roof_panel.end.y-4.),coat.lightened(.20),1.25)
  roof_cover.draw_line(roof_panel.position+Vector2(4.,3.),Vector2(roof_panel.end.x-3.,roof_panel.position.y+3.),SILVER,1.7)
  var glass:=Rect2(booth.position.x+7.,-16.,maxf(12.,booth.size.x-14.),8.3)
  roof_cover.draw_rect(glass,EDGE)
  roof_cover.draw_rect(glass.grow(-1.4),Color("94b6ae"))
  roof_cover.draw_line(glass.get_center()-Vector2(0.,3.),glass.get_center()+Vector2(0.,3.),EDGE,1.0)
  var sign:=Rect2(booth.position.x+9.,-34.,booth.size.x-18.,15.)
  roof_cover.draw_rect(sign,Color("313d3b"))
  roof_cover.draw_string(ThemeDB.fallback_font,sign.position+Vector2(4.,11.),"ПОЛИГОН",HORIZONTAL_ALIGNMENT_CENTER,sign.size.x-8.,8,MARK)

 func _draw_lamp()->void:
  if not intact or night<.01:return
  var light_center:=Vector2(0.,-13.)
  # Every painted disk is contained by the old footprint, no light circles
  # over the driving lane. Unshaded pass survives night CanvasModulate.
  for i in range(9,0,-1):
   var f:=float(i)/9.
   lamp.draw_circle(light_center,1.5+10.5*f,Color(GLOW,night*.06*(1.-f*.45)),true)
  lamp.draw_rect(Rect2(-5.4,-15.5,10.8,4.7),Color(GLOW,.72+.26*night))
