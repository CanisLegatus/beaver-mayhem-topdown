extends SceneTree
const Entry=preload("res://scenes/port_hub_preview.tscn")
var h
var out:=""
var frame_no:=0
var frame_count:=0
var film:=false
var capture_failed:=false
var just_stills:=false
func _initialize()->void:_test.call_deferred()
func _capture()->void:
 if not film:return
 frame_no+=1
 if frame_no%2!=0:return
 var im:=root.get_texture().get_image()
 if im.is_empty():capture_failed=true;return
 var err:=im.save_jpg(out.path_join("frames/port-%04d.jpg"%frame_count),.86)
 if err!=OK:capture_failed=true
 frame_count+=1
func _still(name:String)->void:
 await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 if im.is_empty() or im.save_jpg(out.path_join(name+".jpg"),.94)!=OK:capture_failed=true
func wait(s:float)->void:
 await create_timer(s,false,true).timeout
func aim_at(world_pos:Vector3)->void:
 var d:Vector3=(world_pos-(h.body.position+Vector3.UP*1.60)).normalized()
 h.yaw=atan2(-d.x,-d.z);h.pitch=asin(d.y)
func move(d:Vector2,s:float)->void:
 var a:=InputEventScreenTouch.new()
 a.index=5;a.position=Vector2(74,441);a.pressed=true
 h.surface.gui_input.emit(a)
 var dr:=InputEventScreenDrag.new()
 dr.index=5;dr.position=a.position+d
 h.surface.gui_input.emit(dr)
 await wait(s)
 a.pressed=false;h.surface.gui_input.emit(a)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
  elif a=="stills_only":just_stills=true
 if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
 DirAccess.make_dir_recursive_absolute(out.path_join("frames"))
 RenderingServer.frame_post_draw.connect(_capture)
 var scene:=Entry.instantiate();root.add_child(scene);await process_frame
 h=scene.get_child(0)
 # Curated stills have explicit fixed native positions; moving segment uses
 # real inputs and real physical elevator, no reposition or frame cuts.
 await wait(.35);h.body.position=Vector3(0,h.HEIGHT+.015,-17.0);aim_at(Vector3(-2.2,h.HEIGHT+.9,-21.7));await wait(.35)
 await _still("pier")
 h.body.position=Vector3(0,h.HEIGHT+.016,-8.55);aim_at(Vector3(-1.,h.HEIGHT+1.55,5.1));await wait(.35)
 await _still("lobby")
 h.body.position=Vector3(-1.07,h.HEIGHT+.02,-6.0);aim_at(Vector3(-2.46,h.HEIGHT+1.63,-6.0));await wait(.22)
 h.action.pressed.emit();await wait(.47);await move(Vector2(0,-62),.72);await wait(.22)
 await _still("market")
 if just_stills:
  for idx in [8,7,3,0]:
   h.floor_no=idx;h._build_floor(idx);h.pier.visible=false
   if idx==8:
    h.body.position=Vector3(0,idx*h.HEIGHT+.025,8.05);aim_at(Vector3(0,idx*h.HEIGHT+1.50,-9.6));await wait(.21);await _still("level-8")
   else:
    var z:=-6. if idx in [0,7] else 0.
    h.body.position=Vector3(-1.07,idx*h.HEIGHT+.025,z);aim_at(Vector3(-2.46,idx*h.HEIGHT+1.54,z));await wait(.15)
    h.action.pressed.emit();await wait(.46);await move(Vector2(0,-65),.74);await wait(.20)
    await _still("basement" if idx==0 else "passenger-salon" if idx==3 else "level-7")
  quit(int(capture_failed));return
 h.body.position=Vector3(0,h.HEIGHT+.02,8.48);aim_at(Vector3(0,h.HEIGHT+1.62,13.1));await wait(.35)
 film=not just_stills;await wait(.17 if just_stills else .43)
 await move(Vector2(0,-60),1.41);await wait(.36)
 await _still("elevator")
 h.action.pressed.emit();await wait(.6)
 if is_instance_valid(h.pane):
  for b in h.pane.find_children("*","Button",true,false):
   if b.text.begins_with("8 ·"):b.pressed.emit();break
 await wait(5.2)
 h.yaw=0.;h.pitch=-.012
 await move(Vector2(0,-60),1.55);await wait(.35)
 await _still("level-8")
 film=false
 print("PORT_HUB_FILM ",frame_count," frames / 15fps; arrived floor=",h.floor_no," body=",h.body.position)
 if h.floor_no!=8:capture_failed=true
 h.body.position=Vector3(0,8.*h.HEIGHT+.025,11.44);await wait(.25);await h.travel(7)
 h.body.position=Vector3(-1.06,7.*h.HEIGHT+.027,-6.0);aim_at(Vector3(-2.46,7.*h.HEIGHT+1.58,-6.0));await wait(.22)
 h.action.pressed.emit();await wait(.55)
 await move(Vector2(0,-65),.72);await wait(.21)
 await _still("level-7")
 h.body.position=Vector3(0,7.*h.HEIGHT+.025,11.44);await wait(.25);await h.travel(0)
 h.body.position=Vector3(-1.06,.027,0.0);aim_at(Vector3(-2.46,1.58,0.0));await wait(.22)
 h.action.pressed.emit();await wait(.55);await move(Vector2(0,-65),.79);await wait(.25)
 await _still("basement")
 quit(int(capture_failed))
