extends SceneTree
# Integrated, deterministic replay using stock Game, actors, FieldHUD, touch events and projectile owner.
# With --capture-dir an actual viewport renderer is mandatory (no render mock).
var game
var failures:=0
var count:=0
var capture:=""
var h
var a
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->void:
 count+=1
 if not ok:failures+=1;push_error("FAIL "+msg)
 else:print("PASS ",msg)
func refresh()->void:
 game.view.refresh_values();h.refresh(0);game.camera.force_update_scroll()
func settle()->void:
 for i in 3:await process_frame
func pt(k:String)->Vector2:return a.get_global_transform()*Vector2(a.centers[k])
func finger(pos:Vector2,down:bool,id:=5)->void:
 var e:=InputEventScreenTouch.new();e.position=pos;e.pressed=down;e.index=id;root.push_input(e,true)
func tap(pos:Vector2,id:=5)->void:finger(pos,true,id);finger(pos,false,id)
func snap(id:String)->void:
 if capture.is_empty():return
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(capture+"/"+id+".png")==OK,"real Godot viewport "+id)
func run()->void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture=arg.get_slice("=",1)
 root.size=Vector2i(960,540);root.content_scale_size=root.size
 game=load("res://scenes/main.tscn").instantiate();root.add_child(game)
 await settle()
 var deadline:=Time.get_ticks_msec()+150000
 while (game.level==null or game.mode=="loading") and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(game.player):ck(false,"shipped campaign started");quit(1);return
 game.resume();game.immortal=true;game.sound.muted=true
 game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.set_process(false);game.view.set_process(false)
 h=game.view.hud;a=h.arc
 refresh();await settle()
 # Position by the physical home door to exercise contextual button and draw the real shared room avatar.
 if not game.level.home_site.is_empty():game.player.position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();refresh();await settle()
 ck(a.is_visible_in_tree() and not game.equipment.combat and h.interact.visible,"initial street exploration at real interaction")
 ck(not h.quick_slots[2].is_visible_in_tree() and not game.equipment.combat,"legacy launcher card is absent from exploration HUD")
 ck(not game.player.visual.visible and game.player.kit_avatar.visible,"legacy baked launcher is not drawn")
 var center:=pt("primary")
 game.controls.mouse_down=true;ck(not game.firing(),"exploration rejects gameplay fire at input boundary");game.controls.mouse_down=false
 for i in 4:ck(a.hit(a.centers["s%d"%i])!="s%d"%i,"exploration slot %s is absent"%i)
 var corner:Vector2=a.get_global_transform()*(Vector2(a.centers.primary)+Vector2(.86,.86)*float(a.r))
 ck(h.interact.get_global_rect().has_point(corner) and a.hit(a.get_global_transform().affine_inverse()*corner)=="","regression fixture: legacy rectangular hit is outside real circular control")
 tap(corner);await settle();ck(game.mode=="playing","exploration: touching old invisible corner cannot enter home")
 mouse_click(corner);await settle();ck(game.mode=="playing","exploration: mouse on old invisible corner cannot enter home")
 tap(pt("mode"));tap(corner);await settle();ck(game.mode=="playing" and game.equipment.combat,"combat: corner is not an invisible interaction")
 tap(pt("mode"))
 await snap("01-explore")
 if game.can_enter_home():
  tap(center);await settle()
  ck(game.mode=="home","context touch enters the actual home")
  if game.mode=="home":
   refresh();await snap("02-home")
   tap(pt("mode"));await settle();refresh();tap(pt("s0"));tap(pt("primary"))
   for i in 5:await physics_frame
   var indoor_fx=game.player.get_node_or_null("FieldRelics")
   ck(indoor_fx!=null and indoor_fx.room==game.home_room and indoor_fx.core.ready_at.has("stump"),"physical HUD release starts the same relic in actual home")
   ck(indoor_fx!=null and indoor_fx.core.clock>0.0,"home relic advances even when street process mode is disabled")
   # Let the normal indoor clock finish the prior action before freezing the
   # simulated street for touchscreen pointer inspection.
   for i in 140:
    if game.player.cooldown<=0.0:break
    await physics_frame
   ck(game.player.cooldown<=0.0,"home shared recovery clock advances")
   tap(pt("mode"));game.home_room.exited.emit();await settle()
 game.resume();refresh();await settle()
 # Leave the doorstep for the matched appearance captures: porch roof and house
 # tag otherwise cover the actual kit at world camera scale.
 var street_home:Vector2=game.player.global_position
 game.player.global_position=street_home+Vector2(145,112)
 game.camera.reset_smoothing();game.camera.force_update_scroll();refresh();await settle()
 tap(pt("kit"));ck(a.wardrobe,"touch wardrobe open")
 for i in 2:tap(a.get_global_transform()*a._row(i).get_center())
 ck(game.equipment.hat==1 and game.equipment.coat==1 and not game.equipment.combat,"independent hat and outfit; hands empty")
 tap(pt("kit"));await snap("03-changed-outfit")
 tap(pt("mode"));await settle();refresh()
 ck(game.equipment.combat and game.equipment.held_id()=="stump" and not game.firing(),"explicit draw remembers deliberate relic without firing")
 tap(pt("classic"));await snap("04-classic")
 var d:float=a.centers.s0.distance_to(a.centers.s1)
 for i in 4:
  var p:Vector2=a.centers["s%d"%i]
  ck(abs(p.distance_to(a.centers.primary)-a.shoulder)<.01,"equal radius %d"%i)
  if i>0:ck(abs(p.distance_to(a.centers["s%d"%(i-1)])-d)<.01,"equal slot spacing %d"%i)
 ck(a.hit(a.centers.s3)=="s3","fourth slot is usable")
 tap(pt("s3"));ck(game.equipment.held_id()=="willow","fourth touch selects physical willow, not an empty button");tap(pt("s0"))
 await snap("04-combat")
 var equipped_relics:Array=game.equipment.quick.duplicate()
 tap(pt("classic"));ck(game.equipment.uses_classic() and game.equipment.quick==equipped_relics and not game.firing(),"classic button restores the primary without using an arc slot or shooting")
 var inv:Dictionary=game.inventory.snapshot().duplicate(true)
 finger(pt("primary"),true,9);tap(pt("mode"),8);finger(pt("primary"),false,9)
 ck(not game.equipment.combat and not game.firing() and game.inventory.snapshot()==inv,"stow during held attack cancels, spends nothing")
 tap(pt("mode"));finger(pt("primary"),true,9);tap(pt("s1"),8);finger(pt("primary"),false,9)
 ck(game.equipment.item==1 and not game.firing(),"weapon swap cancels held trigger")
 await snap("05-perigee")
 var lpos=h.get_global_transform()*h.stick_home(false);finger(lpos,true,1)
 var e:=InputEventScreenDrag.new();e.index=1;e.position=lpos+Vector2(45,0);root.push_input(e,true)
 finger(pt("primary"),true,2)
 e=InputEventScreenDrag.new();e.index=2;e.position=pt("primary")+Vector2(34,-12);root.push_input(e,true)
 ck(game.controls.movement.x>.6 and game.arc_aim.x>.6,"moving and aiming on independent fingers")
 finger(e.position,false,2);finger(lpos,false,1)
 ck(game.firing(),"release queues one combat gesture")
 game.world.process_mode=Node.PROCESS_MODE_INHERIT
 for i in 3:await physics_frame
 game.world.process_mode=Node.PROCESS_MODE_DISABLED
 var driver=game.player.get_node_or_null("FieldRelics")
 ck(driver!=null and driver.core.ready_at.has("perigee") and not game.firing(),"actual player simulation accepts released Perigee gesture once through the relic driver")
 var seen:Dictionary={}
 for i in 10:
  seen[game.equipment.held_id()]=true;game.change_kit("item")
 ck(seen.size()==10,"ten different physical held identities accessible without repainting the family")
 var saved:Dictionary=game.equipment.snapshot().duplicate()
 game.equipment.restore({});ck(not game.equipment.combat and game.equipment.hat==0,"legacy save without equipment is peaceful")
 game.equipment.restore(saved);ck(game.equipment.snapshot()==saved,"equipment roundtrips without changing identity")
 tap(pt("mode"));game.set_player_look(15);refresh();await settle();await snap("06-second-family")
 if not capture.is_empty():await film()
 if game.is_metropolis_residence():
  game.world.process_mode=Node.PROCESS_MODE_INHERIT
  # The same deed selection and E boarding/exit routes as the live game.
  game.mode="residence";game.pending_look_id=game.CLASSIC_LOOK;game._confirm_residence("beaver-bank-127")
  if game.mode=="home":game.home_room.exited.emit()
  for i in 5:await physics_frame
  var car=game.personal_car
  if is_instance_valid(car):
   game.player.global_position=car.position.move_toward(game.level.home_site.door,82.)
   ck(car.can_board() and not game.equipment.combat,"actual parked car is reachable with empty hands")
   key(KEY_E);ck(car.driving and not game.player.kit_avatar.visible and not game.player.visual.visible,"car entry hides both layers")
   key(KEY_E);ck(not car.driving and game.player.kit_avatar.visible and not game.player.visual.visible and not game.equipment.combat,"car exit restores only unarmed modular pedestrian")
 if "--isolated-save-probe" in OS.get_cmdline_user_args():
  await save_probe()
 print("EQUIPMENT CHECKS ",count-failures,"/",count,"; renderer=",DisplayServer.get_name(),"; peak resident memory ",OS.get_static_memory_peak_usage())
 quit(1 if failures else 0)


# Recorded directly from the released game's viewport, fixed-seed reenactment.
# Camera magnification in the second half is for art inspection only.
func film()->void:
 game.set_player_look(game.CLASSIC_LOOK);game.equipment.restore({});game.player._sync_kit()
 a.wardrobe=false
 game.player.global_position+=Vector2(45,36);game.camera.reset_smoothing();refresh()
 var base_zoom:Vector2=game.camera.zoom
 var thumb:Vector2=h.get_global_transform()*h.stick_home(false)
 var calls:int=0
 game.world.process_mode=Node.PROCESS_MODE_INHERIT
 for n in 72:
  if n==14:tap(pt("kit"))
  if n==19:tap(a.get_global_transform()*a._row(0).get_center());tap(a.get_global_transform()*a._row(1).get_center())
  if n==26:tap(pt("kit"))
  if n==34:tap(pt("mode"))
  if n==47:tap(pt("s1"))
  if n==55:tap(pt("s2"))
  if n==63:tap(pt("mode"))
  if n>=27 and n<=33:game.camera.zoom=base_zoom*lerpf(1.,1.62,float(n-27)/6.)
  # Only send native touch gestures: movement, costume choices, aiming and stow
  # all flow through the live actor. Nothing writes pose, age, direction or position.
  if n==37:finger(thumb,true,1)
  if n>=37 and n<=60:
   var drag:=InputEventScreenDrag.new();drag.index=1
   drag.position=thumb+Vector2.from_angle(TAU*float(n-37)/24.)*29.
   root.push_input(drag,true)
  if n==40 or n==50:finger(pt("primary"),true,2)
  if n==41 or n==51:
   var aim_event:=InputEventScreenDrag.new();aim_event.index=2;aim_event.position=pt("primary")+Vector2(26.,-13.)
   root.push_input(aim_event,true)
  if n==43 or n==53:finger(pt("primary")+Vector2(26.,-13.),false,2)
  if n==61:finger(thumb,false,1)
  for tick in 5:await physics_frame
  refresh()
  await process_frame;await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if img==null or img.is_empty():ck(false,"actual video viewport");return
  img.save_jpg(capture+"/f%03d.jpg"%n,.91)
  calls=maxi(calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
 game.world.process_mode=Node.PROCESS_MODE_DISABLED
 print("RENDER sample=72 real frames, max total scene draw calls ",calls,", approved wardrobe atlas=512x992 RGBA8 no mips")


func key(code:Key)->void:
 var e:=InputEventKey.new();e.keycode=code;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)
func mouse_click(at:Vector2)->void:
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=true;root.push_input(e,true)
 e.pressed=false;root.push_input(e,true)

func save_probe()->void:
 # Never write an ordinary player profile. CI and local automation pass a new private data home.
 var store=preload("res://scripts/investigation/save_store.gd").new()
 var slot:String=store.fixed_path_for(game.level.model)
 if OS.get_environment("XDG_DATA_HOME").is_empty() or slot.is_empty() or FileAccess.file_exists(slot):
  ck(false,"test save slot belongs to a fresh isolated profile");return
 game.resume()
 game.set_player_look(15);game.change_kit("coat");game.change_kit("hat");game.change_kit("item")
 if not game.equipment.combat:game.change_kit("mode")
 var expect:Dictionary=game.equipment.snapshot().duplicate()
 key(KEY_F5);await settle()
 ck(FileAccess.file_exists(slot),"F5 wrote the actual fixed-layout player slot")
 game.equipment.restore({});game.set_player_look(game.CLASSIC_LOOK);game.resume()
 key(KEY_F9);await settle()
 ck(game.equipment.snapshot()==expect and game.player_look_id==15,"F9 restored family, outfit, hat, selected weapon and drawn state")
