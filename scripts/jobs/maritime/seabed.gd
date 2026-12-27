extends Node3D
const Bed=preload("res://scripts/jobs/maritime/bathymetry.gd")
const N:=17
const STEP:=6.
const TILE:=STEP*(N-1)
var center:=Vector2i(99,99)
var tiles:Dictionary={}
var local_origin:=Vector2.ZERO
var built_count:=0
var last_update_builds:=0
var max_live_tiles:=0
var max_build_usec:=0
var total_build_usec:=0
var build_waves:=0
var warm_max_usec:=0
var warm_total_usec:=0
var warm_waves:=0
var initial_usec:=0
var material:StandardMaterial3D
var colors:Dictionary={"галька":Color("#756653"),"ил":Color("#4e605a"),"песок":Color("#898064")}
func update_origin(en:Vector2)->void:
 var began:=Time.get_ticks_usec()
 local_origin=en
 last_update_builds=0
 var tile:=Vector2i(floori(en.x/TILE),floori(en.y/TILE))
 var initial:=tiles.is_empty()
 if tile!=center:
  center=tile
  for k in tiles.keys():
   if abs(k.x-tile.x)>1 or abs(k.y-tile.y)>1:
    tiles[k].free();tiles.erase(k)
 # The center tile was already in our previous 3x3 under physical sailing.
 # Prioritise it and nearest edges; fill at most one new tile per update after
 # initial preload. At 4.4m/s a 96m tile gives ample time to finish the fringe.
 # No changes to authoritative bathymetry or exact mesh vertex depths.
 var missing:Array[Vector2i]=[]
 for z in range(-1,2):
  for x in range(-1,2):
   var k:=tile+Vector2i(x,z)
   if not tiles.has(k):missing.append(k)
 var tile_center:=Vector2.ONE*TILE*.5
 missing.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return (Vector2(a)*TILE+tile_center).distance_squared_to(en)<(Vector2(b)*TILE+tile_center).distance_squared_to(en))
 var budget:=9 if initial else 1
 for i in mini(budget,missing.size()):
  var k:=missing[i]
  tiles[k]=_new_tile(k);built_count+=1;last_update_builds+=1
 for k:Vector2i in tiles:
  var offset:=Vector2(k)*TILE-en
  tiles[k].position=Vector3(offset.x,0.,-offset.y)
 max_live_tiles=maxi(max_live_tiles,tiles.size())
 if last_update_builds>0:
  var spent:=Time.get_ticks_usec()-began
  max_build_usec=maxi(max_build_usec,spent);total_build_usec+=spent;build_waves+=1
  if initial:initial_usec=spent
  else:warm_max_usec=maxi(warm_max_usec,spent);warm_total_usec+=spent;warm_waves+=1

func _new_tile(k:Vector2i)->MeshInstance3D:
 if not is_instance_valid(material):
  material=StandardMaterial3D.new();material.vertex_color_use_as_albedo=true
  material.roughness=.97;material.cull_mode=BaseMaterial3D.CULL_DISABLED
 var points:=PackedVector3Array()
 var tints:=PackedColorArray()
 var normals:=PackedVector3Array()
 var indices:=PackedInt32Array()
 points.resize(N*N);normals.resize(N*N);tints.resize(N*N)
 var start:=Vector2(k)*TILE
 # One-ring height cache computes shared central differences across tile
 # boundaries using exact world lattice samples (361 versus 1445 evaluations).
 # Identical vertex depths; mesh normals match at all shared vertices.
 var wide:=N+2
 var heights:=PackedFloat64Array()
 heights.resize(wide*wide)
 for z in wide:
  for x in wide:
   heights[z*wide+x]=Bed.depth_at(start+Vector2(x-1,z-1)*STEP)
 for z in N:
  for x in N:
   var idx:=z*N+x
   var h:=(z+1)*wide+x+1
   var en:=start+Vector2(x,z)*STEP
   var depth:=heights[h]
   var dx:=(heights[h+1]-heights[h-1])/(2.*STEP)
   var dz:=(heights[h+wide]-heights[h-wide])/(2.*STEP)
   var kind:=Bed.bottom_type(en,Vector2(dx,dz).length())
   points[idx]=Vector3(x*STEP,-depth,-z*STEP)
   normals[idx]=Vector3(dx,1.,-dz).normalized()
   tints[idx]=Color(colors[kind]).darkened(minf(.65,maxf(0.,depth*.004)))
 for z in range(N-1):
  for x in range(N-1):
   var i:=z*N+x
   for j:int in [i,i+1,i+N+1,i,i+N+1,i+N]:indices.append(j)
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
 arrays[Mesh.ARRAY_VERTEX]=points;arrays[Mesh.ARRAY_NORMAL]=normals
 arrays[Mesh.ARRAY_COLOR]=tints;arrays[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
 mesh.surface_set_material(0,material)
 var tile:=MeshInstance3D.new();tile.mesh=mesh;tile.name="Bathymetry_%d_%d"%[k.x,k.y]
 add_child(tile);return tile
