extends SceneTree
## External QA script launched with the actual production export via --main-pack,
## with no preview args. Do not pack the test into the released game.
func _initialize()->void:_run.call_deferred()
func _run()->void:
 if not OS.has_feature("world_30x_metropolis") or not OS.get_cmdline_user_args().is_empty():
  printerr("FAIL packaged harbor boot requires production feature and no preview arguments");quit(1);return
 var identity_path:=OS.get_environment("BEAVER_RELEASE_IDENTITY")
 var identity:Variant=JSON.parse_string(FileAccess.get_file_as_string(identity_path)) if not identity_path.is_empty() and FileAccess.file_exists(identity_path) else null
 if not identity is Dictionary or str(identity.get("version","")).is_empty() or str(identity.get("edition","")).is_empty():
  printerr("FAIL packaged boot requires the generated release identity");quit(1);return
 var expected_version:="v"+str(identity.version)
 var expected_title:=str(identity.edition)
 var g=load("res://scripts/game.gd").new();root.add_child(g)
 var deadline:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g.player):
  printerr("FAIL packaged Metropolis boot timed out");quit(1);return
 var model=g.level.model
 var store=load("res://scripts/investigation/save_store.gd")
 var coast=load("res://scripts/world/north_coast.gd")
 var harbor=coast.port("north-harbor-authority")
 var menu:Control=g.view.panel.get_node_or_null("FrontMenu")
 var ver:Label=menu.get_node_or_null("BuildVersion") if menu!=null else null
 var title:Label=menu.get_node_or_null("ReleaseTitle") if menu!=null else null
 var ok:bool=(g.mode=="menu" and model.north_coast_enabled and model.north_row()==-28
  and model.world_pack.layout_id=="world30-s60-g12-district-identity-v7"
  and model.investigation.people.size()==41552 and g.strategy.state.territories.size()==50
  and model.north_coast_links.get(harbor.id,{}).get("connected",false)
  and store.fixed_path_for(model)=="user://woodland-world-30x-north-coast-v1.dat"
  and store.WORLD_30X_DISTRICT_IDENTITY_PATH!=store.fixed_path_for(model)
  and ver!=null and title!=null and ver.text==expected_version and title.text==expected_title)
 if not ok:
  printerr("FAIL packaged harbor/default menu/slot/layout: mode=",g.mode," coast=",model.north_coast_enabled," row=",model.north_row()," layout=",model.world_pack.layout_id," people=",model.investigation.people.size()," territories=",g.strategy.state.territories.size()," connection=",model.north_coast_links.get(harbor.id,{})," slot=",store.fixed_path_for(model)," menu=",ver.text if ver!=null else "<missing>"," expected=",expected_version," title=",title.text if title!=null else "<missing>"," expected=",expected_title)
  quit(1);return
 print("PACK_NORTH_HARBOR_BOOT_OK people=41552 territories=50 row=-28 slot=north-coast-v1 edition=",expected_version," ",expected_title)
 if OS.get_environment("WORLD30_ISOLATED_QA")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
  printerr("FAIL packed save QA requires private empty XDG_DATA_HOME");quit(1);return
 var slot:String=store.fixed_path_for(model);var old_path:String=store.WORLD_30X_DISTRICT_IDENTITY_PATH
 if FileAccess.file_exists(slot) or FileAccess.file_exists(old_path):
  printerr("FAIL packed save QA will not overwrite existing files");quit(1);return
 var prior:=FileAccess.open(old_path,FileAccess.WRITE)
 prior.store_string("old-v7-preserved");prior.close()
 var old_hash:=FileAccess.get_sha256(old_path)
 var saver=store.new()
 var panel=load("res://scripts/systems/front_menu.gd").new();panel.game=g
 if panel.save_slots().size()!=1 or panel.save_slots()[0][0]!=slot or not panel.latest_save().is_empty() or saver.load_game(g,old_path)!=ERR_INVALID_PARAMETER:
  printerr("FAIL Continue or storage would use the old slot");quit(1);return
 g.resume();g.player.position=harbor.door;g.money=1234
 if saver.save_game(g)!=OK:
  printerr("FAIL new north coast save");quit(1);return
 g.money=0
 if saver.load_game(g)!=OK:
  printerr("FAIL new north coast reload");quit(1);return
 ok=g.money==1234 and g.player.position.distance_to(harbor.door)<.01 and g.level.model.north_coast_enabled and g.level.model.investigation.people.size()==41552 and panel.latest_save()==slot and FileAccess.get_sha256(old_path)==old_hash
 panel.free()
 if not ok:printerr("FAIL packed save restore or old V7 changed")
 else:print("PACK_NORTH_HARBOR_SAVE_OK new_slot=1 old_slot_unchanged=1 continue=1 harbor_position=1")
 g.queue_free();await process_frame;await process_frame;quit(int(not ok))
