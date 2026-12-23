extends SceneTree
func _initialize():
 var S=load("res://scripts/basement/sump.gd")
 var hashes:={}
 for j in 128:
  var c=S.new();c.setup(true,42+j*7919);c.generate_maze()
  var h=hash(c.CELLS)
  hashes[h]=true
  var queue=[c.CELLS[0]];var seen={c.CELLS[0]:true}
  while not queue.is_empty():
   var q=queue.pop_front()
   for d in c.SIDES:
    if q+d in c.CELLS and not seen.has(q+d):seen[q+d]=true;queue.append(q+d)
  var second=S.new();second.setup(true,42+j*7919);second.generate_maze()
  if c.CELLS!=second.CELLS or seen.size()!=c.CELLS.size() or c.lookouts.is_empty():print("FAILED ",j," ",c.lookouts," ",seen.size());quit(1);return
  c.free();second.free()
 print("128 seeds reachable; ",hashes.size()," unique layouts; exact seed repeat.")
 quit()
