extends "res://tests/guard_free_look.gd"
# Exercise the shipping body and collision world, not a synthetic shape microbenchmark.
const Fixture=preload("res://tests/guard_context_fixture.gd")

func _test()->void:
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 check(Fixture.checked_in(table),"shipping shift check-in")
 var walker=table.head_look.walk
 walker.set_physics_process(false)
 walker.active=true
 var count:=0;var triangles:=0;var box_count:=0
 for node in table.space.find_children("*","CollisionShape3D",true,false):
  if node.get_parent().collision_layer!=walker.MASK:continue
  count+=1
  if node.shape is ConcavePolygonShape3D:triangles+=node.shape.get_faces().size()/3
  elif node.shape is BoxShape3D:box_count+=1
 print("COLLISION_COUNT shapes=%d triangles=%d boxes=%d"%[count,triangles,box_count])
 await measure(walker,"open aisle",Vector3(-1.05,.026,-2.74),Vector3(0,0,1),true)
 await measure(walker,"desk contact",Vector3(-.72,.026,-3.05),Vector3(0,0,-1),false)
 await measure(walker,"desk slide",Vector3(-.72,.026,-3.05),Vector3(.34,0,-1).normalized(),false)
 print("COLLISION_PERF checks=%d failures=%d"%[checks,failure])
 quit(failure)

func measure(walker,label:String,start:Vector3,direction:Vector3,open:bool)->void:
 var times:Array[int]=[]
 var contact:=0;var moved:=0.;var lows:=INF
 walker._reset_motion(start)
 for i in 240:
  await physics_frame
  if open and i%18==0:walker._reset_motion(start)
  if label=="desk slide" and i%40==0:walker._reset_motion(start)
  var before:Vector3=walker.body.position
  walker.body.velocity=direction*walker.WALK_SPEED
  var stamp:=Time.get_ticks_usec()
  var collide:bool=walker.body.move_and_slide()
  times.append(Time.get_ticks_usec()-stamp)
  if collide:contact+=1
  var after:Vector3=walker.body.position
  moved+=Vector2(after.x-before.x,after.z-before.z).length()
  lows=minf(lows,after.z)
 times.sort()
 print("COLLISION_TEST %s median=%d p95=%d max=%d us hits=%d moved=%0.3f min_z=%0.3f"%[label,times[times.size()/2],times[int(times.size()*.95)],times[-1],contact,moved,lows])
 if open:
  check(contact<5 and moved>6.,"aisle stays passable")
 elif label=="desk contact":
  check(contact>200 and lows> -3.48 and lows< -3.15,"solid desktop blocks sustained input")
 else:
  check(contact>90 and lows> -3.48,"sliding against furniture cannot enter desk")
