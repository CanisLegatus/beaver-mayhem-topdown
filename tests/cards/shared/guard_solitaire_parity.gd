extends "res://tests/guard_walk_runtime.gd"
## Real guard lab, actual radial buttons, exact saved session and physical nodes.
const Checkin=preload("res://tests/guard_context_fixture.gd")

func _wait_solo()->bool:
 var deadline:=Time.get_ticks_msec()+15000
 while Time.get_ticks_msec()<deadline:
  if is_instance_valid(table.card_game_host) and table.card_game_host._page=="game" and not table.view_in_motion:return true
  await process_frame
 return false

func _card_hud_clear()->bool:
 var hit_rect:Rect2=table.table_hit.get_global_rect()
 var sx:=hit_rect.size/Vector2(table.viewport.size)
 var controls:Array=[head.primary.get_global_rect(),table.salt.toggle.get_global_rect(),head.action_caption.get_global_rect()]
 for node:Node3D in table.card_spatial_surface._active.values():
  var box:Rect2
  var first:=true
  for x:float in [-.5,.5]:
   for z:float in [-.7,.7]:
    var at:Vector2=hit_rect.position+table.camera.unproject_position(node.to_global(Vector3(x,0,z)))*sx
    if first:box=Rect2(at,Vector2.ZERO);first=false
    else:box=box.expand(at)
  for rect:Rect2 in controls:
   if box.intersects(rect):return false
 return true

func _test()->void:
 Input.emulate_mouse_from_touch=false;root.size=Vector2i(960,540)
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("capture="):pictures=arg.trim_prefix("capture=")
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 table=g.view.guard_lab.screen.content
 var graphics:=DisplayServer.get_name()!="headless"
 if graphics:table.viewport.disable_3d=true;sparse_capture=true
 var started:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-started<180000:await process_frame
 if table.has_meta("guard_warming"):printerr("FAIL solitaire parity warm");quit(1);return
 if graphics:table.viewport.disable_3d=false;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 head=table.head_look;flow=table.supply;walker=head.walk
 if not Checkin.checked_in(table):printerr("FAIL solitaire check-in");quit(1);return
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 table.open_card_games("solo")
 await wait(.55)
 if not is_instance_valid(table.card_game_host):printerr("FAIL no host");quit(1);return
 var host:Control=table.card_game_host
 host._start_async("klondike","draw1","random",32,0)
 if not await _wait_solo():printerr("FAIL no game");quit(1);return
 await wait(.6)
 var possible:Array=host.session.observe(0).actions
 check(not possible.is_empty(),"actual legal move")
 if possible.is_empty():quit(1);return
 host.panel.action_requested.emit(possible[0]);await wait(.35)
 var original:Dictionary=host.session.snapshot()
 var initial_nodes:Dictionary=table.card_spatial_surface._active.duplicate()
 var initial_surface:Node3D=table.card_spatial_surface
 var world_time:float=table.night.seconds
 check(original.moves==1,"one validated move")
 check(head.primary.visible and head.primary.text=="Встать","radial stand visible while cards are active")
 check(table.salt.toggle.visible,"radial rifle visible while cards are active")
 check(_card_hud_clear(),"direct actions do not cover the physical Klondike cards")
 print("SOLO HUD ",head.action_caption.get_global_rect()," footer=",host.panel._footer.get_global_rect()," rifle=",table.salt.toggle.get_global_rect()," stand=",head.primary.get_global_rect())
 check(head.action_caption.visible and not head.action_caption.get_global_rect().intersects(host.panel._footer.get_global_rect()) and not head.action_caption.get_global_rect().intersects(head.primary.get_global_rect()) and not head.action_caption.get_global_rect().intersects(table.salt.toggle.get_global_rect()),"stand caption clear of buttons and footer")
 var spider=load("res://scripts/cards/classic/provider.gd")
 var spider_view:Dictionary=spider.view(spider.new_game("spider","1suit",827,{"mode":"random"}),0)
 var actual_view:Dictionary=host.session.observe(0)
 table.card_spatial_surface.show_view(spider_view,false);await wait(.5)
 check(_card_hud_clear(),"direct actions clear ten-column Spider too")
 table.card_spatial_surface.show_view(actual_view,false);await wait(.5)
 initial_nodes=table.card_spatial_surface._active.duplicate()
 await native_frame("01-new-solo")
 await button(table.salt.toggle);await wait(1.0)
 check(table.salt.aimed and table.salt.fire.visible and not table.guard_overlay_open(),"existing draw opens actual combat HUD directly")
 check(table.solo_parked() and table.card_parked_solo_surface==initial_surface and initial_surface.visible,"same physical board remains on desk")
 check(table.card_games.slots["guard:solo"].session.state==original.state,"no redeal after drawing")
 for key in initial_nodes:check(initial_surface._active.get(key)==initial_nodes[key],"same card node "+key)
 var ammo:int=table.salt.rounds_left()
 await button(table.salt.fire);await wait(.2)
 check(table.salt.rounds_left()<ammo,"real in-game fire button consumes one round")
 check(table.night.seconds>world_time,"the shift continues")
 await native_frame("02-rifle-board-parked")
 await button(table.salt.toggle);await wait(.6)
 check(not table.salt.aimed,"holster")
 # Explicitly resume from the chair (no reset of the old session).
 table._refresh_watch()
 check(head.primary.visible and head.primary.text=="Продолжить пасьянс","seated HUD continuation after holster")
 await button(head.primary)
 if not await _wait_solo():printerr("FAIL resume after firearm");quit(1);return
 check(table.card_game_host.session.data.state==original.state,"resume exact deal after draw and fire")
 check(table.card_game_host.session.data.moves==original.moves,"same move count")
 await wait(.45)
 check(head.primary.visible and head.primary.text=="Встать" and not head.primary.disabled,"stand available after resumed camera settles")
 await button(head.primary);await wait(1.20)
 print("STAND TRACE active=",walker.active," overlay=",table.guard_overlay_kind," parked=",table.solo_parked()," camera_motion=",table.view_in_motion," tool=",head.tool)
 check(walker.active and not table.guard_overlay_open() and table.solo_parked(),"actual stand leaves parked cards and movement active")
 check(table.card_parked_solo_surface==initial_surface and initial_surface.visible,"stand preserves physical surface")
 await native_frame("03-standing-board")
 # Real chair action from its normal stand point; helper uses ordinary HUD.
 await button(walker.button)
 if not await _wait_solo():printerr("FAIL resume by chair");quit(1);return
 check(table.card_game_host.session.data.state==original.state,"chair restores exact state")
 check(not walker.active,"sitting physically")
 await native_frame("04-resumed")
 table.close_guard_overlay()
 await process_frame
 check(table.solo_parked() and table.card_games.slots["guard:solo"].session.state==original.state,"close also parks")
 print("SOLITAIRE PARITY ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
