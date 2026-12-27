extends SceneTree
# The dog waits in her own corner until she is invited to play.
const Table:=preload("res://scripts/jobs/freecell_table.gd")
const FreeCell:=preload("res://scripts/jobs/freecell.gd")
const Night:=preload("res://scripts/jobs/guard_night.gd")

const Context=preload("res://tests/guard_context_fixture.gd")

func _initialize()->void:_run.call_deferred()

func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(960,540)
 var shift:=FreeCell.create(4482)
 shift.night=Night.create(4482)
 var table:=Table.new();root.add_child(table)
 table.setup(shift,func(_action):pass,false)
 await process_frame
 var dog:Node3D=table.cozy.dog
 var link:Node=table.zhuchka_link
 var b:Node=link.behavior
 var bed:Vector3=dog.global_position
 var calls:=0
 # Longer than the retired schedule's earliest spontaneous player visit.
 while calls<1600:
  table._process(.05)
  if Night.active(shift.night):
   Night.intercept(shift.night,"dogs" if shift.night.dogs<=0.0 else "bang")
  calls+=1
 if b._route!=&"bed" or table.dog_view or dog.travel_active() or dog.global_position.distance_to(bed)>.01:
  printerr("Dog spontaneously left bed.");quit(1);return
 if not Context.focus(table,"dog"):
  printerr("Dog context unavailable.");quit(1);return
 for press in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=table.head_look.primary.get_global_rect().get_center();event.pressed=press;event.index=4
  root.push_input(event,true);await process_frame
 if not table.durak_panel.visible or not dog.travel_active():
  printerr("Actual play request did not summon dog.");quit(1);return
 await create_timer(4.2).timeout
 var mark:Vector3=link.route_marks[&"table"]
 if dog.global_position.distance_to(mark)>.01 or dog.global_position.distance_to(bed)<.6 or dog.pose_name!=&"sitting":
  printerr("Dog did not approach and sit.");quit(1);return
 table.durak_panel.close_game()
 if not table.durak_panel.has_live_deal() or b.playing:
  printerr("Pause did not retain the hand and release dog.");quit(1);return
 await create_timer(4.2).timeout
 if dog.global_position.distance_to(bed)>.01 or dog.pose_name not in [&"lying",&"sleeping"]:
  printerr("Dog failed to return from actual game stand.");quit(1);return
 print("Zhuchka invited production route: 6/6")
 table.queue_free()
 await process_frame
 quit()
