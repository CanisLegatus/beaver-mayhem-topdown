extends SceneTree
# Release smoke over the real shift scene; no inspection bust fixture or synthetic card rule path.
const Context=preload("res://tests/guard_context_fixture.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Free=preload("res://scripts/jobs/freecell.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const DurakRules=preload("res://scripts/minigames/guard_durak_rules.gd")
var failures:=0
var checks:=0
var table:Control
var capture:=""
var cue_log:Array[StringName]=[]
var wallet:=50
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL release face: ",msg)
func frames(n:=4)->void:
 for _i in range(n):await process_frame
func tap(b:Button)->void:
 if not is_instance_valid(b) or not b.visible or b.disabled:
  check(false,"expected live booth control")
  return
 for on in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=b.get_global_rect().get_center();event.index=4;event.pressed=on
  root.push_input(event,true);await process_frame
 await frames()
func photo(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var f:=root.get_texture().get_image()
 if f==null or f.is_empty():
  check(false,"native booth capture "+name);return
 var err:=f.save_png(capture.path_join(name+".png")) if name=="high-durak-native" else f.save_jpg(capture.path_join(name+".jpg"),.92)
 check(err==OK,"native booth capture "+name)
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.substr(8)
 if not capture.is_empty():DirAccess.make_dir_recursive_absolute(capture)
 for b in ([false] if "only-high" in OS.get_cmdline_user_args() else [false,true]):await tier(b)
 print("Zhuchka real release face: ",checks-failures,"/",checks, " tests; ",failures," failures")
 quit(0 if failures==0 else 1)
# New G3 body assets deliberately ship no legacy facial triangles to trim.
# Keep the old guard on old assets; demand actual rendered G3 skin and exactly
# one approved overlay when the new body is expected.
func body_face_replaced(dog: Node3D, face: Node3D, force_g3: bool) -> bool:
 var body := dog.find_child("hounds_coat", true, false) as MeshInstance3D
 if body == null or body.skin == null or not body.is_visible_in_tree() or not (body.mesh is ArrayMesh):
  return false
 var found_g3 := false
 var old_features := false
 var bodies := 0
 for n in dog.find_children("*","MeshInstance3D",true,false):
  var mesh := n as MeshInstance3D
  if face.is_ancestor_of(mesh) or not mesh.is_visible_in_tree() or mesh.mesh == null:
   continue
  if mesh.name == &"hounds_coat": bodies += 1
  for i in mesh.mesh.get_surface_count():
   var mat := mesh.get_active_material(i)
   if mat == null: continue
   var name := mat.resource_name.to_lower()
   if mesh == body and name.begins_with("zhuchka_blender_g3_direct_coat"):
    found_g3 = (body.mesh as ArrayMesh).surface_get_array_index_len(i) > 0
   if ["nostril","eyeglass","old_eye","old_head","old skull","iris","cornea","nose","tongue","tooth"].any(func(x: String): return name.contains(x)):
    old_features=true
 if not force_g3 and not found_g3:
  return face.trimmed_triangle_count > 50
 if not found_g3 or old_features or bodies != 1: return false
 if FileAccess.get_sha256("res://assets/jobs/guard/zhuchka-release-face.glb") != "f41bdac8593b1b6669e5c0b33373a039eed7975fdd0cdb5bdf2983028e1a9406": return false
 if not face.head.is_visible_in_tree() or dog.find_children("AnatomicalFace","Node3D",true,false).size()!=1: return false
 var visible_heads := 0
 for n in face.find_children("*","MeshInstance3D",true,false):
  if n.name in [&"QHead",&"QHeadLow"] and n.is_visible_in_tree(): visible_heads+=1
 return visible_heads==1 and face.eyes.size()==2 and face.eyes.all(func(e): return e.is_visible_in_tree())

func tier(low:bool)->void:
 var shift:=Free.create(4482)
 shift.night=Watch.create(4482)
 wallet=50
 table=Table.new();table.durak_wallet.assign([func():return wallet,func(delta:int):
  if wallet+delta<0:return false
  wallet+=delta
  return true])
 table.setup(shift,func(_cmd:String):pass,low)
 root.add_child(table);await frames()
 if not is_instance_valid(table.cozy) or not is_instance_valid(table.cozy.release_face):
  check(false,"real booth created an accepted face rather than old eye placeholders")
  table.queue_free();await frames();return
 var dog:Node3D=table.cozy.dog
 var face:Node3D=table.cozy.release_face
 var tier_name:="mobile" if low else "high"
 check(body_face_replaced(dog, face, "--require-g3-direct" in OS.get_cmdline_user_args()), tier_name+" live skeletal body and exactly one approved visible face")
 check(face.head.get_blend_shape_count()==3 and face.eyes.size()==2,tier_name+" anatomy plus three accepted lid targets")
 check(face.low_mesh.visible==low and face.high_mesh.visible!=low,tier_name+" loaded exactly the intended mesh")
 var hs:int=face.high_mesh.mesh.surface_get_array_index_len(0)
 var ls:int=face.low_mesh.mesh.surface_get_array_index_len(0)
 check(ls==hs and hs==37324*3,"mobile preserves the continuous approved coat topology")
 check(face.high_mesh.mesh.get_blend_shape_count()==face.low_mesh.mesh.get_blend_shape_count(),"both quality tiers retain the approved blink morph targets")
 cue_log.clear()
 table.zhuchka_link.performance_cue.connect(func(n:StringName,_s:float):cue_log.append(n))
 check(Context.focus(table,"dog"),"physical Zhuchka context")
 await tap(table.head_look.primary)
 if is_instance_valid(table.camera_tween):table.camera_tween.custom_step(.67)
 await frames(6)
 check(table.dog_view and table.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"Look left uses camera in same booth")
 await photo(tier_name+"-look-left-real-button")
 var last:Vector3=face.last_target
 var target:=dog.to_global(Vector3(1.,.34,.46))
 dog.look_at_target(target)
 var frame_reaction:=0
 for _i in range(13):
  dog._process(.02)
  if face.eye_error_deg<.004:frame_reaction+=1
 check(last.distance_to(face.last_target)>.04 and frame_reaction==13,"real actor-target driver moves both optic axes together")
 await photo(tier_name+"-side-gaze-real-rig")
 dog.play_cue(&"blink")
 var shut:=false;var was_open:=false
 for _i in range(20):
  dog._process(.011)
  shut=shut or face.closure>.993
  if _i==8:await photo(tier_name+"-blink-pose")
  was_open=was_open or face.closure<.33
 check(shut and was_open,"legacy blink cue animates real eyelid geometry and then opens")
 await tap(table.head_look.back)
 await create_timer(.65).timeout
 var optics:ShaderMaterial=face.cap_materials[0]
 check(not table.lamp_on and not table.desk_lamp_on and is_zero_approx(float(optics.get_shader_parameter("practical_radiance"))),"manual circuits start off with no false reflected contribution")
 # The exterior board now owns all lighting. Its real walking/touch route
 # is covered by guard_power_runtime_r15; this test isolates dog optics.
 check(Context.focus(table,"lever"),"old interior lever remains inspectable")
 await tap(table.head_look.primary)
 check(not table.desk_lamp_on,"interior switch cannot bypass breaker")
 check(table.toggle_guard_breaker("breaker_7"),"actual desk-light circuit enabled")
 check(table.desk_lamp_on and float(optics.get_shader_parameter("practical_radiance"))>0.,"desk lamp restores reflected contribution")
 check(table.toggle_guard_breaker("breaker_7") and not table.desk_lamp_on and is_zero_approx(float(optics.get_shader_parameter("practical_radiance"))),"manual desk breaker removes its reflected contribution")
 check(table.toggle_guard_breaker("breaker_7") and float(optics.get_shader_parameter("practical_radiance"))>0.,"restore desk light for face presentation")
 check(Context.focus(table,"dog"),"return to physical Zhuchka context")
 await tap(table.head_look.primary)
 await create_timer(.65).timeout
 check(is_instance_valid(table.durak_panel) and table.durak_panel.visible and table.durak_panel._actions.get_child_count()==3,"real paid Durak chooser")
 for i in range(128):
  seed(i+9)
  var rules:=DurakRules.new();rules.begin(randi())
  if rules.turn()==DurakRules.DOG:
   seed(i+9);break
 await tap(table.durak_panel._actions.get_child(1))
 check(table.durak_panel.visible and table.durak_panel.has_live_deal() and wallet==40 and table.zhuchka_link.behavior.playing,"real Durak opens with new head in actor hierarchy")
 var action_contacts:Array[StringName]=[]
 dog.cue_contact.connect(func(n:StringName):action_contacts.append(n))
 if table.durak_panel.rules.turn()==DurakRules.HUMAN:
  for card in table.durak_panel._cards.get_children():
   if card is Button and not card.disabled:
    await tap(card);break
 var t0:float=shift.night.seconds
 for _i in range(120):
  table._process(.042);dog._process(.042)
  if not table.durak_panel.rules.table.is_empty() and dog.pose_name==&"sitting" and (action_contacts.has(&"card_paw") or cue_log.has(&"card_sigh")):
   break
  await process_frame
 check((cue_log.has(&"card_paw") or cue_log.has(&"card_sigh")) and face.is_visible_in_tree(),"game emits actual paw/sigh reaction and keeps the accepted face")
 check(shift.night.seconds>t0,"watch continues while playing")
 check(not table.durak_panel.rules.table.is_empty(),"live Durak has a legal move on the table")
 print(tier_name," real hand: ",table.durak_panel.rules.table.size()," table entries, paw contacts ",action_contacts," pose ",dog.pose_name,", camera ",table.camera.global_position)
 await photo(tier_name+"-durak-native")
 table.queue_free();await frames()

