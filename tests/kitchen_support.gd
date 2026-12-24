extends SceneTree
# Offline render-geometry audit. No ray probes or triangle scans per frame in the game.
const Stage=preload("res://scripts/kitchen/stage.gd")
var stage
var targets={}
func _initialize():run.call_deferred()
func faces(node:Node3D)->PackedVector3Array:
 var out:=PackedVector3Array()
 for child in node.find_children("*","MeshInstance3D",true,false):
  if not child.is_visible_in_tree() or child.mesh==null:continue
  var points:PackedVector3Array=child.mesh.get_faces()
  if not points.is_empty():out.append_array(child.global_transform*points)
 return out
func surface(node:Node3D)->TriangleMesh:
 var tri:=TriangleMesh.new()
 tri.create_from_faces(faces(node))
 return tri
func source(id:String,item):
 if id in ["pan","pot"]:return "hob"
 if id=="plate":return "rack"
 if item.position.z>0:return "table"
 if item.position.x>2.45:return "server"
 return "counter"
func run():
 stage=Stage.new()
 root.add_child(stage)
 await process_frame;await physics_frame
 for entry in [["hob",stage.anchors.burner.get_node("Craft_enamel_hob")],["rack",stage.anchors.rack.get_node("Craft_dish_cradle")],["table",stage.anchors.table.get_node("Craft_dining_table")],["server",stage.get_node("Craft_kitchen_server")],["counter",stage.get_node("Craft_kitchen_counter")]]:
  targets[entry[0]]=surface(entry[1])
 var bake={};var worst:=0.;var missing:=0
 for id:String in stage.props:
  var item=stage.props[id]
  var obj:=surface(item);var base:TriangleMesh=targets[source(id,item)]
  var verts:=faces(item)
  var rect:=Rect2(Vector2(verts[0].x,verts[0].z),Vector2.ZERO)
  for v in verts:rect=rect.expand(Vector2(v.x,v.z))
  var lowest:=INF;var count:=0
  for x in range(0,51):
   for z in range(0,51):
    var point:=rect.position+rect.size*Vector2((x+.41)/51.,(z+.43)/51.)
    var low:=obj.intersect_ray(Vector3(point.x,.1,point.y),Vector3.UP)
    if low.is_empty():continue
    var top:=base.intersect_ray(Vector3(point.x,1.9,point.y),Vector3.DOWN)
    if top.is_empty():continue
    lowest=minf(lowest,low.position.y-top.position.y);count+=1
  if count==0:
   printerr("NO CONTACT FOR ",id);missing+=1;continue
  worst=maxf(worst,absf(lowest))
  bake[id]=snappedf(item.global_position.y-lowest,.000001)
  print("SUPPORT ",id," ",source(id,item)," gap mm ",snappedf(lowest*1000.,.01)," samples ",count)
 print("BAKED ",JSON.stringify(bake))
 print("SUPPORT AUDIT ",stage.props.size()," items; max measured separation/intrusion (mm) ",worst*1000.,"; no support ",missing)
 quit(0 if missing==0 and worst<.0005 else 1)
