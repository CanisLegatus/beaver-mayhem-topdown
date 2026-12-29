extends "res://tests/guard_walk_runtime.gd"
## Real public guard scene, original collision, dynamic stick, explicit touch
## controls and actual round/stock. Phase values are fixture accelerated.
const Context=preload("res://tests/guard_context_fixture.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")

class LabOwner extends Node:
 var lab_front:=false
 var mode:="jobs"
 var separated:Node
 var low_quality:=false

func verify_arc(battle:bool)->void:
 # Prove the control consumes the shipped raster, rather than a vector
 # stand-in that merely resembles the approved atlas.
 for key:String in ["use","dog","rifle","fire","alt","holster"]:
  var source:Texture2D=preload("res://scripts/jobs/guard_radial_hud.gd").ART[key]
  check(is_instance_valid(source) and source.resource_path.ends_with("/hud_r10/"+key+".png") and source.get_size().is_equal_approx(Vector2(256,256)),"actual generated raster "+key)
 var active_buttons:Array[Button]=[]
 for b:Button in [head.primary,head.secondary,table.dogs_button,table.salt.toggle,table.salt.fire]:
  if b.visible:active_buttons.append(b)
 var safe:=Rect2(table.get_global_rect())
 for i:int in active_buttons.size():
  var b:=active_buttons[i]
  var rect:=b.get_global_rect()
  check(rect.position.x>=safe.position.x+safe.size.x*.69 and safe.encloses(rect),"right arc control inside safe frame "+str(b.name))
  for j:int in range(i+1,active_buttons.size()):
   check(not rect.intersects(active_buttons[j].get_global_rect()),"no overlap between "+str(b.name)+" and "+str(active_buttons[j].name))
 if battle and table.salt.fire.visible:
  check(table.salt.fire.size.x>head.primary.size.x,"fire becomes dominant right button")

func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var direct:=false
 var frames_only:=false
 var owner:Node
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
  elif arg=="lab_entry":direct=true
  elif arg=="frames_only":frames_only=true
 if direct:
  owner=LabOwner.new();root.add_child(owner)
  var host:=Control.new();host.size=Vector2(960,540);owner.add_child(host)
  var lab:=preload("res://scripts/jobs/guard_shift_lab.gd").new();owner.add_child(lab);lab.begin(owner,host)
  table=lab.screen.content
 else:
  g=Game.new();root.add_child(g);await process_frame
  await button(g.view.panel.get_node("FrontMenu").actions.Districts)
  await button(g.view.panel.get_node("OpenTestJobs"))
  await button(g.view.panel.get_node("GuardShiftLab"))
  table=g.view.guard_lab.screen.content
 while table.has_meta("guard_warming"):await process_frame
 head=table.head_look;flow=table.supply;walker=head.walk
 if not pictures.is_empty():sparse_capture=true;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 check(table.table_hit.get_global_rect().is_equal_approx(root.get_visible_rect()),"full native frame instead of cinematic bars")
 check(head.tool=="gate" and not table.salt.toggle.visible,"pre-check-in permits gate, not rifle")
 var aimed_at:Vector2=table.table_hit.get_global_rect().get_center()
 await touch(aimed_at,true);await touch(aimed_at,false)
 check(not walker.gate_open,"direct tap on model has no action")
 check(head.primary.position.x>800. and is_equal_approx(head.primary.size.x,head.primary.size.y),"round explicit action in the right thumb corner")
 verify_arc(false)
 await native_frame("guard-gate-r10")
 if not Context.checked_in(table):printerr("FAIL check-in fixture");quit(2);return
 await process_frame
 check(head.primary.text=="Новый расклад" and head.primary.visible and table.positions.is_empty(),"clean desk and first deal as explicit circle")
 var cloth:Vector3=table.board_world(Vector3(0.,table.SURFACE,0.))
 check(absf(cloth.y-.80)<.008 and not table.camera.is_position_behind(cloth),"real card plane lies on approved tabletop")
 var trace:=PhysicsRayQueryParameters3D.create(Vector3(cloth.x,cloth.y+.08,cloth.z),Vector3(cloth.x,cloth.y-.15,cloth.z),walker.MASK)
 var support:Dictionary=table.space.get_world_3d().direct_space_state.intersect_ray(trace)
 check(not support.is_empty() and absf(float(support.position.y)-.80)<.035,"actual desk collision supports card cloth")
 check(table.dogs_button.visible and table.salt.toggle.visible and not table.salt.fire.visible,"normal radial HUD")
 verify_arc(false)
 var before:Vector3=table.camera.position
 await button(table.salt.toggle);await wait(.58)
 check(table.salt.aimed and table.salt.fire.visible and table.salt.model.visible and not walker.outdoor,"draw explicitly in booth, not only in window focus")
 check(table.camera.position.distance_to(before)<.03,"weapon draw doesn't translate camera")
 await swipe(Vector2(84.,-20.))
 await wait(.25)
 check(absf(head.yaw)>.42 and table.salt.aimed,"raw right thumb still controls aim")
 verify_arc(true)
 await native_frame("guard-battle-hud-r10")
 if frames_only:
  print("Guard HUD R9 visual route: ",checks-failure,"/",checks)
  if is_instance_valid(owner):owner.queue_free()
  elif is_instance_valid(g):g.queue_free()
  await process_frame;await process_frame
  quit(0 if failure==0 else 1);return
 var rounds:int=table.supply_stock.ammo
 await button(table.salt.fire)
 check(table.supply_stock.ammo==rounds-1 and table.salt.effect_age<.10,"fire indoors and without a raider")
 check(table.salt.fire.disabled and table.night.reload_until>table.night.seconds,"every shot reloads immediately")
 check(table.salt.effect_surface and not table.salt.effect_hit,"solid scenery receives impact, never reported as a raider")
 await wait(1.0)
 check(not table.salt.fire.disabled,"fire is enabled after reload")
 var before_hold:int=table.supply_stock.ammo
 var before_yaw:float=head.yaw
 var fire_pos:Vector2=table.salt.fire.get_global_rect().get_center()
 await touch(fire_pos,true)
 var drag:=InputEventScreenDrag.new();drag.index=7;drag.position=fire_pos+Vector2(-44.,6.);drag.relative=Vector2(-44.,6.)
 root.push_input(drag,true);await process_frame
 await wait(1.12)
 await touch(drag.position,false)
 check(table.supply_stock.ammo==before_hold-2 and absf(wrapf(head.yaw-before_yaw,-PI,PI))>.12,"same thumb holds fire through reload and steers")
 await wait(.95)
 check(table.supply_stock.ammo==before_hold-2,"released pointer stops repeat fire")
 await button(table.salt.toggle);await wait(.60)
 check(not table.salt.aimed and not table.salt.fire.visible and not table.salt.model.visible,"holster restores normal HUD")
 if head.primary.text!="Встать" and (not head.secondary.visible or head.secondary.text!="Встать"):
  await align_target(table.camera.global_position+Vector3(.1,0.,1.))
 check(head.primary.text=="Встать" and head.primary.visible or head.secondary.text=="Встать" and head.secondary.visible,"stand remains available after holster even when looking at enlarged door")
 await button(head.secondary if head.secondary.visible and head.secondary.text=="Встать" else head.primary);await wait(1.08)
 check(walker.active,"stand after holster via context")
 await button(table.salt.toggle);await wait(.58)
 var old:Vector3=walker.body.position
 check(await walk_to(Vector3(.05,0.,-2.45)) and walker.body.position.distance_to(old)>.60,"left floating joystick moves while rifle is equipped")
 check(table.salt.aimed and table.salt.fire.visible,"battle HUD stays active during walking")
 check(await walk_to(Vector3(.13,0.,-1.47)),"walk in the booth with weapon")
 await align_target(Props.DOOR_FACE)
 check(head.tool=="door","armed walker keeps contextual door")
 await button(head.primary);await wait(.74)
 check(flow.props.walk_door_open,"normal context still operates actual armed door")
 check(await walk_to(Vector3(.10,0.,-.48)) and walker.outdoor and not table.night.get("front_guard",true),"rear yard does not deter raiders")
 rounds=table.supply_stock.ammo
 await button(table.salt.fire)
 check(table.supply_stock.ammo==rounds-1,"shoot from actual rear yard")
 await button(table.salt.toggle);await wait(.68)
 check(await walk_to(Vector3(.10,0.,.25)),"step into clear rear apron")
 check(await walk_to(Vector3(2.90,0.,.25)),"walk around porch dressing")
 check(await walk_to(Vector3(3.35,0.,-1.22)),"walk around cabin right")
 check(await walk_to(Vector3(3.35,0.,-4.80)),"walk around real wall")
 check(await walk_to(Vector3(1.95,0.,-6.75)) and table.night.get("front_guard",false),"front sack yard alone deters raiders")
 table.night.raids=[[45,10,10,0,1,0,0]]
 table.night.seconds=44.85;table.night.index=0
 table.night.started=0.;table.night.stage="quiet";table.night.progress=0.
 var lost:int=table.night.lost
 await wait(.4)
 check(table.night.index==1 and table.night.stage=="quiet" and table.night.lost==lost,"scheduled raider skips occupied sack yard with no loss")
 check(await walk_to(Vector3(3.35,0.,-4.80)) and not table.night.get("front_guard",true),"deterrence stops outside front sack yard")
 table.night.raids=[[47,10,10,0,1,0,0]];table.night.seconds=46.88;table.night.index=0
 await wait(.4)
 check(table.night.stage=="approach","raider still enters if player is outside but not on front duty")
 print("Guard HUD R9: ",checks-failure,"/",checks)
 if is_instance_valid(owner):owner.queue_free()
 elif is_instance_valid(g):g.queue_free()
 await process_frame;await process_frame
 quit(0 if failure==0 else 1)
