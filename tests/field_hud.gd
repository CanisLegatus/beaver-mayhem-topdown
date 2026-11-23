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
 var event=InputEventScreenTouch.new();event.index=index;event.position=pos;event.pressed=pressed;root.push_input(event,true)
func tap_ui(pos):
 # Viewport injection bypasses OS touch-to-mouse emulation; inject its real pair.
 touch(9,pos)
 var mouse=InputEventMouseButton.new();mouse.device=InputEvent.DEVICE_ID_EMULATION;mouse.button_index=MOUSE_BUTTON_LEFT;mouse.position=pos;mouse.pressed=true;root.push_input(mouse,true)
 touch(9,pos,false);mouse.pressed=false;root.push_input(mouse,true)
func refresh():
 game.view.refresh_values();game.view.hud.refresh_clock=0;game.view.hud.refresh(0)
 # Frozen simulation fixtures still need the camera to follow teleported views.
 game.camera.force_update_scroll()
func run():
 capture="--capture" in OS.get_cmdline_user_args()
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--capture-dir="):capture_dir=arg.trim_prefix("--capture-dir=")
 root.size=Vector2i(960,540);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 game=preload("res://scripts/game.gd").new();root.add_child(game);game.start_level(42);game.resume();game.immortal=true;game.sound.muted=true
 game.world.process_mode=Node.PROCESS_MODE_DISABLED;game.set_process(false);game.view.set_process(false)
 var h=game.view.hud;var s=game.strategy.state
 game.money=58;game.inventory.counts.heal=3;game.inventory.counts.speed=2;game.player.hp=37;game.kills=26
 refresh();await settle()
 check(h.hp.text=="HP 37/75" and h.cash.text=="$ 058","HUD reads real health and cash")
 for node in [h.player_portrait,h.hp,h.cash,h.status]:
  check(h.PLAYER_CARD.encloses(Rect2(node.position,node.size)),"character information fits in the left card: "+str(node.get_class()))
 check(h.battle_card.size.y==82 and not h.reinforcement_card.intersects(Rect2(h.map_button.position,h.map_button.size)),"upper-right minimap clears centered reinforcement")
 check("ЖИВОЙ МИР" not in h.battle_title.text,"peaceful header has no decorative living-world meter")
 check(h.icons.spacex.resource_path=="res://assets/ui/spacex-shield-v3.png" and h.portraits.left.size==h.portraits.right.size,"SpaceX keeps the X inside a matching faction shield")
 check(h.PLAYER_CARD.encloses(Rect2(h.location.position,h.location.size)) and h.PLAYER_CARD.encloses(Rect2(h.province.position,h.province.size)),"location and province sit within the left card")
 check(not game.view.blocks_gameplay(h.get_global_transform()*Vector2(32,232)),"former left menu buttons leave gameplay space unobstructed")
 for b in [h.command_button,h.journal_button]:
  check(b.position.x>h.width-160 and b.position.y<60 and not Rect2(b.position,b.size).intersects(Rect2(h.map_button.position,h.map_button.size)),"menu shortcut joins pause in the top-right without overlapping the minimap")
 tap_ui(h.command_button.get_global_rect().get_center());await settle()
 check(game.mode=="strategy","relocated flag opens faction command")
 game.resume();refresh();tap_ui(h.journal_button.get_global_rect().get_center());await settle()
 check(game.mode=="journal","relocated journal shortcut opens investigation journal")
 game.resume();refresh()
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
 check(is_equal_approx(h.stick_home(false).y,h.height-78) and h.stick_home(false).x+55<h.quick_bar.position.x and h.stick_home(true).x-55>h.quick_bar.end.x,"corner sticks have horizontal clearance from quick slots")
 touch(1,h.get_global_transform()*h.stick_home(false))
 touch(2,h.get_global_transform()*h.stick_home(true))
 for entry in [[1,h.stick_home(false)+Vector2(53,0)],[2,h.stick_home(true)+Vector2(52,0)]]:
  var drag=InputEventScreenDrag.new();drag.index=entry[0];drag.position=h.position+entry[1]*h.scale;root.push_input(drag,true)
 check(game.controls.movement.x>.9 and game.controls.firing(),"both visible stick areas accept simultaneous movement and firing")
 var held_left=game.controls.left_origin;var held_right=game.controls.right_origin;refresh()
 check(game.controls.left_origin==held_left and game.controls.right_origin==held_right,"HUD refresh never moves a stick already held by a finger")
 var count_before_drag=game.inventory.counts.heal
 var low_drag=InputEventScreenDrag.new();low_drag.index=1;low_drag.position=h.heal.get_global_rect().get_center();root.push_input(low_drag,true)
 check(game.inventory.counts.heal==count_before_drag and game.controls.left_id==1,"dragging a held movement finger over a quick slot does not use an item")
 touch(1,Vector2.ZERO,false);touch(2,Vector2.ZERO,false)
 check(not game.controls.firing() and game.controls.movement==Vector2.ZERO,"both finger releases reset gameplay input")
 var t=s.territories[s.key(Vector2i(game.player.position/800))]
 t.status="Contested";t.capture=s.capture_duration*.46;t.claimant="spacex"
 game.strategy.held=t.id
 var battle_id="patrol:"+t.id
 s.battles.battles[battle_id]={"id":battle_id,"zone":t.id,"status":"Active","sides":{"beaver":{"tickets":9},"spacex":{"tickets":3}},"active":{}}
 refresh();await settle()
 check(h.left_score.text=="3" and h.right_score.text=="9" and h.capture_label.text=="46%","battle counter and capture use the actual ticket ledger")
 for node in [h.left_score,h.right_score,h.capture_label,h.portraits.left,h.portraits.right]:
  check(h.battle_card.encloses(Rect2(node.position,node.size)),"battle information fits in the center card: "+str(node.get_class()))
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
  check(h.reinforcement_icon.texture==h.reinforcement_icons[s.operations[operation].faction],"reinforcement pictogram follows the dispatched army faction")
  check(h.reinforcement_card.position.x>h.battle_card.end.x and h.reinforcement_card.position.y>h.map_button.position.y+h.map_button.size.y,"reinforcement panel sits below the minimap outside the central battle block")
  for node in h.reinforcement_nodes:
   check(h.reinforcement_card.encloses(Rect2(node.position,node.size)),"reinforcement contents fit their side card")
  check(game.view.blocks_gameplay(h.get_global_transform()*h.reinforcement_card.get_center()),"reinforcement panel blocks gameplay presses")
  check(not game.view.blocks_gameplay(h.get_global_transform()*Vector2(140,140)),"area freed by the old character card accepts gameplay input")
  await snap("reinforcement")
 var original_position=game.player.position
 for faction in ["spacex","redneck"]:
  var faction_operation="";var destination=""
  for target in s.territories.values():
   if target.owner!=faction:continue
   for donor in s.territories.values():
    if donor.owner!=faction or donor.id==target.id:continue
    faction_operation=s.reinforce(donor.id,target.id,faction,4)
    if faction_operation!="":destination=target.id;break
   if faction_operation!="":break
  check(faction_operation!="","real reinforcement dispatch available for "+faction)
  if faction_operation!="":
   game.player.position=s.territories[destination].control;game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();refresh();await settle()
   check(h.incoming.faction==faction and h.reinforcement_icon.texture==h.reinforcement_icons[faction],"actual "+faction+" dispatch selects its own transport icon")
   await snap("reinforcement-"+faction)
 game.player.position=original_position;game.level.stream_at(game.player.position,true);game.camera.reset_smoothing();refresh()
 s.battles.battles[battle_id].sides={"spacex":{"tickets":6},"redneck":{"tickets":4}};refresh()
 check(h.faction_left=="spacex" and h.faction_right=="redneck","battle presentation supports either pair of factions")
 await snap("factions")
 for dimensions in [Vector2i(1200,540),Vector2i(720,540),Vector2i(960,540)]:
  root.size=dimensions;root.content_scale_size=dimensions;refresh();await settle()
  check(Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(h.heal.get_global_rect()) and Rect2(Vector2.ZERO,Vector2(dimensions)).encloses(h.map_button.get_global_rect()),"interactive controls remain within "+str(dimensions))
  check(game.view.blocks_gameplay(h.heal.get_global_rect().get_center()) and game.view.blocks_gameplay(h.map_button.get_global_rect().get_center()),"scaled UI blocks gameplay at "+str(dimensions))
  check(h.map_button.get_global_rect().end.x>dimensions.x-32 and h.pause_button.get_global_rect().end.x>dimensions.x-16,"minimap and pause remain at the right edge at "+str(dimensions))
  check(game.view_world_half().x<=700.01 and is_equal_approx(game.camera.zoom.x,game.camera_zoom()),"wide viewport remains within the streaming envelope")
  await snap("layout-%dx%d"%[dimensions.x,dimensions.y])
 root.content_scale_size=Vector2i(960,540);root.size=Vector2i(1500,675)
 refresh();await settle()
 check(is_equal_approx(h.width,1200) and is_equal_approx(h.height,540),"window expand uses a wide logical viewport at higher pixel resolution")
 tap_ui(h.map_button.get_global_rect().get_center());await settle()
 check(game.mode=="map","minimap opens the existing complete live world map")
 var time_before=s.time;s.advance(.5)
 check(s.time>time_before,"strategic time continues in the live map")
 refresh();check(not h.visible,"gameplay HUD stays hidden over map and dialogs")
 await snap("live-map")
 var world_map=game.view.panel.get_children().filter(func(node):return node.get_script()==preload("res://scripts/strategy/live_map.gd"))[0]
 var target=s.territories["zone-4-4"]
 tap_ui(world_map.get_global_transform()*(target.bounds.get_center()*world_map.MAP_SCALE))
 await settle()
 check(game.view.strategy_view.current_tab=="territory" and game.view.strategy_view.selected==target.id,"scaled live map selects the tapped province inline")
 game.resume();game.view.journal();refresh();check(not h.visible,"journal remains accessible with hidden twin sticks")
 await snap("journal")
 game.resume();game.view.inventory_panel();refresh();await snap("inventory")
 await check_landscape_panels()
 for name in ["beaver","spacex","spacex-x-v2","spacex-shield-v3","reinforcement-beaver-v2","reinforcement-spacex-v2","reinforcement-redneck-v2","redneck","portrait","launcher","reinforcement","medkit","tonic","tools","backpack"]:
  var texture=load("res://assets/ui/"+name+".png")
  check(texture.get_image().detect_alpha(),"generated "+name+" texture retains transparency")
 game.resume();game.inventory.boost=12;game.player.confused_time=6;refresh()
 check("ТОНИК 12.0с" in h.objective.text and "ПОКАЯНИЕ 6.0с" in h.objective.text,"active effects keep their actual timers")
 var began=Time.get_ticks_usec()
 for i in range(120):h.refresh(.2)
 print("HUD PROFILE 120 full data/minimap refreshes: mean ",snappedf(float(Time.get_ticks_usec()-began)/120/1000,.001)," ms; markers=",h.map_points.size()," (desktop CPU, excludes draw and simulation)")
 game.queue_free();await settle()
 print("FIELD HUD errors=",errors);quit(0 if errors==0 else 1)
func verify_panel(name):
 await settle()
 var bounds=Rect2(Vector2.ZERO,game.view.PANEL_SIZE)
 var children=game.view.panel.get_children()
 # The backdrop covers the full window, including any gutters outside the content.
 children.pop_front()
 for child in children:
  if child is Control and child.visible:
   check(bounds.encloses(Rect2(child.position,child.size)),name+" fits: "+child.get_class()+" "+str(child.position))
   if child is Panel:
    for content in child.get_children():
     check(Rect2(Vector2.ZERO,child.size).encloses(Rect2(content.position,content.size)),name+" card contains "+content.get_class())
 await snap("%s-%dx%d"%[name,root.size.x,root.size.y])
func check_landscape_panels():
 for dimensions in [Vector2i(960,540),Vector2i(1200,540),Vector2i(720,540)]:
  root.size=dimensions;root.content_scale_size=dimensions;refresh()
  game.resume();game.view.inventory_panel()
  await verify_panel("inventory")
  game.resume();game.view.journal()
  await verify_panel("journal")
  for mode in ["menu","paused","test_options","dead","victory"]:
   game.show_screen(mode)
   await verify_panel(mode)
  game.resume()
  game.view.strategy_menu()
  for tab in ["overview","territory","diplomacy","news","computer"]:
   game.view.strategy_view.open(tab)
   await verify_panel("command-"+tab)
  var zone=game.strategy.state.key(Vector2i(game.player.position/800))
  game.view.strategy_view.guard_dialogue(zone)
  await verify_panel("guard")
  game.view.notice("Recovered evidence. ".repeat(100))
  await verify_panel("evidence")
  game.mode="comic"
  game.view.comic("TRUMP","A tremendous car. Zero to the Moon. Very fast.",1,4,func():pass)
  await verify_panel("comic")
  var services=["tavern","workshop","armory"]
  for person in game.level.model.investigation.people.values():
   var service=person.get("service","")
   if service not in services:continue
   services.erase(service)
   var old_id=game.merchant.case_id
   game.merchant.case_id=person.id
   game.mode="trade";game.view.shop("Welcome, traveller.")
   await verify_panel(service)
   if service=="tavern":
    game.mode="dialogue";game.view.conversation(game.merchant)
    await verify_panel("dialogue")
    game.mode="greet";game.view.greet(game.merchant)
    await verify_panel("greet")
   game.merchant.case_id=old_id
   if services.is_empty():break
  check(services.is_empty(),"all three shop services were exercised")
 root.size=Vector2i(960,540);root.content_scale_size=root.size;refresh()
