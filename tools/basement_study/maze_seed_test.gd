extends SceneTree
const Layout=preload("res://scripts/basement/maze_layout.gd")
const S=preload("res://scripts/basement/sump.gd")
func _initialize():
 var hashes:={}
 for j in 128:
  var seed_value:=42+j*7919
  var c=S.new();c.setup(true,seed_value);c.generate_maze()
  var second=S.new();second.setup(true,seed_value);second.generate_maze()
  var d:=Layout.generate(seed_value)
  hashes[hash(c.CELLS)]=true
  var queue=[c.CELLS[0]];var seen={c.CELLS[0]:true}
  while not queue.is_empty():
   var q:Vector2i=queue.pop_front()
   for direction:Vector2i in c.SIDES:
    var next:=q+direction
    if next in c.CELLS and not seen.has(next) and Layout.linked(q,next,c.rail_gates):seen[next]=true;queue.append(next)
  var stable:bool=c.CELLS==second.CELLS and c.rail_gates==second.rail_gates and c.SPAWNS==second.SPAWNS and c.end_at==second.end_at
  var crossing:bool=d.cross_y!=d.west_y and d.east_y!=d.west_y and d.cross_y!=d.east_y
  for row in range(Layout.RAIL_MIN,Layout.RAIL_MAX+1):
   crossing=crossing and c._clear(Vector2(Layout.TRACK_CENTER,row*4.),.24)
  for y in [d.cross_y,d.west_y]:crossing=crossing and c._clear(Vector2(18.,y*4.),.24)
  for y in [d.cross_y,d.east_y]:crossing=crossing and c._clear(Vector2(26.,y*4.),.24)
  for y in range(Layout.RAIL_MIN,Layout.RAIL_MAX+1):
   if not c.rail_gates.has(y):crossing=crossing and not c._clear(Vector2(18.,y*4.),.24)
  var reach:bool=seen.size()==c.CELLS.size() and seen.has(Vector2i(c.end_at/4.))
  c.free();second.free()
  if not stable or not reach or not crossing:
   print("FAILED seed ",seed_value," stable=",stable," reachable=",reach," traversable rail/closed walls=",crossing);quit(1);return
 if hashes.size()!=128:print("FAILED unique layouts ",hashes.size());quit(1);return
 print("128 distinct seeds, connected actual maze gates, traversable railway, closed nongate walls, deterministic seed repeat.")
 quit()
