extends "res://tests/guard_walk_runtime.gd"
## Capture each actual physical game at its authentic guard table. The
## disposable test profile starts a new session per title, never changes
## production save functions. No screenshots of synthetic/staged UI.
const Checkin=preload("res://tests/guard_context_fixture.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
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
 # Only the graphics test skips expensive software rendering DURING
 # warmup. The real warm transitions run and restore state. Real shots
 # are rendered with 3D enabled, actual native viewpoint and meshes.
 if graphics:table.viewport.disable_3d=true;sparse_capture=true
 var started:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-started<180000:await process_frame
 if table.has_meta("guard_warming"):printerr("FAIL gallery warm timed out");quit(1);return
 if graphics:table.viewport.disable_3d=false;table.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 head=table.head_look;flow=table.supply;walker=head.walk
 if not Checkin.checked_in(table):printerr("FAIL gallery check-in");quit(1);return
 # Illuminate the actual cabin using existing circuits, not private render lights.
 table.toggle_guard_breaker("breaker_7");table.toggle_guard_breaker("breaker_8")
 var active_kind:=""
 for row:Dictionary in Registry.descriptors():
  if row.id not in ["freecell","spider","pyramid","bridge","whist","holdem"]:continue
  var kind:="solo" if int(row.get("players",1))==1 else "multi"
  if kind!=active_kind:active_kind=kind
  table.open_card_games(kind)
  await wait(.42)
  var host:Control=table.card_game_host
  if not is_instance_valid(host) or host._page!="catalog":
   printerr("FAIL gallery catalog ",row.id);quit(1);return
  # The same host/async pipeline as the catalog. Fixed seed and no
  # buy-in only in this isolated test so that each observer is repeatable.
  var variant:String=row.variants[0].id
  host._start_async(row.id,variant,"random",32,0)
  started=Time.get_ticks_msec()
  while host._page!="game" and Time.get_ticks_msec()-started<12000:await process_frame
  if host._page!="game":printerr("FAIL gallery game ",row.id);quit(1);return
  await wait(.9)
  check(host.session.data.game==row.id and is_instance_valid(table.card_spatial_surface) and table.card_spatial_surface.is_visible_in_tree(),"physical "+row.id)
  check(table.card_spatial_surface.find_children("*","MeshInstance3D",true,false).size()>0,"real mesh "+row.id)
  await native_frame("physical-"+row.id)
  table.close_guard_overlay()
  await wait(.5)
  # This is a disposable gallery only; deliberately discard the finished
  # showcase slot rather than giving the product a redeal exploit.
  table.card_games.slots.erase("guard:"+kind)
  await process_frame
 print("SPATIAL GALLERY ",checks-failure,"/",checks)
 g.queue_free();await process_frame;await process_frame;quit(int(failure>0))
