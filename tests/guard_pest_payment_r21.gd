extends SceneTree
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const P=preload("res://scripts/jobs/guard_shift_ledger.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
class GameSoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=GameSoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class JobPageContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var checks:=0;var bad:=0;var cash:=0
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL R21: ",msg)
func balance()->int:return cash
func change(delta:int)->bool:
 if cash+delta<0:return false
 cash+=delta;return true
func _initialize()->void:_test.call_deferred()
func empty_stock()->Dictionary:
 var stock:=Stock.fresh()
 for key in ["water_ml","tea","coffee","food","ammo","kettle","battery"]:stock[key]=0
 return stock
func _test()->void:
 var h:=Watch.create_shift(0,23);var n:Dictionary=h.night
 n.raccoons=R.seed_state(int(n.seed),8,2.);n.raccoons.bill_count=8;n.raccoons.bill_settled=false
 var stock:=Stock.fresh();var before:=stock.duplicate();cash=40
 var result:=Stock.settle_pest(n,stock,balance,change)
 ck(result.fee==16 and cash==24 and stock==before,"full payment preserves supplies and charges $2 each")
 ck(Stock.settle_pest(n,stock,balance,change).is_empty() and cash==24,"idempotent charge")
 n.raccoons.bill_settled=false;n.raccoons.bill_count=8;stock=empty_stock();stock.tea=1;stock.coffee=1;cash=3
 result=Stock.settle_pest(n,stock,balance,change)
 ck(cash==0 and result.credit==5 and result.debt==8 and stock.pest_debt==8 and stock.tea==0 and stock.coffee==0,"default drains cash and all supplies; remainder saved")
 ck(Stock.restore(stock).pest_debt==8,"debt survives save/restore")
 ck(P.receipt(n).contains("P.E.S.T.") and P.valid(n),"itemized payroll remains valid")
 n.raccoons.bill_settled=false;n.raccoons.bill_count=25;stock=Stock.fresh();cash=0
 stock.tea=10;stock.coffee=5;stock.food=5;stock.ammo=20
 result=Stock.settle_pest(n,stock,balance,change)
 ck(result.fee==50 and result.credit==50 and result.debt==0 and [stock.tea,stock.coffee,stock.food,stock.ammo,stock.water_ml,stock.kettle]==[0,0,0,0,0,0],"maximum swarm costs $50; confiscation covers every actual resource")
 n.raccoons.bill_count=0;n.raccoons.bill_settled=false;n.raccoons.service_failed=true;stock=Stock.fresh();before=stock.duplicate();cash=30
 ck(Stock.settle_pest(n,stock,balance,change).is_empty() and cash==30 and stock==before,"failed or absent service never bills")
 # Actual scene, real animal retreat, real booth and real wallet callbacks.
 h=Watch.create_shift(0,23);n=h.night;n.raids=[];n.radio={};n.chatter=[];n.raccoons=R.seed_state(int(n.seed),8,2.)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=empty_stock();t.supply_stock.tea=1;t.supply_stock.coffee=1;cash=3;t.durak_wallet.assign([balance,change]);t.setup(h,func(_action):pass,false);t.set_process(false);await process_frame
 ck(Context.checked_in(t),"real paid guard entry");t.sound.set_focused(true)
 var c=t.raccoons;var p=t.cozy.portals
 t.head_look.walk.body.position=Vector3(1.,0.,-1.6)
 c.state.phase="active";c.state.last=40.;n.seconds=40.;c.state.service_due=40.125
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(float(a.side)*2.,.04,-7.0-float(a.id%4)*.3);a.next=1000.
 var inside_seen:=false;var walking_seen:=false;var paid_seen:=false
 var max_step:=0.;var prev:=Vector3.ZERO;var seen:=false
 for i in range(1,1500):
  n.seconds=40.+i*.125;c.advance(.125)
  if c.state.has("bill_path"):
   var body:Node3D=c.team.cast[2].body
   if body.visible:
    if seen:max_step=maxf(max_step,body.position.distance_to(prev))
    seen=true;prev=body.position
    inside_seen=inside_seen or body.position.z> -4.40
    walking_seen=walking_seen or c.state.bill_stage=="approach"
   if c.state.get("bill_settled",false):paid_seen=true
   if c.state.bill_stage=="returned":break
  if i%2==0:await process_frame
 ck(c.state.phase=="done" and c.state.bill_count==8,"real successful service records exact eight cleared animals")
 ck(walking_seen and inside_seen and paid_seen,"visible collector walked indoors before paying")
 ck(cash==0 and t.supply_stock.pest_debt==8 and t.supply_stock.tea==0 and t.supply_stock.coffee==0,"live payment mutates wallet and real stock")
 ck(c.state.bill_stage=="returned" and not c.team.cast[2].body.visible,"collector physically returned to van")
 ck(max_step<.45,"collector motion continuous")
 ck(R.valid(bytes_to_var(var_to_bytes(c.state))),"billing path and transaction survive state validation")
 ck(c.pressure_audio_count>0 and c.team.audio_by_type.get("foley",0)>0,"recorded receipt and footsteps scheduled")
 print("R21 PEST PAYMENT ",checks-bad,"/",checks," stage=",c.state.get("bill_stage")," bill=",c.state.get("bill_result")," max_step=",max_step)
 t.sound.set_focused(false)
 for player in c.pressure_voices:player.stop()
 for player in c.voices:player.stop()
 for player in c.team.players:player.stop()
 host.queue_free()
 for i in 4:OS.delay_msec(30);await process_frame
 quit(int(bad>0))
