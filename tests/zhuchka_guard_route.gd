extends SceneTree
# The owner goes ahead elsewhere while the real booth and BoneDry rig keep living.
const Table:=preload("res://scripts/jobs/freecell_table.gd")
const FreeCell:=preload("res://scripts/jobs/freecell.gd")
const Night:=preload("res://scripts/jobs/guard_night.gd")

func _initialize()->void:_run.call_deferred()

func _run()->void:
 root.size=Vector2i(960,540)
 var shift:=FreeCell.create(4482)
 shift.night=Night.create(4482)
 var table:=Table.new();root.add_child(table)
 table.setup(shift,func(_action):pass,false)
 var dog:Node3D=table.cozy.dog
 var link:Node=table.zhuchka_link
 var b:Node=link.behavior
 var bed:Vector3=dog.global_position
 var calls:=0
 # Simulate the passing of a quiet period. The player never selects the dog view.
 while b._route!=&"player" and calls<4000:
  table._process(.05)
  if Night.active(shift.night):
   Night.intercept(shift.night,"dogs" if shift.night.dogs<=0.0 else "bang")
  calls+=1
 if b._route!=&"player" or table.dog_view or not dog.has_method("go_to_mark"):
  printerr("Autonomous approach never requested or rig absent.");quit(1);return
 await create_timer(3.75).timeout
 var mark:Vector3=link.route_marks[&"player"]
 if dog.global_position.distance_to(mark)>.01 or dog.global_position.distance_to(bed)<.15 or dog.pose_name!=&"sitting":
  printerr("Approach did not actually walk and sit: ",dog.global_position,", target ",mark,", pose ",dog.pose_name);quit(1);return
 # Shift time and control both remain independent; after the private idle, the
 # same real dog returns to exactly its bed without a camera gesture.
 while b._route==&"player" and calls<4300:
  table._process(.05)
  calls+=1
 await create_timer(3.75).timeout
 if dog.global_position.distance_to(bed)>.01 or dog.pose_name not in [&"lying",&"sleeping"]:
  printerr("Dog failed to return from a real autonomous approach.");quit(1);return
 print("Zhuchka autonomous production route: 6/6")
 table.queue_free()
 await process_frame
 quit()
