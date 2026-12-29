extends SceneTree
const Layout=preload("res://scripts/cards/spatial/layout_3d.gd")
const Registry=preload("res://scripts/cards/shared/registry.gd")
var checks:=0
var bad:=0
func overlap(a:Dictionary,b:Dictionary)->bool:
	var pa:=Vector2(a.position.x,a.position.z)
	var pb:=Vector2(b.position.x,b.position.z)
	var ax:=Vector2(cos(a.rotation_y),-sin(a.rotation_y))
	var az:=Vector2(-ax.y,ax.x)
	var bx:=Vector2(cos(b.rotation_y),-sin(b.rotation_y))
	var bz:=Vector2(-bx.y,bx.x)
	for axis:Vector2 in [ax,az,bx,bz]:
		var projection:=absf((pb-pa).dot(axis))
		var radius_a:=float(a.width)*.5*(absf(ax.dot(axis))+1.4*absf(az.dot(axis)))
		var radius_b:=float(b.width)*.5*(absf(bx.dot(axis))+1.4*absf(bz.dot(axis)))
		if projection>=radius_a+radius_b-.00005:return false
	return true
func test(v:Dictionary,e:Vector2):
	var o=Layout.compose(v,e)
	for i in o.cards.size():
		var a:Dictionary=o.cards[i]
		for j in range(i):
			var b:Dictionary=o.cards[j]
			var vertical:=absf(a.position.y-b.position.y)
			var thickness:float=(float(a.width)+float(b.width))*.0025
			if vertical>=thickness+.00001:continue
			checks+=1
			if overlap(a,b):
				bad+=1
				if bad<20:printerr("%s %s %s/%s %s/%s"%( [v.game,e,a.zone,b.zone,a.key,b.key]))
func _initialize():
	for info in Registry.descriptors():
		var p=Registry.provider_for(info.id)
		for variant in info.variants:
			var s=p.new_game(info.id,variant.id,17,{})
			for i in 12:
				for e in [Vector2(1.02,.58),Vector2(.45,.36)]:test(p.view(s,0),e)
				var a=p.legal_actions(s,int(s.turn))
				if a.is_empty():break
				var next=p.apply_action(s,a[i%a.size()])
				if not next.ok:break
				s=next.state
	print("layers: ",checks-bad,"/",checks)
	quit(1 if bad else 0)
