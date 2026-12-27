extends RefCounted
## Compact PBR texture overrides on authored batched geometry. World-space
## triplanar scale is calibrated to individual brick size, not wall size.
const BASE:="res://assets/jobs/port_hub/materials/"
const TILE_M:={"brick":1.55,"stone":2.40,"copper":1.82,"walnut":.94,"plank":1.21}
static var _cache:Dictionary={}
static func wrap(node:Node3D,basement:=false,exterior:=false)->void:
 for mesh:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
  for i in mesh.mesh.get_surface_count():
   var source:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
   if source==null:continue
   var tag:=source.resource_name.to_lower()
   var kind:=""
   if "brick" in tag or "masonry" in tag:kind="brick"
   elif "sandstone" in tag or "limestone" in tag or (basement and "plaster" in tag):kind="stone"
   elif "copper" in tag:kind="copper"
   elif "driftwood" in tag or "dock timber" in tag:kind="plank"
   elif "walnut" in tag:kind="walnut"
   elif "plaster" in tag:kind="stone"
   if kind.is_empty():continue
   var id:=[kind,basement,exterior,tag]
   if not _cache.has(id):
    var m:=source.duplicate() as StandardMaterial3D
    m.albedo_texture=load(BASE+kind+".webp")
    m.albedo_color=Color("#3a5550") if basement and kind=="stone" else Color.WHITE
    if not exterior and "plaster" in tag:m.albedo_color=Color("#d0bea6") if not basement else Color("#385957")
    m.normal_enabled=true;m.normal_texture=load(BASE+kind+"-normal.png");m.normal_scale=.60
    m.roughness_texture=load(BASE+kind+"-rough.png");m.roughness=1.;m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    m.uv1_scale=Vector3.ONE/float(TILE_M[kind]);m.uv1_triplanar=true;m.uv1_world_triplanar=true
    _cache[id]=m
   mesh.set_surface_override_material(i,_cache[id])
