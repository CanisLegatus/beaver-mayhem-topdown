extends SceneTree
## Isolate the old/new placement contract without a test-only change in Game.
const Network=preload("res://scripts/transit/network.gd")
class DistrictFixture extends "res://scripts/world/world_data.gd":
 var district_plans:Dictionary={}
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL metro district plan: ",what)

func _direction(net,service:Dictionary)->String:
 var ids:Array=service.stop_ids
 return str(net.stop(ids.front()).name)+" ↔ "+str(net.stop(ids.back()).name)

func _run()->void:
 var city:=DistrictFixture.new()
 city.generate(42,8)
 var old:=Network.new();old.setup(city)
 var line:Dictionary=old.lines.filter(func(x):return x.mode=="metro" and str(x.id).begins_with("metro:В")).front()
 var ids:Array=line.stop_ids
 var sample:=int(ids.size()/2)
 var red:Dictionary=old.stop(ids[sample])
 var blue:Dictionary=old.stop(ids[sample-1])
 var original_name:String=blue.name
 for legacy in [red,blue]:
  var centre:Vector2=legacy.position+Vector2(10.,-.7)
  var point:Vector2=centre+Vector2(0.,122.)
  var road:Vector2=legacy.road_position
  city.district_plans[legacy.zone]={"faction":city.owners[legacy.zone],"transit":[
   {"station_id":legacy.id,"position":centre,"street_entrance":point,"road_join":road,
    "footprint":Rect2(centre-Vector2(70.,45.),Vector2(140.,90.)),"road_id":legacy.road_id,"path":PackedVector2Array([point,road])}]}
 var editable:Dictionary=city.district_plans[red.zone]
 editable.transit[0].name="Лесной переход" # unvoiced station must not play a different name.
 city.generation=9
 var network:=Network.new()
 network.setup(city)
 var routes:Array=network.lines.filter(func(x):return x.mode=="metro")
 _check(routes.size()==2,"merge priority keeps both legacy route axes")
 var metro_count:int=network.stops.filter(func(x):return x.mode=="metro").size()
 _check(metro_count>=9,"planner does not reduce live network to pilot stops")
 _check(network.stops.filter(func(x):return x.mode=="bus").size()==old.stops.filter(func(x):return x.mode=="bus").size(),"bus infrastructure not replaced by pilot")
 var has_pass:=false
 for route:Dictionary in routes:
  if red.id in route.stop_ids and blue.id in route.stop_ids:has_pass=true;print("Merged pilot line ",_direction(network,route))
 _check(has_pass,"pilot stop pair on same physical corridor")
 for legacy in [red,blue]:
  var stop:Dictionary=network.stop(legacy.id)
  var static_plan:Dictionary=city.district_plans[legacy.zone]
  var reservation:Dictionary=static_plan.transit[0]
  _check(stop.position==reservation.position and stop.street_entrance==reservation.street_entrance,"keep pavilion centre independent of approach")
  _check(stop.footprint==reservation.footprint and stop.access_path==reservation.path,"pass through complete district plan")
  _check(stop.faction==static_plan.faction,"faction is from planned district")
  _check(network.near_entry(reservation.street_entrance,19.,"metro").get("id")==stop.id and network.near_stop(reservation.position,19.,"metro").get("id")==stop.id,"both spatial indexes find the correct same ID")
  _check(network.near_stop(reservation.street_entrance,19.,"metro").is_empty() and network.near_entry(reservation.position,19.,"metro").is_empty(),"no duplicate entrance centred on station art")
  city.owners[legacy.zone]="neutral"
  _check(network.stop(stop.id).faction==static_plan.faction,"operational ownership cannot recolour saved station origin")
 _check(network.stop(red.id).name=="Лесной переход" and not network.stop(red.id).has("pa_key"),"no legacy voice mis-announces a newly named stop")
 _check(network.stop(blue.id).name==original_name and network.stop(blue.id).pa_key==blue.pa_key,"existing named station retains real audio key")
 var segment:Dictionary=network.itinerary(red.id,blue.id)
 _check(segment.seconds>=34. and segment.stop_ids.size()>=2,"ordinary approach distance still determines a ride, not a jump")
 print("Metro district merge: ",checks," checks, ",failures," failures. Total stops ",metro_count)
 quit(0 if failures==0 else 1)
