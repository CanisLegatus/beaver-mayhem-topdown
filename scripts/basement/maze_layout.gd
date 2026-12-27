extends RefCounted
## Two independently carved maintenance wings. A shared, traversable railway occupies
## the interval between them. The generator is a pure function used by the lift job.
const SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const TRACK_CENTER:=22.
const RAIL_MIN:=-15
const RAIL_MAX:=-2
static func _shuffle(items:Array,rng:RandomNumberGenerator):
 for i in range(items.size()-1,0,-1):
  var j:=rng.randi_range(0,i);var v=items[i];items[i]=items[j];items[j]=v
static func _wing(floor_:Dictionary,origin:Vector2i,width:int,height:int,rng:RandomNumberGenerator):
 var visited:={origin:true};var stack:=[origin];floor_[origin]=true
 while not stack.is_empty():
  var c:Vector2i=stack.back();var opts:=[]
  for d:Vector2i in SIDES:
   var n:=c+2*d
   if n.x>=origin.x and n.x<origin.x+width*2 and n.y<=origin.y and n.y>origin.y-height*2 and not visited.has(n):opts.append(n)
  if opts.is_empty():stack.pop_back();continue
  var n:Vector2i=opts[rng.randi_range(0,opts.size()-1)]
  visited[n]=true;floor_[n]=true;floor_[c+(n-c)/2]=true;stack.append(n)
 # Braid selected passages, retaining genuine dead ends and creating independent cycles.
 var walls:=[]
 for c:Vector2i in visited:
  for d:Vector2i in [Vector2i.RIGHT,Vector2i.UP]:
   if visited.has(c+2*d) and not floor_.has(c+d):walls.append(c+d)
 _shuffle(walls,rng)
 for i in mini(3,walls.size()):floor_[walls[i]]=true
static func distances(f:Dictionary,start:Vector2i)->Dictionary:
 var q:=[start];var dist:={start:0};var i:=0
 while i<q.size():
  var c:Vector2i=q[i];i+=1
  for d:Vector2i in SIDES:
   var n:=c+d
   if f.has(n) and not dist.has(n):dist[n]=int(dist[c])+1;q.append(n)
 return dist
static func generate(run_seed:int)->Dictionary:
 var rng:=RandomNumberGenerator.new();rng.seed=run_seed
 var f:={Vector2i(0,1):true,Vector2i.ZERO:true,Vector2i(0,-1):true,Vector2i(0,-2):true}
 var entry_x:=2*(posmod(run_seed,3)-1)
 if entry_x!=0:f[Vector2i(signi(entry_x),-2)]=true;f[Vector2i(entry_x,-2)]=true
 f[Vector2i(entry_x,-3)]=true
 var west_width:=rng.randi_range(5,7)
 _wing(f,Vector2i(4-2*(west_width-1),-4),west_width,rng.randi_range(6,7),rng)
 _wing(f,Vector2i(8,-4),rng.randi_range(4,5),rng.randi_range(6,7),rng)
 # A crossing near one end; offset entrances deeper down require walking along the line.
 var rows:=[-4,-6,-8,-10,-12,-14];_shuffle(rows,rng)
 var cross_y:int=rows[0];var west_y:int=rows[1];var east_y:int=rows[2]
 for y in range(RAIL_MIN,RAIL_MAX+1):
  f[Vector2i(5,y)]=true;f[Vector2i(6,y)]=true
 for y:int in [cross_y,east_y]:f[Vector2i(7,y)]=true
 # Rails touch west cells at many rows; seal that boundary except explicit portals.
 var gates:={cross_y:true,west_y:true}
 var here:=Vector2i(0,1);var q:=[here];var dist:={here:0};var k:=0
 while k<q.size():
  var c:Vector2i=q[k];k+=1
  for d:Vector2i in SIDES:
   var n:=c+d
   if f.has(n) and not dist.has(n) and linked(c,n,gates):dist[n]=int(dist[c])+1;q.append(n)
 var exit:=here;var spawns:Array=[];var candidates:Array=f.keys();_shuffle(candidates,rng)
 for c:Vector2i in candidates:
  if c.x>=8 and int(dist[c])>int(dist[exit]):exit=c
 for c:Vector2i in candidates:
  if c.x in [5,6,7] or dist[c]<8 or c==exit:continue
  var p:=Vector2(c)*4.
  if spawns.all(func(a):return p.distance_to(a)>12.):spawns.append(p)
  if spawns.size()==5:break
 return {"cells":f.keys(),"spawns":spawns,"lookouts":[],"end":Vector2(exit)*4.,"gates":gates,"cross_y":cross_y,"west_y":west_y,"east_y":east_y,"entry_x":entry_x,"dist":dist}
static func linked(a:Vector2i,b:Vector2i,gates:Dictionary)->bool:
 return a.y!=b.y or mini(a.x,b.x)!=4 or maxi(a.x,b.x)!=5 or gates.has(a.y)

static func topology_id(data:Dictionary)->int:
 # Hash the canonical cells and rail gates; decor/iteration order is not a map.
 var cells:Array=data.cells.duplicate();cells.sort()
 var portals:Array=data.gates.keys();portals.sort()
 return hash([cells,portals])
