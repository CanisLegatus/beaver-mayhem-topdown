extends SceneTree
## Tests projection in the actual 3D viewport. No claim about final pixels.
const S=preload("res://scripts/jobs/shop.gd")
const M=preload("res://scripts/jobs/market.gd")
var v
var checks:=0
var failures:=0
func check(ok:bool,what:String):
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL ",what)
func _initialize():run.call_deferred()
func hit(point):
 return v.cam.unproject_position(point)*S.SCREEN/Vector2(v.world.size)

func run():
 for low in [true,false]:
  v=S.new()
  root.add_child(v)
  v.setup(func(a,b):pass,low)
  var s=M.create(1)
  for phase in ["floor","dock","till"]:
   if phase=="dock":
    M.turn(s,"dock",0)
    M.turn(s,"sku",1)
    M.turn(s,"express",1)
   elif phase=="till":
    M.turn(s,"floor",0)
    for i in 3:
     M.turn(s,"take",i)
     M.turn(s,"shelf",i)
    M.turn(s,"checkout",0)
   v.update_shop(s,1);v._process(.4)
   for h in v.targets:
    check(Rect2(Vector2.ZERO,S.SCREEN).grow(-24).has_point(h[0]),"tap margin "+str(h))
    for other in v.targets:
     if h!=other:check(h[0].distance_to(other[0])>=49,"no tap overlap")
   if phase=="floor":
    # Nearest shelf sticker must be clearly higher on screen than highest
    # foreground product. Project the top corners of the actual models.
    var top=INF
    for node in v.content.get_children():
     if node is MeshInstance3D and node.position.z>2.0 and node.position.x<1.6:
      var bounds=node.get_aabb()
      for corner in 8:top=minf(top,hit(node.to_global(bounds.get_endpoint(corner))).y)
    var label=hit(Vector3(-3.82,1.12,-.25))
    print("Shelf price y ",label.y,", cartons top ",top)
    check(top>label.y+15,"shelf price above cartons")
   if phase=="dock":
    var count=0
    for node in v.content.get_children():
     if node is Label3D and node.text.begins_with("Зал "):
      count+=1
      var uv=hit(node.global_position)
      print("Dock label ",uv)
      check(Rect2(73,14,490,322).has_point(uv),"dock labels fully within frame")
    check(count==3,"three labels")
  v.queue_free();await process_frame
 print("Shop geometry ",checks," checks, ",failures," failures.")
 quit(1 if failures>0 else 0)
