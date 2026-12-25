extends TextureRect
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
## One render-only cutaway synchronized to HomeRoom. Durable state, six
## room IDs, furniture, movement, doors and interaction all stay there.
const Layout=preload("res://scripts/home/state.gd")
const Catalogue=preload("res://scripts/home/catalog.gd")
const Life=preload("res://scripts/strategy/civilian_life.gd")
const OFFICE:=2
const HALL:=6
const PORCH:=7
const FLOOR_DEFAULTS:=["pine","wood","walnut","white_oak","stone","workshop","slate","wood"]
const FLOOR_TINT:=["eaddbd","e5d2ac","dfc49d","d0cbbd","bcbca9","bac4bd","bdbab0","be9c77"]
const WALL_PALETTES:=["8e7660","73807a","755b49","6e747e","776753","64706c","816851","635b4f"]
const LIGHTS:= [
 [Vector3(4.1,1.78,6.75),"ffdcb3",3.8], [Vector3(10.55,2.25,6.75),"ffe0ab",4.9],
 [Vector3(18.67,1.65,3.42),"ffd293",3.8], [Vector3(4.85,1.65,2.38),"ffd7a6",4.15],
 [Vector3(5.27,1.52,10.44),"f1d0a7",3.5], [Vector3(17.76,2.10,8.63),"d2ebe5",4.6],
 [Vector3(10.92,1.60,10.72),"ffcc92",2.48]
]
var cellar_hatch:Node3D
var vp:SubViewport
var stage:Node3D
var camera:Camera3D
var daylight:DirectionalLight3D
var env:Environment
var low_quality:=false
var paths:Array[MeshInstance3D]=[]
var floor_nodes:Dictionary={}
var floor_mats:Array[StandardMaterial3D]=[]
var floor_ids:Array[String]=[]
var trim:Dictionary={}
var wall_spans:Array[Rect2]=[]
var lamp_nodes:Array[OmniLight3D]=[]
var glass_mat:StandardMaterial3D
var request_floor:=true
var request_furniture:=true
var last_center:=Vector2.INF
var last_zoom:=-1.
var last_extent:=Vector2.ZERO
var last_hidden:=false
var last_sun:=-1
var cost:=0
var draw_groups:=0
var render_requests:=0
var thresholds:Array[Dictionary]=[]
var furniture_shadow:MultiMeshInstance3D
var window_poses:Array[Transform3D]=[]
var window_glow:ShaderMaterial
var visibility_mask:Array[Dictionary]=[]
var visible_static:=0
var visible_lamps:=0
var shadow_plan:Array[Transform3D]=[]
var geometry_height:=0.

func _mat(c:String,roughness:=.79)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=roughness
 return m

func _box(at:Vector3,dims:Vector3,m:Material)->MeshInstance3D:
 var obj:=MeshInstance3D.new()
 var body:=BoxMesh.new();body.size=dims;obj.mesh=body
 obj.position=at;obj.material_override=m;stage.add_child(obj)
 cost+=1;draw_groups+=1
 geometry_height=maxf(geometry_height,dims.y)
 visibility_mask.append({"node":obj,"bound":_box_bound(at,dims)})
 return obj

func _box_bound(at:Vector3,dims:Vector3)->Rect2:
 var region:=Vector2(dims.x,dims.z)
 return Rect2(Vector2(at.x,at.z)-region*.5,region)

func _visibility(visible_area:Rect2)->void:
 var safe:=visible_area.grow(.55)
 visible_static=0;visible_lamps=0
 for entry:Dictionary in visibility_mask:
  var show:bool=safe.intersects(entry.bound)
  if entry.node.visible!=show:entry.node.visible=show
  visible_static+=int(show)
 for lamp:OmniLight3D in lamp_nodes:
  var pos:=Vector2(lamp.position.x,lamp.position.z)
  var influence:=Rect2(pos-Vector2.ONE*lamp.omni_range,Vector2.ONE*lamp.omni_range*2.)
  var show:=safe.intersects(influence)
  if lamp.visible!=show:lamp.visible=show
  visible_lamps+=int(show)

func _pile(at:Vector3,dims:Vector3,m:Material)->void:
 var poses:Array=trim.get(m,[])
 poses.append(Transform3D(Basis.from_scale(dims),at));trim[m]=poses;cost+=1
 geometry_height=maxf(geometry_height,dims.y)

func _batch_geometry()->void:
 var mesh:=BoxMesh.new()
 for m:Material in trim:
  var batch:=MultiMesh.new();batch.transform_format=MultiMesh.TRANSFORM_3D;batch.mesh=mesh
  var poses:Array=trim[m];batch.instance_count=poses.size()
  var region:=Rect2()
  for i in poses.size():
   var transform:Transform3D=poses[i]
   var at:=_box_bound(transform.origin,transform.basis.get_scale())
   region=at if i==0 else region.merge(at)
   batch.set_instance_transform(i,transform)
  var node:=MultiMeshInstance3D.new();node.multimesh=batch;node.material_override=m;stage.add_child(node)
  visibility_mask.append({"node":node,"bound":region})
  draw_groups+=1
 trim.clear()

func _p(c:Vector2i,y:=0.0)->Vector3:
 return Vector3(float(c.x)+.5,y,float(c.y)+.5)

func _window(c:Vector2i,d:Vector2i,side:Vector3,width:float,sill:Material,pane:Material)->void:
 var tangent:=Vector3(-d.y,0,d.x)
 var backwards:=Vector3(-d.x,0,-d.y)
 var x_wall:=d.y!=0
 var sill_dims:=Vector3(.96,.044,width*1.07) if x_wall else Vector3(width*1.07,.044,.96)
 var pane_dims:=Vector3(.73,.082,.066) if x_wall else Vector3(.066,.082,.73)
 _pile(side+Vector3.UP*.055,sill_dims,sill)
 _pile(side+Vector3.UP*.105,pane_dims,pane)
 for sign in [-1,1]:
  var frame_dims:=Vector3(.042,.13,width*.60) if x_wall else Vector3(width*.60,.13,.042)
  _pile(side+Vector3.UP*.097+tangent*float(sign)*.365,frame_dims,sill)
 for offset in ([] if low_quality else [-.18,.18]):
  var line_dims:=Vector3(.019,.089,.078) if x_wall else Vector3(.078,.089,.019)
  _pile(side+Vector3.UP*.101+tangent*offset,line_dims,sill)
 # Window has a readable low-profile painted stone lip, never a new object
 # to collide with. It occupies the same sealed wall in the collision plan.
 var lip_dims:=Vector3(.76,.014,.040) if x_wall else Vector3(.040,.014,.76)
 _pile(side+backwards*(width*.5+.018)+Vector3.DOWN*.105,lip_dims,sill)
 var room_depth:=1.38 if Layout.zone(c-d)==Layout.zone(c) else .88
 var orientation:=Basis.looking_at(-backwards,Vector3.UP)
 var light_extent:=Basis.from_scale(Vector3(.43,1.,room_depth*.5))
 var light_origin:=Vector3(side.x,.012,side.z)+backwards*(width*.5+room_depth*.5)
 window_poses.append(Transform3D(orientation*light_extent,light_origin))

func _floor(room:Control,zone:int)->void:
 var patches:Array=Layout.ROOMS[zone] if zone<6 else [Layout.ENTRANCE_HALL] if zone==HALL else [Layout.PORCH]
 var color:=str(FLOOR_TINT[zone])
 var m:=_mat("#"+color,.87)
 m.uv1_triplanar=true;m.uv1_scale=Vector3.ONE*.54
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 floor_mats.append(m);floor_ids.append("")
 var result:Array[MeshInstance3D]=[]
 for patch:Rect2i in patches:
  var centre:=Vector2(patch.position)+Vector2(patch.size)*.5
  var slab:=_box(Vector3(centre.x,-.059,centre.y),Vector3(patch.size.x,.11,patch.size.y),m)
  result.append(slab)
  if zone==OFFICE:paths.append(slab)
 floor_nodes[zone]=result

func _build(room:Control)->void:
 for zone in 8:_floor(room,zone)
 var wood:=_mat("#624734")
 var oak:=_mat("#ab8256",.68)
 var foundation:=_mat("#4c3e31",.91)
 var brass:=_mat("#aa905a",.39)
 glass_mat=_mat("#87bbc0",.35)
 glass_mat.emission_enabled=true;glass_mat.emission=Color("#9ac6bd")
 var room_walls:Array[StandardMaterial3D]=[]
 var skin:Dictionary=room.residence_theme
 for tint:String in WALL_PALETTES:
  var wall:=_mat("#"+tint,.83)
  if not skin.is_empty():wall.albedo_color=wall.albedo_color.lerp(Color(str(skin.wall)),.71)
  room_walls.append(wall)
 if not skin.is_empty():
  wood.albedo_color=Color(str(skin.wall))
  oak.albedo_color=Color(str(skin.ink))
  brass.albedo_color=Color(str(skin.accent))
  glass_mat.emission=Color(str(skin.accent)).lightened(.25)

 # Build each wall from exactly the HomeRoom's cell-to-cell edge. Outside
 # and inside widths are exactly its collision walls, including corner caps.
 for y in 13:
  for x in 21:
   var c:=Vector2i(x,y)
   var zone:=Layout.zone(c)
   if zone<0:continue
   for d:Vector2i in Layout.SIDES:
    var n:=c+d
    if Layout.connects(c,n):continue
    var outer:=not Layout.is_walkable(n)
    if not outer and d in [Vector2i.LEFT,Vector2i.UP]:continue
    if c in [Vector2i(10,12),Vector2i(11,12)] and d==Vector2i.DOWN:continue
    var side:=_p(c,.13)+Vector3(d.x,0,d.y)*.5
    var width:float=(room.EXTERIOR_WIDTH if outer else room.WALL_WIDTH)/room.SIZE
    var is_window:=[c,d] in Layout.WINDOWS
    var dims:=Vector3(1.+width,.26,width) if d.x==0 else Vector3(width,.26,1.+width)
    wall_spans.append(Rect2(Vector2(side.x-dims.x*.5,side.z-dims.z*.5),Vector2(dims.x,dims.z)))
    _pile(side-Vector3.UP*.107,Vector3(dims.x,.047,dims.z),foundation)
    _pile(side,dims*Vector3(1.,.53 if is_window else 1.,1.),room_walls[zone])
    if is_window:_window(c,d,side,width,oak,glass_mat)
    else:
     _pile(side+Vector3.UP*.135,dims*Vector3(1.,.087,1.),wood)
     var trim_dims:=Vector3(dims.x,.026,width*.55) if d.x==0 else Vector3(width*.55,.026,dims.z)
     if not low_quality:_pile(side+Vector3.UP*.154,trim_dims,oak)
 for pair:Array in Layout.CONNECTIONS:
  var a:Vector2i=pair[0];var b:Vector2i=pair[1]
  var side:=(_p(a,.021)+_p(b,.021))*.5
  var across:=Vector3(.89,.026,.096) if a.x==b.x else Vector3(.096,.026,.89)
  _pile(side,across,brass)
  thresholds.append({"position":side,"a":a,"b":b})
 var runner:=_mat("#525a4b",.92)
 var binding:=_mat("#c1a77a",.91)
 var mat_center:=Vector3(10.98,.032,11.09)
 _pile(mat_center,Vector3(1.64,.025,1.23),runner)
 for direction in [-1,1]:
  _pile(mat_center+Vector3(direction*.746,.016,0),Vector3(.035,.008,1.12),binding)
  _pile(mat_center+Vector3(0,.016,direction*.555),Vector3(1.51,.008,.037),binding)
 _batch_geometry()
 for row:Array in LIGHTS:
  var lamp:=OmniLight3D.new()
  lamp.position=row[0];lamp.light_color=Color("#"+str(row[1]))
  lamp.light_energy=.67;lamp.omni_range=row[2];lamp.omni_attenuation=1.45
  stage.add_child(lamp);lamp_nodes.append(lamp)
 var spill_shader:=Shader.new()
 spill_shader.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; uniform float strength=.3; void fragment(){float x=abs(UV.x-.5);float v=UV.y;float edge=1.0-smoothstep(.35,.49,x);float fade=smoothstep(.05,.45,v)*(1.0-smoothstep(.59,.98,v));float bars=1.0-.27*(1.0-smoothstep(.016,.040,abs(x-.19)));ALBEDO=vec3(.88,.82,.66);ALPHA=edge*fade*bars*strength;}"
 window_glow=ShaderMaterial.new();window_glow.shader=spill_shader
 var projection:=MultiMesh.new();projection.transform_format=MultiMesh.TRANSFORM_3D;projection.mesh=PlaneMesh.new()
 projection.instance_count=window_poses.size()
 for index in window_poses.size():projection.set_instance_transform(index,window_poses[index])
 var placement:=MultiMeshInstance3D.new()
 placement.multimesh=projection;placement.material_override=window_glow;stage.add_child(placement);draw_groups+=1
 # Footprint-local soft contact shadow for the current editable furniture.
 # No mesh rises above the floor, so it never reads as a new obstacle.
 var plane:=PlaneMesh.new()
 var shade:=Shader.new()
 shade.code="shader_type spatial; render_mode unshaded,cull_disabled,depth_draw_never; void fragment(){float e=max(abs(UV.x-.5),abs(UV.y-.5));ALBEDO=vec3(.04,.034,.027);ALPHA=.21*(1.0-smoothstep(.275,.50,e));}"
 var brush:=ShaderMaterial.new();brush.shader=shade
 furniture_shadow=MultiMeshInstance3D.new();furniture_shadow.material_override=brush
 var frames:=MultiMesh.new();frames.transform_format=MultiMesh.TRANSFORM_3D;frames.mesh=plane
 furniture_shadow.multimesh=frames;stage.add_child(furniture_shadow);draw_groups+=1

func _set_surfaces(room:Control)->void:
 var palette:Array=room.residence_theme.get("floor",FLOOR_DEFAULTS)
 for zone in 8:
  var id:String=str(room.state.floors.get(zone,palette[zone])) if zone<6 else str(palette[zone])
  if id==floor_ids[zone]:continue
  floor_ids[zone]=id
  var m:=floor_mats[zone]
  m.albedo_texture=room._floor_art(id)
  m.albedo_color=Color("#"+FLOOR_TINT[zone]) if m.albedo_texture!=null else Catalogue.FLOORS.get(id,{}).get("color",Color("#92735a"))
 request_floor=false

func furniture_changed()->void:request_furniture=true
func floors_changed()->void:request_floor=true

func _set_furniture(room:Control)->void:
 var mm:=furniture_shadow.multimesh
 shadow_plan.clear()
 mm.instance_count=room.state.placed.size()
 for i in room.state.placed.size():
  var item:Dictionary=room.state.placed[i]
  var footprint:=Layout.footprint(item.id,item.cell,item.get("rot",0))
  var centre:=Vector2(footprint.position)+Vector2(footprint.size)*.5
  var dim:=Vector2(footprint.size)*.48
  var pose:=Transform3D(Basis.from_scale(Vector3(dim.x,1.,dim.y)),Vector3(centre.x,.018,centre.y))
  shadow_plan.append(pose)
  mm.set_instance_transform(i,pose)
 request_furniture=false

func _shade_sun(sun_slot:int)->void:
 var phase:=float(sun_slot*8)
 var dayrise:=smoothstep(Life.OPEN-58.,Life.OPEN+34.,phase)
 var evening:=smoothstep(Life.CLOSE-58.,Life.CLOSE+38.,phase)
 var day_weight:=dayrise*(1.-evening)
 var light_cast:=Color("#a8bdde").lerp(Color("#f6e1bd"),day_weight).lerp(Color("#ffc88b"),evening*dayrise*.36)
 daylight.light_color=light_cast
 daylight.light_energy=lerpf(.30,.84,day_weight)
 daylight.rotation_degrees=Vector3(-50,-46+124.*day_weight,0)
 env.ambient_light_energy=lerpf(.64,.83,day_weight)
 env.ambient_light_color=Color("#d0c0b3").lerp(Color("#ece4cf"),day_weight)
 glass_mat.emission_energy_multiplier=lerpf(.33,.79,day_weight)
 window_glow.set_shader_parameter("strength",lerpf(.09,.32,day_weight))
 for lamp:OmniLight3D in lamp_nodes:lamp.light_energy=lerpf(.88,.38,day_weight)
 last_sun=sun_slot

func setup(room:Control,low:bool)->void:
 low_quality=low
 name="HomeArchitectureCutaway"
 show_behind_parent=true
 expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 mouse_filter=MOUSE_FILTER_IGNORE
 vp=SubViewport.new();vp.own_world_3d=true;vp.transparent_bg=true
 vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
 vp.msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_2X
 add_child(vp)
 texture=vp.get_texture()
 SceneResolution.watch(self,vp,true)
 stage=Node3D.new();vp.add_child(stage)
 var world_env:=WorldEnvironment.new();stage.add_child(world_env)
 env=Environment.new();world_env.environment=env
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 daylight=DirectionalLight3D.new();stage.add_child(daylight)
 daylight.shadow_enabled=not low_quality
 daylight.directional_shadow_max_distance=26.
 camera=Camera3D.new();stage.add_child(camera)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.near=.05;camera.far=26.;camera.current=true
 _build(room)
 cellar_hatch=preload("res://assets/basement/sump_hatch.scn").instantiate()
 cellar_hatch.position=_p(room.cellar_hatch_cell(),.006)
 stage.add_child(cellar_hatch)

func sync(room:Control,origin:Vector2,unit:float)->void:
 var hidden:bool=room.editing or room.suspended
 if hidden!=last_hidden:
  visible=not hidden
  last_hidden=hidden
 if hidden or room.size.y<2.:return
 if is_instance_valid(cellar_hatch):cellar_hatch.position=_p(room.cellar_hatch_cell(),.006)
 var centre:Vector2=(room.room_view.affine_inverse()*(room.size*.5)-origin)/unit
 var zoom:float=room.room_view.get_scale().x
 var sun_slot:=floori(fposmod(room.game.strategy.state.time,Life.DAY)/8.)
 var threshold:=.32/maxf(1.,unit*zoom)
 var involved:=request_floor or request_furniture or last_sun!=sun_slot or room.size!=last_extent or zoom!=last_zoom or centre.distance_to(last_center)>threshold
 if not involved:return
 if request_floor:_set_surfaces(room)
 if request_furniture:_set_furniture(room)
 if last_sun!=sun_slot:_shade_sun(sun_slot)
 if room.size!=last_extent:
  last_extent=room.size;size=room.size
 var eye:=Vector3(centre.x,11.0,centre.y)
 camera.transform=Transform3D(Basis.looking_at(Vector3.DOWN,Vector3.FORWARD),eye)
 camera.size=room.size.y/(unit*zoom)
 var projection_half:=room.size/(unit*zoom)*.5
 _visibility(Rect2(centre-projection_half,projection_half*2.))
 last_center=centre;last_zoom=zoom
 render_requests+=1
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
