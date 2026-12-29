extends RefCounted
## Canonical physical instances: state belongs to the item, never to the
## camera/room/host. Taking and placing move the same persistent record.
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Values=preload("res://scripts/intellectual/shared/value_guard.gd")
const VERSION=1
const MAX_INSTANCES=256
const MAX_STATE_BYTES=8*1024*1024
static func fresh()->Dictionary:return {"version":VERSION,"serial":0,"instances":{},"stats":{}}
static func _key(s:String)->bool:return not s.is_empty() and s.length()<=120 and not s.contains("\n")
static func valid_state(state:Variant)->bool:
 return state is Dictionary and Values.valid(state) and var_to_bytes(state).size()<=MAX_STATE_BYTES
static func _valid_record(r:Variant)->bool:
 if not r is Dictionary or Registry.row(String(r.get("game",""))).is_empty():return false
 if not _key(String(r.get("id",""))) or not _key(String(r.get("location",""))):return false
 if not (r.get("anchor","") is String or r.get("anchor","") is StringName):return false
 if r.location!="inventory" and not _key(String(r.anchor)):return false
 if not r.get("seed",0) is int or not r.get("revision",0) is int:return false
 if int(r.revision)<0 or not r.get("variant","") is String:return false
 if r.get("state")==null:return true
 return valid_state(r.state)
static func restore(raw:Variant)->Dictionary:
 var out:=fresh()
 if not raw is Dictionary or raw.get("version")!=VERSION:return out
 out.serial=clampi(int(raw.get("serial",0)),0,2147483640)
 var records:Variant=raw.get("instances",{})
 if records is Dictionary:
  for key:Variant in records:
   if out.instances.size()>=MAX_INSTANCES:break
   if key is String and _valid_record(records[key]) and records[key].id==key:
    out.instances[key]=records[key].duplicate(true)
 var stats:Variant=raw.get("stats",{})
 if stats is Dictionary and Values.valid(stats):out.stats=stats.duplicate(true)
 return out
static func at(store:Dictionary,location:String,anchor:String)->Dictionary:
 for r in store.get("instances",{}).values():
  if r.location==location and r.anchor==anchor:return r
 return {}
static func create(store:Dictionary,location:String,anchor:String,game:String,seed:int)->Dictionary:
 if not _key(location) or not _key(anchor) or Registry.row(game).is_empty() or store.instances.size()>=MAX_INSTANCES:return {}
 if not at(store,location,anchor).is_empty():return {}
 store.serial=int(store.get("serial",0))+1
 var id:="int.%d"%store.serial
 while store.instances.has(id):
  store.serial+=1;id="int.%d"%store.serial
 var record:={"id":id,"game":game,"variant":"","seed":seed,"location":location,"anchor":anchor,"state":null,"revision":0,"recorded":false,"elapsed":0.0,"moves":0}
 store.instances[id]=record
 return record
static func ensure_collection(store:Dictionary,location:="guard",seed:=1977)->void:
 # Each home spot has a permanent identity. A portable copy taken away is not
 # magically replaced on the shelf; a separate instance requires creation.
 var has:Dictionary={}
 for r:Dictionary in store.instances.values():
  if String(r.get("origin",""))==location:has[r.game]=true
 for row:Dictionary in Registry.rows():
  if has.has(row.id):continue
  var r:=create(store,location,"cabinet:"+row.id,row.id,hash([seed,row.id,location]))
  if not r.is_empty():r.origin=location
static func move(store:Dictionary,id:String,location:String,anchor:String)->bool:
 var r:Dictionary=store.instances.get(id,{})
 if r.is_empty() or not _key(location) or (location!="inventory" and not _key(anchor)):return false
 if location!="inventory":
  var existing:=at(store,location,anchor)
  if not existing.is_empty() and existing.id!=id:return false
 r.location=location;r.anchor="" if location=="inventory" else anchor;r.revision+=1
 return true
static func held(store:Dictionary)->Array:
 return store.instances.values().filter(func(r):return r.location=="inventory")
static func placed(store:Dictionary,location:String)->Array:
 return store.instances.values().filter(func(r):return r.location==location)
static func record_finish(store:Dictionary,r:Dictionary,state:Dictionary)->void:
 if bool(r.get("recorded",false)):return
 var status:=String(state.get("status","playing"))
 if status not in ["won","lost","draw","solved","finished","complete"]:return
 r.recorded=true
 var game:=String(r.game);var row:Dictionary=store.stats.get(game,{"played":0,"wins":0,"best_seconds":-1.0,"best_moves":-1})
 row.played+=1
 var winners:Variant=state.get("winning_seats",[])
 var success:bool=status in ["won","solved","complete"] or (status=="finished" and winners is Array and int(r.get("seat",0)) in winners)
 if success:
  row.wins+=1
  if bool(r.get("assisted",false)):
   row.assisted=int(row.get("assisted",0))+1;store.stats[game]=row;return
  if row.best_seconds<0 or float(r.elapsed)<float(row.best_seconds):row.best_seconds=float(r.elapsed)
  if row.best_moves<0 or int(r.moves)<int(row.best_moves):row.best_moves=int(r.moves)
 store.stats[game]=row
