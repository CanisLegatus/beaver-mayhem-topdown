extends SceneTree
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const Data=preload("res://scripts/world/world_data.gd")
const Parking=preload("res://scripts/world/metropolis_parking.gd")
const Road=preload("res://scripts/world/campaign_districts.gd")
func _initialize()->void:_run.call_deferred()
func _run()->void:
 var m:=Data.new()
 var archive:=Pack.new()
 if not archive.open_into(m):printerr("RECOVERY base failed");quit(2);return
 var ok:=archive.install_metropolis(m)
 if not ok:
  var zone:Dictionary=m.bases.get(Parking.ZONE,{})
  print("RECOVERY PARKING BASE ",zone.get("road_entry")," site=",m.civic_sites.get(Parking.ZONE,{}).get("police",{}))
  for r in [Parking.YARD,Parking.BAY]:
   print("AREA ",r," building_clear ",Parking._building_clear(m,r)," yard_clear ",Parking._yard_clear(m,r))
   for e:Dictionary in m.country.nearby_segments(Vector2i((r.get_center()/800.).floor())):
    if Road.collision_with_route(r,e,float(e.width)*.5+4.):print(" crossing ",e)
  print("JOIN MERGE=",Parking._join_exists(m,Parking.MERGE)," BASE=",Parking._join_exists(m,zone.road_entry))
  quit(2);return
 var count:=0
 var roads:=0
 for cell:Vector2i in archive.metropolis.pages:
  var page:=m.chunk_at(cell)
  if page.is_empty():quit(2);return
  for lot:Dictionary in page.buildings:
   if not lot.has("metro_tower"):continue
   count+=1
   for e:Dictionary in m.country.nearby_segments(cell):
    if Road.collision_with_route(lot.rect,e,float(e.width)*.5):roads+=1
 print("RECOVERY OK layout=",archive.layout_id," stamp=",archive.root_stamp," city=",archive.metropolis.city.id," pages=",archive.metropolis.pages.size()," lots=",count," road overlaps=",roads," case=",archive.case_baseline().people.size()," cache=",archive.cache.size())
 quit(0 if roads==0 and archive.metropolis.pages.size()==181 else 2)
