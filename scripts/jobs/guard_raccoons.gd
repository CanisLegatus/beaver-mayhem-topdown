extends Node3D
## Visual projection of deterministic infestation (no per-frame chance rolls).
## One shared imported model/mesh, manual animation sampling at near/far rates,
## and a small shared real-recording audio pool. No gameplay physics bodies.
const Logic=preload("res://scripts/jobs/guard_raccoon_state.gd")
const DogCast=preload("res://scripts/jobs/guard_chase_cast.gd")
const MODEL_PATH:="res://assets/jobs/guard/raccoon/raccoon.glb"
const LOW_PATH:="res://assets/jobs/guard/raccoon/raccoon-low.glb"
const VAN=preload("res://assets/jobs/guard/supply/service_van.glb")
const RUSTLES=[preload("res://assets/audio/sfx/page.ogg"),preload("res://assets/audio/jobs/guard/supply/bag_zip.ogg"),preload("res://assets/audio/jobs/guard/foley/jug_move.ogg")]
const RATTLES=[preload("res://assets/audio/jobs/guard/foley/gate_latch.ogg"),preload("res://assets/audio/jobs/guard/supply/metal_can.ogg")]
const BARK=preload("res://assets/audio/jobs/guard/dog_bark_1.ogg")
const ROAD=preload("res://assets/audio/jobs/guard/road_car_1.ogg")
const SERVICE_POS:=Vector3(5.3,.04,-20.56)
var table
var state:Dictionary
var actors:Array[Dictionary]=[]
var van:Node3D
var voices:Array[AudioStreamPlayer3D]=[]
var last_cue:=-1000.0
var voice_idx:=0
var dog_gait:=DogCast.new()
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

func setup(owner_table)->void:
 table=owner_table
 table.space.add_child(self);name="RaccoonInfestation"
 state=Logic.attach(table.night)
 for path in ["res://assets/audio/jobs/guard/raccoon/chitter_1.ogg","res://assets/audio/jobs/guard/raccoon/chitter_2.ogg","res://assets/audio/jobs/guard/raccoon/chitter_3.ogg"]:
  if ResourceLoader.exists(path):vocal_bank.append(load(path))
 for path in ["res://assets/audio/jobs/guard/raccoon/agitated_1.ogg","res://assets/audio/jobs/guard/raccoon/agitated_2.ogg"]:
  if ResourceLoader.exists(path):agitated_bank.append(load(path))
 _prepare_cast(int(state.count))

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
    if is_instance_valid(anim):
     anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
     for clip in anim.get_animation_list():anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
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
    actors.append({"node":root,"skin":skin,"anim":anim,"cover":cover,"interior":false,"pose":"","clock":float(i%5)*.014,"seen":false,"low":low})
 if count>0:
  van=VAN.instantiate() as Node3D;van.name="AnimalControlVan";add_child(van);van.hide()
  for i in 3:
   var a:=AudioStreamPlayer3D.new();a.unit_size=.85;a.max_distance=19.;a.bus=&"SFX";a.name="InfestationFoley%d"%i;add_child(a);voices.append(a)

func warm_bodies()->Array[Node3D]:
 var result:Array[Node3D]=[]
 for i in mini(3,actors.size()):result.append(actors[i].node)
 if actors.size()>8:result.append(actors[8].node)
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

func _loot_message(key:String)->String:
 match key:
  "food":return "Еноты растащили корм."
  "tea":return "Еноты разорвали пачку чая."
  "coffee":return "Еноты стащили кофе."
  _:return "Еноты рассыпали патроны."

func advance(dt:float)->void:
 if state.is_empty():return
 if not table.night.has("raccoons") or not is_same(table.night.raccoons,state) or table.night.finished:
  for row in actors:row.node.hide()
  if is_instance_valid(van):van.hide()
  _release_dog()
  return
 var openings:=apertures()
 var cues:=Logic.tick(state,table.night,table.supply_stock,openings)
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
  elif kind=="service_wait":
   if not table._guard_asleep():table._set_notice("Откройте дверь службе отлова: енот заперт внутри.",table.GOLD)
  elif kind=="clear":
   if state.get("service_door_owned",false) and table.cozy.portals.front_open():
    table.cozy.portals.toggle("front_door",_player_position())
   state.service_door_owned=false
   if not table._guard_asleep():table._set_notice("Еноты ушли. Запасы снова в безопасности.",table.AQUA)
  elif kind=="loot":
   stock_changed=true
   _sound(kind,cue.pos,true)
   if not table._guard_asleep():table._set_notice(_loot_message(cue.id),table.GOLD)
  else:_sound(kind,cue.pos,cue.inside)
 if state.phase=="service":
  if not state.get("service_door_attempted",false):_open_service_door_once()
  elif state.get("service_door_owned",false) and not table.cozy.portals.front_open():state.service_door_owned=false
 if inside_count>0 and previous_inside==0 and not table._guard_asleep():table._set_notice("Енот пробрался внутрь! Закройте двери и окна.",table.GOLD)
 previous_inside=inside_count
 if stock_changed:table.supply.sync()
 _sync_cast(dt)
 _sync_van()
 _dog(dt)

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
 if float(table.night.seconds)>=next_near:
  next_near=float(table.night.seconds)+.3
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
  node.visible=visible_now
  if not visible_now:draw.seen=false;continue
  var aim:Vector3=source.pos
  var before:=node.position
  node.position=aim if not draw.seen else node.position.lerp(aim,1.-exp(-22.*clampf(dt,0.,.20)))
  node.rotation.y=lerp_angle(node.rotation.y,float(source.yaw),1.-exp(-15.*clampf(dt,0.,.20)))
  draw.seen=true
  if draw.interior!=source.inside:
   draw.interior=source.inside
   for visual in draw.cover:visual.layers=table.cozy.INTERIOR_LIGHT_LAYER if source.inside else 1
  var moving:bool=not source.path.is_empty() and source.index<source.path.size()
  var climb:bool=moving and absf(float(source.path[source.index].y)-node.position.y)>.11
  var pose:="climb" if climb else "flee" if moving and source.phase in ["escape","exit_room"] else "walk" if moving else "sniff" if source.phase in ["yard","inside"] else "idle"
  var ap:AnimationPlayer=draw.anim
  draw.clock+=dt
  var cadence:=.04 if near_ids.has(i) else .10
  if is_instance_valid(ap) and draw.clock>=cadence:
   var elapsed:float=draw.clock;draw.clock=0.
   var clip:=StringName(pose)
   if not ap.has_animation(clip):clip=&"walk" if moving and ap.has_animation(&"walk") else &"idle"
   if ap.has_animation(clip):
    if draw.pose!=str(clip):ap.play(clip,.08);draw.pose=str(clip)
    var scale_rate:=clampf(float(source.pace)/(.39 if pose=="flee" else .14),.80,3.) if moving and not climb else 1.
    ap.advance(elapsed*scale_rate)
  # Climbing body pitch follows the actual trajectory. Root never floats
  # merely because a loop is playing; feet meet the measured waypoints.
  var delta:=node.position-before
  var pitch:=clampf(atan2(delta.y,maxf(.01,Vector2(delta.x,delta.z).length())),-1.2,1.2) if climb else 0.
  skin.rotation.x=lerpf(skin.rotation.x,pitch,1.-exp(-14.*clampf(dt,0.,.20)))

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
 dog_pose=StringName(dog.get("pose_name"));dog_original_processing=dog.is_processing()
 dog.set_meta("yard_driver",get_instance_id());dog.set_process(false);dog_gait.dog=dog
 table._close_durak()
 return true

func _release_dog()->void:
 if not dog_bound:return
 var dog:Node3D=table.cozy.dog
 if is_instance_valid(dog) and dog.get_meta("yard_driver",-1)==get_instance_id():
  dog.remove_meta("yard_driver");dog.set_process(dog_original_processing);dog.set_pose(&"standing")
  dog.set_pose(dog_pose)
 dog_bound=false;dog_release=false;dog_gait.dog=null

func _dog(dt:float)->void:
 var dog:Node3D=table.cozy.dog
 if not is_instance_valid(dog):return
 var now:=float(table.night.seconds)
 var owned_by_other:=dog.has_meta("yard_driver") and int(dog.get_meta("yard_driver"))!=get_instance_id()
 # The real animal can be busy on an existing thief pursuit; don't acquire
 # the same rig twice. Hunger can prevent a new fight.
 var target:=Logic.dog_contact(state,now,to_local(dog.global_position),not owned_by_other and (dog_bound or float(table.supply_stock.satiety)>=20.))
 if target>=0 and not dog_bound:
  if not _bind_dog():return
  table._set_notice("Жучка дерётся с енотами, позвать её сейчас нельзя.",table.GOLD)
  if int(state.get("dog_paid_serial",-1))!=int(state.get("dog_serial",0)):
   table.supply_stock.satiety=maxf(0.,float(table.supply_stock.satiety)-4.)
 if target>=0 and dog_bound:state.dog_paid_serial=int(state.get("dog_serial",0))
 if not dog_bound:return
 if target<0:dog_release=true
 else:dog_release=false
 var destination:Vector3=dog_home.origin
 var reach:=0.
 if not dog_release and target>=0:
  var animal:Dictionary=state.actors[target]
  var target_pos:=to_global(animal.pos)
  # Maintain the physical central aisle; no pursuit across the desk,
  # external wall or over the windowsill.
  destination=Vector3(clampf(target_pos.x,.92,1.87),dog.global_position.y,clampf(target_pos.z,-3.04,-1.47))
  if now-bark_at>2.8:
   bark_at=now
   _sound("agitated",animal.pos,true)
   _sound("bark",to_local(dog.global_position),true)
  reach=sin(fposmod(now,1.45)/1.45*PI)*.5
 var before:=dog.global_position
 var updated:=before.move_toward(destination,clampf(dt,0.,.2)*(1.4 if dog_release else 2.45))
 dog.global_position=updated
 var delta:=updated-before
 if delta.length_squared()>.00001:dog.global_rotation.y=lerp_angle(dog.global_rotation.y,atan2(-delta.z,delta.x),clampf(dt*14.,0.,1.))
 dog_stride=fposmod(dog_stride+delta.length()/.80,1.)
 dog_gait._gallop(dog_stride,clampf(delta.length()/maxf(dt,.001),0.,1.),reach,dt,.80)
 if dog_release and updated.distance_to(destination)<.035:
  _release_dog()

func _exit_tree()->void:
 _release_dog()
