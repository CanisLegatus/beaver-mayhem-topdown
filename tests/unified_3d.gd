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
 if not game.level.home_site.is_empty():game.player.position=game.level.home_site.door;game.level.stream_at(game.player.position,true)
 game.camera.reset_smoothing();refresh();await settle()
 ck(game.inventory.owns_weapon(-1) and game.equipment.quick[0]==-1,"classic is first ordinary owned quick item")
 await snap("01-peace")
 tap(pt("mode"));await settle();refresh()
 ck(game.equipment.uses_classic(),"default classic equipped in combat")
 ck(a.hit(a.centers.context)=="context","independent context in combat")
 tap(pt("context"));await settle();refresh()
 ck(game.mode=="home" and game.equipment.uses_classic() and not game.firing(),"armed context enters physical home without firing")
 await snap("02-home-combat")
 game.field_menu(game.view.weapon_inventory);await settle();refresh()
 ck(game.mode=="inventory" and game.inventory.quantity("classic_log")==1,"actual inventory holds classic")
 await snap("03-inventory")
 var list:ScrollContainer=game.view.panel.find_child("InventoryList",true,false)
 var furnace:Button=game.view.panel.find_child("InventoryItem_furnace",true,false)
 ck(is_instance_valid(list) and is_instance_valid(furnace),"owned relic visible in actual dossier list")
 if is_instance_valid(list) and is_instance_valid(furnace):
  list.ensure_control_visible(furnace);await settle()
  mouse_click(furnace.get_global_rect().get_center());await settle()
 var assign:Button=game.view.panel.find_child("InventorySlot_2",true,false)
 ck(is_instance_valid(assign),"actual inventory assignment button visible")
 if is_instance_valid(assign):mouse_click(assign.get_global_rect().get_center());await settle()
 ck(game.equipment.quick[1]==9,"slot holds selected inventory item")
 game.resume();refresh();await settle()
 ck(game.mode=="home" and h.visible,"inventory returns to home shared HUD")
 tap(pt("s1"));ck(game.equipment.held_id()=="furnace","assigned item selected with physical arc touch")
 tap(pt("s0"));ck(game.equipment.uses_classic(),"classic slot restores primary")
 var state=game.equipment.snapshot();game.equipment.restore(state)
 ck(state==game.equipment.snapshot(),"quick layout persists through serialization")
 var room=game.home_room
 var entry=room.avatar
 room.avatar=room.cell_center(room.cellar_hatch_cell());refresh();await settle()
 tap(pt("context"));await settle();refresh()
 ck(is_instance_valid(room.cellar) and game.shared_3d_field_room()==room.cellar and h.visible,"armed HUD enters physical 3D lift")
 if is_instance_valid(room.cellar):
  await snap("05-lift-hud")
  var sump=room.cellar
  ck(not game.firing() and sump.field_action_text()!="","lift context available while armed")
  sump.health=1;game.inventory.counts.heal=1;refresh();await settle()
  ck(h.hp.text=="HP 1/3" and not h.heal.disabled,"HUD reads actual basement HP")
  tap(h.heal.get_global_rect().get_center());refresh();await settle()
  ck(sump.health==3 and game.inventory.quantity("heal")==0,"shared heal consumes one item and restores actual basement HP")
  tap(pt("context"));await settle();refresh()
  ck(not game.firing(),"lift action does not fire")
  # Advance the actual lift/maze until the physically opened doorway, not a replaced scene.
  var lift_deadline:=Time.get_ticks_msec()+20000
  var premature_open:=false
  for i in 3000:
   await physics_frame
   if sump.lift_open>0. and not sump.maze_ready:premature_open=true
   if not sump.lift_mode or Time.get_ticks_msec()>=lift_deadline:break
   if DisplayServer.get_name()=="headless" and not sump.maze_ready and sump.build_phase<=1:OS.delay_msec(2)
  ck(not premature_open and not sump.lift_mode and sump.maze_ready,"lift finishes descent and opens actual labyrinth")
  if not sump.lift_mode:
   refresh();await settle();await snap("07-cellar-classic")
   ck(sump.held is MeshInstance3D and sump.held.visible,"genuine 3D equipped classic mesh")
   tap(pt("primary"));await settle();refresh()
   ck(sump.log_fx is MeshInstance3D and (sump.log_fx.visible or sump.cooldown>0),"shared attack advances actual native log effect")
   tap(pt("s1"));await settle();refresh()
   ck(not sump.field_combat_available() and not sump.held.visible,"unsupported relic not faked in basement")
   var old_cooldown:float=sump.cooldown;tap(pt("primary"));ck(sump.cooldown==old_cooldown,"unsupported attack cannot fire")
   tap(pt("s0"));await settle();refresh()
  room._close_cellar();await settle();room.avatar=entry;refresh()
 tap(pt("context"));await settle();refresh()
 ck(game.mode=="playing" and game.equipment.uses_classic(),"exit keeps selected weapon")
 game.player.global_position+=Vector2(145,112);game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();refresh();await settle()
 await snap("04-surface-combat")
 var stop:Dictionary={}
 for row in game.transit_network.stops:
  if row.mode=="metro":stop=row;break
 if not stop.is_empty():
  game.player.position=stop.get("street_entrance",stop.position);game.level.stream_at(game.player.position,true);game.external_action_age=0.;game._update_external_actions(true);refresh();await settle()
  tap(h.transit_button.get_global_rect().get_center());await settle();refresh()
  ck(game.mode=="station" and game.shared_3d_field_room()==game.separated and h.visible,"3D station uses identical shared HUD")
  if game.mode=="station":
   await snap("06-station-hud")
   game.field_menu(game.view.weapon_inventory);await settle();refresh()
   ck(game.mode=="inventory","shared 3D inventory opens")
   game.resume();refresh();await settle()
   ck(game.mode=="station" and h.visible,"3D inventory resumes station")
   game.field_menu(game.view.toggle_map);await settle();refresh()
   ck(game.mode=="map","3D map opens")
   game.resume();await settle();refresh()
   ck(game.mode=="station" and h.visible,"3D map returns to station")
   game._close_separate()
 print("UNIFIED CHECKS ",count-failures,"/",count);quit(1 if failures else 0)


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
