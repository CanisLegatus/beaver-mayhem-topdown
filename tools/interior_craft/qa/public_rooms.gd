extends SceneTree
# Fixed test views of the standalone railway coach and the alternate day shift table.
func _initialize()->void:_run.call_deferred()
func shot(tag:String)->void:
 for _i in range(5):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+"/"+tag+".png")
func _run()->void:
 root.size=Vector2i(960,540)
 var ride=load("res://scripts/transit/ride.gd").new()
 var stops:Array=[{"name":"Лесное депо"},{"name":"Кленовая"}]
 ride.setup(null,{"mode":"metro","from":stops[0],"to":stops[1],"stops":stops,"seconds":40.})
 root.add_child(ride);await process_frame;ride.set_process(false);ride._step(.0)
 var cam:Camera3D=ride.camera
 cam.global_position=ride.cabin.to_global(Vector3(.21,1.35,1.70));cam.look_at(ride.cabin.to_global(Vector3(1.48,.68,3.55)))
 await shot("standalone-coach");ride.queue_free();await process_frame;await process_frame
 var day=load("res://scripts/jobs/freecell_table.gd").new();var state=load("res://scripts/jobs/freecell.gd").create(42)
 day.setup(state,func(_a):pass,false);root.add_child(day);await process_frame;day.set_process(false)
 var c:Camera3D=day.camera;c.projection=Camera3D.PROJECTION_PERSPECTIVE;c.fov=65
 c.global_position=Vector3(3.2,3.2,7.77);c.look_at(Vector3(-.2,.69,0))
 await shot("day-watch-table")
 day.queue_free();await process_frame;quit()
