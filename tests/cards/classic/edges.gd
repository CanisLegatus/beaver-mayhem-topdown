extends SceneTree
const P=preload("res://scripts/cards/classic/provider.gd")
const Session=preload("res://scripts/cards/shared/session.gd")
var checks=0;var bad=0
func ck(flag:bool,what:String):
	checks+=1
	if not flag:bad+=1;printerr("FAIL "+what)
func has(s,src,dst,n):
	for a in P.legal_actions(s):
		if a.from==src and a.to==dst and a.count==n:return true
	return false
func blank(game,variant):
	var s=P.new_game(game,variant,7)
	for z in s.zones:s.zones[z]=[]
	for z in s.hidden:s.hidden[z]=0
	s.status="playing"
	return s
func _initialize():
	for info in P.games():
		for v in info.variants:
			var session=Session.new();var opt={"mode":"daily","date":"2026-12-29"}
			ck(session.start(info.id,v.id,3,opt,42,P),"session start")
			var daily=Session.new();daily.start(info.id,v.id,111,opt,42,P)
			ck(daily.data.state==session.data.state,"fixed UTC day")
			var initial=session.data.state;var a=P.suggest(initial);var saved=bytes_to_var(var_to_bytes(session.snapshot()))
			if not a.is_empty():
				ck(session.apply_human(a),"real shared human action")
				var m=Session.new();ck(m.restore(bytes_to_var(var_to_bytes(session.snapshot())),P),"restore checkpoint")
				ck(m.observe(0)==session.observe(0) and m.data.state==session.data.state,"same pending position")
				ck(m.undo() and m.data.state==initial,"undo to exact opening")
			var again=Session.new();ck(again.restore(saved,P),"restore before action")
			ck(P.new_game(info.id,v.id,11,{"mode":"solvable"})==P.new_game(info.id,v.id,11,{"mode":"replay","original_mode":"solvable"}),"numbered solvable replay")
			var visible=P.view(initial)
			ck(not visible.has("certificate") and not visible.has("seed"),"no hidden solution in observation")
			for z in visible.zones:
				for i in z.face_down:ck(z.cards[i]==-1 and z.display_cards[i]==-1,"no leaking backs")
			if not a.is_empty():
				var fake=a.duplicate();fake.count=999
				ck(not P.apply_action(initial,fake).ok and initial==saved.state,"rejected inconsistent action")
			var malformed=initial.duplicate(true);malformed.zones.t0.append(malformed.zones.t1[0]);ck(not P.validate(malformed),"duplicate")
	var s=blank("klondike","draw3");s.zones.stock=[0,1,2,3,4];s.hidden.stock=5
	var a=P.legal_actions(s)[0];var out=P.apply_action(s,a).state
	ck(out.zones.stock==[0,1] and out.zones.waste==[4,3,2],"stock packet order")
	out=P.apply_action(out,P.legal_actions(out)[0]).state
	ck(out.zones.waste==[4,3,2,1,0],"partial packet")
	out=P.apply_action(out,P.legal_actions(out)[0]).state
	ck(out.zones.stock==s.zones.stock and out.zones.waste.is_empty(),"no shuffle on recycle")
	s=blank("yukon","classic");s.zones.t0=[20,2,49];s.zones.t1=[34];s.zones.t2=[43]
	ck(has(s,"t0","t1",3),"Yukon broken tail")
	ck(not has(s,"t0","t2",3),"Yukon wrong color and rank")
	s=blank("klondike","draw1");s.zones.t0=[20,2,49];s.zones.t1=[34];ck(not has(s,"t0","t1",3),"Klondike rejects broken tail")
	s=blank("freecell","classic")
	for i in 8:s.zones["t"+str(i)]=[12]
	s.zones.t0=[20,6,44];s.zones.t1=[34]
	for i in 3:s.zones["c"+str(i)]=[12]
	ck(not has(s,"t0","t1",3),"supermove cap with one cell")
	s.zones.t2=[];ck(has(s,"t0","t1",3),"empty auxiliary doubles limit")
	ck(not has(s,"t0","t2",3),"exclude empty destination")
	s=blank("spider","4suit");s.zones.t0=[20,6];s.zones.t1=[34];s.zones.t2=[7,6]
	ck(not has(s,"t0","t1",2) and has(s,"t2","t1",2),"Spider mixed vs same suit")
	s.zones.stock=range(10);s.hidden.stock=10;ck(not has(s,"stock","tableau",10),"no deal with space")
	s=blank("spider","4suit");s.zones.t0=[24,12,11,10,9,8,7,6,5,4,3,2,1];s.hidden.t0=1;s.zones.t1=[0]
	var r=P.apply_action(s,{"id":"move:t1:t0:1:0"});ck(r.ok and r.state.zones.f0.size()==13 and r.state.hidden.t0==0 and r.state.zones.t0==[24],"collect + reveal")
	s=blank("klondike","draw1");s.zones.t0=[25];s.zones.t1=[12]
	ck(P.deadlock(s,64)=="deadlock","equivalent empty moves do not mean progress")
	s=blank("freecell","classic")
	for i in 4:
		s.zones["f"+str(i)]=range(i*13,i*13+12);s.zones["t"+str(i)]=[i*13+12]
	s.score=48
	var finish=P.auto_complete(s);ck(finish.size()==4,"only certified winning auto-finish")
	for x in finish:s=P.apply_action(s,x).state
	ck(s.status=="won" and P.validate(s),"finished valid all 52")
	print("edge/session: ",checks-bad,"/",checks);quit(1 if bad else 0)

