extends SceneTree

const Layout=preload("res://scripts/interiors/layout.gd")
const CASES:={
 "house":"home","cabin":"home","shop":"shop","tavern":"tavern","mansion":"home",
 "hq":"public","workshop":"workshop","barn":"workshop","barracks":"fort","sx_lab":"lab",
 "technology":"utility","chapel":"chapel","abandoned_farmhouse":"abandoned",
 "unknown_legacy_building":"public"
}
var failures:=0
var checks:=0

func _initialize()->void:
 _run.call_deferred()

func _require(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<12:printerr("FAIL: ",what)

func _run()->void:
 var shapes:Dictionary={}
 var full_beds:=0
 var bedroom_count:=0
 for kind:String in CASES:
  var archetype:String=CASES[kind]
  _require(Layout.classify(kind)==archetype,"archetype "+kind)
  for seed in range(-24,25):
   var id:="provincia-01:%d,4#%s"%[seed,kind]
   var plan:=Layout.generate(seed,id,kind)
   var source:="plan %d:%s"%[seed,kind]
   if seed%8==0:_require(plan==Layout.generate(seed,id,kind),"stable "+source)
   var grid:Vector2i=Vector2i(plan.width,plan.height)
   var bounds:=Rect2i(Vector2i.ZERO,grid)
   var entry:Vector2i=plan.entry
   _require(plan.floors.size()==grid.x*grid.y and entry.y==grid.y-1 and not plan.floors[entry.y*grid.x+entry.x].is_empty(),"indices and threshold "+source)
   _require(plan.floors[(entry.y-1)*grid.x+entry.x]!="","entry landing "+source)
   var blocked:Dictionary={}
   var unique_props:=true
   for r:Dictionary in plan.rooms:
    if r.kind=="bedroom":bedroom_count+=1
   for prop:Dictionary in plan.props:
    var footprint:Array=prop.cells
    unique_props=unique_props and footprint.size()==(2 if prop.kind in Layout.LONG_FURNITURE else 1)
    if prop.kind=="bed" and footprint.size()==2:full_beds+=1
    if footprint.size()==2:
     unique_props=unique_props and Vector2i(footprint[0]).distance_to(Vector2i(footprint[1]))==1.0
    for at:Vector2i in footprint:
     unique_props=unique_props and bounds.has_point(at) and not blocked.has(at) and plan.floors[at.y*grid.x+at.x]!="" and not plan.doors.has(at)
     blocked[at]=true
   _require(unique_props and plan.props.size()>=4,"valid unique props "+source)
   var reachable:=Layout.reachable(plan.floors,grid,entry,blocked)
   var walkable:=0
   var outer_thresholds:=0
   for y in range(grid.y):
    for x in range(grid.x):
     if plan.floors[y*grid.x+x]=="" or blocked.has(Vector2i(x,y)):continue
     walkable+=1
     if x in [0,grid.x-1] or y in [0,grid.y-1]:outer_thresholds+=1
   _require(reachable.size()==walkable and outer_thresholds==1,"every floor reachable through single exterior threshold "+source)
   var rooms:Array=plan.rooms
   var viable_anchors:=true
   var anchors:Dictionary={}
   for point:Vector2i in plan.anchors:
    viable_anchors=viable_anchors and not anchors.has(point) and reachable.has(point) and not plan.doors.has(point)
    anchors[point]=true
   _require(viable_anchors and anchors.size()>=3,"safe reachable anchor per inhabited room "+source)
   var has_primary:=false
   for room:Dictionary in rooms:
    has_primary=has_primary or room.kind==Layout.SETS[archetype][0]
   _require(has_primary,"type-specific primary room "+source)
   shapes[JSON.stringify([grid,plan.floors,entry])]=true
 var base:=Layout.generate(377,"house-e29","house")
 _require(Layout.generate(377,"house-e30","house")!=base,"building ID drives variation")
 _require(Layout.generate(378,"house-e29","house")!=base,"world seed drives variation")
 _require(full_beds==bedroom_count,"full-length bed in every generated bedroom (%d/%d)"%[full_beds,bedroom_count])
 _require(shapes.size()>630,"ample seed variation (>630 layouts in 686 samples)")
 print("Procedural interiors: %d generated plans, %d distinct, %d checks, %d failures."%[CASES.size()*49,shapes.size(),checks,failures])
 quit(1 if failures>0 else 0)
