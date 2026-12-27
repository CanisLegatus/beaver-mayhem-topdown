extends MultiMeshInstance2D
## Street-only decals: one unshaded additive batch, no lights/shadows or per-car nodes.
## +X points forward; transforms are in world units.
const MAX_BEAMS:=9
const LOBES_PER_CAR:=2
const LOW_BEAM_CAP:=1
const LOW_REACH:=138.0
const HIGH_REACH:=222.0
const LOW_RADIUS_SQ:=435.0*435.0
const EDGE_MARGIN:=24.0
const QUAD:=Rect2(-.5,-.5,1.0,1.0)
const NPC_TINT:=Color(1.,.90,.75,.93)
const OWNED_TINT:=Color(.93,.97,1.,1.)
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const Lamps=preload("res://scripts/transit/street_lamps.gd")
# Front pools gain radiance; the shared atlas, cut-off, geometry, culling
# and original tail lamp modulation stay identical. Front tint is pale
# (green >= .9), rear tint is red (green .14), regardless of brake.
const FRONT_LIGHT_GAIN:=1.65
static var _beam_shader:Shader
static var _atlas:Texture2D
var game
var considered:=0
var culled:=0
var dropped:=0
var count:=0
var lobe_count:=0
var _last_pose:Array[Transform2D]=[]
var _last_tint:=PackedColorArray()

func setup(owner:Node)->void:
 game=owner
 name="StreetHeadlights"
 z_index=13 # Above pavement, below traffic and roofs.
 process_priority=24
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 if _beam_shader==null:
  _beam_shader=Shader.new()
  _beam_shader.code="shader_type canvas_item; render_mode unshaded, blend_add; uniform float front_gain=1.65; void fragment(){ COLOR.a *= mix(1.0, front_gain, step(0.5,COLOR.g)); }"
 var m:=ShaderMaterial.new()
 m.shader=_beam_shader
 m.set_shader_parameter("front_gain",FRONT_LIGHT_GAIN)
 material=m
 if _atlas==null:_atlas=_beam_atlas()
 texture=_atlas
 _last_pose.resize(MAX_BEAMS*LOBES_PER_CAR)
 _last_tint.resize(MAX_BEAMS*LOBES_PER_CAR)
 multimesh=MultiMesh.new()
 multimesh.transform_format=MultiMesh.TRANSFORM_2D
 multimesh.use_colors=true
 multimesh.mesh=_beam_mesh()
 multimesh.instance_count=MAX_BEAMS*LOBES_PER_CAR
 multimesh.visible_instance_count=0

func beam_cap()->int:return LOW_BEAM_CAP if game.low_quality else MAX_BEAMS

func _process(_dt:float)->void:
 count=0;lobe_count=0;considered=0;culled=0;dropped=0
 if not is_visible_in_tree() or not is_instance_valid(game.camera) or not is_instance_valid(game.atmosphere):
  _sync_count()
  return
 if not is_instance_valid(game.strategy):
  _sync_count()
  return
 var strength:=Lamps.night_strength(game)
 if strength<.005:
  _sync_count()
  return
 if self_modulate.a!=strength:self_modulate.a=strength
 var low:bool=game.low_quality
 var reach:=LOW_REACH if low else HIGH_REACH
 var half:Vector2=game.get_viewport_rect().size/(2.*game.camera.zoom.abs())
 var inverse:=global_transform.affine_inverse()
 var center:Vector2=game.camera.get_screen_center_position()
 var visible:Rect2=Rect2(center-half,2.*half).grow(EDGE_MARGIN)
 var own=game.personal_car
 if is_instance_valid(own) and own.is_visible_in_tree() and own.driving and not own.wrecked:
  # Occupied stationary and reversing vehicles still shine from the front.
  considered+=1
  _place(inverse*own.global_transform,Vector2.ZERO,0.,own.ride_dimensions.x,own.ride_dimensions.y,reach,low,OWNED_TINT,own.rear_brake_signal(),inverse*visible)
 # Only one low source; skip even walking the NPC pool if the player beam won.
 if low and count==LOW_BEAM_CAP:
  _sync_count()
  return
 var traffic=game.street_traffic
 if not is_instance_valid(traffic) or not traffic.is_visible_in_tree():
  _sync_count()
  return
 var to_world:Transform2D=traffic.global_transform
 var to_batch:=inverse*to_world
 var batch_visible:=inverse*visible
 var traffic_visible:Rect2=to_world.affine_inverse()*visible
 var center_local:Vector2=to_world.affine_inverse()*center
 # Exclude far sources before taking any angles or forming optical transforms.
 # Inflation allows a nose just outside view to light a nearby visible road.
 var coarse_visible:=traffic_visible.grow(reach+56.0)
 var nearest:Traffic.Car=null
 var nearest_dist:=INF
 for car:Traffic.Car in traffic.cars:
  if car.parked:continue
  considered+=1
  if not coarse_visible.has_point(car.pos):
   culled+=1
   continue
  if not low:
   if count==MAX_BEAMS:dropped+=1
   else:_place(to_batch,car.pos,car.angle,car.width,car.length,reach,low,NPC_TINT,car.brake_on(),batch_visible)
   continue
  var dist:=car.pos.distance_squared_to(center_local)
  if dist>LOW_RADIUS_SQ:
   culled+=1
   continue
  if dist<nearest_dist:
   nearest=car;nearest_dist=dist
 if low:
  var selected:=int(nearest!=null)
  dropped=considered-culled-count-selected
  # The traffic array's running cars keep their light while queued at zero speed.
  if nearest!=null:_place(to_batch,nearest.pos,nearest.angle,nearest.width,nearest.length,reach,true,NPC_TINT,nearest.brake_on(),batch_visible)
 _sync_count()

func _sync_count()->void:
 if multimesh.visible_instance_count!=lobe_count:multimesh.visible_instance_count=lobe_count

func _place(space:Transform2D,source:Vector2,yaw:float,width:float,length:float,reach:float,low:bool,tint:Color,braking:bool,visible:Rect2)->void:
 var forward:=Vector2.from_angle(yaw)
 var side:=Vector2(-forward.y,forward.x)
 var nose:=source+forward*length*Lamps.FRONT_OFFSET
 var spread:=width+57.0 if low else width+83.0
 var front:=space*Transform2D(forward*reach,side*spread,nose+forward*(reach*.5))
 var tail:=source-forward*length*Lamps.REAR_OFFSET
 var rear_reach:=19. if low else 26.
 if braking:rear_reach*=1.12
 var back:=space*Transform2D(-forward*rear_reach,-side*(width*.91+6.),tail-forward*rear_reach*.5)
 var front_visible:=(front*QUAD).intersects(visible)
 var back_visible:=(back*QUAD).intersects(visible)
 if not (front_visible or back_visible):
  culled+=1
  return
 if front_visible:_lobe(front,tint)
 if back_visible:_lobe(back,Color(1.,.14,.08,.54 if braking else .18))
 count+=1

func _lobe(optical:Transform2D,tint:Color)->void:
 # Both ends share one additive batch and the existing tapered texture.
 if _last_pose[lobe_count]!=optical:
  _last_pose[lobe_count]=optical
  multimesh.set_instance_transform_2d(lobe_count,optical)
 if _last_tint[lobe_count]!=tint:
  _last_tint[lobe_count]=tint
  multimesh.set_instance_color(lobe_count,tint)
 lobe_count+=1

static func _beam_mesh()->ArrayMesh:
 # Taper the nose and tail, so the transparent corners are not even rasterized.
 var v:=PackedVector3Array([Vector3(-.5,-.40,0.),Vector3(.09,-.5,0.),
  Vector3(.5,-.48,0.),Vector3(.5,.48,0.),Vector3(.09,.5,0.),Vector3(-.5,.40,0.)])
 var uv:=PackedVector2Array()
 for point:Vector3 in v:uv.append(Vector2(point.x+.5,point.y+.5))
 var out:=[];out.resize(Mesh.ARRAY_MAX)
 out[Mesh.ARRAY_VERTEX]=v
 out[Mesh.ARRAY_TEX_UV]=uv
 out[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,5,1,4,5,1,2,4,2,3,4])
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
 return mesh

static func _beam_atlas()->Texture2D:
 # An authoring-time iso-illuminance approximation, not calibrated lux.
 # HELLA low-beam road distribution and IIHS actual track photos: near
 # sources overlap into a wide central pool; far cutoff fades on the road
 # (unlike a hard aiming-screen cutoff). No opaque cone or airborne rays.
 var size:=Vector2i(128,64)
 var image:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
 for x in size.x:
  var t:=float(x)/float(size.x-1)
  var center:=lerpf(.142,.075,smoothstep(.03,.62,t))
  var sigma:=lerpf(.055,.218,smoothstep(.015,.75,t))
  var onset:=smoothstep(0.,.065,t)
  var falloff:=exp(-2.2*t)*(1.-smoothstep(.48,1.,t))
  for y in size.y:
   var lateral:=float(y)/float(size.y-1)-.5
   var left:=exp(-.5*pow((lateral-center)/sigma,2.))
   var right:=exp(-.5*pow((lateral+center)/sigma,2.))
   var edge:=1.-smoothstep(.32,.49,absf(lateral))
   var alpha:=.34*onset*falloff*minf(1.0,(left+right)*.70)*edge
   image.set_pixel(x,y,Color(1.,1.,1.,alpha))
 return ImageTexture.create_from_image(image)
