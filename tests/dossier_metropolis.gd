extends SceneTree
# Release-map gate: real fixed Metropolis, real street HUD and physical civic portal.
const Main=preload("res://scenes/main.tscn")
var g
var passed:=0
var failed:=0
var dest:=""
func _initialize():run.call_deferred()
func ck(value:bool,what:String)->bool:
 if value:passed+=1
 else:failed+=1;printerr("FAIL "+what)
 return value
func frames():
 await physics_frame;await process_frame
func snap(name_:String):
 if dest.is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 ck(image!=null and not image.is_empty() and image.save_png(dest+"/"+name_+".png")==OK,"wrote gameplay screenshot")
 RenderingServer.render_loop_enabled=false
func tap(node:Control):
 if not ck(is_instance_valid(node),"active control exists"):return
 var p=node.get_global_rect().get_center()
 for pressed in [true,false]:
  var t:=InputEventScreenTouch.new();t.index=2;t.position=p;t.pressed=pressed;root.push_input(t,true)
  var m:=InputEventMouseButton.new();m.device=InputEvent.DEVICE_ID_EMULATION;m.position=p;m.pressed=pressed;m.button_index=MOUSE_BUTTON_LEFT;root.push_input(m,true)
func find(id:String):return g.view.panel.find_child(id,true,false)
func named_text(text_:String)->Button:
 for n in g.view.panel.find_children("*","Button",true,false):
  if n.is_visible_in_tree() and n.text==text_:return n
 return null
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):dest=arg.trim_prefix("--capture-dir=")
 if not dest.is_empty():RenderingServer.render_loop_enabled=false
 g=Main.instantiate();root.add_child(g)
 var until:=Time.get_ticks_msec()+120000
 while (g.level==null or g.mode=="loading") and Time.get_ticks_msec()<until:await process_frame
 if not ck(g.level!=null and g.mode!="loading" and g.level.model.generation==12,"real ×30 map ready"):quit(1);return
 g.resume();g.view.refresh_values();await frames();var hud=g.view.hud
 tap(hud.get_node_or_null("OpenCharacter"));await frames();ck(g.mode=="inventory" and find("CharacterPortrait")!=null,"real HUD identity card opens dossier")
 g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await frames()
 ck(g.mode=="playing" and g.view.panel.visible==false,"Back returns to street")
 tap(hud.command_button);await frames()
 ck(g.mode=="strategy" and find("Faction_beaver")!=null and named_text("Переговоры")==null,"street dossier read-only")
 g.resume()
 var site:Dictionary=g.level.model.civic_sites["zone-3-3"].civil_admin
 g.player.position=site.approach;g.level.stream_at(site.approach,true)
 g.strategy.update_structures();g.external_action_age=0.;await frames()
 if not ck(g._enter_resolved_building(g.building_portals.resolve(g.level,site.id)),"physical city hall entrance"):quit(1);return
 for room:Dictionary in g.separated.plan.rooms:
  if room.kind!=g.separated.plan.service_room:continue
  var r:=Rect2i(room.rect)
  for y in range(r.position.y,r.end.y):
   for x in range(r.position.x,r.end.x):
    var cell:=Vector2i(x,y)
    if g.separated._free(cell):g.separated.avatar=g.separated._centre(cell);break
   if g.separated.at_service():break
 g._open_administration_terminal();await frames()
 if not ck(g.administration_open and g.can_issue_civic_orders(),"actual registry grants permissions"):quit(1);return
 await snap("23-admin")
 var factions=named_text("Фракции")
 if factions==null:factions=named_text("Отношения")
 tap(factions);await frames()
 tap(find("Faction_beaver"));await frames()
 var terms=named_text("Переговоры")
 if not ck(terms!=null,"actual terminal exposes treaty negotiations"):quit(1);return
 tap(terms);await frames();tap(find("Offer_0"));await frames()
 ck(find("SignTreaty")!=null,"offer presents explicit signing action");await snap("24-treaty")
 g.resume();await frames();ck(g.mode=="building" and not g.administration_open,"close back to same administration")
 g.field_menu(g.view.inventory_panel);await frames();ck(g.mode=="inventory","shared room HUD inventory opens");g.resume();await frames()
 ck(g.mode=="building" and is_instance_valid(g.separated),"indoor inventory returns to room")
 print("METROPOLIS DOSSIER: ",passed," passed, ",failed," failed.")
 g.queue_free();await frames();quit(int(failed>0))
