extends RefCounted
## Pure table geometry. +Z is the human's side, Y is the surface normal.
const HEIGHT:=1.4
const THICK:=0.00055
const SURFACE:=0.001

static func _add_zone(out:Dictionary,z:Dictionary,c:Vector2,w:float,yaw:float=0.0)->void:
	var size:=Vector2(w,w*HEIGHT)
	out.zones.append({"id":str(z.id),"label":str(z.get("label",z.id)),"position":Vector3(c.x,SURFACE,c.y),"size":size,"rotation_y":yaw})

static func _card(out:Dictionary,z:Dictionary,i:int,c:Vector2,w:float,yaw:float=0.0,layer:int=0)->void:
	var id:=int(z.cards[i])
	var down:bool=id<0 or i in z.get("face_down",[])
	var displays:Array=z.get("display_cards",z.cards)
	out.cards.append({"key":"h:%s:%d"%[z.id,i] if down else "c%d"%id,
		"id":-1 if down else id,"display":-1 if down else int(displays[i]),"down":down,
		"zone":str(z.id),"position":Vector3(c.x,SURFACE+THICK*(layer+1),c.y),"rotation_y":yaw,"width":w})

static func _stack(out:Dictionary,z:Dictionary,c:Vector2,w:float,allow_fan:=false)->void:
	_add_zone(out,z,c,w)
	var n:int=z.cards.size()
	var visible:=0
	if allow_fan:
		for i in range(n-1,-1,-1):
			if int(z.cards[i])<0:break
			visible+=1
	visible=mini(visible,3)
	for i in n:
		var step:=maxi(0,i-(n-visible))
		var x:float=float(step)*w*.12
		_card(out,z,i,c+Vector2(x,0),w,0.0,i)

static func _solo(out:Dictionary,view:Dictionary,e:Vector2)->void:
	var fan:Array=[];var grid:Array=[];var trays:Array=[]
	for z in view.zones:
		match str(z.get("layout","pile")):
			"fan":fan.append(z)
			"grid":grid.append(z)
			_:trays.append(z)
	var cols:=maxi(1,maxi(fan.size(),trays.size()))
	var w:=minf(.079,minf(e.x/(float(cols)+.5)*.84,e.y*.23))
	if not grid.is_empty():w=minf(w,minf(e.x/10.5,e.y/(1.4*2+6*.47+.6)))
	var h:=w*HEIGHT
	var stride:=e.x/float(maxi(1,trays.size()))
	# Top packs separated to leave room for waste's three-card fan.
	for i in trays.size():
		var c:=Vector2(-e.x*.5+stride*(i+.5)-w*.10,-e.y*.5+h*.60)
		_stack(out,trays[i],c,w,trays[i].id=="waste")
	var z_min:float=-e.y*.5+h*1.72 if not trays.is_empty() else -e.y*.5+h*.58
	var z_max:float=e.y*.5-h*.56
	if not fan.is_empty():
		stride=e.x/float(fan.size())
		for j in fan.size():
			var p:Dictionary=fan[j]
			var c:=Vector2(-e.x*.5+stride*(j+.5),z_min)
			_add_zone(out,p,c,w)
			var n:int=p.cards.size()
			# Face labels remain in exposed bands; compress tall columns rather
			# than pushing the bottom cards through the edge of a real table.
			var natural:=w*.38
			var step:=minf(natural,maxf(0.,(z_max-z_min)/float(maxi(1,n-1))))
			for i in n:_card(out,p,i,c+Vector2(0,step*i),w,0.0,i)
	if not grid.is_empty():
		var mode:=str(view.game);var rows:=7 if mode=="pyramid" else 4
		var d:=minf(h*.49,maxf(0.,(z_max-z_min)/float(rows-1)))
		for p in grid:
			var idx:=int(str(p.id).substr(1));var row:=0;var col:=0;var x:=0.
			if mode=="pyramid":
				while idx>=row+1:
					idx-=row+1;row+=1
				col=idx;x=(float(col)-float(row)*.5)*w*1.05
			else:
				var pos_rows:Array=[[1.,4.,7.],[.5,1.5,3.5,4.5,6.5,7.5],[0.,1.,2.,3.,4.,5.,6.,7.,8.],[-.5,.5,1.5,2.5,3.5,4.5,5.5,6.5,7.5,8.5]]
				for n in [3,6,9,10]:
					if idx<n:break
					idx-=n;row+=1
				x=(float(pos_rows[row][idx])-4.)*w*1.02
			var c:=Vector2(x,z_min+float(row)*d)
			_add_zone(out,p,c,w)
			for i in p.cards.size():_card(out,p,i,c,w,0.0,row+i)

static func _line(out:Dictionary,z:Dictionary,c:Vector2,w:float,span:float,yaw:float,layer:int=0)->void:
	_add_zone(out,z,c,w,yaw)
	var n:int=z.cards.size()
	var step:=minf(w*.60,maxf(0.,(span-w)/float(maxi(1,n-1))))
	var axis:=Vector2(cos(yaw),-sin(yaw))
	for i in n:
		_card(out,z,i,c+axis*((float(i)-float(n-1)*.5)*step),w,yaw,layer+i)

static func _multi(out:Dictionary,view:Dictionary,e:Vector2,hands:Array,other:Array)->void:
	var n:=hands.size();var me:=int(view.get("seat",0));var pairs:Array=[];var central:Array=[]
	var w:=minf(.079,minf(e.x*.115,e.y*.16))
	var h:=w*HEIGHT
	# Six seats: three hands along each long edge with a gap in center.
	# Two/three/four: cardinal edges, with facing rotations for real opponents.
	for z in hands:
		var r:=posmod(int(z.seat)-me,n);var c:=Vector2.ZERO;var yaw:=0.;var span:=e.x*.70;var hand_w:=w
		if n==2:
			c.y=(e.y*.5-h*.60)*(1 if r==0 else -1);yaw=0. if r==0 else PI
		elif n==3:
			c=Vector2(0,e.y*.5-h*.60) if r==0 else Vector2(e.x*.24*(-1 if r==1 else 1),-e.y*.5+h*.60)
			if r>0:yaw=PI;span=e.x*.46
		elif n==4:
			if r in [0,2]:
				c.y=(e.y*.5-h*.60)*(1 if r==0 else -1);yaw=0. if r==0 else PI;span=e.x*.65
			else:
				c.x=(e.x*.5-h*.60)*(-1 if r==1 else 1);yaw=PI*.5*(-1 if r==1 else 1);span=e.y*.50
		else:
			var near:=r==0 or r==1 or r==n-1
			var count:=3 if near else n-3
			var col:=1 if r==0 else (0 if r==1 else (2 if r==n-1 else r-2))
			span=e.x/float(count)*.90;hand_w=minf(w,span*.36)
			var x:float=(float(col)+.5)*e.x/float(count)-e.x*.5
			if near:
				span=e.x*(.52 if r==0 else .19)
				hand_w=minf(w,span*.39)
				x=0. if r==0 else e.x*.385*(-1 if r==1 else 1)
			c=Vector2(x,(e.y*.5-h*.60)*(1 if near else -1));yaw=0. if near else PI
		_line(out,z,c,hand_w,span,yaw)
	for z in other:
		if str(z.id).begins_with("pair"):pairs.append(z)
		else:central.append(z)
	var cw:=minf(w,e.x/(float(maxi(1,pairs.size()+central.size()))+1.)*.63)
	var center_width:=e.x*.62 if n==4 else e.x*.90
	if not pairs.is_empty():
		var pcols:=mini(3,pairs.size());var prows:=ceili(float(pairs.size())/float(pcols))
		var side:=e.x*.08 if not central.is_empty() else 0.
		var aw:=minf(cw,minf(center_width/(float(pcols)*1.3),e.y*.60/(float(prows)*1.85)))
		for i in pairs.size():
			var z:Dictionary=pairs[i];var c:=Vector2(side+(float(i%pcols)-float(pcols-1)*.5)*aw*1.25,(float(i/pcols)-float(prows-1)*.5)*aw*1.7)
			_add_zone(out,z,c,aw)
			for j in z.cards.size():_card(out,z,j,c+Vector2(float(j)*aw*.18,float(j)*aw*.23),aw,0.0,j)
		for i in central.size():
			_center(out,central[i],Vector2(-center_width*.45,(float(i)-float(central.size()-1)*.5)*aw*1.5),aw,view)
	else:
		var span:=center_width/float(maxi(1,central.size()))
		for i in central.size():
			var z:Dictionary=central[i];var c:=Vector2((float(i)-float(central.size()-1)*.5)*span,0.)
			if z.get("layout","")=="pile":_center(out,z,c,minf(w,span*.75),view)
			else:_line(out,z,c,minf(w,span*.26),span*.93,0.0)

static func _center(out:Dictionary,z:Dictionary,c:Vector2,w:float,view:Dictionary)->void:
	# Durak is unusual: a face-up trump lies under the remaining draw pack.
	# Its provider exposes only that card and the total remaining stock, so
	# represent the other public-count cards as anonymous backs.
	if z.id=="trump":
		var n:=int(view.get("extra",{}).get("stock",z.cards.size()))
		var tw:=w*.8
		_add_zone(out,z,c,tw,PI*.5)
		if not z.cards.is_empty():_card(out,z,0,c-Vector2(tw*.12,0),tw,PI*.5)
		var deck:Dictionary={"id":"stock","label":"Талон","cards":[]}
		for i in maxi(0,n-z.cards.size()):deck.cards.append(-1)
		var anchor:=c+Vector2(tw*.29,0)
		_add_zone(out,deck,anchor,tw)
		for i in deck.cards.size():_card(out,deck,i,anchor,tw,0.,i+1)
	else:_stack(out,z,c,w)

static func compose(view:Dictionary,extent:Vector2)->Dictionary:
	var out:Dictionary={"cards":[],"zones":[]}
	if extent.x<=0. or extent.y<=0. or not view.get("zones") is Array:return out
	# Reserve a narrow physical rim. Set dimensions deterministically.
	var e:=extent*.95;var hands:Array=[];var other:Array=[]
	for z in view.zones:
		if z.has("seat"):hands.append(z)
		else:other.append(z)
	if hands.is_empty():_solo(out,view,e)
	else:_multi(out,view,e,hands,other)
	return out
