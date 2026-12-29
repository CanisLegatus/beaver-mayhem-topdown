extends Node3D
## Bounded 3D scalar density samples with a material at every solid sample.
## Surface Nets reconstructs continuous smooth boundary geometry; collision
## uses exactly that mesh. Only touched chunks and seam neighbours rebuild.
# Lease volume has 100 m³ of work. The last surface-net sample is a
# half-cell of accounting precision (0.032 m³); keep collision on its
# authored grid so older tunnel routes and seam physics remain identical.
const SHIFT_CELLS:=1563
const SHIFT_M3:=100.0
const CELL:=.40
const EXCAVATOR_CELLS:=26
const EXCAVATOR_WORK:=68
const DRILL_CELLS:=12
const DRILL_WORK:=36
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
# Parsed surface vertices are a pure function of their eight scalar/material
# samples (including ore tint). Digs change a handful of samples, even if a
# seam requires four complete collision meshes to be replaced. Retain one
# packed copy per surfaced lattice cell, shared across seam owners; never
# allocate a full-volume cache, and recycle slots released by cuts.
var surface_slots:Dictionary[Vector3i,int]={}
var surface_points:=PackedVector3Array()
var surface_normals:=PackedVector3Array()
var surface_colors:=PackedColorArray()
var spare_slots:Array[int]=[]
var material:ShaderMaterial
var last_hit:Dictionary={}
var seed_value:=2000
var landscape:=0
var legacy_fixture:=false
var ore:Dictionary={}
var deposits:Array[Dictionary]=[]
var ore_initial:=0
var ore_removed:=0

func remaining_volume()->float:return maxf(0.,SHIFT_M3-volume())

func _generate_ore()->void:
 # Distinct bounded clusters, hidden at least one layer under actual rock.
 # Picks run once before play and are not changed by aiming, scanning or digging.
 _clear_surface_cache()
 ore.clear();deposits.clear();ore_initial=0;ore_removed=0
 var rng:=RandomNumberGenerator.new()
 rng.seed=hash(["digger/ore/v1",seed_value])
 var anchors:Array[Vector2]=[
  Vector2(-1.9,-4.8),Vector2(1.7,-6.8),Vector2(-3.1,-9.6),
  Vector2(3.0,-11.6),Vector2(-2.9,-14.5),Vector2(3.4,-16.0),
  Vector2(-3.0,-19.5),Vector2(2.2,-22.2),Vector2(-4.9,-24.),
  Vector2(6.1,-26.)]
 # One guaranteed shallow *deposit*, never a guaranteed hit or payout.
 for i in rng.randi_range(5,8):
  var row:=i if i<2 else mini(anchors.size()-1,i+rng.randi_range(0,1))
  var at:=anchors[row]+Vector2(rng.randf_range(-.37,.37),rng.randf_range(-.42,.42))
  var cx:=cell_at(Vector3(at.x,0.,at.y))
  var sy:=-1
  for y in range(DIM.y-2,2,-1):
   if get_cell(Vector3i(cx.x,y,cx.z)) in [1,2,3]:
    sy=y;break
  if sy<0:continue
  var bone:=Vector3i(cx.x,sy-(2 if i==0 else rng.randi_range(2,5)),cx.z)
  var body:Array[Vector3i]=[]
  var radius:=rng.randf_range(1.5,2.25)
  var phase:=rng.randf_range(0.,TAU)
  for z in range(-2,3):
   for y in range(-1,2):
    for x in range(-2,3):
     var c:=bone+Vector3i(x,y,z)
     if not get_cell(c) in [1,2,3] or ore.has(c) or _exposed(c):continue
     if Vector3(x,float(y)*1.32,z).length()>radius+.24*cos(x*2.7+z*2.8+phase):continue
     var mass:=rng.randi_range(2,5) if i<2 else rng.randi_range(3,8)
     ore[c]=mass;ore_initial+=mass;body.append(c)
  if not body.is_empty():deposits.append({"seed_at":center(bone),"cells":body})

func radar_scan(source:Vector3,forward:Vector3,range_m:=13.)->Dictionary:
 # Game search instrument: attenuate by distance, bearing and overburden;
 # return the strongest blob only, quantized so it is not a GPS wallhack.
 var heading:=Vector3(forward.x,0.,forward.z).normalized()
 var best:Dictionary={}
 var strength:=0.
 for deposit:Dictionary in deposits:
  var sum:=Vector3.ZERO;var n:=0;var mass:=0
  for c:Vector3i in deposit.cells:
   if not ore.has(c):continue
   n+=1;sum+=center(c);mass+=int(ore[c])
  if n==0:continue
  var delta:=sum/float(n)-source
  var distance:=delta.length()
  if distance>range_m:continue
  var horizontal:=Vector3(delta.x,0.,delta.z)
  var aim:=1. if horizontal.length()<.40 else heading.dot(horizontal.normalized())
  if aim<.64:continue
  var score:=float(mass)*pow(aim,4.)/pow(maxf(2.,distance),1.6)
  if score<=strength:continue
  strength=score
  var bearing:=atan2(heading.cross(horizontal.normalized()).y,aim)
  best={"range":maxi(2,2*roundi(distance*.5)),"depth":maxi(0,roundi(-delta.y)),
   "sector":-1 if bearing>.26 else 1 if bearing<-.26 else 0,
   "bars":clampi(5-ceili(distance/3.5),1,4)}
 return best

## Quarry extends over 36 x 36 x 31.2m; floor/rim/foundation remain bounded.
func in_bounds(c:Vector3i)->bool:
 return c.x>=0 and c.y>=0 and c.z>=0 and c.x<DIM.x and c.y<DIM.y and c.z<DIM.z
func index(c:Vector3i)->int:return (c.y*DIM.z+c.z)*DIM.x+c.x
func chunk_of(c:Vector3i)->Vector3i:return Vector3i(c.x/CHUNK,c.y/CHUNK,c.z/CHUNK)
func cell_at(world:Vector3)->Vector3i:return Vector3i(((world-ORIGIN)/CELL).floor())
func center(c:Vector3i)->Vector3:return ORIGIN+(Vector3(c)+Vector3.ONE*.5)*CELL
func get_cell(c:Vector3i)->int:return int(occupancy[index(c)]) if in_bounds(c) else 0
func volume()->float:return minf(SHIFT_M3,removed_total*CELL*CELL*CELL)
func solid_volume()->float:return (initial_solid-removed_total)*CELL*CELL*CELL

func _height(x:float,z:float)->float:
 # Lease is an untouched, full body of soil. The entrance and hut apron
 # remain level; only the natural positive relief varies with the lease seed.
 if legacy_fixture:return _legacy_height(x,z)
 if z>=-3.2:return 14.
 var envelope:=smoothstep(3.2,8.5,-z)
 var edge:=1.-smoothstep(14.5,17.4,absf(x))
 var phase:=float(posmod(seed_value,997))*.037
 var rough:=.11*sin(x*.52+phase)*cos(z*.41-phase)
 if landscape==0:return 14.+envelope*rough
 # The broad central route has gradual grades, not a pre-excavated ramp.
 if landscape==1:
  var hills:=1.55*(1.+sin(x*.23+phase)*cos(z*.21-phase))
  return 14.+envelope*edge*(hills+rough)
 var cx:=3.7*sin(phase);var cz:=-16.0+2.6*cos(phase)
 var mound:=7.4*exp(-Vector2((x-cx)/6.7,(z-cz)/9.3).length_squared())
 var shoulder:=1.4*exp(-Vector2((x+5.)/6.,(z+25.)/4.7).length_squared())
 return 14.+envelope*edge*(mound+shoulder+rough)

func _legacy_height(x:float,z:float)->float:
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

func setup(seed_:int=2000,legacy_qa:=false)->void:
 seed_value=seed_;landscape=posmod(seed_,3);legacy_fixture=legacy_qa
 var started:=Time.get_ticks_usec()
 occupancy.resize(DIM.x*DIM.y*DIM.z);occupancy.fill(0)
 field.resize(occupancy.size());field.fill(-1.)
 for z in DIM.z:
  for x in DIM.x:
   var p:=center(Vector3i(x,0,z))
   var cap:=_height(p.x,p.z)+EXTRA_LAYERS
   var end_y:=mini(DIM.y,ceili(cap)+1)
   var edge:=x<=1 or z<=1 or x>=DIM.x-2 or z>=DIM.z-2 or p.z>-.40
   var sample:=z*DIM.x+x
   # Count each contiguous chunk column once. The sample order,
   # float32 values, boundary materials and mass ledger are unchanged.
   for cy in range((end_y+CHUNK-1)/CHUNK):
    var solid_here:=0
    for y in range(cy*CHUNK,mini(end_y,(cy+1)*CHUNK)):
     var depth:=cap-y
     var sig:=clampf((cap-float(y)-.5)*1.5,-1.,1.)
     field[sample]=sig if absf(sig)>.0001 else -.001
     if sig>0.:
      var m:=1 if depth<=3 else 2 if depth<=8 else 3
      if y<=1 or edge:m=4
      elif y<6+EXTRA_LAYERS and (x*37+z*13+y*7)%11<4:m=3
      occupancy[sample]=m;solid_here+=1
     sample+=DIM.x*DIM.z
    if solid_here:
     var ch:=Vector3i(x/CHUNK,cy,z/CHUNK)
     counts[ch]=int(counts.get(ch,0))+solid_here
     initial_solid+=solid_here
 _generate_ore()
 material=ShaderMaterial.new()
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 uniform sampler2D dirt_detail : source_color, filter_linear_mipmap, repeat_enable;
 varying vec3 world_p;
 varying vec3 world_n;
 void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;world_n=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
 void fragment(){
  vec3 w=pow(abs(normalize(world_n)),vec3(3.0));w/=max(.001,w.x+w.y+w.z);
  float chip_x=texture(dirt_detail,world_p.yz*.82+vec2(.31,.17)).r;
  float chip_y=texture(dirt_detail,world_p.xz*.82).r;
  float chip_z=texture(dirt_detail,world_p.xy*.82+vec2(.19,.43)).r;
  float grain=dot(vec3(chip_x,chip_y,chip_z),w);
  vec2 swale=world_p.xz*.073;
  float deposit=texture(dirt_detail,swale+vec2(world_p.y*.17,world_p.y*.047)).r;
  float arc=world_p.y+deposit*.27+world_p.x*.051;
  float stratified=texture(dirt_detail,vec2(world_p.z*.108,arc*.91)).r;
  float clay=1.0-abs(world_n.y);
  float texture_value=.79+.24*grain+.13*deposit+.12*stratified*clay;
  ALBEDO=COLOR.rgb*texture_value;ROUGHNESS=.86+.12*grain;
 }
 """
 material.shader=shader
 material.set_shader_parameter("dirt_detail",preload("res://assets/road_dirt.png"))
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
 var positive:=0;var tint:=Color(0,0,0,0)
 for i in 8:
  var q:Vector3i=c+CORNERS[i]
  var m:=0
  if in_bounds(q):
   var sample:int=index(q)
   values[i]=field[sample];m=occupancy[sample]
  else:values[i]=-1.
  if values[i]>0.:
   positive+=1;tint+=COLORS[m].lerp(Color("#9e8554"),.27) if ore.has(q) else COLORS[m]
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

func _clear_surface_cache()->void:
 surface_slots.clear();surface_points.clear();surface_normals.clear();surface_colors.clear();spare_slots.clear()

func _surface_slot(c:Vector3i)->int:
 var slot:int=surface_slots.get(c,-1)
 if slot>=0:return slot
 var row:=_surface_vertex(c)
 if row.is_empty():return -1
 if spare_slots.is_empty():
  slot=surface_points.size()
  surface_points.append(row[0]);surface_normals.append(row[1]);surface_colors.append(row[2])
 else:
  slot=spare_slots.pop_back()
  surface_points[slot]=row[0];surface_normals[slot]=row[1];surface_colors[slot]=row[2]
 surface_slots[c]=slot
 return slot

func _invalidate_surface_sample(c:Vector3i)->void:
 # The sample is corner i of the dual cell c - CORNERS[i]. This includes
 # the one-cell exterior apron and both sides of any chunk boundary.
 for offset:Vector3i in CORNERS:
  var dual:=c-offset
  var slot:int=surface_slots.get(dual,-1)
  if slot>=0:
   surface_slots.erase(dual)
   spare_slots.append(slot)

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
 var cache:Dictionary[Vector3i,int]={}
 var quad:Array[Vector3i]=[Vector3i.ZERO,Vector3i.ZERO,Vector3i.ZERO,Vector3i.ZERO]
 var ids:=PackedInt32Array([0,0,0,0])
 # The hot scan is almost all non-crossing edges. Compute occupancy
 # from the same x-fast data directly, allocating vectors only on a
 # crossing. Explicit bounds match get_cell()'s finite exterior air.
 const Y_STRIDE:=DIM.x*DIM.z
 const Z_STRIDE:=DIM.x
 for z in range(start.z,high.z):
  for y in range(start.y,high.y):
   var row_start:int=y*Y_STRIDE+z*Z_STRIDE
   var yz:bool=y>=0 and z>=0
   var y_next:bool=y+1<DIM.y and z>=0
   var z_next:bool=y>=0 and z+1<DIM.z
   for x in range(start.x,high.x):
    var at:int=row_start+x
    var solid:bool=yz and x>=0 and occupancy[at]>0
    var px:bool=yz and x+1<DIM.x and occupancy[at+1]>0
    var py:bool=y_next and x>=0 and occupancy[at+Y_STRIDE]>0
    var pz:bool=z_next and x>=0 and occupancy[at+Z_STRIDE]>0
    if solid==px and solid==py and solid==pz:continue
    var p:=Vector3i(x,y,z)
    for d in 3:
     if (d==0 and solid==px) or (d==1 and solid==py) or (d==2 and solid==pz):continue
     var u:Vector3i=AXES[(d+1)%3];var v:Vector3i=AXES[(d+2)%3]
     quad[0]=p-u-v;quad[1]=p-v;quad[2]=p;quad[3]=p-u
     var complete:=true
     for i in 4:
      var corner:=quad[i]
      var id:int=cache.get(corner,-1)
      if id<0:
       var slot:=_surface_slot(corner)
       if slot<0:
        complete=false;break
       id=vertices.size();cache[corner]=id
       vertices.append(surface_points[slot]);normals.append(surface_normals[slot]);colors.append(surface_colors[slot])
      ids[i]=id
     if not complete:continue
     # Same clockwise indices, without one temporary packed array per quad.
     indices.append(ids[0]);indices.append(ids[2] if solid else ids[1]);indices.append(ids[1] if solid else ids[2])
     indices.append(ids[0]);indices.append(ids[3] if solid else ids[2]);indices.append(ids[2] if solid else ids[3])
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

func dig(contact:Vector3,normal:Vector3,feet:Vector3,has_tool:bool,supported:bool,machine:=false,drill_direction:=Vector3.ZERO)->Dictionary:
 if removed_total>=SHIFT_CELLS:return {"count":0,"reason":"Выработано 100 м³ по наряду."}
 if not has_tool or not supported:return {"count":0,"reason":"Нужен инструмент и опора"}
 var drill:=drill_direction.length_squared()>.01
 var inward:=drill_direction.normalized() if drill else -normal
 if drill and inward.dot(normal)>-.10:return {"count":0,"reason":"Направьте бур в грунт"}
 var cell:=cell_at(contact-normal*.23)
 if get_cell(cell)==0:cell=cell_at(contact-normal*.45)
 var hit:=get_cell(cell)
 if hit==0:return {"count":0,"reason":"Нет грунта"}
 if hit==4:return {"count":0,"reason":"Граница карьера / твёрдая порода"}
 # Contact budget gives a small connected scoop, not a magic sphere or a
 # whole tunnel. Exposed material resistance spends discrete work units.
 var candidates:Array[Vector3i]=[]
 var reach_cells:=3 if machine or drill else 1
 var bite_depth:=1.10 if machine else .96 if drill else .41
 var bite_radius:=.78 if machine else .42 if drill else .57
 for z in range(-reach_cells,reach_cells+1):
  for y in range(-reach_cells,reach_cells+1):
   for x in range(-reach_cells,reach_cells+1):
    var c:=cell+Vector3i(x,y,z)
    var delta:=center(c)-center(cell)
    var depth:=delta.dot(inward)
    if depth<-.10 or depth>bite_depth or (delta-inward*depth).length()>bite_radius:continue
    if not in_bounds(c) or get_cell(c) in [0,4] or (_under_player(c,feet) and not (drill and inward.y<-.80)):continue
    candidates.append(c)
 candidates.sort_custom(func(a:Vector3i,b:Vector3i)->bool:
  if drill:return (center(a)-center(cell)).dot(inward)<(center(b)-center(cell)).dot(inward) or (is_equal_approx((center(a)-center(cell)).dot(inward),(center(b)-center(cell)).dot(inward)) and center(a).distance_squared_to(contact)<center(b).distance_squared_to(contact))
  return center(a).distance_squared_to(contact)<center(b).distance_squared_to(contact))
 var volume_before:=volume()
 var used:=0;var dug:Array[Vector3i]=[];var dirty:Dictionary={}
 var valuable:=0;var used_cells:=mini(SHIFT_CELLS-removed_total,EXCAVATOR_CELLS if machine else DRILL_CELLS if drill else MAX_CELLS)
 var work_cap:=EXCAVATOR_WORK if machine else DRILL_WORK if drill else MAX_ENERGY
 for c:Vector3i in candidates:
  if dug.size()>=used_cells:break
  var m:=get_cell(c)
  if m==0 or used+PRICES[m]>work_cap or not _exposed(c):continue
  if ore.has(c):
   valuable+=int(ore[c]);ore.erase(c)
  occupancy[index(c)]=0;field[index(c)]=-1.;used+=PRICES[m];dug.append(c)
  _invalidate_surface_sample(c)
  var key:=chunk_of(c);counts[key]=int(counts.get(key,0))-1;dirty[key]=true
  for az in range(-1,2):
   for ay in range(-1,2):
    for ax in range(-1,2):
     var around:=c+Vector3i(ax,ay,az)
     if in_bounds(around):dirty[chunk_of(around)]=true

 if dug.is_empty():return {"count":0,"reason":"Инструмент не берёт этот участок"}
 var started:=Time.get_ticks_usec()
 for ch:Vector3i in dirty.keys():_rebuild(ch)
 last_build_us=Time.get_ticks_usec()-started
 max_build_us=maxi(max_build_us,last_build_us);summed_build_us+=last_build_us
 last_dirty_count=dirty.size();removed_total+=dug.size();stroke_count+=1
 ore_removed+=valuable
 last_hit={"ore":valuable,"count":dug.size(),"cells":dug,"volume":volume()-volume_before,"work":used,"material":hit,"chunks":last_dirty_count,"reason":""}
 return last_hit
