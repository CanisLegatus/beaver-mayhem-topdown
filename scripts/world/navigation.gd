extends RefCounted
const NEIGHBORS=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
# The same raster drives enemies, route validation and generated interior repair.
static func rebuild(chunk):
 var nav=AStarGrid2D.new();nav.region=Rect2i(0,0,20,20);nav.cell_size=Vector2(40,40);nav.offset=Vector2(chunk.data.cell)*800+Vector2(20,20);nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;nav.update()
 var rects=[]
 for prop in chunk.props:
  if prop.type not in ["wheat","corn","flowers","roots","garden"]:rects.append(prop.rect)
 for b in chunk.buildings:
  for wall in b.walls:rects.append(Rect2(wall.position+b.position,wall.size))
  for f in b.furniture:rects.append(Rect2(f.rect.position+b.position,f.rect.size))
 for rect in rects:
  var r=rect.grow(17)
  var first=Vector2i(ceili((r.position.x-nav.offset.x)/40),ceili((r.position.y-nav.offset.y)/40))
  var last=Vector2i(floori((r.end.x-nav.offset.x-.001)/40),floori((r.end.y-nav.offset.y-.001)/40))
  first=first.max(Vector2i.ZERO);last=last.min(Vector2i(19,19))
  if last.x>=first.x and last.y>=first.y:
   nav.fill_solid_region(Rect2i(first,last-first+Vector2i.ONE),true)
 chunk.nav=nav
 chunk.reachable.clear()
 var frontier=[Vector2i(10,11)]
 if nav.is_point_solid(frontier[0]):return
 chunk.reachable[frontier[0]]=true
 var cursor=0
 while cursor<frontier.size():
  var cell=frontier[cursor];cursor+=1
  for offset in NEIGHBORS:
   var key=cell+offset
   if chunk.reachable.has(key) or not nav.is_in_boundsv(key) or nav.is_point_solid(key):continue
   chunk.reachable[key]=true;frontier.append(key)
static func isolated(chunk,building)->Vector2:
 var base=Vector2(chunk.data.cell)*800
 # Rotated lots keep their authored canonical floor cells. Test the same
 # transformed floor coordinates as the transformed wall geometry.
 var authored:Dictionary=building.canonical_info if not building.canonical_info.is_empty() else building.data
 for floor_cell in authored.get("cells",[]):
  var p:Vector2=building.position+building.visual_transform*(Vector2(floor_cell)*40+Vector2(20,20))
  var index=Vector2i(((p-base)/40).floor())
  if not chunk.nav.is_in_boundsv(index) or chunk.nav.is_point_solid(index) or building.blocked(p,17):continue
  if not chunk.reachable.has(index):return p
 return Vector2.ZERO
static func repair_step(chunk)->bool:
 if chunk.nav==null:rebuild(chunk);return false
 for b in chunk.buildings:
  if not b.modular:continue
  var point=isolated(chunk,b)
  if point==Vector2.ZERO:continue
  var best=INF;var selected=-1
  for i in range(b.furniture.size()):
   var dist=(b.position+b.furniture[i].rect.get_center()).distance_to(point)
   if dist<best:best=dist;selected=i
  if selected>=0:
   b.furniture.remove_at(selected)
  elif not b.dividers.is_empty():
   b.walls.erase(b.dividers.pop_back())
  else:continue
  rebuild(chunk);return false
 return true
static func repair(chunk):
 while not repair_step(chunk):pass
