extends SceneTree
## Uses the real atlas map's data contract, not 2D sprite fixtures.
const Services=preload("res://scripts/strategy/atlas_service_markers.gd")
const Game=preload("res://scripts/game.gd")
var checks:=0
var failures:=0

func _initialize():run.call_deferred()

func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok:
  failures+=1
  if failures<=20:printerr("FAIL atlas marker: ",label)

func _in(p:Vector2,glyph:Dictionary,half_width:float)->bool:
 for r:Rect2 in glyph.get("rects",[]):
  if r.has_point(p):return true
 for d:Vector3 in glyph.get("dots",[]):
  if p.distance_squared_to(Vector2(d.x,d.y))<d.z*d.z:return true
 for stroke:Array in glyph.get("paths",[]):
  for i in range(1,stroke.size()):
   if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,stroke[i-1],stroke[i]))<half_width*half_width:return true
 return false

func _glyphs()->void:
 for radius:int in [6,8,11]:
  var surfaces:Dictionary={}
  for kind:String in Services.KINDS:
   var glyph:Dictionary=Services.GLYPHS.get(kind,{})
   var ink_mask:=PackedByteArray()
   for y in range(-radius,radius):
    for x in range(-radius,radius):
     var p:=Vector2(x+.5,y+.5)/float(radius)
     ink_mask.append(int(_in(p,glyph,maxf(1.25,float(radius)*.17)*.5/float(radius))))
   _check(not glyph.is_empty() and ink_mask.count(1)>12,"each solid-ink marker reads at %d px radius"%radius)
   for other:String in surfaces:
    var a:=0
    var b:=0
    for i in ink_mask.size():
     if ink_mask[i]!=0 or surfaces[other][i]!=0:b+=1
     if ink_mask[i]!=0 and surfaces[other][i]!=0:a+=1
    _check(a<float(b)*.67,"no near-identical silhouettes (%s vs %s, r=%d)"%[kind,other,radius])
   surfaces[kind]=ink_mask

func _index(xs:Array)->Dictionary:
 var by_id:Dictionary={}
 for m:Dictionary in xs:
  by_id[m.id]=m
 return by_id

func _at(g,id:String)->Dictionary:
 return _index(Services.collect(g)).get(id,{})

func _foot(g,row:Dictionary)->void:
 var raw:Dictionary=g.building_portals.at(row.id)
 if raw.is_empty():
  _check(false,"real portal exists");return
 var safe:Dictionary=g.building_portals.resolve(g.level,row.id,row.pos+Vector2(raw.normal).orthogonal()*55.)
 if safe.is_empty():
  _check(false,"real arrival resolves at street");return
 _check(row.pos==raw.door,"door mark remains fixed if curb moves")
 g.player.position=safe.approach
 g.level.stream_at(safe.approach,true)
 g.external_action_age=0.0
 await physics_frame;await physics_frame;await process_frame
 _check(_at(g,row.id).get("visible",false),"actual arrival explores only visitable chunk")
 var match:Dictionary=g.nearby_building()
 _check(match.get("id","")==row.id and match.get("kind","")==row.kind,"marker's approach yields the same UI interaction")
 if match.get("id","")!=row.id:return
 var evt:=InputEventKey.new();evt.keycode=KEY_G;evt.physical_keycode=KEY_G;evt.pressed=true
 g._input(evt);await process_frame
 _check(g.mode=="building" and g.active_portal.id==row.id,"G enters the selected POI")
 if g.mode=="building":
  g._close_separate();await process_frame
  _check(g.mode=="playing" and g.player.position.distance_to(safe.approach)<15.0,"same sidewalk on exit")

func run()->void:
 _glyphs()
 if "--model-only" in OS.get_cmdline_user_args():
  print("Atlas marker glyph masks: ",checks," checks; ",failures," failures")
  quit(1 if failures else 0);return
 root.size=Vector2i(960,540)
 var game=Game.new();root.add_child(game);await process_frame
 game.set_immortal(true);game.sound.muted=true
 var m=game.level.model
 _check(m.generation==9 and game.world_seed==42,"fixture uses real Gen9 seed42")
 if m.generation!=9 or m.district_pilot.is_empty():
  game.queue_free();await process_frame;quit(1);return
 var list:=Services.collect(game)
 var entries:=_index(list)
 _check(entries.size()==list.size() and not list.is_empty(),"stable unique IDs")
 _check(Services.collect(game)==list,"no dependence on RNG or view coordinates")
 var count:Dictionary={}
 var visible:=0
 for class_ in Services.KINDS:count[class_]=0
 for row:Dictionary in list:
  count[row.kind]+=1
  var actual:Dictionary=game.building_portals.by_id.get(row.id,{})
  var data_cell:Vector2i=game.level.home_site.cell if row.kind=="home" else actual.cell
  var known:bool=game.level.explored.get(data_cell,false)
  _check(row.visible==known and row.label!="" and row.pos.is_finite(),"valid visible flag/label/coordinates")
  _check(row.pos==(game.level.home_site.door if row.kind=="home" else actual.door),"fixed actual entrance")
  visible+=int(row.visible)
 _check(visible<list.size(),"unexplored entries not marked as visible")
 for kind:String in Services.KINDS:_check(count[kind]>0,"real POI "+kind)
 _check(count.home==1 and entries.get(Services.HOME_ID,{}).get("role","")=="player_home","player home only, not ordinary houses")
 var hospital:Dictionary=entries[m.district_pilot.hospital.portal_id]
 var shop:Dictionary=entries[m.district_pilot.shop.portal_id]
 var police:Dictionary=entries["civic-police-zone-4-1"]
 var admin:Dictionary=entries["civic-civil_admin-zone-4-1"]
 print("Atlas marker seed=",game.world_seed," counts=",count," visible=",visible," examples=",[hospital,police,admin,shop,entries[Services.HOME_ID]])
 await _foot(game,shop)
 await _foot(game,hospital)
 await _foot(game,police)
 var b:Dictionary=game.building_portals.by_id[hospital.id].building
 var saved:Dictionary=b.duplicate()
 b["destroyed"]=true
 _check(_at(game,hospital.id).is_empty(),"destroyed building removed from source and index rebuild")
 if saved.has("destroyed"):b.destroyed=saved.destroyed
 else:b.erase("destroyed")
 var territory:Dictionary=game.strategy.state.territories[hospital.district]
 var original:=str(territory.owner)
 territory.owner="outcast"
 var changed:=_at(game,hospital.id)
 _check(changed.faction=="outcast" and changed.label==hospital.label and changed.role==hospital.role and changed.pos==hospital.pos,
  "ownership changes color category, not native service label or entrance")
 territory.owner=original
 var times:Array[int]=[]
 for _i in 20:
  var begin:=Time.get_ticks_usec()
  Services.collect(game)
  times.append(Time.get_ticks_usec()-begin)
 times.sort()
 print("Atlas one snapshot size=",list.size()," p50_us=",times[10]," max_us=",times[-1]," (not a frame render)")
 game.queue_free();await process_frame
 print("Atlas service markers ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
