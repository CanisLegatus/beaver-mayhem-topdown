extends "res://tests/guard_supply_profile_r23.gd"
# Opt-in host CPU benchmarks of the actual phone controls and production
# courier rig. No game profiler, forced canvas updates or GPU measurements.
func _sample_set(a:Array)->Array:
 a.sort()
 var n:=a.size()
 return [a[ceili(.50*n)-1],a[ceili(.95*n)-1],a[ceili(.99*n)-1],a[-1]]

func _phone_state(f)->Array:
 var out:Array=[]
 for node in [f.panel,f.headline,f.status,f.price,f.speed,f.confirm,f.launcher,f.return_button,f.action,f.claim_button,f.rear,f.inspect_left,f.inspect_right,f.watch_courier,f.control_service,f.control_status]:
  out.append([node.visible,node.get("text"),node.get("disabled")])
 for k:String in Stock.UNITS:
  for node in [f.lines[k],f.quantity[k],f.plus[k],f.minus[k]]:
   out.append([node.visible,node.get("text"),node.get("disabled")])
 return out

func _phone(f,t,hand:Dictionary)->void:
 var idle:Array=[]
 var changing:Array=[]
 var sig:Array=[]
 var bank:=250
 t.durak_wallet.assign([func():return bank,func(_delta):return true])
 for step in 90:
  bank=(step*29)%200
  t.durak_wallet[0]=func():return bank
  f.stock.water_ml=0 if step%5==4 else 5000
  f.stock.tea=step%7
  f.stock.ammo=step%11
  f.stock.discount=step%4==0
  f.stock.debt=step%8
  f.express=step%2==0
  f.mode="claim" if step%3==2 else "phone"
  hand.delivery={} if step%3==0 else {"phase":"open" if f.mode=="claim" else "transit","asked":{"water":1,"tea":step%7,"coffee":2,"food":5,"ammo":20}}
  f.counts={"water":step%2,"tea":step%8,"coffee":step%4,"food":step%5,"ammo":step%12}
  f.detail="Проверка заказа" if step%11==0 else ""
  t.view_in_motion=step%7==0
  var stamp:=Time.get_ticks_usec()
  f._layout()
  changing.append(Time.get_ticks_usec()-stamp)
  var visible_state:=_phone_state(f)
  for i in 12:
   stamp=Time.get_ticks_usec()
   f._layout()
   idle.append(Time.get_ticks_usec()-stamp)
  check(visible_state==_phone_state(f),"repeated projection keeps all screen rows and controls")
  sig.append(visible_state)
 t.view_in_motion=false
 hand.delivery={}
 print("R28_PHONE idle n=",idle.size()," us p50/p95/p99/max=",_sample_set(idle)," changing n=",changing.size()," us=",_sample_set(changing)," signature=",hash(sig))

func _courier(p)->void:
 var samples:Array=[]
 var sig:Array=[]
 var rig:Skeleton3D=p.courier_rig
 var actor=p.courier_motion
 # Same held production bag, same real plate and 18 imported rest pivots.
 p._carry_bag()
 for i in 1200:
  var turn:=float(i)*.011
  var stamp:=Time.get_ticks_usec()
  var step:=false
  match i%4:
   0:step=actor.walk(turn,.95,-1.,.35);actor.carry(p.bag,.2,.24)
   1:actor.dismount(fposmod(turn,1.));actor.carry(p.bag)
   2:actor.greet(turn,p.bag)
   3:actor.knock(turn,p.bag,p.knock_surface_world())
  samples.append(Time.get_ticks_usec()-stamp)
  if i%3==0:
   var bones:Array=[]
   for j in rig.get_bone_count():bones.append([rig.get_bone_pose_position(j),rig.get_bone_pose_rotation(j)])
   sig.append([bones,step,actor.left_below,actor.right_below,actor.knock_point,actor.metrics()])
 print("R28_COURIER poses n=",samples.size()," us p50/p95/p99/max=",_sample_set(samples)," signature=",hash(sig)," bones=",rig.get_bone_count())
 check(rig.get_bone_count()==18,"real imported production rig")

func _test()->void:
 root.size=Vector2i(640,360)
 var hand:=Watch.create_shift(0,13)
 var host:=JobPageContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var t:=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 250,func(_delta):return true])
 t.setup(hand,func(_action):pass,false);await process_frame
 _phone(t.supply,t,hand.night)
 _courier(t.supply.props)
 host.queue_free();await process_frame;await process_frame
 print("GUARD UI/COURIER R28 ",checks-failures,"/",checks)
 quit(int(failures>0))
