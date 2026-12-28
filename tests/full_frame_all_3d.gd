extends SceneTree
const Game=preload("res://scripts/game.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")
var checks:=0
var failures:=0
var g:Node
var capture_dir:=""
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1;printerr("FAIL full-frame: ",label)
func frames(n:=3):
 for i in n:await process_frame
func shot(name:String):
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 check(img.get_size()==Vector2i(2048,921) and img.save_jpg(capture_dir.path_join(name+".jpg"),.90)==OK,"native image "+name)
 RenderingServer.render_loop_enabled=false
func tap(b:Control):
 if not is_instance_valid(b):check(false,"missing real UI control");return
 for down in [true,false]:
  var e:=InputEventScreenTouch.new();e.index=7;e.position=b.get_global_rect().get_center();e.pressed=down
  root.push_input(e,true);await process_frame
 await frames(2)
func whole(c:Control,label:String):
 var want:=root.get_visible_rect();var got:=c.get_global_rect()
 check(got.position.distance_to(want.position)<1. and got.size.distance_to(want.size)<1.,label+" covers physical view")
func aspect(v:SubViewport,screen:Control,label:String):
 check(is_instance_valid(v) and absf(float(v.size.x)/v.size.y-screen.size.x/screen.size.y)<.012,label+" camera aspect matches drawn view")
 var cam:=v.get_camera_3d()
 check(is_instance_valid(cam) and cam.project_ray_normal(Vector2(v.size)*.5).dot(-cam.global_basis.z)>.99999,label+" centre ray")
func pixels(w:Control)->Vector2i:
 # Compare with actual root framebuffer dimensions, not the binding helper.
 return Vector2i((w.get_global_rect().size*Vector2(root.size)/root.get_visible_rect().size).round())
func render_px(v:SubViewport,w:Control,label:String):
 var want:=pixels(w)
 if g.graphics.resolution!="native":
  var cap:=720 if g.graphics.resolution=="720p" else 540
  var factor:=minf(1.,float(cap)/mini(root.size.x,root.size.y))
  want=Vector2i((Vector2(want)*factor).round())
 check(Vector2(v.size-want).length()<=2.,label+" "+g.graphics.resolution+" target "+str(v.size)+" expected "+str(want))
func run():
 Input.emulate_mouse_from_touch=true
 if DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=true
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
 root.content_scale_size=Vector2i(960,540);root.size=Vector2i(2048,921)
 g=Game.new();g.low_quality=true;root.add_child(g);await frames()
 g.graphics.resolution="native"
 # Use the real ordinary public technical shift menu.
 var deadline:=Time.get_ticks_msec()+120000
 while g.mode=="loading" and Time.get_ticks_msec()<deadline:await process_frame
 check(g.mode=="menu","ordinary menu")
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("GuardShiftLab"))
 if not is_instance_valid(g.view.guard_lab):quit(1);return
 var table:Control=g.view.guard_lab.screen.content
 deadline=Time.get_ticks_msec()+120000
 while table.has_meta("guard_warming") and Time.get_ticks_msec()<deadline:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 await frames()
 check(not table.has_meta("guard_warming"),"guard scene genuinely warmed")
 var world_rect:=root.get_visible_rect();var picture:Rect2=table.table_hit.get_global_rect()
 check(picture.is_equal_approx(world_rect),"guard camera fills the entire screen without any bars")
 aspect(table.viewport,table.table_hit,"guard")
 render_px(table.viewport,table.table_hit,"guard 2048x921")
 check(table.viewport.msaa_3d==Viewport.MSAA_2X,"guard native has 2x edge AA")
 for ratio:Vector2i in [Vector2i(960,540),Vector2i(2712,1220)]:
  root.size=ratio;await frames(6)
  table.head_look.refresh()
  var safe:=Rect2(table.get_global_rect())
  var active:Array[Button]=[]
  for b:Button in [table.head_look.primary,table.head_look.secondary,table.dogs_button,table.salt.toggle]:
   if b.visible:active.append(b)
  for i:int in active.size():
   var rect:=active[i].get_global_rect()
   check(rect.position.x>=safe.position.x+safe.size.x*.69 and safe.encloses(rect),"safe right-hand action "+str(ratio))
   for j:int in range(i+1,active.size()):
    check(not rect.intersects(active[j].get_global_rect()),"right arc controls independent "+str(ratio))
 root.size=Vector2i(2712,1220);await frames(6)
 for mode in ["native","720p","540p","native"]:
  check(g.set_render_resolution(mode)==OK,"live setting applied "+mode);await frames(5)
  render_px(table.viewport,table.table_hit,"guard 2712x1220")
  aspect(table.viewport,table.table_hit,"guard after resolution change")
  check(table.viewport.msaa_3d==(Viewport.MSAA_2X if mode=="native" else Viewport.MSAA_DISABLED),"guard low-cost AA policy")
 root.size=Vector2i(2048,921);await frames(5)
 check(table.eyelids.get_global_rect().size.distance_to(world_rect.size)<1.,"guard sleep covers entire frame")
 check(table.salt.get_global_rect().is_equal_approx(picture),"guard aim overlay matches wide camera")
 await shot("01-guard-wide")
 check(Context.focus(table,"dog"),"actual physical Zhuchka context on wide HUD")
 await tap(table.head_look.primary);await create_timer(.8).timeout
 check(table.dog_view,"actual wide HUD turns to Zhuchka")
 await shot("02-zhuchka-wide")
 g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await frames(6)
 check(g.mode=="jobs" and not table.durak_panel.visible,"first Android Back closes the live card chooser")
 g.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await frames(6)
 check(g.mode=="jobs" and table.notice.text.contains("калитку"),"Android Back cannot substitute for physical checkout and gate")
 # Exit routing is exercised by guard_checkout_runtime_r9. Tear down this
 # fixture only, to continue reading layouts of the other actual scenes.
 g.view.guard_lab.leave();await frames(6)
 check(g.mode=="job_test_options" and g.view.panel.size.is_equal_approx(Vector2(960,540)),"2D job menu unchanged after fixture teardown")
 g.start_level(42,1);g.resume();g.sound.muted=true
 g.player.position=g.level.home_site.door;g.level.stream_at(g.player.position,true)
 await physics_frame;await physics_frame;g.interact();await frames()
 if g.home_room==null:check(false,"actual house entered");quit(1);return
 whole(g.home_room,"home cutaway")
 await shot("03-home-wide")
 var house=g.home_room
 # Real interaction point and activity opening. No engine opponent started.
 var entries:=[
  ["chess","chess_room",house.chess_interaction_point(),"sub","surface"],
  ["go","go_room",house.go_interaction_point(),"sub","surface"],
  ["twenty_one","twenty_one_room",house.twenty_one_interaction_point(),"sub","surface"],
  ["billiards","billiards_room",house.billiards_interaction_point(),"sub","scene"],
  ["kitchen","kitchen_room",house.kitchen_interaction_point(),"sub","scene"],
 ]
 for entry in entries:
  house.avatar=entry[2];await frames();g.interact()
  var ok:bool=await ActivityAwait.mounted(g,entry[1],30000);check(ok,"actual entry "+entry[0])
  if not ok:quit(1);return
  var room:Control=g.get(entry[1]);await frames(10)
  whole(room,entry[0]);aspect(room.get(entry[3]),room.get(entry[4]),entry[0]);render_px(room.get(entry[3]),room.get(entry[4]),entry[0])
  var ui:Control=room.get_node_or_null("SafeFrameUI")
  check(is_instance_valid(ui) and root.get_visible_rect().grow(1.).encloses(ui.get_global_rect()),entry[0]+" safe controls")
  root.size=Vector2i(2712,1220);await frames(6)
  render_px(room.get(entry[3]),room.get(entry[4]),entry[0]+" 2712x1220")
  g.set_render_resolution("720p");await frames(5);render_px(room.get(entry[3]),room.get(entry[4]),entry[0]+" 720p")
  g.set_render_resolution("native");await frames(5)
  root.size=Vector2i(960,540);await frames(5);whole(room,entry[0]+" 16:9");aspect(room.get(entry[3]),room.get(entry[4]),entry[0]+" 16:9")
  root.size=Vector2i(2048,921);await frames(5);whole(room,entry[0]+" resized wide");aspect(room.get(entry[3]),room.get(entry[4]),entry[0]+" resized wide")
  await create_timer(1.0).timeout
  await shot("04-"+entry[0]+"-wide")
  g.call("_return_from_"+entry[0]);await frames(4)
 # The hatch is an ordinary home interaction, with its native lift view.
 house.avatar=house.cell_center(house.cellar_hatch_cell());await frames();g.interact();await frames(5)
 if not is_instance_valid(house.cellar):check(false,"actual cellar entrance");quit(1);return
 whole(house.cellar,"basement lift");aspect(house.cellar.vp,house.cellar,"basement lift");render_px(house.cellar.vp,house.cellar,"basement lift");await shot("05-basement-wide")
 house.cellar._descend();var end:int=Time.get_ticks_msec()+30000
 while house.cellar.lift_mode and Time.get_ticks_msec()<end:await physics_frame
 check(not house.cellar.lift_mode,"actual maze loaded after lift")
 whole(house.cellar,"basement maze");aspect(house.cellar.vp,house.cellar,"basement maze");render_px(house.cellar.vp,house.cellar,"basement maze");await shot("05-basement-maze-wide")
 house._close_cellar();await frames()
 # Read a real owned book through the home bookcase and exercise its 3D cover.
 house.avatar=house.bookshelf_interaction_point();await frames();g.interact();await frames()
 check(is_instance_valid(g.book_library),"actual bookcase opened")
 if is_instance_valid(g.book_library):
  var first:String=preload("res://scripts/books/catalog.gd").FIRST
  await tap(g.book_library.actions[first]);await tap(g.book_library.actions[first])
  var opened:bool=await ActivityAwait.mounted(g,"book_reader",30000);check(opened,"actual book reader mounted")
  if opened:
   var reader=g.book_reader;await frames(5);whole(reader,"book reader");aspect(reader._inspection_view,reader._inspection,"book 3D cover");render_px(reader._inspection_view,reader._inspection,"book 3D cover")
   check(root.get_visible_rect().grow(1.).encloses(reader._close.get_global_rect()),"book close button in safe frame")
   await shot("06-book-wide");reader.close_reader();await frames(5)
   check(is_instance_valid(g.book_library) and g.book_library.selection==first,"book returns to selected shelf volume")
   if is_instance_valid(g.book_library):g.book_library.cancel();await frames(5)
 # Jigota's own maze uses a full screen texture and separate reticle.
 house.avatar=house.cell_center(house.Layout.JIGOTA_GATE)
 var found:bool=house._jigota_near()
 check(found,"jigota reachable")
 if found:
  g.interact();var ok:bool=await ActivityAwait.mounted(g,"jigota_trial",30000);check(ok,"actual jigota entrance")
  if ok:
   var trial=g.jigota_trial
   await create_timer(2.0).timeout;whole(trial,"jigota");aspect(trial.maze.viewport_3d,trial.maze,"jigota");render_px(trial.maze.viewport_3d,trial.maze,"jigota")
   await shot("07-jigota-wide");g._return_from_jigota(false);await frames()
 print("3D full frame ",checks-failures,"/",checks)
 g.queue_free();await frames();quit(1 if failures else 0)
