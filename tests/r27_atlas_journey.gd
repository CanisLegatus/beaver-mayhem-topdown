extends "res://tests/atlas_hidden_work.gd"
# Exercise the real world, discovery, native touch, live street service pins and closing.
const ServiceRecords=preload("res://scripts/strategy/atlas_service_markers.gd")
func run()->void:
 root.size=Vector2i(1280,720);root.content_scale_size=root.size
 root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
 g=Game.new();root.add_child(g)
 var end:=Time.get_ticks_msec()+120000
 while (not is_instance_valid(g.player) or g.mode=="loading") and Time.get_ticks_msec()<end:await process_frame
 if not is_instance_valid(g.player) or g.level.model.generation!=12:quit(2);return
 g.resume();g.sound.muted=true;g.set_immortal(true)
 var buckets:={}
 var addresses:=ServiceRecords.collect(g)
 for r:Dictionary in addresses:
  if r.kind=="home":continue
  var p:Dictionary=g.building_portals.at(r.id)
  var cell:Vector2i=p.cell
  # The fixture walks across the owner's parcel, not just its door bucket.
  if Vector2i((Vector2(p.approach)/800.).floor())!=cell:continue
  if not buckets.has(cell):buckets[cell]=[]
  buckets[cell].append(p)
 var keys:=buckets.keys()
 keys.sort_custom(func(a,b):return buckets[a].size()>buckets[b].size())
 var visited:=0
 for cell:Vector2i in keys:
  if visited>=2:break
  var p:Dictionary=buckets[cell][0]
  g.player.position=p.approach
  g.level.stream_at(g.player.position,true)
  await frames(3)
  check(await open_atlas(),"real HUD opens after discovering service parcel")
  if not is_instance_valid(m):quit(1);return
  # Center on player, then use native two-contact zoom and a single-contact pan.
  m.recenter()
  for i in 5:await pinch()
  var t:=panorama(Vector2(230,220));touch(1,t,true)
  drag(1,t+Vector2(12,7),Vector2(12,7));touch(1,t+Vector2(12,7),false)
  await frames(6)
  var expected:={}
  for r:Dictionary in ServiceRecords.collect(g):
   if r.visible:expected[r.id]=r
  check(m.atlas.lod==2 and m.atlas.ready,"pinch triggered first street zoom")
  check(m.atlas.services==expected and expected.size()>visited,"positive service record set exactly equals exhaustive index")
  check(m.atlas.live.has(p.id),"service hit-test marker actually drawn in panned viewport")
  print("R27_ATLAS_JOURNEY visit=",visited+1," parcel=",cell," known=",g.level.explored.size()," service count=",expected.size()," actual visible POI ",p.id)
  check(await close_atlas(),"real back button returns to street")
  visited+=1
 check(visited==2,"two different service parcels discovered")
 g.queue_free();await frames(4)
 print("R27_ATLAS_JOURNEY ",checks-failures,"/",checks)
 quit(int(failures>0))
