extends SceneTree
const Lab=preload("res://scripts/jobs/maritime/lab.gd")
const Tap=preload("res://tests/field_hud_tap.gd")
const Ledger=preload("res://scripts/jobs/port_hub/economy.gd")
var checks:=0
var failed:=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:printerr("FAIL ",msg);failed+=1
func _test()->void:
 var ledger:=Ledger.new()
 var data:Dictionary=ledger.depart()
 data.campaign_berth=Vector2(103200.,-1360.)
 data.campaign_terminal=Vector2(103200.,-914.)
 var ship:=Lab.new();root.add_child(ship);ship.set_voyage(data);ship.begin(null,null)
 ship.set_physics_process(false)
 check(ship.actual_port,"native voyage loads actual port pier and terminal resources")
 check(ship.voyage.campaign_berth.is_equal_approx(Vector2(103200.,-1360.)),"world atlas berth preserved independently of local EN")
 check(not ship.voyage.touches_dock(ship.voyage.berth) and ship.voyage.touches_dock(Vector2(5.5,0.)),"safe start clearance and active actual pier collision")
 var result:Dictionary={}
 ship.voyage_returned.connect(func(payload:Dictionary):
  result.merge(payload,true))
 var v=ship.voyage
 # Geographical route is tested in maritime_navigation; this test begins on
 # navigable fishing grounds and uses the real fish/winch, sorted catch and
 # return signal, then the production market ledger.
 ship.helm=true;ship.perform_action()
 check(not v.docked and not ship.mooring.visible,"cast off cannot immediately re-moor")
 v.p=Vector2(.0,290.);v.speed=0.
 ship._physics_process(.05)
 check(ship.berth_cleared,"actual physics registers departure beyond berth")
 check(v.start_line(),"real fishing grounds accept deployed gear")
 for i in 145:v.advance(.05)
 check(not v.pending.is_empty(),"real habitat and timing generates catch")
 for id in v.pending.keys():v.sort_catch(id,true)
 v.p=Vector2(1.,4.);v.throttle=0.;v.speed=0.;ship.helm=true;ship._ui()
 await process_frame
 check(ship.mooring.visible,"dedicated mooring button available after returning")
 await Tap.tap(ship.mooring)
 check(result.get("voyage_id",-1)==data.voyage_id and float(result.get("catch_kg",0.))>0. and v.docked,"live mooring emits exact voyage identity and species weight")
 if result.is_empty():ship.queue_free();await process_frame;quit(1);return
 var wallet:=ledger.wallet
 check(ledger.return_voyage(result),"real port ledger accepts voyage once")
 check(ledger.hold.fish==result.catch_kg and ledger.wallet==wallet,"unloaded weight in hold; no free cash credit")
 check(not ledger.return_voyage(result),"duplicate result rejected; no cargo duplication")
 var sold:=ledger.sell("fish",ledger.hold.fish)
 check(sold>0 and ledger.wallet==wallet+sold and ledger.hold.fish==0.,"real market transaction cash matches sold catch")
 ship.queue_free();await process_frame
 print("MARITIME_MARKET_BRIDGE ",checks-failed,"/",checks)
 quit(int(failed>0))
