extends SceneTree
const Layout=preload("res://scripts/cards/spatial/layout_3d.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
var checks:=0
var bad:=0
func ck(ok:bool,what:String):
	checks+=1
	if not ok:
		bad+=1
		if bad<20:printerr(what)
func test(v:Dictionary,e:Vector2):
	var o=Layout.compose(v,e)
	var n=0
	var seen={}
	for z in v.zones:n+=z.cards.size()
	var additional:=0
	var extra_zones:=0
	for z in v.zones:
		if z.id=="trump" and v.game in ["durak","transfer_durak"]:
			additional=maxi(0,int(v.extra.stock)-z.cards.size());extra_zones=1
	ck(n+additional==o.cards.size(),"count "+str(v.game))
	ck(v.zones.size()+extra_zones==o.zones.size(),"zone count "+str(v.game))
	for c in o.cards:
		ck(not seen.has(c.key),"duplicate "+str(c.key))
		seen[c.key]=true
		var b:Vector2=Vector2(1.,1.4)*c.width*.5
		var a:float=c.rotation_y
		var x:float=absf(cos(a))*b.x+absf(sin(a))*b.y
		var z:float=absf(sin(a))*b.x+absf(cos(a))*b.y
		ck(absf(c.position.x)+x<=e.x*.5+.0001 and absf(c.position.z)+z<=e.y*.5+.0001,"spill "+str(v.game)+" "+str(e)+" "+str(c))
		ck(c.position.y>0 and (not c.down or (c.display==-1 and c.id==-1)),"concealment")
	for p in v.zones:
		for i in p.cards.size():
			var id:int=p.cards[i]
			if id<0 or i in p.get("face_down",[]):continue
			var key:="c%d"%id
			ck(seen.has(key),"missing visible "+key)
			var matches:Array=o.cards.filter(func(c):return c.key==key)
			if not matches.is_empty():ck(matches[0].display==p.get("display_cards",p.cards)[i] and matches[0].zone==p.id,"wrong visible face")
	for z in o.zones:
		var b:Vector2=z.size*.5;var yaw:float=z.rotation_y
		var bx:float=absf(cos(yaw))*b.x+absf(sin(yaw))*b.y
		var bz:float=absf(sin(yaw))*b.x+absf(cos(yaw))*b.y
		ck(absf(z.position.x)+bx<=e.x*.5+.0001 and absf(z.position.z)+bz<=e.y*.5+.0001,"zone spill "+str(v.game))
func _initialize():
	var ds=Registry.descriptors()
	ck(ds.size()==17,"expected 17, got "+str(ds.size()))
	for d in ds:
		var p=Registry.provider_for(d.id)
		for variant in d.variants:
			var s=p.new_game(d.id,variant.id,17,{})
			ck(not s.is_empty(),"game creation "+str(d.id))
			if s.is_empty():continue
			for i in 12:
				var v=p.view(s,0)
				for e in [Vector2(.6,.4),Vector2(.9,.6),Vector2(1.40,.75),Vector2(.45,.75),Vector2(1.02,.58),Vector2(.45,.36)]:test(v,e)
				var a=p.legal_actions(s,int(s.turn))
				if a.is_empty():break
				var step=p.apply_action(s,a[i%a.size()])
				if not step.ok:break
				s=step.state
	print("layout ",checks-bad,"/",checks)
	quit(1 if bad else 0)
