extends "res://tests/fps_log_parity.gd"
func run()->void:
 RenderingServer.render_loop_enabled=false
 await super.run()
func snap(id:String)->void:
 if not (id.ends_with("high") or id.ends_with("floor")):return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await super.snap(id)
 RenderingServer.render_loop_enabled=false
