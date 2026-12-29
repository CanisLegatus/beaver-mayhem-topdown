extends SceneTree
## Time changing the zoom of the actual campaign's 33-stop map and resolving
## transfers. No production timer or forced test settings are added to the game.
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const Frontier=preload("res://scripts/world/frontier_transit_pack.gd")
class ChartNetwork:
 var lines:Array=[]
 var stops:Dictionary={}
 func stop(id:String)->Dictionary:return stops.get(id,{})
const Chart=preload("res://scripts/transit/metro_map.gd")
func _initialize()->void:_run.call_deferred()
func _run()->void:
 # Read the actual world and signed-to-that-world frontier transit tables;
 # the map consumes only these two static inputs, not the 41k resident rows.
 # Full UI entry/return is separately exercised by metro_hud_profile.
 var pack:=Pack.new()
 pack.file=FileAccess.open(Pack.PATH,FileAccess.READ)
 if not pack.file:quit(1);return
 pack.file.seek(20);var at:=pack.file.get_64()
 var data:=pack.read_block(at,pack.file.get_length(),Pack.MAX_INDEX)
 pack.file.seek(at+4);pack.root_stamp=pack.file.get_32()
 var ext:=Frontier.read(pack)
 if data.is_empty() or ext.is_empty():quit(1);return
 var net:=ChartNetwork.new()
 net.lines=data.transit.lines+ext.net.lines
 for st:Dictionary in data.transit.stops+ext.net.stops:net.stops[st.id]=st
 data.clear();ext.clear()
 var m:=Chart.new();m.setup(net,true);m.schematic_only=true;root.add_child(m)
 var names:=m.stop_by_id.keys()
 if names.size()!=33:printerr("Expected fixed 33-stop map; got ",names.size());quit(1);return
 var h:=19
 var zoom:=PackedInt64Array();var routes:=PackedInt64Array()
 for f in 180:
  m.size=Vector2(720+f%53*11,395+f%41*8)
  var t:=Time.get_ticks_usec()
  var d:Dictionary=m.diagram_layout()
  zoom.append(Time.get_ticks_usec()-t)
  h=hash([h,d.points,d.label_boxes,d.get("express_points",{})])
  t=Time.get_ticks_usec()
  var checks:=PackedStringArray()
  for rows in [m.route_lines,m.express_variants]:
   for r in rows:
    for id:String in r.stop_ids:
     checks.append(m.transfer_stop(id,r.id,1));checks.append(m.transfer_stop(id,r.id,-1))
  routes.append(Time.get_ticks_usec()-t);h=hash([h,checks])
 for item in [["pinch layout",zoom],["all transfers",routes]]:
  var a:PackedInt64Array=item[1];a.sort()
  print("R27_MAP ",item[0]," n=",a.size()," us p50/p95/p99/max=",a[89],"/",a[170],"/",a[178],"/",a[179])
 print("R27_MAP_SIGNATURE ",h," stops=",names.size())
 m.queue_free();await process_frame
 quit(0)
