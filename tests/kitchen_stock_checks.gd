extends SceneTree
const Stage=preload("res://scripts/kitchen/stage.gd")
const Sim=preload("res://scripts/kitchen/simulation.gd")
var checks:=0
var bad:=0

func _initialize():run.call_deferred()

func check(ok:bool,msg:String):
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",msg)

func run():
 var stage:=Stage.new()
 root.add_child(stage)
 await process_frame
 for id:String in stage.props:
  var ok:=true
  var meshes:Array=stage.props[id].find_children("*","MeshInstance3D",true,false)
  for n:MeshInstance3D in meshes:
   if not n.mesh is ArrayMesh:ok=false
  check(ok and not meshes.is_empty(),"stock authored: "+id)
 var s:=Sim.new()
 s.add("board","potato",120.)
 stage.set_food("board",s.vessels.board)
 var one:MeshInstance3D=stage.food_views.board.chunks[0]
 check(one.mesh==stage.stock_meshes.cut_potato,"potato rendered with real cut geometry")
 s.vessels.board.parts.clear()
 s.add("board","carrot",120.)
 stage.set_food("board",s.vessels.board)
 var changed:MeshInstance3D=stage.food_views.board.chunks[0]
 check(changed.mesh==stage.stock_meshes.cut_carrot and changed.mesh!=one.mesh,"different ingredient updates shape even at same piece count")
 s.add("bowl","milk",100.)
 stage.set_food("bowl",s.vessels.bowl)
 check(stage.food_views.bowl.surface.mesh==stage.stock_meshes.liquid,"liquid meniscus follows real bowl volume")
 var cake:Dictionary={"diameter_cm":16.,"thickness_mm":3.4,"offset":Vector2.ZERO,"cook":[0.,.70],"burn":[0.,.08],"side":0}
 s.vessels.pan.pancakes=[cake]
 stage.set_food("pan",s.vessels.pan)
 var disc:MeshInstance3D=stage.food_views.pan.discs[0]
 check(stage.food_views.pan.discs.size()==1 and disc.mesh.get_surface_count()==2,"one modeled pancake, separate face colors")
 var top:Color=disc.get_surface_override_material(1).albedo_color
 cake.side=1
 stage.set_food("pan",s.vessels.pan)
 check(top!=disc.get_surface_override_material(1).albedo_color,"flip shows the other cooked face")
 print("MODELED STOCK ",checks-bad,"/",checks)
 quit(1 if bad else 0)
