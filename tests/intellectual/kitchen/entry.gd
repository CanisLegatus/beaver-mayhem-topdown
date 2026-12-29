extends SceneTree
# Runs against the real existing kitchen scenes and cooking simulation.
const Room=preload("res://scripts/kitchen/room.gd")
const Sim=preload("res://scripts/kitchen/simulation.gd")
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
var checks:=0
var failures:=0
const VENUE="home:kitchen:qa"
func ck(b:bool,m:String):
 checks+=1
 if not b:failures+=1;printerr("FAIL KITCHEN ",m)
func _initialize()->void:_test.call_deferred()
func wait_host(room:Control)->bool:
 var deadline:=Time.get_ticks_msec()+12000
 while Time.get_ticks_msec()<deadline:
  if is_instance_valid(room.intellectual.host) and room.intellectual.host._ready_session and not room.intellectual.host.busy():return true
  await process_frame
 return false
func mount(sim,data:Dictionary)->Control:
 var wrapper:=Control.new();root.add_child(wrapper);wrapper.size=Vector2(1280,720)
 var room:=Room.new();room.setup(null,Vector2.ZERO,sim);wrapper.add_child(room);room.size=wrapper.size
 room.setup_intellectual(data,VENUE,[])
 return room
func _test()->void:
 root.size=Vector2i(1280,720)
 var sim=Sim.new();var data=Store.fresh()
 var record=Store.create(data,"guard","cabinet:domino","domino",13)
 Store.move(data,record.id,"inventory","")
 var room:=mount(sim,data);await process_frame
 ck(is_instance_valid(room.intellectual) and room.intellectual.camera==room.stage.camera and room.intellectual.scene==room.stage,"actual kitchen camera and scene binding")
 ck(room.select_intellectual_item(record.id),"select real held record")
 room._int_try_place()
 ck(record.location=="inventory","cannot place from entrance")
 room.stage.player.global_position=Vector3(.82,.82,.65)
 var initial_pos:Vector3=room.stage.player.global_position
 var real_table:Node3D=room.stage.anchors.table
 room._int_try_place()
 ck(record.location=="inventory","table initially cluttered, placement refused")
 # Test fixture only: move loose utensils to floor to model completed manual
 # clearing. Production code never moves a kitchen prop automatically.
 for prop:RigidBody3D in room.stage.props.values():
  prop.freeze=true;prop.global_position=Vector3(-2.2,.1,1.9)
 var recipe:Node3D=room.stage.anchors.recipe;var before:=recipe.global_position
 room._int_move_recipe()
 ck(recipe.global_position!=before and recipe.is_visible_in_tree(),"physical recipe book parked, not concealed")
 room._int_try_place()
 var ready:=await wait_host(room)
 ck(ready and record.location==VENUE and not record.anchor.is_empty(),"actual game placed on real free tabletop")
 if not ready:
  print("KITCHEN ENTRY ",checks-failures,"/",checks);quit(1);return
 await create_timer(.4).timeout
 ck(room.stage.player.global_position.distance_to(initial_pos)<.08,"camera lean never moves walking body")
 ck(room._int_viewing and room.intellectual.anchor.get_parent()==real_table,"same table physical anchor")
 ck(room._int_point_blocked(room.intellectual.anchor.global_position,.13),"cooking placement refuses game footprint")
 ck(room.sim==sim,"same live cooking simulation")
 var r=record.revision
 room._int_leave();await process_frame
 ck(not room._int_captures() and record.location==VENUE and is_instance_valid(room.intellectual.anchor),"return to cooking leaves actual game on table")
 ck(record.revision>=r,"state remains durable")
 var snapshot:Dictionary=room._snapshot_room()
 ck(snapshot.get("recipe_pose")==recipe.global_position,"recipe placement saved")
 room.sim.room_snapshot=snapshot
 room.cancel();room.get_parent().queue_free();await process_frame;await process_frame
 ck(record.location==VENUE,"exit kitchen preserves tabletop object")
 room=mount(sim,data);await process_frame
 ready=await wait_host(room)
 ck(ready and record.location==VENUE and room.intellectual.glancing,"reopen kitchen restores same object without entering its modal")
 if ready:
  room.stage.player.global_position=Vector3(.82,.82,.65)
  room._int_take_spot(record.anchor);await process_frame
  ck(record.location=="inventory","take same physical instance back")
 room.cancel();room.get_parent().queue_free();await process_frame
 print("KITCHEN ENTRY ",checks-failures,"/",checks);quit(int(failures>0))
