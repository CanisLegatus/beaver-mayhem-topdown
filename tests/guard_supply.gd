extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Game=preload("res://scripts/game.gd")
var total:=0
var failed:=0
var wallet:=250
var capture:=""
var motion:=""
var motion_id:=0
var delivery_only:=false
var props_only:=false
var t
var g

func _initialize()->void:_test.call_deferred()

func check(ok:bool,what:String)->void:
 total+=1
 if not ok:
  failed+=1
  printerr("FAIL guard supplies: ",what)

func funds()->int:return wallet

func pay(delta:int)->bool:
 if wallet+delta<0:return false
 wallet+=delta;return true

func watch_fixture(seed_value:=23)->Dictionary:
 var n:=Watch.create(seed_value)
 n.raids=[[32,12,10,0,1,-60,30]]
 return n

func open_fixture(s:Dictionary,report:Dictionary)->Dictionary:
 var n:=watch_fixture()
 Stock.place(s,n,report,true,funds,pay)
 n.seconds=20.
 Stock.step_delivery(n,false)
 Stock.open_door(n)
 return n

func core()->void:
 var s:=Stock.fresh()
 check(Stock.restore(null)==s,"old campaign receives one starter kit")
 check(Stock.restore({"schema":1,"ammo":-1,"water_ml":INF,"satiety":-1,"tea":0}).tea==0,"restore validates individual fields")
 var request:=Stock.make_counts();request.tea=7
 check(Stock.quote(s,request,true)<0,"cannot order past shelf limit")
 request.tea=3
 var n:=watch_fixture()
 var before:=wallet
 check(Stock.place(s,n,request,true,funds,pay)==15 and wallet==before-15,"express debit now, arrival in 15 seconds")
 check(Stock.place(s,n,request,true,funds,pay)<0 and wallet==before-15,"no duplicate pending order/debit")
 n.seconds=6.999
 check(Stock.step_delivery(n,false).is_empty() and not Stock.open_door(n),"vehicle is not on approach early")
 n.seconds=7.
 check(Stock.step_delivery(n,false)==["arrival"] and n.delivery.phase=="approach","eight-second drive and walk are included in fifteen-second ETA")
 n.seconds=14.999
 check(Stock.step_delivery(n,false).is_empty() and not Stock.open_door(n),"cannot open the delivery door before courier reaches it")
 n.seconds=15.
 check(Stock.step_delivery(n,false)==["knock"] and Stock.open_door(n),"courier makes contact and can be received at exact quoted ETA")
 var saved:Dictionary=bytes_to_var(var_to_bytes(n))
 check(Stock.restore_order(saved.delivery,s,saved.seconds)==saved.delivery,"fully preserved pending order and packed outcome")
 var packed:=int(n.delivery.packed.tea)
 check(Stock.accept(s,n) and s.tea==4+packed and not Stock.accept(s,n),"accept only packed count, once")
 n.seconds=30.;Stock.step_delivery(n,false)
 check(n.delivery.is_empty(),"delivery leaves")
 for i:int in 48:
  n=watch_fixture(i);s=Stock.fresh();wallet=250
  var delay:=Stock.place(s,n,request,false,funds,pay)
  check(delay>=90 and delay<=180 and wallet==243,"normal scheduled ETA, price no surcharge")
  n.seconds=300.;Stock.step_delivery(n,false)
  check(n.delivery.is_empty() and s.tea==4 and wallet==243,"unanswered pickup expires without refund or stock")
 n=watch_fixture();s=Stock.fresh();wallet=250
 Stock.place(s,n,request,true,funds,pay);n.seconds=20.
 Stock.step_delivery(n,false);Stock.open_door(n)
 n.seconds=23.;Stock.step_delivery(n,false)
 n.seconds=32.;Stock.step_delivery(n,true)
 check(n.delivery.phase=="open" and n.delivery.away==0.,"return before absent timeout keeps delivery")
 n.seconds=33.;Stock.step_delivery(n,false)
 n.seconds=43.;Stock.step_delivery(n,false)
 check(n.delivery.phase=="leave" and not Stock.accept(s,n) and s.tea==4,"leave open delivery unattended and lose delivery")
 s=Stock.fresh();wallet=250
 request.ammo=3
 n=open_fixture(s,request)
 n.delivery.packed.tea=1;n.delivery.packed.ammo=2
 var claim:=Stock.make_counts();claim.tea=2
 check(Stock.claim(s,n,claim,funds,pay)=="incomplete" and n.delivery.phase=="open","truthful incomplete request is neither processed nor fined")
 claim.ammo=1
 check(Stock.claim(s,n,claim,funds,pay)=="correct" and s.discount and s.tea==7 and s.ammo==9,"true complaint supplies missing items and 20% next-order credit")
 var replacement:=Stock.make_counts();replacement.food=1
 check(Stock.quote(s,replacement,false)==7,"20% discount applies to next invoice")
 n.seconds=36.;Stock.step_delivery(n,true)
 before=wallet
 check(Stock.place(s,n,replacement,true,funds,pay)==15 and not s.discount and wallet==before-14,"one-use discount consumed on valid payment")
 s=Stock.fresh();wallet=250
 n=open_fixture(s,request)
 n.delivery.packed.tea=1;n.delivery.packed.ammo=2
 claim.tea=1;claim.ammo=1
 wallet=8
 check(Stock.claim(s,n,claim,funds,pay)=="false" and wallet==0 and s.debt==7 and s.tea==5 and s.ammo==8 and not s.discount,"false count penalizes exactly once, even if wallet cannot cover fine")
 check(Stock.claim(s,n,claim,funds,pay)=="closed","claim can't repeat after departure")
 s=Stock.fresh();s.kettle=0
 check(Stock.fill_kettle(s)==3 and s.water_ml==4250 and s.kettle==3,"jug transfers exact 750 ml into three cup kettle")
 check(Stock.use_drink(s,"coffee") and s.coffee==0 and s.kettle==2 and not Stock.use_drink(s,"coffee"),"one real packet and one cup of heated water")
 check(Stock.feed(s) and s.food==0 and is_equal_approx(s.satiety,100.) and not Stock.feed(s),"one physical can, satiety cap")
 check(Stock.dog_mode(100.)=="auto" and Stock.dog_mode(90.)=="auto" and Stock.dog_mode(89.999)=="command" and Stock.dog_mode(50.)=="command" and Stock.dog_mode(49.999)=="slow" and Stock.dog_mode(20.)=="slow" and Stock.dog_mode(19.999)=="refuse","exact user thresholds")
 check(Stock.dog_cooldown(50.)>Stock.dog_cooldown(89.) and Stock.dog_cooldown(20.)>Stock.dog_cooldown(50.),"hunger increases cooldown")
 s.water_ml=250;s.kettle=0
 check(Stock.limit(s,"water")==0 and Stock.fill_kettle(s)==1 and Stock.limit(s,"water")==1,"one sealed jug, no overflow or free water")
 for length in [4,9,13]:
  n=watch_fixture();n.raids[0][2]=length
  Watch.tick(n,46.);n.outside=true
  var before_route:=float(Watch.pickup_phase(n).carry_progress)
  check(Watch.salt(n,false) and n.stage=="carry","first miss starts sprint for each profile without closing shootable window")
  check(is_equal_approx(float(Watch.pickup_phase(n).carry_progress),before_route) and float(n.sprint_end)<=48.52 and Watch.valid(n),"no location pop at first miss; valid timeline")
  check(not Watch.salt(n,true),"cannot shoot before animation gate")
  n=bytes_to_var(var_to_bytes(n))
  Watch.tick(n,Watch.RELOAD_S+.005)
  check(Watch.salt(n,true) and n.last=="salt_hit" and not Watch.salt(n,true) and Watch.valid(n),"reload survives save, second hit stops and cannot charge a third")
 n=watch_fixture();Watch.tick(n,46.);n.outside=true
 Watch.salt(n,false);Watch.tick(n,Watch.ESCAPE_SPRINT+.01)
 check(n.stage=="escaped" and n.lost==1 and not Watch.salt(n,true) and Watch.valid(n),"ran out of yard, one bag lost and cannot use another round")
 n=watch_fixture();Watch.tick(n,46.)
 check(Watch.intercept(n,"dogs",true,23.,true) and n.stage=="flee" and n.last=="dogs_miss" and Watch.valid(n),"slow failed dog chase preserves carried sack")
 Watch.tick(n,Watch.LENGTH.flee+.01)
 check(n.lost==1 and Watch.valid(n),"hungry miss charges one sack")

# Door access now includes the real 1.24-second walk around the chair.
# Wait for the transition to finish, not the old fixed camera-cut delay.
func settle_view()->void:
 if is_instance_valid(t):
  var deadline:=Time.get_ticks_msec()+4000
  while t.view_in_motion and Time.get_ticks_msec()<deadline:await process_frame

func tap(b:Button)->void:
 await settle_view()
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:
  check(false,"visible touch button "+(String(b.name) if is_instance_valid(b) else "missing"));return
 for press:bool in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=b.get_global_rect().get_center();event.pressed=press;event.index=4
  root.push_input(event,true);await process_frame
 await process_frame

func step(seconds:float)->void:
 for _i:int in maxi(1,ceili(seconds/.05)):
  t.attention.state.energy=1.0
  t._process(seconds/float(maxi(1,ceili(seconds/.05))))

func still(name:String)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native frame "+name)

func motion_frames(count:int,advance_watch:=false)->void:
 if motion.is_empty() or DisplayServer.get_name()=="headless":return
 for _i:int in count:
  if advance_watch:step(.05)
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(motion.path_join("frame-%04d.jpg"%motion_id),.9)
  motion_id+=1

func open_prop(key:String,alternate:=false)->void:
 await settle_view()
 check(Context.focus(t,key),"physical prop selected: "+key)
 await tap(t.head_look.secondary if alternate else t.head_look.primary)
func _test()->void:
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
  if a.begins_with("motion="):motion=a.trim_prefix("motion=")
  if a=="delivery_only":delivery_only=true
  if a=="props_only":props_only=true
 core()
 root.size=Vector2i(1280,575)
 Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 g.money=173
 await tap(g.view.panel.get_node("FrontMenu").actions.Districts)
 await tap(g.view.panel.get_node("OpenTestJobs"))
 await tap(g.view.panel.get_node("GuardShiftLab"))
 var lab:Node=g.view.guard_lab
 t=lab.screen.content
 var began:=Time.get_ticks_msec()
 while t.has_meta("guard_warming") and Time.get_ticks_msec()-began<120000:await process_frame
 if not preload("res://tests/guard_context_fixture.gd").checked_in(t):printerr("FAIL check-in fixture");quit(1);return
 check(not t.has_meta("guard_warming") and is_instance_valid(t.supply),"real launcher warmed new shift")
 t.set_process(false)
 var flow=t.supply
 if props_only:
  await open_prop("ammo");await create_timer(.76).timeout
  var actual_props=flow.props
  check(is_instance_valid(actual_props) and actual_props.drawer.position.z> -3.2 and actual_props.visible_stock_count("ammo")==6 and actual_props.shelves.ammo.get_children().filter(func(unit):return unit.visible).size()==6,"physical drawer opens clear of tabletop and lays out six units")
  await still("drawer-six-visible")
  await tap(flow.return_button);await create_timer(.62).timeout
  flow.stock.kettle=0;t.tea.cups_left=0;t.tea.heat=0.
  await open_prop(Context.drink_target(t))
  step(1.02)
  await create_timer(.78).timeout
  check(is_instance_valid(actual_props.cap) and actual_props.cap.get_parent()!=actual_props.jug and actual_props.pour.visible and t.tea.kettle.rotation.y>3.1,"jug is visibly uncapped, stream reaches inward-facing spout")
  await still("uncapped-jug-into-spout")
  step(1.75);await create_timer(1.87).timeout
  check(flow.stock.water_ml==4250 and actual_props.cap.get_parent()==actual_props.jug and not actual_props.pour.visible,"water volume applied once, cap attached after physical return")
  await open_prop("water");await create_timer(.62).timeout
  await still("remaining-water-4250")
  g.queue_free();await process_frame
  print("GUARD SUPPLY PROPS: %d/%d"%[total-failed,total]);quit(int(failed>0));return
 var before:=float(t.night.seconds)
 await open_prop("phone")
 await motion_frames(20)
 await create_timer(.62).timeout
 await tap(flow.plus.tea);await tap(flow.plus.food)
 await tap(flow.speed)
 await still("00-telephone-order")
 await tap(flow.confirm)
 check(lab.screen.test_guard_wallet==32 and g.money==173 and t.night.delivery.phase=="transit","touch uses disposable lab wallet only, including express fee")
 step(20.1)
 check(t.night.delivery.phase=="knock" and t.night.seconds>before+20.,"shift never pauses during order")
 await open_prop("door",true)
 await motion_frames(18)
 await create_timer(.98).timeout
 await still("01-courier-at-the-door")
 await tap(flow.action)
 await motion_frames(23)
 await create_timer(.7).timeout
 check(t.night.delivery.phase=="open" and flow.mode=="bag","rear approach and touch command open genuine handover")
 if is_instance_valid(flow.props):
  var seen:=0
  for id:String in Stock.UNITS:seen+=int(t.night.delivery.packed.get(id,0))
  check(flow.props.delivery_phase=="open" and flow.props.door.rotation.y< -1.60 and flow.props.bag_items.is_visible_in_tree() and flow.props.visible_bag_count()==seen,"actual hinge cleared and each delivered piece is present in SubViewport")
 await still("02-open-courier-bag")
 await tap(flow.claim_button)
 await create_timer(.65).timeout
 await still("03-claim-slip")
 await tap(flow.action)
 check(t.night.delivery.phase=="leave" and flow.mode=="door","touch accepts only intact bag, then courier departs")
 if delivery_only:
  g.queue_free();await process_frame
  print("GUARD SUPPLY DELIVERY: %d/%d"%[total-failed,total]);quit(int(failed>0));return
 await tap(flow.return_button)
 await create_timer(.62).timeout
 await open_prop("water")
 await create_timer(.62).timeout
 await still("04-inspect-water")
 await tap(flow.return_button);await create_timer(.62).timeout
 await open_prop("tea")
 await motion_frames(14)
 await create_timer(.62).timeout
 await still("05-inspect-tea-cabinet")
 await tap(flow.return_button);await create_timer(.62).timeout
 await open_prop("ammo")
 await motion_frames(14)
 await create_timer(.62).timeout
 await still("06-inspect-ammo")
 await tap(flow.return_button);await create_timer(.62).timeout
 await open_prop("food")
 await create_timer(.62).timeout
 await still("07-inspect-food")
 var before_cans:=int(flow.stock.food)
 await tap(flow.action)
 await motion_frames(24)
 step(1.25)
 check(flow.stock.food==before_cans-1 and float(flow.stock.satiety)>90.,"feeding animation spends exactly one can and changes the chase policy")
 t.night.raids=[[32,12,10,0,1,-60,30]]
 step(13.)
 check(t.night.last=="dogs" and not t.night.outside,"satiated Zhuchka acts without command while looking at supplies")
 var captured:Dictionary=lab.snapshot()
 check(captured.guard_stock.food==flow.stock.food and captured.guard_stock.satiety==flow.stock.satiety,"board snapshot holds shared supplies across shifts")
 await tap(flow.return_button);await create_timer(.62).timeout
 flow.stock.kettle=0;t.tea.cups_left=0;t.tea.heat=0.
 var water_before:int=flow.stock.water_ml
 await open_prop(Context.drink_target(t))
 step(.60)
 check(flow.stock.water_ml==water_before,"jug not consumed before physical transfer")
 step(.35)
 check(flow.stock.water_ml==water_before-750 and flow.stock.kettle==3,"transfer contact debits actual water jug volume once")
 await motion_frames(21)
 await still("08-kettle-refill")
 step(1.9)
 check(t.tea.heating and t.tea.cups_left==3,"refill returns to existing heat/blackouts")
 if not capture.is_empty():
  await create_timer(1.6).timeout
  await open_prop("water")
  await create_timer(.62).timeout
  await still("08b-water-4250")
  await tap(flow.return_button);await create_timer(.65).timeout

 # Begin another deterministic raid in the same actual mounted guard scene.
 t.night.clear();t.night.merge(watch_fixture(23))
 t.attention.setup(t.night)
 flow.stock.satiety=10.
 step(46.)
 await create_timer(.90).timeout
 t._refresh_watch()
 await tap(t.salt.toggle)
 await create_timer(.65).timeout
 step(.04)
 await create_timer(.54).timeout
 # A real screen-space swipe intentionally aims away from the sprint's route.
 var origin:Vector2=t.table_hit.global_position+t.salt.size*0.5
 var begin:=InputEventScreenTouch.new()
 begin.index=2;begin.position=origin;begin.pressed=true;root.push_input(begin,true)
 var drag:=InputEventScreenDrag.new()
 drag.index=2;drag.position=origin+Vector2(268.,-133.);drag.relative=Vector2(268.,-133.);root.push_input(drag,true)
 var end:=InputEventScreenTouch.new()
 end.index=2;end.position=drag.position;root.push_input(end,true)
 await process_frame;await process_frame
 t._refresh_watch()
 var rounds:=int(flow.stock.ammo)
 await tap(t.salt.fire)
 check(flow.stock.ammo==rounds-1 and t.night.stage=="carry" and t.night.has("sprint_at"),"native touch miss depletes exactly one round and keeps fast target live")
 check(t.salt.fire.disabled,"native button displays reload gate")
 await motion_frames(18)
 await still("09-shot-reload")
 step(Watch.RELOAD_S+.05);t._refresh_watch()
 await tap(t.salt.fire)
 check(flow.stock.ammo==rounds-2,"real touch can fire a second round before escape")
 step(Watch.ESCAPE_SPRINT+.2);t._refresh_watch()
 check(not t.salt.fire.disabled and flow.stock.ammo==rounds-2 and not Watch.active(t.night),"free aiming remains available after escape, no unearned ammunition")
 await tap(t.salt.fire)
 check(flow.stock.ammo==rounds-3 and not Watch.active(t.night),"third real touch consumes one round without reviving escaped actor")
 g.queue_free();await process_frame
 print("GUARD SUPPLY: %d/%d"%[total-failed,total])
 quit(int(failed>0))
