extends SceneTree
# Asset and articulation regression, independent of world boot.
const Lab=preload("res://scripts/jobs/fashion/lab.gd")
const Venue=preload("res://assets/jobs/fashion/atelier-nocturne.glb")
var passed:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,message:String)->void:
 if ok:passed+=1
 else:failed+=1;printerr("FAIL ",message)
func _test()->void:
 var asset:=Venue.instantiate()
 root.add_child(asset)
 var meshes:=asset.find_children("*","MeshInstance3D",true,false)
 var surfaces:=0
 var triangles:=0
 for n in meshes:
  for i in n.mesh.get_surface_count():
   var j:int=n.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()
   triangles+=j/3
   surfaces+=1
 check(meshes.size()==9,"five named static batches plus four separate furniture leaves")
 check(surfaces<=68,"venue draw surfaces <= 68")
 check(triangles>=30000 and triangles<=120000,"details within authored mobile triangle budget")
 for component in ["Runway_room","Catwalk_and_jury","Catwalk_seats","Proscenium","Dressing_room"]:
  check(asset.find_children("*"+component,"MeshInstance3D",true,false).size()==1,component+" batch")
 for i in range(4):check(asset.find_child("Cabinet_leaf_%d"%i,true,false)!=null,"articulated leaf "+str(i))
 asset.queue_free()
 var lab=Lab.new();root.add_child(lab);lab.begin(root,lab)
 while not lab.ready_play:await process_frame
 check(lab.wardrobe.size()==4,"all authored leaves found at real runtime")
 for i in range(4):
  var leaf:Node3D=lab.wardrobe[i].get_child(0)
  var before:Transform3D=leaf.global_transform
  lab._context_action(i)
  for n in 40:await process_frame
  check(not leaf.global_transform.is_equal_approx(before),"visible leaf moves "+str(i))
  if i==1:check(is_equal_approx(lab.wardrobe[i].position.x,Lab.CONTACTS[i].x+.29),"drawer uses a 29cm linear slide")
  else:check(is_equal_approx(absf(lab.wardrobe[i].rotation.y),1.48),"hinged doors use real pivot")
  lab._close_selector()
  for n in 40:await process_frame
  check(leaf.global_transform.is_equal_approx(before),"closes to rest without drift "+str(i))
 print("FASHION_VENUE_MESH %d/%d BATCHES %d MATERIAL_SURFACES %d TRIANGLES %d"%[passed,passed+failed,meshes.size(),surfaces,triangles])
 quit(1 if failed>0 else 0)
