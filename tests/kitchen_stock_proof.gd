extends "res://tests/kitchen_direct.gd"
# Run through the normal home interaction, then inspect real gameplay models.
func test(args):
 var expected_stock:=0
 for id:String in stage.props:
  var ms:Array=stage.props[id].find_children("*","MeshInstance3D",true,false)
  var modeled:=not ms.is_empty()
  for m:MeshInstance3D in ms:
   if not m.mesh is ArrayMesh:modeled=false
   if m.name.begins_with("Stock_"):expected_stock+=1
  check(modeled,id+" carries only authored ArrayMesh visual geometry")
 check(expected_stock==24 and stage.props.size()==34,"24 replaced and ten existing modeled items, all available")
 for key:String in ["burner_pan","burner_pot"]:
  check(stage.burner_knobs[key].mesh is ArrayMesh,key+" has authored control mesh")
 await view_at(Vector3(-1.32,1.05,-2.62),Vector3(-.14,-.27,.83))
 await capture("packaging")
 await view_at(Vector3(1.86,.884,.69),Vector3(-.28,-.27,.75))
 await capture("produce")
 await view_at(Vector3(2.94,1.06,-.95),Vector3(-.59,-.25,.78))
 await capture("ceramics")
 await view_at(Vector3(1.69,1.105,-2.47),Vector3(-.32,-.24,.76))
 await capture("cookware")
 # The game drives the same direct/scale/flame path with actual input events.
 await super.test(args)
