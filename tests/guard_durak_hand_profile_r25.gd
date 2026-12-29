extends SceneTree
# Cold/repeat construction microprofile in the public jobs lab. Durations are
# synchronous dispatch only, not presented frame or phone GPU timings.
const Game=preload("res://scripts/game.gd")
func _initialize()->void:_test.call_deferred()
func click(b:Button)->void:
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new()
  event.button_index=MOUSE_BUTTON_LEFT;event.position=b.get_global_rect().get_center();event.pressed=pressed
  root.push_input(event,true);await process_frame
 await process_frame
func stat(label:String)->void:
 var f:=FileAccess.open("/proc/self/status",FileAccess.READ)
 var rss:="n/a";var hwm:="n/a"
 if f:
  for i in 200:
   var line:=f.get_line()
   if line.begins_with("VmRSS:"):rss=line.strip_edges()
   if line.begins_with("VmHWM:"):hwm=line.strip_edges()
   if line=="" and f.eof_reached():break
 print("MEM ",label," ",rss," ",hwm," static_B=",int(Performance.get_monitor(Performance.MEMORY_STATIC))," renderer_estimate_B=",int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))," textures_B=",int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))," buffers_B=",int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)))
func sample(label:String, action:Callable)->int:
 var ts:=Time.get_ticks_usec();action.call();var dt:=Time.get_ticks_usec()-ts
 if label!="":print("DISPATCH ",label," us=",dt)
 return dt
func _test()->void:
 root.size=Vector2i(640,360)
 var g:=Game.new();root.add_child(g);await process_frame
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 seed(1367);stat("menu")
 await click(g.view.panel.get_node("GuardShiftLab"))
 var t:Control=g.view.guard_lab.screen.content
 while t.has_meta("guard_warming"):await process_frame
 stat("after_entry")
 var p=t.durak_panel
 # This fixture starts the deterministic board, not the live player's ledger.
 sample("actual_bet_menu_first",p.open_game)
 sample("actual_bet_menu_repeat",p._refresh)
 p._start(205)
 p._presenting_move=true # suppress asynchronous strategy work, keep hands fixed
 sample("first_hand_refresh",p._refresh)
 sample("repeat_hand_refresh",p._refresh)
 var fingerprint:=appearance(p)
 var baseline_path:=""
 for arg:String in OS.get_cmdline_user_args():
  if arg.begins_with("--baseline="):baseline_path=arg.trim_prefix("--baseline=")
 var old:Variant=null
 if not baseline_path.is_empty():
  old=load(baseline_path).new()
  old._stakes=p._stakes # Shared disposable fixture; refresh only reads it.
  old.lab_diagnostics=p.lab_diagnostics
  p.get_parent().add_child(old);old.show();old._start(205);old._presenting_move=true
  old._refresh()
  if appearance(old)!=fingerprint:printerr("FAIL unequal visible hands");quit(2);return
 var samples:Array[int]=[];var legacy:Array[int]=[]
 for i in 64:
  # Alternate order to distribute scheduling/thermal/shared-runner noise.
  if old and i%2==0:legacy.append(sample("",old._refresh))
  samples.append(sample("",p._refresh))
  if old and i%2!=0:legacy.append(sample("",old._refresh))
  await process_frame
 print("HAND_US opt=",distribution(samples)," old=",distribution(legacy)," style_signature=",hash(fingerprint)," visible_cards=",fingerprint.size())
 if old:old.hide()
 stat("hand")
 g.queue_free();await process_frame;await process_frame
 stat("closed");quit()


static func distribution(samples:Array[int])->Dictionary:
 if samples.is_empty():return {}
 samples.sort()
 return {"n":samples.size(),"p50":samples[ceili(.5*samples.size())-1],"p95":samples[ceili(.95*samples.size())-1],"p99":samples[ceili(.99*samples.size())-1],"max":samples[-1]}

static func appearance(p)->Array:
 var result:Array=[]
 for button in p._cards.get_children():
  if not button.visible:continue
  var row:Array=[button.text,button.disabled,button.custom_minimum_size]
  for state in ["normal","hover","pressed","disabled"]:
   var box:StyleBoxFlat=button.get_theme_stylebox(state)
   row.append([box.bg_color,box.border_color,box.border_width_left,box.corner_radius_top_left,box.content_margin_left])
  result.append(row)
 return result
