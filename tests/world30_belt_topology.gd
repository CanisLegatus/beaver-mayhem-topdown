extends SceneTree
# Small network-only regression, before the integration test on the real baked pack.
const Network=preload("res://scripts/transit/network.gd")
const Belt=preload("res://scripts/transit/metro_belt.gd")
class EmptyCountry:
 func nearby_segments(_cell):return []
class Town:
 var generation:=12;var world_seed:=60;var province_count:=7
 var province_offset:=34;var province_cells:=27;var province_span:=21600.
 var owners:={};var bases:={};var chunks:={};var district_plans:={}
 var country:=EmptyCountry.new()
 func province(cell:Vector2i)->String:
  var q:Vector2i=(cell-Vector2i.ONE*province_offset)/province_cells
  return "zone-%d-%d"%[q.x,q.y]
 func flooded(_r:Rect2)->bool:return false
 func any_prop_near(_data,_p,_d):return false
 func owner_at(cell):return owners[province(cell)]
func _initialize():
 var start:=Time.get_ticks_msec()
 var m=Town.new();var graph:=AStar2D.new()
 for y in 7:
  for x in 7:
   var key:="zone-%d-%d"%[x,y];var id:=y*7+x
   m.owners[key]=["beaver","redneck","spacex"][x%3]
   var center:Vector2=Vector2.ONE*(m.province_offset*800.)+(Vector2(x,y)+Vector2(.5,.5))*m.province_span
   m.bases[key]={"road_entry":center,"rect":Rect2(),"parking":Rect2()}
   graph.add_point(id,center)
   if x>0:graph.connect_points(id,id-1)
   if y>0:graph.connect_points(id,id-7)
 var net:=Network.new();net.setup(m,graph)
 var encoded:=var_to_bytes(net.dump_static());var rebuilt:=Network.new()
 rebuilt.restore_static(m,bytes_to_var(encoded))
 var valid:=rebuilt._line_index.has(Belt.ID)
 var shared:=0;var arcs:=0
 for s:Dictionary in rebuilt.stops:
  if s.mode=="metro" and Belt.ID in s.transfer_lines and s.transfer_lines.size()>1:shared+=1
 for line:Dictionary in rebuilt.lines:
  if line.get("belt_side",-1)<0:continue
  arcs+=1
  for i in range(1,line.stop_ids.size()):
   for direction in [-1,1]:
    var a:String=line.stop_ids[i-1];var b:String=line.stop_ids[i]
    var trip:=rebuilt.itinerary(a if direction>0 else b,b if direction>0 else a,line.id)
    valid=valid and trip.get("points",[]).size()==2 and rebuilt._line_index.has(line.id)
 for s:Dictionary in net.stops:
  var stored:=rebuilt.stop(s.id)
  valid=valid and rebuilt.near_stop(s.position,1.,s.mode).id==s.id and rebuilt.near_entry(s.get("street_entrance",s.position),1.,s.mode).id==s.id
  if s.mode=="bus":valid=valid and net.bus_parking_heading(s).is_equal_approx(rebuilt.bus_parking_heading(stored))
 valid=valid and shared==4 and arcs==4 and rebuilt._line_index.get(Belt.ID,{}).get("stop_ids",[]).size()==8
 print("WORLD30_BELT_TOPOLOGY valid=",valid," shared=",shared," arcs=",arcs," ms=",Time.get_ticks_msec()-start)
 quit(0 if valid else 1)
