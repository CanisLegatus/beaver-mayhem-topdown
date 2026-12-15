extends SceneTree
# Seeded native world plots, original portal path/geometry and save reload.
const Game=preload("res://scripts/game.gd")
const Guard=preload("res://scripts/jobs/guard_post.gd")
const Save=preload("res://scripts/investigation/save_store.gd")
const Calendar=preload("res://scripts/strategy/civilian_life.gd")
const Portals=preload("res://scripts/interiors/portals.gd")
var g
var failures:=0
var checks:=0

func _initialize()->void:_run.call_deferred()

func _check(ok:bool,what:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL guard post: ",what)

func _frames()->void:
 await physics_frame;await physics_frame
 await process_frame;await process_frame

func _sample(door:Vector2,normal:Vector2)->Array:
 var result=[]
 for depth in [-31.,-10.,2.,12.,30.,52.,67.]:
  for side in [-69.,-36.,0.,36.,69.]:
   result.append(g.level.blocked(door+normal*depth+normal.orthogonal()*side,19.))
 return result

func _approach(point:Vector2)->void:
 g.player.position=point
 g.level.stream_at(point,true)
 g.camera.reset_smoothing();g.camera.force_update_scroll()
 g.external_action_age=0.0
 await _frames()

func _seed_world(seed:int)->Array:
 g.start_level(seed,8);g.resume();g.sound.muted=true;g.set_immortal(true)
 var portals=Portals.new()
 portals.setup(g.level.model)
 var frame=Guard.install(g)
 _check(is_instance_valid(frame),"guard registry created seed "+str(seed))
 if frame==null:return []
 var selected:Array=frame.selected
 _check(selected.size()>0 and selected.size()<=3,"some, not all lots repurposed seed "+str(seed))
 var signatures=[]
 for e in selected:
  var before:Dictionary=portals.at(e.id)
  _check(before.kind=="barn" and before.role=="shed" and not e.building.has("civic_kind"),"only empty-purpose sheds become a guard post")
  _check(e.kind=="waste_post" and e.role=="guard" and e.label==Guard.LABEL,"same actual door now signs a guard post")
  _check(before.rect==e.rect and before.door==e.door and before.approach==e.approach and before.normal==e.normal,"native rect, direction, threshold and approach unchanged")
  signatures.append([e.id,e.rect,e.door,e.approach,e.guard_palette])
  var from:Vector2=e.guard_walk[-1]
  await _approach(from)
  frame._update()
  var resolved:Dictionary=g.building_portals.resolve(g.level,e.id)
  _check(not resolved.is_empty(),"loaded portal resolves "+str(e.id))
  if resolved.is_empty():continue
  var point:Vector2=resolved.approach
  _check(g.line_clear(from,point) and not g.level.blocked(point,19.),"road to booth uses a clear original approach")
  var art=frame.mounted.get(e.id)
  _check(is_instance_valid(art),"physical building got new roof, bins and lamp")
  if is_instance_valid(art):
   _check(is_same(e.building,art.get_parent().data) and art.bounds.encloses(art.booth) and art.bounds.encloses(art.roof_panel),"painted hut fits inside real building")
   _check(art.bins.size()>=2 and art.bins.all(func(r):return art.bounds.encloses(r)),"visible containers cover old solid fixtures, not the street")
   _check(art.find_children("*","CollisionObject2D",true,false).is_empty(),"decoration adds no new collision")
  await _approach(point)
  _check(g.work_board.at_site(resolved),"native hire reach check accepts doorstep")
  _check(g.building_portals.nearby(g.level,point).get("id","")==e.id,"same normal nearby index finds the doorway")
 # All other portal records should remain exact, including houses, shops and services.
 for id:String in portals.by_id:
  var original:Dictionary=portals.by_id[id]
  var updated:Dictionary=g.building_portals.by_id[id]
  if original.kind=="barn" and original.role=="shed" and updated.kind==Guard.KIND:continue
  if original.kind!=updated.kind or original.role!=updated.role or original.label!=updated.label:
   _check(false,"changed non-guard portal "+id)
 _check(Guard.install(g)==frame,"reentrant install doesn't remap or duplicate the scene")
 print("Guard seed ",seed," posts=",signatures)
 return signatures

func _run()->void:
 root.size=Vector2i(960,540)
 g=Game.new();root.add_child(g);await process_frame
 var first:Array
 for seed in [42,7,17,121,812]:
  var result:=await _seed_world(seed)
  if seed==42:first=result
 if first.is_empty():
  g.queue_free();await process_frame;quit(1);return
 g.start_level(42,8);g.resume();g.sound.muted=true
 var e:Dictionary=g.building_portals.at(first[0][0])
 await _approach(e.approach)
 var prior_sample:=_sample(e.door,e.normal)
 var chunk=g.level.loaded[e.cell]
 var prior_colliders:int=chunk.find_children("*","CollisionObject2D",true,false).size()
 var registry:=Guard.install(g)
 registry._update()
 var first_key:String=first[0][0]
 _check(registry.selected[0].id==first_key and registry.selected[0].guard_palette==first[0][4],"same seed chooses same site and art")
 _check(prior_colliders==chunk.find_children("*","CollisionObject2D",true,false).size() and _sample(e.door,e.normal)==prior_sample,"physics and navigation unchanged")
 var real:Dictionary=g.building_portals.resolve(g.level,first_key)
 var day:=float(g.strategy.state.time)
 g.strategy.state.time=fposmod(21.75*Calendar.DAY/24.-Calendar.OPEN,Calendar.DAY)
 registry._update()
 var art=registry.mounted.get(first_key)
 _check(is_instance_valid(art) and art.night>.7,"night light comes on by actual world clock")
 _check(g.work_board.at_site(g.building_portals.resolve(g.level,first_key)) and not g.work_board.resolve(first_key).is_empty(),"post remains an accessible physical job site at night")
 g.enter_building()
 await _frames()
 _check(g.mode=="building" and g.active_portal.id==first_key and g.separated.portal.label==Guard.LABEL,"normal action enters an actual world interior")
 if g.mode=="building":g._close_separate()
 var save:=Save.new()
 var path:="user://guard-post-regression.dat"
 _check(save.save_game(g,path)==OK,"native campaign save before reload")
 _check(save.load_game(g,path)==OK,"native campaign restore")
 DirAccess.remove_absolute(path)
 # Product adds this same installation hook before restoring any active job.
 registry=Guard.install(g)
 _check(registry.selected[0].id==first_key and registry.selected[0].rect==real.rect and registry.selected[0].door==real.door,"save reload regenerates same unique workplace")
 g.strategy.state.time=day
 var restored:Dictionary=g.building_portals.resolve(g.level,first_key)
 await _approach(restored.approach)
 registry._update()
 var node=registry.mounted.get(first_key)
 _check(is_instance_valid(node) and g.work_board.at_site(restored),"loaded geometry and address agree after reload")
 # Generic sheds do not have a projectile destruction path. Honor the existing
 # portal's destroyed flag without inventing combat state or modifying collisions.
 restored.building["destroyed"]=true
 registry._update()
 _check(g.building_portals.at(first_key).is_empty() and g.work_board.resolve(first_key).is_empty(),"destroyed portal closes work access")
 _check(is_instance_valid(node) and not node.intact and node.roof_cover.modulate.a==0.0,"destroyed shell turns off canopy and lamp")
 restored.building.erase("destroyed")
 registry._update()
 _check(not g.building_portals.resolve(g.level,first_key).is_empty() and node.intact,"restored flag returns same site without rebuilding roads")
 g.queue_free()
 await _frames()
 print("GUARD POST ",checks-failures,"/",checks)
 quit(1 if failures>0 else 0)
