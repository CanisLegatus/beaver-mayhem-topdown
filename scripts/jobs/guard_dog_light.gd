extends Node3D
## Cheap local side-wall bounce and soft contact grounding. No render
## target, extra environment pass, shadow map, or outdoor light changes.
const PATCH:=Vector3(-1.17,.92,-2.31)
const SHADOW:="""
shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,shadows_disabled,fog_disabled;
uniform float strength = 0.18;
void fragment() {
 vec2 uv=(UV-vec2(0.5))*2.0;
 float r=dot(uv,uv);
 ALBEDO=vec3(0.035,0.024,0.016);
 ALPHA=(1.0-smoothstep(0.02,0.96,r))*exp(-r*1.6)*strength;
}
"""
var source:OmniLight3D
var contact:MeshInstance3D
var contact_material:ShaderMaterial
var reduced:=false
var dog:Node3D
var bed_position:Vector3
var last_pos:=Vector3.INF
var last_pose:=&""
var last_yaw:=INF

func setup(actor:Node3D,small_profile:bool,bed_mark:Vector3)->void:
 dog=actor;reduced=small_profile;bed_position=bed_mark
 source=OmniLight3D.new();source.name="CoolSideBounce"
 source.position=PATCH
 source.shadow_enabled=false
 source.omni_range=1.13
 source.omni_attenuation=1.28
 source.light_specular=.22
 source.light_cull_mask=1<<17
 add_child(source)
 contact=MeshInstance3D.new();contact.name="ZhuchkaContact"
 var quad:=QuadMesh.new();quad.size=Vector2(.44,.275)
 contact.mesh=quad;contact.rotation.x=-PI*.5
 contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var shader:=Shader.new();shader.code=SHADOW
 contact_material=ShaderMaterial.new();contact_material.shader=shader
 contact.material_override=contact_material
 add_child(contact)
 update_value(false,.5)

func update_value(desk_enabled:bool,darkness:float,powered:=true)->void:
 if not is_instance_valid(source):return
 source.light_color=Color("#b7c8ce").lerp(Color("#87aad1"),darkness)
 source.light_energy=lerpf(.26,.185,darkness)*(1.12 if not desk_enabled else .92) if powered else 0.
 source.visible=powered and not reduced
 _update_contact()

func _process(_dt:float)->void:
 if not visible:return
 _update_contact()

func _update_contact()->void:
 if not is_instance_valid(dog) or not is_instance_valid(contact):return
 var p:=dog.position
 var pose:=StringName(dog.get("pose_name"))
 if p.is_equal_approx(last_pos) and pose==last_pose and is_equal_approx(last_yaw,dog.rotation.y):return
 last_pos=p;last_pose=pose;last_yaw=dog.rotation.y
 var rest:=pose in [&"lying",&"sleeping",&"settle"]
 var bed:=Vector2(p.x-bed_position.x,p.z-bed_position.z).length()<.09
 contact.position=Vector3(p.x,.040 if bed else .035,p.z)
 contact.rotation.y=dog.rotation.y
 contact.scale=Vector3(1.09 if rest else .87,.92 if rest else .83,1.)
 contact_material.set_shader_parameter("strength",.245 if rest else .205)
