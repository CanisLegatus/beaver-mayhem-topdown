extends SceneTree
# Real game/UI integration, including scaled hit testing and two-finger ownership.
var game
var errors=0
var capture=false
var capture_dir="res://docs/evidence/ui-concept"
func _initialize():call_deferred("run")
func check(ok,message):
 if ok:print("PASS ",message)
 else:errors+=1;push_error("FAIL "+message)
func settle():
 for i in range(4):await process_frame
func snap(name):
 if not capture:return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(capture_dir+"/"+name+".png")
func touch(index,pos,pressed=true):
 var event=InputEventScreenTouch.new();event.index=index;event.position=pos;event.pressed=pressed;root.push_input(event)
func tap_ui(pos):
 # Viewport injection bypasses OS touch-to-mouse emulation; inject its real pair.
 touch(9,pos)
 var mouse=InputEventMouseButton.new();mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=pos;mouse.pressed=true;root.push_input(mouse)
 touch(9,pos,false);mouse.pressed=false;root.push_input(mouse)
func refresh():
 game.view.refresh_values();game.view.hud.refresh(0)
func run():
 capture="--capture" in OS.get_cmdline_user_args()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(540,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.immortal=true;game.sound.muted=true
 game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.set_process(false);game.view.set_process(false)
 var h=game.view.hud;var s=game.strategy.state
 game.money=58;game.inventory.counts.heal=3;game.inventory.counts.speed=2;game.player.hp=37;game.kills=26
 refresh();await settle()
 check(h.hp.text=="HP 37/75" and h.cash.text=="$ 058","HUD reads real health and cash")
 check(h.heal_count.text=="3" and h.speed_count.text=="2","quick slots show actual inventory")
 check(not h.left_score.visible,"battle counters are hidden outside combat")
 check("БЕССМЕРТИЕ" in h.objective.text,"new HUD retains the enabled immortality indicator")
 game.grant_test_money();refresh();await settle()
 check(not h.cash.get_global_rect().intersects(h.status.get_global_rect()),"million cash does not overlap armor")
 await snap("test-cash")
 game.money=58;refresh()
 await snap("exploring")
 var heal_position=h.heal.get_global_rect().get_center()
 tap_ui(heal_position);await settle();refresh()
 check(game.inventory.counts.heal==2 and game.player.hp==75,"real HUD touch uses healing once (items %d, hp %d, disabled %s, mode %s)"%[game.inventory.counts.heal,game.player.hp,h.heal.disabled,game.mode])
 check(not game.controls.firing() and game.controls.left_id<0,"consumable touch never claims a stick or shoots")
 touch(1,h.position+Vector2(87,h.height-175)*h.scale)
 touch(2,h.position+Vector2(453,h.height-175)*h.scale)
 for entry in [[1,Vector2(140,h.height-175)],[2,Vector2(505,h.height-175)]]:
  var drag=InputEventScreenDrag.new();drag.index=entry[0];drag.position=h.position+entry[1]*h.scale;root.push_input(drag)
 check(game.controls.movement.x>.9 and game.controls.firing(),"both visible stick areas accept simultaneous movement and firing")
 touch(1,Vector2.ZERO,false);touch(2,Vector2.ZERO,false)
 check(not game.controls.firing() and game.controls.movement==Vector2.ZERO,"both finger releases reset gameplay input")
 var t=s.territories[s.key(Vector2i(game.player.position/800))]
 t.status="Contested";t.capture=s.capture_duration*.46;t.claimant="spacex"
 s.battles.battles["hud-fixture"]={"id":"hud-fixture","zone":t.id,"status":"Active","sides":{"beaver":{"tickets":9},"spacex":{"tickets":3}},"active":{}}
 refresh();await settle()
 check(h.left_score.text=="9" and h.right_score.text=="3" and h.capture_label.text=="Захват  46%","battle counter and capture use the actual ticket ledger")
 game.player.hp=37;refresh()
 await snap("battle")
 var source=""
 for other in s.territories.values():
  if other.id!=t.id and other.owner==t.owner and other.id!="frontier":
   if not s.logistics.route(other.control,t.control,t.owner).is_empty():source=other.id;break
 var operation=s.reinforce(source,t.id,t.owner,4) if source!="" else ""
 check(operation!="","reinforcement presentation uses a real road-connected fleet dispatch")
 if operation!="":
  refresh();await settle()
  check(not h.incoming.is_empty() and h.reinforcement_source.visible and h.incoming_eta>=0,"incoming panel reads the real operation and fleet route")
  await snap("reinforcement")
 s.battles.battles["hud-fixture"].sides={"spacex":{"tickets":6},"redneck":{"tickets":4}};refresh()
 check(h.faction_left=="spacex" and h.faction_right=="redneck","battle presentation supports either pair of factions")
 await snap("factions")
 for dimensions in [Vector2i(540,1200),Vector2i(540,880),Vector2i(960,540)]:
  root.size=dimensions;root.content_scale_size=dimensions;refresh();await settle()
  check(Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(h.heal.get_global_rect()) and Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(h.map_button.get_global_rect()),"interactive controls remain within "+str(dimensions))
  check(game.view.blocks_gameplay(h.heal.get_global_rect().get_center()) and game.view.blocks_gameplay(h.map_button.get_global_rect().get_center()),"scaled UI blocks gameplay at "+str(dimensions))
  await snap("layout-%dx%d"%[dimensions.x,dimensions.y])
 root.size=Vector2i(540,960);root.content_scale_size=root.size;refresh()
 tap_ui(h.map_button.get_global_rect().get_center());await settle()
 check(game.mode=="map","minimap opens the existing complete live world map")
 var time_before=s.time;s.advance(.5)
 check(s.time>time_before,"strategic time continues in the live map")
 refresh();check(not h.visible,"gameplay HUD stays hidden over map and dialogs")
 await snap("live-map")
 game.resume();game.view.journal();refresh();check(not h.visible,"journal remains accessible with hidden twin sticks")
 await snap("journal")
 game.resume();game.view.inventory_panel();refresh();await snap("inventory")
 for name in ["beaver","spacex","redneck","portrait","launcher","reinforcement","medkit","tonic","tools","backpack"]:
  var texture=load("res://assets/ui/"+name+".png")
  check(texture.get_image().detect_alpha(),"generated "+name+" texture retains transparency")
 game.resume();game.inventory.boost=12;game.player.confused_time=6;refresh()
 check("ТОНИК 12.0с" in h.objective.text and "ПОКАЯНИЕ 6.0с" in h.objective.text,"active effects keep their actual timers")
 var began=Time.get_ticks_usec()
 for i in range(120):h.refresh(.2)
 print("HUD PROFILE 120 full data/minimap refreshes: mean ",snappedf(float(Time.get_ticks_usec()-began)/120/1000,.001)," ms; markers=",h.map_points.size()," (desktop CPU, excludes draw and simulation)")
 game.queue_free();await settle()
 print("FIELD HUD errors=",errors);quit(0 if errors==0 else 1)
