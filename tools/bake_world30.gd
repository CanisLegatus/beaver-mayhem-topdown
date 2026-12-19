extends SceneTree
# Offline authoring tool only. Never called by the game.
func _init():
 call_deferred("_bake")

func _bake():
 var started:=Time.get_ticks_msec()
 var m=preload("res://scripts/world/world_data.gd").new()
 print("WORLD30_BAKE generating fixed seed=60 generation=12")
 m.generate(60,12)
 if m.chunk_count!=257 or m.bases.size()!=49 or m.baked_transit.is_empty():
  push_error("world30 incomplete campaign, refusing to publish");quit(2);return
 var issues=m.investigation.validate()
 if not issues.is_empty():
  push_error("world30 invalid case: "+str(issues.slice(0,6)));quit(3);return
 var exterior=preload("res://scripts/home/exterior.gd")
 m.baked_home=exterior.find_site(m)
 if m.baked_home.is_empty():push_error("world30 no home");quit(3);return
 exterior.clear_apron(m,m.baked_home)
 var writer=load("res://tools/world30_writer.gd")
 if not writer or not writer.can_instantiate():quit(4);return
 var error=writer.new().write_world(m)
 print("WORLD30_BAKE elapsed_ms=",Time.get_ticks_msec()-started," result=",error)
 quit(0 if error==OK else 5)
