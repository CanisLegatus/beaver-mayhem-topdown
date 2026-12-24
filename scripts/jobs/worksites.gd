extends RefCounted
const C=preload("res://scripts/jobs/catalog.gd")
const Layout=preload("res://scripts/world/metropolis_overlay.gd")
const MIN_GAP:=4600.
const PER_TRADE:=4
const JOBS:=["clerk","baker","loader","courier"]
const WORK_KINDS:=["shop","tavern","barn","workshop","sx_hangar","farmhouse"]

static func enabled(model)->bool:
 var pack=model.get("world_pack")
 return pack!=null and Layout.has_frontage(pack.layout_id)

static func build(game)->Dictionary:
 var model=game.level.model
 var chosen:Dictionary={}
 var occupied:Dictionary={}
 var points:=PackedVector2Array()
 var trade_points:Dictionary={}
 for row:Dictionary in model.world_pack.guard_plots:
  var post:Dictionary=game.building_portals.at(row.id)
  if not C.accepts("guard",post):continue
  if occupied.has(post.province) or _too_close(post.approach,points):continue
  _install(chosen,occupied,points,post,"guard")
 var pools:Dictionary={}
 for job in JOBS:trade_points[job]=PackedVector2Array();pools[job]=[]
 for p:Dictionary in game.building_portals.query(WORK_KINDS,WORK_KINDS):
  if p.province=="frontier" or not model.bases.has(p.province):continue
  if not Vector2(p.approach).is_finite() or p.building.get("destroyed",false):continue
  for job:String in JOBS:
   if not C.accepts(job,p):continue
   var preferred:bool=p.kind==({"clerk":"shop","baker":"tavern","loader":"barn","courier":"shop"}[job])
   var role_weight:=0. if preferred else 1250.
   pools[job].append({"p":p,"rank":float(posmod(hash([model.world_seed,p.id,job]),1000))+role_weight})
 for turn in PER_TRADE:
  for job:String in JOBS:
   var best:Dictionary={}
   var score:=-INF
   for entry:Dictionary in pools[job]:
    var p:Dictionary=entry.p
    if occupied.has(p.province) or _too_close(p.approach,points):continue
    var spacing:float=0.
    if not trade_points[job].is_empty():
     spacing=INF
     for other:Vector2 in trade_points[job]:spacing=minf(spacing,other.distance_to(p.approach))
    var first_cost:float=Vector2(p.approach).distance_to(Vector2.ONE*model.world_size()*.5)*.25 if turn==0 else 0.
    var candidate:float=spacing-entry.rank-first_cost
    if candidate>score or (is_equal_approx(candidate,score) and str(p.id)<str(best.get("id",""))):
     score=candidate;best=p
   if best.is_empty():continue
   _install(chosen,occupied,points,best,job)
   var positions:PackedVector2Array=trade_points[job];positions.append(best.approach);trade_points[job]=positions
 return chosen

static func _too_close(p:Vector2,others:PackedVector2Array)->bool:
 for other:Vector2 in others:
  if p.distance_squared_to(other)<MIN_GAP*MIN_GAP:return true
 return false

static func _install(chosen:Dictionary,occupied:Dictionary,points:PackedVector2Array,p:Dictionary,job:String)->void:
 chosen[p.id]=job
 occupied[p.province]=true
 points.append(p.approach)
