extends SceneTree
const P=preload("res://scripts/cards/extra/provider.gd")
const D=preload("res://scripts/cards/shared/deck.gd")
var checks=0
var failures=0
func ck(condition,what):
	checks+=1
	if not condition:failures+=1;printerr("FAIL: ",what)
func has_id(s,key):return P.legal_actions(s).any(func(a):return a.id==key)
func empty(g):
	var s=P.new_game(g,"classic",42)
	for k in s.z:s.z[k]=[]
	for k in s.h:s.h[k]=0
	return s
func _initialize():
	var s=empty("pyramid");s.z.t0=[12];s.z.t1=[6];s.z.t2=[5]
	ck(not has_id(s,"take/t0/out/1"),"covered king")
	ck(has_id(s,"pair/t2/t1/1") and has_id(s,"pair/t1/t2/1"),"pair in either order")
	s=P.apply_action(s,{"id":"pair/t1/t2/1"}).state
	ck(has_id(s,"take/t0/out/1"),"uncovered king")
	s=P.apply_action(s,{"id":"take/t0/out/1"}).state;ck(s.status=="won","pyramid table victory")
	s=empty("tripeaks");s.z.waste=[0];s.z.t27=[12];s.z.t17=[11];s.z.t26=[10]
	ck(has_id(s,"take/t27/waste/1"),"tripeaks wrap")
	ck(not has_id(s,"take/t17/waste/1"),"tripeaks blocked")
	s=empty("golf");s.z.waste=[12];s.z.t0=[11];s.z.stock=[10]
	ck(not has_id(s,"take/t0/waste/1"),"strict golf king")
	s=P.apply_action(s,{"id":"draw/stock/waste/1"}).state
	ck(s.status=="playing" and has_id(s,"take/t0/waste/1"),"empty stock not instant loss")
	s=empty("scorpion");s.z.t0=[5,9];s.z.t1=[6];s.z.t2=[19]
	ck(has_id(s,"move/t0/t1/2") and not has_id(s,"move/t0/t2/2"),"irregular tail moves only in suit")
	ck(not has_id(s,"move/t0/t3/2"),"non-king to space")
	s.h.t0=1
	ck(not has_id(s,"move/t0/t1/2"),"covered source")
	s=empty("forty_thieves");s.z.t0=[5,4];s.z.t1=[6]
	ck(not has_id(s,"move/t0/t1/2"),"no sequenced group")
	s.z.waste=[52];ck(has_id(s,"move/waste/f7/1"),"second copy ace can start foundation")
	s=empty("canfield");s.base=5;s.z.f0=[4];s.z.t0=[25];s.z.t1=[0];s.z.t2=[5];s.z.t3=[18];s.z.reserve=[20]
	ck(has_id(s,"move/t0/t1/1"),"canfield wrap and alternate")
	ck(not has_id(s,"move/t1/f1/1"),"non-ace initial foundation")
	s=P.apply_action(s,{"id":"move/t0/t1/1"}).state
	ck(s.z.t0==[20] and s.z.reserve.is_empty(),"forced reserve refill")
	var rng=RandomNumberGenerator.new();rng.seed=234
	for d in P.games():
		for n in 10:
			var number=D.daily_seed(d.id,"classic","2026-12-%02d"%(n+1))
			s=P.new_game(d.id,"classic",number,{"mode":"daily"})
			ck(P.new_game(d.id,"classic",number,{"mode":"replay"}).z==s.z,"daily reproducible")
			var seen={}
			for i in 45:
				ck(P.validate(s),"valid state "+d.id)
				var v=P.view(s);ck(not v.has("proof") and not v.has("z"),"projection only")
				var acts=v.actions.filter(func(a):return a.type!="undo")
				if acts.is_empty():break
				var a=acts[rng.randi_range(0,acts.size()-1)]
				var fake=a.duplicate();fake.card=999
				ck(not P.apply_action(s,fake).ok,"forged card rejected")
				var next=P.apply_action(s,a);ck(next.ok,"visible action works")
				if not next.ok:break
				var b=P.apply_action(next.state,{"id":"undo///0"})
				if not (b.ok and b.state==s) and failures==0:
					for k in s:
						if b.state[k]!=s[k]:print("DIFF ",k," ",s[k]," ",b.state[k])
					print("STEPS ",i, " json equivalent ",JSON.stringify(JSON.parse_string(JSON.stringify(b.state)))==JSON.stringify(JSON.parse_string(JSON.stringify(s))))
				ck(b.ok and b.state==s,"undo exact "+d.id)
				s=next.state
				if i%10==0:s=JSON.parse_string(JSON.stringify(s))
			var bad=s.duplicate(true);bad.z.erase("stock")
			ck(not P.validate(bad),"missing zone rejected")
	print("edge/fuzz checks: ",checks," failures: ",failures)
	quit(1 if failures>0 else 0)

