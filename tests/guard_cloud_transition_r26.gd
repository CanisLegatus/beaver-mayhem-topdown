extends SceneTree
# Exercise the actual cloud cache scheduling (not renderer FPS or GPU time).
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
const Budget=preload("res://scripts/jobs/guard_render_budget.gd")
func _initialize()->void:_test.call_deferred()
func sweep(sky,seed_value:int,plan:Dictionary,begin:float,end:float)->Dictionary:
 var samples:=0;var full:=0;var tiles:=0;var pixels:=0;var widest:=0.
 var cover0:=Weather.snapshot(plan,begin).x
 var base:=0. if posmod(seed_value,4)==0 else 1.
 var target:=3. if plan.kind=="storm" else 2.
 sky.clock_seconds=begin
 sky.apply_cloud_cover(cover0,0.,lerpf(base,target,smoothstep(.015,.42,cover0)),float(seed_value%101))
 sky.refresh_clouds_now()
 for i in range(1,ceili((end-begin)/.09)+1):
  var now:=begin+.09*i
  var r:=Weather.snapshot(plan,now).x
  sky.clock_seconds=now
  var previous:float=sky.cached_time
  sky.apply_cloud_cover(r,0.,lerpf(base,target,smoothstep(.015,.42,r)),float(seed_value%101))
  if sky.cached_time==previous:continue
  samples+=1
  var w:float=sky.cloud_rect.size.x
  widest=maxf(widest,w)
  pixels+=int(w*sky.cloud_rect.size.y)
  if w==sky.cloud_view.size.x:full+=1
  else:tiles+=1
 return {"seed":seed_value,"kind":plan.kind,"full":full,"tiles":tiles,"updates":samples,"baked_pixels":pixels,"widest":widest,"atlas":str(sky.cloud_view.size),"steps":sky.cloud_bake.get_shader_parameter("cloud_steps")}
func _test()->void:
 var vp:=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(1280,720);root.add_child(vp)
 var scene:=Node3D.new();vp.add_child(scene)
 var cam:=Camera3D.new();scene.add_child(cam);cam.make_current()
 cam.position=Vector3(0,1.3,-2.7);cam.rotation=Vector3(-1.35,PI/2,0);cam.fov=55.;cam.force_update_transform()
 var sky=GuardSky.new();scene.add_child(sky);sky.setup(false,true)
 await process_frame
 if Budget.sky_could_be_visible(cam):printerr("FAIL hidden camera");quit(2);return
 var seeds:Array[int]=[]
 for i in range(0,200):
  var p:Dictionary=Weather.forecast(i,960.)
  if p.kind=="storm" and i%4==0:seeds.append(i)
  if seeds.size()==4:break
 var full_hidden:=0;var full_visible:=0;var design_ok:=true
 for id:int in seeds:
  var plan:Dictionary=Weather.forecast(id,960.)
  cam.rotation=Vector3(-1.35,PI/2,0);cam.fov=55.;cam.force_update_transform()
  if Budget.sky_could_be_visible(cam):printerr("FAIL hidden sweep camera");quit(2);return
  for state in [[float(plan.start)-2.,float(plan.start)+14.],[float(plan.end)-20.,float(plan.end)+2.]]:
   var data:=sweep(sky,id,plan,state[0],state[1])
   print("R26_CLOUD hidden ",JSON.stringify(data));full_hidden+=data.full
   design_ok=design_ok and data.atlas=="(768, 768)" and data.steps==10
  cam.rotation=Vector3.ZERO;cam.fov=90.;cam.force_update_transform()
  if not Budget.sky_could_be_visible(cam):printerr("FAIL visible camera");quit(2);return
  var data:=sweep(sky,id,plan,float(plan.start)-2.,float(plan.start)+14.)
  print("R26_CLOUD visible ",JSON.stringify(data));full_visible+=data.full
 # The optimization must not speed up steady hidden sky or change the
 # explicit full refresh used during world initialization/warmup.
 cam.rotation=Vector3(-1.35,PI/2,0);cam.fov=55.;cam.force_update_transform()
 sky.clock_seconds=999.
 sky.apply_cloud_cover(.8,0.,3.,1.)
 sky.refresh_clouds_now()
 var forced_ok:bool=sky.cloud_rect.size.x==sky.cloud_view.size.x
 var steady:=0
 for i in range(1,21):
  sky.clock_seconds=999.+.09*i
  var previous:float=sky.cached_time
  sky.apply_cloud_cover(.8,0.,3.,1.)
  if sky.cached_time!=previous:steady+=1
 var steady_ok:bool=steady==5 and is_equal_approx(sky.cache_refresh,.34)
 print("R26_CLOUD steady updates=",steady," forced_full=",forced_ok," same_hidden_cadence=",steady_ok)
 var baseline:bool="--baseline" in OS.get_cmdline_user_args()
 var passed:=forced_ok and steady_ok and design_ok and seeds.size()==4 and full_visible==0 and (full_hidden>0 if baseline else full_hidden==0)
 print("R26_CLOUD SUMMARY hidden_full=",full_hidden," visible_full=",full_visible," same_dimensions_steps=",design_ok," pass=",passed)
 vp.queue_free();await process_frame;quit(0 if passed else 1)
