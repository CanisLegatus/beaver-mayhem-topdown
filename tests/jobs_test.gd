extends SceneTree
const Proof=preload("res://tests/family_capture.gd")
const Game=preload("res://scripts/game.gd")
const Depot=preload("res://scripts/jobs/warehouse.gd")
const M=preload("res://scripts/jobs/market.gd")
const C=preload("res://scripts/jobs/catalog.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
var g
var b
var failures=0
var checks=0
var touch=true

func _initialize()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAILED: ",label)

func find_button(node:Node,query:String):
 if node is Button and node.visible and node.text.begins_with(query):return node
 for child in node.get_children():
  var btn=find_button(child,query)
  if btn:return btn
 return null

func tap(at:Vector2):
 for pressed in [true,false]:
  var event
  if touch:
   event=InputEventScreenTouch.new()
   event.index=0
  else:
   event=InputEventMouseButton.new()
   event.button_index=MOUSE_BUTTON_LEFT
  event.position=at*Vector2(root.size)/root.get_visible_rect().size
  event.pressed=pressed
  Input.parse_input_event(event)
  Input.flush_buffered_events()
  await process_frame
 await process_frame

func press(title:String):
 var btn=find_button(g.view.panel,title)
 if not btn:
  printerr("Missing ",title," / ",g.mode)
  quit(1)
  await process_frame
  return
 await tap(btn.get_global_rect().get_center())

func walk_fixture(p):
 g.player.position=p.approach
 g.level.stream_at(g.player.position,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0;b.timer=0
 await physics_frame;await process_frame;await process_frame

func start(id):
 g.show_screen("paused");await process_frame
 await press("РАБОТА")
 check(g.mode=="jobs","pause entry")
 if b.screen.page=="list" and find_button(g.view.panel,"Все вакансии"):await press("Все вакансии")
 await press(C.title(id))
 var p=b.nearest(id,g.player.position)
 check(not p.is_empty(),"real job site "+id)
 if not b.at_site(p):
  await press("Показать")
  check(b.contract.is_empty() and not b.route.is_empty(),"no remote hire")
  await walk_fixture(b.resolve(b.route))
  check(b.badge.visible,"street target")
  await tap(b.badge.get_global_rect().get_center())
 await press("Забрать" if id=="courier" else "Пройти на пост" if id=="guard" else "Начать смену")
 check(b.contract.get("id")==id,"started "+id)
 if id=="guard":check(preload("res://tests/guard_context_fixture.gd").checked_in(b.screen.content),"physical guard check-in fixture")

func capture(name):
 if not Proof.directory().is_empty():await Proof.frame(self,"jobs-"+name);return
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/jobs-"+name+".png")

func _run():
 for n in Depot.COUNT:
  var s=Depot.build(n)
  check(Depot.valid_saved(s,n),"level valid")
  var path=Depot.solution(s)
  check(not path.is_empty(),"solvable %d"%n)
  for dir in path:Depot.step(s,dir)
  check(Depot.done(s),"reachable %d"%n)
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true)
 b=g.work_board
 for id in C.HIRING:
  var p=b.nearest(id,g.player.position)
  print(id,"  ",p.get("label","NULL")," / ",p.get("id","NULL"))
  check(not p.is_empty(),"vacancy "+id)
 await start("loader")
 await capture("loader")
 var s=b.contract.shift
 var path=Depot.solution(s)
 var cash=g.money
 await press(["←","↑","→","↓"][path[0]])
 check(s.steps==1,"one tap one move")
 await press("Отменить ход")
 check(s.steps==0,"undo")
 await press("Заново")
 s=b.contract.shift
 for dir in path:await press(["←","↑","→","↓"][dir])
 check(g.money==cash+42 and b.contract.is_empty(),"paid warehouse once after restart")
 b.move_box(3)
 check(g.money==cash+42,"no duplicate")
 check(b.records[0][2]==3 and b.last_level()==1,"optimal par records")
 await press("На улицу")
 touch=false
 await start("clerk")
 await capture("shop")
 cash=g.money
 s=b.contract.shift
 var ticks=0
 while not b.contract.is_empty() and ticks<104:
  ticks+=1
  var shop=b.screen.scene
  if s.phase=="failed":break
  while shop.travel>0:await process_frame
  if s.phase=="stock" or s.phase=="scan":
   var found=false
   var need=M.needs(s,s.active)
   if s.phase=="stock":
    if s.area=="dock":
     var o=M.shipment(s.ledger,s.sku)
     if o.is_empty():await press("Заказ $")
     elif o.eta>0:await press("Ждать")
     else:
      for h in shop.targets:
       if h[1]=="receive" and h[2]==o.id:
        await tap(shop.get_global_transform()*h[0]);break
     continue
    if need<0:
     await press("К кассе");continue
    if s.mood[s.active]<=3 and s.active not in s.held:
     await press("Купон");continue
   for h in shop.targets:
    for other in shop.targets:
     if h!=other:check(h[0].distance_to(other[0])>=49,"no overlapping tap centers")
   for hotspot in shop.targets:
    var i=hotspot[2]
    var pos=shop.get_global_transform()*hotspot[0]
    check(shop.get_global_rect().has_point(pos),"projected hit target on screen "+str(pos))
    if hotspot[1]=="scan" or (hotspot[1]=="take" and s.hand<0 and i==need) or (hotspot[1]=="shelf" and s.hand==i):
     await tap(pos);found=true;break
   check(found,"interactable products")
   if not found:break
  elif s.phase=="cash":
   var diff=s.cash-s.total-s.change
   if s.card[s.active]:await press("Принять карту")
   elif diff==0:await press("Отдать")
   else:
    for coin in [10,5,2,1]:
     if coin<=diff:
      await press("+$"+str(coin));break
 check(s.served>=4 and g.money==cash+90-M.deduction(s),"shift delivered, one wage")
 print("shop ticks ",ticks," / ",s)
 if not b.contract.is_empty():quit(1);return
 await press("На улицу")
 touch=true
 await start("courier")
 cash=g.money
 s=b.contract.shift
 b.post(0)
 check(not s.orders[0].delivered,"remote handoff blocked")
 b.choose(1)
 await walk_fixture(b.resolve(b.destination()))
 await tap(b.badge.get_global_rect().get_center())
 b.post(0)
 check(not s.orders[0].delivered,"wrong parcel refused")
 await press("Передать: "+C.CARGO[s.orders[1].cargo])
 check(s.orders[1].delivered and s.target==0 and g.money==cash,"reverse order paid only at end")
 b.leave()
 var store=Save.new()
 var slot="user://jobs-test.dat"
 check(store.save_game(g,slot)==OK,"v4 save")
 check(store.load_game(g,slot)==OK,"v4 reload")
 g.resume();await process_frame
 check(b.records[0][2]==3 and b.last_level()==1,"restored records")
 check(b.contract.get("id")=="courier" and b.contract.shift.orders[1].delivered,"retained delivered order")
 await walk_fixture(b.resolve(b.destination()))
 g.elapsed=b.contract.shift.orders[0].deadline+2
 await tap(b.badge.get_global_rect().get_center())
 await press("Передать:")
 check(g.money==cash+59 and b.contract.is_empty(),"late charge, no duplicate first delivery")
 await press("На улицу")
 await start("loader")
 cash=g.money
 await press("К смене")
 await press("Бросить")
 await press("Вернуть заказ")
 check(g.money==cash and b.contract.is_empty() and g.mode=="playing","cancel no payout")
 await start("loader")
 var backup=b.snapshot()
 b.interrupt_shift("арест")
 b.interrupt_shift("арест")
 check(g.money==cash and b.contract.is_empty(),"arrest / no payment")
 backup.active.address[2]=Vector2.ZERO
 b.restore(backup)
 check(b.contract.is_empty() and g.money==cash,"same ID changed address rejected")
 root.size=Vector2i(1200,540);await process_frame
 await start("clerk")
 var shop=b.screen.scene
 var restock=0
 var before=g.money
 var before_store=b.contract.shift.ledger.budget
 for hit in shop.targets:
  if hit[1]=="take" and b.contract.shift.stock[hit[2]]<3:
   restock=hit[2];await tap(shop.get_global_transform()*hit[0]);break
 if b.contract.shift.area=="dock":
  while shop.travel>0:await process_frame
  await press("Экспресс")
  for hit in shop.targets:
   if hit[1]=="receive":
    await tap(shop.get_global_transform()*hit[0]);break
  while shop.travel>0:await process_frame
  check(b.contract.shift.ledger.budget<before_store and g.money==before,"store funded from store only")
  for hit in shop.targets:
   if hit[1]=="take" and hit[2]==restock:
    await tap(shop.get_global_transform()*hit[0]);break
 check(b.contract.shift.hand>=0,"touch picks 3D goods")
 b.interrupt_shift("гибель")
 print("Jobs ",checks," checks, ",failures," failures.")
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
