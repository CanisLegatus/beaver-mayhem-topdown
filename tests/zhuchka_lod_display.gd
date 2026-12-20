extends SceneTree
# Native-only triangle/draw count test. No phone-throughput claims.
const HIGH=preload("res://assets/jobs/guard/zhuchka-rigged.glb")
const LOW=preload("res://assets/jobs/guard/zhuchka-rigged-low.glb")
var camera:Camera3D
var samples:Dictionary={}
func _initialize()->void:_run.call_deferred()

func _at(units:float)->Vector2i:
 camera.look_at_from_position(Vector3(units*.70,.52,units*.70),Vector3(0,.35,0))
 for _i in range(7):await process_frame
 return Vector2i(root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
  root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func _profile(scene:PackedScene,label:String)->void:
 var actor:=scene.instantiate()
 root.add_child(actor)
 var fur:=actor.find_child("FurDetail",true,false) as GeometryInstance3D
 if label=="low":fur.hide()
 for meters:float in [1.,4.,10.,20.]:
  samples[label+"-"+str(int(meters))]=await _at(meters)
 actor.queue_free()
 await process_frame

func _run()->void:
 if DisplayServer.get_name()=="headless":
  print("SKIP Zhuchka GPU LOD: needs actual graphics renderer")
  quit();return
 root.size=Vector2i(1280,720)
 camera=Camera3D.new();root.add_child(camera);camera.current=true
 await _profile(HIGH,"high")
 await _profile(LOW,"low")
 var high:Vector2i=samples["high-1"]
 var far:Vector2i=samples["high-20"]
 var low:Vector2i=samples["low-1"]
 print("Isolated Zhuchka rendered: primitives/draws ",JSON.stringify(samples))
 var passed:=high.x>10000 and far.x>0 and far.x<high.x*.67 and low.x>0 and low.x<high.x*.50 and low.y<high.y
 print("Zhuchka actual GPU LOD checks: ", "pass" if passed else "FAIL")
 quit(0 if passed else 1)
