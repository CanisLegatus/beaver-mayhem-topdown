extends SceneTree
# Stable eager registry versus Fixed ×30 metadata indexing on the identical lots.
const Pack=preload("res://scripts/world/fixed_world_pack.gd")
const World=preload("res://scripts/world/world_data.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
var bad:=0
var checks:=0
class LevelStub extends RefCounted:
 var game:Node
 var barriers:Array[Rect2]=[]
 func blocked(point:Vector2,padding:=18.0)->bool:
  return barriers.any(func(r:Rect2):return r.grow(padding).has_point(point))

func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:bad+=1;printerr("FAIL ",label)
func rss() -> int:
 if OS.get_name()!="Linux":return 0
 var result:Array=[]
 if OS.execute("ps",["-o","rss=","-p",str(OS.get_process_id())],result)!=0 or result.is_empty():return 0
 return int(str(result[0]).strip_edges())
func ids(entries:Array)->Array:
 return entries.map(func(p):return p.id)

func run():
 var m:=World.new()
 var pack:=Pack.new()
 if not pack.open_into(m):
  printerr("Bake the fixed atlas before this test");quit(2);return
 var lazy:=Portals.new()
 var before:=rss()
 var started:=Time.get_ticks_msec()
 lazy.setup(m)
 var lazy_ms:=Time.get_ticks_msec()-started
 var lazy_kib:=rss()-before
 check(lazy._eager.size()==49 and lazy._door_cache.is_empty(),"fresh registry materializes only HQs and pinned roles")
 check(pack.page_reads==0,"portal setup never hydrated geographic pages")
 var nav:=LevelStub.new()
 if "--profile-only" in OS.get_cmdline_user_args():
  print("WORLD30_LAZY_PORTALS setup_ms=",lazy_ms," rss_increment_kib=",lazy_kib," lots=",lazy._lot_refs.size())
  quit(1 if bad else 0);return
 var eager:=Portals.new()
 m.world_pack=null
 before=rss()
 started=Time.get_ticks_msec()
 eager.setup(m)
 var eager_kib:=rss()-before
 var eager_ms:=Time.get_ticks_msec()-started
 m.world_pack=pack
 var addresses:Array=eager.by_id.keys()
 check(addresses.size()==lazy._lot_refs.size()+49,"all normal and civic lot addresses plus HQs retained")
 var remote:Dictionary={}
 var crossed:=0
 for id:String in addresses:
  var p:Dictionary=eager.by_id[id]
  var q:=lazy.at(id)
  if p!=q or not is_same(p.building,q.get("building")):
   check(false,"canonical reference and descriptor preserved for "+id);break
  if p.door.distance_squared_to(m.spawn)>50000.0*50000.0:remote=p
  var bucket:=Vector2i((Vector2(p.door)/800.0).floor())
  if p.cell!=bucket:
   crossed+=1
   check(lazy.in_door_cell(bucket).has(p),"actual door coordinates put "+id+" in adjacent bucket")
 check(not remote.is_empty(),"test selected a distant unclipped entrance")
 check(lazy.at("building-2-2-999999").is_empty() and lazy.at("civic-no-such-name").is_empty(),"malformed/missing address lookup is empty")
 for scope:Array in [[["shop","police","hospital","civil_admin"],[]],[[],["shed"]],[["hq","barn"],["tavern","shop"]]]:
  check(ids(eager.query(scope[0],scope[1]))==ids(lazy.query(scope[0],scope[1])),"filter results and deterministic ordering match")
 var origin:Vector2=m.spawn
 var nearby_kinds:=["house","cabin","shop","tavern","hospital"]
 check(ids(eager.query(nearby_kinds,[],origin,5000.0))==ids(lazy.query(nearby_kinds,[],origin,5000.0)),"radius query exact approach-distance parity")
 if not remote.is_empty():
  check(eager.nearby(nav,remote.approach)==lazy.nearby(nav,remote.approach) and lazy.resolve(nav,remote.id).get("id","")==remote.id,"remote threshold and direct resolve match")
  check(eager.nearby(nav,m.spawn)==lazy.nearby(nav,m.spawn),"spawn thresholds match")
  remote.building.destroyed=true
  check(lazy.at(remote.id).is_empty() and eager.at(remote.id).is_empty(),"live destroyed field immediately disables remote portal")
  remote.building.erase("destroyed")
  check(lazy.resolve(nav,remote.id).get("id","")==remote.id,"repair restores the same entrance")
 var pinned:Array=pack.guard_plots
 check(not pinned.is_empty(),"atlas includes pinned job portals")
 if not pinned.is_empty():
  var id:String=pinned[0].id
  var post:=lazy.at(id)
  if not post.is_empty():
   post.kind="waste_post"
   check(lazy.at(id).get("kind","")=="waste_post" and ids(lazy.query(["waste_post"])).has(id),"in-place guard role preserved under lazy lookup/query")
  else:check(false,"guard address resolves")
 check(lazy._door_cache.size()<=Portals.DOOR_CACHE_LIMIT and pack.page_reads==0,"bounded door cache, no remote page reads")
 # The packaged seed contains no cross-chunk doors. Verify this explicitly
 # with a synthetic extension of an ordinary lot into the next door bucket.
 var cell:=Vector2i.ZERO
 m.chunks[cell]={"buildings":[{"type":"house","rect":Rect2(40,770,120,110)}]}
 lazy.setup(m);m.world_pack=null;eager.setup(m);m.world_pack=pack
 var edge:=lazy.at("building-0-0-0")
 var next:=Vector2i((Vector2(edge.door)/800.0).floor())
 check(next!=cell and lazy.in_door_cell(next).has(edge) and eager.in_door_cell(next).has(edge),"lot that crosses chunk border is found from actual door cell")
 check(eager.nearby(nav,edge.approach)==lazy.nearby(nav,edge.approach),"edge doorway reach and threshold unchanged")
 print("World30 portals checks=",checks," errors=",bad," lots=",addresses.size()," crossed=",crossed,
  " eager_ms=",eager_ms," lazy_ms=",lazy_ms," eager_kib=",eager_kib," lazy_kib=",lazy_kib)
 quit(1 if bad else 0)
