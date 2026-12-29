extends RefCounted
const EPS=.000001
const CLEARANCE=EPS*6.
const BORDER=.025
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
	return absf(_orient(a,b,p))<=EPS*maxf(a.distance_to(b),EPS) and p.x>=minf(a.x,b.x)-EPS and p.x<=maxf(a.x,b.x)+EPS and p.y>=minf(a.y,b.y)-EPS and p.y<=maxf(a.y,b.y)+EPS
static func _intersects(a:Vector2,b:Vector2,c:Vector2,d:Vector2,allow:Array=[])->bool:
	var u=_orient(a,b,c);var v=_orient(a,b,d);var w=_orient(c,d,a);var z=_orient(c,d,b)
	var ab=EPS*maxf(a.distance_to(b),EPS);var cd=EPS*maxf(c.distance_to(d),EPS)
	if ((u>ab and v< -ab) or (u< -ab and v>ab)) and ((w>cd and z< -cd) or (w< -cd and z>cd)):return true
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
	if delta.length_squared()<EPS*EPS:return p.distance_to(a)
	return p.distance_to(a+delta*clampf((p-a).dot(delta)/delta.length_squared(),0.,1.))
static func _curve(s:Dictionary,a:int,b:int,raw:Array)->Array:
	if a<0 or b<0 or a>=s.spots.size() or b>=s.spots.size():return []
	if int(s.degree[a])+ (2 if a==b else 1)>3 or (a!=b and int(s.degree[b])+1>3):return []
	if raw.size()<2 or raw.size()>1024:return []
	var p=[]
	for q in raw:
		if not q is Array or q.size()!=2:return []
		var f=_v(q)
		if not is_finite(f.x) or not is_finite(f.y) or f.x<=BORDER+EPS or f.y<=BORDER+EPS or f.x>=1.-BORDER-EPS or f.y>=1.-BORDER-EPS:return []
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
	if length<16.*EPS:return []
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
		if absf(area)>EPS*EPS:faces.append(poly)
	return faces
# Winding of oriented facial walks. A bridge occurs twice in the walk
# with opposite directions, cancelling identically. Disconnected contours
# (even nested ones) are accounted for by the signature of ALL walks.
static func _signature(p:Vector2,faces:Array)->String:
	var key=PackedStringArray()
	for poly in faces:
		var winding=0
		for i in poly.size():
			var a:Vector2=poly[i];var b:Vector2=poly[(i+1)%poly.size()]
			if a.y<=p.y and b.y>p.y and _orient(a,b,p)>0.:winding+=1
			elif a.y>p.y and b.y<=p.y and _orient(a,b,p)<0.:winding-=1
		key.append(str(winding))
	return ",".join(key)

static func _clear_radius(s:Dictionary,node:int)->float:
	var x=_v(s.spots[node])
	var radius=minf(.025,minf(minf(x.x-BORDER,1.-BORDER-x.x),minf(x.y-BORDER,1.-BORDER-x.y))*.30)
	for i in s.spots.size():
		if i!=node:radius=minf(radius,x.distance_to(_v(s.spots[i]))*.25)
	for e in s.edges:
		for i in range(e.points.size()-1):
			var a=_v(e.points[i]);var b=_v(e.points[i+1])
			if _same(a,x) or _same(b,x):
				radius=minf(radius,a.distance_to(b)*.20)
			else:radius=minf(radius,_point_seg(x,a,b)*.24)
	return maxf(radius,EPS*3.)

static func _wedge_samples(s:Dictionary,i:int,row:Array)->Array:
	var x=_v(s.spots[i]);var rad=_clear_radius(s,i)
	var out=[]
	if row.is_empty():
		for k in 8:
			var p=x+Vector2.from_angle(TAU*k/8.+.17)*rad
			if _inside(p):out.append(p)
		return out
	for j in row.size():
		var a=float(row[j].ang);var b=float(row[(j+1)%row.size()].ang)
		var arc=TAU if row.size()==1 else fposmod(b-a,TAU)
		if arc<=EPS:continue
		# Midpoint of each incident angular wedge is necessarily in the
		# corresponding open region within the local free-radius disc.
		# Extra non-cardinal samples avoid coinciding with a sweep event.
		for fraction in [.50,.43,.57]:
			var p=x+Vector2.from_angle(a+arc*fraction)*rad
			if _inside(p):out.append(p)
	return out
static func _inside(p:Vector2)->bool:
	return p.x>BORDER+EPS and p.y>BORDER+EPS and p.x<1.-BORDER-EPS and p.y<1.-BORDER-EPS

static func _regions(s:Dictionary)->Array:
	var out=_outgoing(s);var faces=_faces(s,out);var regions=[]
	for i in s.spots.size():
		var tags=[]
		if int(s.degree[i])<3:
			for sample in _wedge_samples(s,i,out[i]):
				var key=_signature(sample,faces)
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
# Exact polygonal cell decomposition of the free space. Vertical cuts at
# every curve-vertex x-coordinate divide the plane into convex trapezoids.
# Advancing across an open portal is constructive: two interior segments
# through the portal cannot cross a boundary. This works even when a
# passage is much narrower than a raster grid cell.
static func _seg_y(seg:Array,x:float)->float:
	var a:Vector2=seg[0];var b:Vector2=seg[1]
	return a.y+(b.y-a.y)*((x-a.x)/(b.x-a.x))

static func _portal_y(low:float,high:float,blockers:Array)->float:
	# Blockers sorted by y. Find any positive-width open sub-interval.
	var y=low
	for interval in blockers:
		var a:float=interval[0];var b:float=interval[1]
		if b<=y:continue
		if a>=high:break
		if a-y>EPS*8.:return (a+y)*.5
		y=maxf(y,b)
		if y>=high:return INF
	return (y+high)*.5 if high-y>EPS*8. else INF

static func _decompose(s:Dictionary)->Dictionary:
	var cuts=[BORDER,1.-BORDER]
	var segments=[];var vertical=[]
	for e in s.edges:
		for q in e.points:cuts.append(float(q[0]))
		for i in range(e.points.size()-1):
			var a=_v(e.points[i]);var b=_v(e.points[i+1])
			if a.x>b.x:var tmp=a;a=b;b=tmp
			if absf(b.x-a.x)<=EPS*.25:
				vertical.append([a.x,minf(a.y,b.y),maxf(a.y,b.y)])
			else:segments.append([a,b])
	for q in s.spots:cuts.append(float(q[0]))
	cuts.sort()
	var xs=[]
	for x in cuts:
		if xs.is_empty() or absf(float(x)-float(xs.back()))>EPS*.25:xs.append(float(x))
	segments.sort_custom(func(a,b):return a[0].x<b[0].x)
	var active=[];var cursor=0
	var cells=[];var slabs=[]
	for i in range(xs.size()-1):
		var l=float(xs[i]);var r=float(xs[i+1]);var x=(l+r)*.5
		active=active.filter(func(seg):return seg[1].x>x)
		while cursor<segments.size() and segments[cursor][0].x<x:
			if segments[cursor][1].x>x:active.append(segments[cursor])
			cursor+=1
		var limits=[[BORDER,BORDER,BORDER],[1.-BORDER,1.-BORDER,1.-BORDER]]
		for seg in active:
			limits.append([_seg_y(seg,x),_seg_y(seg,l),_seg_y(seg,r)])
		limits.sort_custom(func(a,b):return float(a[0])<float(b[0]))
		var ids=[]
		for j in range(limits.size()-1):
			var lo=limits[j];var hi=limits[j+1]
			if float(hi[0])-float(lo[0])<=EPS*8.:continue
			var id=cells.size();ids.append(id)
			cells.append({"l":l,"r":r,"ll":float(lo[1]),"lr":float(lo[2]),"hl":float(hi[1]),"hr":float(hi[2]),"center":Vector2(x,(float(lo[0])+float(hi[0]))*.5),"neighbors":[]})
		slabs.append(ids)
		# Neighboring slabs share a vertical cut. Vertical edges on this
		# boundary are actual barriers; point vertices exclude their own
		# coordinate, not the open space above and below.
		if i==0:continue
		var blockers=[]
		for v in vertical:
			if absf(float(v[0])-l)<=EPS*.5:blockers.append([float(v[1])-EPS,float(v[2])+EPS])
		for p in s.spots:
			if absf(float(p[0])-l)<=EPS*.5:blockers.append([float(p[1])-EPS,float(p[1])+EPS])
		blockers.sort_custom(func(a,b):return float(a[0])<float(b[0]))
		for prev_id in slabs[i-1]:
			var prev:Dictionary=cells[prev_id]
			for next_id in ids:
				var next:Dictionary=cells[next_id]
				var lo=maxf(prev.lr,next.ll);var hi=minf(prev.hr,next.hl)
				if hi-lo<=EPS*8.:continue
				var y=_portal_y(lo,hi,blockers)
				if is_inf(y):continue
				var door=Vector2(l,y)
				prev.neighbors.append([next_id,door]);next.neighbors.append([prev_id,door])
	# No raster occupancy or assumed reachability: every cell and portal
	# consists of mathematically free space away from existing segments.
	return {"cells":cells,"slabs":slabs,"xs":xs}

static func _containing(decomp:Dictionary,p:Vector2)->Array:
	var ids=[]
	for i in decomp.slabs.size():
		var l=float(decomp.xs[i]);var r=float(decomp.xs[i+1])
		if p.x<l-EPS or p.x>r+EPS:continue
		var t=clampf((p.x-l)/(r-l),0.,1.)
		for id in decomp.slabs[i]:
			var c:Dictionary=decomp.cells[id]
			var low=lerpf(c.ll,c.lr,t);var high=lerpf(c.hl,c.hr,t)
			if p.y>low+EPS and p.y<high-EPS:ids.append(id)
	return ids

static func _line_clear(s:Dictionary,p:Vector2,q:Vector2,a:int,b:int)->bool:
	for e in s.edges:
		var allowed=[]
		for i in [a,b]:
			var endpoint=_v(s.spots[i])
			if (int(e.a)==i or int(e.b)==i) and (_same(p,endpoint) or _same(q,endpoint)):allowed.append(endpoint)
		for j in range(e.points.size()-1):
			if _intersects(p,q,_v(e.points[j]),_v(e.points[j+1]),allowed):return false
	for i in s.spots.size():
		var x=_v(s.spots[i])
		if i in [a,b] and (_same(x,p) or _same(x,q)):continue
		if _point_seg(x,p,q)<CLEARANCE:return false
	return true

static func _shorten(s:Dictionary,path:Array,a:int,b:int)->Array:
	var result=[]
	var i=0
	while i<path.size():
		result.append(path[i])
		if i==path.size()-1:break
		var j=path.size()-1
		while j>i+1 and not _line_clear(s,path[i],path[j],a,b):j-=1
		i=j
	return result

static func construct_curve(s:Dictionary,a:int,b:int)->Dictionary:
	if a<0 or b<0 or a>=s.spots.size() or b>=s.spots.size():return {}
	var out=_outgoing(s)
	if a==b:
		if int(s.degree[a])>1:return {}
		var x=_v(s.spots[a]);var radius=_clear_radius(s,a)
		for p in _wedge_samples(s,a,out[a]):
			var u=(p-x).normalized();var side=u.orthogonal()
			for scale:float in [.58,.40,.25]:
				var r=radius*scale
				var act=_proposal(s,a,b,[x,x+u*r+side*r*.48,x+u*r*1.6,x+u*r-side*r*.48,x])
				if not act.is_empty():return act
		return {}
	var entries=_wedge_samples(s,a,out[a]);var exits=_wedge_samples(s,b,out[b])
	var graph=_decompose(s)
	var x=_v(s.spots[a]);var y=_v(s.spots[b])
	var goals={}
	for p in exits:
		if not _line_clear(s,y,p,a,b):continue
		for i in _containing(graph,p):goals[i]=p
	var parent={};var queue=[]
	for p in entries:
		if not _line_clear(s,x,p,a,b):continue
		for i in _containing(graph,p):
			if parent.has(i):continue
			parent[i]=[-1,p];queue.append(i)
	var head=0
	while head<queue.size():
		var i=int(queue[head]);head+=1
		if goals.has(i):
			var rev=[y,goals[i],graph.cells[i].center]
			var j=i
			while int(parent[j][0])>=0:
				rev.append(parent[j][1]);j=int(parent[j][0]);rev.append(graph.cells[j].center)
			rev.append(parent[j][1]);rev.append(x);rev.reverse()
			var simple=_shorten(s,rev,a,b)
			var act=_proposal(s,a,b,simple)
			if not act.is_empty():return act
			act=_proposal(s,a,b,rev)
			if not act.is_empty():return act
		for neighbor in graph.cells[i].neighbors:
			var k=int(neighbor[0])
			if parent.has(k):continue
			parent[k]=[i,neighbor[1]];queue.append(k)
	return {}

static func _route(v:Dictionary,a:int,b:int,rng:RandomNumberGenerator)->Dictionary:
	var x=_v(v.spots[a]);var y=_v(v.spots[b])
	if a==b:
		var shape=construct_curve(v,a,b)
		if not shape.is_empty():return shape
		for i in 48:
			var u=Vector2.from_angle(TAU*i/48.+rng.randf()*.08)
			var side=u.orthogonal()
			for radius:float in [_clear_radius(v,a)*.55,_clear_radius(v,a)*.32,_clear_radius(v,a)*.18]:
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
	# Construct directly through the planar cells before the old coarse
	# routing fallback. Both final paths use the same legal curve validator.
	act=construct_curve(v,a,b)
	if not act.is_empty():return act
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

