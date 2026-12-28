extends SceneTree
const Budget=preload("res://scripts/jobs/guard_render_budget.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL sky budget: ",msg)
func _test()->void:
 var vp:=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(1280,720);root.add_child(vp)
 var scene:=Node3D.new();vp.add_child(scene)
 var cam:=Camera3D.new();scene.add_child(cam);cam.make_current()
 var sky:=GuardSky.new();scene.add_child(sky);sky.setup(false)
 ck(vp.size==Vector2i(1280,720),"setup preserves physical viewport extent")
 ck(sky.get_node("GuardStaticOcclusion").get_child_count()>=12 and vp.use_occlusion_culling,"real static occluders enabled per guard viewport")
 cam.fov=56.;cam.position=Vector3(1.50,1.56,-2.7);cam.look_at(Vector3(2.6,1.56,-2.7))
 ck(not Budget.sky_could_be_visible(cam),"closed solid side wall excludes sky")
 cam.position=Vector3(0.,1.56,-2.7);cam.look_at(Vector3(0.,1.56,-9.))
 ck(Budget.sky_could_be_visible(cam),"front window never falsely rejects sky")
 cam.look_at(Vector3(0.,1.56,2.))
 ck(Budget.sky_could_be_visible(cam),"rear door opening never falsely rejects sky")
 cam.look_at(Vector3(-2.,1.56,-4.40))
 ck(Budget.sky_could_be_visible(cam),"new front doorway never falsely rejects sky")
 cam.position=Vector3(0.,1.56,-5.7);cam.look_at(Vector3(-1.,1.56,-8.))
 ck(Budget.sky_could_be_visible(cam),"outdoors never defers sky atlas")
 sky.update_sky(380.,960.)
 var sunrise_or_set:=sky.solar_vector
 sky.apply_cloud_cover(.4,.1,2.,14.)
 ck(sky.solar_vector.is_equal_approx(sunrise_or_set) and sky.direct_transmittance(2.,.4)<.08,"same astronomical direction and cloud attenuation authority")
 var quarry_sky:=GuardSky.new();scene.add_child(quarry_sky);quarry_sky.setup(false,false)
 ck(not quarry_sky.cabin_profile and not quarry_sky.has_node("GuardStaticOcclusion"),"shared quarry atmosphere never gets cabin occluders/profile")
 print("Guard sky R14 ",checks-failures,"/",checks)
 quit(int(failures>0))
