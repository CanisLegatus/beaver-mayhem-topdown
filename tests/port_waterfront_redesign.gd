extends SceneTree
## Formal continuity and locomotion acceptance. Capture is optional and
## uses the actual rendered viewport after the real gestures on that route.
const Port=preload("res://scenes/port_hub_preview.tscn")
const Art=preload("res://scripts/jobs/port_hub/waterfront.gd")
var h
var out:=""
var checks:=0
var bad:=0
func _initialize()->void:_test.call_deferred()
func verify(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL PORT REWORK ",msg)
func wait(s:float)->void:
 await create_timer(s,false,true).timeout
func aim_at(world_pos:Vector3)->void:
 var d:Vector3=(world_pos-(h.body.position+Vector3.UP*1.60)).normalized()
 h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
func move_to(target:Vector2,time:float)->bool:
 var a:=InputEventScreenTouch.new()
 a.index=5;a.position=Vector2(74,441);a.pressed=true
 h.surface.gui_input.emit(a)
 var dr:=InputEventScreenDrag.new()
 dr.index=5
 var elapsed:=0.
 while elapsed<time:
  var offset:=target-Vector2(h.body.position.x,h.body.position.z)
  if offset.length()<.13:break
  var local:Vector3=Basis(Vector3.UP,-h.yaw)*Vector3(offset.x,0,offset.y).normalized()
  dr.position=a.position+Vector2(local.x,local.z)*65.
  h.surface.gui_input.emit(dr)
  await physics_frame
  elapsed+=1./float(Engine.physics_ticks_per_second)
 a.pressed=false;h.surface.gui_input.emit(a);await wait(.08)
 return target.distance_to(Vector2(h.body.position.x,h.body.position.z))<.28 and h.body.is_on_floor()
func still(name:String)->void:
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 var sub:SubViewport=h.voyage.viewport if is_instance_valid(h.voyage) else h.vp
 sub.render_target_update_mode=SubViewport.UPDATE_ONCE
 await RenderingServer.frame_post_draw
 var shot:=root.get_texture().get_image()
 if not shot.is_empty():shot.save_jpg(out.path_join(name+".jpg"),.95)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 root.size=Vector2i(960,540)
 var p:=Port.instantiate();root.add_child(p);await process_frame
 h=p.get_child(0)
 if not out.is_empty():h.vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
 await wait(.2)
 var t0:=Time.get_ticks_usec()
 verify(h.stage.name.begins_with("terminal_concourse") or h.stage.find_children("*Terrazzo*","MeshInstance3D",true,false).size()>0,"authored concourse model mounted, not old identical floor")
 print("CONCOURSE_STAGE ",h.stage.name," physical west/east wings; rooms=",h.door_rows.size())
 aim_at(Vector3(0,h.HEIGHT+1.65,7.3));await wait(.15)
 await still("01-first-floor-from-entry")
 verify(await move_to(Vector2(0,-.8),4.4),"real touch walks to new central public hall")
 aim_at(Vector3(5.5,h.HEIGHT+1.57,-1.15));await wait(.15)
 await still("02-concourse-and-ship-model")
 aim_at(Vector3(-5.4,h.HEIGHT+1.61,-2.16));await wait(.15)
 await still("03-auction-counter")
 verify(await move_to(Vector2(-6.85,1.42),4.6),"physically cross the main hall to the west overlook")
 aim_at(Vector3(6.75,h.HEIGHT+1.50,-.24));await wait(.18)
 await still("04-broad-concourse-and-wayfinding")
 verify(await move_to(Vector2(-7.73,.14),4.2),"west wing access across original x=2.46 office wall")
 aim_at(Vector3(-8.90,h.HEIGHT+1.65,0));await wait(.20)
 verify(h.contextual.get("key")== "door" and int(h.contextual.row.i)==1,"relocated auction room still has real own door")
 h.action.pressed.emit();await wait(.5)
 verify(h.door_rows[1].open and await move_to(Vector2(-10.22,.13),2.0),"walk through the relocated original service room door")
 aim_at(Vector3(0,h.HEIGHT+1.60,-.36));await wait(.15);await still("04b-wing-back-to-concourse")
 verify(await move_to(Vector2(-7.72,.1),2.) and await move_to(Vector2(0.,.16),4.0) and await move_to(Vector2(0.,-.91),1.2),"same public hall route returns through real passage")
 aim_at(Vector3(0,h.HEIGHT+1.6,-23.0));await wait(.15)
 verify(await move_to(Vector2(0,-21.65),8.6),"entrance through actual watched pier")
 aim_at(Vector3(-.6,h.HEIGHT+3.1,-10.65));await wait(.20)
 await still("05-same-terminal-from-working-pier")
 var facade:Node3D=h.terminal_facade
 var visible_before:=facade.visible
 verify(visible_before and facade.get_parent()==h.pier and h.contextual.get("key")== "sail","terminal visible plus physical pier entry")
 verify(h.pier.get_node_or_null("AssignedSever12")!=null,"same playable vessel physically present at berth before embark")
 var shore_berth:Vector3=h.pier.get_node("AssignedSever12").position
 var shore_pier:Transform3D=h.pier.global_transform
 var shore_house:Transform3D=facade.global_transform
 h.action.pressed.emit();await wait(.22)
 verify(is_instance_valid(h.voyage),"actual click embarks through existing ledger")
 if not is_instance_valid(h.voyage):quit(1);return
 var b=h.voyage
 if not out.is_empty():b.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 var dock:Node3D=b.harbor.get_node("AuthoredCentralPier")
 var house:Node3D=b.harbor.get_node("AuthoredHarborTerminal")
 verify(dock.scene_file_path==h.pier.scene_file_path and house.scene_file_path==facade.scene_file_path,"both states instantiate same pier and terminal resources")
 verify(dock.position.is_equal_approx(Art.nav_origin()) and house.position.is_equal_approx(dock.position),"metre origin rebase only: no scale, rotation, or distant facade")
 verify(house.basis.is_equal_approx(shore_house.basis) and dock.basis.is_equal_approx(shore_pier.basis) and shore_berth+dock.position==Vector3.ZERO,"same pier relative transform and exact working berth centre")
 verify(not b.voyage.touches_dock(b.voyage.berth) and b.voyage.clearance_at(b.voyage.berth)>0.,"correctly located launch hull does not intersect quay or bottom")
 for north in [1.,4.,8.,12.,16.,20.,30.,50.,75.,100.]:
  verify(not b.voyage.touches_dock(b.voyage.berth+Vector2(0,north)),"north launch lane free at %.0f m"%north)
 verify(house.get_node("VisibleConcourse").scene_file_path==h.stage.scene_file_path,"same public-hall model visible through the portal from deck")
 var target:Vector3=house.position+Vector3(0,2.60,-10.65)-b.camera.global_position
 b.yaw=atan2(-target.x,-target.z);b.pitch=atan2(target.y,Vector2(target.x,target.z).length());b._render();await wait(.22)
 await still("06-same-terminal-from-boat")
 var elapsed:float=(Time.get_ticks_usec()-t0)/1000.
 print("PORT REWORK ",checks-bad,"/",checks," actual elapsed host=",elapsed,"ms")
 p.queue_free();await process_frame;await process_frame
 quit(int(bad>0))
