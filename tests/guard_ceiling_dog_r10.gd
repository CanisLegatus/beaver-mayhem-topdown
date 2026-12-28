extends SceneTree
const PowerFixture=preload("res://tests/guard_power_fixture.gd")
const Lab=preload("res://scripts/jobs/guard_shift_lab.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Cozy=preload("res://scripts/jobs/guard_cozy_set.gd")
class SoundStub extends Node:
 var muted:=false
class Owner extends Node:
 var lab_front:=false
 var mode:="jobs"
 var separated:Node
 var low_quality:=false
 var sound:Node
var checks:=0
var bad:=0
var capture:=""
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL "+what)
func _initialize()->void:_test.call_deferred()

# Coverage proxy only: same compact support/range and idealized radial
# attenuation, not a measured physical lux value nor renderer luminance.
func coverage(at:Vector3,lights:Array)->float:
 var result:=0.
 for light:OmniLight3D in lights:
  if not light.visible:continue
  var x:=1.-at.distance_to(light.global_position)/light.omni_range
  result+=light.light_energy*pow(maxf(0.,x),light.omni_attenuation)
 return result

func _capture(t:Control,id:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for i in 2:
  await process_frame;await RenderingServer.frame_post_draw
 var img:Image=t.viewport.get_texture().get_image()
 check(img.save_png(capture.path_join(id+".png"))==OK,"actual camera capture "+id)
 var samples:=PackedFloat32Array()
 for y in range(img.get_height()/8,img.get_height()*7/8,5):
  for x in range(img.get_width()/8,img.get_width()*7/8,5):
   var c:Color=img.get_pixel(x,y);samples.append(c.get_luminance())
 samples.sort()
 print("R11 native luminance ",id," median ",samples[samples.size()/2]," p10 ",samples[samples.size()/10])
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _test()->void:
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):capture=arg.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 var owner:=Owner.new();root.add_child(owner)
 owner.sound=SoundStub.new();owner.add_child(owner.sound)
 var host:=Control.new();host.size=Vector2(960,540);owner.add_child(host)
 var lab:=Lab.new();owner.add_child(lab);lab.begin(owner,host)
 var t:Control=lab.screen.content
 # Native QA camera fixture bypasses cold loading ONLY for making stills.
 var loading:Node=t.get_node_or_null("GuardShiftLoading")
 if is_instance_valid(loading) and DisplayServer.get_name()!="headless":
  loading.free();t.remove_meta("guard_warming");t.process_mode=Node.PROCESS_MODE_INHERIT
 await process_frame
 check(Context.checked_in(t),"actual lab check-in")
 t.set_process(false)
 t.night.seconds=450.;t.local_darkness=1.
 t.set_guard_power_available(true);PowerFixture.all_on(t);t._refresh_environment()
 var light:OmniLight3D=t.cozy.ceiling_fill
 check(is_instance_valid(t.cozy.ceiling_fixture) and is_instance_valid(t.cozy.ceiling_bulb),"authored plafon and distinct bulb material")
 check(light.visible and light.light_energy>0. and t.cozy.ceiling_bulb.emission_energy_multiplier>0.,"fixture visibly powered")
 check(t.cozy.ceiling_fixture.position.is_equal_approx(Vector3(-.05,2.445,-2.62)),"new ceiling lamp installed below actual 2.45 metre ceiling")
 check(is_instance_valid(t.cozy.keeper_details) and is_instance_valid(t.cozy.wall_bulb) and t.cozy.wall_bulb.emission_energy_multiplier>0.,"authored R12 wall lamp and lived-in interior details")
 check(is_instance_valid(t.cozy.porch_bulb) and t.cozy.porch_bulb.emission_energy_multiplier>0.,"physical porch lens powered")
 check(is_instance_valid(t.cozy.task_fixture) and is_instance_valid(t.cozy.task_bulb) and t.cozy.task_bulb.emission_energy_multiplier>0.,"actual anglepoise desk lamp and powered globe")
 check(is_instance_valid(t.supply.props.tea_counter),"authored dedicated tea corner radiator and counter")
 check(t.supply.props.cabinet_door.position.is_equal_approx(Vector3(-.23,0,.101)),"stock cabinet hinge preserved")
 check(t.supply.props.handset.position.is_equal_approx(Vector3(0,.114,-.048)) and is_instance_valid(t.supply.props.dial),"real rotary handset and numbered dial pivots preserved")
 check(is_instance_valid(t.supply.props.radio_lamp),"physical radio transmission jewel preserved")
 check(light.light_cull_mask==Cozy.INTERIOR_LIGHT_LAYER and t.cozy.rear_fill.light_cull_mask==Cozy.INTERIOR_LIGHT_LAYER,"localized light layer")
 var outdoor=0
 for node in t.yard.find_children("*","MeshInstance3D",true,false):
  if int(node.layers)&Cozy.INTERIOR_LIGHT_LAYER:outdoor+=1
 check(outdoor==0,"no yard mesh lit by new fill")
 for prop_name:String in ["jug","cabinet","drawer","phone","radio","tea_counter"]:
  var prop:Node=t.supply.props.get(prop_name)
  check(prop.find_children("*","MeshInstance3D",true,false).any(func(mesh):return bool(mesh.layers&Cozy.INTERIOR_LIGHT_LAYER)),"illuminated actual indoor "+prop_name)
 var points:=[Vector3(-.72,.811,-3.90),Vector3(1.42,.79,-4.082),Vector3(2.05,1.54,-4.17),Vector3(-2.44,1.00,-2.20),Vector3(2.10,.22,-1.35),Vector3(0,.7,-2.62),Vector3(1.65,.64,-2.25),Vector3(2.32,.30,-3.39)]
 var min_before:=INF
 var min_after:=INF
 for at:Vector3 in points:
  var old:=coverage(at,[t.shed_light,t.cozy.fill])
  var new_value:=coverage(at,[t.shed_light,t.cozy.fill,light,t.cozy.rear_fill,t.cozy.wall_lamp])
  min_before=minf(min_before,old);min_after=minf(min_after,new_value)
  check(new_value>old+.20,"distributed room coverage "+str(at))
 print("R11 geometric minimum coverage ",min_before," -> ",min_after)
 t.camera.look_at_from_position(Vector3(-.35,1.61,-1.16),Vector3(.30,1.35,-4.0))
 await _capture(t,"powered-room")
 t.set_guard_power_available(false);t._refresh_environment()
 check(not light.visible and light.light_energy==0. and t.cozy.ceiling_bulb.emission_energy_multiplier==0. and t.cozy.rear_fill.light_energy==0. and t.shed_light.light_energy==0. and t.cozy.task_bulb.emission_energy_multiplier==0. and t.cozy.fill.light_energy==0. and t.cozy.wall_lamp.light_energy==0. and t.cozy.wall_bulb.emission_energy_multiplier==0. and t.cozy.porch_bulb.emission_energy_multiplier==0. and t.supply.props.court_light.light_energy==0.,"outage extinguishes actual bulb, fill and existing desk")
 check(t.yard.yard_spots.all(func(l):return not l.visible and l.light_energy==0.),"yard blackout unchanged")
 await _capture(t,"blackout-room")
 t.set_guard_power_available(true);t._refresh_environment()
 check(light.light_energy==0. and t.shed_light.light_energy==0.,"repair leaves all breakered lighting off")
 PowerFixture.all_on(t);t._refresh_environment()
 check(light.visible and light.light_energy>0. and t.cozy.ceiling_bulb.emission_energy_multiplier>0. and t.cozy.task_bulb.emission_energy_multiplier>0. and t.cozy.wall_bulb.emission_energy_multiplier>0. and t.cozy.porch_bulb.emission_energy_multiplier>0. and t.supply.props.court_light.light_energy>0.,"each manual circuit restores all actual lamps")
 await _capture(t,"restored-room")
 t._lamp_action()
 check(light.visible and light.light_energy>0.,"legacy wall switch cannot bypass external board")
 PowerFixture.circuit(t,8,false)
 check(not light.visible and light.light_energy==0. and t.shed_light.light_energy>0.,"room breaker independent of desk")
 PowerFixture.circuit(t,8,true)
 # Audio event count through the real listener, no synthetic audio.
 var snd=t.sound
 check(snd._available(),"real guarded audio available")
 var counter:int=snd.ambient_dog_cue_count
 for i in 40:
  snd._dog_performance(&"sniff",1.)
  snd._dog_performance(&"wag",1.)
 check(snd.ambient_dog_cue_count==counter,"40 automatic patrols no longer vocalize")
 for tier in ["eager","ready","slow","refuse"]:
  check(snd.reply_tier({"eager":95.,"ready":70.,"slow":32.,"refuse":10.}[tier])==tier,"satiety reply "+tier)
 var replies:int=snd.dog_reply_count
 var whistles:int=snd.whistle_count
 snd.call_zhuchka(32.);snd.call_zhuchka(32.)
 check(snd.whistle_count==whistles+1,"duplicate whistle suppressed")
 snd._update_spatial(3.)
 check(snd.dog_reply_count==replies+1 and snd.dog_reply.stream==snd.DogWhine,"hungry caller hears one genuine whine")
 snd._dog_performance(&"sniff",1.)
 check(snd.ambient_dog_cue_count==counter,"patrol cannot duplicate hungry reply")
 print("Guard ceiling/dog R12 ",checks-bad,"/",checks)
 owner.queue_free();await process_frame
 quit(0 if bad==0 else 1)
