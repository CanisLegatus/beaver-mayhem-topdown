extends "res://tests/jobs_teststore.gd"
const P=preload("res://scripts/jobs/resume_policy.gd")
const PLAN=2521

func show_at_seed(seed_value:int):
 var site=b.nearest("clerk",g.player.position)
 await walk_fixture(site)
 # Pick a real campaign serial mapping to this repeatable stock/demand mix.
 for sequence in range(b.serial+1,b.serial+100000):
  if posmod(hash([g.world_seed,site.id,"clerk",sequence]),10000)==seed_value:
   b.serial=sequence-1;break
 b.open();await process_frame
 await press(C.title("clerk"))
 await press("Начать смену")
 check(b.contract.variant==seed_value,"live shift seed")

func populate(s):
 for k in 6:
  var missing=M.needs(s,s.active)
  if missing<0:return
  if s.reserve[missing]==0:
   check(false,"fixture lacked inventory for regular basket")
   return
  await projected("take",missing)
  await projected("shelf",missing)

func selected(s,j):
 for el in b.screen.content.get_children():
  if el is Button and el.text.contains(M.who(s,j)+" ·"):
   await tap(el.get_global_rect().get_center());return
 check(false,"missing queued customer")

func checkout(s,fail=false):
 await press("К кассе")
 while s.phase=="scan":
  await projected("scan",s.belt.size()-1 if s.ledger.scanner else s.scanned.size())
 if M.payment_card(s):
  check(not fail,"cash fixture only")
  await press("Принять карту")
 elif fail:
  await press("Отдать");await press("Отдать")
 else:
  for i in [3,2,1,0]:
   while s.cash-s.total-s.change>=M.COINS[i]:await press("+$"+str(M.COINS[i]))
  await press("Отдать")

func _run():
 input_setup()
 g=Game.new();root.add_child(g);await process_frame
 if g.level.model.generation!=8:g.start_level(42,8)
 g.resume();g.sound.muted=true;g.set_immortal(true);b=g.work_board
 await show_at_seed(PLAN)
 var s=b.contract.shift
 var original=g.money
 var d=s.ledger
 check(s.orders[1]==[2,2,2] and s.orders.all(func(row):return 2 in row),"demand jam fixture")
 await press("Оснащение");await press("Стеллаж");await press("Назад в зал")
 await selected(s,1);await populate(s);await checkout(s)
 await press("Оснащение");await press("Сканер");await press("Назад в зал")
 check(d.budget==42 and d.stock[2]+d.reserve[2]==0 and M.spending(d)==[99,0,0],"the hard lock from real purchases")
 check(L.valid(d) and L.order_error(d,2)!="" and M.recovery_item(s)==1,"protected reserve blocks normal stock")
 check(label_shown("разовой продажи"),"visible solution if stockroom but no shelf")
 await projected("take",1);await projected("shelf",1)
 await press("Сосед")
 await projected("scan",0)
 check(s.phase=="cash" and M.visitor(s),"relief is genuine checkout")
 var store=Save.new()
 var slot="user://jobs-retail-recovery.dat"
 b.leave()
 check(store.save_game(g,slot)==OK and store.load_game(g,slot)==OK,"save in relief checkout")
 g.resume();await process_frame;b.open();await process_frame
 s=b.contract.shift;d=s.ledger
 check(s.phase=="cash" and M.visitor(s) and d.budget==42,"resume before payment")
 await press("Принять карту")
 check(d.budget==50 and not M.visitor(s) and s.served==1 and s.walkin_sales==1 and g.money==original,"store money only")
 check(M.recovery_item(s)==-1 and s.phase=="stock","back to ordering, no unnecessary second relief")
 await press("Заказ")
 await projected("sku",2)
 check(label_shown("до конца"),"visible net demand")
 await press("Заказ $")
 check(d.budget==23 and d.orders.size()==1 and M.recovery_item(s)==-1,"normal order and no relief while in transit")
 await press("Ждать");await press("Ждать")
 await projected("receive",d.orders[0].id)
 check(d.reserve[2]==3 and d.orders.is_empty() and !find_button(g.view.panel,"Сосед"),"supplier accepted and stage restored")
 root.size=Vector2i(1200,540);touch=false;await process_frame
 # Choose a second genuine demand pattern with three cash buyers that can
 # all be stocked. The first fixture mostly uses cards.
 var fail_seed=-1
 for n in 10000:
  var seed_shift=M.create(n,false,d)
  var cash_buyers=0
  for j in 6:
   if not seed_shift.card[j] and range(3).all(func(i):return seed_shift.orders[j].count(i)<=d.stock[i]+d.reserve[i]):cash_buyers+=1
  if cash_buyers>=3:
   fail_seed=n;break
 check(fail_seed>=0,"multiple cash buyers fit inventory")
 await press("К смене");await press("Бросить");await press("Вернуть заказ")
 await show_at_seed(fail_seed)
 s=b.contract.shift;d=s.ledger
 for attempt in 6:
  if s.phase in ["failed","done"]:break
  var wants_cash=s.queue.filter(func(j):return not s.card[j] and range(3).all(func(i):return s.orders[j].count(i)<=d.stock[i]+d.reserve[i]))
  var j=wants_cash[0] if not wants_cash.is_empty() else s.active
  if j!=s.active:await selected(s,j)
  await populate(s)
  await checkout(s,not wants_cash.is_empty())
 check(s.phase=="failed" and s.lost.size()>=3,"three lost = genuine failed shift")
 check(g.money==original and not b.completed.has("clerk"),"no salary for failure")
 var saved_cash=d.budget
 var ret=s.orders.duplicate(true)
 await press("Заново")
 check(b.contract.shift.orders==ret and b.contract.shift.ledger.budget==saved_cash,"restart retains store and exact demand")
 b.sell("pay",0)
 check(g.money==original and !b.completed.has("clerk"),"pay command cannot bypass completion")
 await press("К смене");await press("Бросить");await press("Вернуть заказ")
 check(g.money==original,"abandon no salary")
 await start("clerk")
 s=b.contract.shift
 check(s.orders!=ret and s.ledger.budget==saved_cash,"new hire churns demand but preserves store")
 print("Store relief ",checks," checks, ",failures," failures. Projected: ",events,", minimum control: ",min_size)
 g.queue_free();await process_frame;await process_frame;quit(1 if failures>0 else 0)

func input_setup():
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(960,540)
