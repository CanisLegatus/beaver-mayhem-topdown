extends SceneTree
# Drive the actual UI from the public job test menu. All camera movement in
# this test comes from screen touch/drag events, never fixture teleports.
const Game=preload("res://scripts/game.gd")
const Rules=preload("res://scripts/jobs/freecell.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Ledger=preload("res://scripts/jobs/guard_supply.gd")
var g
var table
var head
var flow
var failure:=0
var checks:=0
var pictures:=""
var short_capture:=false
var brief:=false
var play_take:=false
var boundary_active:=false
var max_eye_z:=-INF
var clipped_frames:=0
var unsafe_close_frames:=0
var lean_frames:=0

class TransformProbe extends Node3D:
 var changes:=0
 func _ready()->void:set_notify_transform(true)
 func _notification(what:int)->void:
  if what==NOTIFICATION_TRANSFORM_CHANGED:changes+=1

func _initialize()->void:_test.call_deferred()

func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failure+=1;printerr("FAIL guard free look: ",msg)

func wait(seconds:float)->void:
 await create_timer(seconds).timeout

func touch(at:Vector2,pressed:bool)->void:
 var ev:=InputEventScreenTouch.new()
 ev.position=at;ev.pressed=pressed;ev.index=7
 root.push_input(ev,true)
 await process_frame

func button(b:Button)->void:
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
  check(false,"usable button "+str(b));return
 var p:=b.get_global_rect().get_center()
 await touch(p,true);await touch(p,false)
 await process_frame

func swipe(diff:Vector2,amount:=8)->void:
 var p:Vector2=table.table_hit.get_global_rect().position+Vector2(480.,50.)
 await touch(p,true)
 for i:int in range(1,amount+1):
  var event:=InputEventScreenDrag.new()
  event.position=p+diff*(float(i)/amount)
  event.relative=diff/amount;event.index=7
  root.push_input(event,true)
  await process_frame
 await touch(p+diff,false)

func focus(key:String)->void:
 # Let the real return animation from a focused physical inspection finish
 # before sending the next touch. Inputs are intentionally blocked in motion.
 var began:=Time.get_ticks_msec()
 while table.view_in_motion and Time.get_ticks_msec()-began<5000:await process_frame
 if not head.looking:
  await swipe(Vector2(15.,10.))
  await wait(.22)
 var row:Array=head._targets().get(key,[])
 if row.is_empty():check(false,"real anchor "+key);return
 var target:Vector3=row[0]
 var ray:Vector3=(target-head.wanted.origin).normalized()
 var y:=atan2(-ray.x,-ray.z)
 var p:=asin(ray.y)
 await swipe(Vector2(-wrapf(y-head.yaw,-PI,PI),head.pitch-p)/head.SENSITIVITY,7 if brief or play_take else 16)
 await wait(.30)
 check(head.tool==key,"actual swipe selects "+key+" (got "+head.tool+")")

func frame(name:String)->void:
 if pictures.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(pictures.path_join(name+".png"))==OK,"native frame "+name)

func track()->void:
 if boundary_active and is_instance_valid(table):
  var p:Vector3=table.camera.position-Props.REAR_OFFSET
  max_eye_z=maxf(max_eye_z,p.z)
  if flow.mode=="peek":
   if p.z> -2.95:lean_frames+=1
   # Door leaf authored local bounds x=[0,.595], y=[0,1.78],
   # z=[-.029,.039], allowance includes the optical near plane.
   var local:Vector3=flow.props.door.to_local(table.camera.position)
   if local.x>-.035 and local.x<.630 and local.y>-.035 and local.y<1.815 and local.z>-.064 and local.z<.074:clipped_frames+=1
   if p.z>=-3.00 and p.z<=-2.763 and (p.x<-.332 or p.x>.320):clipped_frames+=1
   if p.z> -2.97 and flow.props.door_goal>=-.1:unsafe_close_frames+=1

func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):pictures=a.trim_prefix("capture=")
  elif a=="short":short_capture=true
  elif a=="brief":short_capture=true;brief=true
  elif a=="play":play_take=true
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g)
 await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 await button(g.view.panel.get_node("GuardShiftLab"))
 var lab=g.view.guard_lab
 table=lab.screen.content
 var began:=Time.get_ticks_msec()
 while table.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(table):printerr("FAIL check-in fixture");quit(1);return
 head=table.head_look;flow=table.supply
 process_frame.connect(track)
 check(not table.view_button.visible and not table.dog_button.visible and not flow.launcher.visible and not flow.rear.visible,"legacy navigation grid hidden")
 check(table.salt.toggle.visible and table.dogs_button.visible,"two low-footprint emergency actions")
 await frame("01-desk")
 if play_take:
  await play_activities()
  return
 # Real free-look drag, then observe transform notifications on a child
 # mounted exactly where the flashlight follows the player camera.
 var probe:=TransformProbe.new();table.camera.add_child(probe)
 var initial_pose:Transform3D=table.camera.transform
 await swipe(Vector2(50.,12.),8)
 await wait(.75)
 check(not table.camera.transform.is_equal_approx(initial_pose) and table.camera.transform.is_equal_approx(head.wanted),"real seated look still reaches requested heading")
 var settled_count:=probe.changes
 for i in 12:await process_frame
 check(probe.changes==settled_count,"stationary seated camera submits no child-transform notifications")
 probe.queue_free()
 var baseline:Array=table.state.cols.duplicate(true)
 var began_seconds:float=table.night.seconds
 for target:String in (["tea"] if short_capture else ["phone","tea","water","ammo","food","radio"]):
  await focus(target)
  if head.tool!=target:quit(1);return
  await button(head.primary)
  await wait(.65)
  check(flow.mode==target,"opens "+target+" directly")
  await frame("focus-"+target)
  await button(flow.return_button)
  await wait(.25)
  check(head.looking,"physical focus returns to free look")
 check(table.state.cols==baseline and table.night.seconds>began_seconds,"solitaire and live watch preserved")
 await focus("door")
 await button(head.primary)
 boundary_active=true
 await wait(1.38)
 check(flow.mode=="peek" and flow.props.door.rotation.y< -1.6 and flow.props.door.rotation.y> -1.70,"rear door partially opens")
 await frame("02a-door-centered")
 var initial:Transform3D=table.camera.transform
 await swipe(Vector2(220.,0.),7)
 await wait(.30)
 check(table.camera.position.z> -2.35+Props.REAR_OFFSET.z and table.camera.position.distance_to(initial.origin)<.86 and not table.camera.basis.is_equal_approx(initial.basis),"peek leans the head outside to look past door")
 await frame("02b-peek")
 await swipe(Vector2(-440.,0.),12)
 await wait(.35)
 check(table.camera.position.z> -2.35+Props.REAR_OFFSET.z and table.camera.basis.z.x< -.80,"opposite side looks beyond the jamb")
 await frame("02c-peek-other-side")
 await button(flow.return_button)
 await wait(1.84)
 check(is_zero_approx(flow.props.door.rotation.y) and head.looking,"return physically closes rear door")
 check(max_eye_z> -2.35 and max_eye_z< -2.24 and lean_frames>0,"head reaches past opening but never walks away")
 check(clipped_frames==0 and unsafe_close_frames==0,"continuous sampled eye clears leaf and jamb before closing")
 var peak_z:=max_eye_z
 boundary_active=false;max_eye_z=-INF
 if brief:
  await frame("02d-back-indoors")
  print("GUARD_FREE_LOOK_NATIVE_BRIEF ",checks-failure,"/",checks," max_z=",peak_z," clipped=",clipped_frames," unsafe_close=",unsafe_close_frames)
  quit(0 if failure==0 else 1);return
 # A disposable express order starts at today's watch time. It then
 # approaches, knocks and gets accepted by normal game ticks and UI.
 var purchased:=Ledger.make_counts()
 flow.stock.tea=0
 purchased.tea=5
 var quote:=Ledger.place(flow.stock,table.night,purchased,true,func():return 500,func(_delta):return true)
 check(quote==15,"express test order uses normal delivery timer")
 await focus("door")
 await button(head.primary)
 await wait(1.38)
 var timeout:=Time.get_ticks_msec()+90000
 while table.night.delivery.get("phase","")!="knock" and Time.get_ticks_msec()<timeout:await process_frame
 check(flow.action.visible and flow.action.text=="Принять заказ","courier delivery remains separate from peek")
 await swipe(Vector2(190.,0.),6);await wait(.30)
 check(table.camera.position.z> -2.35+Props.REAR_OFFSET.z,"courier can be approached while head is leaned")
 await button(flow.action)
 await wait(1.40)
 boundary_active=true
 check(flow.mode=="bag" and table.night.delivery.get("phase","")=="open","same delivery opens inspected bag")
 await frame("03-courier")
 await button(flow.inspect_left);await wait(.65)
 await button(flow.inspect_right);await wait(.65)
 await button(flow.inspect_right);await wait(.65)
 await frame("04-bag-right")
 var actual_tea:int=table.night.delivery.packed.tea
 await button(flow.action);await wait(.90)
 check(flow.stock.tea==actual_tea and table.night.delivery.get("phase","")!="open","accept action records physical delivery")
 await button(flow.return_button);await wait(1.4)
 check(max_eye_z< -2.985,"eye remained behind interior threshold for peek, courier and bag")
 boundary_active=false
 await focus("dog")
 await button(head.primary);await wait(.70)
 check(is_instance_valid(table.durak_panel) and table.durak_panel.visible,"separate dog context focuses Durak")
 if is_instance_valid(table.durak_panel) and table.durak_panel.visible:
  await frame("05-durak")
  await button(head.back);await wait(.45)
  check(head.looking and not table.durak_panel.visible,"can leave Durak without leaving the shift")

 print("GUARD_FREE_LOOK ",checks-failure,"/",checks," max_z=",max_eye_z)
 quit(0 if failure==0 else 1)


func _card_screen(col:int,row:int)->Vector2:
 var at:Vector3=table.anchors[col]
 for tile:Dictionary in table.positions:
  if tile.location==col and (tile.row==row or row<0 and int(tile.row)>=0):
   at=tile.pos+Vector3(0,0,-.52)
   if row>=0:break
 var pixel:Vector2=table.camera.unproject_position(table.board_world(at))*table.table_hit.size/Vector2(table.viewport.size)
 return table.table_hit.get_global_transform_with_canvas()*pixel

func _find_button(node:Node,caption:String)->Button:
 if node is Button and node.visible and node.text==caption:return node
 for child:Node in node.get_children():
  var result:=_find_button(child,caption)
  if result!=null:return result
 return null

func _wait_until(predicate:Callable,timeout:=90000)->bool:
 var deadline:=Time.get_ticks_msec()+int(timeout)
 while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
 return predicate.call()

func play_activities()->void:
 # Uses the normal shift clock and real interaction buttons. The only
 # setup value is a disposable in-game wallet for a paid round.
 g.view.guard_lab.screen.test_guard_wallet=50
 await focus("kettle")
 await button(head.secondary)
 check(table.tea.chosen=="coffee","context chooses coffee without a separate screen")
 await button(head.primary)
 check(table.tea.heating,"context starts a real kettle")
 await focus("desk")
 await button(head.primary);await wait(.72)
 check(table.is_at_table(),"solitaire context focuses physical board")
 if not table.state.get("dealt",true):table._choose_guard_deal(0)
 var move:Array=Rules.hint(table.state)
 if move.size()!=3:check(false,"certified playable move");quit(1);return
 var from:=_card_screen(int(move[0]),int(move[1]))
 var to:=_card_screen(int(move[2]),-1)
 var move_count:int=table.state.moves
 await touch(from,true);await touch(from,false)
 await touch(to,true);await touch(to,false)
 await wait(.42)
 check(table.state.moves==move_count+1,"real card touch resolves a legal move")
 var expected:Array=table.state.cols.duplicate(true)
 await frame("11-solitaire")
 var dog_before:float=table.night.dogs
 await button(table.dogs_button)
 check(dog_before<=0. and table.night.dogs>0. and table.night.stage=="quiet","empty-yard call from cards spends cooldown")
 await button(table.salt.toggle)
 await wait(.96)
 check(table.salt.aimed and not table.night.outside,"global virtual prop raises from cards without jumping to the window")
 await frame("12-global-virtual-prop")
 await button(table.salt.toggle)
 await wait(.82)
 await focus("dog")
 await button(head.primary);await wait(.72)
 var panel:Control=table.durak_panel
 check(panel!=null and panel.visible,"dog context opens dedicated Durak camera")
 if panel==null:quit(1);return
 await button(_find_button(panel,"Играть за $5"))
 check(panel.has_live_deal(),"normal stake starts a live round")
 await frame("13-durak")
 var hands:Array=panel.rules.hands.duplicate(true)
 await button(head.back);await wait(.40)
 await focus("dog")
 await button(head.primary);await wait(.70)
 check(panel.visible and panel.rules.hands==hands and table.state.cols==expected,"return preserves both independent card deals")
 await button(head.back);await wait(.38)
 check(await _wait_until(func():return not table.tea.heating),"normal heating completes during other actions")
 await focus("cup")
 await button(head.primary)
 check(table.coffee_view,"cup interaction focuses real drip brew")
 await wait(.73)
 var brew=table.tea.coffee
 for i in 3:
  var target:=func():return brew.playable() and absf(brew.needle()-.5)<.05
  if not await _wait_until(target):
   check(false,"real centre crossing at pour "+str(i));quit(1);return
  # The production QTE activates on press, keeping the live needle.
  var hit:Vector2=table.coffee_lock.get_global_rect().get_center()
  await touch(hit,true);await touch(hit,false)
  check(brew.locked==2 or brew.finished_pours>i,"QTE accepts near-centre touch "+str(i))
  if i==0:await frame("14-coffee-pour")
  await _wait_until(func():return brew.finished_pours>i or brew.spoiled())
 check(brew.phase=="ready" or await _wait_until(func():return brew.phase=="ready" or brew.spoiled()),"all three normal pours run through drainage")
 check(brew.phase=="ready" and brew.finished_pours==3,"coffee brewed successfully")
 await frame("15-coffee-ready")
 await button(table.coffee_exit);await wait(.42)
 check(head.looking and not table.coffee_view and table.state.cols==expected,"coffee returns to the previous gaze without losing cards")
 print("GUARD_FREE_LOOK_PLAY ",checks-failure,"/",checks)
 quit(0 if failure==0 else 1)
