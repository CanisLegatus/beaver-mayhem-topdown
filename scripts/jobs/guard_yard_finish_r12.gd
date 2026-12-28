extends RefCounted
## Visual-only yard finish. Generated material scans are applied to the
## existing imported meshes; fixed branching leaf cards are world-oriented
## and culled by region, not camera billboards or physics obstacles.
const DIR:="res://assets/jobs/guard/r12/"
static var materials:Dictionary={}
static var foliage_material:StandardMaterial3D

static func profile(name:String)->String:
 var s:=name.to_lower()
 if s.contains("asphalt"):return "asphalt"
 if s.contains("utility concrete") or s.contains("stained plinth") or s.contains("compact gravel"):return "concrete"
 if s.contains("teal") or s.contains("slate-blue enamel"):return "teal"
 if s.contains("forest green") or s.contains("service olive"):return "green"
 if s.contains("oxide red powdercoat") or s.contains("oxidized steel"):return "red"
 if s.contains("standing seam zinc"):return "teal"
 return ""

static func apply(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null or mesh.has_meta("yard_r12_art"):continue
  for i in mesh.mesh.get_surface_count():
   var original:=mesh.get_active_material(i) as StandardMaterial3D
   if original==null:continue
   var name:=original.resource_name
   var key:=profile(name)
   if key.is_empty():continue
   var cache_key:=name
   if not materials.has(cache_key):
    var m:=original.duplicate() as StandardMaterial3D
    m.resource_name=name
    m.albedo_texture=load(DIR+key+"_albedo.jpg") as Texture2D
    m.normal_enabled=true
    m.normal_texture=load(DIR+key+"_normal.png") as Texture2D
    m.normal_scale=.57 if key in ["concrete","asphalt"] else .43
    m.roughness_texture=load(DIR+key+"_rough.png") as Texture2D
    m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
    m.roughness=1.
    m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    # Texture is a real 0.9–2.1 m material scan using existing metre UV.
    # Preserve material distinction without flattening the imported geometry.
    m.albedo_color=Color.WHITE
    if name.to_lower().contains("stained plinth"):
     m.albedo_color=Color("#b7b2a1")
    elif name.to_lower().contains("compact gravel"):
     m.albedo_color=Color("#a69d86")
    elif name.to_lower().contains("deep faded teal"):
     m.albedo_color=Color("#c1d9d4")
    elif name.to_lower().contains("standing seam"):
     m.albedo_color=Color("#a3a8b1")
    elif name.to_lower().contains("oxidized steel"):
     m.albedo_color=Color("#c8b095")
    materials[cache_key]=m
   mesh.set_surface_override_material(i,materials[cache_key])
  mesh.set_meta("yard_r12_art",true)

static func _foliage()->StandardMaterial3D:
 if is_instance_valid(foliage_material):return foliage_material
 var m:=StandardMaterial3D.new()
 m.resource_name="R12 fixed world foliage atlas"
 m.albedo_texture=load(DIR+"foliage_atlas.png") as Texture2D
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 m.alpha_scissor_threshold=.52
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 m.roughness=.91
 m.metallic=0.
 m.vertex_color_use_as_albedo=true
 foliage_material=m
 return m

static func _hide_old_leaves(root:Node)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var n:=String(mesh.name).to_lower()
  if n.ends_with("leaves") or n.ends_with("leaf2") or n.ends_with("leaf3") or n.ends_with("flower") or n.ends_with("yellowflower") or n.begins_with("batched distant desaturated tree"):
   mesh.hide()

static func _card(st:SurfaceTool,at:Vector3,w:float,h:float,heading:float,tilt:float,tile:int,tint:Color)->void:
 var basis:=Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt)
 var x:=basis.x*w*.5
 var y:=basis.y*h*.5
 var verts:=[at-x-y,at+x-y,at+x+y,at-x+y]
 var tx:=float(tile%2)*.5
 var ty:=float(tile/2)*.5
 # Retain transparent 10px gutter in the real alpha atlas, never sample
 # adjacent quadrants. Leaves are static, with several 3D orientations.
 var u0:=tx+.012
 var v0:=ty+.012
 var u1:=tx+.488
 var v1:=ty+.488
 var uv:=[Vector2(u0,v1),Vector2(u1,v1),Vector2(u1,v0),Vector2(u0,v0)]
 for i:int in [0,1,2,0,2,3]:
  st.set_uv(uv[i]);st.set_normal(basis.z);st.set_color(tint);st.add_vertex(verts[i])

static func _tree(st:SurfaceTool,at:Vector3,h:float,rng:RandomNumberGenerator,detail:int)->void:
 # Existing actual trunk and branches retain their position. Leaf surfaces
 # lie at many branch ends, oriented in 3D; no camera-facing quad rows.
 for i in detail:
  var layer:=float(i%4)
  var angle:=float(i)*2.399+rng.randf_range(-.24,.24)
  var rad:=h*(.20-.019*layer)*rng.randf_range(.62,1.05)
  var yy:=at.y+h*(.47+.125*layer)+rng.randf_range(-.18,.24)
  var center:=Vector3(at.x+cos(angle)*rad,yy,at.z+sin(angle)*rad)
  var w:=h*rng.randf_range(.26,.37)
  var tint:=Color(rng.randf_range(.81,1.05),rng.randf_range(.93,1.05),rng.randf_range(.80,.98))
  _card(st,center,w,w*rng.randf_range(.78,1.08),angle+rng.randf_range(-.75,.75),rng.randf_range(-.66,.66),0 if i%4!=3 else 1,tint)

static func _shrub(st:SurfaceTool,at:Vector3,w:float,h:float,tile:int,rng:RandomNumberGenerator)->void:
 var yaw:=rng.randf_range(0.,TAU)
 for i in 3:
  var off:=Vector3(rng.randf_range(-.07,.07),h*.48,rng.randf_range(-.07,.07))
  _card(st,at+off,w*rng.randf_range(.92,1.06),h,yaw+float(i)*PI/3.,rng.randf_range(-.10,.10),tile,Color(rng.randf_range(.84,1.0),rng.randf_range(.87,1.0),rng.randf_range(.78,.97)))

static func _commit(root:Node3D,st:SurfaceTool,label:String,limit:=60.)->void:
 var mesh:=MeshInstance3D.new()
 mesh.name=label+" leaves" # existing walker excludes leaf geometry from collision.
 mesh.mesh=st.commit()
 mesh.material_override=_foliage()
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 mesh.visibility_range_end=limit
 mesh.visibility_range_end_margin=4.
 root.add_child(mesh)

static func front(root:Node3D)->void:
 apply(root);_hide_old_leaves(root)
 var rng:=RandomNumberGenerator.new();rng.seed=830245
 # Split east/west for coarse spatial culling, preserving one material per
 # side. All geometry lies in the same original exterior metre coordinates.
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-18.1,-14.5,-8.7]:_tree(st,Vector3(side*9.25,0,z),4.3,rng,43)
  for z:float in [-17.2,-25.5]:_tree(st,Vector3(side*15.0,0,z),4.1,rng,24)
  # Thick leafy margin, not random objects in the walking corridor.
  for i in 32:
   var z:=-18.3+float(i)*.36
   var x:=side*(9.48 if z< -15.48 else 8.27)
   _shrub(st,Vector3(x,0,z),rng.randf_range(.75,1.18),rng.randf_range(.56,1.0),1 if i%5!=0 else 3,rng)
   if z> -15.45:
    _shrub(st,Vector3(side*7.82,.02,z),rng.randf_range(.38,.62),rng.randf_range(.21,.45),2,rng)
  # Flowering low plants against the street fence, well clear of the live
  # staff gate aperture and concealed thief side path.
  for i in 13:
   var x:=side*(.35+float(i)*.53)
   if side>0 and x>4.22 and x<6.12:continue
   _shrub(st,Vector3(x,.015,-18.48),rng.randf_range(.48,.74),rng.randf_range(.25,.48),3 if i%4==0 else 2,rng)
  _commit(root,st,"R12 front perimeter "+str(side),40.)

static func rear(props:Node)->void:
 var ext:=props.rear_extensions as Node3D
 for node:Node in [props.court,props.court_detail_model,props.court_backdrop_model,ext]:
  if is_instance_valid(node):apply(node);_hide_old_leaves(node)
 if not is_instance_valid(ext) or ext.has_meta("r12_rear_foliage"):return
 ext.set_meta("r12_rear_foliage",true)
 # Rear extension imports in local coordinate frame offset by court -0.765.
 var rng:=RandomNumberGenerator.new();rng.seed=176449
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-1.,7.1]:_tree(st,Vector3(side*11.1,0.,z),5.0,rng,42)
  _tree(st,Vector3(side*14.,0.,-4.1),6.1,rng,26)
  # Organized verge outside the van lane and actual door/cabin approach.
  for i in 11:
   var z:=-5.0+float(i)*.65
   _shrub(st,Vector3(side*4.29,.0,z),.42,rng.randf_range(.20,.41),2,rng)
  for i in 11:
   var x:=side*(2.92+float(i)*.43)
   _shrub(st,Vector3(x,.0,6.42),rng.randf_range(.56,.82),rng.randf_range(.44,.82),3 if i%3==0 else 1,rng)
  for i in 8:
   var z:=-2.95+float(i)*.45
   _shrub(st,Vector3(side*2.85,.02,z),.32,rng.randf_range(.18,.30),2,rng)
  _commit(ext,st,"R12 rear planted border "+str(side),35.)
 # Distant court backdrop trees are small but no polygon clumps remain.
 var b:=props.court_backdrop_model as Node3D
 if is_instance_valid(b):
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for x:float in [-10.,-5.,1.,7.,13.,20.]:_tree(st,Vector3(x,0.,22.),4.5,rng,19)
  _commit(b,st,"R12 backdrop canopy",65.)

static func district(root:Node3D)->void:
 apply(root);_hide_old_leaves(root)
 var rng:=RandomNumberGenerator.new();rng.seed=1860
 for side:int in [-1,1]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for z:float in [-22.,-7.,8.,23.,37.]:_tree(st,Vector3(side*29.7,0.,z),5.2,rng,16)
  for x:float in [19.,35.]:_tree(st,Vector3(side*x,0.,-24.5),4.4,rng,16)
  if side<0:
   for x:float in [-24.,-10.,4.,17.,29.]:_tree(st,Vector3(x,0.,27.7),4.9,rng,16)
  _commit(root,st,"R12 district canopy "+str(side),76.)
