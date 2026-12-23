extends RefCounted
## Per-campaign house state; stores only successful entries and claimed cash.
const Places=preload("res://scripts/social_dialogue/placements.gd")
const QTE=preload("res://scripts/interiors/house_qte.gd")
const HOMES:=["house","cabin","mansion","lodge","cottage","farmhouse","izba","residence","residential"]
const ALARM_PATH:="res://assets/audio/house_alarm.res"
const ALARM_RADIUS:=480.0
const RESULT_DELAY:=.85
var breached:Dictionary={}
var claimed:Dictionary={}
var panel:Control
var pending:Dictionary={}
var voice:AudioStreamPlayer
var alarm_left:=0.0
var alarm_site:Dictionary={}
var event_number:=0
var occupancy_id:=""
var occupancy_until:=-INF
var occupancy_open:=false
var rng:=RandomNumberGenerator.new()

func _init()->void:rng.randomize()

static func _roll(seed_value:int,id:String,trait_name:String)->int:
 return ("%s:%d:%s"%[trait_name,seed_value,id]).sha256_buffer().decode_u32(0)%1000

static func residential(portal:Dictionary)->bool:
 return str(portal.get("kind")) in HOMES and portal.get("role","") not in ["hq","shop","hotel","station","guard","waste_post","archive","chapel"]

func locked(g,portal:Dictionary,recheck:=false)->bool:
 if not residential(portal) or not g.strategy.state.civic_enabled:return false
 var id:=str(portal.id)
 if id==g.residence_id or breached.has(id):return false
 # Do not gate authored plot objectives or location-bound authored missions.
 if is_instance_valid(g.trump) and Rect2(portal.rect).has_point(g.trump.position):return false
 if not Places.at_site("interior",id).is_empty():return false
 if _roll(g.world_seed,id,"front_door")>=220:return true
 # The stock occupant query can scan a large civic roster. Sample only the
 # currently approached address, with a forced recheck on actual entry.
 if recheck or id!=occupancy_id or g.elapsed>=occupancy_until:
  occupancy_id=id
  occupancy_until=g.elapsed+1.25
  occupancy_open=not g.building_occupants(portal).is_empty()
 return not occupancy_open

static func cash_value(seed_value:int,id:String)->int:
 var bucket:=_roll(seed_value,id,"cash_presence")
 var amount:=_roll(seed_value,id,"cash_value")
 if bucket<460:return 0
 if bucket<840:return 10+(amount%31)
 if bucket<967:return 45+(amount%56)
 return 125+(amount%126)

static func verdict(marker:float,target:float,coin:bool)->Dictionary:
 var d:=absf(marker-target)
 if d<=.042:return {"success":true,"alarm":false,"band":"precise"}
 if d<=.115:return {"success":true,"alarm":coin,"band":"edge"}
 if d<=.285:return {"success":true,"alarm":true,"band":"gray"}
 return {"success":false,"alarm":coin,"band":"black"}

func start(g,portal:Dictionary)->void:
 if is_instance_valid(panel) or g.mode!="playing":return
 pending=portal.duplicate()
 g.controls.reset()
 g.mode="house_access"
 # Playing leaves the last menu hidden but still mounted. Never paint its
 # opaque background over the street behind this small modal.
 for child:Node in g.view.panel.get_children():
  g.view.panel.remove_child(child);child.queue_free()
 g.view.panel.show()
 panel=QTE.new()
 panel.target=.44+float(_roll(g.world_seed,str(pending.id),"qte_target"))*.00012
 panel.site_label=str(pending.get("label","Дом"))
 panel.selected.connect(_resolve.bind(weakref(g)))
 panel.dismissed.connect(cancel.bind(g))
 g.view.panel.add_child(panel)
 g.view.refresh_values()

func _resolve(marker:float,game_ref:WeakRef)->void:
 var g=game_ref.get_ref()
 if not is_instance_valid(g) or not is_instance_valid(panel) or g.mode!="house_access" or pending.is_empty():return
 var result:=verdict(marker,float(panel.target),rng.randi_range(0,1)==1)
 var live:Dictionary=g.building_portals.nearby(g.level,g.player.position)
 if g.player.dead or live.get("id","")!=pending.id:cancel(g);return
 var site:=pending.duplicate()
 pending={}
 if result.success:breached[str(site.id)]=true
 var incident:Dictionary={}
 if result.alarm:incident=_alarm(g,site)
 panel.set_outcome(result,int(incident.get("level",0)))
 var token:WeakRef=weakref(panel)
 await g.get_tree().create_timer(RESULT_DELAY).timeout
 if not is_instance_valid(g) or not is_instance_valid(panel) or token.get_ref()!=panel or g.mode!="house_access":return
 cancel(g)
 if result.success and not g.player.dead:
  var fresh:Dictionary=g.building_portals.nearby(g.level,g.player.position)
  if fresh.get("id","")==site.id:
   var mounted:bool=g._enter_resolved_building(fresh,true)
   if mounted and result.alarm and not incident.is_empty():
    # The stock entry cancels old doorway dispatch state before mounting.
    # Reinstate this incident's destination, not a second warrant or squad.
    g.strategy.state.response_door=fresh.approach
    g.separated.show_note("Тревога · розыск %d"%incident.level)

func cancel(g)->void:
 pending={}
 if is_instance_valid(panel):
  panel.hide()
  panel.queue_free()
 panel=null
 if g.mode=="house_access":
  g.resume()
  g.update_hud()

func reset(g)->void:
 cancel(g)
 breached.clear();claimed.clear();event_number=0
 occupancy_id="";occupancy_until=-INF;occupancy_open=false
 alarm_left=0.0;alarm_site={}
 if is_instance_valid(voice):voice.queue_free()
 voice=null

func _alarm(g,site:Dictionary)->Dictionary:
 var s=g.strategy.state
 var door:Vector2=site.approach
 var zone:String=s.key(Vector2i(door/800.0))
 event_number+=1
 var key:="house-alarm:%s:%d"%[str(site.id),event_number]
 var territory:Dictionary=s.territories.get(zone,{})
 var owner:=str(territory.get("owner",site.faction))
 var incident:Dictionary=s.record_player_crime(zone,"trespass",true,true,owner,key,door)
 alarm_site=site.duplicate()
 alarm_left=14.0
 if is_instance_valid(voice):voice.stop()
 if not incident.is_empty():
  s.response_door=door
  s.Dispatch.step(s)
 return incident

## Single real sample: one voice follows acoustic context without restarting
## at the portal seam. No map scans, no sound emitters on untouched houses.
func advance(g,dt:float)->void:
 if alarm_site.is_empty():return
 alarm_left=maxf(0.0,alarm_left-dt)
 if alarm_left<=0.0:
  if is_instance_valid(voice):voice.stop()
  var s=g.strategy.state
  if g.mode!="building" and s.response_door==Vector2(alarm_site.approach):s.response_door=Vector2.INF
  alarm_site={}
  return
 var inside:bool=g.mode=="building" and g.active_portal.get("id","")==alarm_site.id
 var outside:bool=g.mode in ["playing","house_access"]
 var distance:float=g.player.position.distance_to(Vector2(alarm_site.door))
 var audible:bool=not g.sound.muted and (inside or (outside and distance<ALARM_RADIUS))
 if not audible:
  if is_instance_valid(voice):voice.stream_paused=true
  return
 if not is_instance_valid(voice):
  if not ResourceLoader.exists(ALARM_PATH):return
  voice=AudioStreamPlayer.new()
  voice.name="HouseAlarmVoice"
  voice.bus="SFX"
  var recording:=load(ALARM_PATH).duplicate() as AudioStreamOggVorbis
  recording.loop=true
  voice.stream=recording
  g.sound.add_child(voice)
 if not voice.playing:voice.play(fposmod(14.0-alarm_left,voice.stream.get_length()))
 voice.volume_db=-3.0 if inside else -1.5-27.0*pow(distance/ALARM_RADIUS,1.3)
 voice.stream_paused=false

func take(g,portal:Dictionary)->int:
 var id:=str(portal.get("id",""))
 if g.mode!="building" or g.active_portal.get("id","")!=id or not residential(portal) or id.is_empty() or claimed.has(id):return 0
 var amount:=cash_value(g.world_seed,id)
 if amount<=0:return 0
 claimed[id]=true
 g.money+=amount
 g.sound.play_sfx("coin")
 g.update_hud()
 return amount

func snapshot()->Dictionary:
 return {"breached":breached.keys(),"claimed":claimed.keys()}

func restore(data:Variant)->void:
 breached.clear();claimed.clear()
 if not data is Dictionary:return
 for trait_name:String in ["breached","claimed"]:
  var ids:Variant=data.get(trait_name,[])
  if not ids is Array:continue
  var table:Dictionary=breached if trait_name=="breached" else claimed
  for id:Variant in ids:
   if id is String and id.begins_with("building-") and id.length()<=64:table[id]=true
