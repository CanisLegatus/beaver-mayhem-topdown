extends RefCounted
## Stable, curated starter parcels on the baked metropolis atlas. Political
## control is a separate system; a deed is never recomputed after capture.
const Layout=preload("res://scripts/home/state.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const ID:="world30-s60-g12-metropolis-v2"
const SITES:={
 "lumber-pine-128":{"faction":"redneck","name":"Лесорубы","address":"Сосновый тупик, 8","cell":Vector2i(128,120),"rect":Rect2(102722,96465.5,176,149),"door":Vector2(102810,96656.5),"path":Vector2(103050,96656.5),"accent":"dc985e","floor":["terracotta","walnut","pine","white_oak","checker","workshop","walnut","pine"],"furniture":["sofa_red","fridge_cream","lamp","sideboard"],"theme":"Тёплый деревянный дом","wall":"725241","ink":"ba8f69"},
 "beaver-bank-127":{"faction":"beaver","name":"Бобры","address":"Моховая заводь, 3","cell":Vector2i(127,110),"rect":Rect2(101922,88135.5,176,149),"door":Vector2(102010,88326.5),"path":Vector2(102250,88326.5),"accent":"8cc482","floor":["pine","moss","wood","linen","stone","wood","moss","wood"],"furniture":["table_round","plant_fern","bench","fridge_mint"],"theme":"Дом у заводи","wall":"4c624b","ink":"94b78b"},
 "spacex-orbit-078":{"faction":"spacex","name":"SpaceX","address":"Орбитальная линия, 1","cell":Vector2i(78,101),"rect":Rect2(62722,80935.5,176,149),"door":Vector2(62810,81126.5),"path":Vector2(62810,81250),"accent":"78cbec","floor":["slate","workshop","slate","white_oak","stone","checker","slate","workshop"],"furniture":["tool_chest","fridge_mint","armchair","workbench"],"theme":"Жилой модуль Starbase","wall":"345161","ink":"85c8db"}
}
const ZONES:=[1,0,1,5]
const START:=Vector2i(11,8)

static func available(model)->bool:
 return model!=null and model.world_pack!=null and str(model.world_pack.get("layout_id")) in [ID,"world30-s60-g12-neighborhoods-v3","world30-s60-g12-inner-districts-v4","world30-s60-g12-inner-districts-v5","world30-s60-g12-inner-districts-v6","world30-s60-g12-district-identity-v7"]

static func property(id:String)->Dictionary:
 if not SITES.has(id):return {}
 var row:Dictionary=SITES[id].duplicate(true)
 row["id"]=id;row["residence_id"]=id
 return row

static func site(model,id:String)->Dictionary:
 return property(id) if available(model) else {}

static func furnish(state,id:String)->void:
 var row:=property(id)
 if row.is_empty():return
 for i in Layout.ROOMS.size():state.floors[i]=row.floor[i]
 for i in row.furniture.size():
  var item:String=row.furniture[i]
  if not Catalog.ITEMS.has(item):continue
  var done:=false
  for patch:Rect2i in Layout.ROOMS[ZONES[i]]:
   for x in range(patch.position.x,patch.end.x):
    for y in range(patch.position.y,patch.end.y):
     var cell:=Vector2i(x,y)
     for rotation in [0,1]:
      if not Layout.fits(state.placed,item,cell,rotation,-1,START):continue
      state.placed.append({"id":item,"cell":cell,"rot":rotation})
      if Layout.unobstructed(state.placed,START):
       done=true
       break
      state.placed.pop_back()
     if done:break
    if done:break
   if done:break
  if not done:state.add_stock(item)

static func valid_saved(home:Dictionary)->bool:
 if not home.has("residence_id"):return not home.has("standing") and not home.has("facing")
 if not home.residence_id is String or not SITES.has(home.residence_id):return false
 if home.has("standing") and (not home.standing is Vector2 or not home.standing.is_finite()):return false
 if home.has("facing") and (not home.facing is Vector2 or not home.facing.is_finite()):return false
 return true

static func artwork(id:String)->String:
 var row:=property(id)
 return "" if row.is_empty() else "res://assets/building_"+str(row.faction)+"_house.png"
