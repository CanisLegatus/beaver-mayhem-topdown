extends Node
## Listener-local district layer. Nothing is added to the world generator, NPC
## list, save, music, SFX or metro PA. Exactly two players, one scoped filter.
const ROOT := "res://assets/audio/district/"
const Home=preload("res://scripts/home/state.gd")
const CIV=preload("res://scripts/strategy/civilian_life.gd")
const SILENCE := -76.0
const UPDATE := .115
const SPECS:={
 "plaza":["square",470.,-14.0],
 "suburb":["verge",550.,-19.0],
 "water":["water",410.,-15.0],
 "logs":["timber",285.,-17.0],
 "vent":["hangar",295.,-17.0],
}
const USES:={
 "plaza":"plaza","square":"plaza","market":"plaza","central_square":"plaza","civic_square":"plaza",
 "park":"suburb","suburb":"suburb","residential":"suburb","housing":"suburb","residence":"suburb",
 "water":"water","dam":"water","riverbank":"water","pond":"water","waterfront":"water",
 "logs":"logs","timber":"logs","sawmill":"logs","log_yard":"logs","woodlot":"logs",
 "sx_lab":"vent","sx_hangar":"vent",
}

# Near/far attenuation in dB and low-pass in Hz. These only color a source
# that actually exists outside. No doorway loop or changes to foot contacts.
const SHELLS:={
 "beaver":[-7.0,-22.0,3520.,760.],
 "redneck":[-6.0,-18.0,4180.,1100.],
 "spacex":[-10.0,-28.0,2780.,535.],
 "neutral":[-8.0,-20.0,3500.,945.],
 "outcast":[-8.0,-22.0,3250.,880.],
}

class Voice:
 var id:=""
 var source:=Vector2.ZERO
 var db:=-76.0
 var player:AudioStreamPlayer2D

var game
var model
var prepared:Dictionary={}
var material_cache:Dictionary={}
var streams:Dictionary={}
var voices:Array[Voice]=[]
var bus:StringName=&""
var filter:AudioEffectLowPassFilter
var clock:=0.0
var wall:=0.0
var aperture_db:=0.0
var cutoff_hz:=9100.0
var focused:=true
var provider:Callable

static func install(owner, host:Node):
 for child in host.get_children():
  if child.get_script()==load("res://scripts/systems/district_soundscapes.gd"):return child
 var layer=load("res://scripts/systems/district_soundscapes.gd").new()
 host.add_child(layer)
 layer.setup(owner)
 return layer

func setup(owner)->void:
 game=owner
 process_mode=Node.PROCESS_MODE_ALWAYS
 for i in 2:
  var voice:=Voice.new()
  var p:=AudioStreamPlayer2D.new()
  p.max_distance=1850.0
  p.attenuation=.35
  p.panning_strength=1.05
  p.volume_db=SILENCE
  add_child(p)
  voice.player=p
  voices.append(voice)

static func phase(hour:float)->String:
 if hour>=6.0 and hour<9.0:return "dawn"
 if hour>=9.0 and hour<19.0:return "day"
 if hour>=19.0 and hour<22.0:return "dusk"
 return "night"

static func source_identity(faction:String,role:String,time_phase:String,position:Vector2)->Dictionary:
 return {"faction":faction,"role":role,"time_phase":time_phase,"position":position}

func _mode()->String:
 if not focused or get_tree().paused or not is_instance_valid(game):return ""
 if not is_instance_valid(game.get("sound")) or game.sound.muted or not is_instance_valid(game.get("player")):return ""
 if not is_instance_valid(game.get("level")) or not is_instance_valid(game.get("world")):return ""
 var mode:String=game.mode
 if mode=="playing" and game.world.can_process() and not game.player.dead:return mode
 if mode=="home" and is_instance_valid(game.get("home_room")) and game.home_room.is_visible_in_tree() and game.home_room.can_process() and not game.home_room.suspended:return mode
 if mode=="building" and is_instance_valid(game.get("separated")) and game.separated.is_visible_in_tree() and game.separated.can_process():return mode
 return ""

func _plan_catalog(id:String, local_model)->Array:
 if prepared.has(id):return prepared[id]
 var plans:Variant=local_model.get("district_plans")
 var plan:Dictionary=plans.get(id,{}) if plans is Dictionary else {}
 var usable:Array=[]
 var faction:=str(plan.get("faction",""))
 var parcels:Variant=plan.get("parcels",[])
 if parcels is Dictionary:parcels=parcels.values()
 if parcels is Array:
  for value in parcels:
   if not value is Dictionary or not value.get("footprint") is Rect2:continue
   var rect:Rect2=value.footprint
   if not rect.has_area() or not rect.position.is_finite() or not rect.size.is_finite():continue
   var use:=str(value.get("use","")).to_lower()
   var role:=str(USES.get(use,""))
   if role=="" and use in ["open","green","courtyard","station"] and str(plan.get("role","")) in ["suburb","outskirts"]:role="suburb"
   if role.is_empty():continue
   # Region identity stays independent from unrelated political ownership.
   # Open water and working timber are reserved for the beaver landscape.
   if (role in ["water","logs"] and faction!="beaver") or (role=="plaza" and faction!="redneck"):continue
   var source:=source_identity(faction,role,"day",rect.get_center())
   source.rect=rect
   if role=="vent":
    if faction!="spacex" or str(value.get("portal_id","")).is_empty():continue
    source.portal=str(value.portal_id)
    source.source_id="spacex:vent:"+source.portal
   usable.append(source)
 prepared[id]=usable
 return usable

func _local_materials(cell:Vector2i)->Array:
 if material_cache.has(cell):return material_cache[cell]
 var result:=[]
 var terrain:Dictionary=model.chunk_at(cell) if model.get("world_pack")!=null else model.chunks.get(cell,{})
 if model.owner_at(cell)=="beaver":
  for building in terrain.get("buildings",[]):
   if building.get("campaign_role","")!="sawmill" or not building.get("rect") is Rect2:continue
   var rect:Rect2=building.rect
   var place:=source_identity("beaver","logs","day",rect.get_center())
   place.rect=rect
   result.append(place)
  # Use authored log piles, not every tree or randomly generated twig.
  for prop in model.chunk_props(terrain):
   if prop.get("type","")!="logs" or not prop.get("position") is Vector2:continue
   result.append(source_identity("beaver","logs","day",prop.position))
 elif model.owner_at(cell)=="spacex":
  var buildings:Array=terrain.get("buildings",[])
  for i in buildings.size():
   var b:Dictionary=buildings[i]
   if str(b.get("district_use","")) not in ["sx_lab","sx_hangar"] and str(b.get("campaign_role",b.get("district_role",""))) not in ["sx_lab","sx_hangar"]:continue
   if not b.get("rect") is Rect2 or not b.rect.has_area():continue
   var id:="building-%d-%d-%d"%[cell.x,cell.y,b.get("portal_original_index",i)]
   var site:=source_identity("spacex","vent","day",b.rect.get_center())
   site.rect=b.rect;site.portal=id;site.source_id="spacex:vent:"+id
   result.append(site)
 material_cache[cell]=result
 return result

func _map_sources(point:Vector2,when:String)->Array:
 if provider.is_valid():return provider.call(point,when)
 if model==null or model.generation<9:return []
 var center:=Vector2i(floori(point.x/800.),floori(point.y/800.))
 var found:=[]
 var seen:={}
 for row in range(-1,2):
  for col in range(-1,2):
   var cell:=center+Vector2i(col,row)
   found.append_array(_local_materials(cell))
   var zone:String=model.province(cell)
   if seen.has(zone):continue
   seen[zone]=true
   found.append_array(_plan_catalog(zone,model))
 # This is existing world water, not an emitter location invented by the mix.
 if model.owner_at(center)=="beaver":
  var river:PackedVector2Array=model.river_points
  var nearest_pt:=Vector2.INF
  var distance:=380.0*380.0
  for i in range(1,river.size()):
   var p:=Geometry2D.get_closest_point_to_segment(point,river[i-1],river[i])
   var near:=point.distance_squared_to(p)
   if near<distance:distance=near;nearest_pt=p
  if nearest_pt.is_finite():
   var sound:=source_identity("beaver","water",when,nearest_pt)
   sound.source_id="beaver:river"
   found.append(sound)
 return found

static func _key(spec:Dictionary)->String:
 var p:Vector2=spec.position
 return str(spec.get("source_id","%s:%s:%.1f:%.1f"%[spec.faction,spec.role,p.x,p.y]))

static func _clock_gain(role:String,when:String)->float:
 match role:
  "plaza":return {"day":0.0,"dusk":-5.0,"dawn":-10.0,"night":-19.0}.get(when,0.)
  "suburb":return {"day":0.0,"dusk":-1.5,"dawn":1.5,"night":-7.0}.get(when,0.)
  "logs":return {"day":0.0,"dusk":-4.0,"dawn":-5.0,"night":-13.0}.get(when,0.)
  "vent":return {"day":0.0,"dusk":-2.5,"dawn":-2.0,"night":-5.5}.get(when,0.)
 return 0.0

func _is_active_vent(spec:Dictionary)->bool:
 if spec.get("faction")!="spacex" or not is_instance_valid(game.get("building_portals")):return false
 var site:Dictionary=game.building_portals.at(str(spec.get("portal","")))
 if site.is_empty() or site.get("faction")!="spacex" or site.get("role") not in ["sx_lab","sx_hangar"]:return false
 var asset:Dictionary=site.building
 if asset.get("destroyed",false) or asset.get("powered",true)==false or asset.get("closed",false):return false
 if is_instance_valid(game.get("strategy")):
  var region:String=str(site.get("province",""))
  var state=game.strategy.state
  if state.has_outcast_occupation(region):return false
  if str(state.territories.get(region,{}).get("owner","spacex"))!="spacex":return false
 return true

static func _shell(faction:String,distance:float)->Vector2:
 var preset:Array=SHELLS.get(faction,SHELLS.neutral)
 var depth:=smoothstep(24.0,245.0,distance)
 return Vector2(lerpf(float(preset[0]),float(preset[1]),depth),exp(lerpf(log(float(preset[2])),log(float(preset[3])),depth)))

func _threshold(mode:String)->Vector2:
 if mode=="playing":return Vector2(0.0,9100.0)
 var point:=Vector2.INF
 var room
 var faction:="neutral"
 if mode=="home":
  room=game.home_room
  point=room.cell_center(Home.ENTRY)
  if model!=null:
   var at:Vector2=game.level.home_site.get("door",game.player.global_position)
   faction=model.owner_at(Vector2i(at/800.0))
 elif mode=="building":
  room=game.separated
  var plan:Dictionary=room.plan
  if plan.has("entry"):point=room._centre(plan.entry)
  faction=str(room.portal.get("faction","neutral"))
 if is_instance_valid(room) and point.is_finite():return _shell(faction,Vector2(room.avatar).distance_to(point)*2.0)
 return _shell(faction,90.0)

func _wanted(point:Vector2,when:String,mode:String)->Array:
 var best:Dictionary={}
 var duck:=0.0
 var street:Variant=game.sound.get("street")
 if is_instance_valid(street):duck=4.0*clampf(float(street.get("emphasis"))/.32,0.0,1.0)
 for spec in _map_sources(point,when):
  if not spec is Dictionary:continue
  var role:=str(spec.get("role",""))
  if not SPECS.has(role) or not spec.get("position") is Vector2:continue
  if role=="vent" and not _is_active_vent(spec):continue
  var p:Vector2=spec.position
  if not p.is_finite():continue
  var rect:Variant=spec.get("rect")
  var edge:Vector2=Vector2(clampf(point.x,rect.position.x,rect.end.x),clampf(point.y,rect.position.y,rect.end.y)) if rect is Rect2 else p
  var d:=point.distance_to(edge)
  var radius:=float(SPECS[role][1])
  if d>=radius:continue
  var key:=_key(spec)
  var db:=float(SPECS[role][2])+linear_to_db(1.-smoothstep(0.,radius,d))+_clock_gain(role,when)-duck
  if mode!="playing":db+=aperture_db
  # Merge terrain water with an adjacent waterfront footprint rather than
  # doubling the sound or stealing both slots from trees/timber.
  if role=="water" and best.has(role) and float(best[role].db)>=db:continue
  if not best.has(role) or db>float(best[role].db):
   best[role]={"key":key,"clip":SPECS[role][0],"db":db,"position":edge.lerp(p,.30)}
 var rows:Array=best.values()
 rows.sort_custom(func(a,b):return a.db>b.db if not is_equal_approx(a.db,b.db) else a.key < b.key)
 return rows.slice(0,2)

func _pick(key:String)->Voice:
 for v in voices:
  if v.id==key:return v
 return null

func _ensure_bus()->void:
 if bus!=&"":return
 var i:=AudioServer.bus_count
 AudioServer.add_bus()
 bus=StringName("District_%d"%get_instance_id())
 AudioServer.set_bus_name(i,bus)
 AudioServer.set_bus_send(i,&"Ambience")
 filter=AudioEffectLowPassFilter.new()
 filter.cutoff_hz=9100.;filter.resonance=.55
 AudioServer.add_bus_effect(i,filter)
 for v in voices:v.player.bus=bus

func _stream(name:String)->AudioStreamOggVorbis:
 if not streams.has(name):
  var path:=ROOT+name+".ogg"
  if not ResourceLoader.exists(path,"AudioStreamOggVorbis"):return null
  var loop:=load(path).duplicate() as AudioStreamOggVorbis
  loop.loop=true
  streams[name]=loop
 return streams[name]

func _allocate(rows:Array)->void:
 for row in rows:
  var v:=_pick(row.key)
  if v==null:
   v=_pick("")
   if v==null:continue  # Never interrupt the audible tail of a departing district.
   var clip:=_stream(row.clip)
   if clip==null:continue
   _ensure_bus()
   v.id=row.key
   v.db=SILENCE
   v.player.stream=clip
   v.player.volume_db=SILENCE
   v.player.global_position=row.position
   var offset:=float(posmod(hash(row.key),370))/11.0
   v.player.play(fposmod(offset,maxf(clip.get_length(),1.0)))
  v.source=row.position;v.db=row.db

func _process(dt:float)->void:
 var mode:=_mode()
 if mode.is_empty():_silence();return
 if model!=game.level.model:
  _silence()
  model=game.level.model
  prepared.clear()
  material_cache.clear()
 if model==null or (model.generation<9 and not provider.is_valid()):return
 wall=move_toward(wall,0.0 if mode=="playing" else 1.0,dt*4.)
 var trans:=_threshold(mode)
 aperture_db=move_toward(aperture_db,trans.x,dt*67.)
 cutoff_hz=exp(move_toward(log(cutoff_hz),log(trans.y),dt*7.))
 clock+=dt
 if clock>=UPDATE:
  clock=0.
  var game_time:=0.0
  if is_instance_valid(game.get("strategy")):game_time=float(game.strategy.state.time)
  var when:=phase(fposmod(game_time+CIV.OPEN,CIV.DAY)*24.0/CIV.DAY)
  for v in voices:v.db=SILENCE
  _allocate(_wanted(game.player.global_position,when,mode))
 if is_instance_valid(filter):filter.cutoff_hz=cutoff_hz
 for v in voices:
  if v.id.is_empty():continue
  if v.db>SILENCE:v.player.global_position=v.player.global_position.lerp(v.source,minf(1.0,dt*7.0))
  v.player.volume_db=move_toward(v.player.volume_db,v.db,dt*(105. if v.db>SILENCE else 76.))
  if v.db==SILENCE and v.player.volume_db<=-69.:_stop(v)
 if bus!=&"" and voices.all(func(v):return v.id.is_empty()):_silence()

func _stop(v:Voice)->void:
 v.player.stop()
 v.player.stream=null
 v.player.volume_db=SILENCE
 v.id="";v.db=SILENCE

func _silence()->void:
 if bus!=&"":
  for v in voices:
   _stop(v)
   v.player.bus=&"Ambience"
  var i:=AudioServer.get_bus_index(bus)
  if i>0:AudioServer.remove_bus(i)
  bus=&"";filter=null
 clock=UPDATE

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
  focused=false
  if is_inside_tree():_silence()
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:focused=true

func _exit_tree()->void:
 _silence()
