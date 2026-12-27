extends SceneTree
# Same real beam geometry/texture/material on an asphalt-colored viewport.
# Direct native pixel comparison, not calibrated physical lux.
const Beam=preload("res://scripts/transit/street_headlights.gd")
var checks:=0
var failures:=0
func _initialize():go.call_deferred()
func check(ok,msg):
 checks+=1
 if not ok:failures+=1;printerr("FAIL HEADLIGHT_GAIN ",msg)
func sample(beam,viewport,material)->Image:
 beam.material=material
 viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
 await RenderingServer.frame_post_draw
 return viewport.get_texture().get_image()
func go():
 if DisplayServer.get_name()=="headless":print("HEADLIGHT_GAIN requires graphics");quit(2);return
 var vp:=SubViewport.new();vp.size=Vector2i(640,240);vp.disable_3d=true;root.add_child(vp)
 var road:=ColorRect.new();road.size=Vector2(vp.size);road.color=Color(.10,.10,.10);vp.add_child(road)
 var beam:=Beam.new();vp.add_child(beam);beam.setup(root);beam.set_process(false)
 beam._lobe(Transform2D(Vector2(222,0),Vector2(0,120),Vector2(200,120)),Beam.OWNED_TINT)
 beam._lobe(Transform2D(Vector2(-26,0),Vector2(0,-50),Vector2(460,120)),Color(1,.14,.08,.54))
 beam._sync_count()
 var newer=beam.material
 var old:=CanvasItemMaterial.new();old.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD;old.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
 var a:=await sample(beam,vp,old)
 var b:=await sample(beam,vp,newer)
 var base:=a.get_pixel(10,10)
 var old_sum:=0.;var new_sum:=0.;var tail_delta:=0.;var outside_delta:=0.;var samples:=0
 for y in range(vp.size.y):
  for x in range(vp.size.x):
   var ca:=a.get_pixel(x,y);var cb:=b.get_pixel(x,y)
   if x>=89 and x<=311 and ca.g>base.g+.015:
    old_sum+=ca.g-base.g;new_sum+=cb.g-base.g;samples+=1
   elif x>=440 and x<=480:tail_delta=maxf(tail_delta,absf(ca.r-cb.r))
   elif x<89 or x>311:outside_delta=maxf(outside_delta,absf(ca.g-cb.g))
 var ratio:=new_sum/maxf(.001,old_sum)
 check(samples>100 and ratio>1.5 and ratio<1.8,"front pool contribution increased")
 check(tail_delta<=1./255.,"same brake lamp red pixels")
 check(outside_delta<=1./255.,"no illumination outside existing beam footprint")
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):
   var dir:=arg.trim_prefix("capture=");DirAccess.make_dir_recursive_absolute(dir)
   a.save_png(dir+"/headlight-before.png");b.save_png(dir+"/headlight-after.png")
 print("HEADLIGHT_GAIN ",checks-failures,"/",checks," front_ratio=",ratio," pixels=",samples," rear_max_delta=",tail_delta," outside_delta=",outside_delta)
 quit(failures)
