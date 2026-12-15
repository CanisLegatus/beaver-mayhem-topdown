extends SceneTree
# Native UI (touch or mouse), paper orders, seasonal work and one payroll.
# The shared model only reads test choices and gives expected results. All
# mutating farm actions go through the screen and dispatch, including close.
const Game=preload("res://scripts/game.gd")
const Farm=preload("res://scripts/jobs/farm_shift.gd")
const C=preload("res://scripts/jobs/catalog.gd")
const Fixture=preload("res://tests/jobs_farm_fixture.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const SAVE="user://farm-shift-mid-fixture.dat"
const PAID="user://farm-shift-paid-fixture.dat"
var g
var b
var mouse:=false
var checks:=0
var failures:=0
var steps:=0
var min_target:=Vector2(INF,INF)
func _initialize()->void:_test.call_deferred()
func _frames(n:=3)->void:
 for _i in n:await process_frame
func check(ok:bool,what:String)->bool:
 checks+=1
 if not ok:failures+=1;printerr("FAIL farm UI: ",what)
 return ok
func _match_button(node:Node,caption:String,action:=-1)->Button:
 if not is_instance_valid(node):return null
 if node is Button and node.is_visible_in_tree() and not node.disabled:
  if action>=0 and node.get_meta("shift_action",-1)==action:return node
  if action<0 and node.text.begins_with(caption):return node
 for child:Node in node.get_children():
  var result:=_match_button(child,caption,action)
  if result!=null:return result
 return null
func _tap(at:Vector2)->void:
 for pressed:bool in [true,false]:
  if mouse:
   var click:=InputEventMouseButton.new()
   click.position=at;click.global_position=at;click.button_index=MOUSE_BUTTON_LEFT;click.pressed=pressed
   click.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0
   root.push_input(click,true)
  else:
   var e:=InputEventScreenTouch.new()
   e.position=at;e.index=1;e.pressed=pressed
   root.push_input(e,true)
  await _frames()
func _click(button:Button,desc:String)->bool:
 if not check(is_instance_valid(button),"visible "+desc):return false
 var r:=button.get_global_rect()
 if not check(root.get_visible_rect().grow(.7).encloses(r),"inside viewport "+desc):return false
 await _tap(r.get_center()+Vector2(6,-4))
 return true
func _press(caption:String)->bool:
 return await _click(_match_button(b.screen,caption),caption)
func _shop()->bool:
 if not await _click(g.view.hud.pause_button,"Pause"):return false
 if not await _click(_match_button(g.view.panel,"РАБОТА"),"Work"):return false
 return check(g.mode=="jobs","opens real job window")
func _state()->Dictionary:return b.contract.get("shift",{})
func _do_action(index:int)->bool:
 var control:=_match_button(b.screen,"",index)
 var last:Control=b.screen.content
 if is_instance_valid(control):
  var r:=control.get_global_rect()
  min_target=min_target.min(r.size)
  var f:=control.get_theme_font("font")
  var width:=f.get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
  check(width<=control.size.x-8,"entire action caption fits: "+control.text)
 if not await _click(control,str(index)):return false
 steps+=1
 return check(last!=b.screen.content,"action dispatched by actual input "+str(index))
func _approach(point:Vector2)->void:
 # The initial world location is a setup fixture; no teleport is offered by the farm UI.
 g.player.position=point
 g.level.stream_at(point,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0;b.timer=0.
 await physics_frame;await _frames()
func _boot()->bool:
 g=Game.new();root.add_child(g);await process_frame
 g.start_level(42,8);g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 b.hiring=C.LIST.keys() # Internal catalogue fixture, not a launch menu.
 var place:Dictionary=b.nearest("farmer",g.player.position)
 if not check(not place.is_empty(),"campaign farm house generated"):return false
 await _approach(place.approach)
 if not await _shop():return false
 if not await _press(C.title("farmer")):return false
 return await _press("Начать смену")
func _reading_at_mid()->bool:
 var before:=_state().duplicate(true)
 if not await _press("Книга"):return false
 var reader:Control=b.screen.manual
 if not check(is_instance_valid(reader),"new farm guide opens from active work"):return false
 await _tap(reader.get_global_transform_with_canvas()*(reader.size*.5))
 reader.set_process(false)
 for i in 80:reader._process(1./60.)
 check(reader._reading and g.mode=="jobs","opens 3D handbook cover while retaining shift")
 if not await _click(reader._close,"Close manual"):return false
 return check(_state()==before,"reading does not alter crop time or position")
func _save_roundtrip(path:String)->bool:
 var before:Dictionary=b.contract.duplicate(true)
 var money:int=g.money
 var count:int=b.completed.get("farmer",0)
 var save:=Save.new()
 if not check(g.mode=="playing","native saves initiated from street"):return false
 if not check(save.save_game(g,path)==OK,"SaveStore wrote a real file"):return false
 if not check(save.load_game(g,path)==OK,"SaveStore read saved variant"):return false
 b=g.work_board;await _frames()
 return check(b.contract==before and g.money==money and b.completed.get("farmer",0)==count,
  "save roundtrip preserves seed, work, day, prices and cash without crediting again")
func _test()->void:
 Input.emulate_mouse_from_touch=true
 var args:=OS.get_cmdline_user_args()
 mouse="mouse" in args
 root.size=Vector2i(1200 if "wide" in args else 960,540)
 if not await _boot():quit(1);return
 var purse:int=g.money
 if not check(b.contract.get("id","")=="farmer" and b.screen.page=="shift" and _state().day==1,"starts real seeded farm"):quit(1);return
 # Explicit rookie error, then correction with the same farm, no reset.
 for index:int in [0,11,25,14]:
  if not await _do_action(index):quit(1);return
 check(_state().beds[0].crop==4 and _state().day==1 and _state().energy==3,
  "wrong crop can be pulled and replanted with a real energy tradeoff")
 var strategy:=1 if mouse else 0
 for index:int in Fixture.actions(_state(),strategy,3):
  if not await _do_action(index):quit(1);return
 check(_state().day==4 and g.money==purse,"three active days did not credit salary early")
 if not await _reading_at_mid():quit(1);return
 if not await _press("К смене"):quit(1);return
 if not await _press("На улицу"):quit(1);return
 if not await _save_roundtrip(SAVE):quit(1);return
 if not await _shop():quit(1);return
 if b.screen.page=="summary":
  if not await _press("Продолжить"):quit(1);return
 if not check(b.screen.page=="shift" and _state().day==4,"resume same harvest from pause after loading"):quit(1);return
 var planned:=Fixture.actions(_state(),strategy)
 var independent:=_state().duplicate(true)
 for index:int in planned:Farm.turn(independent,index)
 var pay:=Farm.pay(independent)
 for index:int in planned:
  if not await _do_action(index):quit(1);return
 check(pay>0 and g.money==purse+pay and b.screen.page=="receipt" and b.contract.is_empty(),"receipt and exact one payout after seeding → harvest → sale")
 await _tap(Vector2(788,433))
 check(g.money==purse+pay and b.completed.get("farmer",0)==1,"repeat taps cannot post a second payroll")
 if not await _press("На улицу"):quit(1);return
 if not await _save_roundtrip(PAID):quit(1);return
 check(g.money==purse+pay and b.completed.get("farmer",0)==1,"settlement stays unique across save/load")
 check(min_target.x>=47.5 and min_target.y>=47.5,"actual operating buttons ≥48 landscape logical pixels")
 print("Farm UI ",root.size," ",("mouse" if mouse else "touch"),": ",checks," checks, ",failures," failures. ",
  steps," physical button actions. Harvest ",independent.harvested," items, sold for $",independent.raw,", payout $",pay,".")
 g.queue_free();await _frames()
 quit(1 if failures>0 else 0)
