extends RefCounted
const STEP=100.0
const SIDE=24
const TILES_PER_TICK=2
var state_ref
func setup(s):state_ref=weakref(s)
func initial(t):
 if not t.has("visual_tiles"):
  t["visual_tiles"]=[]
  for i in range(SIDE*SIDE):t.visual_tiles.append(t.owner)
 if not t.has("visual_queue"):t["visual_queue"]=[]
 if not t.has("visual_cursor"):t["visual_cursor"]=0
 if not t.has("visual_revision"):t["visual_revision"]=0
func captured(t,old):
 if not t.has("visual_tiles"):
  t["visual_tiles"]=[]
  for i in range(SIDE*SIDE):t.visual_tiles.append(old)
 initial(t)
 var order=[]
 for y in range(SIDE):
  for x in range(SIDE):
   if t.visual_tiles[y*SIDE+x]!=t.owner:order.append(y*SIDE+x)
 order.sort_custom(func(a,b):return rank(a)<rank(b))
 t.visual_queue=order;t.visual_cursor=0
func rank(index)->int:
 var x=int(index)%SIDE;var y=int(index)/SIDE
 return mini(mini(x,SIDE-1-x),mini(y,SIDE-1-y))*1024+posmod(index*17,577)
func advance():
 var s=state_ref.get_ref()
 for t in s.territories.values():
  if t.id=="frontier":continue
  initial(t)
  for i in range(TILES_PER_TICK):
   if t.visual_cursor>=t.visual_queue.size():break
   t.visual_tiles[t.visual_queue[t.visual_cursor]]=t.owner;t.visual_cursor+=1;t.visual_revision+=1
func at(pos)->String:
 var s=state_ref.get_ref();var zone=s.key(Vector2i(pos/800));var t=s.territories[zone]
 if zone=="frontier":return "neutral"
 initial(t)
 var local=Vector2i((pos-t.bounds.position)/STEP)
 return t.visual_tiles[clampi(local.y,0,23)*SIDE+clampi(local.x,0,23)]
