extends RefCounted

const Orientation=preload("res://scripts/world/lot_orientation.gd")
const Layouts=preload("res://scripts/world/layouts.gd")
const Lumber=preload("res://scripts/world/district_lumber_architecture.gd")
const SpaceX=preload("res://scripts/world/district_spacex_architecture.gd")
var data:Dictionary
var position:Vector2
var walls=[]
var furniture=[]
var dividers=[]
var modular:bool
var door_position:Vector2
var resident_positions=[]
var district_plan={}
var canonical_plan={}
var canonical_info={}
var visual_transform=Transform2D.IDENTITY

func setup(info:Dictionary):
 data=info
 position=data.rect.position
 modular=not data.get("cells",[]).is_empty()
 if data.get("district_turn",0)!=0:
  setup_turned(data);return
 var draft=data
 if data.has("entrance_local"):
  draft=data.duplicate()
  draft.erase("entrance_local")
 if modular and data.has("beaver_dam_role"):
  district_plan=preload("res://scripts/world/beaver_dam_architecture.gd").plan(draft)
 elif modular and data.has("outcast_role"):
  district_plan=preload("res://scripts/world/outcast_district_architecture.gd").plan(draft)
 elif modular and data.has("hamlet_role"):
  district_plan=preload("res://scripts/world/old_hamlet_architecture.gd").plan(draft)
 elif modular and Lumber.supported(data):
  district_plan=Lumber.plan(draft)
 elif modular and SpaceX.supported(data):
  district_plan=SpaceX.plan(draft)
 if not district_plan.is_empty():
  if data.get("district_mirror",false):mirror_plan(district_plan,data.rect.size.x)
  door_position=district_plan.door
  walls=district_plan.walls
  furniture=district_plan.furniture
  dividers=district_plan.dividers
  gather_resident_positions()
  return
 if modular:
  setup_modular()
  if data.get("sx_support_v8",false):
   preload("res://scripts/world/campus_support_art.gd").decorate(self,false)
   resident_positions.clear();gather_resident_positions()
  return
 var size=data.rect.size
 door_position=Vector2(120,size.y)
 # South-facing 88-unit doorway and unobstructed central aisle.
 walls=[Rect2(0,0,size.x,12),Rect2(0,0,12,size.y),Rect2(size.x-12,0,12,size.y),Rect2(0,size.y-12,76,12),Rect2(164,size.y-12,size.x-164,12)]
 var rng=RandomNumberGenerator.new();rng.seed=data.seed
 if data.type in ["house","cabin"]:
  var partition=rng.randi_range(126,158)
  walls.append(Rect2(12,partition,58,9));walls.append(Rect2(170,partition,58,9))
  furniture=[{"rect":Rect2(22,25,57,84),"type":"bed"},{"rect":Rect2(176,22,40,68),"type":"wardrobe"},{"rect":Rect2(24,188,47,49),"type":"table"}]
 elif data.type=="tavern":
  furniture=[{"rect":Rect2(22,28,60,78),"type":"bar"},{"rect":Rect2(175,170,44,48),"type":"table"},{"rect":Rect2(22,185,42,48),"type":"table"},{"rect":Rect2(181,240,23,25),"type":"chair"}]
 elif data.type=="shop":
  furniture=[{"rect":Rect2(20,25,53,75),"type":"wardrobe"},{"rect":Rect2(175,25,43,100),"type":"bar"},{"rect":Rect2(23,186,44,44),"type":"table"}]
 else:
  furniture=[{"rect":Rect2(22,35,50,65),"type":"wardrobe"},{"rect":Rect2(177,35,40,50),"type":"stove"},{"rect":Rect2(25,200,45,45),"type":"table"}]
 if rng.randf()<.5:furniture.append({"rect":Rect2(180,110,25,28),"type":"chair"})
 if rng.randf()<.5:
  for f in furniture:f.rect.position.x=data.rect.size.x-f.rect.end.x

func setup_modular():
 door_position=Layouts.door(data)
 var rng=RandomNumberGenerator.new();rng.seed=data.seed
 var estate=data.type=="mansion"
 for cell in data.cells:
  var p=Vector2(cell)*40
  for offset in [Vector2i(0,-1),Vector2i(-1,0),Vector2i(1,0),Vector2i(0,1)]:
   if cell+offset in data.cells:continue
   var r=Rect2(p,Vector2(40,9)) if offset.y==-1 else Rect2(p+Vector2(0,31),Vector2(40,9)) if offset.y==1 else Rect2(p,Vector2(9,40)) if offset.x==-1 else Rect2(p+Vector2(31,0),Vector2(9,40))
   var is_door=offset.y==1 and absf(r.get_center().x-door_position.x)<61 and absf(r.end.y-data.rect.size.y)<1
   # Mansion courtyard has open, 150-unit arcades through the shared street corridors.
   var global_r=Rect2(position+r.position,r.size)
   var local=global_r.get_center()-Vector2(Vector2i(position/800))*800
   var arcade=estate and (absf(local.x-400)<76 or absf(local.y-440)<86)
   if not is_door and not arcade:walls.append(r)
 # Partial room dividers have a three-tile doorway for real collision/navigation clearance.
 for row in range(3,int(data.rect.size.y/40),3):
  var run=[]
  for x in range(int(data.rect.size.x/40)+1):
   var present=Vector2i(x,row) in data.cells and Vector2i(x,row-1) in data.cells
   if present:run.append(x)
   if not present and not run.is_empty():
    if run.size()>=5:
     var middle=run[run.size()/2]*40+20
     var left=run[0]*40+9
     var right=(run[-1]+1)*40-9
     for r in [Rect2(left,row*40,middle-60-left,8),Rect2(middle+60,row*40,right-middle-60,8)]:
      var local=position+r.get_center()-Vector2(Vector2i(position/800))*800
      if r.size.x>0 and not (estate and (absf(local.x-400)<100 or absf(local.y-440)<110)):
       walls.append(r);dividers.append(r)
    run=[]
 # Furniture sits along outer room corners; wide halls remain empty.
 for cell in data.cells:
  var p=Vector2(cell)*40
  if cell.x%3!=0 or cell.y%3!=0:continue
  if cell+Vector2i(1,0) not in data.cells or cell+Vector2i(0,1) not in data.cells:continue
  if p.distance_to(door_position)<115:continue
  var local=position+p-Vector2(Vector2i(position/800))*800
  if estate and (absf(local.x-400)<100 or absf(local.y-440)<110):continue
  var type="bed" if data.type in ["house","cabin","mansion"] else "table" if data.type=="tavern" else "wardrobe" if data.type in ["shop","barn"] else "stove"
  var room_width=0
  for x in range(int(data.rect.size.x/40)):
   if Vector2i(x,cell.y) in data.cells:room_width+=1
  var width=24 if room_width<=3 else 39
  # Wing rooms have a 120-unit width; compact furnishings preserve their raster aisle.
  if cell+Vector2i(3,0) not in data.cells:width=24
  var r=Rect2(p+Vector2(12,12),Vector2(width,42))
  var clear=true
  for wall in walls:
   if wall.grow(20).intersects(r):clear=false
  if clear:furniture.append({"rect":r,"type":type})
 gather_resident_positions()
 merge_walls()

func gather_resident_positions():
 # Residents are placed in floor cells with actual actor clearance.
 for cell in data.cells:
  var p=Vector2(cell)*40+Vector2(20,20)
  var clear=true
  for wall in walls:
   if wall.grow(18).has_point(p):clear=false
  for f in furniture:
   if f.rect.grow(22).has_point(p):clear=false
  if clear and p.distance_to(door_position)>(55 if district_plan.is_empty() else 42):resident_positions.append(p)

func merge_walls():
 var merged=[]
 for rect in walls:
  if rect in dividers:merged.append(rect);continue
  var r=rect
  var again=true
  while again:
   again=false
   for i in range(merged.size()):
    var other=merged[i]
    if other in dividers:continue
    var horizontal=is_equal_approx(r.position.y,other.position.y) and is_equal_approx(r.size.y,other.size.y) and (is_equal_approx(r.end.x,other.position.x) or is_equal_approx(other.end.x,r.position.x))
    var vertical=is_equal_approx(r.position.x,other.position.x) and is_equal_approx(r.size.x,other.size.x) and (is_equal_approx(r.end.y,other.position.y) or is_equal_approx(other.end.y,r.position.y))
    if horizontal or vertical:r=r.merge(other);merged.remove_at(i);again=true;break
  merged.append(r)
 walls=merged

func blocked(world_pos:Vector2,padding=18.0)->bool:
 var p=world_pos-position
 for rect in walls:
  if rect.grow(padding).has_point(p):return true
 for f in furniture:
  if f.rect.grow(padding).has_point(p):return true
 return false
func contains_floor(p:Vector2)->bool:
 return Orientation.contains(data,p-position) if modular else data.rect.has_point(p)

static func flip_rect(rect:Rect2,width:float)->Rect2:
 return Rect2(Vector2(width-rect.end.x,rect.position.y),rect.size)

static func mirror_plan(plan:Dictionary,width:float):
 plan.door.x=width-plan.door.x
 for field in ["walls","dividers"]:
  for i in plan[field].size():plan[field][i]=flip_rect(plan[field][i],width)
 for field in ["rooms","furniture","rugs"]:
  for i in plan.get(field,[]).size():
   if plan[field][i] is Rect2:plan[field][i]=flip_rect(plan[field][i],width)
   else:plan[field][i].rect=flip_rect(plan[field][i].rect,width)
 for i in plan.get("lamps",[]).size():plan.lamps[i].x=width-plan.lamps[i].x
 for i in plan.get("windows",[]).size():
  plan.windows[i].x=width-plan.windows[i].x
  plan.windows[i].z=-plan.windows[i].z

func setup_turned(info:Dictionary):
 var tmp=info.duplicate(true)
 tmp.erase("entrance_local");tmp.erase("entrance_normal")
 tmp["district_turn"]=0
 tmp.rect.size=info.district_source_size
 tmp.cells=Layouts.make(tmp.rect.size,info.form)
 var source=get_script().new()
 source.setup(tmp)
 visual_transform=Orientation.transform_of(tmp.rect.size,info.district_turn)
 canonical_info=tmp;canonical_plan=source.district_plan
 door_position=visual_transform*source.door_position
 walls=Orientation.rects(source.walls,visual_transform)
 dividers=Orientation.rects(source.dividers,visual_transform)
 furniture=Orientation.pieces(source.furniture,visual_transform)
 district_plan=canonical_plan.duplicate(true)
 district_plan.door=door_position
 district_plan.walls=walls;district_plan.dividers=dividers;district_plan.furniture=furniture
 district_plan.rooms=Orientation.pieces(canonical_plan.get("rooms",[]),visual_transform)
 gather_resident_positions()
