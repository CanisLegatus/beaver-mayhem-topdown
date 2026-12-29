extends SceneTree
# Deliberate distance ties and newly obstructed centers keep legacy ordering.
class Fixture extends "res://scripts/world/world_runtime.gd":
 var occupied:Dictionary={}
 func blocked(pos:Vector2,_padding=18.0,_ignored=Rect2())->bool:
  return occupied.has(pos)

func _initialize():run.call_deferred()

func legacy_position(level,pos:Vector2)->Vector2:
 var cell=Vector2i(pos/800)
 if not level.loaded.has(cell):return pos
 var chunk=level.loaded[cell];var base=Vector2(cell)*800;var raster=Vector2i((pos-base)/40)
 if chunk.reachable.has(raster) and not level.blocked(pos,17):return pos
 var candidates=[]
 for index in chunk.reachable:candidates.append(base+Vector2(index)*40+Vector2(20,20))
 candidates.sort_custom(func(a,b):return a.distance_squared_to(pos)<b.distance_squared_to(pos))
 for point in candidates:
  if not level.blocked(point,17):return point
 return pos

func run():
 var fixture=Fixture.new()
 var rng=RandomNumberGenerator.new();rng.seed=28030
 var equal:=0;var total:=0
 # Legacy truncation is deliberate, including positions in the negative coastal
 # row. Test dense, sparse and empty rasters; dynamic solids change in place.
 for cell in [Vector2i.ZERO,Vector2i(128,-1),Vector2i(255,255)]:
  var base=Vector2(cell)*800.
  for count in [0,19,83,400]:
   var reachable:Dictionary={}
   var all_cells:Array[Vector2i]=[]
   for y in 20:
    for x in 20:all_cells.append(Vector2i(x,y))
   for i in count:
    var j=rng.randi_range(0,all_cells.size()-1)
    reachable[all_cells[j]]=true
    all_cells.remove_at(j)
   fixture.loaded={cell:{"reachable":reachable}}
   for i in 96:
    var offset:=Vector2(rng.randf_range(0.,799.99),rng.randf_range(0.,799.99))
    if i%3==0:offset=offset.snapped(Vector2(40.,40.)) # exact bisectors
    if i%5==0:offset.x=offset.snapped(Vector2(40.,40.)).x+0.001 # round-off neighborhood
    if cell.y<0:offset.y*=-1.0 # intentionally exercise old truncation at coast
    var p=base+offset
    fixture.occupied.clear()
    if i%2==0:
     fixture.occupied[p]=true
     var r=Vector2i(offset/40.)
     for d in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
      fixture.occupied[base+Vector2(r+d)*40.+Vector2(20.,20.)]=true
    if i==95:
     for index in reachable:fixture.occupied[base+Vector2(index)*40.+Vector2(20.,20.)]=true
    var before=legacy_position(fixture,p)
    var after=fixture.civilian_position(p)
    total+=1
    if before==after:equal+=1
    else:printerr("Resident fallback mismatch: ",p," expected ",before," got ",after)
 fixture.free()
 print("R28_RESIDENT_RASTER_PARITY ",equal,"/",total)
 quit(0 if equal==total else 1)
