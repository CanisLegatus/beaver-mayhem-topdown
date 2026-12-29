extends Node3D
## Visual projection of deterministic infestation (no per-frame chance rolls).
## One shared imported model/mesh, manual animation sampling at near/far rates,
## and a small shared real-recording audio pool. No gameplay physics bodies.
const Logic=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const TrophyHelmet=preload("res://scripts/jobs/guard_raccoon_trophy_helmet.gd")
const PRESSURE_AUDIO="res://assets/audio/jobs/guard/raccoon/pressure/"
const SCRATCH=[preload(PRESSURE_AUDIO+"scratch_a.ogg"),preload(PRESSURE_AUDIO+"scratch_b.ogg")]
const KNOCK=[preload(PRESSURE_AUDIO+"wood_knock_a.ogg"),preload(PRESSURE_AUDIO+"wood_knock_b.ogg")]
const METAL_KNOCK=preload(PRESSURE_AUDIO+"metal_knock.ogg")
const GLASS_KNOCK=[preload(PRESSURE_AUDIO+"glass_a.ogg"),preload(PRESSURE_AUDIO+"glass_b.ogg")]
const FRAME_RATTLE=[preload(PRESSURE_AUDIO+"frame_a.ogg"),preload(PRESSURE_AUDIO+"frame_b.ogg")]
const ANGRY_KNOCK=preload("res://assets/audio/jobs/guard/supply/door_knock.ogg")
const CLACK_BILL=preload("res://assets/audio/sfx/page.ogg")
const SNAP=preload(PRESSURE_AUDIO+"snap.ogg")
const DogCast=preload("res://scripts/jobs/guard_chase_cast.gd")
const FightFX=preload("res://scripts/jobs/guard_raccoon_fight.gd")
const ServiceTeam=preload("res://scripts/jobs/guard_raccoon_service_team.gd")
const MODEL_PATH:="res://assets/jobs/guard/raccoon/raccoon.glb"
const LOW_PATH:="res://assets/jobs/guard/raccoon/raccoon-low.glb"
const VAN=preload("res://assets/jobs/guard/supply/service_van.glb")
const RUSTLES=[preload("res://assets/audio/sfx/page.ogg"),preload("res://assets/audio/jobs/guard/supply/bag_zip.ogg"),preload("res://assets/audio/jobs/guard/foley/jug_move.ogg")]
const RATTLES=[preload("res://assets/audio/jobs/guard/foley/gate_latch.ogg"),preload("res://assets/audio/jobs/guard/supply/metal_can.ogg")]
const BARK=preload("res://assets/audio/jobs/guard/dog_bark_1.ogg")
const FIGHT_DOG=[preload("res://assets/audio/jobs/guard/raccoon/dog_growl_1.ogg"),preload("res://assets/audio/jobs/guard/raccoon/dog_snarl_1.ogg"),preload("res://assets/audio/jobs/guard/raccoon/dog_growl_2.ogg"),preload("res://assets/audio/jobs/guard/dog_guard_2.ogg"),preload("res://assets/audio/jobs/guard/dog_bark_2.ogg")]
const FIGHT_FOLEY=[preload("res://assets/audio/jobs/guard/foley/step_wood_2.ogg"),preload("res://assets/audio/jobs/guard/foley/step_wood_5.ogg"),preload("res://assets/audio/jobs/guard/foley/chair_sit.ogg")]
const ROAD=preload("res://assets/audio/jobs/guard/road_car_1.ogg")
const SERVICE_POS:=Vector3(5.3,.04,-20.56)
var table
var state:Dictionary
var actors:Array[Dictionary]=[]
var van:Node3D
var voices:Array[AudioStreamPlayer3D]=[]
var last_cue:=-1000.0
var fight_voices:Array[AudioStreamPlayer3D]=[]
var fight_next:Array[float]=[0.,0.,0.]
var fight_takes:Array[int]=[0,0,0]
var fight_audio_count:=0
var pressure_voices:Array[AudioStreamPlayer3D]=[]
var pressure_serial:=0
var pressure_last:Dictionary={}
var press_actor:Dictionary={}
var pressure_audio_count:=0
var voice_idx:=0
var dog_gait:=DogCast.new()
var fight:FightFX
var team:ServiceTeam
var dog_path:Array=[]
var dog_path_index:=0
var dog_path_goal:=Vector3(INF,INF,INF)
var dog_bound:=false
var dog_home:=Transform3D.IDENTITY
var dog_pose:=&"lying"
var dog_original_processing:=true
var dog_stride:=0.
var bark_at:=-100.
var dog_release:=false
var previous_inside:=0
var source_loaded:=false
var vocal_bank:Array[AudioStream]=[]
var agitated_bank:Array[AudioStream]=[]
var near_ids:Dictionary={}
var next_near:=0.
var low_count:=0
var settled_visual_idle:=false
var terminal_visual_hidden:=false
var team_visual_idle:=false

func setup(owner_table)->void:
 table=owner_table
 table.space.add_child(self);name="RaccoonInfestation"
 state=Logic.attach(table.night)
 for path in ["res://assets/audio/jobs/guard/raccoon/chitter_1.ogg","res://assets/audio/jobs/guard/raccoon/chitter_2.ogg","res://assets/audio/jobs/guard/raccoon/chitter_3.ogg"]:
  if ResourceLoader.exists(path):vocal_bank.append(load(path))
 for path in ["res://assets/audio/jobs/guard/raccoon/agitated_1.ogg","res://assets/audio/jobs/guard/raccoon/agitated_2.ogg"]:
  if ResourceLoader.exists(path):agitated_bank.append(load(path))
 _prepare_cast(int(state.count))
 if int(state.count)>0:
  fight=FightFX.new();add_child(fight);fight.setup(table.low_quality)
  team=ServiceTeam.new();add_child(team);team.setup(table,van)

func _prepare_cast(count:int)->void:
 # No silent fallback primitive: the actual rigged model is required for a
 # visual acceptance. Headless logic can still exercise the authoritative state.
 if count>0 and ResourceLoader.exists(MODEL_PATH):
  var source:PackedScene=load(MODEL_PATH)
  var source_low:PackedScene=load(LOW_PATH) if ResourceLoader.exists(LOW_PATH) else null
  if source!=null:
   source_loaded=true
   for i in count:
    var root:=Node3D.new();root.name="WildRaccoon%02d"%i;add_child(root)
    var low:bool=source_low!=null and (table.low_quality or i>=8)
    if low:low_count+=1
    var skin:= (source_low if low else source).instantiate() as Node3D;root.add_child(skin)
    var anim:=skin.find_child("AnimationPlayer",true,false) as AnimationPlayer
    if not is_instance_valid(anim):
     var matches:=skin.find_children("*","AnimationPlayer",true,false)
     if not matches.is_empty():anim=matches[0]
    var clips:Dictionary={}
    if is_instance_valid(anim):
     anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
     for clip in anim.get_animation_list():
      clips[StringName(clip)]=true
      anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
    var helmet:=TrophyHelmet.attach(skin)
    var cover:Array[VisualInstance3D]=[]
    for visual in skin.find_children("*","VisualInstance3D",true,false):
     cover.append(visual)
     if visual is MeshInstance3D and visual.mesh!=null:
      for surface:int in visual.mesh.get_surface_count():
       var coat:=visual.get_active_material(surface) as StandardMaterial3D
       if is_instance_valid(coat) and coat.resource_name.begins_with("Coat |"):
        # Godot's KHR_materials_sheen importer discards the albedo-color
        # flag on this specific coat even though COLOR_0 imported intact.
        # The resource is shared by this dedicated model only.
        coat.vertex_color_use_as_albedo=true
        coat.vertex_color_is_srgb=false
        coat.albedo_color=Color.WHITE
     if visual is GeometryInstance3D:
      visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i<8 and not table.low_quality else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.hide()
    actors.append({"node":root,"skin":skin,"helmet":helmet,"anim":anim,"clips":clips,"cover":cover,"interior":false,"pose":"","clock":float(i%5)*.014,"seen":false,"low":low})
 if count>0:
  van=VAN.instantiate() as Node3D;van.name="AnimalControlVan";add_child(van);van.hide()
  for i in 3:
   var a:=AudioStreamPlayer3D.new();a.unit_size=.85;a.max_distance=19.;a.bus=&"SFX";a.name="InfestationFoley%d"%i;add_child(a);voices.append(a)
  for i in 3:
   var a:=AudioStreamPlayer3D.new();a.unit_size=2.;a.max_distance=19.;a.bus=&"SFX";a.name="ScuffleLayer%d"%i;add_child(a);fight_voices.append(a)
  for i in 4:
   var a:=AudioStreamPlayer3D.new();a.unit_size=2.2;a.max_distance=25.;a.bus=&"SFX";a.name="RaccoonPressure%d"%i;add_child(a);pressure_voices.append(a)

func warm_bodies()->Array[Node3D]:
 var result:Array[Node3D]=[]
 for i in mini(3,actors.size()):result.append(actors[i].node)
 if actors.size()>8:result.append(actors[8].node)
 if is_instance_valid(fight):result.append(fight)
 if is_instance_valid(team):result.append_array(team.warm_bodies())
 return result

func active()->bool:return Logic.active(state)
func busy()->bool:return dog_bound or Logic.dog_busy(state,float(table.night.seconds))

func apertures()->Dictionary:
 var p=table.cozy.portals
 var rear=table.supply.props
 # Width uses physical hinge rotation, not merely UI/check-in state.
 return {"front":is_instance_valid(p.front_door) and p.front_open() and absf(p.front_door.rotation.y)>.68,
  "left":is_instance_valid(p.windows.get("window_left")) and p.opened.window_left and absf(p.windows.window_left.rotation.y)>.68,
  "right":is_instance_valid(p.windows.get("window_right")) and p.opened.window_right and absf(p.windows.window_right.rotation.y)>.68,
  "rear":is_instance_valid(rear.door) and absf(rear.door_goal)>.68 and absf(rear.door.rotation.y)>.68}

func call_service()->int:
 if table.night.finished or table.checkin_waiting() or table._guard_asleep():return -1
 var delay:=Logic.call_service(state,int(table.night.seed),float(table.night.seconds))
 if delay>0:table._set_notice("Служба отлова выехала · %d мин. %02d с."%[delay/60,delay%60],table.GOLD)
 return delay

func service_remaining()->int:
 return ceili(maxf(0.,float(state.get("service_due",-1.))-float(table.night.seconds)))

func frighten(origin:Vector3)->int:
 var count:=Logic.scare(state,to_local(origin))
 if count>0:
  for actor:Dictionary in state.actors:
   if actor.phase in ["escape","hide","exit_room"] and actor.pos.distance_squared_to(to_local(origin))<576.:
    _sound("agitated",actor.pos,actor.inside);break
  table._set_notice("Еноты испугались громкого выстрела.",table.AQUA)
 return count

func _sound(kind:String,p:Vector3,inside:bool)->void:
 if voices.is_empty() or not is_instance_valid(table.sound) or not table.sound._available():return
 var now:=float(table.night.seconds)
 if kind not in ["service","bark"] and now-last_cue<1.6:return
 last_cue=now
 var a:=voices[voice_idx%voices.size()];voice_idx+=1
 var bank:Array=agitated_bank if kind=="agitated" and not agitated_bank.is_empty() else vocal_bank if kind=="wild_voice" and not vocal_bank.is_empty() else RUSTLES if kind in ["rustle","loot","wild_voice","agitated"] else RATTLES
 var clip:AudioStream=BARK if kind=="bark" else ROAD if kind=="service" else bank[voice_idx%bank.size()]
 a.stream=clip;a.position=p;a.bus=&"SFX" if inside else table.sound.bed_bus
 a.volume_db=-12. if inside else -8.;a.pitch_scale=1.;a.play()

func _fight_audio(dog:Node3D,target:int,now:float)->void:
 if fight_voices.size()!=3 or not is_instance_valid(table.sound) or not table.sound._available():return
 var banks:Array=[FIGHT_DOG,agitated_bank if not agitated_bank.is_empty() else vocal_bank,FIGHT_FOLEY]
 var p:Vector3=to_local(dog.global_position)
 var a:Vector3=actors[target].node.position
 for layer in 3:
  if now<fight_next[layer]:continue
  var bank:Array=banks[layer]
  if bank.is_empty():continue
  var clip:AudioStream=bank[fight_takes[layer]%bank.size()]
  var voice:AudioStreamPlayer3D=fight_voices[layer]
  voice.stream=clip;voice.position=p if layer==0 else a if layer==1 else p.lerp(a,.5)
  voice.volume_db=[-1.,-3.,-9.][layer];voice.pitch_scale=1.;voice.play()
  fight_takes[layer]+=1;fight_audio_count+=1
  # Stagger the real recordings; each keeps its full tail, no looping.
  fight_next[layer]=now+maxf(.40,clip.get_length())+[.09,.24,.14][layer]

func _pressure_audio(clip:AudioStream,p:Vector3,db:float)->void:
 if pressure_voices.is_empty() or not is_instance_valid(table.sound) or not table.sound._available():return
 var voice:AudioStreamPlayer3D=pressure_voices[pressure_serial%pressure_voices.size()]
 for choice in pressure_voices:
  if not choice.playing:voice=choice;break
 pressure_serial+=1;pressure_audio_count+=1
 voice.stop();voice.stream=clip;voice.position=p;voice.volume_db=db;voice.pitch_scale=1.;voice.play()

static func pressure_clip(window:bool,serial:int,stage:float,since_heavy:float)->AudioStream:
 # Glass/resonating frame never uses the heavy wooden door knock. The
 # occasional claw scrape conveys animal activity on both surfaces.
 if window:
  match serial%5:
   0:return SCRATCH[int(serial/5)%2]
   1,3:return GLASS_KNOCK[int(serial/2)%2]
   _:return FRAME_RATTLE[int(serial/2)%2]
 if serial%4==0:return SCRATCH[int(serial/4)%2]
 if stage>.70 and since_heavy>2.7:return ANGRY_KNOCK
 return KNOCK[serial%2]

func _portal_pressure(cue:Dictionary)->void:
 var key:String=cue.portal;var now:=float(table.night.seconds);var stage:float=cue.get("progress",0.)
 var window:bool=key in ["left","right"]
 press_actor[int(cue.actor)]=now
 # Surface contact conducts through the closed structure; unlike street
 # ambience, this recorded foley remains audible inside the booth.
 var clip:AudioStream=pressure_clip(window,pressure_serial,stage,now-float(pressure_last.get(key,-100.)))
 _pressure_audio(clip,cue.pos,lerpf(-11.,-2.,stage))
 if clip==ANGRY_KNOCK:pressure_last[key]=now
 if not table._guard_asleep():table._set_notice("Еноты долбят %s. Они могут открыть створку!"%["окно" if window else "дверь"],table.GOLD)

func _portal_breach(cue:Dictionary)->bool:
 var key:String=cue.portal;var p=table.cozy.portals
 var name_:String={"front":"front_door","left":"window_left","right":"window_right"}.get(key,"")
 var opened:=false
 if key=="rear":
  var props=table.supply.props
  if absf(props.door_goal)<.68:props.set_walk_door(true);opened=true
 elif not name_.is_empty() and not p.opened.get(name_,false):
  opened=p.toggle(name_,_player_position())
  if opened and key=="front":state.service_door_owned=false
 if opened:
  _pressure_audio(SNAP,cue.pos,0.)
  if not table._guard_asleep():table._set_notice("Еноты распахнули %s!"%["окно" if key in ["left","right"] else "дверь"],table.GOLD)
 return opened

func _sack_items()->Array:
 var result:Array=[]
 var intact:=Watch.spares(table.night)
 var protected_id:int=table.night.get("current_bag",-1) if Watch.active(table.night) else -1
 for i in table.yard.sack_spots.size():
  result.append({"index":i,"pos":to_local(table.yard.to_global(table.yard.sack_spots[i])),"intact":i in intact and i!=protected_id})
 return result

func hit_raccoon(id:int)->bool:
 if not Logic.hit(state,id):return false
 if id>=0 and id<actors.size():_sound("agitated",state.actors[id].pos,state.actors[id].inside)
 return true

func _loot_message(key:String)->String:
 match key:
  "food":return "Еноты растащили корм."
  "tea":return "Еноты разорвали пачку чая."
  "coffee":return "Еноты стащили кофе."
  _:return "Еноты рассыпали патроны."

func advance(dt:float)->void:
 if state.is_empty():return
 if not table.night.has("raccoons") or not is_same(table.night.raccoons,state) or table.night.finished:
  if terminal_visual_hidden:return
  terminal_visual_hidden=true
  for row in actors:row.node.hide()
  if is_instance_valid(van):van.hide()
  _release_dog()
  if is_instance_valid(fight):fight.hide()
  if is_instance_valid(team):team.hide_all()
  return
 terminal_visual_hidden=false
 # The roster, rigs, sounds and squad stay resident. No hidden actor/door
 # polling, sack allocations or audio roster scans before the event starts.
 var now:=float(table.night.seconds)
 if state.phase=="none":return
 if state.phase=="waiting" and now<float(state.start):
  state.last=now;return
 var visual_finished:bool=state.phase=="done" and not dog_bound and (int(state.get("bill_count",0))<=0 or state.get("bill_stage","")=="returned") and (float(state.service_end)<0. or now>float(state.service_end)+10.)
 if visual_finished and settled_visual_idle:return
 settled_visual_idle=visual_finished
 if is_instance_valid(table.sound) and not table.sound._available():
  for audio_voice in fight_voices:
   if audio_voice.playing:audio_voice.stop()
  for audio_voice in pressure_voices:
   if audio_voice.playing:audio_voice.stop()
 var openings:=apertures()
 var sacks:Array=_sack_items() if state.phase in ["active","service"] and now-float(state.last)>=Logic.STEP-.000001 else []
 var cues:=Logic.tick(state,table.night,table.supply_stock,openings,sacks)
 var stock_changed:=false
 var inside_count:=0
 for a in state.actors:inside_count+=int(a.inside and a.phase not in ["gone","waiting"])
 for cue:Dictionary in cues:
  var kind:String=cue.kind
  if kind=="begin":
   if not table._guard_asleep():table._set_notice("Во дворе шорох · еноты полезли через ограду!",table.GOLD)
   _sound("wild_voice" if not vocal_bank.is_empty() else "rattle",cue.pos,false)
  elif kind=="service":
   # One opening attempt follows arrival. If the player deliberately
   # closes it, relinquish the lease instead of overriding their choice.
   _open_service_door_once()
   if not table._guard_asleep():table._set_notice("Служба отлова прибыла. Ждите, пока двор очистят.",table.AQUA)
   _sound("service",cue.pos,false)
  elif kind=="service_defeat":
   if not table._guard_asleep():table._set_notice("P.E.S.T. терпит поражение! Инфестация продолжается.",table.GOLD)
   _sound("agitated",cue.pos,false)
  elif kind=="pressure":_portal_pressure(cue)
  elif kind=="breach":_portal_breach(cue)
  elif kind=="sack_rummage":
   press_actor[int(cue.actor)]=float(table.night.seconds)
   _pressure_audio(RUSTLES[pressure_serial%RUSTLES.size()],cue.pos,-5.)
   if not table._guard_asleep():table._set_notice("Енот копается в мусорном мешке!",table.GOLD)
  elif kind=="sack_destroy":
   if Watch.register_loss(table.night,int(cue.sack_index)):
    _pressure_audio(SNAP,cue.pos,0.);_pressure_audio(RUSTLES[0],cue.pos,-2.)
    table.yard.observe(table.night,0.)
    if not table._guard_asleep():table._set_notice("Енот разорвал мешок. Мешок потерян!",table.GOLD)
  elif kind=="service_wait":
   if not table._guard_asleep():table._set_notice("Откройте дверь службе отлова: енот заперт внутри.",table.GOLD)
  elif kind=="clear":
   if int(state.get("bill_count",0))>0:
    table._set_notice("Еноты ушли. Ожидается расчёт с P.E.S.T.: $%d."%(int(state.bill_count)*Stock.PEST_PER_ANIMAL),table.GOLD)
   elif state.get("service_door_owned",false) and table.cozy.portals.front_open():
    table.cozy.portals.toggle("front_door",_player_position())
   if int(state.get("bill_count",0))==0:
    state.service_door_owned=false
    if not table._guard_asleep():table._set_notice("Еноты ушли. Запасы снова в безопасности.",table.AQUA)
  elif kind=="loot":
   stock_changed=true
   _sound(kind,cue.pos,true)
   if not table._guard_asleep():table._set_notice(_loot_message(cue.id),table.GOLD)
  else:_sound(kind,cue.pos,cue.inside)
 if state.phase=="service" and not state.get("service_failed",false):
  if not state.get("service_door_attempted",false):_open_service_door_once()
  elif state.get("service_door_owned",false) and not table.cozy.portals.front_open():state.service_door_owned=false
 if inside_count>0 and previous_inside==0 and not table._guard_asleep():table._set_notice("Енот пробрался внутрь! Закройте двери и окна.",table.GOLD)
 previous_inside=inside_count
 if stock_changed:table.supply.sync()
 _billing_tick(dt)
 _sync_cast(dt)
 _sync_van()
 if is_instance_valid(team):
  # The inactive service presentation already cleaned up on entry to idle.
  # Avoid hiding every resident squad mesh, FX sprite and voice every frame
  # before/after a visit. Billing keeps its original independent pose path.
  var due:=float(state.get("service_due",-1.))
  var end:=float(state.get("service_end",-1.))
  var idle:=due<0. or end<0. or now<due or now>end+1.
  if not idle or not team_visual_idle:team.advance(now,state,dt)
  team_visual_idle=idle
  if int(state.get("bill_count",0))>0:team.bill_pose(state,dt)
 _dog(dt,inside_count!=0)

# NPC payment visit reuses the actual squad member and the existing hinged
# portal. All of its progress is saved with the infestation, not wall time.
func _bill_yard_route(start:Vector3,goal:Vector3)->Array:
 if Logic.yard_segment_clear(start,goal):return [goal]
 var a:=Logic._yard_near(start);var b:=Logic._yard_near(goal)
 if a.x<0 or b.x<0:return []
 var queue:Array=[a];var parents:Dictionary={a:a};var i:=0
 while i<queue.size() and not parents.has(b):
  var cell:Vector2i=queue[i];i+=1
  for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var next:Vector2i=cell+d
   if parents.has(next) or not Logic._yard_clear(next):continue
   parents[next]=cell;queue.append(next)
 if not parents.has(b):return []
 var raw:Array=[goal];var cell:=b
 while cell!=a:raw.push_front(Logic._yard_point(cell));cell=parents[cell]
 var result:Array=[];var here:=start;var j:=0
 while j<raw.size():
  var far:=j
  for k in range(raw.size()-1,j,-1):
   if Logic.yard_segment_clear(here,raw[k]):far=k;break
  result.append(raw[far]);here=raw[far];j=far+1
 return result

func _start_bill()->void:
 if state.has("bill_path"):return
 var origin:Vector3=team.cast[2].ground_pos if is_instance_valid(team) and team.cast[2].body.visible else ServiceTeam.ENTRY[0]
 origin.y=Logic.FLOOR
 var path:Array=[origin]
 if origin.z< -18.:
  path=ServiceTeam.ENTRY.duplicate();origin=path.back()
 path.append_array(_bill_yard_route(origin,Logic.FRONT_APPROACH))
 if path.back().distance_to(Logic.FRONT_APPROACH)>.01:path.append(Logic.FRONT_APPROACH)
 state.bill_path=path
 var returning:Array=[Logic.FRONT_APPROACH]
 returning.append_array(_bill_yard_route(Logic.FRONT_APPROACH,ServiceTeam.ENTRY.back()))
 var alley:Array=ServiceTeam.ENTRY.duplicate();alley.reverse();returning.append_array(alley)
 state.bill_return=returning
 state.bill_crew_end=state.service_end
 state.bill_last=float(table.night.seconds)
 state.service_end=maxf(float(state.service_end),float(table.night.seconds)+60.)
 table._set_notice("Еноты ушли. P.E.S.T. идёт за оплатой: $%d."%(int(state.bill_count)*Stock.PEST_PER_ANIMAL),table.GOLD)

func _bill_next(stage:String)->void:
 state.bill_stage=stage;state.bill_clock=0.

func _billing_tick(_dt:float)->void:
 if int(state.get("bill_count",0))<=0 or state.get("bill_stage","")=="returned" or not is_instance_valid(team):return
 var now:=float(table.night.seconds)
 if state.get("bill_stage","")=="pending":
  if now<float(state.service_due)+46.:return
  _start_bill();_bill_next("approach")
 else:_start_bill()
 var elapsed:=clampf(now-float(state.get("bill_last",now)),0.,.5)
 state.bill_last=now
 # Keep the municipal van and its collector physically present while the
 # player obstructs the door. Departure starts only after the actual visit.
 state.service_end=maxf(float(state.service_end),now+22.)
 var stage:String=state.get("bill_stage","approach")
 var path:Array=team.bill_route(state,stage)
 var is_crossing:=stage in ["enter","exit"]
 if is_crossing and not apertures().front:
  if not table.cozy.portals.front_open():
   if table.cozy.portals.toggle("front_door",_player_position()):state.service_door_owned=true
  return
 if stage=="wait":
  if not table.cozy.portals.front_open():
   if table.cozy.portals.toggle("front_door",_player_position()):state.service_door_owned=true
  if apertures().front:_bill_next("enter")
  return
 if stage=="collect":
  state.bill_clock=float(state.bill_clock)+elapsed
  if float(state.bill_clock)<1.25:return
  if table.durak_wallet.size()!=2:return
  var result:=Stock.settle_pest(table.night,table.supply_stock,table.durak_wallet[0],table.durak_wallet[1])
  if result.is_empty() and not state.get("bill_settled",false):return
  if not result.is_empty():
   table.supply.sync();table.tea.cups_left=int(table.supply_stock.kettle)
   _pressure_audio(CLACK_BILL,Vector3(-1.35,1.,-3.66),-7.)
   var message:="P.E.S.T. · %d × $%d = $%d. Оплачено."%[state.bill_count,Stock.PEST_PER_ANIMAL,result.fee]
   if not result.seized.is_empty():message="P.E.S.T. · −$%d, все припасы конфискованы. Остаток долга $%d."%[result.cash,result.debt]
   table._set_notice(message,table.GOLD)
  _bill_next("exit");return
 if path.is_empty():return
 var next_clock:=float(state.bill_clock)+elapsed
 var next_pos:Vector3=team._path_point(path,next_clock,team.BILL_SPEED).pos
 var player:=_player_position();player.y=next_pos.y
 if player.distance_to(next_pos)<.43:return
 state.bill_clock=next_clock
 if float(state.bill_clock)*team.BILL_SPEED+0.001<team._route_length(path):return
 match stage:
  "approach":_bill_next("wait")
  "enter":_bill_next("collect")
  "exit":
   if state.get("service_door_owned",false) and table.cozy.portals.front_open():table.cozy.portals.toggle("front_door",_player_position())
   state.service_door_owned=false;_bill_next("return")
  "return":
   _bill_next("returned");state.service_end=now+1.

func _player_position()->Vector3:
 return table.head_look.walk.body.position if is_instance_valid(table.head_look) and is_instance_valid(table.head_look.walk) else table.camera.position

func _open_service_door_once()->void:
 if state.get("service_door_attempted",false):return
 var portals=table.cozy.portals
 if portals.front_open():
  state.service_door_attempted=true;return
 # Uses the real moving leaf and player collision. If it is obstructed,
 # the crew waits. A successful opening is never repeated.
 if portals.toggle("front_door",_player_position()):
  state.service_door_attempted=true;state.service_door_owned=true

func _sync_cast(dt:float)->void:
 var camera_at:Vector3=table.camera.global_position
 var openings:=apertures()
 var watch_now:=float(table.night.seconds)
 var tick_at:=float(state.last)
 var blend_dt:=clampf(dt,0.,.20)
 var turn_weight:=1.-exp(-10.*blend_dt)
 var panic_weight:=1.-exp(-18.*blend_dt)
 var tilt_weight:=1.-exp(-14.*blend_dt)
 if watch_now>=next_near:
  next_near=watch_now+.3
  var ranked:Array=[]
  for i in mini(actors.size(),state.actors.size()):
   if state.actors[i].phase in ["gone","waiting"]:continue
   ranked.append([i,camera_at.distance_squared_to(to_global(state.actors[i].pos))])
  ranked.sort_custom(func(a,b):return a[1]<b[1])
  near_ids.clear()
  for k in mini(8,ranked.size()):
   if ranked[k][1]<50.:near_ids[ranked[k][0]]=true
 for i in mini(actors.size(),state.actors.size()):
  var source:Dictionary=state.actors[i];var draw:Dictionary=actors[i]
  var node:Node3D=draw.node;var skin:Node3D=draw.skin
  var visible_now:bool=source.phase not in ["waiting","gone"] and state.phase in ["active","service"]
  if node.visible!=visible_now:node.visible=visible_now
  if is_instance_valid(draw.helmet) and draw.helmet.visible!=source.get("trophy_helmet",false):draw.helmet.visible=source.get("trophy_helmet",false)
  if not visible_now:draw.seen=false;continue
  # The brawl temporarily owns the paired rig. Do not overwrite its pose
  # with sniff/walk between frames; let it rejoin the path smoothly.
  if is_instance_valid(fight) and fight.active and fight.target_id==i:continue
  var aim:=Logic.render_position(source,tick_at,watch_now,openings)
  if float(draw.get("fight_recover",0.))>0.:
   draw.fight_recover=maxf(0.,float(draw.fight_recover)-dt)
   aim+=Vector3(draw.get("fight_offset",Vector3.ZERO))*smoothstep(0.,.28,float(draw.fight_recover))
  var before:=node.position
  # Prediction between fixed watch ticks prevents the stop-go appearance;
  # only rotations ease, so distance is never lost to an exponential lag.
  if before!=aim:node.position=aim
  var motion:=aim-before
  var wanted_yaw:=float(source.yaw)
  if draw.seen and Vector2(motion.x,motion.z).length()>.0001:wanted_yaw=atan2(-motion.x,-motion.z)
  var old_yaw:=node.rotation.y
  var yaw:=wanted_yaw if not draw.seen else lerp_angle(old_yaw,wanted_yaw,panic_weight if source.get("panic",false) else turn_weight)
  if old_yaw!=yaw:node.rotation.y=yaw
  draw.seen=true
  if draw.interior!=source.inside:
   draw.interior=source.inside
   for visual in draw.cover:visual.layers=table.cozy.INTERIOR_LIGHT_LAYER if source.inside else 1
  var path:Array=source.path
  var index:int=source.index
  var moving:bool=not path.is_empty() and index<path.size()
  var climb:bool=moving and absf(float(path[index].y)-aim.y)>.11
  var pounding:bool=source.phase=="pressure" and not moving
  var phase:String=source.phase
  var pose:=&"climb" if climb or pounding else &"flee" if moving and (phase=="escape" or phase=="exit_room") else &"walk" if moving else &"sniff" if phase in ["yard","inside","sack"] else &"idle"
  var ap:AnimationPlayer=draw.anim
  draw.clock+=dt
  var cadence:=0. if source.inside or near_ids.has(i) else 1./15.
  if is_instance_valid(ap) and draw.clock>=cadence:
   var elapsed:float=draw.clock;draw.clock=0.
   var clips:Dictionary=draw.clips
   var clip:=pose if clips.has(pose) else &"walk" if moving and clips.has(&"walk") else &"idle"
   if clips.has(clip):
    if draw.pose!=clip:ap.play(clip,.08);draw.pose=str(clip)
    # Distance-driven phase keeps contact speed stable across render fps.
    var pace:float=Logic.segment_speed(source,source.pos,path[index]) if moving else 0.
    var nominal:=.39 if pose=="flee" else .14
    var scale_rate:=clampf(pace/nominal,.8,6.5 if source.get("panic",false) and pose=="flee" else 4.5) if moving and not climb else 1.
    ap.advance(elapsed*scale_rate)
  # Climbing body pitch follows the actual trajectory. Root never floats
  # merely because a loop is playing; feet meet the measured waypoints.
  var delta:=motion
  var pitch:=clampf(atan2(delta.y,maxf(.01,Vector2(delta.x,delta.z).length())),-1.2,1.2) if climb else 0.
  var press_age:float=watch_now-float(press_actor.get(i,-100.))
  var contact:float=sin(clampf(press_age/.28,0.,1.)*PI) if pounding or source.phase=="sack" else 0.
  var height:=.045*contact
  if skin.position.y!=height:skin.position.y=height
  var tilted:=lerpf(skin.rotation.x,pitch-.20*contact,tilt_weight)
  if skin.rotation.x!=tilted:skin.rotation.x=tilted

func _sync_van()->void:
 if not is_instance_valid(van):return
 var now:=float(table.night.seconds)
 var due:=float(state.service_due)
 if due<0. or now<due-8.:van.hide();return
 var end:float=state.service_end
 if state.phase=="done" and (end<0. or now>end+10.):van.hide();return
 if state.phase not in ["active","service","done"]:van.hide();return
 var x:=lerpf(18.,SERVICE_POS.x,smoothstep(due-8.,due,now))
 if end>0. and now>end:x=lerpf(SERVICE_POS.x,-18.,smoothstep(end,end+10.,now))
 van.visible=true;van.position=Vector3(x,SERVICE_POS.y,SERVICE_POS.z);van.rotation.y=PI

func _bind_dog()->bool:
 var dog:Node3D=table.cozy.dog
 if not is_instance_valid(dog) or dog.has_meta("yard_driver"):return false
 dog_bound=true;dog_release=false;dog_home=dog.global_transform
 dog_path=[];dog_path_index=0;dog_path_goal=Vector3(INF,INF,INF)
 dog_pose=StringName(dog.get("pose_name"));dog_original_processing=dog.is_processing()
 dog.set_meta("yard_driver",get_instance_id());dog.set_process(false);dog_gait.dog=dog
 table._close_durak()
 return true

func _release_dog()->void:
 _stop_visual_fight()
 if not dog_bound:return
 var dog:Node3D=table.cozy.dog
 if is_instance_valid(dog) and dog.get_meta("yard_driver",-1)==get_instance_id():
  dog.global_rotation.x=0.;dog.global_rotation.z=0.
  dog.remove_meta("yard_driver");dog.set_process(dog_original_processing);dog.set_pose(&"standing")
  dog.set_pose(dog_pose)
 dog_bound=false;dog_release=false;dog_gait.dog=null
 dog_path=[];dog_path_index=0;dog_path_goal=Vector3(INF,INF,INF)

func _stop_visual_fight()->void:
 if not is_instance_valid(fight) or not fight.active:return
 var prior:=fight.stop()
 for audio_voice in fight_voices:audio_voice.stop()
 if prior>=0 and prior<actors.size():
  var row:Dictionary=actors[prior]
  row.skin.rotation.z=0.
  var actual:Vector3=state.actors[prior].pos
  row.fight_offset=row.node.position-actual
  row.fight_recover=.28

func _fight_light()->float:
 return maxf(.28,1.-float(table.local_darkness)) if not table.desk_lamp_on and not table.lamp_on else .98

func _fight_clearing(at:Vector3)->Vector3:
 var best:=Vector3(INF,INF,INF)
 var best_d:=INF
 for ix in range(-3,4):
  for iz in range(-3,4):
   var p:=Vector3(at.x+float(ix)*.16,.035,at.z+float(iz)*.16)
   var distance:=p.distance_squared_to(at)
   if distance>=best_d or distance>.40 or not Logic.floor_segment_clear(Vector3(at.x,.04,at.z),p):continue
   var clear:=true
   for j in 16:
    var angle:=float(j)*TAU/16.
    if not Logic.floor_clear(p+Vector3(cos(angle)*.44,0,sin(angle)*.44)):
     clear=false;break
   if clear:best=p;best_d=distance
 return best

func _choreograph_fight(dog:Node3D,target:int,dt:float)->bool:
 if not is_instance_valid(fight) or target<0 or target>=actors.size():return false
 var animal:Dictionary=state.actors[target]
 var row:Dictionary=actors[target]
 var body:Node3D=row.node
 if not body.visible or not animal.inside or float(animal.pos.y)>.23:return false
 if fight.active and fight.target_id!=target:_stop_visual_fight()
 if not fight.active:
  var target_pos:=to_global(animal.pos)
  var distance:=Vector2(dog.global_position.x-target_pos.x,dog.global_position.z-target_pos.z).length()
  if distance>.58:return false
  # Choose a nearby collision-sampled clearing wide enough for the
  # bodies to tumble, not the obsolete single assumed aisle coordinate.
  var local_center:=_fight_clearing(animal.pos)
  if not local_center.is_finite():return false
  var at:=to_global(local_center)
  fight.begin(target,at,dog.global_position,body.global_position,dog.global_rotation.y,body.global_rotation.y)
  fight_next=[float(table.night.seconds),float(table.night.seconds)+.16,float(table.night.seconds)+.35]
 var pose:=fight.step(dt,table.camera,_fight_light())
 if pose.is_empty():return false
 dog.global_position=pose.dog_position
 dog.global_rotation=Vector3(pose.dog_lean.x,pose.dog_yaw,pose.dog_lean.y)
 body.global_position=pose.raccoon_position
 body.global_rotation.y=pose.raccoon_yaw
 row.skin.rotation.x=pose.raccoon_lean.x
 row.skin.rotation.z=pose.raccoon_lean.y
 # The actual skeleton kicks and reaches while the actors whirl.
 dog_stride=fposmod(dog_stride+dt*2.7,1.)
 dog_gait._gallop(dog_stride,1.,.72,dt,.66)
 var ap:AnimationPlayer=row.anim
 if is_instance_valid(ap) and ap.has_animation(&"flee"):
  if row.pose!="fight":ap.play(&"flee",.08);row.pose="fight"
  ap.advance(dt*1.35)
 return true

func _dog_route_step(dog:Node3D,destination:Vector3,dt:float,speed:float)->Vector3:
 var here:=to_local(dog.global_position)
 var goal:=to_local(destination)
 if not dog_path_goal.is_finite() or dog_path_goal.distance_to(goal)>.13:
  dog_path=Logic.dog_route(here,goal)
  dog_path_index=0;dog_path_goal=goal
 var remaining:=clampf(dt,0.,.20)*speed
 while dog_path_index<dog_path.size() and remaining>0.:
  var point:Vector3=dog_path[dog_path_index]
  var distance:=here.distance_to(point)
  if distance<=remaining+.0001:
   here=point;remaining-=distance;dog_path_index+=1
  else:
   here=here.move_toward(point,remaining);remaining=0.
 if remaining>0. and dog_path_index>=dog_path.size():
  if Logic.floor_segment_clear(here,goal) or here.distance_to(goal)<.28:
   here=here.move_toward(goal,remaining)
 return to_global(here)

func _dog(dt:float,any_inside:=true)->void:
 var dog:Node3D=table.cozy.dog
 if not is_instance_valid(dog):return
 var now:=float(table.night.seconds)
 var owned_by_other:=dog.has_meta("yard_driver") and int(dog.get_meta("yard_driver"))!=get_instance_id()
 # The real animal can be busy on an existing thief pursuit; don't acquire
 # the same rig twice. Hunger can prevent a new fight.
 var target:=Logic.dog_contact(state,now,to_local(dog.global_position),any_inside and not owned_by_other and (dog_bound or float(table.supply_stock.satiety)>=20.))
 if target>=0 and not dog_bound:
  if not _bind_dog():return
  table._set_notice("Жучка дерётся с енотами, позвать её сейчас нельзя.",table.GOLD)
  if int(state.get("dog_paid_serial",-1))!=int(state.get("dog_serial",0)):
   table.supply_stock.satiety=maxf(0.,float(table.supply_stock.satiety)-4.)
 if target>=0 and dog_bound:state.dog_paid_serial=int(state.get("dog_serial",0))
 if not dog_bound:
  _stop_visual_fight()
  if is_instance_valid(fight):fight.step(dt,table.camera,_fight_light())
  return
 if target<0:dog_release=true
 else:dog_release=false
 if dog_release or (is_instance_valid(fight) and fight.active and fight.target_id!=target):
  _stop_visual_fight()
 if not dog_release and target>=0 and _choreograph_fight(dog,target,dt):
  _fight_audio(dog,target,now)
  return
 if is_instance_valid(fight) and fight.active:_stop_visual_fight()
 if is_instance_valid(fight):fight.step(dt,table.camera,_fight_light())
 dog.global_rotation.x=lerpf(dog.global_rotation.x,0.,1.-exp(-12.*dt))
 dog.global_rotation.z=lerpf(dog.global_rotation.z,0.,1.-exp(-12.*dt))
 var destination:Vector3=dog_home.origin
 var reach:=0.
 if not dog_release and target>=0:
  var animal:Dictionary=state.actors[target]
  var target_pos:=to_global(animal.pos)
  # Maintain the physical central aisle; no pursuit across the desk,
  # external wall or over the windowsill.
  destination=Vector3(target_pos.x,dog.global_position.y,target_pos.z)
  if now-bark_at>2.8:
   bark_at=now
   _sound("agitated",animal.pos,true)
   _sound("bark",to_local(dog.global_position),true)
  reach=sin(fposmod(now,1.45)/1.45*PI)*.5
 var before:=dog.global_position
 var updated:=_dog_route_step(dog,destination,dt,1.4 if dog_release else 2.45)
 dog.global_position=updated
 var delta:=updated-before
 if delta.length_squared()>.00001:dog.global_rotation.y=lerp_angle(dog.global_rotation.y,atan2(-delta.z,delta.x),clampf(dt*14.,0.,1.))
 dog_stride=fposmod(dog_stride+delta.length()/.80,1.)
 dog_gait._gallop(dog_stride,clampf(delta.length()/maxf(dt,.001),0.,1.),reach,dt,.80)
 if dog_release and (updated.distance_to(destination)<.035 or (dog_path_index>=dog_path.size() and updated.distance_to(destination)<.22)):
  _release_dog()

func _exit_tree()->void:
 _release_dog()
