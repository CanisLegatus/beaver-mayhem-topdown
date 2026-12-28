extends RefCounted
## Distinct solid panes share a single schedule shader. No OmniLights, per-window
## nodes or shadow maps. Clock/visibility uniforms refresh six times per simulated
## minute, only as the active watch advances. Windows are not powered by the shed.
const Glass=preload("res://scripts/jobs/guard_neighborhood_lights.gdshader")
var materials:Array[ShaderMaterial]=[]
var windows:Array[Color]=[]
var last_f:= -1.
var last_brightness:= -1.

static func _settings(id:int)->Color:
 var random:=RandomNumberGenerator.new()
 random.seed=hash(["guard-residential-occupancy-v1",id])
 return Color(random.randf(),random.randf(),random.randf(),random.randf())

static func _material(is_near:bool,base:Color)->ShaderMaterial:
 var m:=ShaderMaterial.new()
 m.shader=Glass
 m.set_shader_parameter("near_glass",is_near)
 m.set_shader_parameter("glass_color",base)
 return m

func attach_tenement(house:Node3D,id:int)->void:
 if not is_instance_valid(house):return
 var pane:=QuadMesh.new()
 # Inside the real cream surround; behind the crossbar/mullion/balcony, on
 # the front surface of the source glazing (2.1528 in the actual mesh).
 pane.size=Vector2(.791,1.030)
 var batch:=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=true
 batch.mesh=pane
 batch.instance_count=36
 var m:=_material(true,Color("#4c4841"))
 var centers:=PackedVector3Array()
 for row:int in 4:
  for col:int in 9:
   var i:int=row*9+col
   var parameters:=_settings(100000+id*36+i)
   windows.append(parameters)
   batch.set_instance_custom_data(i,parameters)
   var center:=Vector3((col-4)*1.48-.04,1.21+row*1.76,2.1555)
   centers.append(center)
   batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,center))
 var glow:=MultiMeshInstance3D.new()
 glow.name="OccupiedWindowPanes"
 glow.multimesh=batch
 # Authoritative local aperture sockets, useful for geometry QA on the
 # headless renderer where GPU MultiMesh transform readback returns zero.
 glow.set_meta("pane_centers",centers)
 glow.material_override=m
 glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 house.add_child(glow)
 materials.append(m)

static func _root(parents:PackedInt32Array,id:int)->int:
 while parents[id]!=id:id=parents[id]
 return id

func attach_district(district:Node3D)->void:
 # Imported district panes are material-batched. Encode the schedule by
 # connected glazing component, not triangle or fragment. UV seams are joined
 # by exact packed vertex position, so a sash never lights half a triangle.
 for pane:MeshInstance3D in district.find_children("*","MeshInstance3D",true,false):
  if not String(pane.name).ends_with(" · windowlit"):continue
  if pane.mesh.get_surface_count()!=1:continue
  var original:=pane.get_active_material(0) as StandardMaterial3D
  if not original:continue
  var arrays:=pane.mesh.surface_get_arrays(0)
  var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
  if vertices.is_empty() or indices.size()<3:continue
  var parents:=PackedInt32Array()
  parents.resize(vertices.size())
  var found:Dictionary={}
  for i:int in vertices.size():
   parents[i]=int(found.get(vertices[i],i))
   if parents[i]==i:found[vertices[i]]=i
  for i:int in range(0,indices.size(),3):
   var a:=_root(parents,indices[i])
   var b:=_root(parents,indices[i+1])
   var c:=_root(parents,indices[i+2])
   parents[b]=a
   parents[c]=a
  var colors:=PackedColorArray()
  colors.resize(vertices.size())
  var cached:Dictionary={}
  for i:int in vertices.size():
   var first:=_root(parents,i)
   if not cached.has(first):
    var schedule:=_settings(hash([String(pane.name),vertices[first]]))
    windows.append(schedule)
    cached[first]=schedule
   colors[i]=cached[first]
  arrays[Mesh.ARRAY_COLOR]=colors
  var mesh:=ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  pane.mesh=mesh
  var m:=_material(false,Color("#526873")) # daylight glazing, never amber emission
  pane.material_override=m
  materials.append(m)

func observe(fraction:float,daylight:float)->void:
 var f:=clampf(fraction,0.,1.)
 var darkness:=1.-clampf(daylight,0.,1.)
 if absf(f-last_f)<.00021 and absf(darkness-last_brightness)<.004:return
 last_f=f;last_brightness=darkness
 for m:ShaderMaterial in materials:
  m.set_shader_parameter("time_minutes",f*780.)
  m.set_shader_parameter("night_visibility",darkness)

static func is_occupied(parameters:Color,minutes:float)->bool:
 var start:=66.+92.*parameters.r
 var bed:=173.+273.*parameters.g*parameters.g
 var waking:=335.+145.*parameters.b
 return (minutes>=start+2. and minutes<bed+1.5) or (parameters.a>=.972 and minutes>=waking+1. and minutes<waking+12.5)
