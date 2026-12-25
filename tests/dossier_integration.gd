extends SceneTree
# Opt-in frame_post_draw PNGs; headless mode never claims images.
var g
var passed:=0
var failed:=0
var dest:=""
var gallery:=false
var refresh_only:=false
var journal_only:=false
func _initialize():call_deferred("run")
func ck(value:bool,what:String):
 if value:passed+=1
 else:failed+=1;push_error("FAIL "+what)
func ready_frames():
 await process_frame;await process_frame
func snap(name_:String):
 if dest.is_empty() or (refresh_only and name_ not in ["06-graphics","07-audio","08-controls","12-condition","15-world-news","16-journal"]):return
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image!=null and not image.is_empty():ck(image.save_png(dest+"/"+name_+".png")==OK,"write "+name_)
 else:ck(false,"read native framebuffer")
func tap(node:Control)->void:
 if node==null:ck(false,"missing UI tap target");return
 var pos=node.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new();t.index=0;t.pressed=pressed;t.position=pos;root.push_input(t,true)
  var m:=InputEventMouseButton.new();m.device=InputEvent.DEVICE_ID_EMULATION;m.position=pos;m.button_index=MOUSE_BUTTON_LEFT;m.pressed=pressed;root.push_input(m,true)
func find(id:String)->Control:return g.view.panel.find_child(id,true,false)
func run():
 for arg in OS.get_cmdline_user_args():
  if arg=="--journal-only":journal_only=true
  if arg=="--gallery":gallery=true
  if arg=="--refresh-gallery":gallery=true;refresh_only=true
  if arg.begins_with("--capture-dir="):dest=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(960,540);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 g=preload("res://scripts/game.gd").new();root.add_child(g);await ready_frames()
 if not journal_only:await snap("01-main")
 g.start_level(42);g.resume();g.sound.muted=true
 g.world.process_mode=Node.PROCESS_MODE_DISABLED;g.set_process(false);g.set_physics_process(false)
 g.view.refresh_values();await ready_frames()
 if journal_only:
  await journal_capture()
  print("JOURNAL actual: ",passed," passed, ",failed," failed.")
  g.queue_free();await ready_frames();quit(int(failed>0));return
 tap(g.view.hud.pause_button);await ready_frames()
 ck(g.mode=="paused" and find("PauseInventory")!=null,"real HUD opens pause")
 await snap("02-pause")
 tap(find("PauseInventory"));await ready_frames();ck(g.mode=="inventory" and find("FieldDossier")!=null,"pause opens bag")
 await snap("03-inventory")
 tap(find("TabCharacter"));await ready_frames();ck(find("Character_traits")!=null,"shared tab opens character")
 tap(find("Character_traits"));await ready_frames()
 await snap("04-character")
 tap(find("TabFactions"));await ready_frames();ck(g.mode=="strategy" and find("Faction_beaver")!=null,"shared tab opens faction strategy")
 tap(find("Faction_spacex"));await ready_frames()
 await snap("05-factions")
 tap(find("DossierMap"));await ready_frames();ck(g.mode=="map" and g.view.map_open,"faction map opens real atlas")
 g.resume();await ready_frames();ck(g.mode=="playing" and not g.view.map_open,"atlas flags reset")
 g.view.weapon_inventory();await ready_frames();ck(g.view.dossier_state.get("inventory.category","")=="weapons","HUD weapon shortcut selects weapons")
 g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await ready_frames();ck(g.mode=="playing" and find("FieldDossier")==null,"Android back clears reader & timers")
 if gallery:await expanded_gallery()
 print("DOSSIER integration: ",passed," passed, ",failed," failed.")
 g.queue_free();await ready_frames();quit(int(failed>0))

func shown(id:String,filename:String):
 var node=find(id)
 ck(is_instance_valid(node),"visible button "+id)
 if not is_instance_valid(node):return
 tap(node);await ready_frames();await snap(filename)

func expanded_gallery():
 # Use a nonpersistent QA campaign; regular screens and object data, not recreated visuals.
 g.jigota_charge.refill()
 g.inventory.counts.heal=2;g.inventory.take_book("thimble")
 g.money=125;g.player.hp=50
 g.show_screen("paused");await shown("Settings","06-graphics")
 await shown("Tab_audio","07-audio");await shown("Tab_controls","08-controls")
 tap(find("Back"));await ready_frames()
 await shown("PauseInventory","09-bag-populated")
 await shown("InventoryTab_supplies","10-supplies");await shown("InventoryTab_books","11-books")
 tap(find("TabCharacter"));await ready_frames();await shown("Character_vital","12-condition");await shown("Character_records","13-records")
 await shown("TabFactions","14-diplomacy");await shown("DossierNews","15-world-news")
 g.resume()
 await journal_capture()
 await shown("Journal_work","17-journal-work")
 g.resume();g.show_screen("paused");await shown("PauseJobs","18-job-board")
 g.work_board.leave();g.show_screen("paused");await shown("Lab","19-lab")
 root.size=Vector2i(2048,921);root.content_scale_size=Vector2i(960,540);root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 await ready_frames();g.view.refresh_values()
 g.resume();g.view.weapon_inventory();await ready_frames();await snap("20-wide-inventory")
 await shown("TabFactions","21-wide-factions")
 await shown("DossierMap","22-wide-atlas")
 g.resume()

func journal_capture():
 var speaker={"id":"metro.plotina.courier.dunya","voice":"v.dunya","name":"Дуня","place":"metro","role":"courier","faction":"beaver","district":"Плотина"}
 var reply=g.social_dialogue.preview(speaker,"t.start.base","p.basket.1")
 ck(g.social_dialogue.accept(speaker,reply),"authored conversation entered real journal memory")
 g.view.journal();await ready_frames()
 ck(find("Journal_stories")!=null and find("Journal_case")==null,"fresh journal contains real conversations, no retired case tab")
 await snap("16-journal")
