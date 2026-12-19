extends SceneTree
# Durable regression smoke. Native movement/Continue from the three districts
# should be run against the rebuilt V2 pack, not simulated by this manifest test.
const Atlas=preload("res://scripts/home/residence_atlas.gd")
const Layout=preload("res://scripts/home/state.gd")
const Picker=preload("res://scripts/home/residence_picker.gd")
var failures:=0
var checks:=0

class Pack:
 var layout_id:=""
class Model:
 var world_pack

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("RESIDENCE ",what)

func _run()->void:
 var model:=Model.new()
 model.world_pack=Pack.new()
 _check(not Atlas.available(model),"no new startup in legacy atlas")
 model.world_pack.layout_id=Atlas.ID
 _check(Atlas.available(model),"startup enabled only in V2")
 var counters:={}
 for id:String in Atlas.SITES:
  var h:=Atlas.site(model,id)
  _check(h.rect.size==Vector2(176,149) and not h.rect.has_point(h.door) and h.door.is_finite() and h.path.is_finite(),"valid geometry "+id)
  _check(Vector2i((h.door/800.).floor())==h.cell,"exact atlas chunk "+id)
  var state:=Layout.new()
  Atlas.furnish(state,id)
  _check(Layout.unobstructed(state.placed,Atlas.START),"starter furniture preserves passages "+id)
  _check(state.floors.size()==6 and state.floors[1]==h.floor[1],"district flooring "+id)
  var others:=[]
  for item in state.placed:
   if item.id in h.furniture:others.append(item.id)
  _check(others.size()>=2,"real district furniture present "+id)
  _check(Atlas.valid_saved({"residence_id":id,"standing":Vector2(111,82),"facing":Vector2.DOWN}),"accept legitimate save "+id)
  counters[h.faction]=true
 _check(counters.size()==3 and not Atlas.valid_saved({"residence_id":"untrusted-parcel","standing":Vector2.ZERO}),"deeds limited to existing faction sites")
 var picked:=[]
 var chooser:=Picker.new();root.add_child(chooser);await process_frame
 chooser.selected.connect(func(id):picked.append(id))
 chooser._selection("beaver-bank-127");chooser._commit()
 _check(picked==["beaver-bank-127"],"the picker returns stable ID")
 chooser.queue_free();await process_frame
 print("RESIDENCE_MANIFEST ",checks-failures,"/",checks)
 quit(0 if not failures else 1)
