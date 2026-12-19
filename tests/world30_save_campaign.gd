extends SceneTree
# Cold process in an empty private data root only; exercises the same F5/F9 storage.
const Scene=preload("res://scenes/main.tscn")
const Store=preload("res://scripts/investigation/save_store.gd")
var failed:=false
func check(ok:bool,what:String)->bool:
 print("PASS " if ok else "FAIL ",what)
 if not ok:failed=true
 return ok
func _initialize():run.call_deferred()
func run():
 if OS.get_environment("WORLD30_ISOLATED_QA")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists(Store.WORLD_30X_PATH):
  printerr("Requires fresh isolated XDG_DATA_HOME and WORLD30_ISOLATED_QA=1.");quit(1);return
 var g=Scene.instantiate();root.add_child(g)
 var until:=Time.get_ticks_msec()+150000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if not check(g.level!=null and g.level.model.generation==12,"fixed world installed"):quit(1);return
 var c=g.level.model.investigation
 var name0:Variant=c.people.keys()[0]
 var dead:Variant=c.people.keys()[-1]
 var lot:Variant=g.level.model.civilians.buildings.keys()[0]
 var zone:="zone-2-2"
 c.people[name0]["test_progress"]=831;c.people.erase(dead)
 c.room_vitals={"probe-room":{"npc":{"hp":19}}}
 g.level.model.civilians.buildings[lot]["destroyed"]=true
 g.strategy.state.territories[zone].base_hp=218.0
 var store:=Store.new()
 if not check(store.save_game(g)==OK,"save dynamic state"):quit(1);return
 var f:=FileAccess.open(Store.WORLD_30X_PATH,FileAccess.READ)
 var bytes:=f.get_length()
 var s:Dictionary=f.get_var(false);f.close()
 check(not s.strategy.has("logistics") and not s.strategy.has("adjacency") and not s.strategy.territories[zone].has("cells") and not s.case.has("people"),"save has no baked world, graph or duplicate roster")
 print("WORLD30_SAVE bytes=",bytes," case_bytes=",var_to_bytes(s.case).size()," residents=",c.people.size())
 g.strategy.state.territories[zone].base_hp=100
 if not check(store.load_game(g,Store.WORLD_30X_PATH)==OK,"load delta file"):quit(1);return
 c=g.level.model.investigation
 check(c.people[name0].get("test_progress")==831 and not c.people.has(dead),"record update and deletion retained")
 check(c.room_vitals.get("probe-room",{})=={"npc":{"hp":19}},"indoor vitals retained")
 check(g.level.model.civilians.buildings[lot].get("destroyed",false) and g.strategy.state.territories[zone].base_hp==218.0,"building and province damage retained")
 check(g.strategy.state.validate().is_empty() and not g.strategy.state.logistics.roads.points.is_empty(),"politics + road graph available after restore")
 s.fixed_layout="other-layout"
 f=FileAccess.open(Store.WORLD_30X_PATH,FileAccess.WRITE);f.store_var(s);f.close()
 var previous=g.level
 check(store.load_game(g,Store.WORLD_30X_PATH)==ERR_FILE_UNRECOGNIZED and g.level==previous,"mismatched layout rejected before touching live session")
 check(store.save_game(g)==ERR_FILE_UNRECOGNIZED,"incompatible slot left untouched on save")
 g.queue_free();await process_frame;await process_frame;quit(1 if failed else 0)
