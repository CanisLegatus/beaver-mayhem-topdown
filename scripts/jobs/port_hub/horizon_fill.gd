extends MeshInstance3D
## Ocean-haze continuation on the terminal camera only. Prevents the shared
## land sky, which intentionally darkens rays beneath the horizon, from drawing
## a black band between far-water cutoff and optical horizon. Real water and
## every nearer object still win the depth test, and upper sky is unchanged.
const Fill=preload("res://assets/jobs/port_hub/haze_below_horizon.gdshader")
func build()->void:
 var s:=SphereMesh.new();s.radius=147.;s.height=294.;s.radial_segments=40;s.rings=18
 mesh=s
 var m:=ShaderMaterial.new();m.shader=Fill;material_override=m
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 extra_cull_margin=180.
