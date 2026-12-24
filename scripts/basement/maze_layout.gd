extends RefCounted
const SIDES=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
static func generate(run_seed:int)->Dictionary:
 var CELLS:Array=[];var SPAWNS:Array=[];var lookouts:Array=[];var end_at:=Vector2.ZERO
 var rng:=RandomNumberGenerator.new();rng.seed=run_seed
 CELLS=[Vector2i(0,1),Vector2i(0,0),Vector2i(0,-1)]
 var p:=Vector2i(0,-1)
 # Folded random corridors: joins are explicit adjacent authored tiles. Each bend has room for a foe.
 for i in 4:
  var h:=1 if rng.randi_range(0,1)==1 else -1
  for j in rng.randi_range(2,3):
   p.x+=h;CELLS.append(p)
  for j in 2:
   p.y-=1;CELLS.append(p)
 end_at=Vector2(p)*4.
 SPAWNS=[]
 for i in range(3,CELLS.size()-1,4):
  SPAWNS.append(Vector2(CELLS[i])*4.)
 # Closed dead-end bays create route decisions; avoid adjacency shortcuts.
 var main_route:=CELLS.duplicate()
 for i in range(3,main_route.size()-3,3):
  var q:Vector2i=main_route[i]
  var dirs:=SIDES.duplicate()
  for k in 4:
   var d:Vector2i=dirs[(k+rng.randi_range(0,3))%4]
   var b:=q+d
   if b in CELLS:continue
   if SIDES.filter(func(t):return b+t in CELLS).size()!=1:continue
   CELLS.append(b)
   if rng.randi_range(0,1)==1 and b+d not in CELLS and SIDES.filter(func(t):return b+d+t in CELLS).size()==1:CELLS.append(b+d)
   break
 lookouts=[]
 for q:Vector2i in CELLS:
  if q.y<0 and q+Vector2i.RIGHT not in CELLS and lookouts.size()<2 and lookouts.all(func(v):return abs(v.y-q.y)>=2) and CELLS.all(func(v):return v.x<=q.x):lookouts.append(q)
 return {"cells":CELLS,"spawns":SPAWNS,"lookouts":lookouts,"end":end_at}
