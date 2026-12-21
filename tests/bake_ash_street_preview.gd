extends SceneTree
const Loader=preload("res://scripts/world/experiment_loader.gd")
const Site=preload("res://tests/ash_street_data.gd")
const Baked=preload("res://tests/ash_street_pack.gd")
func _initialize()->void:_bake.call_deferred()
func _bake()->void:
 var r=Loader.new().prepare_fixed(true,"",false)
 if not r.has("model"):printerr(r);quit(1);return
 var m=r.model
 if not Site.install(m):printerr("offline site geometry rejected");quit(2);return
 var err:=Baked.write_validated(m)
 print("ASH_BAKE result=",err," bytes=",FileAccess.get_size(Baked.FILE_NAME))
 m.investigation.model=null
 quit(int(err!=OK))
