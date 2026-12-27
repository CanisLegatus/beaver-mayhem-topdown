extends SceneTree
const Entry=preload("res://scenes/port_hub_preview.tscn")
var h
var checks:=0
var bad:=0
var out:=""
func _initialize()->void:_test.call_deferred()
func verify(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL ENCLAVE: ",msg)
func wait(s:float)->void:
 await create_timer(s,false,true).timeout
func _shot(f:String,position:Vector3,target:Vector3)->void:
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 h.body.position=position;h.body.velocity=Vector3.ZERO
 var d:=(target-(position+Vector3.UP*1.6)).normalized();h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
 for i in 4:await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_jpg(out.path_join(f+".jpg"),.95)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 var p:=Entry.instantiate();root.add_child(p);await process_frame
 h=p.get_child(0)
 h.body.position=Vector3(0,h.HEIGHT+.025,11.44);await wait(.18)
 var ok:bool=await h.travel(0)
 verify(ok and h.floor_no==0 and h.cab_open,"physically arrive in lower enclave from the real lift")
 verify(h.actor_rows.size()==8 and h.door_rows.size()==6,"six workers and two route actors; six distinct room descriptions")
 var roles:Dictionary={};var scripts_ok:=true
 for row in h.actor_rows:
  roles[row.actor.archetype]=true
  scripts_ok=scripts_ok and row.actor.joints.size()==14 and row.cult
 verify(roles.size()==3 and scripts_ok,"all residents are modeled Tidefolk, all three full rigs reused")
 var work_moves:=false
 var before:Dictionary={}
 for row in h.actor_rows:before[row.persona]=row.actor.position
 await wait(2.6)
 for row in h.actor_rows:
  if not row.walks and row.actor.position.distance_to(before[row.persona])>.018:work_moves=true
 verify(work_moves,"at least one lower enclave worker changes physical task location during its schedule")
 var room_names:Dictionary={}
 for row in h.door_rows:room_names[row.name]=true
 verify(room_names.size()==6,"archive, hatchery, council, shrine, gate and drafting office are distinct")
 h.body.position=Vector3(0,.026,11.55);await wait(.1)
 var ok_exit:bool=await h.travel(1)
 verify(ok_exit and h.floor_no==1,"lift return from enclave remains reachable")
 if not out.is_empty() and DisplayServer.get_name()!="headless":
  for idx in [0,2,3,4]:
   h.room_open_states[idx]=true
  h.floor_no=0;h._build_floor(0);h.pier.visible=false
  await _shot("tidefolk-r4-lower-corridor",Vector3(0,.023,-9.),Vector3(0,1.30,8.))
  await _shot("tidefolk-r4-shell-archive",Vector3(-4.3,.023,-6.2),Vector3(-7.20,1.25,-5.61))
  await _shot("tidefolk-r4-council",Vector3(4.32,.023,-.63),Vector3(7.31,1.20,.68))
 h.stop_audio();await wait(.18)
 print("PORT_TIDE_ENCLAVE ",checks-bad,"/",checks)
 quit(int(bad>0))
