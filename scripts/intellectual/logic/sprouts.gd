extends RefCounted
const EPS=.00001
const CLEARANCE=.006
static func _v(p:Array)->Vector2:return Vector2(float(p[0]),float(p[1]))
static func _xy(p:Vector2)->Array:return [p.x,p.y]
static func start(v:String,seed:int,o:Dictionary)->Dictionary:
	var n=clampi(int(o.get("spots",3)),1,6)
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var pts=[]
	for i in n:
		var phi=TAU*i/float(n)+rng.randf_range(-.1,.1)
		pts.append(_xy(Vector2(.5,.5)+Vector2(cos(phi),sin(phi))*(.0 if n==1 else .27)))
	return {"game":"sprouts","variant":v,"seed":seed,"status":"playing","turn":0,"moves":0,"spots":pts,"degree":Array(range(n)).map(func(_i):return 0),"edges":[],"initial":n}
static func _same(a:Vector2,b:Vector2)->bool:return a.distance_squared_to(b)<EPS*EPS
static func _orient(a:Vector2,b:Vector2,c:Vector2)->float:return (b-a).cross(c-a)
static func _on(a:Vector2,b:Vector2,p:Vector2)->bool:
	return absf(_orient(a,b,p))<=EPS and p.x>=minf(a.x,b.x)-EPS and p.x<=maxf(a.x,b.x)+EPS and p.y>=minf(a.y,b.y)-EPS and p.y<=maxf(a.y,b.y)+EPS
static func _intersects(a:Vector2,b:Vector2,c:Vector2,d:Vector2,allow:Array=[])->bool:
	var u=_orient(a,b,c);var v=_orient(a,b,d);var w=_orient(c,d,a);var z=_orient(c,d,b)
	if ((u>EPS and v< -EPS) or (u< -EPS and v>EPS)) and ((w>EPS and z< -EPS) or (w< -EPS and z>EPS)):return true
	var hits=[]
	for p in [a,b]:
		if _on(c,d,p):hits.append(p)
	for p in [c,d]:
		if _on(a,b,p):hits.append(p)
	if hits.is_empty():return false
	var distinct=[]
	for p in hits:
		var good=false
		for e in allow:
			if _same(p,e):good=true;break
		if not good:return true
		if not distinct.any(func(q):return _same(p,q)):distinct.append(p)
	# Collinear overlapping segments are not allowed even when both endpoint
	# coordinates are shared; a single touching common endpoint is legal.
	return distinct.size()>1
static func _point_seg(p:Vector2,a:Vector2,b:Vector2)->float:
	var delta=b-a
	if delta.length_squared()<EPS:return p.distance_to(a)
	return p.distance_to(a+delta*clampf((p-a).dot(delta)/delta.length_squared(),0.,1.))
static func _curve(s:Dictionary,a:int,b:int,raw:Array)->Array:
	if a<0 or b<0 or a>=s.spots.size() or b>=s.spots.size():return []
	if int(s.degree[a])+ (2 if a==b else 1)>3 or (a!=b and int(s.degree[b])+1>3):return []
	if raw.size()<2 or raw.size()>280:return []
	var p=[]
	for q in raw:
		if not q is Array or q.size()!=2:return []
		var f=_v(q)
		if not is_finite(f.x) or not is_finite(f.y) or f.x<.025 or f.y<.025 or f.x>.975 or f.y>.975:return []
		if p.is_empty() or f.distance_to(p.back())>EPS:p.append(f)
	if p.size()<2:return []
	if p[0].distance_to(_v(s.spots[a]))>.04 or p.back().distance_to(_v(s.spots[b]))>.04:return []
	p[0]=_v(s.spots[a]);p[p.size()-1]=_v(s.spots[b])
	if a==b and p.size()<4:return []
	var permitted=[_v(s.spots[a]),_v(s.spots[b])]
	for i in range(p.size()-1):
		if p[i].distance_to(p[i+1])<EPS:return []
		if i>0 and _intersects(p[i-1],p[i],p[i],p[i+1],[p[i]]):return []
		for j in range(i+2,p.size()-1):
			var allow=permitted if a==b and i==0 and j==p.size()-2 else []
			if _intersects(p[i],p[i+1],p[j],p[j+1],allow):return []
		for ed in s.edges:
			var allow=[]
			for n in [a,b]:
				if int(ed.a)==n or int(ed.b)==n:allow.append(_v(s.spots[n]))
			for j in range(ed.points.size()-1):
				if _intersects(p[i],p[i+1],_v(ed.points[j]),_v(ed.points[j+1]),allow):return []
		for j in s.spots.size():
			# Only the first/last segment may meet the chosen endpoint.
			if (j==a and i==0) or (j==b and i==p.size()-2):continue
			if _point_seg(_v(s.spots[j]),p[i],p[i+1])<CLEARANCE:return []
	var length=0.
	for i in range(p.size()-1):length+=p[i].distance_to(p[i+1])
	if length<.025:return []
	return p
static func _path(s:Dictionary,edge:int,direction:int)->Array:
	var p=s.edges[edge].points.duplicate()
	if direction==1:p.reverse()
	return p
static func _tail(s:Dictionary,d:int)->int:
	var e=s.edges[floori(d/2.0)]
	return int(e.a) if d%2==0 else int(e.b)
static func _outgoing(s:Dictionary)->Array:
	var rows=[]
	for i in s.spots.size():rows.append([])
	for j in s.edges.size()*2:
		var path=_path(s,floori(j/2.0),j%2)
		var d=_v(path[1])-_v(path[0])
		rows[_tail(s,j)].append({"dart":j,"ang":d.angle()})
	for row in rows:row.sort_custom(func(a,b):return float(a.ang)<float(b.ang))
	return rows
static func _faces(s:Dictionary,out:Array)->Array:
	var seen={};var faces=[]
	for first in s.edges.size()*2:
		if seen.has(first):continue
		var d=first
		var poly=PackedVector2Array()
		for guard in s.edges.size()*2+1:
			if seen.has(d):break
			seen[d]=true
			var path=_path(s,floori(d/2.0),d%2)
			for i in path.size()-1:poly.append(_v(path[i]))
			var rev=d^1
			var row:Array=out[_tail(s,rev)]
			var at=-1
			for i in row.size():
				if int(row[i].dart)==rev:at=i;break
			if at<0:break
			d=int(row[posmod(at-1,row.size())].dart)
			if d==first:break
		var area=0.
		for i in poly.size():area+=poly[i].cross(poly[(i+1)%poly.size()])
		if absf(area)>EPS:faces.append(poly)
	return faces
static func _signature(p:Vector2,faces:Array)->String:
	var key=""
	for poly in faces:key+="1" if Geometry2D.is_point_in_polygon(p,poly) else "0"
	return key
static func _regions(s:Dictionary)->Array:
	var out=_outgoing(s);var faces=_faces(s,out);var regions=[]
	for i in s.spots.size():
		var tags=[]
		if int(s.degree[i])<3:
			var center=_v(s.spots[i]);var row:Array=out[i]
			if row.is_empty():tags.append(_signature(center,faces))
			else:
				for j in row.size():
					var a=float(row[j].ang);var b=float(row[(j+1)%row.size()].ang)
					var angle=a+fposmod(b-a,TAU)*.5
					if row.size()==1:angle=a+PI
					var p=center+Vector2.from_angle(angle)*.0001
					var key=_signature(p,faces)
					if not tags.has(key):tags.append(key)
		regions.append(tags)
	return regions
static func legal_pairs(s:Dictionary)->Array:
	var tags=_regions(s);var a=[]
	for i in s.spots.size():
		if tags[i].is_empty():continue
		if int(s.degree[i])<=1:a.append([i,i])
		for j in range(i+1,s.spots.size()):
			if int(s.degree[j])>=3:continue
			if tags[i].any(func(k):return tags[j].has(k)):a.append([i,j])
	return a
static func actions(s:Dictionary)->Array:
	var out=[]
	for p in legal_pairs(s):out.append({"type":"curve","id":"curve:%d:%d"%p,"a":p[0],"b":p[1],"parameter":"points","label":"Линия %d–%d"%[p[0]+1,p[1]+1]})
	return out
static func play(s:Dictionary,a:Dictionary)->Dictionary:
	if a.get("type")!="curve":return {}
	var x=int(a.get("a",-1));var y=int(a.get("b",-1));var p=_curve(s,x,y,a.get("points",[]))
	if p.is_empty():return {}
	var total=0.
	for i in range(p.size()-1):total+=p[i].distance_to(p[i+1])
	var length=0.;var split=-1;var mid=Vector2.ZERO
	for i in range(p.size()-1):
		var d:float=p[i].distance_to(p[i+1])
		if length+d>=total*.5:split=i;mid=p[i].lerp(p[i+1],(total*.5-length)/d);break
		length+=d
	if split<0:return {}
	# New spot must not coincide with any existing point.
	for q in s.spots:
		if mid.distance_to(_v(q))<CLEARANCE:return {}
	var first=[]
	for i in range(split+1):first.append(_xy(p[i]))
	if not _same(_v(first.back()),mid):first.append(_xy(mid))
	var second=[_xy(mid)]
	for i in range(split+1,p.size()):
		if not _same(_v(second.back()),p[i]):second.append(_xy(p[i]))
	var n=s.spots.size()
	s.spots.append(_xy(mid));s.degree[x]=int(s.degree[x])+1;s.degree[y]=int(s.degree[y])+1;s.degree.append(2)
	s.edges.append({"a":x,"b":n,"points":first});s.edges.append({"a":n,"b":y,"points":second})
	s.moves=int(s.moves)+1;s.turn=1-int(s.turn)
	if legal_pairs(s).is_empty():
		var winner=int(s.turn) if s.variant=="misere" else 1-int(s.turn)
		s.status="won" if winner==0 else "lost";s.winning_seats=[winner]
	return s
static func valid(s:Dictionary)->bool:
	if s.get("game")!="sprouts" or not s.get("variant") in ["normal","misere"] or s.spots.size()!=s.degree.size() or s.spots.size()!=int(s.initial)+int(s.moves) or s.edges.size()!=2*int(s.moves):return false
	var deg=[];deg.resize(s.spots.size());deg.fill(0)
	for ed in s.edges:
		if int(ed.a)<0 or int(ed.a)>=deg.size() or int(ed.b)<0 or int(ed.b)>=deg.size() or ed.points.size()<2:return false
		if not _same(_v(ed.points.front()),_v(s.spots[ed.a])) or not _same(_v(ed.points.back()),_v(s.spots[ed.b])):return false
		deg[ed.a]+=1;deg[ed.b]+=1
	for i in deg.size():
		if int(deg[i])!=int(s.degree[i]) or int(deg[i])>3:return false
	# Replay ordered split edges to verify legality, including crossings,
	# loop topology and derived new points, instead of trusting saved degrees.
	var replay=start(s.variant,int(s.seed),{"spots":int(s.initial)})
	for i in int(s.initial):
		if not _same(_v(replay.spots[i]),_v(s.spots[i])):return false
	for i in int(s.moves):
		var first:Dictionary=s.edges[2*i];var second:Dictionary=s.edges[2*i+1]
		if int(first.b)!=int(s.initial)+i or int(second.a)!=int(first.b):return false
		if replay.status!="playing":return false
		var path:Array=first.points.duplicate(true);path.append_array(second.points.slice(1))
		var next=play(replay,{"type":"curve","a":first.a,"b":second.b,"points":path})
		if next.is_empty() or not _same(_v(next.spots.back()),_v(s.spots[int(first.b)])):return false
		replay=next
	return replay.status==s.status and int(replay.turn)==int(s.turn)
static func public_view(s:Dictionary,_seat:int)->Dictionary:
	return {"spots":s.spots.duplicate(true),"degree":s.degree.duplicate(),"edges":s.edges.duplicate(true),"initial":s.initial,"message":"Соедините две доступные точки. Линии не пересекаются; на новой линии появляется росток."}
static func _proposal(v:Dictionary,a:int,b:int,p:Array)->Dictionary:
	var raw=[]
	for q in p:raw.append(_xy(q))
	return {"id":"curve:%d:%d"%[a,b],"type":"curve","a":a,"b":b,"points":raw} if not _curve(v,a,b,raw).is_empty() else {}
static func _route(v:Dictionary,a:int,b:int,rng:RandomNumberGenerator)->Dictionary:
	var x=_v(v.spots[a]);var y=_v(v.spots[b])
	if a==b:
		for i in 48:
			var u=Vector2.from_angle(TAU*i/48.+rng.randf()*.08)
			var side=u.orthogonal()
			for radius:float in [.035,.022,.015]:
				var p=[x,x+u*radius+side*radius*.55,x+u*radius*1.6,x+u*radius-side*radius*.55,x]
				var act=_proposal(v,a,b,p)
				if not act.is_empty():return act
		return {}
	var act=_proposal(v,a,b,[x,y])
	if not act.is_empty():return act
	for radius:float in [.04,.08,.14,.22,.33,.45]:
		for side in [-1,1]:
			var mid=(x+y)*.5+(y-x).normalized().orthogonal()*radius*side
			act=_proposal(v,a,b,[x,mid,y])
			if not act.is_empty():return act
	# Deterministic visibility graph over a fine regular grid. Edges are
	# checked against the exact polyline predicates, not a raster collision.
	for size in [22,38,64]:
		var points=[x,y]
		for row in range(1,size):
			for col in range(1,size):points.append(Vector2(col,row)/float(size))
		var parents={0:-1};var queue=[0];var head=0
		while head<queue.size() and not parents.has(1):
			var i=int(queue[head]);head+=1
			var src:Vector2=points[i]
			var choices=[]
			if src.distance_to(y)<2.1/size:choices.append(1)
			if i==0:
				for j in range(2,points.size()):
					if src.distance_to(points[j])<2.1/size:choices.append(j)
			else:
				var p=i-2;var row=floori(p/float(size-1));var col=p%(size-1)
				for d in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1),Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(1,1)]:
					var xx=col+d.x;var yy=row+d.y
					if xx>=0 and yy>=0 and xx<size-1 and yy<size-1:choices.append(2+yy*(size-1)+xx)
			for j in choices:
				if parents.has(j):continue
				var dest:Vector2=points[j];var ok=true
				for e in v.edges:
					var allowed=[]
					if i==0 and (int(e.a)==a or int(e.b)==a):allowed.append(x)
					if j==1 and (int(e.a)==b or int(e.b)==b):allowed.append(y)
					for k in range(e.points.size()-1):
						if _intersects(src,dest,_v(e.points[k]),_v(e.points[k+1]),allowed):ok=false;break
					if not ok:break
				if not ok:continue
				for k in v.spots.size():
					if (i==0 and k==a) or (j==1 and k==b):continue
					if _point_seg(_v(v.spots[k]),src,dest)<CLEARANCE:ok=false;break
				if not ok:continue
				parents[j]=i;queue.append(j)
		if not parents.has(1):continue
		var p=[];var i=1
		while i>=0:p.push_front(points[i]);i=int(parents[i])
		act=_proposal(v,a,b,p)
		if not act.is_empty():return act
	return {}
static func ai(v:Dictionary,seed:int)->Dictionary:
	var rng=RandomNumberGenerator.new();rng.seed=seed
	var pairs=legal_pairs(v)
	# Prefer connecting distinct spots to shape the region structure before
	# consuming a spot's spare two degrees in an isolated loop.
	pairs.sort_custom(func(a,b):return (a[0]==a[1])<(b[0]==b[1]))
	for p in pairs:
		var act=_route(v,p[0],p[1],rng)
		if not act.is_empty():return act
	return {"status":"unknown"} if not pairs.is_empty() else {}
static func hint(v:Dictionary)->Dictionary:return ai(v,33)

