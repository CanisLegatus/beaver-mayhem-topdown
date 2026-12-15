extends RefCounted
## Pure layout data. No scene nodes, global random state, clock or load order.
const CARDINAL:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const MATERIALS:={
 "hall":["wood","pine"], "living":["walnut","white_oak"], "kitchen":["stone","brick"],
 "bedroom":["pine","wood"], "storage":["wood","workshop"], "sales":["white_oak","walnut"],
 "tavern":["walnut","wood"], "pantry":["wood","stone"], "workshop":["workshop","concrete"],
 "warehouse":["concrete","workshop"], "office":["walnut","white_oak"], "meeting":["white_oak","stone"],
 "barracks":["workshop","pine"], "guardroom":["brick","stone"], "plant":["concrete","workshop"],
 "lab":["concrete","stone"], "chapel":["brick","stone"], "ruin":["brick","stone"],
 "police_desk":["stone","workshop"], "armory":["workshop","concrete"], "jail":["concrete","brick"], "dispatch":["workshop","stone"],
 "hospital_reception":["white_oak","stone"], "ward":["white_oak","stone"], "treatment":["concrete","stone"], "pharmacy":["white_oak","concrete"],
 "civil_registry":["walnut","white_oak"], "council":["walnut","stone"], "records":["pine","stone"],
}
const LONG_FURNITURE:=["bed","bunk","sofa","counter","workbench","table","sickbed","holding_bench","reception_desk","dispatch_console","registry_desk"]
const FIXTURES:={
 "hall":["plant"], "living":["sofa","table","chair","bookcase","plant"],
 "kitchen":["stove","sink","fridge","table","chair"], "bedroom":["bed","wardrobe","desk"],
 "storage":["shelf","crate","barrel"], "sales":["counter","shelf","shelf","crate","plant"],
 "tavern":["counter","table","chair","table","chair","barrel"], "pantry":["shelf","barrel","crate"],
 "workshop":["workbench","workbench","locker","crate"], "warehouse":["shelf","crate","crate","barrel","crate"],
 "office":["desk","chair","bookcase","plant"], "meeting":["table","chair","chair","bookcase","plant"],
 "barracks":["bunk","bunk","locker","locker"], "guardroom":["desk","locker","shelf"],
 "plant":["console","workbench","locker","crate"], "lab":["console","desk","locker","counter"],
 "chapel":["altar","chair","chair","plant"], "ruin":["crate","barrel","shelf"],
 "police_desk":["police_counter","chair","locker","case_map"],
 "armory":["arms_rack","arms_rack","locker","workbench"],
 "jail":["holding_bench","holding_bench","cell_bars","sink"],
 "dispatch":["dispatch_console","case_map","chair","locker"],
 "hospital_reception":["reception_desk","chair","sofa","plant"],
 "ward":["sickbed","sickbed","sickbed","med_cabinet"],
 "treatment":["sickbed","med_cabinet","sink","desk"],
 "pharmacy":["med_cabinet","med_cabinet","shelf","counter"],
 "civil_registry":["registry_desk","chair","sofa","form_stack"],
 "council":["table","chair","chair","case_map"],
 "records":["file_cabinet","file_cabinet","form_stack","bookcase"],
}
const SETS:={
 "home":["living","bedroom","kitchen","storage"],
 "shop":["sales","storage","office","pantry"],
 "tavern":["tavern","kitchen","pantry","storage"],
 "public":["meeting","office","storage","guardroom"],
 "workshop":["workshop","warehouse","office","storage"],
 "fort":["guardroom","barracks","storage","office"],
 "utility":["plant","warehouse","workshop","office"],
 "lab":["lab","office","storage","plant"],
 "chapel":["chapel","office","storage","meeting"],
 "abandoned":["ruin","storage","ruin","ruin"],
 "police":["police_desk","armory","jail","dispatch"],
 "hospital":["hospital_reception","ward","treatment","pharmacy"],
 "civil_admin":["civil_registry","council","records","office"],
}

static func classify(kind:String)->String:
 var name:=kind.strip_edges().to_lower().replace("-","_").replace(" ","_")
 match name:
  "police","hospital","civil_admin":return name
  "home","house","cabin","mansion","lodge","cottage","farmhouse","izba","residence","residential","bunkhouse","hotel":return "home"
  "shop","armory","store","market","general_store","merchant":return "shop"
  "tavern","inn","bar","restaurant","cafe","pub":return "tavern"
  "workshop","sawmill","barn","shed","garage","hangar","sx_hangar","warehouse","mill","industrial":return "workshop"
  "hq","public","headquarters","base","office","town_hall","archive","civic","council","command","command_center":return "public"
  "fort","barracks","guardhouse","checkpoint","outpost","garrison","bunker","military","military_base":return "fort"
  "resource","technology","silo","utility","station","power_station","pump","depot","reactor":return "utility"
  "lab","sx_lab","laboratory","research":return "lab"
  "church","chapel","temple","shrine","sanctum","altar":return "chapel"
  _:
   if "abandon" in name or "ruin" in name or "wreck" in name:return "abandoned"
   return "public"

static func _rng(world_seed:int,building_id:String,kind:String)->RandomNumberGenerator:
 var rng:=RandomNumberGenerator.new()
 # A stable digest avoids mixing building order or process-specific state into the plan.
 var digest:=("%d|%d:%s|%s"%[world_seed,building_id.length(),building_id,kind]).sha256_buffer()
 rng.seed=digest.decode_u64(0)
 return rng

static func generate(world_seed:int,building_id:String,kind:String)->Dictionary:
 if kind=="waste_post":return preload("res://scripts/interiors/guard_room.gd").make(world_seed,building_id)
 var archetype:=classify(kind)
 var rng:=_rng(world_seed,building_id,archetype)
 var civic:=archetype in ["police","hospital","civil_admin"]
 var large:=civic or archetype in ["public","fort","utility","workshop"]
 var width:=rng.randi_range(16,19) if large else rng.randi_range(14,17)
 var height:=rng.randi_range(13,16) if large else rng.randi_range(12,15)
 var map:=Vector2i(width,height)
 var floors:Array[String]=[]
 floors.resize(width*height)
 floors.fill("")
 var rooms:Array[Dictionary]=[]
 var doors:Array[Vector2i]=[]
 var props:Array[Dictionary]=[]
 var anchors:Array[Vector2i]=[]
 var footprint:=rng.randi_range(1,2) if civic else rng.randi_range(0,2)
 var style:Array=SETS[archetype]
 var left_kind:String=style[1] if rng.randf()<.5 else style[2]
 var right_kind:String=style[2] if left_kind==style[1] else style[1]
 var middle_y:=rng.randi_range(5,height-6)
 var entry:Vector2i
 if footprint==0:
  # Entrance leads into an open principal room with separately accessed back rooms.
  var split:=rng.randi_range(5,width-6)
  var left:=Rect2i(1,1,split-1,middle_y-1)
  var right:=Rect2i(split+1,1,width-split-2,middle_y-1)
  var inset_l:=rng.randi_range(0,2)
  var inset_r:=rng.randi_range(0,2)
  var main:=Rect2i(1+inset_l,middle_y+1,width-2-inset_l-inset_r,height-middle_y-2)
  _room(floors,width,rooms,left,left_kind,rng)
  _room(floors,width,rooms,right,right_kind,rng)
  _room(floors,width,rooms,main,style[0],rng)
  var x_l:=rng.randi_range(maxi(left.position.x+1,main.position.x),left.end.x-2)
  var x_r:=rng.randi_range(right.position.x+1,mini(right.end.x-2,main.end.x-1))
  _door(floors,width,doors,Vector2i(x_l,middle_y),archetype)
  _door(floors,width,doors,Vector2i(x_r,middle_y),archetype)
  entry=Vector2i(rng.randi_range(main.position.x+1,main.end.x-2),height-1)
 else:
  # A two-cell corridor gives each wing its own doorway. The side wings
  # step away from the façade independently, yielding L/T-shaped silhouettes.
  var hall_x:=rng.randi_range(5,width-7)
  var hall:=Rect2i(hall_x,1,2,height-2)
  var left_inset:=rng.randi_range(0,2)
  var right_inset:=rng.randi_range(0,2)
  var rear_left:=Rect2i(1,1,hall_x-2,middle_y-1)
  var rear_right:=Rect2i(hall_x+3,1,width-hall_x-4,middle_y-1)
  var fore_left:=Rect2i(1,middle_y+1,hall_x-2,height-middle_y-2-left_inset)
  var fore_right:=Rect2i(hall_x+3,middle_y+1,width-hall_x-4,height-middle_y-2-right_inset)
  _room(floors,width,rooms,hall,"hall",rng)
  _room(floors,width,rooms,rear_left,left_kind,rng)
  _room(floors,width,rooms,rear_right,right_kind,rng)
  _room(floors,width,rooms,fore_left,style[0] if footprint==1 else style[3],rng)
  _room(floors,width,rooms,fore_right,style[3] if footprint==1 else style[0],rng)
  for room:Rect2i in [rear_left,fore_left]:
   _door(floors,width,doors,Vector2i(hall_x-1,rng.randi_range(room.position.y,room.end.y-1)),archetype)
  for room:Rect2i in [rear_right,fore_right]:
   _door(floors,width,doors,Vector2i(hall_x+2,rng.randi_range(room.position.y,room.end.y-1)),archetype)
  entry=Vector2i(hall_x+rng.randi_range(0,1),height-1)
 _door(floors,width,doors,entry,archetype)
 _furnish(floors,map,rooms,doors,entry,props,anchors,rng)
 var internal_doors:Array[Dictionary]=[]
 for cell in doors:
  if cell==entry:continue
  # The wall gap lies between either two side rooms and hall or between
  # the entrance room and both rooms behind it.
  var normal:=Vector2i.RIGHT if footprint!=0 else Vector2i.DOWN
  internal_doors.append({"cell":cell,"normal":normal,
   "hinge":1 if posmod(cell.x+cell.y,2)==0 else -1})
 return {"width":width,"height":height,"floors":floors,"entry":entry,"props":props,
  "anchors":anchors,"rooms":rooms,"doors":doors,"internal_doors":internal_doors,"archetype":archetype,
  "service_room":style[0] if civic else ""}

static func _room(floors:Array[String],width:int,rooms:Array[Dictionary],rect:Rect2i,kind:String,rng:RandomNumberGenerator)->void:
 var options:Array=MATERIALS[kind]
 var material:String=options[rng.randi_range(0,options.size()-1)]
 for y in range(rect.position.y,rect.end.y):
  for x in range(rect.position.x,rect.end.x):
   floors[y*width+x]=material
 rooms.append({"rect":rect,"kind":kind,"material":material})

static func _door(floors:Array[String],width:int,doors:Array[Vector2i],p:Vector2i,kind:String)->void:
 floors[p.y*width+p.x]="stone" if kind in ["abandoned","chapel","fort","utility"] else "wood"
 doors.append(p)

static func _furnish(floors:Array[String],map:Vector2i,rooms:Array[Dictionary],doors:Array[Vector2i],entry:Vector2i,props:Array[Dictionary],anchors:Array[Vector2i],rng:RandomNumberGenerator)->void:
 var reserved:Dictionary={}
 for door in doors:
  reserved[door]=true
  for d:Vector2i in CARDINAL:reserved[door+d]=true
 var count:=0
 for f in floors:
  if not f.is_empty():count+=1
 var occupied:Dictionary={}
 for room in rooms:
  var rect:Rect2i=room.rect
  var candidates:Array[Vector2i]=[]
  var walls:Array[Vector2i]=[]
  for y in range(rect.position.y,rect.end.y):
   for x in range(rect.position.x,rect.end.x):
    var cell:=Vector2i(x,y)
    if reserved.has(cell):continue
    candidates.append(cell)
    if x==rect.position.x or x==rect.end.x-1 or y==rect.position.y or y==rect.end.y-1:
     walls.append(cell)
  _shuffle(candidates,rng)
  _shuffle(walls,rng)
  if room.kind=="hall":continue
  var fixtures:Array=FIXTURES[room.kind]
  for fixture:String in fixtures:
   var pool:=candidates if fixture in ["table","chair","plant"] else walls
   for cell in pool:
    if occupied.has(cell):continue
    var candidates_for_object:Array[Vector2i]=[]
    if fixture in LONG_FURNITURE:
     # A bed, sofa or counter has a real two-cell footprint. Rotate to
     # fit the room rather than shrinking it to a chair-sized square.
     for d:Vector2i in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT]:
      var second:=cell+d
      if not rect.has_point(second) or reserved.has(second) or occupied.has(second):continue
      if fixture!="table" and not second in walls:continue
      candidates_for_object.append(second)
    else:candidates_for_object.append(cell)
    var placed:=false
    for other in candidates_for_object:
     var footprint:Array[Vector2i]=[cell]
     if other!=cell:footprint.append(other)
     for tile in footprint:occupied[tile]=true
     if reachable(floors,map,entry,occupied).size()==count-occupied.size():
      props.append({"cell":cell,"kind":fixture,"solid":fixture!="plant","cells":footprint})
      placed=true
      break
     for tile in footprint:occupied.erase(tile)
    if placed:break
  # Assign one unobstructed NPC spot per room, preferring its open center.
  candidates.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return (a-rect.get_center()).length_squared()<(b-rect.get_center()).length_squared())
  for p in candidates:
   if not occupied.has(p):
    anchors.append(p)
    break

static func _shuffle(cells:Array[Vector2i],rng:RandomNumberGenerator)->void:
 for i in range(cells.size()-1,0,-1):
  var j:=rng.randi_range(0,i)
  var value:=cells[i]
  cells[i]=cells[j]
  cells[j]=value

static func reachable(floors:Array[String],map:Vector2i,entry:Vector2i,blocked:Dictionary={}) -> Dictionary:
 var bounds:=Rect2i(Vector2i.ZERO,map)
 if not bounds.has_point(entry) or floors[entry.y*map.x+entry.x].is_empty() or blocked.has(entry):return {}
 var visited:Dictionary={entry:true}
 var queue:Array[Vector2i]=[entry]
 var index:=0
 while index<queue.size():
  var cell:=queue[index]
  index+=1
  for offset:Vector2i in CARDINAL:
   var near:=cell+offset
   if bounds.has_point(near) and not visited.has(near) and not blocked.has(near) and not floors[near.y*map.x+near.x].is_empty():
    visited[near]=true
    queue.append(near)
 return visited
