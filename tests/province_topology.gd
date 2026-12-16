extends SceneTree
const Topology=preload("res://scripts/world/province_topology.gd")
const Geo=preload("res://scripts/strategy/geography.gd")
var passed=0
var failed=0

func check(ok:bool,msg:String)->void:
 if ok:
  passed+=1
 else:
  failed+=1
  if failed<6:printerr("FAIL ",msg)

func _initialize():
 for version in range(1,11):
  var p=Topology.new(version)
  var width:int=[16,23,23,23,16,27,27,27,27,47][version-1]
  var offset:int=[0,1,1,1,0,3,3,3,3,6][version-1]
  var side:=5 if version==10 else 3;var n:=5 if version in [1,5] else 7
  check(p.province_cells==side and p.province_offset==offset and p.chunk_count==width and p.province_count==n and p.province_span==800*side,"profile")
  var rows={"frontier":{"id":"frontier","zone":Vector2i(-1,-1),"cell":Vector2i.ONE*(width-1),"cells":[],"bounds":Rect2()}}
  var covered={}
  for y in range(n):
   for x in range(n):
    var q=Vector2i(x,y);var name="zone-%d-%d"%[x,y]
    var b:=Rect2i(offset+x*side,offset+y*side,side,side)
    var base:=b.position+Vector2i.ONE*(side>>1)
    var rect:=Rect2(b.position.x*800,b.position.y*800,800*side,800*side)
    check(p.block(q)==b and p.center(q)==base and p.bounds(q)==rect and p.is_hq(base),"HQ geometry")
    var cells=p.cells(q)
    check(cells.size()==side*side,"capacity")
    for i in range(cells.size()):
     var key:Vector2i=cells[i]
     check(key==b.position+Vector2i(i%side,i/side) and not covered.has(key),"unique and canonical row order")
     covered[key]=[q,name]
    rows[name]={"id":name,"zone":q,"cell":base,"cells":cells,"bounds":rect}
  var hq:=0;var insets:=0
  for y in range(-1,width+1):
   for x in range(-1,width+1):
    var cell:=Vector2i(x,y)
    var row=covered.get(cell,[Vector2i(-1,-1),"frontier"])
    check(p.zone(cell)==row[0] and p.province(cell)==row[1] and p.eligible(cell)==covered.has(cell),"round trip")
    if version<10:check(Geo.province(cell,offset,n)==row[1],"legacy parity")
    hq+=int(p.is_hq(cell));insets+=int(p.eligible(cell,1))
  check(hq==n*n and insets==n*n*(side-2)*(side-2),"eligible budget")
  check(p.valid_territories(rows),"canonical accepted")
  if version>=9:check(not Topology.new(19-version).valid_territories(rows),"version mismatch")
  var start=rows["zone-0-0"]
  var copy=start.cells.duplicate()
  for broken in [null,7,copy[1],Vector2(copy[0]),Vector2i(-1,0)]:
   start.cells[0]=broken
   check(not p.valid_territories(rows),"typed exact address")
  start.cells=copy;start.cell+=Vector2i.RIGHT
  check(not p.valid_territories(rows),"moved HQ")
  start.cell-=Vector2i.RIGHT;rows.frontier.cells.append(start.cell)
  check(not p.valid_territories(rows),"frontier injection")
  rows.frontier.cells.clear();rows["zone-0-0"]=rows["zone-1-1"]
  check(not p.valid_territories(rows),"duplicate province")
  print("profile=",version," side=",width," provinces=",hq," interior=",covered.size()," fringe=",width*width-covered.size()," valid_r1=",insets)
 print("PROVINCE TOPOLOGY ",passed,"/",passed+failed)
 quit(int(failed>0))
