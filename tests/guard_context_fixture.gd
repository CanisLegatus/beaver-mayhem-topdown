extends RefCounted
## Deterministic eye target for mechanic-specific tests. The new free-look
## integration test separately exercises the full public swipe path.
static func focus(table:Control,key:String)->bool:
 var look=table.head_look
 if not is_instance_valid(look):return false
 if not look.looking:look._start_look()
 var target:Array=look._targets().get(key,[])
 if target.is_empty():return false
 look._angles(Basis.looking_at(target[0]-look.wanted.origin,Vector3.UP))
 look._target()
 for i in 12:look.step(.05)
 return look.tool==key and look.primary.is_visible_in_tree() and not look.primary.disabled

static func drink_target(table:Control)->String:
 return "cup" if table.tea.amount>.05 else "kettle"

# Same guard gesture recognizer; unlike a hidden old button, this really enters
# the view via the quick vertical lookout gesture. Camera progression is not
# overridden, and tests still inspect the real tween and projection.
static func window(table:Control)->bool:
 var look=table.head_look
 if table.view_in_motion:return false
 if not look.looking:look._start_look()
 look._angles(table.window_transform.basis)
 look._target()
 var start:=InputEventScreenTouch.new()
 start.position=Vector2(12.,200.);start.index=15;start.pressed=true
 var drag:=InputEventScreenDrag.new()
 drag.position=Vector2(12.,35.);drag.relative=drag.position-start.position;drag.index=15
 var end:=InputEventScreenTouch.new()
 end.position=drag.position;end.index=15;end.pressed=false
 look.input(start);look.input(drag);look.input(end)
 return table.night.outside


# Only fixture setup for old mechanic-specific tests: start via the real
# physical target/transaction, then position the seated player as those
# tests originally expected. Full street-to-terminal touch route is a
# separate mandatory guard_checkin_runtime test, no teleport there.
static func checked_in(table:Control)->bool:
 if not table.checkin_waiting():return true
 var head=table.head_look;var walk=head.walk
 walk._reset_motion(Vector3(-1.55,.032,-3.18))
 walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(table.CHECKIN_TARGET-eye,Vector3.UP),eye)
 table.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 if head.tool!="checkin" or not table.check_in():return false
 walk.active=false;walk.suspended=false;walk._reset_motion(walk.STAND);walk._set_outdoor(false)
 table._switch_guard_view("desk",false)
 table._refresh_watch()
 return not table.checkin_waiting() and table.is_at_table()
