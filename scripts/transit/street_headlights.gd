extends MultiMeshInstance2D
## Street-only decals: one unshaded additive batch, no lights/shadows or per-car nodes.
## +X points forward; transforms are in world units.
const MAX_BEAMS:=9
const LOW_BEAM_CAP:=1
const LOW_REACH:=63.0
const HIGH_REACH:=164.0
const LOW_RADIUS_SQ:=435.0*435.0
const EDGE_MARGIN:=24.0
const QUAD:=Rect2(-.5,-.5,1.0,1.0)
const NPC_TINT:=Color(1.,.90,.74,.92)
const OWNED_TINT:=Color(.93,.97,1.,.98)
const Traffic=preload("res://scripts/transit/street_traffic.gd")
const Atmosphere=preload("res://scripts/systems/atmosphere.gd")
const Civil=preload("res://scripts/strategy/civilian_life.gd")
static var _atlas:Texture2D
var game
var considered:=0
var culled:=0
var dropped:=0
var count:=0
var _last_pose:Array[Transform2D]=[]
var _last_tint:=PackedColorArray()

func setup(owner:Node)->void:
 game=owner
 name="StreetHeadlights"
 z_index=13 # Above pavement, below traffic and roofs.
 process_priority=24
 texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 var m:=CanvasItemMaterial.new()
 m.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
 m.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
 material=m
 if _atlas==null:_atlas=_beam_atlas()
 texture=_atlas
 _last_pose.resize(MAX_BEAMS)
 _last_tint.resize(MAX_BEAMS)
 multimesh=MultiMesh.new()
 multimesh.transform_format=MultiMesh.TRANSFORM_2D
 multimesh.use_colors=true
 multimesh.mesh=_beam_mesh()
 multimesh.instance_count=MAX_BEAMS
 multimesh.visible_instance_count=0

func beam_cap()->int:return LOW_BEAM_CAP if game.low_quality else MAX_BEAMS

func _process(_dt:float)->void:
 count=0;considered=0;culled=0;dropped=0
 if not is_visible_in_tree() or not is_instance_valid(game.camera) or not is_instance_valid(game.atmosphere):
  _sync_count()
  return
 if not is_instance_valid(game.strategy):
  _sync_count()
  return
 var hour:=fposmod(game.strategy.state.time+Civil.OPEN,Civil.DAY)*24.0/Civil.DAY
 var tint:=Color.WHITE
 for i in range(Atmosphere.HOURS.size()-1):
  if hour<=Atmosphere.HOURS[i+1]:
   tint=Atmosphere.TINTS[i].lerp(Atmosphere.TINTS[i+1],smoothstep(Atmosphere.HOURS[i],Atmosphere.HOURS[i+1],hour));break
 var strength:=smoothstep(.15,.43,1.0-maxf(tint.r,maxf(tint.g,tint.b)))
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
  _place(inverse*own.global_transform,Vector2.ZERO,0.,own.BODY_WIDTH,own.BODY_LENGTH,reach,low,OWNED_TINT,inverse*visible)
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
  considered+=1
  if not coarse_visible.has_point(car.pos):
   culled+=1
   continue
  if not low:
   if count==MAX_BEAMS:dropped+=1
   else:_place(to_batch,car.pos,car.angle,car.width,car.length,reach,low,NPC_TINT,batch_visible)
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
  if nearest!=null:_place(to_batch,nearest.pos,nearest.angle,nearest.width,nearest.length,reach,true,NPC_TINT,batch_visible)
 _sync_count()

func _sync_count()->void:
 if multimesh.visible_instance_count!=count:multimesh.visible_instance_count=count

func _place(space:Transform2D,source:Vector2,yaw:float,width:float,length:float,reach:float,low:bool,tint:Color,visible:Rect2)->void:
 var forward:=Vector2.from_angle(yaw)
 var side:=Vector2(-forward.y,forward.x)
 var nose:=source+forward*length*.44
 var spread:=width*.62+10.0 if low else width+34.0
 var optical:=space*Transform2D(forward*reach,side*spread,nose+forward*(reach*.5))
 if not (optical*QUAD).intersects(visible):
  culled+=1
  return
 # No buffer rebuild or setter when a car is stationary in the same slot.
 if _last_pose[count]!=optical:
  _last_pose[count]=optical
  multimesh.set_instance_transform_2d(count,optical)
 if _last_tint[count]!=tint:
  _last_tint[count]=tint
  multimesh.set_instance_color(count,tint)
 count+=1

static func _beam_mesh()->ArrayMesh:
 # Taper the nose and tail, so the transparent corners are not even rasterized.
 var v:=PackedVector3Array([Vector3(-.5,-.19,0.),Vector3(.09,-.5,0.),
  Vector3(.5,-.38,0.),Vector3(.5,.38,0.),Vector3(.09,.5,0.),Vector3(-.5,.19,0.)])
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
 var size:=Vector2i(64,32)
 var image:=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
 for x in size.x:
  var reach:=float(x)/float(size.x-1)
  var spread:=lerpf(.18,.48,minf(1.,reach/.59))
  if reach>.59:spread=lerpf(.48,.37,(reach-.59)/.41)
  var envelope:=smoothstep(0.,.065,reach)*(1.-smoothstep(.17,1.,reach))
  for y in size.y:
   var lateral:=absf(float(y)/float(size.y-1)-.5)
   var alpha:=envelope*(1.-smoothstep(spread*.23,spread,lateral))
   image.set_pixel(x,y,Color(1.,.98,.93,alpha))
 return ImageTexture.create_from_image(image)
