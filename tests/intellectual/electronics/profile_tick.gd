extends SceneTree
# Ticks precomputed on CPU; measure only presentation show_view (not physics,
# provider computation or GPU). Frame spacing on real display separately.
const P=preload("res://scripts/intellectual/electronics/provider.gd")
const D=preload("res://scripts/intellectual/electronics/digital.gd")
const T=preload("res://scripts/intellectual/electronics/turing.gd")
const NewSurface=preload("res://scripts/intellectual/electronics/surface.gd")
func _initialize()->void:call_deferred("_test")
func percentile(values:Array,p:float)->float:
 var sorted=values.duplicate();sorted.sort()
 return float(sorted[clampi(ceili(p*sorted.size())-1,0,sorted.size()-1)])/1000.
func desc(v:Array)->Dictionary:return {"n":v.size(),"p50_ms":percentile(v,.5),"p95_ms":percentile(v,.95),"p99_ms":percentile(v,.99),"max_ms":percentile(v,1.)}
func series(game:String)->Array:
 var out=[]
 var state=D.cpu() if game=="digital_electronics" else T.fresh()
 if game=="turing_machine":
  T.add_rule(state,"start","_","start","1",1);T.add_rule(state,"start","1","start","1",1)
 for i in 220:
  state=D.advance(state,1) if game=="digital_electronics" else T.advance(state,1)
  out.append(P.view(state))
 return out
func bench(script:Script,game:String,views:Array,mode:String)->Dictionary:
 var scene=Node3D.new();root.add_child(scene)
 var camera=Camera3D.new();scene.add_child(camera);camera.position=Vector3(0,1.10,.50);camera.look_at(Vector3.ZERO);camera.current=true
 var surface=script.new();scene.add_child(surface);surface.setup(game,"cpu_lab" if game=="digital_electronics" else "sandbox",Vector2(1.12,.70) if game=="digital_electronics" else Vector2(1.05,.60),camera)
 if game=="digital_electronics":surface.tab=mode
 else:surface.tab="history"
 surface.show_view(views[0]);await process_frame
 var times=[];var frames=[];var node_ids=surface.parts.get_children().map(func(n):return n.get_instance_id())
 for i in range(1,views.size()):
  var f0=Time.get_ticks_usec()
  var t0=Time.get_ticks_usec()
  surface.show_view(views[i])
  var elapsed=Time.get_ticks_usec()-t0
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
  if i>20:times.append(elapsed);frames.append(Time.get_ticks_usec()-f0)
 var final_ids=surface.parts.get_children().map(func(n):return n.get_instance_id())
 var result={"show_view":desc(times),"loop":desc(frames),"same_part_nodes":node_ids==final_ids}
 scene.queue_free();await process_frame
 return result
func _test()->void:
 root.size=Vector2i(1280,720)
 var cpu=series("digital_electronics");var tape=series("turing_machine")
 var path=OS.get_environment("ELECTRONICS_BASELINE")
 var baseline:Script=load(path) if not path.is_empty() else null
 for game_mode in [["digital_electronics","trace",cpu],["digital_electronics","parts",cpu],["turing_machine","history",tape]]:
  var game:String=game_mode[0];var mode:String=game_mode[1];var v:Array=game_mode[2]
  if baseline!=null:print("BEFORE ",game,"/",mode,": ",JSON.stringify(await bench(baseline,game,v,mode)))
  print("AFTER ",game,"/",mode,": ",JSON.stringify(await bench(NewSurface,game,v,mode)))
 quit()
