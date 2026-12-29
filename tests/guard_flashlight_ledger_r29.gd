extends SceneTree
const S=preload("res://scripts/jobs/guard_supply.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL flashlight ledger ",msg)
func _initialize()->void:
 var stock:=S.fresh();stock.battery=3;stock.battery_seconds=60.
 check(S.draw_flashlight(stock,59.) and stock.battery_seconds==1. and stock.battery==3,"charge only")
 check(not S.draw_flashlight(stock,1.) and stock.battery_seconds==0. and stock.battery==3,"spares untouched")
 for count in [2,1,0]:
  stock.battery_seconds=13.
  check(S.replace_battery(stock) and stock.battery==count and stock.battery_seconds==60.,"manual free space")
 check(not S.replace_battery(stock),"empty replacement")
 check(S.restore(stock)==stock,"charged installed cell survives zero spare save")
 stock.battery_seconds=0.
 check(S.restore(stock)==stock,"zero charge survives")
 var legacy:=S.restore({"schema":1,"tea":0})
 check(legacy.battery==1 and legacy.battery_seconds==60.,"old save receives defaults")
 var old:Dictionary={"water":0,"tea":1,"coffee":0,"food":0,"ammo":0}
 check(S.counts_valid(old,legacy) and S.quote(legacy,old,true)==13,"legacy order still legal")
 legacy.battery=0;legacy.battery_seconds=0.
 var order:=S.make_counts();order.battery=3
 var watch:=W.create(23)
 check(S.place(legacy,watch,order,true,func():return 500,func(_x):return true)==15,"order spares paid")
 check(S.restore_order(watch.delivery,legacy,0.)==watch.delivery,"save active battery order")
 watch.seconds=16.;S.step_delivery(watch,false);S.open_door(watch)
 var delivered:=int(watch.delivery.packed.battery)
 check(S.accept(legacy,watch) and legacy.battery==delivered and legacy.battery_seconds==0.,"delivery doesn't charge installed cell")
 print("FLASHLIGHT LEDGER R29 ",checks-bad,"/",checks)
 quit(int(bad>0))
