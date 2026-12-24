extends Node3D
const Craft=preload("res://scripts/visual/interior_craft.gd")
## Single-room physical set. A tag on each collider is the rendering/gameplay seam.
signal prop_impact(id:String,speed:float,spot:Vector3)

var camera:Camera3D
var bevel_meshes:Dictionary={}
var hovered:Node3D
var outline:ShaderMaterial
var outline_meshes:Array[MeshInstance3D]=[]
var placement:MeshInstance3D
var held_probe:=SphereShape3D.new()
var pour_stream:Array[MeshInstance3D]=[]
var impact_clock:Dictionary={}
var props:Dictionary={}
var anchors:Dictionary={}
var doors:Dictionary={}
var opened:Dictionary={}
var materials:Dictionary={}
var food_views:Dictionary={}
var flow:Node3D
var faucet_jet:Array[MeshInstance3D]=[]
var faucet_droplets:Array[MeshInstance3D]=[]
var faucet_endpoint:=Vector3.INF
var steam:GPUParticles3D
var smoke:GPUParticles3D
var tray_top_y:=0.0
var burner_fx:Dictionary={}
var burner_light:Dictionary={}
var yaw:=0.0
var pitch:=-0.16
var player:CharacterBody3D
const TOP:=0.97

func _ready()->void:
 _room()
 _stations()
 _supplies()
 player=CharacterBody3D.new()
 player.collision_layer=0
 player.collision_mask=1
 add_child(player)
 player.position=Vector3(0,0.82,2.1)
 var collider:=CollisionShape3D.new()
 var capsule:=CapsuleShape3D.new()
 capsule.radius=.23;capsule.height=1.6
 collider.shape=capsule
 player.add_child(collider)
 camera=Camera3D.new()
 camera.position.y=.76
 camera.fov=68
 camera.near=.04
 camera.far=28.0
 camera.rotation.x=pitch
 camera.current=true
 player.add_child(camera)
 var listener:=AudioListener3D.new()
 camera.add_child(listener);listener.make_current()
 var shader:=Shader.new()
 shader.code="shader_type spatial; render_mode unshaded,cull_front; void vertex(){ VERTEX += NORMAL * 0.006; } void fragment(){ ALBEDO=vec3(1.0,0.70,0.27); }"
 outline=ShaderMaterial.new();outline.shader=shader
 var ring:=TorusMesh.new()
 ring.inner_radius=.081;ring.outer_radius=.101;ring.rings=32;ring.ring_segments=8
 var indicator:=StandardMaterial3D.new();indicator.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 indicator.albedo_color=Color("ffc46f")
 placement=_mesh(self,ring,Vector3.ZERO,indicator)
 placement.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 placement.scale.y=.35
 placement.hide()
 var segment:=CylinderMesh.new()
 segment.bottom_radius=.006;segment.top_radius=.009;segment.height=1.0;segment.radial_segments=12
 for i in 6:
  var part:=_mesh(self,segment,Vector3.ZERO,StandardMaterial3D.new())
  part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  part.hide();pour_stream.append(part)

func _mat(c:String,metal:=0.0,rough:=.72)->StandardMaterial3D:
 var k:="%s/%s/%s"%[c,metal,rough]
 if not materials.has(k):
  var m:=StandardMaterial3D.new()
  m.albedo_color=Color(c)
  m.metallic=metal*.65;m.roughness=rough if metal<.1 else lerpf(.55,.29,metal)
  m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  if c in ["79543a","845d40","966c48","734e38","8f6548","9b6946","b89162","9e6d49","594032","624432","995b3d"]:
   m.albedo_texture=_wood_grain()
  materials[k]=m
 return materials[k]

var grain:ImageTexture
func _wood_grain()->ImageTexture:
 if grain!=null:return grain
 var image:=Image.create(256,128,false,Image.FORMAT_RGBA8)
 var noise:=FastNoiseLite.new();noise.frequency=.026
 for y in 128:
  for x in 256:
   var n:=noise.get_noise_2d(float(x)*.25,float(y)*7.)
   var v:=clampf(.92+n*.16-sin(y*.48+n*4.)*.044+sin(y*2.7+n*2.0)*.014,0.,1.)
   image.set_pixel(x,y,Color(v,v,v))
 image.generate_mipmaps()
 grain=ImageTexture.create_from_image(image)
 return grain

func _mesh(parent:Node3D,shape:Mesh,p:Vector3,m:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 n.mesh=shape;n.material_override=m;n.position=p
 parent.add_child(n)
 return n

func _box(parent:Node3D,p:Vector3,s:Vector3,c:String,metal:=0.0)->MeshInstance3D:
 var radius:=minf(.022,minf(s.x,minf(s.y,s.z))*.22)
 if radius<.0027 or maxf(s.x,maxf(s.y,s.z))>4.5:
  var plain:=BoxMesh.new();plain.size=s
  return _mesh(parent,plain,p,_mat(c,metal))
 if not bevel_meshes.has(s):bevel_meshes[s]=_beveled_box(s,radius)
 return _mesh(parent,bevel_meshes[s],p,_mat(c,metal))

func _beveled_box(extent:Vector3, radius:float)->ArrayMesh:
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 var half:=extent*.5
 var inset:=half-Vector3.ONE*radius
 for axis in 3:
  var u:=(axis+1)%3;var v:=(axis+2)%3
  for sign_:float in [-1.0,1.0]:
   for row in 4:
    for col in 4:
     var indices:=[Vector2i(col,row),Vector2i(col,row+1),Vector2i(col+1,row+1),Vector2i(col,row),Vector2i(col+1,row+1),Vector2i(col+1,row)]
     if sign_<0.0:indices.reverse()
     for ix:Vector2i in indices:
      var base:=Vector3.ZERO;base[axis]=sign_*half[axis]
      base[u]=_bevel_point(half[u],radius,ix.x);base[v]=_bevel_point(half[v],radius,ix.y)
      var flat:=base.clamp(-inset,inset)
      var normal:=(base-flat).normalized()
      surface.set_normal(normal)
      surface.set_uv(Vector2(.5+base[u]/extent[u],.5+base[v]/extent[v]))
      surface.add_vertex(flat+normal*radius)
 surface.index()
 return surface.commit()

func _bevel_point(h:float, radius:float, i:int)->float:
 match i:
  0:return -h
  1:return -h+radius
  2:return 0.0
  3:return h-radius
  _:return h

func _cyl(parent:Node3D,p:Vector3,r:float,h:float,c:String,top:=-1.0,metal:=0.0)->MeshInstance3D:
 var m:=CylinderMesh.new()
 m.bottom_radius=r;m.top_radius=r if top<0.0 else top;m.height=h;m.radial_segments=32;m.rings=1
 return _mesh(parent,m,p,_mat(c,metal))

func _collider(body:CollisionObject3D,size:Vector3,at:=Vector3.ZERO)->void:
 var shape:=BoxShape3D.new()
 shape.size=size
 var col:=CollisionShape3D.new()
 col.shape=shape;col.position=at
 body.add_child(col)
 if body is RigidBody3D:body.set_meta("carry_radius",clampf(size.length()*.5,.035,.23))

func _base(id:String,p:Vector3,s:Vector3,c:String,parent:Node3D=null)->StaticBody3D:
 var n:=StaticBody3D.new()
 (self if parent==null else parent).add_child(n)
 n.position=p
 if not id.is_empty():
  n.set_meta("role",id)
  anchors[id]=n
 _collider(n,s)
 if not c.is_empty():_box(n,Vector3.ZERO,s,c)
 return n

func _room()->void:
 var environment:=WorldEnvironment.new()
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("2b3a43")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("eceae2");env.ambient_light_energy=.53
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=.87
 environment.environment=env
 add_child(environment)
 var sun:=DirectionalLight3D.new()
 add_child(sun)
 sun.rotation_degrees=Vector3(-50,157,0)
 sun.light_color=Color("fff4e6");sun.light_energy=.52;sun.shadow_enabled=true
 sun.directional_shadow_max_distance=13.;sun.shadow_blur=1.6
 var pendant:=OmniLight3D.new()
 add_child(pendant)
 pendant.position=Vector3(0,2.55,0);pendant.light_color=Color("ffc887")
 pendant.omni_range=5.5;pendant.light_energy=.90
 var daylight:=OmniLight3D.new()
 add_child(daylight)
 daylight.position=Vector3(.44,2.18,-2.16);daylight.light_color=Color("a9eaff")
 daylight.omni_range=5.;daylight.light_energy=.52
 var key:=SpotLight3D.new();add_child(key)
 key.position=Vector3(-1.6,2.38,-1.85)
 key.rotation.x=-PI*.5
 key.spot_range=4.5;key.spot_angle=60.;key.spot_angle_attenuation=.27
 key.light_color=Color("fff3e4");key.light_energy=.34
 key.shadow_enabled=not OS.has_feature("mobile");key.shadow_blur=1.8
 _base("",Vector3(0,-.07,0),Vector3(7,.13,6),"59402e")
 # Long, staggered floorboards, not a square tile grid.
 for j in 17:
  var offset:=float(j%3)*.52
  for i in 6:
   var left:=maxf(-3.48,-4.55+i*1.52+offset)
   var right:=minf(3.48,-3.04+i*1.52+offset)
   if right-left<.02:continue
   var colors:=["79543a","845d40","966c48","734e38","8f6548"]
   _box(self,Vector3((left+right)*.5,.004,-2.81+j*.35),Vector3(right-left,.012,.345),colors[(i*11+j*7)%colors.size()])
 _base("",Vector3(0,1.52,-3),Vector3(7,3.04,.12),"997b58")
 _base("",Vector3(-3.5,1.52,0),Vector3(.12,3.04,6),"796347")
 _base("",Vector3(3.5,1.52,0),Vector3(.12,3.04,6),"84684a")
 _base("",Vector3(0,1.52,3),Vector3(7,3.04,.12),"897355")
 # Wide lower wall slats and paint rail break up long flat camera-facing walls.
 for side in [-1,1]:
  var x:=float(side)*3.405
  _box(self,Vector3(x,.53,0),Vector3(.034,1.04,5.94),"584e3d")
  _box(self,Vector3(x-float(side)*.026,1.055,0),Vector3(.068,.067,5.94),"765438")
  for i in 12:_box(self,Vector3(x-float(side)*.020,.53,-2.79+i*.51),Vector3(.008,1.0,.008),"3f382d")
 _base("",Vector3(0,3.05,0),Vector3(7,.14,6),"5b4130")
 _box(self,Vector3(0,.12,-2.91),Vector3(6.96,.21,.08),"503529")
 _box(self,Vector3(0,2.83,-2.89),Vector3(6.96,.19,.16),"4e3428")
 for i in 17:
  for j in 4:
   _box(self,Vector3(-2.87+i*.335+(j%2)*.10,1.02+j*.164,-2.924),Vector3(.326,.155,.026),["ded0ad","e8d9b7","cac8ad","ded9b8"][(i*13+j*3)%4])
 # Window, cedar casing, bright cool panes, divided glass, warm shelf.
 _box(self,Vector3(.45,2.08,-2.91),Vector3(2.12,1.24,.09),"3c2b21")
 _box(self,Vector3(.45,2.08,-2.85),Vector3(1.95,1.08,.065),"9ed0d5")
 _box(self,Vector3(.45,1.74,-2.807),Vector3(1.89,.34,.018),"588577")
 for x in [-.53,.45,1.43]:
  _box(self,Vector3(x,2.08,-2.80),Vector3(.047,1.07,.05),"e4bc83")
 _box(self,Vector3(.45,2.08,-2.801),Vector3(1.92,.048,.048),"e4bc83")
 _box(self,Vector3(.45,1.48,-2.75),Vector3(2.20,.10,.26),"664032")
 # Quilted curtains and potted herbs add scale and break the wall silhouette.
 _box(self,Vector3(.45,2.67,-2.73),Vector3(2.30,.04,.05),"4e4137",.36)
 Craft.mount(self,"kitchen_textiles")
 # Wall hook rail and fabric towel.
 _box(self,Vector3(3.42,1.53,-1.45),Vector3(.055,.107,.82),"624535")
 for i in 4:_box(self,Vector3(3.38,1.54,-1.72+i*.18),Vector3(.09,.036,.027),"ac9e85",.58)
 for i in 7:
  _box(self,Vector3(3.321+sin(i*2.)*.022,1.31,-1.64+i*.038),Vector3(.037,.41-i*.011,.040),"7c9c8b" if i%2 else "8fa99b")
 _box(self,Vector3(3.38,1.51,.45),Vector3(.075,.52,.70),"50372b")
 _box(self,Vector3(3.333,1.51,.45),Vector3(.024,.42,.59),"d7c391")
 _box(self,Vector3(3.314,1.44,.45),Vector3(.017,.20,.53),"688775")
 _box(self,Vector3(3.305,1.48,.44),Vector3(.016,.09,.43),"7a5e41")
 # Two architectural ceiling beams and wired fixtures.
 for x in [-2.7,2.7]:
  _box(self,Vector3(x,2.92,0),Vector3(.22,.26,6),"594032")
 for p:Vector3 in [Vector3(-1.6,2.48,-1.85),Vector3(1.70,2.48,.65)]:
  _cyl(self,p+Vector3.UP*.28,.018,.54,"252321")
  _cyl(self,p,.19,.20,"483629",.08,.42)
  _cyl(self,p+Vector3.DOWN*.108,.14,.02,"eed3a2")

func _hinge(id:String,p:Vector3,size:Vector3,c:String,slide:=false)->void:
 var axis:=Node3D.new()
 add_child(axis);axis.position=p
 doors[id]=axis
 axis.set_meta("slide",slide);axis.set_meta("closed_z",p.z)
 var panel:=_base(id,Vector3(size.x*.5,0,0),size,"",axis)
 Craft.mount(panel,"coldbox_leaf" if id=="fridge" else "kitchen_leaf",Vector3.ZERO,Vector3(size.x,size.y,size.z/.07))

func _stations()->void:
 var wood:="9b6946"
 var green:="3d5e51"
 _base("",Vector3(.10,.51,-2.52),Vector3(4.10,.88,.71),"")
 _box(self,Vector3(.10,.44,-2.52),Vector3(4.10,.74,.71),green)
 _box(self,Vector3(.10,.831,-2.178),Vector3(4.10,.232,.021),green)
 _base("counter",Vector3(.10,.935,-2.52),Vector3(4.22,.07,.87),"")
 Craft.mount(self,"kitchen_counter")
 var landing:=Marker3D.new();add_child(landing);landing.position=Vector3(-.14,.97,-2.25);anchors["counter"]=landing
 for i in 5:
  var id:="cabinet" if i==1 else "drawer" if i==2 else "cabinet_"+str(i)
  _hinge(id,Vector3(-1.9+i*.81,.49,-2.14),Vector3(.75,.72,.055),green,i==2)
 # An actual cavity, so shelves stay inside the closed door and appear when it swings.
 _base("",Vector3(-2.77,1.01,-2.835),Vector3(1.06,2.0,.085),"827a66")
 for x in [-3.28,-2.26]:
  _base("",Vector3(x,1.01,-2.38),Vector3(.080,2.0,.94),"b5aa92")
 for y in [.08,2.03]:
  _base("",Vector3(-2.77,y,-2.38),Vector3(1.12,.08,1.0),"b5aa92")
 _hinge("fridge",Vector3(-3.31,1.02,-1.865),Vector3(1.08,1.98,.09),"c5b79b")
 Craft.mount(self,"fridge_inside",Vector3(-2.77,0,-2.34))
 # Sink rim, basin, tap with a ray target separate from the worktop.
 var basin:=_base("sink",Vector3(.38,TOP+.02,-2.51),Vector3(.85,.052,.57),"")
 Craft.mount(basin,"kitchen_basin",Vector3(0,-.021,0))
 var tap:=_base("faucet",Vector3(.39,1.26,-2.82),Vector3(.18,.58,.21),"")
 Craft.mount(tap,"kitchen_tap")
 var nozzle:=Marker3D.new();tap.add_child(nozzle);nozzle.position=Vector3(0,.091,.181);anchors["faucet_lip"]=nozzle
 var drain:=Marker3D.new();tap.add_child(drain);drain.position=Vector3(0,-.205,.205);anchors["faucet_drain"]=drain
 flow=Node3D.new();add_child(flow)
 var water:=StandardMaterial3D.new()
 water.albedo_color=Color(.60,.87,.94,.75);water.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 water.roughness=.21;water.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 var jet:=CylinderMesh.new()
 jet.height=1.0;jet.top_radius=.011;jet.bottom_radius=.009;jet.radial_segments=10;jet.rings=1
 for i in 4:
  var part:=_mesh(flow,jet,Vector3.ZERO,water);part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  faucet_jet.append(part)
 var drop:=SphereMesh.new();drop.radius=.004;drop.height=.008;drop.radial_segments=8;drop.rings=4
 for i in 7:
  var part:=_mesh(flow,drop,Vector3.ZERO,water);part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  faucet_droplets.append(part)
 flow.hide()
 var rack:=_base("rack",Vector3(1.06,1.03,-2.58),Vector3(.46,.13,.37),"")
 Craft.mount(rack,"dish_cradle")
 # Enamel hob, burners and independently visible flame group.
 var gas:=_base("burner",Vector3(1.67,1.015,-2.50),Vector3(.73,.11,.73),"")
 Craft.mount(gas,"enamel_hob")
 for key:String in ["burner_pan","burner_pot"]:
  var offset:=Vector3(-.16,.08,.15) if key=="burner_pan" else Vector3(.16,.08,-.15)
  var jets:=Node3D.new();gas.add_child(jets)
  jets.position=offset
  burner_fx[key]=jets
  # One surface for the whole ring: fine blue tongues, pale inner cone and fading tips.
  var flame:=_mesh(jets,_gas_crown(),Vector3.ZERO,_gas_material())
  flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var light:=OmniLight3D.new();jets.add_child(light)
  light.position.y=.12;light.light_color=Color("58bcff");light.omni_range=.9
  burner_light[key]=light
  jets.hide()
 var near_pan:=_base("knob_pan",Vector3(1.50,1.065,-2.14),Vector3(.11,.105,.055),"4a4845")
 var near_pot:=_base("knob_pot",Vector3(1.83,1.065,-2.14),Vector3(.11,.105,.055),"4a4845")
 _cyl(near_pan,Vector3(0,0,.033),.044,.027,"d7ad69",.042).rotation.x=PI*.5
 _cyl(near_pot,Vector3(0,0,.033),.044,.027,"8cd1c5",.042).rotation.x=PI*.5
 # Open shelving and a dining area.
 Craft.mount(self,"pantry_dresser")
 var table:=_base("table",Vector3(1.75,.79,.64),Vector3(1.62,.105,.94),"")
 Craft.mount(table,"dining_table",Vector3(0,-.79,0))
 for x in [-.66,.66]:
  for z in [-.35,.35]:
   _base("",Vector3(x,-.40,z),Vector3(.11,.76,.103),"",table)
 var folio:=_base("recipe",Vector3(1.82,.88,.51),Vector3(.30,.051,.23),"")
 Craft.mount(folio,"recipe_folio")
 var chairs:=[Vector3(1.74,.44,1.39),Vector3(2.73,.44,.60)]
 for i in chairs.size():
  var seat:=_base("",chairs[i],Vector3(.39,.073,.40),"")
  if i==1:seat.rotate_y(PI*.5)
  Craft.mount(seat,"dining_chair",Vector3(0,-.44,0))
 var scales:=_base("scales",Vector3(-1.59,1.004,-2.40),Vector3(.47,.071,.38),"")
 Craft.mount(scales,"weighing_scale")
 tray_top_y=_rendered_y_range(scales).y
 _collider(scales,Vector3(.394,.006,.245),Vector3(0,tray_top_y-.003,-.039))
 var chopping:=_base("board",Vector3(-.20,1.0,-2.42),Vector3(.46,.043,.33),"")
 Craft.mount(chopping,"cutting_board")

# Baked from the rendered triangles on both sides of each contact; see
# tests/kitchen_support.gd. No per-frame or per-load triangle ray work.
const STOCK_REST_Y := {"bay":0.838995,"bowl":1.026,"butter":0.993,"carrot":0.869958,"chicken":0.889474,"cup":1.028016,"egg":1.014747,"flour":1.06,"fork":1.044242,"greens":0.838997,"knife":0.984994,"ladle":0.985726,"large_bowl":1.103,"lid":0.8545,"milk":1.06,"noodles":0.932,"oil":1.0545,"onion":0.880479,"pan":1.128426,"pepper":0.9265,"plate":1.139154,"pot":1.200714,"potato":0.880479,"salt":1.0545,"small_bowl":1.083,"soap":1.0545,"soup_bowl":1.0805,"spatula":1.04408,"sponge":0.993,"spoon":1.044071,"sugar":1.06,"teaspoon":1.040056,"water":1.0545,"whisk":1.003899}

func _supplies()->void:
 _base("",Vector3(2.94,.52,-.96),Vector3(.88,.9,1.05),"")
 Craft.mount(self,"kitchen_server",Vector3(2.94,.015,-.96))
 _base("",Vector3(2.94,.99,-.96),Vector3(.92,.08,1.10),"")
 for role:String in ["pan_station","pot_station"]:
  var marker:=Marker3D.new()
  add_child(marker)
  marker.position=Vector3(1.51,1.118,-2.35) if role=="pan_station" else Vector3(1.84,1.177,-2.68)
  anchors[role]=marker
  anchors["burner_"+role.trim_suffix("_station")]=marker
 var positions:={
  "milk":Vector3(-1.92,1.12,-2.76),"egg":Vector3(-1.40,1.01,-2.75),"flour":Vector3(-1.14,1.12,-2.77),
  "sugar":Vector3(-.905,1.08,-2.77),"salt":Vector3(-.71,1.06,-2.75),"oil":Vector3(-.51,1.10,-2.77),
  "butter":Vector3(-.34,1.00,-2.76),"water":Vector3(-1.89,1.14,-2.20),
  "chicken":Vector3(2.08,.88,.84),"potato":Vector3(1.85,.855,.96),"carrot":Vector3(1.53,.86,.98),
  "onion":Vector3(1.36,.87,.94),"noodles":Vector3(2.25,.95,.92),"pepper":Vector3(2.34,.94,.33),
  "bay":Vector3(1.38,.88,.40),"greens":Vector3(1.11,.88,.46),
  "knife":Vector3(-.20,1.037,-2.65),"whisk":Vector3(-.53,1.017,-2.26),"ladle":Vector3(.1,1.02,-2.19),
  "spatula":Vector3(2.66,1.075,-.56),"plate":Vector3(1.04,1.11,-2.55),
  "sponge":Vector3(.89,1.018,-2.18),"soap":Vector3(.95,1.11,-2.84),
  "bowl":Vector3(-1.00,1.05,-2.37),"pan":Vector3(1.51,1.118,-2.35),"pot":Vector3(1.84,1.177,-2.68),
  "lid":Vector3(2.09,1.004,-2.67),"cup":Vector3(-.52,1.08,-2.47),
  "small_bowl":Vector3(2.72,1.086,-1.23),"large_bowl":Vector3(3.12,1.104,-1.20),
  "soup_bowl":Vector3(2.78,1.084,-.78),"spoon":Vector3(2.98,1.040,-.75),
  "teaspoon":Vector3(3.18,1.040,-.64),"fork":Vector3(2.80,1.040,-.56),
 }
 for id:String in positions:
  var authored:Vector3=positions[id]
  var settled:=authored
  settled.y=STOCK_REST_Y[id]
  # Park the spare lid on open table space, away from the adjacent hob casing.
  if id=="lid":settled.x=2.2;settled.z=.6
  var prop:=spawn_prop(id,settled)
  prop.set_meta("legacy_stock_position",authored)
  prop.set_meta("stock_position",settled)

func spawn_prop(id:String,at:Vector3,variant:="")->RigidBody3D:
 var kind:=id if variant.is_empty() else variant
 var n:=RigidBody3D.new()
 add_child(n)
 n.position=at;n.set_meta("role",id)
 n.mass=.26;n.linear_damp=.8;n.angular_damp=.76
 n.freeze=true;n.contact_monitor=true;n.max_contacts_reported=2
 var feel:=PhysicsMaterial.new();feel.bounce=.14;feel.friction=.74;n.physics_material_override=feel
 n.body_entered.connect(func(_other:Node):_body_contact(id,n))
 props[id]=n;anchors[id]=n
 var dims:=Vector3(.118,.18,.10)
 var colors:={"milk":"e2e4d7","flour":"d4bd85","sugar":"d9a09b","salt":"cdd9ca",
  "oil":"d6a439","water":"91b6bf","chicken":"b97c68","potato":"92713f","carrot":"dd7138",
  "onion":"b89c6b","noodles":"bc9a50","pepper":"493b31","bay":"667445","greens":"42764a",
  "butter":"dab474","soap":"739669","sponge":"efa947","egg":"ece0c5"}
 match kind:
  "bowl","small_bowl","large_bowl","soup_bowl","pot","pan","plate","lid","cup":
   var r:=.135;var h:=.112;var c:="687e77"
   match kind:
    "pan":r=.156;h=.041;c="343837"
    "pot":r=.149;h=.18;c="b07352"
    "plate":r=.142;h=.033;c="e1d4b8"
    "lid":r=.14;h=.025;c="858a83"
    "cup":r=.060;h=.12;c="aabfc3"
    "small_bowl":r=.087;h=.10;c="b59882"
    "large_bowl":r=.157;h=.14;c="7f9a80"
    "soup_bowl":r=.116;h=.095;c="c7b294"
   if kind in ["pan","pot","cup"]:Craft.mount(n,"kitchen_"+kind)
   else:_vessel(n,r,h,c)
   dims=Vector3(2*r,h,2*r)
   n.set_meta("vessel_size",Vector2(r,h))
   if kind=="lid":_cyl(n,Vector3(0,.034,0),.026,.041,"4b3932")
  "knife","whisk","ladle","spatula","fork","spoon","teaspoon":
   dims=Vector3(.32,.048,.077)
   if kind=="teaspoon":
    Craft.mount(n,"utensil_spoon",Vector3.ZERO,Vector3.ONE*.64);dims*=.64
   else:Craft.mount(n,"utensil_"+kind)
  "egg","potato","onion","chicken":
   dims=Vector3(.09,.077,.077)
   if kind=="chicken":dims=Vector3(.23,.095,.16)
   var shape:=SphereMesh.new()
   shape.radius=.5;shape.height=1.;shape.radial_segments=24;shape.rings=12
   _mesh(n,shape,Vector3.ZERO,_mat(colors[kind])).scale=dims
   if kind=="egg":
    for i in 2:
     _mesh(n,shape,Vector3(.066+i*.066,-.009,0),_mat(colors[kind])).scale=dims*.93
    dims.x=.22
  "carrot":
   dims=Vector3(.19,.064,.071)
   _cyl(n,Vector3.ZERO,.028,.17,colors[kind],.010).rotation.z=-PI*.5
   for i in 4:
    var leaf:=_cyl(n,Vector3(-.092,.014*i/3.0,.008*(i-2)),.010,.062,"537e44",.002)
    leaf.rotation.z=1.05+.19*i
  "bay","greens":
   dims=Vector3(.14,.032,.105)
   var leaf:=SphereMesh.new();leaf.radius=.5;leaf.height=1.;leaf.radial_segments=16;leaf.rings=8
   for i in 4:
    var green:=_mesh(n,leaf,Vector3((i-2)*.027,.007,0),_mat(colors[kind]))
    green.scale=Vector3(.058,.008,.032);green.rotation.y=float(i)*.78
  "oil","water","soap","pepper","salt":
   dims=Vector3(.083,.175,.083)
   _cyl(n,Vector3(0,-.018,0),.041,.133,colors[kind],.036)
   _cyl(n,Vector3(0,.062,0),.022,.032,"6a5943")
   _box(n,Vector3(0,-.016,.040),Vector3(.047,.063,.003),"ded2b1")
  _:
   if kind in ["butter","carrot","bay","greens","sponge"]:dims=Vector3(.135,.046,.057)
   _box(n,Vector3.ZERO,dims,colors.get(kind,"b49568"))
   if dims.y>.07:
    _box(n,Vector3(0,.016,dims.z*.51),Vector3(.083,.093,.003),"efdfb9")
    _box(n,Vector3(0,.038,dims.z*.54),Vector3(.074,.027,.005),"65765a")
 var names:={"milk":"МОЛОКО","flour":"МУКА","sugar":"САХАР","salt":"СОЛЬ","oil":"МАСЛО","pepper":"ПЕРЕЦ","noodles":"ЛАПША","water":"ВОДА","soap":"МЫЛО"}
 if names.has(kind):
  var title:=Label3D.new();n.add_child(title)
  title.text=names[kind];title.font_size=28;title.pixel_size=.00050 if kind in ["salt","pepper","soap","water","oil"] else .00065
  title.modulate=Color("353833");title.outline_size=0
  title.position=Vector3(0,.006,dims.z*.56)
 _collider(n,dims)
 n.set_meta("half_height",dims.y*.5)
 return n

func _vessel(n:Node3D,r:float,h:float,c:String)->void:
 # A watertight turned profile with thickness; opposite coplanar faces self-shadowed in GL.
 var profile:Array[Vector2]=[
  Vector2(0,-h*.5),Vector2(r*.71,-h*.5),Vector2(r*.79,-h*.42),
  Vector2(r*.982,h*.37),Vector2(r,h*.47),Vector2(r*.989,h*.50),
  Vector2(r*.948,h*.46),Vector2(r*.925,h*.34),Vector2(r*.755,-h*.29),
  Vector2(r*.68,-h*.36),Vector2(0,-h*.36)]
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 const SIDES:=36
 for slab in profile.size()-1:
  for i in SIDES:
   for vertex:Vector2i in [Vector2i(i,slab),Vector2i(i+1,slab+1),Vector2i(i,slab+1),Vector2i(i,slab),Vector2i(i+1,slab),Vector2i(i+1,slab+1)]:
    var ang:=TAU*float(vertex.x)/SIDES
    var sample:=profile[vertex.y]
    var tangent:Vector2=profile[mini(vertex.y+1,profile.size()-1)]-profile[maxi(0,vertex.y-1)]
    var normal:=Vector3(cos(ang)*tangent.y,-tangent.x,sin(ang)*tangent.y).normalized()
    surface.set_normal(normal)
    surface.set_uv(Vector2(float(vertex.x)/SIDES,float(vertex.y)/float(profile.size()-1)))
    surface.add_vertex(Vector3(cos(ang)*sample.x,sample.y,sin(ang)*sample.x))
 surface.index()
 var glaze:=StandardMaterial3D.new()
 glaze.albedo_color=Color(c).lightened(.15);glaze.metallic=.02;glaze.roughness=.38
 _mesh(n,surface.commit(),Vector3.ZERO,glaze)
 var ring:=TorusMesh.new()
 ring.inner_radius=r*.951;ring.outer_radius=r*1.013;ring.rings=32;ring.ring_segments=10
 var rim:=_mesh(n,ring,Vector3.UP*h*.46,_mat("d3cbbb" if c!="343837" else "7c8582",.15,.42))
 rim.scale.y=.35

func move_camera(axis:Vector2,look:Vector2,delta:float)->void:
 if not is_instance_valid(camera):return
 yaw-=look.x*.004
 pitch=clampf(pitch-look.y*.004,-1.32,1.28)
 player.rotation.y=yaw
 camera.rotation.x=pitch
 var direction:=player.basis*Vector3(axis.x,0,axis.y)
 player.velocity=direction.limit_length()*2.2
 player.move_and_slide()

func aim(point:Vector2, assisted:=false)->String:
 if not is_instance_valid(camera):return ""
 var aimed:=_ray(point)
 if not aimed.is_empty():
  var id:=_hit_role(aimed)
  if not id.is_empty() and id!="counter":return id
 if assisted:
  var spread:=maxf(3.0,get_viewport().size.y*.012)
  for offset:Vector2 in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
   var near_hit:=_ray(point+offset*spread)
   if not near_hit.is_empty():
    var id:=_hit_role(near_hit)
    if not id.is_empty() and id!="counter":return id
 return "" if aimed.is_empty() else str(aimed.collider.get_meta("role",""))

func _hit_role(hit:Dictionary)->String:
 var id:=str(hit.collider.get_meta("role",""))
 if id!="burner":return id
 var p:Vector3=hit.position
 var a:Vector3=position_of("burner_pan")
 var b:Vector3=position_of("burner_pot")
 return "burner_pan" if Vector2(p.x-a.x,p.z-a.z).length_squared()<=Vector2(p.x-b.x,p.z-b.z).length_squared() else "burner_pot"

func _ray(point:Vector2)->Dictionary:
 var origin:=camera.project_ray_origin(point)
 var q:=PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(point)*3.35)
 return get_world_3d().direct_space_state.intersect_ray(q)

func focus(id:String)->void:
 for mesh in outline_meshes:
  if is_instance_valid(mesh):mesh.material_overlay=null
 outline_meshes.clear()
 hovered=anchors.get(id) as Node3D
 if not is_instance_valid(hovered):return
 for child in hovered.find_children("*","MeshInstance3D",true,false):
  if child is MeshInstance3D:
   child.material_overlay=outline
   outline_meshes.append(child)

func mark_placement(point:Vector3)->void:
 if not is_instance_valid(placement):return
 placement.visible=point.is_finite()
 if placement.visible:placement.global_position=point

func set_pour(prop:RigidBody3D=null, target:=Vector3.INF, kind:="", rate:=0.0, side:=1.0)->void:
 var show:=is_instance_valid(prop) and target.is_finite() and rate>.001
 if not show:
  for part in pour_stream:part.hide()
  return
 var right:=prop.global_basis.x
 var mouth_offset:=.078
 for c:Node in prop.get_children():
  if c is CollisionShape3D and c.shape is BoxShape3D:
   mouth_offset=(c.shape as BoxShape3D).size.x*.44
   break
 var origin:=prop.global_position+right*(mouth_offset*side)+prop.global_basis.y*half_height(prop)*.82
 var width:=clampf(rate,.28,1.0)
 var dust:=not kind in ["water","milk","oil"]
 var contents:=Color("f9eddb") if kind=="milk" else Color("d8ad4c") if kind=="oil" else Color("81c9e8") if kind=="water" else Color("e4d7b4")
 var last:=origin
 for i in pour_stream.size():
  var t:=float(i+1)/float(pour_stream.size())
  var point:=origin.lerp(target,t)
  point.y=lerpf(origin.y,target.y,t*t)
  var part:MeshInstance3D=pour_stream[i]
  var d:=point-last
  if d.length_squared()<.00002:part.hide();continue
  var axis:=d.normalized()
  var tangent:=axis.cross(Vector3.FORWARD).normalized()
  if tangent.length_squared()<.1:tangent=axis.cross(Vector3.RIGHT).normalized()
  part.global_transform=Transform3D(Basis(tangent,axis,tangent.cross(axis)),last.lerp(point,.5))
  part.scale=Vector3(width,d.length()*(.65 if dust else 1.1),width)
  var paint:=part.material_override as StandardMaterial3D;paint.albedo_color=contents;paint.roughness=.38
  part.show()
  last=point

func half_height(obj:RigidBody3D)->float:
 return float(obj.get_meta("half_height",.055))

# Upright local bounds from the imported visible triangles, not the grab collider.
# Used once for the authored tray and cached per prop when it first reaches a scale.
func _rendered_y_range(root_node:Node3D)->Vector2:
 var lo:=INF;var hi:=-INF
 for node in root_node.find_children("*","MeshInstance3D",true,false):
  var m:=node as MeshInstance3D
  if m.mesh==null or not m.visible:continue
  var xform:=root_node.global_transform.affine_inverse()*m.global_transform
  for s in m.mesh.get_surface_count():
   var points=m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
   if points==null:continue
   for v:Vector3 in points:
    var y:float=(xform*v).y
    lo=minf(lo,y);hi=maxf(hi,y)
 return Vector2(lo,hi)

func placement_point(id:String, aim:Vector2, obj:RigidBody3D, yaw_angle:float)->Vector3:
 var center:=position_of(id)
 if not center.is_finite():return Vector3.INF
 var headroom:=support_height(id)+half_height(obj)+.014
 if id=="scales":
  if not obj.has_meta("visual_foot_y"):
   var bottom:=_rendered_y_range(obj).x
   obj.set_meta("visual_foot_y",bottom if is_finite(bottom) else -half_height(obj))
  headroom=support_height(id)-float(obj.get_meta("visual_foot_y"))
  center.z-=.039
 if id=="sink":
  var lip:=position_of("faucet_lip")
  center.x=lip.x;center.z=lip.z
 if id in ["table","counter"]:
  var hit:=_ray(aim)
  if not hit.is_empty() and str(hit.collider.get_meta("role",""))==id:center=hit.position
  var r:=float(obj.get_meta("carry_radius",.065))
  if id=="counter":
   center.x=clampf(center.x,-2.01+r,2.2-r)
   center.z=clampf(center.z,-2.955+r,-2.085-r)
  else:
   center.x=clampf(center.x,.94+r,2.56-r)
   center.z=clampf(center.z,.17+r,1.11-r)
 if id in ["burner_pan","burner_pot"] and str(obj.get_meta("role","")) in ["pan","pot"]:
  headroom=STOCK_REST_Y[str(obj.get_meta("role"))]
 center.y=headroom
 var shape:=BoxShape3D.new()
 var col:CollisionShape3D
 for child:Node in obj.get_children():
  if child is CollisionShape3D:col=child;break
 if col==null or not col.shape is BoxShape3D:return center
 shape.size=(col.shape as BoxShape3D).size*.97
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=shape
 var excluded:Array[RID]=[obj.get_rid()]
 if id=="scales":excluded.append((anchors[id] as CollisionObject3D).get_rid())
 if id=="sink":
  # The faucet has a broad input target, not a solid block across its nozzle.
  var tap:=anchors.get("faucet") as StaticBody3D
  if tap!=null:excluded.append(tap.get_rid())
 q.exclude=excluded
 var basis:=Basis(Vector3.UP,yaw_angle)
 var offsets:Array[Vector3]=[Vector3.ZERO]
 if id in ["table","counter"]:offsets.append_array([Vector3(.11,0,0),Vector3(-.11,0,0),Vector3(.22,0,0),Vector3(-.22,0,0)])
 for offset:Vector3 in offsets:
  var test:=center+offset
  if id=="counter" and (test.x < -1.99 or test.x > 2.19):continue
  if id=="table" and (test.x < 1.03 or test.x > 2.47):continue
  q.transform=Transform3D(basis,test+basis*col.position)
  if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return test
 return Vector3.INF

func support_height(id:String)->float:
 match id:
  "scales":return position_of("scales").y+tray_top_y
  "burner","burner_pan","burner_pot":return 1.102
  "table":return .846
  "sink":return 1.017
  "rack":return 1.118
  "counter":return .97
  "pot":return position_of("pot").y+half_height(get_prop("pot"))
  _:return position_of(id).y

func safe_hold(distance:float, prop:RigidBody3D)->Vector3:
 var origin:=camera.global_position
 # Keep the item above the bottom controls and slightly off the aim ray.
 var rest:=camera.global_transform*Vector3(.37,-.13,-distance)
 var motion:=rest-origin
 # Sweep the prop's volume, not just its origin: bowls and pots must not
 # straddle the counter, a knife, or the wall when they approach at an angle.
 held_probe.radius=float(prop.get_meta("carry_radius",.065))
 var query:=PhysicsShapeQueryParameters3D.new()
 query.shape=held_probe
 query.transform=Transform3D(Basis.IDENTITY,origin)
 query.motion=motion
 query.exclude=[prop.get_rid()]
 query.margin=.008
 var sweep:=get_world_3d().direct_space_state.cast_motion(query)
 var travel:=1.0 if sweep.is_empty() else sweep[0]
 if travel<1.0:travel=maxf(0.0,travel-.025/maxf(motion.length(),.025))
 return origin+motion*travel

func _body_contact(id:String,body:RigidBody3D)->void:
 if body.freeze:return
 # The solver can already have removed the normal velocity on contact; kept movement sample is evaluated every physics tick.
 var speed:=maxf(body.linear_velocity.length(),float(body.get_meta("prior_speed",0.0)))
 var now:=Time.get_ticks_msec()
 if speed<.58 or (impact_clock.has(id) and now-int(impact_clock[id])<200):return
 impact_clock[id]=now
 prop_impact.emit(id,speed,body.global_position)

func _physics_process(_dt:float)->void:
 for obj:RigidBody3D in props.values():
  if not obj.freeze and not obj.sleeping:obj.set_meta("prior_speed",obj.linear_velocity.length())

func position_of(id:String)->Vector3:
 return anchors[id].global_position if anchors.has(id) and is_instance_valid(anchors[id]) else Vector3.INF

func get_prop(id:String)->RigidBody3D:
 return props.get(id) as RigidBody3D

func toggle_storage(id:String)->void:
 if not doors.has(id):return
 var door:Node3D=doors[id]
 var now:bool=not bool(opened.get(id,false))
 opened[id]=now
 var t:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 if door.get_meta("slide"):t.tween_property(door,"position:z",float(door.get_meta("closed_z"))+(.29 if now else 0.),.22)
 else:t.tween_property(door,"rotation:y",-1.56 if now else 0.,.26)

func faucet_hold(obj:RigidBody3D)->Vector3:
 var lip:=position_of("faucet_lip")
 var half:=half_height(obj)
 return Vector3(lip.x,clampf(lip.y-.085-half,1.06,1.24),lip.z)

func set_faucet(on:bool, receiver:=Vector3.INF)->void:
 if not is_instance_valid(flow):return
 flow.visible=on
 if not on:
  faucet_endpoint=Vector3.INF
  return
 var start:=position_of("faucet_lip")
 var end:=receiver if receiver.is_finite() else position_of("faucet_drain")
 faucet_endpoint=end
 var time:=float(Time.get_ticks_msec())/1000.0
 var from:=start
 for i in faucet_jet.size():
  var t:=float(i+1)/float(faucet_jet.size())
  var point:=start.lerp(end,t)+Vector3(sin(time*30+t*7)*.003,0.0,cos(time*26+t*5)*.003)*sin(PI*t)
  var mesh:=faucet_jet[i]
  var axis:=(point-from).normalized()
  var right:=axis.cross(Vector3.FORWARD).normalized()
  if right.length_squared()<.1:right=axis.cross(Vector3.RIGHT).normalized()
  mesh.global_transform=Transform3D(Basis(right,axis,right.cross(axis)),from.lerp(point,.5))
  var width:=.89+sin(time*25.0+float(i)*.56)*.10
  mesh.scale=Vector3(width,point.distance_to(from)+.006,width)
  from=point
 for i in faucet_droplets.size():
  var phase:=fposmod(time*(3.3+float(i%3)*.33)+float(i)*.27,1.0)
  var radius:=phase*(.025 if receiver.is_finite() else .077)
  var theta:=TAU*float(i)/float(faucet_droplets.size())
  var drop:=faucet_droplets[i]
  drop.global_position=end+Vector3(cos(theta)*radius,sin(phase*PI)*.024,sin(theta)*radius)
  drop.scale=Vector3.ONE*(1.0-phase*.73)

var crown_mesh:ArrayMesh
var flame_material:ShaderMaterial
func _gas_crown()->ArrayMesh:
 if crown_mesh!=null:return crown_mesh
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 28:
  var angle:=TAU*float(j)/28.0
  var radial:=Vector3(cos(angle),0,sin(angle))
  var tangent:=Vector3(-radial.z,0,radial.x)
  var base:=radial*.073+Vector3.UP*.004
  for k in 6:
   var a:=TAU*float(k)/6.;var b:=a+TAU/6.
   for h in [Vector3(cos(a),sin(a),0),Vector3(cos(b),sin(b),0),Vector3(0,0,1)]:
    st.set_uv(Vector2(float(j)/28.,h.z))
    st.add_vertex(base+tangent*h.x*.006+radial*h.y*.005+(radial*.014+Vector3.UP*(.039+.004*sin(angle*7.)))*h.z)
 crown_mesh=st.commit()
 return crown_mesh

func _gas_material()->ShaderMaterial:
 if flame_material!=null:return flame_material
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
 render_mode unshaded,cull_disabled,depth_draw_never,blend_add;
 void vertex(){float flick=sin(TIME*9.0+UV.x*39.0)*0.07+sin(TIME*15.3+UV.x*53.0)*0.035;VERTEX.y*=1.0+UV.y*flick;}
 void fragment(){float h=UV.y;vec3 col=mix(vec3(0.10,0.72,1.0),vec3(0.065,0.20,0.95),smoothstep(0.15,0.95,h));ALBEDO=col;ALPHA=(0.91-0.64*h)*(1.0-smoothstep(0.60,1.0,h));}"""
 flame_material=ShaderMaterial.new();flame_material.shader=sh
 return flame_material

func set_appliance(id:String,on:float,covered:=false)->void:
 if burner_fx.has(id):
  var jets:Node3D=burner_fx[id]
  jets.visible=on>.01
  jets.scale.y=(.35+clampf(on,0.,1.)*.95)*(.12 if covered else 1.0)
  burner_light[id].position.y=.015
  burner_light[id].light_energy=on*(.05 if covered else .24)
 elif id in ["sink","faucet","water"] and is_instance_valid(flow):
  set_faucet(on>.01)
 elif id=="steam":
  if not is_instance_valid(steam):steam=_vapor(Color(.9,.91,.85,.25),21,1.7)
  steam.global_position=position_of("pot")+Vector3.UP*.14
  steam.emitting=on>.05
 elif id=="smoke":
  if on<.05 and not is_instance_valid(smoke):return
  if not is_instance_valid(smoke):smoke=_vapor(Color(.24,.23,.22,.33),15,1.7)
  smoke.global_position=position_of("pan")+Vector3.UP*.07
  smoke.emitting=on>.05

func _vapor(color:Color,count:int,seconds:float)->GPUParticles3D:
 var wisps:=GPUParticles3D.new();add_child(wisps)
 wisps.emitting=false;wisps.amount=count;wisps.lifetime=seconds
 var pm:=ParticleProcessMaterial.new()
 pm.direction=Vector3.UP;pm.spread=24.;pm.gravity=Vector3.UP*.23
 pm.initial_velocity_min=.2;pm.initial_velocity_max=.45
 pm.scale_min=.10;pm.scale_max=.24
 wisps.process_material=pm
 var puff:=SphereMesh.new();puff.radius=.21;puff.height=.42;puff.radial_segments=7;puff.rings=3
 var cloud:=StandardMaterial3D.new()
 cloud.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;cloud.albedo_color=color
 puff.material=cloud;wisps.draw_pass_1=puff
 return wisps

func _food_mesh(parent:Node3D,at:Vector3,r:float,h:float,colors:Array[Color])->MeshInstance3D:
 var mesh:=CylinderMesh.new()
 mesh.top_radius=r;mesh.bottom_radius=r*.95;mesh.height=h;mesh.radial_segments=24;mesh.rings=1
 var m:=StandardMaterial3D.new();m.albedo_color=colors[0];m.roughness=.66
 var part:=_mesh(parent,mesh,at,m)
 return part

func set_food(id:String,data:Dictionary)->void:
 var prop:Node3D=get_prop(id)
 if id=="board" and prop==null:
  prop=anchors.get(id) as Node3D
 if prop==null or not (prop.has_meta("vessel_size") or id=="board"):return
 if not food_views.has(id):
  var group:=Node3D.new();prop.add_child(group)
  food_views[id]={"group":group,"rebuilt":"","discs":[],"surface":null}
 var view:Dictionary=food_views[id]
 var group:Node3D=view.group
 var size_:Vector2=prop.get_meta("vessel_size",Vector2(.154,.05))
 var pancakes:Array=data.get("pancakes",[])
 var parts:Array=data.get("parts",[])
 var chunks:Array=[]
 var volume:=0.0
 var liquids:=0.0
 for part:Dictionary in parts:
  var grams:=float(part.get("grams",0.0))
  volume+=grams
  var kind:String=part.get("ingredient","")
  if kind in ["milk","water","egg","oil","butter"]:liquids+=grams
  if kind in ["chicken","potato","carrot","onion","vermicelli","bay","greens"]:chunks.append(part)
 var count:=mini(pancakes.size(),11)
 var key:=str(count)+"|"+str(volume>1.)+"|"+str(chunks.size())+"|"+str(liquids>25.)
 if key!=view.rebuilt:
  for piece:Node3D in group.get_children():piece.queue_free()
  view.rebuilt=key;view.discs=[];view.surface=null;view.chunks=[]
  for i in count:
   for face in 2:
    var disc:=_food_mesh(group,Vector3.ZERO,1.,1.,[Color("e4b46a")])
    disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    view.discs.append(disc)
  if volume>1.:
   if id!="board":view.surface=_food_mesh(group,Vector3.ZERO,1.,.003,[Color("c89c55")])
   for i in mini(chunks.size(),24):
    var kind:String=chunks[i].get("ingredient","")
    var shades:={"chicken":"c9ad8c","potato":"e3c991","carrot":"dd823c","onion":"ded0ab","vermicelli":"eccd79","bay":"788c52","greens":"528448"}
    var part:=_box(group,Vector3.ZERO,Vector3.ONE,shades.get(kind,"b58c53"))
    view.chunks.append(part)
 for i in count:
  var cake:Dictionary=pancakes[i]
  var radius:=clampf(float(cake.get("diameter_cm",14.0))*.005,.016,size_.x*.93)
  var thick:=clampf(float(cake.get("thickness_mm",3.0))*.001,.0018,.024)
  var offset:Vector2=cake.get("offset",Vector2.ZERO)
  var brown:Array=cake.get("cook",[0.,0.])
  var scorch:Array=cake.get("burn",[0.,0.])
  var top:int=cake.get("side",0)
  for face in 2:
   var disc:MeshInstance3D=view.discs[i*2+face]
   var f:=top if face==0 else 1-top
   var gold:=Color("e9cf93").lerp(Color("ac5f24"),clampf(float(brown[f]),0.,1.))
   var dark:=gold.lerp(Color("31211b"),clampf(float(scorch[f]),0.,1.))
   (disc.material_override as StandardMaterial3D).albedo_color=dark
   disc.scale=Vector3(radius,thick*.50,radius*(.94+.033*float(i%3)))
   disc.position=Vector3(offset.x,-size_.y*.35+float(i)*.005+thick*(.7 if face==0 else .2),offset.y)
 if is_instance_valid(view.surface):
  var fill:=clampf(volume/maxf(30.,float(data.get("capacity",900.))),.055,.94)
  var level:=lerpf(-size_.y*.39,size_.y*.37,fill)
  var cross:=size_.x*(.79+.18*fill)
  var foam:=clampf(float(data.get("foam",0.)),0.,1.)
  var tint:=Color("d9b677") if not chunks.is_empty() and liquids>25. else Color("e1c49a")
  if not chunks.is_empty():tint=tint.lerp(Color("f0e2bd"),foam*.54)
  (view.surface.material_override as StandardMaterial3D).albedo_color=tint
  view.surface.scale=Vector3(cross,1.,cross);view.surface.position.y=level
 if volume>1.:
  var cross:=size_.x*.89
  var level:float=view.surface.position.y if is_instance_valid(view.surface) else .030
  for i in view.chunks.size():
   var chunk:MeshInstance3D=view.chunks[i]
   var angle:=float(i)*2.399
   var r:=sqrt(fmod(.19+i*.277,.9))*cross*.78
   var cut:=clampf(float(chunks[i].get("cut",0.)),0.,1.)
   chunk.position=Vector3(cos(angle)*r,level+.003,sin(angle)*r)
   chunk.scale=Vector3(.031,.012,.024)*(1.0-cut*.60)
   chunk.rotation.y=angle
