extends SceneTree
const World=preload("res://scripts/world/world_data.gd")
const Planner=preload("res://scripts/world/district_planner.gd")
const Profiles=preload("res://scripts/world/district_profiles.gd")
const District=preload("res://scripts/world/campaign_districts.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
const Roads=preload("res://scripts/world/road_network.gd")
const Geometry=preload("res://scripts/world/building_geometry.gd")
var checks:=0
var failed:=0

func check(ok:bool,message:String)->void:
 checks+=1
 if not ok:failed+=1;printerr("FAIL district plan: ",message)

func _initialize()->void:_run.call_deferred()

func _run()->void:
 var t:=Time.get_ticks_msec()
 for faction:String in ["redneck","beaver","spacex"]:
  var names:={}
  var mixes:={}
  for entry:Array in Profiles.RAW[faction]:
   names[entry[0]]=true
   mixes[entry[4]]=true
  check(names.size()==10 and mixes.size()==10,"10 distinct faction templates: "+faction)
 var seed_list:Array=[42,7,37,89] if "--sample" in OS.get_cmdline_user_args() else [42]
 var fingerprints:={}
 for seed_number:int in seed_list:
  var m:=World.new()
  m.generate(seed_number,9)
  var diagnostics:Dictionary=m.district_diagnostics
  check(not m.district_pilot.is_empty(),"complete vertical district slice "+str([seed_number,diagnostics]))
  if m.district_pilot.is_empty():continue
  var data:Dictionary=m.district_pilot
  var centre:String=data.plaza.zone
  var suburb:String=data.origin_station.zone
  var clinic:String=data.hospital.zone
  check(m.owners[centre]=="redneck" and m.owners[suburb]=="redneck" and m.owners[clinic]=="beaver","role respects faction geography")
  check(suburb in m.district_plans[centre].adjacent and clinic in m.district_plans[suburb].adjacent,"required neighbors really share a cardinal edge")
  check(not m.district_plans[centre].reason.is_empty() and diagnostics.selected_rank>0,"role decision is diagnosable")
  if seed_number==42:check([centre,suburb,clinic]==["zone-4-3","zone-4-2","zone-4-1"],"known pilot roles, no fixed coordinates forced into generator")
  fingerprints[hash([centre,suburb,clinic,data.plaza.position,data.hospital.position])]=true
  var portal:=Portals.new();portal.setup(m)
  var hospital:Dictionary=m.civic_sites[clinic].hospital
  var physical:=portal.at(hospital.id)
  check(not physical.is_empty() and physical.approach.is_equal_approx(data.hospital.approach) and physical.door.is_equal_approx(data.hospital.service_door),"planned hospital uses exact existing gameplay registry")
  for key:String in ["shop","home"]:
   var site:Dictionary=data[key]
   var door:=portal.at(site.portal_id)
   if not door.is_empty():
    var wall:=Geometry.new();wall.setup(door.building)
    check(not wall.blocked(site.approach,18.) and Vector2(door.door).is_equal_approx(site.service_door),"portal and clear approach agree "+key)
   else:check(false,"actual building was installed: "+key)
  var vendor_site:Dictionary=portal.at(data.shop.portal_id)
  var stalls:Array=m.chunks[data.plaza.cell].props.filter(func(prop):return prop.get("district_market_stall",false))
  check(stalls.size()==2 and Vector2(vendor_site.building.district_stall_workpoint).is_equal_approx(data.plaza.workpoint),"two physical market stands and one explicit open-air seller point")
  for stall:Dictionary in stalls:
   check(Rect2(data.plaza.footprint).has_point(stall.position) and Vector2(stall.position).distance_to(data.plaza.workpoint)>45.,"stall fits off the pedestrian aisle")
  var roads:=Roads.new();roads.setup(m)
  var bus:=roads.bus_graph()
  var aa:Dictionary=data.origin_station
  var bb:Dictionary=data.destination_station
  check(aa.position.distance_to(bb.position)>=Planner.METRO_DISTANCE,"separate entrances avoid walk-length duplicates")
  for station:Dictionary in [aa,bb]:
   var row:Dictionary=m.district_plans[station.zone].transit[0]
   check(row.station_id=="metro:"+str(station.zone) and row.street_entrance.is_equal_approx(station.approach),"stable transit contract")
   check(bus.has_point(station.road_id) and bus.get_point_position(station.road_id).is_equal_approx(station.road_join),"station joins actual arterial bus graph")
  check(bus.has_point(aa.road_id) and bus.has_point(bb.road_id) and not bus.get_id_path(aa.road_id,bb.road_id).is_empty(),"both stations connect on real road graph")
  for key:String in ["plaza","shop","home","origin_station","destination_station","hospital"]:
   var site:Dictionary=data[key]
   check(not m.flooded(site.footprint) and m.province(site.cell)==site.zone,"dry physical parcel in right zone: "+key)
   for segment:Dictionary in m.country.nearby_segments(site.cell):
    check(not District.collision_with_route(site.footprint,segment,segment.width*.5+11.5),"no parcel consumes pavement or a parking lane")
  for pair in [["centre_to_suburb","plaza","origin_station"],["market_walk","plaza","shop"],["hospital_walk","destination_station","hospital"],["intercity_road","origin_station","destination_station"]]:
   var path:PackedVector2Array=data[pair[0]]
   check(path.size()>=3 and path[0].is_equal_approx(data[pair[1]].approach) and path[-1].is_equal_approx(data[pair[2]].approach),"path endpoints are real access positions: "+pair[0])
   for j in range(1,path.size()):
    check(path[j].is_finite() and path[j].distance_to(path[j-1])<520.,"bounded continuous steps: "+pair[0])
  print("District plan seed=%d roles=%s hospital=%s diagnostics=%s"%[seed_number,[centre,suburb,clinic],hospital.id,diagnostics])
 if seed_list.size()>1:check(fingerprints.size()==seed_list.size(),"different seeds don't repeat the pilot layout")
 print("District plan physical proof: %d/%d, %dms, no GUI/Android measurement."%[checks-failed,checks,Time.get_ticks_msec()-t])
 quit(1 if failed else 0)
