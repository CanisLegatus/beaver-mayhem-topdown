extends SceneTree
# Cold resource residency and identical collision geometry on the actual quarry assets.
# Launch via --headless --path . -s res://tests/digger_r27_scene_cost.gd
const OLD_SITE := "res://assets/jobs/mining/digger-site.glb"
const LAB := "res://scripts/jobs/mining/lab.gd"
var labs := ["digger-hut","digger-door","digger-ore-bin","digger-diesel-stash"]
func _initialize()->void:_measure.call_deferred()
func _measure()->void:
 var prior:=ResourceLoader.has_cached(OLD_SITE)
 var m0:=OS.get_static_memory_usage()
 var t:=Time.get_ticks_usec()
 var lab_script=load(LAB)
 var loaded_us:=Time.get_ticks_usec()-t
 var after:=ResourceLoader.has_cached(OLD_SITE)
 var total_bytes:=OS.get_static_memory_usage()-m0
 var art:Array=[]
 for id in labs:art.append(load("res://assets/jobs/mining/%s.glb"%id))
 var decal=load("res://assets/jobs/mining/digger-site-upgrade.glb")
 var elapsed:Array[int]=[]
 var sig:=0;var count:=0;var tris:=0;var failures:=0
 if not prior and after and not "baseline" in OS.get_cmdline_user_args():
  failures+=1;printerr("Unused fallback was retained during ordinary quarry startup")
 for iteration in 12:
  var lab=lab_script.new()
  var meshes:Array[Node3D]=[]
  for model in art:meshes.append(model.instantiate())
  var site:Node3D=decal.instantiate()
  var begin:=Time.get_ticks_usec()
  for i in meshes.size():lab._collision_model(meshes[i],i==1)
  for body in site.find_children("C_*","MeshInstance3D",true,false):lab._collision_model(body,false,true)
  elapsed.append(Time.get_ticks_usec()-begin)
  meshes.append(site)
  if iteration==0:
   for model in meshes:
    for m in model.find_children("*","MeshInstance3D",true,false):
     for b:Node in m.get_children():
      if not b is PhysicsBody3D:continue
      var shape:ConcavePolygonShape3D=b.get_child(0).shape
      var pts:=shape.get_faces()
      if pts != m.mesh.get_faces() or not shape.backface_collision:failures+=1
      sig=hash([sig,pts,b.get_class(),b.collision_layer,b.collision_mask])
      tris+=pts.size()/3;count+=1
  for model in meshes:model.free()
  lab.free()
 elapsed.sort()
 # Isolate the actual fallback cost from unrelated full-process variation.
 var before_fallback:=OS.get_static_memory_usage()
 var fb_time:=Time.get_ticks_usec()
 var fallback=load(OLD_SITE)
 var fb_cost:=Time.get_ticks_usec()-fb_time
 var fb_bytes:=OS.get_static_memory_usage()-before_fallback
 if fallback==null:failures+=1
 print("R27_QUARRY_FALLBACK isolated_bytes=",fb_bytes," explicit_load_us=",fb_cost)
 print("R27_QUARRY_MODELS samples_us=",elapsed," cold_load_us=",loaded_us," static_bytes=",total_bytes," fallback_cache=",prior,"->",after," colliders=",count," tris=",tris," hash=",sig," errors=",failures)
 quit(0 if count>0 and tris>0 and failures==0 else 1)
