extends RefCounted
## Physical background architecture only: project-shared exterior PBR
## maps, exact near apartment window/footprint contract and daylight glass.
const ROOT:="res://assets/jobs/guard/r13/"
static var cache:Dictionary={}

static func _scope(label:String)->bool:
 var l:=label.to_lower()
 for name:String in ["apartment residence","street backdrop","northern continuation","district ·","skyline ·","southern residential street","distant industrial block","west garage and service lane","east workshop and service lane","batched distant"]:
  if l.contains(name):return true
 return false

static func _profile(name:String)->String:
 var s:=name.to_lower()
 if s.contains("brick") or s.contains("painted masonry"):return "brick"
 if s.contains("ochre mineral"):return "ochre"
 if s.contains("cool mineral"):return "plaster"
 if s.contains("cast stone") or s.contains("sill stone") or s.contains("aged pale lintel"):return "plaster"
 if s.contains("standing seam zinc"):return "roof"
 if s.contains("urban blue-grey glazing") or s.contains("warehouse glazing") or s.contains("uneven glazing"):return "glass"
 if s.contains("urban glazing recess"):return "recess"
 return ""

static func apply(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var label:=String(mesh.name)
  if mesh.mesh==null or mesh.has_meta("urban_r13") or not _scope(label):continue
  # The actual shade/lit pane schedule belongs to GuardNeighborhoodLights,
  # not daytime material override code. Never alter its vertex programs.
  if label.ends_with(" · windowlit"):continue
  var near:=label.to_lower().contains("apartment residence")
  for i in mesh.mesh.get_surface_count():
   var original:=mesh.get_active_material(i) as StandardMaterial3D
   if original==null:continue
   var name:=original.resource_name
   var profile:=_profile(name)
   if profile.is_empty():continue
   var key:=name+str(int(near))
   if not cache.has(key):
    var m:=original.duplicate() as StandardMaterial3D
    m.resource_name=name
    if profile=="glass" or profile=="recess":
     # Real window recess remains dark; glazing is neutral cool daylight
     # glass, with physical dielectric specular rather than yellow panel.
     m.albedo_color=Color("#344f60") if profile=="glass" else Color("#202b30")
     if name.to_lower().contains("dusty") or name.to_lower().contains("uneven"):m.albedo_color=Color("#697c80")
     m.albedo_texture=null
     m.roughness=.29 if profile=="glass" else .62
     m.metallic=0.;m.metallic_specular=.62
     m.emission_enabled=false;m.emission_energy_multiplier=0.
    else:
     m.albedo_texture=load(ROOT+profile+"_albedo.jpg") as Texture2D
     m.normal_enabled=true
     m.normal_texture=load(ROOT+profile+"_normal.png") as Texture2D
     m.roughness_texture=load(ROOT+profile+"_rough.png") as Texture2D
     m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
     m.roughness=1.
     m.normal_scale=.62 if profile=="brick" else .45
     m.albedo_color=Color.WHITE
     var n:=name.to_lower()
     if n.contains("muted red painted"):m.albedo_color=Color("#c5a998")
     elif n.contains("sill stone"):m.albedo_color=Color("#adaaa0")
     elif n.contains("cast stone") or n.contains("pale lintel"):m.albedo_color=Color("#e2d5b9")
     elif profile=="roof":m.metallic=.22
     # Near GLB brick UV authors at 0.48 m/tile. Original district/backdrops
     # are at 1.50 m/tile; scale them to actual two-brick 0.48 m material.
     if profile=="brick" and not near:m.uv1_scale=Vector3(3.125,3.125,3.125)
     m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    cache[key]=m
   mesh.set_surface_override_material(i,cache[key])
  mesh.set_meta("urban_r13",true)

static func mount_near(parent:Node3D,id:int,at:Vector3,scale_:Vector3,yaw:float)->Node3D:
 var file:="street-tenement-r13-a.glb" if id==0 else "street-tenement-r13-b.glb"
 var model:=load(ROOT+file) as PackedScene
 if not model:return null
 var n:=model.instantiate() as Node3D
 # Existing GuardWalk recognizes Craft_ roots, same collision bounds and
 # positions. Night pane local anchor uses the unchanged 36-window grid.
 n.name="Craft_street_tenement_R13_"+str(id)
 n.position=at;n.scale=scale_;n.rotation.y=yaw
 parent.add_child(n)
 apply(n)
 return n
