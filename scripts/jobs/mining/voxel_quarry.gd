extends Node3D
## Bounded 3D scalar density samples with a material at every solid sample.
## Surface Nets reconstructs continuous smooth boundary geometry; collision
## uses exactly that mesh. Only touched chunks and seam neighbours rebuild.
const CELL:=.40
const CHUNK:=10
const DIM:=Vector3i(90,78,90)
const ORIGIN:=Vector3(-18.,-25.6,-32.)
const EXTRA_LAYERS:=50
const PRICES:=[0,1,2,3,999]
const NAMES:=["Воздух","Рыхлый слой","Глина","Гравий","Скальное основание"]
const COLORS:=[Color.TRANSPARENT,Color("#806d54"),Color("#805d49"),Color("#5e5c55"),Color("#50534e")]
const AXES:=[Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(0,0,1)]
const CORNERS:=[Vector3i(0,0,0),Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(1,1,0),Vector3i(0,0,1),Vector3i(1,0,1),Vector3i(0,1,1),Vector3i(1,1,1)]
const EDGES:=[[0,1],[2,3],[4,5],[6,7],[0,2],[1,3],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]]
const MAX_ENERGY:=5
const MAX_CELLS:=4
var occupancy:PackedByteArray
var field:PackedFloat32Array
var initial_solid:=0
var removed_total:=0
var stroke_count:=0
var generated_triangles:=0
var last_dirty_count:=0
var last_build_us:=0
var max_build_us:=0
var summed_build_us:=0
var initial_build_us:=0
var nodes:Dictionary={}
var counts:Dictionary={}
var revisions:Dictionary={}
var material:ShaderMaterial
var last_hit:Dictionary={}
var seed_value:=2000
## Quarry extends over 36 x 36 x 31.2m; floor/rim/foundation remain bounded.
func in_bounds(c:Vector3i)->bool:
 return c.x>=0 and c.y>=0 and c.z>=0 and c.x<DIM.x and c.y<DIM.y and c.z<DIM.z
func index(c:Vector3i)->int:return (c.y*DIM.z+c.z)*DIM.x+c.x
func chunk_of(c:Vector3i)->Vector3i:return Vector3i(c.x/CHUNK,c.y/CHUNK,c.z/CHUNK)
func cell_at(world:Vector3)->Vector3i:return Vector3i(((world-ORIGIN)/CELL).floor())
func center(c:Vector3i)->Vector3:return ORIGIN+(Vector3(c)+Vector3.ONE*.5)*CELL
func get_cell(c:Vector3i)->int:return int(occupancy[index(c)]) if in_bounds(c) else 0
func volume()->float:return removed_total*CELL*CELL*CELL
func solid_volume()->float:return (initial_solid-removed_total)*CELL*CELL*CELL

func _height(x:float,z:float)->float:
 # Starting scalar height interpolated over the whole quarry. The density
 # array remains truly three-dimensional; all subsequent cuts update it.
 if z>=-3.2:return 14.
 var rim:=16.+.38*sin(x*.48)+.33*cos(z*.41)
 var base:=14.-clampf((-z-3.2)/1.30,0.,6.)
 var broaden:=smoothstep(14.5,20.5,-z)
 base=lerpf(base,-3.5,smoothstep(14.8,23.5,-z))
 var width:=4.0+4.4*broaden
 var near_bench:=14.+2.1*smoothstep(4.0,9.0,-z)
 var bench:=lerpf(near_bench,11.4,broaden)
 var inner:=lerpf(base,bench,smoothstep(width-.12,width+.52,absf(x)))
 inner=lerpf(inner,near_bench,smoothstep(width+1.55,width+2.35,absf(x)))
 inner=lerpf(inner,rim,smoothstep(11.25,14.4,absf(x)))
 inner=lerpf(inner,rim,smoothstep(23.6,26.8,-z))
 return inner+.10*sin(x*1.4+z*.51)*smoothstep(4.0,12.,-z)

func setup()->void:
 var started:=Time.get_ticks_usec()
 occupancy.resize(DIM.x*DIM.y*DIM.z);occupancy.fill(0)
 field.resize(occupancy.size());field.fill(-1.)
 for z in DIM.z:
  for x in DIM.x:
   var p:=center(Vector3i(x,0,z))
   var cap:=_height(p.x,p.z)+EXTRA_LAYERS
   for y in range(mini(DIM.y,ceili(cap)+1)):
    var c:=Vector3i(x,y,z);var depth:=cap-y
    var sig:=clampf((cap-float(y)-.5)*1.5,-1.,1.)
    field[index(c)]=sig if absf(sig)>.0001 else -.001
    if sig<=0.:continue
    var m:=1 if depth<=3 else 2 if depth<=8 else 3
    if y<=1 or x<=1 or z<=1 or x>=DIM.x-2 or z>=DIM.z-2 or p.z>-.40:m=4
    elif y<6+EXTRA_LAYERS and (x*37+z*13+y*7)%11<4:m=3
    occupancy[index(c)]=m;initial_solid+=1
    var ch:=chunk_of(c);counts[ch]=int(counts.get(ch,0))+1
 material=ShaderMaterial.new()
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 uniform sampler2D dirt_detail : source_color, filter_linear_mipmap, repeat_enable;
 varying vec3 world_p;
 varying vec3 world_n;
 void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
 void fragment(){
  float broad=sin(world_p.x*4.2+sin(world_p.z*3.1))*sin(world_p.z*4.3+world_p.y*8.0);
  float small=.5+.5*sin(world_p.x*43.0+sin(world_p.z*29.0))*sin(world_p.y*37.0+sin(world_p.x*21.0))*sin(world_p.z*51.0+sin(world_p.y*19.0));
  float strata=0.5+0.5*sin(world_p.y*29.0+sin(world_p.x*4.0)*.8+sin(world_p.z*2.7));
  float vertical=1.0-abs(world_n.y);
  float texture_value=.86+.038*small+.085*broad+.15*strata*vertical;
  vec3 w=pow(abs(normalize(world_n)),vec3(4.0));w/=max(.001,w.x+w.y+w.z);
  float grain_tex=texture(dirt_detail,world_p.yz*1.35).r*w.x+texture(dirt_detail,world_p.xz*1.35).r*w.y+texture(dirt_detail,world_p.xy*1.35).r*w.z;
  ALBEDO=COLOR.rgb*texture_value*(.76+.56*grain_tex);ROUGHNESS=.94;
 }
 """
 material.shader=shader
 material.set_shader_parameter("dirt_detail",preload("res://assets/jobs/guard/supply/rear_yard_extensions_rear_concrete_color.png"))
 for z in range(ceili(float(DIM.z)/CHUNK)):
  for y in range(ceili(float(DIM.y)/CHUNK)):
   for x in range(ceili(float(DIM.x)/CHUNK)):
    var ch:=Vector3i(x,y,z)
    if _initial_surface_chunk(ch):_rebuild(ch)
 initial_build_us=Time.get_ticks_usec()-started

# Fully buried interior chunks have no rendered or physical surface.
# Only the outermost shallow rim and sign transitions are initialized.
# Once digging reaches a buried chunk, its changed seam neighbors rebuild.
func _initial_surface_chunk(ch:Vector3i)->bool:
 var count:int=counts.get(ch,0)
 var low:=ch*CHUNK
 var size:=Vector3i(mini(CHUNK,DIM.x-low.x),mini(CHUNK,DIM.y-low.y),mini(CHUNK,DIM.z-low.z))
 if count>0 and count<size.x*size.y*size.z:return true
 for axis:Vector3i in AXES:
  var next:=ch+axis;var l:=next*CHUNK
  if not in_bounds(l):
   if count>0 and low.y>=EXTRA_LAYERS:return true
   continue
  var next_size:=Vector3i(mini(CHUNK,DIM.x-l.x),mini(CHUNK,DIM.y-l.y),mini(CHUNK,DIM.z-l.z))
  var n:int=counts.get(next,0)
  if count==0 and n>0 or count>0 and n<next_size.x*next_size.y*next_size.z:return true
 # Negative finite exterior exists near the surface only, never on a
 # buried bottom or deep edge inaccessible through immutable side layers.
 return count>0 and low.y>=EXTRA_LAYERS and (low.x==0 or low.z==0)

func density(c:Vector3i)->float:
 return field[index(c)] if in_bounds(c) else -1.

func _surface_vertex(c:Vector3i)->Array:
 var values:=PackedFloat32Array();values.resize(8)
 var materials:=PackedInt32Array();materials.resize(8)
 var positive:=0;var tint:=Color(0,0,0,0)
 for i in 8:
  var q:Vector3i=c+CORNERS[i];var m:=get_cell(q)
  values[i]=density(q);materials[i]=m
  if values[i]>0.:
   positive+=1;tint+=COLORS[m]
 if positive==0 or positive==8:return []
 var mean:=Vector3.ZERO;var n:=0
 for edge:Array in EDGES:
  var a:int=edge[0];var b:int=edge[1]
  var va:=values[a];var vb:=values[b]
  if (va>0.)==(vb>0.):continue
  var t:=va/(va-vb)
  mean+=Vector3(CORNERS[a]).lerp(Vector3(CORNERS[b]),t);n+=1
 if n==0:return []
 mean/=float(n)
 # Negative gradient points out from the solid. Calculate it from the
 # trilinear scalar field at the actual averaged edge-intersection point.
 var g:=Vector3.ZERO
 for j in 8:
  var bit:Vector3i=CORNERS[j]
  var sx:=mean.x if bit.x else 1.-mean.x
  var sy:=mean.y if bit.y else 1.-mean.y
  var sz:=mean.z if bit.z else 1.-mean.z
  var d:=values[j]
  g.x+=d*(1. if bit.x else -1.)*sy*sz
  g.y+=d*sx*(1. if bit.y else -1.)*sz
  g.z+=d*sx*sy*(1. if bit.z else -1.)
 var normal:Vector3=-g.normalized() if g.length_squared()>.0001 else Vector3.UP
 tint/=float(positive);tint.a=1.
 return [ORIGIN+(Vector3(c)+Vector3.ONE*.5+mean)*CELL,normal,tint]

func _rebuild(ch:Vector3i)->void:
 var low:=ch*CHUNK
 if not in_bounds(low):return
 var high:=Vector3i(mini(low.x+CHUNK,DIM.x),mini(low.y+CHUNK,DIM.y),mini(low.z+CHUNK,DIM.z))
 # Both neighboring chunks independently evaluate exactly the same dual
 # vertex for an edge crossing. Each face belongs to one sample-edge owner.
 # Extend outside the finite lattice by one air layer at the low boundary.
 var start:=low
 for axis in 3:
  if low[axis]==0:start[axis]=-1
 var previous:Dictionary=nodes.get(ch,{})
 if not previous.is_empty():generated_triangles-=int(previous.triangles)
 var vertices:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var colors:=PackedColorArray()
 var indices:=PackedInt32Array()
 var cache:Dictionary={}
 for z in range(start.z,high.z):
  for y in range(start.y,high.y):
   for x in range(start.x,high.x):
    var p:=Vector3i(x,y,z);var solid:=get_cell(p)>0
    for d in 3:
     var step:Vector3i=AXES[d]
     if solid==(get_cell(p+step)>0):continue
     var u:Vector3i=AXES[(d+1)%3];var v:Vector3i=AXES[(d+2)%3]
     var quad:=[p-u-v,p-v,p,p-u]
     var ids:=PackedInt32Array()
     for corner:Vector3i in quad:
      if not cache.has(corner):
       var row:=_surface_vertex(corner)
       if row.is_empty():break
       cache[corner]=vertices.size()
       vertices.append(row[0]);normals.append(row[1]);colors.append(row[2])
      ids.append(int(cache[corner]))
     if ids.size()!=4:continue
     # Vertex winding is clockwise in Godot (backfaces remain collision).
     if solid:indices.append_array(PackedInt32Array([ids[0],ids[2],ids[1],ids[0],ids[3],ids[2]]))
     else:indices.append_array(PackedInt32Array([ids[0],ids[1],ids[2],ids[0],ids[2],ids[3]]))
 var tri:=indices.size()/3
 if previous.is_empty():
  if indices.is_empty():return
  var mesh_node:=MeshInstance3D.new();mesh_node.name="VoxelChunk_%d_%d_%d"%[ch.x,ch.y,ch.z]
  add_child(mesh_node)
  var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0;mesh_node.add_child(body)
  var shape:=CollisionShape3D.new();body.add_child(shape)
  previous={"mesh":mesh_node,"shape":shape,"triangles":0};nodes[ch]=previous
 var instance:MeshInstance3D=previous.mesh
 var collision:CollisionShape3D=previous.shape
 previous.triangles=tri;generated_triangles+=tri
 revisions[ch]=int(revisions.get(ch,0))+1
 if indices.is_empty():
  instance.mesh=null;collision.set_deferred("shape",null);return
 var a:=[];a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 mesh.surface_set_material(0,material)
 instance.mesh=mesh
 var concave:=mesh.create_trimesh_shape();concave.backface_collision=true
 collision.set_deferred("shape",concave)

func _exposed(c:Vector3i)->bool:
 for dir:Vector3i in AXES:
  if get_cell(c+dir)==0 or get_cell(c-dir)==0:return true
 return false
func _under_player(c:Vector3i,feet:Vector3)->bool:
 var p:=center(c)
 var dx:=absf(p.x-feet.x);var dz:=absf(p.z-feet.z)
 return dx<.48 and dz<.48 and p.y<feet.y+.12 and p.y>feet.y-.85

func dig(contact:Vector3,normal:Vector3,feet:Vector3,has_tool:bool,supported:bool)->Dictionary:
 if not has_tool or not supported:return {"count":0,"reason":"Нужна лопата и опора"}
 var cell:=cell_at(contact-normal*.23)
 if get_cell(cell)==0:cell=cell_at(contact-normal*.45)
 var hit:=get_cell(cell)
 if hit==0:return {"count":0,"reason":"Нет грунта"}
 if hit==4:return {"count":0,"reason":"Граница карьера / твёрдая порода"}
 # Contact budget gives a small connected scoop, not a magic sphere or a
 # whole tunnel. Exposed material resistance spends discrete work units.
 var candidates:Array[Vector3i]=[]
 for z in range(-1,2):
  for y in range(-1,2):
   for x in range(-1,2):
    var c:=cell+Vector3i(x,y,z)
    var delta:=center(c)-center(cell)
    var depth:=-delta.dot(normal)
    if depth<-.1 or depth>.41 or (delta+normal*depth).length()>.57:continue
    if not in_bounds(c) or get_cell(c) in [0,4] or _under_player(c,feet):continue
    candidates.append(c)
 candidates.sort_custom(func(a:Vector3i,b:Vector3i)->bool:
  return center(a).distance_squared_to(contact)<center(b).distance_squared_to(contact))
 var used:=0;var dug:Array[Vector3i]=[];var dirty:Dictionary={}
 for c:Vector3i in candidates:
  if dug.size()>=MAX_CELLS:break
  var m:=get_cell(c)
  if used+PRICES[m]>MAX_ENERGY or not _exposed(c):continue
  occupancy[index(c)]=0;field[index(c)]=-1.;used+=PRICES[m];dug.append(c)
  var key:=chunk_of(c);counts[key]=int(counts.get(key,0))-1;dirty[key]=true
  for az in range(-1,2):
   for ay in range(-1,2):
    for ax in range(-1,2):
     var around:=c+Vector3i(ax,ay,az)
     if in_bounds(around):dirty[chunk_of(around)]=true

 if dug.is_empty():return {"count":0,"reason":"Лопата не берёт этот участок"}
 var started:=Time.get_ticks_usec()
 for ch:Vector3i in dirty.keys():_rebuild(ch)
 last_build_us=Time.get_ticks_usec()-started
 max_build_us=maxi(max_build_us,last_build_us);summed_build_us+=last_build_us
 last_dirty_count=dirty.size();removed_total+=dug.size();stroke_count+=1
 last_hit={"count":dug.size(),"cells":dug,"volume":dug.size()*CELL*CELL*CELL,"work":used,"material":hit,"chunks":last_dirty_count,"reason":""}
 return last_hit
