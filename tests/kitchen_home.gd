extends SceneTree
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
 check(not house.kitchen_button.visible,"cooking button stays hidden away from kitchen work surfaces")
 house.kitchen_button.pressed.emit()
 check(game.kitchen_room==null,"hidden action cannot open cooking from elsewhere")
 house.avatar=seat
 await process_frame;await process_frame
 check(house.kitchen_button.visible,"stand next to a kitchen work surface to see cooking")
 var starter_counter:bool=house.kitchen_surfaces.any(func(item):return item.id=="counter")
 check(starter_counter,"new house has a physical prep worktop as well as a stove")
 house.interact()
 check(game.kitchen_room==null,"ordinary interact does not enter kitchen")
 house.kitchen_button.pressed.emit()
 await ActivityAwait.mounted(game,"kitchen_room")
 if game.kitchen_room==null:
  check(false,"stove launches kitchen");quit(1);return
 var room=game.kitchen_room
 await process_frame
 await physics_frame
 var elapsed:float=game.elapsed
 check(game.mode=="kitchen" and not house.visible and house.suspended,"one real kitchen takes focus")
 check(room.stage.camera is Camera3D and room.sub.own_world_3d and room.stage.props.size()>=26,"actual objects and camera in one kitchen viewport")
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
 press(room,"Отпустить")
 room._choose("milk");press(room,"Взять")
 room._choose("bowl")
 check(press(room,"Открыть") and press(room,"Лить / сыпать"),"open carton before starting a pour")
 room.tilt.value=0.0
 await create_timer(.15).timeout
 check(room.sim.mass("bowl")==50.0,"level milk carton does not pour")
 room.tilt.value=.8
 await create_timer(.25).timeout
 check(room.sim.mass("bowl")>51.0,"tilt physically meters the milk")
 press(room,"Отпустить")
 room._choose("burner")
 check(press(room,"Пламя +") and room.sim.vessels.pan.flame>0.0 and room.sim.vessels.pot.flame>0.0,"hob power affects cookware")
 room._choose("faucet")
 check(press(room,"Кран") and room.stream_on,"faucet controls actual state")
 room._choose("pot");press(room,"Взять")
 check(room.sim.vessels.pot.flame==0.0,"removing pot from flame stops heat input")
 room._choose("sink")
 room.amount.value=240
 check(press(room,"Набрать воды") and is_equal_approx(room.sim.volume("pot"),240.0),"sink transfers water to the held pot")
 check(game.elapsed==elapsed and not game.simulating(),"kitchen activities cannot advance outdoor time")
 room.cancel()
 await process_frame;await process_frame
 check(game.mode=="home" and game.kitchen_room==null and house.visible and not house.suspended,"return restores house movement without resuming the world")
 house.kitchen_button.pressed.emit()
 await ActivityAwait.mounted(game,"kitchen_room")
 check(game.kitchen_room!=null and is_equal_approx(game.kitchen_room.sim.volume("pot"),240.0),"session keeps food quantities on reentry")
 if game.kitchen_room!=null:game.kitchen_room.cancel()
 print("Kitchen through the house: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)
