extends SceneTree
const Surface=preload("res://scripts/intellectual/strategy/surface.gd")
const P=preload("res://scripts/intellectual/strategy/provider.gd")
func _initialize()->void:
 call_deferred("_run")
func _run()->void:
 var cam:=Camera3D.new();root.add_child(cam);cam.position=Vector3(0,1.,1.);cam.look_at(Vector3.ZERO);cam.current=true
 var surface:=Surface.new();root.add_child(surface)
 for g in P.games():
  var s:=P.new_game(g.id,g.variants[0].id,42)
  surface.setup(g.id,s.variant,Vector2(.6,.6),cam)
  surface.show_view(P.view(s))
  await process_frame
  print(g.id," rendered nodes ",surface._nodes.size())
  assert(surface._nodes.size()==s.board.filter(func(p):return p!=null).size())
 quit()
