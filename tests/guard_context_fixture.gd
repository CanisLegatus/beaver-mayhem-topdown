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
