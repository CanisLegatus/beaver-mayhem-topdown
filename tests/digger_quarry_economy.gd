extends SceneTree
const Shift=preload("res://scripts/jobs/mining/shift.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Terrain=preload("res://scripts/jobs/mining/voxel_quarry.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL QUARRY: ",what)
func _test()->void:
 var run:=Shift.new();run.setup(24681)
 check(run.state.phase=="waiting" and run.watch.seconds==0.,"active clock awaits real lease")
 run.advance(260.,false)
 check(run.watch.seconds==0. and run.stock.satiety==70. and not run.take_can() and run.sell()==0,"no hidden preshift work")
 var paid_account:=[24]
 var real_balance:=func()->int:return paid_account[0]
 var real_change:=func(delta:int)->bool:
  if paid_account[0]+delta<0:return false
  paid_account[0]+=delta;return true
 var campaign:=Shift.new();campaign.setup(24,real_balance,real_change)
 check(not campaign.begin() and paid_account[0]==24,"insufficient real wallet cannot check in")
 paid_account[0]=100
 check(campaign.begin() and paid_account[0]==64 and not campaign.begin() and paid_account[0]==64,"exactly one campaign debit")
 check(run.begin() and not run.begin() and run.net()==-Shift.RENT,"paid practice shift is also risk-bearing")
 var t:=Terrain.new();root.add_child(t);t.setup(24681)
 check(float(Terrain.SHIFT_CELLS-1)*pow(Terrain.CELL,3.)<100. and float(Terrain.SHIFT_CELLS)*pow(Terrain.CELL,3.)>=100.,"100m³ lease cap at half-cell accounting")
 check(t.deposits.size()>=5 and t.deposits.size()<=8 and t.ore_initial>=95 and t.ore_initial<=1200,"bounded random ore plan")
 var deposit:Dictionary=t.deposits[0];var top:Vector3=deposit.seed_at+Vector3(0.,2.8,4.)
 var good:=t.radar_scan(top,Vector3.FORWARD)
 check(not good.is_empty() and not good.has("position") and not good.has("cell") and t.radar_scan(top,Vector3.BACK).is_empty(),"front cone not an exact wallhack")
 var old_ore:=t.ore.duplicate()
 t._generate_ore()
 check(old_ore==t.ore,"seed stable")
 t.seed_value+=1;t._generate_ore()
 check(old_ore!=t.ore,"another seed changes placement and quantities")
 t.seed_value-=1;t._generate_ore()
 var harvested:=false
 for c:Vector3i in deposit.cells:
  var valuable:=int(t.ore.get(c,0))
  var z:=Terrain.DIM.y-3
  for y in range(z,c.y-1,-1):
   var at:=Vector3i(c.x,y,c.z)
   if t.get_cell(at) in [0,4]:continue
   var result:=t.dig(t.center(at)+Vector3.UP*.205,Vector3.UP,Vector3(-100.,0.,0.),true,true,y>c.y)
   run.collect(result)
  if valuable>0 and not t.ore.has(c) and run.carried_ore>0:
   harvested=true;break
 check(harvested and t.ore_removed==run.carried_ore and t.ore_removed>0,"real terrain removal yields and debits ore once")
 var quantity:=run.carried_ore
 var cash:=run.balance.call() as int
 check(run.sell()==quantity*Shift.RATE and run.balance.call()==cash+quantity*Shift.RATE,"ore must be deposited to credit wallet")
 check(run.sell()==0 and run.carried_ore==0 and run.sold_ore==quantity,"repeat deposit cannot pay")
 var old_masks:=t.removed_total
 t.removed_total=Terrain.SHIFT_CELLS
 check(t.remaining_volume()<.000001 and t.dig(Vector3.ZERO,Vector3.UP,Vector3.ZERO,true,true,true).count==0,"cannot exceed paid reserve")
 t.removed_total=old_masks
 var guard:=Supply.fresh();var counts:=Supply.make_counts(run.stock)
 counts.diesel=1;counts.food=1
 check(Supply.quote(run.stock,counts,true)==36 and Supply.quote(guard,counts,true)==-1,"same courier with separate product profile")
 var delivery_cash:=int(run.balance.call())
 check(run.order(counts,true)==15 and run.balance.call()==delivery_cash-36 and run.expenses==Shift.RENT+36,"express courier checkout debits once")
 run.advance(7.01,false);check(run.watch.delivery.phase=="approach","existing courier approach begins")
 run.advance(8.00,false);check(run.watch.delivery.phase=="knock","existing courier knock arrival at 15s")
 var packed:Dictionary=run.watch.delivery.packed.duplicate()
 var before_food:=int(run.stock.food)
 var before_diesel:=int(run.stock.diesel)
 check(Supply.open_door(run.watch) and run.accept_delivery() and not run.accept_delivery(),"receipt accepts once")
 check(run.stock.diesel==before_diesel+int(packed.diesel) and run.stock.food==before_food+int(packed.food),"actual package count, no teleport before receipt")
 check(run.take_can() and not run.take_can() and run.refill() and is_equal_approx(run.tank,7.4),"physical can award is a single 5 L refill")
 check(run.burn(.47) and is_equal_approx(run.tank,6.93),"paid diesel gets consumed")
 check(run.feed() and run.stock.satiety>=90.,"uses same feeding and satiety as guard")
 # A deliberate ignored raid takes a can; no claim of actual loss of gold.
 run.watch=Watch.create(24681)
 run.watch.raids=[[32,4,4,0,0,0,0]]
 var expected_lost:=int(run.stock.diesel)-1
 run.advance(40.2,false)
 check(run.stolen==1 and run.stock.diesel==expected_lost,"one unopposed thief really removes a diesel can")
 check(not run.checkout(),"manual checkout cannot close an active shift early")
 run.advance(960.,false)
 check(run.watch.seconds==960. and run.checkout_pending() and not run.take_can() and run.sell()==0,"16-minute bell stops work without marking checkout")
 var cash_at_checkout:=int(run.balance.call())
 check(run.checkout() and not run.checkout() and run.state.phase=="finished" and run.balance.call()==cash_at_checkout,"only one checkout; ore proceeds not paid again")
 check(run.net()==run.sales-run.expenses-run.stock.debt and run.net()<0,"honest loss includes lease and courier")
 print("DIGGER_QUARRY_ECONOMY %d/%d ore=%d deposits=%d sampled_payout=$%d net=$%d"%[checks-failures,checks,t.ore_initial,t.deposits.size(),run.sales,run.net()])
 quit(0 if failures==0 else 1)
