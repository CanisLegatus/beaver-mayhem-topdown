extends RefCounted
## Cut tall *drawings*, never physical walls or actor visibility/interaction.
## A single short-range polar stencil is shared by the affected street roofs.
## Static geometry is sampled only while a loaded facade needs it; the work
## does not depend on population, projectiles, map size or number of facades.
const ShaderSource=preload("res://scripts/world/metropolis_reveal.gdshader")
const RAY_COUNT:=144
const RADIUS:=296.0
const MOVE_STEP:=12.0
const REQUEST_TTL_MS:=360
const NO_INTEREST:= -REQUEST_TTL_MS*2

var _query:=PhysicsRayQueryParameters2D.new()
var _directions:=PackedVector2Array()
var _ranges:Image
var _texture:ImageTexture
var _material:ShaderMaterial
var _requested_time:=NO_INTEREST
var _origin:=Vector2.INF
var _nav_revision:=-1
var _collider_check:=0.0

func material_for(bounds:Rect2,walker:Vector2)->ShaderMaterial:
 # Match the shader's ground projection. A minimap/paused world calls no
 # scene queries, and a distant street leaves the ordinary material intact.
 var projected:=walker-Vector2(0.,13.)
 var nearest:=projected.clamp(bounds.position,bounds.end)
 if nearest.distance_squared_to(projected)>=RADIUS*RADIUS:return null
 _requested_time=Time.get_ticks_msec()
 # Invalidate on a discontinuity (teleport, fast transport or scene swap).
 if not _origin.is_finite() or walker.distance_squared_to(_origin)>46.0*46.0:return null
 return _material

func step(space:PhysicsDirectSpaceState2D,walker:Vector2,nav_revision:int,dt:float)->void:
 # Catch-up can run several physics ticks for one rendered frame on weak
 # hardware. Expire by time rather than making the material flicker off.
 if Time.get_ticks_msec()-_requested_time>REQUEST_TTL_MS:
  _origin=Vector2.INF
  return
 _collider_check-=dt
 if _origin.is_finite() and walker.distance_squared_to(_origin)<MOVE_STEP*MOVE_STEP and nav_revision==_nav_revision and _collider_check>0.:
  return
 if _material==null:_init_stencil()
 _query.from=walker
 for i in RAY_COUNT:
  _query.to=walker+_directions[i]*RADIUS
  var hit:=space.intersect_ray(_query)
  var depth:=1.0 if hit.is_empty() else clampf(walker.distance_to(hit.position)/RADIUS,0.,1.)
  _ranges.set_pixel(i,0,Color(depth,0.,0.,1.))
 _texture.update(_ranges)
 _origin=walker
 _nav_revision=nav_revision
 _collider_check=.24
 _material.set_shader_parameter("sight_origin",walker)

func suspend()->void:
 _origin=Vector2.INF
 _requested_time=NO_INTEREST

func _init_stencil()->void:
 _directions.resize(RAY_COUNT)
 for i in RAY_COUNT:_directions[i]=Vector2.from_angle(TAU*float(i)/RAY_COUNT)
 _query.collision_mask=1 # Same geometry as Game.line_clear; no actor inference.
 _query.hit_from_inside=true
 _ranges=Image.create_empty(RAY_COUNT,1,false,Image.FORMAT_RGBA8)
 _texture=ImageTexture.create_from_image(_ranges)
 _material=ShaderMaterial.new()
 _material.shader=ShaderSource
 _material.set_shader_parameter("sight_ranges",_texture)
 _material.set_shader_parameter("sight_radius",RADIUS)
 _material.set_shader_parameter("ray_count",float(RAY_COUNT))
