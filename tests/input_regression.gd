extends SceneTree
const Router=preload("res://scripts/input_router.gd")
var errors=0
func check(ok,msg):
 if not ok:errors+=1;push_error(msg)
 else:print("PASS ",msg)
func _initialize():
 var c=Router.new()
 var t=InputEventScreenTouch.new();t.index=7;t.pressed=true;t.position=Vector2(100,800);c.feed(t)
 var d=InputEventScreenDrag.new();d.index=7;d.position=Vector2(160,800);c.feed(d)
 var m=InputEventMouseButton.new();m.device=InputEvent.DEVICE_ID_EMULATION;m.button_index=MOUSE_BUTTON_LEFT;m.pressed=true;c.feed(m)
 var motion=InputEventMouseMotion.new();motion.device=InputEvent.DEVICE_ID_EMULATION;c.feed(motion)
 check(c.movement.x>0.9 and not c.firing() and not c.mouse_active,"left stick + emulated mouse never fires or changes mouse aim")
 t=InputEventScreenTouch.new();t.index=3;t.pressed=true;t.position=Vector2(420,800);c.feed(t)
 d=InputEventScreenDrag.new();d.index=3;d.position=Vector2(420,740);c.feed(d)
 check(c.firing() and c.aiming.y<-.9 and c.movement.x>.9,"independent simultaneous fingers")
 var saved=c.aiming
 d=InputEventScreenDrag.new();d.index=7;d.position=Vector2(100,740);c.feed(d)
 check(c.aiming==saved,"left drag preserves weapon direction")
 t=InputEventScreenTouch.new();t.index=7;t.canceled=true;c.release(t)
 check(c.left_id==-1 and c.right_id==3 and c.firing(),"canceled movement touch preserves fire")
 t=InputEventScreenTouch.new();t.index=3;t.pressed=false;c.release(t)
 check(not c.firing(),"right release stops firing")
 t=InputEventScreenTouch.new();t.index=8;t.pressed=true;t.position=Vector2(480,50);c.feed(t)
 check(c.right_id==-1 and not c.firing(),"HUD touch does not capture aim")
 m=InputEventMouseButton.new();m.device=0;m.button_index=MOUSE_BUTTON_LEFT;m.pressed=true;c.feed(m)
 check(c.firing() and c.mouse_active,"real Linux mouse still shoots")
 c.reset();check(not c.firing() and c.left_id==-1 and c.right_id==-1,"focus loss resets all input")
 quit(errors)
