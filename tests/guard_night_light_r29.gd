extends SceneTree
# Opt-in actual public guard scene, original/candidate setter A/B and loading
# verification. Host CPU timing isn't GPU or Android frame time.
const Game=preload("res://scripts/game.gd")
const Warm=preload("res://scripts/jobs/guard_shift_warm.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL R29 light: ",label)
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func snap(c)->Array:
 var row:Array=[]
 for name:String in ["ceiling_fill","wall_lamp","rear_fill","fill"]:
  var light:Light3D=c.get(name)
  row.append([light.visible,light.light_energy])
 for name:String in ["ceiling_bulb","task_bulb","wall_bulb","porch_bulb","bulb","console_tip"]:
  var mat:StandardMaterial3D=c.get(name)
  row.append(mat.emission_energy_multiplier if is_instance_valid(mat) else null)
 row.append(c.off_marker.rotation)
 for name:String in ["desk_lamp","daylight","blackout"]:row.append(c.glass.get_shader_parameter(name))
 var face=c.release_face
 for mat:ShaderMaterial in face.cap_materials:
  for name:String in ["panel_center","panel_right","panel_up","panel_half","panel_rgb","panel_radiance","practical_center","practical_rgb","practical_radius","practical_radiance"]:row.append(mat.get_shader_parameter(name))
 return row
func stats(a:Array[float])->Array:
 a.sort();return [a[a.size()/2],a[int(a.size()*.95)],a.back()]
func profile(label:String,old,c,enabled:bool,darkness:float)->void:
 var samples:Array[Array]=[[],[]]
 for i in 72:
  for j in 2:
   var idx:=(i+j)%2
   var target=old if idx==0 else c
   var start:=Time.get_ticks_usec()
   for k in 128:target.set_lamp(enabled,darkness,true,enabled,enabled)
   if i>=4:samples[idx].append(float(Time.get_ticks_usec()-start)/128.)
 var before:Array[float]=[];before.assign(samples[0])
 var after:Array[float]=[];after.assign(samples[1])
 print("R29 LIGHT CPU ",label," usec per actual cozy+eye update baseline/new p50/p95/max=",stats(before)," / ",stats(after))
func _test()->void:
 root.size=Vector2i(960,540)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 ck(not t.has_meta("guard_warming"),"public loading complete")
 var original:Dictionary=t.night.duplicate(true)
 var orig_grid:Dictionary=t.power_grid.state.duplicate(true)
 var orig_stock:Dictionary=t.supply_stock.duplicate(true)
 var orig_sky:Array=[t.sky.clock_seconds,t.sky.solar_vector,t.sky.lunar_vector,t.sky.cloud_cover,t.sky.formation]
 var orig_exposure:float=t.local_darkness
 var old_shadow:bool=t.sunlight.shadow_enabled
 var old_size:Vector2i=t.viewport.size;var old_msaa:int=t.viewport.msaa_3d
 var powered_frames:=0
 var flashlight_frames:=0
 var mixed_frames:=0
 var blackout_frames:=0
 var flash_sightlines:Dictionary={}
 var directions:= {}
 if DisplayServer.get_name()=="headless":
  var warm:=Warm.new();t.add_child(warm);warm.start(t,true)
  while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:
   await process_frame
   if not t.has_meta("guard_warming"):break
   ck(t.night.seconds==original.seconds,"no clock change in loading frames")
   if t.local_darkness>.8 and t.power_grid.mask()==t.power_grid.ALL_MASK:
    powered_frames+=1;directions[str(t.camera.basis.z)]=true
    ck(t.cozy.ceiling_fill.visible and t.shed_light.visible and t.yard.lamp.visible,"real powered fixture set")
   if is_instance_valid(t.get("flashlight")) and t.flashlight.visible:
    flashlight_frames+=1
    if t.power_grid.mask()==0:blackout_frames+=1
    if t.power_grid.mask()==t.power_grid.ALL_MASK:mixed_frames+=1
    flash_sightlines[str(t.camera.transform.origin)]=true
    ck(t.flashlight.shadow_enabled and not t.flashlight_on,"actual shadowed beam, not gameplay toggle")
    ck(t.flashlight_model.visible and not t.supply.props.flashlight_shelf.visible,"real hand asset in place of shelf")
    ck(t.camera.is_position_in_frustum(t.flashlight_model.global_position),"actual held asset in active camera frustum")
  ck(powered_frames>=6 and directions.size()>=6,"six different genuine nighttime powered sightlines")
  if is_instance_valid(t.get("flashlight")):ck(flashlight_frames>=16 and mixed_frames>=8 and blackout_frames>=8 and flash_sightlines.size()>=4 and not t.flashlight.visible and not t.flashlight_on,"mixed and blackout real beam passes cover standing, seated and both yards; restore off")
  ck(t.night==original and t.power_grid.state==orig_grid and t.supply_stock==orig_stock,"all durable state restored")
  ck([t.sky.clock_seconds,t.sky.solar_vector,t.sky.lunar_vector,t.sky.cloud_cover,t.sky.formation]==orig_sky and t.local_darkness==orig_exposure,"exact astronomy/exposure restored")
  ck(t.viewport.size==old_size and t.viewport.msaa_3d==old_msaa and t.sunlight.shadow_enabled==old_shadow,"quality unchanged")
 print("R29 NIGHT WARM powered=",powered_frames," distinct=",directions.size()," beam=",flashlight_frames," mixed=",mixed_frames," blackout=",blackout_frames," poses=",flash_sightlines.size())
 var reference:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--reference="):reference=arg.trim_prefix("--reference=")
 if not reference.is_empty():
  # Use original production methods on the very same mounted lamps, corneas,
  # actual window and desk sockets; run both in the same process/interleaving.
  var old_c=load(reference.path_join("guard_cozy_set.base.gd")).new()
  var old_f=load(reference.path_join("zhuchka_release_face.base.gd")).new()
  var c=t.cozy
  var face=c.release_face
  for prop:String in ["window","desk","cap_materials"]:old_f.set(prop,face.get(prop))
  old_f._lamp_on=face._lamp_on;old_f._darkness=face._darkness
  face.get_parent().add_child(old_f);old_f.set_process(false)
  for prop:String in ["ceiling_fill","wall_lamp","rear_fill","fill","ceiling_bulb","task_bulb","wall_bulb","porch_bulb","bulb","console_tip","off_marker","glass","dog_light"]:old_c.set(prop,c.get(prop))
  old_c.release_face=old_f
  for i in 64:
   var dark:=float(i%7)/6.
   var desk_on:=bool(i&1);var room_on:=bool(i&2);var porch:=bool(i&4)
   var power:=i%9!=0
   c.set_lamp(desk_on,dark,power,room_on,porch)
   var before:=snap(c)
   old_c.set_lamp(desk_on,dark,power,room_on,porch)
   var after:=snap(c)
   if after!=before:print("R29 PARITY ",i," differences=",range(before.size()).filter(func(k:int):return before[k]!=after[k]).map(func(k:int):return [k,before[k],after[k]]))
   ck(after==before,"exact fixture and optical uniforms")
  profile("all-off night",old_c,c,false,1.)
  profile("all-on night",old_c,c,true,1.)
  old_f.free();old_c.free()
 g.queue_free();await process_frame;await process_frame
 print("R29 NIGHT LIGHT ",checks-failed,"/",checks)
 quit(int(failed>0))
