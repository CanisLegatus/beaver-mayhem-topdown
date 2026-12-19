extends SceneTree
# Cold access through the production loader, then cross the world beyond
# the cache capacity. Offline test, no generator and no scene-position teleport.
func _init():
 call_deferred("_probe")
func _probe():
 var m=preload("res://scripts/world/world_data.gd").new()
 var archive=preload("res://scripts/world/fixed_world_pack.gd").new()
 if not archive.open_into(m):quit(1);return
 if archive.page_reads!=0 or not archive.cache.is_empty():quit(2);return
 if m.country.preview_point_ids.is_empty():quit(7);return
 for id in m.country.graph.get_point_ids():
  var p:Vector2=m.country.graph.get_point_position(id)
  var mapped:int=m.country.preview_point_ids.get(m.country._preview_key(p),-1)
  if mapped<0 or m.country._preview_key(m.country.graph.get_point_position(mapped))!=m.country._preview_key(p):quit(8);return
 var corners:=[Vector2i.ZERO,Vector2i(0,256),Vector2i(256,0),Vector2i(256,256)]
 var route:Array=corners.duplicate()
 for x in range(0,257,4):route.append(Vector2i(x,128))
 var max_fetch_us:=0
 var first:Array
 for cell:Vector2i in route:
  var begin:=Time.get_ticks_usec()
  var d:Dictionary=m.chunk_at(cell)
  max_fetch_us=maxi(max_fetch_us,Time.get_ticks_usec()-begin)
  if d.get("cell")!=cell or not d.get("buildings") is Array or not d.get("props") is Array or d.get("enemy_spawns",[]).is_empty() or not d.has("regional_details"):quit(3);return
  if not d.buildings.is_empty() and not is_same(d.buildings,m.chunks[cell].buildings):quit(4);return
  if archive.cache.size()>archive.CACHE_LIMIT:quit(5);return
  if cell==Vector2i.ZERO:first=d.props.duplicate(true)
 if archive.cache.has(Vector2i.ZERO) or m.chunk_at(Vector2i.ZERO).props!=first:quit(6);return
 print("WORLD30_PAGES tested=",route.size()," checksum_errors=0, cache=",archive.cache.size()," max_fetch_us=",max_fetch_us)
 quit(0)
