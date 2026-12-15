extends SceneTree
const Game=preload("res://scripts/game.gd")
const ActivityAwait=preload("res://tests/activity_await.gd")
const Kitchen=preload("res://scripts/kitchen/room.gd")
var room
var game
var stage
var sim
var desktop:bool=false
var checks:=0
var failures:=0
var capture_dir:=""
var generation:=1
func _initialize():
 _run.call_deferred()
func waitf(n:int=2):
 for i in n:await physics_frame
 await process_frame
func pt(p:Vector2):
 return p*Vector2(root.size)/root.get_visible_rect().size
func send(e):
 Input.parse_input_event(e)
 Input.flush_buffered_events()
func touch(p:Vector2,yes:bool,id:int=0):
 var e=InputEventScreenTouch.new()
 e.index=id;e.position=pt(p);e.pressed=yes
 send(e)
func drag(p:Vector2,d:Vector2,id:int=0):
 var e=InputEventScreenDrag.new()
 e.index=id;e.position=pt(p);e.relative=pt(d)
 send(e)
func hover(p:Vector2):
 var e=InputEventMouseMotion.new()
 e.position=pt(p);e.global_position=e.position
 send(e)
func click(p:Vector2,yes:bool):
 var e=InputEventMouseButton.new()
 e.button_index=MOUSE_BUTTON_LEFT;e.position=pt(p);e.global_position=e.position;e.pressed=yes
 send(e)
func tap(b):
 if b==null:print("NO BUTTON");return false
 var pos:Vector2=b.get_global_rect().get_center()
 if desktop:
  hover(pos);click(pos,true)
 else:touch(pos,true)
 await waitf(1)
 if desktop:click(pos,false)
 else:touch(pos,false)
 await waitf(3)
 return true
func buttons():
 var out=[]
 for b in room.tools_row.get_children():out.append(b.text)
 return out
func btn(s):
 for b in room.find_children("*","Button",true,false):
  if b.is_visible_in_tree() and b.text.begins_with(s):return b
 return null
func press(s):
 if not btn(s):print("MISS BUTTON: ",s," UI ",buttons()," aim ",room.focus_id," hand ",room.holding);return false
 return await tap(btn(s))
func turn(y,p):
 var delta:Vector2=Vector2(wrapf(stage.yaw-y,-PI,PI),stage.pitch-p)/.004
 while delta.length()>.01:
  var dp:Vector2=delta.limit_length(240)
  var start=room.size*Vector2(.5,.36)-dp*.5
  touch(start,true);await waitf(1)
  var blocks=1 if dp.length()<32 else 4
  for i in blocks:
   drag(start+dp*float(i+1)/blocks,dp/float(blocks))
   await waitf(1)
  touch(start+dp,false);await waitf(1)
  delta-=dp
 await waitf(8)
func look3(t:Vector3):
 var d=t-stage.camera.global_position
 await turn(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
func look(id:String,off:=Vector3.ZERO):
 var t=stage.position_of(id)+off
 await look3(t)
 print("Aim ",id," → ",room.focus_id," hand ",room.holding," actions ",buttons()," dist ", snappedf(t.distance_to(stage.camera.global_position),.01))
func walk(axis:Vector2,frames:int):
 var pad=room.move_pad.get_global_rect().get_center()+axis*49.
 touch(pad,true)
 await waitf(frames)
 touch(pad,false)
 await waitf(4)
 print("Walk ⇒ ",stage.player.position," stick ",room.stick)
func _run():
 var args=OS.get_cmdline_user_args()
 desktop="pc" in args
 generation=8 if "release" in args else 1
 for arg in args:
  if arg.begins_with("capture="):capture_dir=arg.trim_prefix("capture=")
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 node_added.connect(func(n):
  if n is Kitchen:n.touch_controls=not desktop)
 game=Game.new()
 root.add_child(game)
 await process_frame
 game.start_level(42,generation)
 game.resume()
 check(not game.home_snapshot().has("kitchen"),"legacy/new unsaved campaign has no kitchen payload")
 game.sound.muted=true
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await waitf(6)
 var hud=game.view.hud
 print("Home btn ",hud.interact.text," ",hud.interact.get_global_rect()," ",hud.interact.is_visible_in_tree())
 await tap(hud.interact)
 if game.home_room==null:
  printerr("FAIL home via the real HUD button at generation ",generation)
  quit(1)
  return
 var house=game.home_room
 var kseat=house.kitchen_interaction_point()
 house.avatar=kseat
 for a in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
  var pos=kseat+a*40.
  if not house._can_step(pos):continue
  house.avatar=pos
  if not house._kitchen_near():break
 print("approach from ",house.avatar," to ",kseat)
 await waitf(40)
 print("Before approach: ",hud.interact.text," shown ",hud.interact.is_visible_in_tree()," pos ",house.avatar)
 var px=house.get_global_transform_with_canvas()*(house.room_view*kseat)
 var pad=game.controls.left_origin
 touch(pad,true);await waitf(1)
 drag(pad+Vector2(-59,0),Vector2(-59,0))
 for j in 35:
  await waitf(1)
  if house._kitchen_near():break
 touch(pad+Vector2(-59,0),false)
 await waitf(9)
 print("After walking ",house.avatar," near=",house._kitchen_near())
 if not house._kitchen_near():quit(1);return
 await waitf(6)
 print("Kitchen btn ",hud.interact.text," ",hud.interact.get_global_rect()," ",hud.interact.is_visible_in_tree())
 await tap(hud.interact)
 await ActivityAwait.mounted(game,"kitchen_room",2000)
 if game.kitchen_room==null:print("FAIL kitchen enter via HUD");quit(2);return
 room=game.kitchen_room
 stage=room.stage
 sim=room.sim
 await waitf(45)
 print("entered in ",game.mode," viewport ",root.size," room ",room.size," sub ",room.sub.size," controls ",room.touch_controls," focus ",room.focus_id," cam ",stage.camera.global_position)
 await test(args)
 print("Kitchen input E2E: %d checks, %d failures."%[checks,failures])
 quit(1 if failures>0 else 0)

func slider(f:float):
 var r=room.tilt.get_global_rect()
 touch(r.get_center(),true)
 await waitf(1)
 drag(r.get_center()+Vector2(f*r.size.x*.5,0), Vector2(f*r.size.x*.5,0))
 await waitf(1)
 touch(r.get_center()+Vector2(f*r.size.x*.5,0),false)
 await waitf(4)
 print("tilt",room.tilt.value," amt ",room.amount.value," flow ",room.flow_target)
func key(c:int,uni:int):
 for state in [true,false]:
  var e=InputEventKey.new()
  e.keycode=c;e.unicode=uni;e.pressed=state
  send(e)
 await waitf(1)
func volume(quantity:String):
 var line=room.amount.get_line_edit()
 await tap(line)
 for i in 7:await key(KEY_BACKSPACE,0)
 for i in 7:await key(KEY_DELETE,0)
 for c in quantity:await key(c.unicode_at(0),c.unicode_at(0))
 await key(KEY_ENTER,0)
 await waitf(2)
 print("typed ",quantity," got ",room.amount.value," line ",line.text)
func take(id:String):
 await look(id)
 return await press("Взять")



func check(ok:bool,msg:String):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL UX: ",msg)
func press_if(s):
 if btn(s)!=null:return await tap(btn(s))
 if not room.more_panel.visible and btn("Ещё")!=null:
  await tap(btn("Ещё"))
  if btn(s)!=null:return await tap(btn(s))
  if room.more_panel.visible:await tap(btn("Ещё"))
 print("NO CONTROL ",s," focus ",room.focus_id," actions ",buttons()," hand ",room.holding)
 return false
func return_item():
 await press_if("Вернуть на место")
 check(room.holding.is_empty(),"return item without dropping on floor")
func load_ingredient(id:String,target:String, quantity:String):
 await look(id)
 if room.focus_id!=id:return false
 if not await press_if("Взять"):return false
 await look(target)
 if btn("Открыть")!=null:await tap(btn("Открыть"))
 await volume(quantity)
 if btn("Лить")!=null:
  await tap(btn("Лить"))
  await slider(1)
  for i in 90:
   if room.flow_target.is_empty():break
   await waitf(4)
 else:await press_if("Добавить порцию")
 await return_item()
 return true
func set_heat(id:String, increase:bool,n:int):
 await look(id)
 for i in n:
  if not await press_if("Пламя "+("+" if increase else "−")):return false
 return true

func test(args):
 check(room.size.x>=root.get_visible_rect().size.x-1,"kitchen fills available landscape width")
 layout_proof("entry")
 await capture("entry")
 if desktop:
  await desktop_case()
  return
 await walk(Vector2(0,-1),89)
 if "quick" in args:
  await take("bowl")
  await look("scales")
  await press_if("Поставить")
  await look("bowl")
  await press_if("Тара")
  await take("egg")
  await look("bowl")
  await press_if("Разбить яйцо")
  check(absf(sim.scale_grams("bowl")-50.0)<.1,"generation 8 entrance through HUD, tares and adds actual egg")
 elif "soup" in args:await soup()
 elif "recovery" in args:await recovery()
 else:await pancakes()

func pancakes():
 await take("bowl")
 await look("scales")
 await press("Поставить")
 await waitf(40)
 await look("bowl")
 check(room.focus_id=="bowl" and btn("Тара")!=null,"bowl on scales retains tare after focus updates")
 await press("Тара")
 check(absf(sim.scale_grams("bowl"))<.01,"tare zero before adding")
 layout_proof("scales")
 await capture("scales")
 await take("egg")
 await look("bowl")
 await press_if("Разбить яйцо")
 await press_if("Разбить яйцо")
 await return_item()
 check(is_equal_approx(sim.mass("bowl"),100.),"2 cracked eggs add 100 grams")
 for item in [["sugar","10"],["salt","1"],["milk","300"],["flour","100"],["oil","15"]]:
  check(await load_ingredient(item[0],"bowl",item[1]),"pour "+item[0]+" through HUD")
 check(absf(sim.mass("bowl")-533.8)<.2,"authentic batter weights after tilting sources")
 await take("whisk")
 await look("bowl")
 for i in 5:await press_if("Перемешать")
 check(sim.vessels.bowl.mix>.90,"whisk mixes batter without hiding the action")
 await return_item()
 await waitf(260)
 check(sim.vessels.bowl.rest>30.,"batter rests in the same room")
 await load_ingredient("oil","pan","4")
 await set_heat("knob_pan",true,2)
 check(sim.vessels.pan.flame==.5 and sim.vessels.pot.flame==0.,"one burner heats and the other stays off")
 await take("ladle")
 await look("bowl")
 await volume("65")
 await press_if("Зачерпнуть")
 await look("pan")
 await press_if("Вылить")
 await return_item()
 check(sim.vessels.pan.pancakes.size()==1,"ladle makes one pancake in the pan")
 if sim.vessels.pan.pancakes.is_empty():return
 var c:Dictionary=sim.vessels.pan.pancakes[0]
 await take("pan")
 var width:float=c.diameter_cm
 await slider(.85)
 await waitf(25)
 await slider(-.8)
 await waitf(25)
 await look("knob_pan")
 await press_if("Поставить")
 check(c.diameter_cm>width,"tilt spreads real batter")
 await turn(0,-.3)
 await walk(Vector2.RIGHT,43)
 await take("spatula")
 await look("pan")
 await press("Рецепты")
 var t:float=sim.vessels.pan.temp
 await waitf(80)
 check(room.book.visible and absf(sim.vessels.pan.temp-t)<.1,"recipe book pauses heat")
 layout_proof("book")
 await capture("book")
 await press("Закрыть")
 for i in 220:
  if c.cook[0]>.69:break
  await waitf(10)
 await press_if("Перевернуть")
 check(c.flipped==1,"spatula flips cooked pancake")
 for i in 190:
  if c.cook[1]>.69:break
  await waitf(10)
 await press_if("На тарелку")
 check(sim.vessels.plate.pancakes.size()==1 and sim.quality("plate").dish=="pancakes","plated pancake survives both faces and transfer")
 await return_item()
 await look("plate")
 layout_proof("serving")
 await capture("pancake")
 await press_if("Попробовать")
 check(sim.vessels.plate.pancakes.size()==0,"tasting consumes a 3D serving")
 await take("plate")
 await look("faucet")
 await press_if("Открыть кран")
 await press_if("Промыть")
 check(room.washed_props.has("plate"),"plate is washed at the running tap")
 await press_if("Закрыть кран")
 await press_if("Вернуть на место")
 var mass:float=sim.mass("bowl")
 var pos:Vector3=stage.position_of("bowl")
 await press("В дом")
 await waitf(9)
 var saved:Variant=bytes_to_var(var_to_bytes(game.home_snapshot()))
 check(saved.has("kitchen"),"kitchen joins the same campaign save")
 game.start_level(42,generation,false,saved)
 game.resume()
 game.player.position=game.level.home_site.door
 game.level.stream_at(game.player.position,true)
 await waitf(10)
 await tap(game.view.hud.interact)
 if game.home_room==null:check(false,"load restores home");return
 game.home_room.avatar=game.home_room.kitchen_interaction_point()
 await waitf(6)
 await tap(game.view.hud.interact)
 await ActivityAwait.mounted(game,"kitchen_room",5000)
 if game.kitchen_room==null:check(false,"open kitchen after load");return
 room=game.kitchen_room;stage=room.stage;sim=room.sim
 await waitf(45)
 check(absf(sim.mass("bowl")-mass)<.2 and room.scale_id=="bowl" and stage.position_of("bowl").distance_to(pos)<.02,"on reload the stationary bowl, tare and contents survive")

func soup():
 await take("pot")
 await look("sink")
 await press_if("Поставить")
 await look("faucet")
 await press_if("Открыть кран")
 await waitf(35)
 check(sim.volume("pot")>45.,"placed pot catches the water without a menu")
 layout_proof("flow")
 await capture("water")
 await press_if("Закрыть кран")
 await take("pot")
 await look("sink")
 var remaining:=roundi(1500.-sim.volume("pot"))
 await volume(str(remaining))
 await press_if("Набрать воды")
 await waitf(455)
 check(absf(sim.volume("pot")-1500.)<2.,"measured water fills with a visible stream")
 await press_if("Закрыть кран")
 await look("knob_pot")
 await press_if("Поставить")
 check(room.holding.is_empty() and room.on_hob.get("pot")=="burner_pot","set pot on its own burner")
 await load_ingredient("chicken","pot","400")
 check(absf(sim.contents("pot").get("chicken",0.)-400.)<.1,"water quantity not reused as chicken weight")
 await set_heat("knob_pot",true,4)
 check(sim.vessels.pan.flame==0. and sim.vessels.pot.flame==1.,"separate gas for soup")
 await look("faucet")
 await press_if("Открыть кран")
 for item in [["potato","300"],["carrot","100"],["onion","100"]]:
  await look(item[0])
  if room.focus_id!=item[0]:
   await turn(0,-.32)
   await walk(Vector2.RIGHT,39)
   await look(item[0])
  await press_if("Взять")
  await look("sink")
  await press_if("Промыть")
  await look("board")
  await volume(item[1])
  await press_if("Добавить порцию")
  await return_item()
  await take("knife")
  await look("board")
  await press_if("Очистить")
  await press_if("Резать свайпом")
  check(room.work_id=="board","board is locked for direct tool strokes")
  if item[0]=="potato":
   layout_proof("knife")
   await capture("knife")
  for i in 4:
   var p:Vector2=room.get_global_rect().get_center()+Vector2(-50,0)
   touch(p,true);await waitf(1)
   drag(p+Vector2(70,0),Vector2(70,0));await waitf(1)
   touch(p+Vector2(70,0),false);await waitf(20)
  await press_if("Осмотреться")
  check(sim.vessels.board.parts.size()>1,"actual touch strokes physically split vegetables")
  await return_item()
  if item[0]=="potato":
   await look("board",Vector3(.09,.025,.02))
   check(await press_if("С доски в суп"),"cut potato moves from board to pot")
 await look("board",Vector3(.09,.025,.02))
 check(await press_if("С доски на сковороду"),"prepared vegetables move from board to frying pan")
 check(sim.contents("pan").has("carrot") and sim.contents("pan").has("onion"),"washed, peeled and swiped vegetables reach saute pan")
 await load_ingredient("oil","pan","15")
 await set_heat("knob_pan",true,3)
 await waitf(630)
 await set_heat("knob_pan",false,3)
 await look("pan")
 await press_if("Зажарку в суп")
 await take("ladle")
 await look("pot")
 await press_if("Вынуть курицу")
 await return_item()
 await take("knife")
 await look("board")
 for i in 4:await press_if("Нарезать")
 await return_item()
 await look("board",Vector3(.09,.025,.02))
 check(await press_if("С доски в суп"),"cut cooked chicken returns into soup")
 await turn(0,-.3)
 if stage.player.position.x<1.4:await walk(Vector2.RIGHT,50)
 check(await load_ingredient("noodles","pot","70"),"vermicelli physically reaches the pot")
 await load_ingredient("pepper","pot","1")
 await load_ingredient("bay","pot","1")
 await load_ingredient("salt","pot","7")
 await waitf(4400)
 await look("pot")
 await press_if("Снять пену")
 await press_if("Снять пену")
 print("POT ",sim.contents("pot")," ",sim.quality("pot"))
 await take("ladle")
 await look("pot")
 await volume("95")
 await press_if("Зачерпнуть")
 await look("soup_bowl")
 await press_if("Вылить")
 await return_item()
 check(await load_ingredient("greens","soup_bowl","10"),"green garnish added to serving")
 await look("soup_bowl")
 var result:Dictionary=sim.quality("soup_bowl")
 print("PORTION ",sim.contents("soup_bowl")," ",result)
 layout_proof("served_soup")
 await capture("soup")
 check(result.score>=80 and sim.contents("soup_bowl").has("chicken") and sim.contents("soup_bowl").has("vermicelli"),"served portion has chicken, noodles and sensible quality")
 check(result.dish=="soup" and not result.errors.has("raw_chicken") and not result.errors.has("broth_only"),"serve real soup through ladle")
 check(sim.contents("pot").has("chicken") and sim.contents("pot").has("vermicelli") and sim.contents("pot").has("potato"),"full recipe ingredients remain in the pot")
 await press_if("Попробовать")
 check(sim.mass("soup_bowl")<.1,"taste consumes portion")


func desktop_case():
 var key_down:=InputEventKey.new()
 key_down.keycode=KEY_W;key_down.physical_keycode=KEY_W;key_down.pressed=true
 send(key_down)
 await waitf(89)
 key_down=InputEventKey.new()
 key_down.keycode=KEY_W;key_down.physical_keycode=KEY_W;key_down.pressed=false
 send(key_down)
 await waitf(2)
 var bowl_xy:Vector2=stage.camera.unproject_position(stage.position_of("bowl"))
 hover(bowl_xy);await waitf(20)
 check(room.focus_id=="bowl" and room.holding.is_empty(),"hover acquires the bowl without picking it up")
 var b=btn("Взять")
 if b==null:check(false,"action button is visible");return
 var end:Vector2=b.get_global_rect().get_center()
 for i in 18:
  hover(bowl_xy.lerp(end,float(i+1)/18))
  await waitf(1)
 click(end,true);await waitf(1);click(end,false);await waitf(6)
 check(room.holding=="bowl","normal cursor travel from bowl to action preserves click")
 await key(KEY_Q,113)
 check(room.holding.is_empty(),"Q returns instead of throwing")
 hover(bowl_xy);await waitf(20)
 click(bowl_xy,true);await waitf(1);click(bowl_xy,false);await waitf(5)
 check(room.holding=="bowl","world click uses same action without menu")
 await key(KEY_Q,113)
 hover(bowl_xy);await waitf(20)
 await key(KEY_E,101)
 check(room.holding=="bowl","E acts on hovered bowl")


func layout_proof(label:String)->void:
 var room_bounds:Rect2=room.get_global_rect()
 var screen:Rect2=root.get_visible_rect()
 var ok:=screen.grow(.5).encloses(room_bounds)
 var entries:Array=[]
 var boxes:Array[Rect2]=[]
 for node in room.find_children("*","Button",true,false):
  if not node.is_visible_in_tree() or node.disabled:continue
  # The recipe is modal: overlaying header buttons aren't its hit targets.
  if room.book.visible and not room.book.is_ancestor_of(node):continue
  if room.more_panel.visible and room.tools_row.is_ancestor_of(node) and room.more_panel.get_global_rect().intersects(node.get_global_rect()):continue
  var r:Rect2=node.get_global_rect()
  var meets_target:bool=not room.touch_controls or minf(r.size.x,r.size.y)>=55.9
  ok=ok and meets_target and room_bounds.grow(.5).encloses(r)
  for other:Rect2 in boxes:
   ok=ok and not other.grow(-1.0).intersects(r.grow(-1.0))
  boxes.append(r)
  entries.append({"action":node.text,"origin":r.position,"size":r.size,"hit":r.get_center()})
 if room.touch_controls and not room.book.visible:
  var stick_rect:Rect2=room.move_pad.get_global_rect()
  var dock_rect:Rect2=room.panel_rect.get_global_rect()
  ok=ok and room_bounds.encloses(stick_rect) and room_bounds.encloses(dock_rect)
  ok=ok and not stick_rect.intersects(dock_rect) and not dock_rect.has_point(room_bounds.get_center())
 print("LAYOUT ",label," view ",room_bounds," button rects and tap centres ",entries)
 check(ok and not boxes.is_empty(),"layout controls bounded, uncrowded and tappable: "+label)

func capture(label:String)->void:
 if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
 await waitf(4)
 RenderingServer.force_draw(true)
 var screenshot:=root.get_texture().get_image()
 if screenshot!=null and not screenshot.is_empty():
  screenshot.save_png(capture_dir.path_join("kitchen-%d-%s.png"%[root.size.x,label]))

func recovery()->void:
 await take("milk")
 await look("bowl")
 await press_if("Открыть")
 await volume("150")
 await press_if("Лить")
 await slider(.65)
 await waitf(12)
 await slider(0)
 var partial:float=sim.mass("bowl")
 check(partial>3 and partial<150.*1.03,"righting a carton stops a partially metered dose")
 await look("counter")
 await waitf(12)
 check(absf(sim.mass("bowl")-partial)<.01 and room.flow_target=="bowl","looking away does not pour and keeps the remaining dose")
 await look("bowl")
 await slider(.9)
 await waitf(12)
 check(sim.mass("bowl")>partial,"returning to the bowl resumes the remaining dose")
 await press_if("Остановить подачу")
 partial=sim.mass("bowl")
 await waitf(15)
 check(room.flow_target.is_empty() and absf(sim.mass("bowl")-partial)<.01,"explicit stop leaves only the amount already poured")
 await return_item()
 await take("bowl")
 await look("sink")
 await volume("200")
 await press_if("Слить")
 check(sim.mass("bowl")<.05,"over-pour can be removed at the sink")
 await return_item()
 await take("knife")
 await turn(PI*.88,-.65)
 await press_if("Бросить")
 await waitf(100)
 layout_proof("recover")
 if not await press_if("Поднять ·"):
  check(false,"floor pickup appeared");return
 check(room.holding=="knife","lost knife can be recovered with the same entity")
 await return_item()
