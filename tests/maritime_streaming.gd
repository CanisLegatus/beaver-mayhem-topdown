extends SceneTree
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
const MeshBed=preload("res://scripts/jobs/maritime/seabed.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var b:=MeshBed.new();root.add_child(b)
 b.update_origin(Vector2.ZERO)
 var fails:=0
 var seams:=0
 var centers:=0
 for en:Vector2 in [Vector2(95.9,95.9),Vector2(96.1,96.1),Vector2(191.99,191.99),Vector2(192.1,192.1),Vector2(199.2,192.1)]:
  b.update_origin(en)
  if b.last_update_builds>1 or b.tiles.size()>9:fails+=1
  if not b.tiles.has(Vector2i((en/96.).floor())):fails+=1
  centers+=1
  for i in 8:b.update_origin(en)
  if b.tiles.size()!=9:fails+=1
  var k:=Vector2i((en/96.).floor())
  var a:Array=b.tiles[k].mesh.surface_get_arrays(0)
  var e:Array=b.tiles[k+Vector2i(1,0)].mesh.surface_get_arrays(0)
  var n:Array=b.tiles[k+Vector2i(0,1)].mesh.surface_get_arrays(0)
  for i in 17:
   var pairs:Array=[[a,i*17+16,e,i*17],[a,16*17+i,n,i]]
   for p:Array in pairs:
    var j:int=p[1];var l:int=p[3]
    if absf(p[0][Mesh.ARRAY_VERTEX][j].y-p[2][Mesh.ARRAY_VERTEX][l].y)>.00001:fails+=1
    if not p[0][Mesh.ARRAY_NORMAL][j].is_equal_approx(p[2][Mesh.ARRAY_NORMAL][l]):fails+=1
    if not p[0][Mesh.ARRAY_COLOR][j].is_equal_approx(p[2][Mesh.ARRAY_COLOR][l]):fails+=1
    seams+=1
 print("MARITIME_STREAMING seams=",seams," centers=",centers," failures=",fails," initial_us=",b.initial_usec," warm_max_us=",b.warm_max_usec," warm_mean_us=",float(b.warm_total_usec)/maxi(1,b.warm_waves))
 b.queue_free();await process_frame
 quit(int(fails>0))
