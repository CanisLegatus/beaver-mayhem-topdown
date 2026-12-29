extends SceneTree
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
func _initialize():run.call_deferred()
func run()->void:
 var room=Node3D.new();root.add_child(room)
 var cam=Camera3D.new();room.add_child(cam);cam.position=Vector3(0,1.3,1.);cam.look_at(Vector3.ZERO);cam.current=true
 var anchor=Node3D.new();room.add_child(anchor)
 var data=Store.fresh();var record=Store.create(data,"fixture","board","shogi",77)
 var host=Host.new();host.setup(data,record.id,anchor,cam,Vector2(.84,.77));room.add_child(host)
 var until:=Time.get_ticks_msec()+30000
 while not host._ready_session and Time.get_ticks_msec()<until:await process_frame
 if not host._ready_session:
  printerr("FAIL native host ready");quit(1);return
 var legal:Array=host.provider.legal_actions(record.state,0)
 if legal.is_empty() or not host.action_requested(legal[0]):
  printerr("FAIL native host human move");quit(1);return
 while int(record.get("moves",0))<2 and Time.get_ticks_msec()<until:await process_frame
 var ok:bool=int(record.get("moves",0))>=2 and not host._native_identity.is_empty() and host.provider.validate(record.state)
 print("NATIVE HOST ",ok," identity=",host._native_identity," revisions=",record.revision," moves=",record.moves)
 host.suspend();room.queue_free();await process_frame;quit(0 if ok else 1)
