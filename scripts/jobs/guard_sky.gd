extends Node3D
## One unshaded backdrop, two small emissive bodies; no cubemap rebuilds.
const Watch=preload("res://scripts/jobs/guard_night.gd")
var gradient:ShaderMaterial
var sun:MeshInstance3D
var moon:MeshInstance3D
var cloud_cover:=0.

func setup()->void:
 var dome:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=Vector2(112,60)
 dome.mesh=quad;dome.position=Vector3(0,16,-61)
 gradient=ShaderMaterial.new();var shader:=Shader.new()
 shader.code="shader_type spatial; render_mode unshaded,cull_disabled; uniform float cloud_cover=0.0; uniform vec4 horizon : source_color; uniform vec4 zenith : source_color; void fragment(){ ALBEDO=mix(mix(zenith.rgb,horizon.rgb,smoothstep(.08,.81,UV.y)),vec3(.113,.145,.188),cloud_cover*.69); }"
 gradient.shader=shader;dome.material_override=gradient;dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(dome)
 sun=_body(.95,Color("#ffd098"));moon=_body(.74,Color("#c8d6ed"))
 update_sky(0.)

func _body(radius:float,color:Color)->MeshInstance3D:
 var n:=MeshInstance3D.new();var mesh:=SphereMesh.new()
 mesh.radius=radius;mesh.height=radius*2.;mesh.radial_segments=16;mesh.rings=8
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=color
 n.mesh=mesh;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(n);return n

func update_sky(seconds:float)->Vector3:
 var m:=780.*clampf(seconds/Watch.DURATION,0.,1.)
 var twilight:=smoothstep(20.,157.,m)
 var dawn:=smoothstep(530.,750.,m)
 gradient.set_shader_parameter("horizon",Color("#c59575").lerp(Color("#243858"),twilight).lerp(Color("#eac2a0"),dawn))
 gradient.set_shader_parameter("zenith",Color("#525f74").lerp(Color("#101e38"),twilight).lerp(Color("#718caa"),dawn))
 var dusk_path:=clampf(m/105.,0.,1.)
 var dawn_path:=clampf((m-560.)/220.,0.,1.)
 sun.position=Vector3(lerpf(-11.,-19.,dusk_path),lerpf(9.,-2.,dusk_path),-58) if m<390. else Vector3(lerpf(17.,8.,dawn_path),lerpf(-2.,13.,dawn_path),-58)
 sun.visible=(m<105. or m>560.) and cloud_cover<.68
 var arc:=clampf((m-93.)/492.,0.,1.)
 moon.position=Vector3(lerpf(-20.,20.,arc),sin(arc*PI)*13.2-.60,-57)
 moon.visible=m>93. and m<585. and cloud_cover<.68
 return sun.position.lerp(moon.position,twilight*(1.-dawn))

func apply_cloud_cover(value:float)->void:
 cloud_cover=value;gradient.set_shader_parameter("cloud_cover",value)
