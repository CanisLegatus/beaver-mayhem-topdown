extends "res://tests/jobs_testall.gd"
## Real viewport buttons and the real game save store. Run at fixed 60 fps.
const SLOT:="user://baker-input.dat"

func pause_frames(n:int)->void:
 for _frame in n:await process_frame

func wait_baking(s:Dictionary,limit:int,call:Callable)->bool:
 for f in limit:
  if call.call(s):return true
  await process_frame
 return call.call(s)

func _run()->void:
 Input.emulate_mouse_from_touch=true
 var wide:=OS.get_cmdline_user_args().has("wide")
 touch=not wide
 root.size=Vector2i(1200 if wide else 960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 await tap(g.view.hud.pause_button.get_global_rect().get_center())
 await press("РАБОТА")
 if b.screen.page=="list" and find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
 await press(C.title("baker"))
 var location:Dictionary=b.nearest("baker",g.player.position)
 check(not location.is_empty(),"actual bakery employer")
 if not b.at_site(location):
  await press("Показать")
  await walk_fixture(b.resolve(b.route))
  await tap(b.badge.get_global_rect().get_center())
 await press("Начать смену")
 check(b.contract.get("id","")=="baker" and b.screen.page=="shift","first shift launched")
 if b.contract.is_empty():quit(1);return
 var s:Dictionary=b.contract.shift
 var cash:int=g.money
 var first:Dictionary=s.orders[0]
 var recipe:Array=Craft.Bakery.RECIPES[first.sku]
 await action(19+recipe[5])
 await action(5)
 check(is_instance_valid(b.screen) and not s.racks[0].is_empty(),"mixed real ingredients on rack A")
 var proof:=await wait_baking(s,600,func(state):return Craft.Bakery.tray_state(state.racks[0],state.q)==2)
 check(proof,"real shift time allowed proof")
 if not proof:quit(1);return
 await action(24)
 var hot:=await wait_baking(s,300,func(state):return state.ovens[0].tray.get("energy",0)>150)
 check(hot,"real oven gained heat")
 if not hot:quit(1);return
 await capture("bakery-live")

 await press("Книга")
 check(is_instance_valid(b.screen.manual) and not b.screen.can_process(),"3D book opens, bench process suspended")
 if not is_instance_valid(b.screen.manual):quit(1);return
 var book=b.screen.manual
 var snapshot:=var_to_bytes(b.snapshot())
 await tap(book.get_global_rect().get_center())
 await pause_frames(76)
 check(book._reading or book._opening,"cover can open with active baking")
 check(snapshot==var_to_bytes(b.snapshot()) and cash==g.money,"reader freezes oven, proving and order clocks")
 await tap(book._close.get_global_rect().get_center())
 check(not is_instance_valid(b.screen.manual) and b.screen.can_process(),"close book resumes actual shift")
 await press("К смене")
 var after_pause:=var_to_bytes(b.snapshot())
 await pause_frames(90)
 check(after_pause==var_to_bytes(b.snapshot()),"summary freezes process")
 await press("На улицу")
 var store=Save.new()
 check(store.save_game(g,SLOT)==OK and store.load_game(g,SLOT)==OK,"save to and load from actual campaign file")
 g.resume();await process_frame
 check(b.contract.get("id","")=="baker" and after_pause==var_to_bytes(b.snapshot()) and cash==g.money,"restored hot oven and all ticket deadlines without payout")
 if b.contract.is_empty():quit(1);return
 s=b.contract.shift
 print("Restored proof/oven and deadlines at quarter ",s.q,"; controls ",root.size)
 check(Craft.Bakery.valid(s) and not s.ovens[0].tray.is_empty(),"restored resumable service in flight")
 if not b.badge.visible:await pause_frames(14)
 await tap(b.badge.get_global_rect().get_center())
 check(b.screen.page=="shift" and not s.ovens[0].tray.is_empty(),"re-enter actual continuing bench, no rehire")
 var ready:=await wait_baking(s,460,func(state):return state.ovens[0].tray.get("energy",0)>=recipe[4])
 check(ready,"restored bake completes naturally")
 if not ready:quit(1);return
 await action(25);await action(9)
 check(s.delivered==1,"first hot bread delivered")
 await bake_visible(s)
 check(b.screen.page=="receipt" and b.contract.is_empty() and s.done and s.delivered==4,"delivery and explicit finish return receipt")
 check(g.money==cash+55 and g.money==cash+Craft.Bakery.pay(s),"single full pay")
 b.action(12);b.settle("repeated")
 check(g.money==cash+55,"cannot payout twice")
 print("PAID $",g.money-cash," once in ",s.q*.25," seconds")
 await press("На улицу")
 await start("baker")
 var rejected:Dictionary=b.contract.shift
 var stopped:=await wait_baking(rejected,750,func(state):return state.q>=state.orders.back().arrive)
 check(stopped,"the fourth customer arrives without intervention")
 if not stopped:quit(1);return
 for i in 4:
  await action(i);await action(11)
 await action(12)
 check(rejected.done and rejected.delivered==0 and rejected.rejected==4 and g.money==cash+55 and b.contract.is_empty(),"no service earns zero")
 print("Bakery ",root.size," ",("touch" if touch else "mouse"),": ",checks," checks, ",failures," failures. Inputs: ",presses," minimum action ",minimum)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
