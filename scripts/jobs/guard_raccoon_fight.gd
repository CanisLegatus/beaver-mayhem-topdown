extends Node3D
## A short, spatial, cartoon brawl projected onto the actual two actors.
## The state machine still owns the fight's target and consequences. This
## only owns choreography, dust and easing; it cannot change inventories.
const PUFF_SHADER:= """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec3 tint = vec3(0.62, 0.56, 0.47);
uniform float opacity : hint_range(0,1) = 1.0;
uniform float phase = 0.0;
uniform float identity = 0.0;
void fragment() {
 vec2 p = (UV - vec2(0.5)) * 2.0;
 float a = atan(p.y, p.x);
 float radius = length(p);
 // Irregular, overlapping billowing silhouettes, not discs or balls.
 float outline = 0.75 + 0.088 * sin(a * 5.0 + identity + phase * .8)
                         + 0.043 * sin(a * 9.0 - identity * 1.7)
                         + 0.030 * sin(a * 13.0 + phase);
 float edge = 1.0 - smoothstep(outline - .11, outline + .04, radius);
 float scallop = .5 + .5 * sin(a * 5.0 + identity + phase * .8);
 float lighting = clamp(.68 + .28 * p.y + .15 * (1.0 - radius) + .05 * scallop, .40, 1.12);
 float rim = smoothstep(outline - .14, outline-.045,radius);
 ALBEDO = tint * lighting * mix(1.0,.73,rim);
 ALPHA = edge * opacity * (.90 - .12 * smoothstep(.10,.55,radius));
}
"""
const SPARK_SHADER:= """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec3 tint = vec3(.90,.73,.40);
uniform float opacity : hint_range(0,1) = 0.0;
void fragment() {
 vec2 p = (UV-vec2(.5))*2.0;
 float a=atan(p.y,p.x);
 float r=length(p);
 float q=.28+.38*pow(max(0.0,cos(a*5.0)),2.0);
 float cut=1.0-smoothstep(q-.035,q+.025,r);
 ALBEDO=tint;
 ALPHA=cut*opacity;
}
"""
const DUST_COUNT:=10
const LOW_DUST_COUNT:=6
const IMPACT_COUNT:=3
const ENTER_SECS:=.27
const FADE_SECS:=.32
const BASE_RADIUS:=.27
var active:=false
var target_id:=-1
var age:=0.
var cloud_fade:=0.
var center:=Vector3.ZERO
var start_dog:=Vector3.ZERO
var start_raccoon:=Vector3.ZERO
var start_dog_yaw:=0.
var start_raccoon_yaw:=0.
var angle_start:=0.
var puffs:Array[MeshInstance3D]=[]
var sparkles:Array[MeshInstance3D]=[]
var fade_opacity:=0.
var last_pose:Dictionary={}

func setup(low_quality:bool=false)->void:
 name="RaccoonCartoonScuffle"
 var shader:=Shader.new();shader.code=PUFF_SHADER
 var impact:=Shader.new();impact.code=SPARK_SHADER
 var quad:=QuadMesh.new();quad.size=Vector2.ONE
 for i in LOW_DUST_COUNT if low_quality else DUST_COUNT:
  var card:=MeshInstance3D.new();card.name="DustPuff%02d"%i
  card.mesh=quad;card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  card.layers=1<<17
  var m:=ShaderMaterial.new();m.shader=shader
  m.set_shader_parameter("identity",float(i)*7.419)
  card.material_override=m
  add_child(card);puffs.append(card)
 for i in IMPACT_COUNT:
  var spark:=MeshInstance3D.new();spark.name="Impact%02d"%i
  spark.mesh=quad;spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  spark.layers=1<<17
  var m:=ShaderMaterial.new();m.shader=impact;spark.material_override=m
  add_child(spark);sparkles.append(spark)
 hide()

func begin(id:int,at:Vector3,dog_at:Vector3,raccoon_at:Vector3,dog_yaw:float,raccoon_yaw:float)->void:
 active=true;target_id=id;age=0.;cloud_fade=0.;fade_opacity=0.
 center=at;start_dog=dog_at;start_raccoon=raccoon_at
 start_dog_yaw=dog_yaw;start_raccoon_yaw=raccoon_yaw
 var offset:=dog_at-raccoon_at
 angle_start=atan2(offset.z,offset.x)
 last_pose={};show()

func stop()->int:
 var prior:=target_id
 if active:
  active=false;cloud_fade=FADE_SECS;fade_opacity=smoothstep(0.,ENTER_SECS,age)
 target_id=-1
 return prior

## Absolute rotations sampled as functions of time, never repeatedly added
## to the rendered actor. The two bodies orbit opposite one another.
static func motion(t:float,heading:float,origin:Vector3,dog_at:Vector3,raccoon_at:Vector3,dog_yaw:float,raccoon_yaw:float)->Dictionary:
 var blend:=smoothstep(0.,ENTER_SECS,t)
 var u:=heading+t*11.4+.22*sin(t*9.)
 var r:=BASE_RADIUS+.035*sin(t*13.0)
 var dir:=Vector3(cos(u),0.,sin(u))
 var dog_pos:=origin+dir*r+Vector3.UP*(.035+.06*pow(sin(t*13.),2.))
 var raccoon_pos:=origin-dir*(r+.035)+Vector3.UP*(.035+.13*pow(sin(t*12.+.8),2.))
 var dog_facing:=atan2(dir.z,-dir.x)+.40*sin(t*18.)
 var raccoon_facing:=atan2(-dir.x,-dir.z)+.49*sin(t*16.+.8)
 return {
  "dog_position":dog_at.lerp(dog_pos,blend),
  "raccoon_position":raccoon_at.lerp(raccoon_pos,blend),
  "dog_yaw":lerp_angle(dog_yaw,dog_facing,blend),
  "raccoon_yaw":lerp_angle(raccoon_yaw,raccoon_facing,blend),
  "dog_lean":Vector2(.31*sin(t*15.),.41*sin(t*10.+.5))*blend,
  "raccoon_lean":Vector2(.66*sin(t*14.+.9),.80*sin(t*17.+.5))*blend
 }

func step(dt:float,camera:Camera3D,light:float)->Dictionary:
 var delta:=clampf(dt,0.,.20)
 age+=delta
 if active:
  last_pose=motion(age,angle_start,center,start_dog,start_raccoon,start_dog_yaw,start_raccoon_yaw)
  fade_opacity=smoothstep(0.,ENTER_SECS,age)
 else:
  cloud_fade=maxf(0.,cloud_fade-delta)
  if cloud_fade<=0.:
   hide();return {}
  fade_opacity=cloud_fade/FADE_SECS
 if not is_instance_valid(camera):return last_pose if active else {}
 var cb:=camera.global_basis.orthonormalized()
 var color:=Color(.36,.315,.26).lerp(Color(.78,.735,.64),clampf(light,0.,1.))
 for i in puffs.size():
  var p:=puffs[i]
  var a:=float(i)*TAU/float(puffs.size())+age*(1.9+float(i%3)*.65)
  var lift:=.2+.22*float(i%3)+.09*sin(age*7.0+float(i))
  var radius:=.20+.075*sin(float(i)*2.7+age*6.)
  var pos:=center+Vector3(cos(a)*radius,lift,sin(a)*radius)
  var scale_v:=(.47+.12*sin(age*8.+float(i)*1.7))*(.5+.5*fade_opacity)
  var spin:=.22*sin(age*5.4+float(i)*2.)
  var basis:=cb*Basis(Vector3.BACK,spin)
  p.global_transform=Transform3D(basis.scaled(Vector3(scale_v,scale_v,scale_v)),pos)
  var m:=p.material_override as ShaderMaterial
  m.set_shader_parameter("opacity",fade_opacity*(.78+.12*sin(age*5.+float(i))))
  m.set_shader_parameter("phase",age*.7+float(i)*.1)
  m.set_shader_parameter("tint",Vector3(color.r,color.g,color.b))
 for i in sparkles.size():
  var spark:=sparkles[i]
  var f:=fposmod(age*2.7+float(i)*.381,1.)
  var o:=sin(f*PI)*fade_opacity if f<.58 else 0.
  var ang:=age*1.6+float(i)*TAU/float(sparkles.size())
  var pos:=center+Vector3(cos(ang)*(.34+.19*f),.46+.37*f,sin(ang)*(.34+.19*f))
  var scale_v:=.12+.05*(1.-f)
  spark.global_transform=Transform3D((cb*Basis(Vector3.BACK,ang)).scaled(Vector3.ONE*scale_v),pos)
  (spark.material_override as ShaderMaterial).set_shader_parameter("opacity",o*.83)
 return last_pose if active else {}
