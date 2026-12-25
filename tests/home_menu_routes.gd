extends SceneTree
const Game=preload("res://scripts/game.gd")
const Atlas=preload("res://scripts/home/residence_atlas.gd")
const FieldTap=preload("res://tests/field_hud_tap.gd")
var total:=0
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 total+=1
 if not ok:failures+=1;printerr("FAIL home menu route: ",label)
func _run()->void:
 var g:=Game.new();root.add_child(g);await process_frame
 var deadline:=Time.get_ticks_msec()+120000
 while g.mode=="loading" and Time.get_ticks_msec()<deadline:await process_frame
 check(g.mode=="menu" and Atlas.available(g.level.model),"new-game menu with actual Metropolis")
 if g.mode!="menu":quit(1);return
 var menu:Control=g.view.panel.get_node_or_null("FrontMenu")
 if menu==null:check(false,"front menu");quit(1);return
 var start:Button=menu.actions.get("NewGame")
 check(is_instance_valid(start),"real new game button")
 await FieldTap.tap(start);await process_frame
 check(g.mode=="residence" and not is_instance_valid(g.roulette),"no fictitious spinner, direct residence selection")
 var picker:Control=g.view.panel.get_node_or_null("ResidencePicker")
 if not is_instance_valid(picker):quit(1);return
 check(picker.cards.size()==3 and g.pending_look_id==g.CLASSIC_LOOK,"three homes, classic hero")
 await FieldTap.tap(picker.cards["beaver-bank-127"]);await FieldTap.tap(picker.confirm)
 await process_frame;await process_frame
 check(g.mode=="home" and g.player_look_id==g.CLASSIC_LOOK and g.residence_id=="beaver-bank-127","live campaign starts in selected home")
 if not is_instance_valid(g.home_room):quit(1);return
 var home:Control=g.home_room
 check(home.furnish_button.is_visible_in_tree() and home.furnish_button.size.y>=44.,"edit direct from home")
 await FieldTap.tap(home.furnish_button);await process_frame
 check(home.editing and not home.furnish_button.visible and home.editor_button.visible,"editor enter")
 await FieldTap.tap(home.editor_button);await process_frame
 check(not home.editing and home.furnish_button.visible,"editor exit")
 g.queue_free();await process_frame
 print("Home menu routes ",total-failures,"/",total);quit(1 if failures>0 else 0)
