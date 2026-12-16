extends SceneTree
const Festival=preload("res://scripts/world/square_festival.gd")
const Game=preload("res://scripts/game.gd")
const Civilian=preload("res://scripts/strategy/civilian_life.gd")
var checked:=0
var failed:=0

func _initialize():run.call_deferred()

func _check(ok:bool,note:String)->void:
 checked+=1
 if not ok:
  failed+=1
  if failed<25:printerr("FAIL square festival: ",note)

func _time(day:int,hour:float)->float:
 return (day-1)*Civilian.DAY+hour*30.-Civilian.OPEN

func _unit()->void:
 for day in range(1,50):
  for hour:float in [9.,18.999,19.,20.2,20.999,21.,23.99]:
   var out:=Festival.calendar(_time(day,hour))
   _check(out.day==day and out.active==(day%7==0 and hour>=19. and hour<21.),"weekly calendar and exact boundaries")
   _check(out.next>=day and out.next%7==0 and (out.next==day)==(day%7==0 and hour<21.),"printed next festival date")
 _check(Festival.calendar(0.).next==7 and not Festival.calendar(0.).active,"new game has no audio")
 _check(Festival.calendar(_time(7,21.)).next==14,"week advances after closing hour")
 _check(Civilian.clock_text(_time(7,19.))=="19:00" and Civilian.clock_text(_time(7,21.))=="21:00","native city time matches")

func _pulse(node)->void:
 node.clock=0.
 node._process(.23)

func _mount(g):
 for n in g.world.get_children():
  if n.get_script()==Festival:return n
 if "--require-hook" in OS.get_cmdline_user_args():return null
 var overlay:=Festival.new()
 if not overlay.setup(g):overlay.free();return null
 g.world.add_child(overlay)
 return overlay

func run()->void:
 _unit()
 if "--model-only" in OS.get_cmdline_user_args():
  print("Festival calendar ",checked," checks; ",failed," failures.")
  quit(1 if failed else 0);return
 root.size=Vector2i(960,540)
 var game=Game.new();root.add_child(game)
 await process_frame
 game.set_immortal(true);game.sound.muted=true
 var model=game.level.model
 _check(model.generation==10 and model.chunk_count==47,"real large-world scene")
 var festival=_mount(game)
 _check(is_instance_valid(festival),"hook mounts at real market square")
 if not is_instance_valid(festival):
  game.queue_free();await process_frame;quit(1);return
 var plaza:Dictionary=model.district_pilot.plaza
 var s=game.strategy.state
 game.strategy.set_process(false) # Control exact calendar boundary dates.
 var territory:Dictionary=s.territories[plaza.zone]
 _check(festival.get_child_count()==1 and festival.get_child(0) is AudioStreamPlayer2D and festival.bell.bus=="SFX",
  "one cancellable 2D voice; no physics, input, or spawned actors")
 if not is_instance_valid(festival.bell):
  game.queue_free();await process_frame;quit(1);return
 var stream:AudioStreamOggVorbis=festival.bell.stream
 _check(stream!=null and absf(stream.get_length()-2.55)<.03 and not stream.loop,"real non-looping 2.55 second OGG")
 _check(plaza.footprint.has_point(festival.site.flame) and model.chunks[plaza.cell].props.any(func(p):
  return p.position==festival.site.flame and p.get("regional_art","")=="quarter_civic/monument"),"existing native statue supports lights")
 s.time=_time(7,19.5)
 _pulse(festival)
 _check(festival.board_text=="" and not festival.illuminated and not festival.bell.playing and festival.heard_day==-1,"remote evening silent")
 s.time=_time(6,20.)
 game.player.position=plaza.workpoint
 game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();game.camera.force_update_scroll()
 await physics_frame;await physics_frame
 _pulse(festival)
 _check(festival.board_text.contains("день 7") and not festival.illuminated and not festival.bell.playing,"ordinary day announces date, no effects")
 s.time=_time(7,18.99)
 _pulse(festival)
 _check(festival.board_text.contains("сегодня") and not festival.illuminated,"same-day announcement")
 s.time=_time(7,19.01)
 _pulse(festival)
 _check(festival.illuminated and festival.heard_day==7 and not festival.bell.playing,"muted arrival lights silently")
 game.sound.muted=false
 _pulse(festival)
 _check(not festival.bell.playing,"unmute does not replay arrival")
 s.time=_time(14,19.01)
 _pulse(festival)
 _check(festival.illuminated and festival.bell.playing and festival.heard_day==14,"next week actual spatial bell")
 game.sound.muted=true
 festival._process(.001)
 _check(not festival.bell.playing and festival.illuminated,"mute stops active tail and preserves light")
 game.sound.muted=false
 s.time=_time(21,19.01)
 _pulse(festival)
 _check(festival.bell.playing,"later week still sounds on arrival")
 game.player.position=plaza.workpoint+Vector2(240,0)
 festival._process(.001)
 _check(not festival.bell.playing and festival.board_text.is_empty() and not festival.illuminated,"leaving range clears tail and dressing before board poll")
 game.player.position=plaza.workpoint
 _pulse(festival)
 _check(not festival.bell.playing and festival.illuminated,"same night return does not toll twice")
 s.time=_time(28,19.01)
 _pulse(festival)
 _check(festival.bell.playing,"fourth window has its own sound")
 game.world.hide()
 _check(not festival.bell.playing and not festival.illuminated and festival.board_text.is_empty(),"world hide stops audio in hidden map/room, not pause")
 game.world.show()
 _pulse(festival)
 _check(not festival.bell.playing,"visibility restore never resurrects tail")
 s.time=_time(35,19.01)
 territory.status="Contested"
 game.player.position=plaza.workpoint+Vector2(500,0)
 _pulse(festival)
 _check(festival.skipped_day==35 and not festival.illuminated and not festival.bell.playing,"battle cancels festival even while away")
 territory.status="Secure"
 game.player.position=plaza.workpoint
 _pulse(festival)
 _check(festival.skipped_day==35 and not festival.illuminated and festival.board_text.contains("отменён"),"no late relaunch after same-night siege")
 s.time=_time(42,19.01)
 _pulse(festival)
 _check(festival.illuminated and festival.bell.playing,"cancel never propagates to next week")
 s.time=_time(42,21.)
 _pulse(festival)
 _check(not festival.illuminated and not festival.bell.playing and festival.board_text.contains("день 49"),"21:00 closes and posts next date")
 _check(not festival.has_method("_input") and not festival.has_method("_unhandled_input"),"does not intercept native commands")
 game.queue_free();await process_frame
 print("Square festival native ",checked," checks, ",failed," failures.")
 quit(1 if failed else 0)
