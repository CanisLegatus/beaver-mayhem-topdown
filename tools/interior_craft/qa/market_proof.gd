extends "res://tests/jobs_test.gd"
const L=preload("res://scripts/jobs/retail_ledger.gd")
var pay=0
var branch=""
var events=0
var min_size=Vector2(1024,1024)

func projected(action,i):
 var scene=b.screen.scene
 while scene.travel>0:await process_frame
 for node in b.screen.content.get_children():
  if node is Button:
   var rect=node.get_global_rect()
   min_size=min_size.min(rect.size)
   check(root.get_visible_rect().encloses(rect),"control within viewport: "+node.text)
 for h in scene.targets:
  if h[1]==action and h[2]==i:
   for other in scene.targets:
    if h!=other:check(h[0].distance_to(other[0])>=49,"no overlapping tap centers")
   var pos=scene.get_global_transform()*h[0]
   check(scene.get_global_rect().grow(-23).has_point(pos),"tap margin "+str(pos))
   events+=1
   await tap(pos)
   return
 check(false,"missing target "+action+" "+str(i))

func label_shown(query:String)->bool:
 for node in b.screen.content.get_children():
  if node is Label and node.text.contains(query):return true
 return false

func _run():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=false;g.set_immortal(true)
 b=g.work_board
 await start("clerk")
 check(label_shown("Сначала нажми на ящик"),"actionable first hint")
 for _idx in 6:await process_frame
 await RenderingServer.frame_post_draw
 var cap:=OS.get_cmdline_user_args()[0]
 root.get_texture().get_image().save_png(cap+"/shop-game.png")
 var scene=b.screen.scene
 var old:Transform3D=scene.cam.transform
 scene.cam.global_position=Vector3(3.83,2.25,4.0)
 scene.cam.look_at(Vector3(2.77,1.58,2.33))
 scene.world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for _idx in 3:await process_frame
 await RenderingServer.frame_post_draw
 scene.world.get_texture().get_image().save_png(cap+"/shop-register.png")
 scene.cam.transform=old
 var s=b.contract.shift
 var d=s.ledger
 branch=b.contract.site
 pay=g.money
 var second=b.nearest("clerk",g.player.position,[branch])
 check(not second.is_empty(),"second shop")
 var other=b._store(second.id,1)
 await press("Оснащение")
 await press("Стеллаж")
 check(d.rack and d.capacity==5 and d.budget==L.START_BUDGET-L.RACK_PRICE,"rack moved")
 check(not other.rack and other.budget==L.START_BUDGET,"local to this store")
 await press("Назад в зал")
 await press("Заказ")
 await projected("sku",1)
 check(label_shown("После заказа останется"),"projected balances")
 await press("Заказ $")
 check(d.serial==1 and d.orders.size()==1 and d.orders[0].eta==2,"order and lead time")
 var paid=d.budget
 var oid=d.orders[0].id
 b.sell("order",1);b.sell("receive",oid)
 check(d.serial==1 and d.budget==paid and d.orders.size()==1,"no duplicate, not early")
 await press("Заново")
 check(b.contract.shift.ledger.budget==paid and d.orders.size()==1,"restart retains spend")
 b.leave()
 var save=Save.new()
 var slot="user://jobs-retail-test.dat"
 check(save.save_game(g,slot)==OK and save.load_game(g,slot)==OK,"save reload")
 g.resume();await process_frame
 check(b.contract.get("id")=="clerk" and b.stores.has(branch),"clerk resumed")
 g.elapsed+=105.0
 b.open();await process_frame
 s=b.contract.shift;d=s.ledger
 check(d.orders[0].eta==0 and d.budget==paid and d.rack,"delivery ready after time outside")
 await press("Принять")
 var dock=b.screen.scene
 while dock.travel>0:await process_frame
 for _i in range(3):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(cap+"/shop-dock.png")
 await projected("receive",oid)
 check(d.acquired[1]==1 and d.orders.is_empty(),"physical unloading")
 b.sell("receive",oid)
 check(d.acquired[1]==1 and d.budget==paid,"no duplicate unloading")
 root.size=Vector2i(1200,540);touch=false;await process_frame
 for k in 2:
  var need=M.needs(s,s.active)
  await projected("take",need)
  await projected("shelf",need)
 check(M.needs(s,s.active)<0,"ready to pay")
 await projected("checkout",0)
 check(s.phase=="scan","physical till")
 await projected("scan",0)
 b.leave()
 check(save.save_game(g,slot)==OK and save.load_game(g,slot)==OK,"mid-sale reload")
 g.resume();await process_frame
 b.open();await process_frame
 s=b.contract.shift;d=s.ledger
 check(s.scanned==[0] and d.budget==paid and d.turnover==0,"no speculative cash")
 await projected("scan",1)
 var sales=s.total
 for i in [3,2,1,0]:
  while s.cash-s.total-s.change>=M.COINS[i]:await press("+$"+str(M.COINS[i]))
 await press("Отдать")
 check(d.turnover==sales and d.budget==paid+sales and d.sold.count(1)==2,"exact one sale")
 check(b.stores[branch].turnover==sales and g.money==pay,"no salary leakage")
 check(g.sound.stamp>5,"SFX voice events")
 await press("К смене");await press("Бросить");await press("Вернуть заказ")
 check(b.stores[branch].turnover==sales and g.money==pay,"cancel no salary and keep shop")
 await start("clerk")
 check(b.contract.shift.ledger.turnover==sales,"rehire same store")
 check(L.valid(b.stores[branch]),"stock and cash conserved")
 # A valid tight-budget shop with enough for bread but not expedition.
 var poor=L.create(2)
 check(L.upgrade(poor,"scanner") and L.order(poor,0,false),"low budget fixture")
 L.advance(poor,3)
 check(L.receive(poor,1) and L.valid(poor) and poor.budget==16,"valid low stock branch")
 b.contract.shift=M.create(2,true,poor)
 b.screen.shift()
 await press("Заказ")
 await projected("sku",1)
 check(find_button(g.view.panel,"Экспресс").disabled and label_shown("Только обычный заказ: останется $4"),"ineligible express explained")
 await press("Заказ $")
 check(poor.budget==4 and g.money==pay and poor.orders[0].sku==1,"affordable order does not use wallet")
 print("Store integration ",checks," checks, ",failures," failures. Projected: ",events,", minimum control: ",min_size)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)
