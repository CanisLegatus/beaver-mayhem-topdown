extends SceneTree
const FieldTap=preload("res://tests/field_hud_tap.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")

const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0

func _initialize()->void:
 _run.call_deferred()

func check(ok:bool, description:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL kitchen home: ",description)

func press(room, label:String)->bool:
 for node in room.tools_row.get_children():
  if node is Button and node.text==label:
   node.pressed.emit()
   return true
 return false

func _run()->void:
 root.size=Vector2i(960,540)
 var game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,1)
 game.resume()
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await physics_frame;await physics_frame
 game.interact()
 if game.home_room==null:
  check(false,"actual house entrance");quit(1);return
 var house=game.home_room
 var seat:Vector2=house.kitchen_interaction_point()
 check(seat.is_finite(),"stove has a walkable approach")
 house.avatar=house.cell_center(Vector2i(9,8))
 await process_frame;await process_frame
 check(not (game.view.hud.interact.visible and "Готовить" in game.view.hud.interact.text),"cooking action stays hidden away from work surfaces")
 game.interact()
 check(game.kitchen_room==null,"hidden action cannot open cooking from elsewhere")
 house.avatar=seat
 await process_frame;await process_frame
 check(game.view.hud.interact.visible and "Готовить" in game.view.hud.interact.text,"stand next to a kitchen work surface to see shared action")
 var starter_counter:bool=house.kitchen_surfaces.any(func(item):return item.id=="counter")
 check(starter_counter,"new house has a physical prep worktop as well as a stove")
 check(game.kitchen_room==null,"proximity alone does not enter the kitchen")
 await FieldTap.tap(game.view.hud.interact)
 await ActivityAwait.mounted(game,"kitchen_room")
 if game.kitchen_room==null:
  check(false,"stove launches kitchen");quit(1);return
 var room=game.kitchen_room
 await process_frame
 await physics_frame
 var elapsed:float=game.elapsed
 check(game.mode=="kitchen" and not house.visible and house.suspended,"one real kitchen takes focus")
 check(room.stage.camera is Camera3D and room.sub.own_world_3d and room.stage.props.size()>=26,"actual objects and camera in one kitchen viewport")
 # The mounted kitchen uses real 3D ray hits rather than choosing an ID in the test.
 var bowl:RigidBody3D=room.stage.get_prop("bowl")
 room.stage.player.position=bowl.global_position+Vector3(0,-.17,.77)
 var vector:Vector3=bowl.global_position-(room.stage.player.position+Vector3.UP*.76)
 room.stage.yaw=atan2(-vector.x,-vector.z)
 room.stage.pitch=atan2(vector.y,Vector2(vector.x,vector.z).length())
 await physics_frame;await physics_frame;await process_frame
 check(room.focus_id=="bowl" and room.holding.is_empty() and not room.stage.outline_meshes.is_empty(),"centred look highlights 3D bowl without picking it up")
 var touch:=InputEventScreenTouch.new();touch.position=room.size*Vector2(.84,.24);touch.pressed=true
 room._gui_input(touch);touch.pressed=false;room._gui_input(touch)
 check(room.focus_id=="bowl" and room.holding.is_empty(),"tap elsewhere does not manually change target or pick up")
 var hover:=InputEventMouseMotion.new();hover.position=room.size*Vector2(.94,.15)
 room._gui_input(hover)
 await create_timer(.65).timeout
 check(room.focus_id!="bowl" and room.holding.is_empty(),"moving desktop cursor off object clears its focus without pressing")
 hover.position=room.size*.5
 room._gui_input(hover)
 await create_timer(.25).timeout
 check(room.focus_id=="bowl" and room.holding.is_empty(),"desktop cursor focus requires no click")
 check(press(room,"Взять") and bowl.freeze and bowl.collision_layer==0,"dedicated action alone grabs and safely carries the bowl")
 room.hover_enabled=false
 await create_timer(.25).timeout
 var held_pos:Vector2=room.stage.camera.unproject_position(bowl.global_position)*room.size/Vector2(room.sub.size)
 check(held_pos.y<room.panel_rect.position.y,"held prop stays above the bottom controls")
 room._choose("table")
 await process_frame;await process_frame
 check(room.stage.placement.visible,"visible drop point for aimed placement surface")
 check(press(room,"Поставить") and not bowl.freeze and bowl.collision_layer!=0,"placing restores collisions and active physics")
 # Move the prop back before restoring the complete recipe regression sequence.
 bowl.freeze=true;bowl.position=Vector3(-1.00,1.05,-2.37)
 room._choose("recipe")
 check(press(room,"Читать") and room.book.visible and room.page_body.text.contains("100 г"),"real recipe book opens from world context")
 room._page(1)
 check(room.page_body.text.contains("вермишелью"),"two recipes share the same book")
 room.cancel()
 check(not room.book.visible and game.kitchen_room==room,"back closes book before exiting kitchen prose")
 room._choose("bowl")
 check(press(room,"Взять") and room.holding=="bowl","pick up the 3D bowl")
 room._choose("scales")
 check(press(room,"Поставить") and room.scale_id=="bowl","place bowl on the scales")
 check(press(room,"Тара") and absf(room.sim.scale_grams("bowl"))<.01,"empty bowl tares to zero")
 room._choose("egg")
 check(press(room,"Взять"),"take egg as a physical object")
 room._choose("bowl")
 check(press(room,"Разбить яйцо") and absf(room.sim.scale_grams("bowl")-50.0)<.01,"cracking actually adds 50g to bowl")
 press(room,"Вернуть на место")
 room._choose("milk");press(room,"Взять")
 room._choose("bowl")
 check(press(room,"Открыть") and press(room,"Лить / сыпать"),"open carton before starting a pour")
 room.tilt.value=0.0
 await create_timer(.15).timeout
 check(room.sim.mass("bowl")==50.0 and not room.stage.pour_stream[0].visible,"level milk carton does not pour or draw a stream")
 room.tilt.value=-.8
 await create_timer(.32).timeout
 check(room.sim.mass("bowl")>51.0 and room.stage.pour_stream[0].visible,"left tilt meters the milk and shows the stream")
 room.tilt.value=.83
 await create_timer(.32).timeout
 check(room.sim.mass("bowl")>65.0 and room.stage.pour_stream[0].visible,"right tilt uses the opposite lip and resumes metering")
 press(room,"Вернуть на место")
 await process_frame;await process_frame
 check(not room.stage.pour_stream[0].visible,"putting the carton down stops the stream")
 room._choose("knob_pan")
 check(press(room,"Пламя +") and room.sim.vessels.pan.flame>0.0 and room.sim.vessels.pot.flame==0.0,"each burner adjusts only its cookware")
 room._choose("knob_pot")
 check(press(room,"Пламя +") and room.sim.vessels.pot.flame>0.0,"other burner adjusts the pot")
 room._choose("faucet")
 check(press(room,"Открыть кран") and room.stream_on and room.stage.flow.visible,"faucet controls actual state and visible jet")
 check(room.stage.faucet_endpoint.is_equal_approx(room.stage.position_of("faucet_drain")) and room.sim.volume("pot")==0.0,"without a vessel the stream drains into the sink")
 room._choose("pot");press(room,"Взять")
 check(room.sim.vessels.pot.flame==0.0,"removing pot from flame stops heat input")
 room._choose("sink")
 room.amount.value=240
 check(press(room,"Набрать воды") and room.sim.volume("pot")==0.0,"filling starts a physical sequence rather than instantly changing volume")
 await create_timer(.65).timeout
 var partial:float=room.sim.volume("pot")
 check(partial>15.0 and partial<240.0,"faucet increases volume progressively")
 check(not room.stage.faucet_endpoint.is_equal_approx(room.stage.position_of("faucet_drain")),"visible stream reaches the vessel instead of going through it")
 check(press(room,"Закрыть кран") and not room.stage.flow.visible and room.faucet_fill.is_empty(),"closing the tap stops jet and active filling")
 await create_timer(.22).timeout
 check(is_equal_approx(room.sim.volume("pot"),partial),"closed faucet cannot add more water")
 room.amount.value=240.0-partial
 check(press(room,"Набрать воды"),"restart fill to add the remaining amount")
 await create_timer(1.7).timeout
 check(absf(room.sim.volume("pot")-240.0)<.12 and room.faucet_fill.is_empty(),"chosen quantity stops within volume tolerance")
 room.amount.value=110
 room._choose("sink")
 check(press(room,"Набрать воды"),"start a second fill")
 room._choose("table")
 await create_timer(.24).timeout
 check(absf(room.sim.volume("pot")-240.0)<.12 and room.faucet_fill.is_empty(),"moving the focus away cancels filling")
 check(room.stage.faucet_endpoint.is_equal_approx(room.stage.position_of("faucet_drain")),"tap left open drains after vessel moves away")
 room._choose("sink")
 var capacity:float=room.sim.vessels.pot.capacity
 room.sim.fill_water("pot",capacity-room.sim.volume("pot")-16.0)
 room.amount.value=100.0
 check(press(room,"Набрать воды"),"requesting more than free capacity starts the same stream")
 await create_timer(.48).timeout
 check(absf(room.sim.volume("pot")-capacity)<.12 and room.faucet_fill.is_empty(),"flow stops at the actual vessel capacity")
 room.amount.value=72.0
 check(press(room,"Слить") and absf(room.sim.volume("pot")-(capacity-72.0))<.12,"sink drains precisely through the action")
 room.sim.drain("pot",room.sim.volume("pot")-240.0)

 check(game.elapsed==elapsed and not game.simulating(),"kitchen activities cannot advance outdoor time")
 room.cancel()
 await process_frame;await process_frame
 check(game.mode=="home" and game.kitchen_room==null and house.visible and not house.suspended,"return restores house movement without resuming the world")
 await FieldTap.tap(game.view.hud.interact)
 await ActivityAwait.mounted(game,"kitchen_room")
 check(game.kitchen_room!=null and absf(game.kitchen_room.sim.volume("pot")-240.0)<.12,"session keeps food quantities on reentry")
 if game.kitchen_room!=null:game.kitchen_room.cancel()
 print("Kitchen through the house: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
