extends SceneTree
const Model=preload("res://scripts/jobs/fashion/model.gd")
var total=0
var bad=0
func yes(ok:bool,what:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL ",what)
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var m=Model.new();root.add_child(m);await process_frame
 yes(m.rig.get_bone_count()>=15,"complete new skeleton")
 yes(m.anim.has_animation("catwalk") and m.anim.has_animation("pose") and m.anim.has_animation("idle"),"native animation clips")
 for s in ["Top","Pants","Shoes","Hair","Makeup"]:
  for v in range(3):
   yes(m.pieces.has(s+str(v)),"authored modular part "+s+str(v))
 for i in 3:
  m.equip([i,i,i,i,i])
  for s in ["Top","Pants","Shoes","Hair","Makeup"]:
   for j in 3:yes(m.pieces[s+str(j)].visible==(j==i),"actual visibility")
 m.style_walk(.085,.12)
 var b=m.rig.find_bone("foot_L")
 var foot=m.rig.get_bone_global_pose(b).origin
 m.style_walk(.24,.26)
 yes(foot.distance_to(m.rig.get_bone_global_pose(b).origin)>.02,"animated foot travels")
 for clip in ["itsallthesame","goth-rave","edgy-game-music"]:
  var a=load("res://assets/jobs/fashion/"+clip+".ogg")
  yes(a is AudioStreamOggVorbis and absf(a.get_length()-8.)<.08,"CC0 16-beat audio loop")
 print("FASHION_MODEL ",total-bad,"/",total)
 quit(bad)
