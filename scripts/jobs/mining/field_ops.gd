extends Node
## A quarry-specific host of the shared delivery, shift weather and actor rigs.
## Order panels do not pause physics time. All receipt actions stay on site.
const Shift=preload("res://scripts/jobs/mining/shift.gd")
const Supply=preload("res://scripts/jobs/guard_supply.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const GuardWeather=preload("res://scripts/jobs/guard_weather.gd")
const Cast=preload("res://scripts/jobs/guard_chase_cast.gd")
const Dog=preload("res://scripts/jobs/zhuchka_motion.gd")
const DogLink=preload("res://scripts/jobs/zhuchka_guard_link.gd")
const DogFace=preload("res://scripts/jobs/zhuchka_release_face.gd")
const DOG_BARKS=[preload("res://assets/audio/jobs/guard/dog_bark_1.ogg"),preload("res://assets/audio/jobs/guard/dog_bark_2.ogg")]
const DOG_FOLEY=preload("res://assets/audio/jobs/guard/dog_content_1.ogg")
const Machine=preload("res://scripts/jobs/mining/excavator.gd")
const ART:="res://assets/jobs/mining/"
const PHONE:=Vector3(-1.66,.855,3.19)
const CLOCK:=Vector3(1.944,1.58,3.14)
const RADAR:=Vector3(-.48,1.00,3.54)
const BIN:=Vector3(2.90,.015,-1.05)
const STASH:=Vector3(4.74,.026,1.45)
const COURIER:=Vector3(5.50,.021,-1.35)
const DOG_AT:=Vector3(2.80,.048,.52)
const DOOR_YAW:=PI
const CHECK_YAW:=-PI/2.
var lab
var operations:=Shift.new()
var machine:Node3D
var delivery
var hand_radar:Node3D
var desk_radar:Node3D
var radar_text:Label3D
var radar_until:=-1.
var ore_bin:Node3D
var ore_pile:Node3D
var loose_ore:Node3D
var sale_lump:Node3D
var dropping_ore:=false
var feed_bowl:Node3D
var feed_portion:Node3D
var feed_timer:Tween
var clock_key:Node3D
var local_clock:Label3D
var clock_led:StandardMaterial3D
var safe_frame:=Rect2(0,0,960,540)
var lens_tween:Tween
var can_mount:Node3D
var cans:Array[Node3D]=[]
var food_cans:Array[Node3D]=[]
var thief_fuel:Node3D
var dog:Node3D
var dog_link
var dog_audio:AudioStreamPlayer3D
var thief_yard:Node3D
var thief:Node3D
var cast
var thief_prior_index:=-1
var flee_at:=Vector3.ZERO
var last_fuel_count:=-1
var last_food_count:=-1
var shade_tick:=0.
var sky
var weather
var environment:Environment
var solar:DirectionalLight3D
var open_lamps:Array[OmniLight3D]=[]
var rain_voice:AudioStreamPlayer
var thunder_voice:AudioStreamPlayer
var thunder_played:=-1
var pickup_ore:=false
var pouring:=false
var panel:PanelContainer
var title:Label
var paragraph:Label
var prices:Label
var items_ui:VBoxContainer
var lines:Dictionary={}
var confirm:Button
var back_:Button
var express_button:Button
var probe:Button
var dog_button:Button
var engine_button:Button
var mode:=""
var counts:Dictionary={}
var express:=false
var statement:=""
var check_target:=CLOCK+Vector3(.0,.13,.09)
var bin_target:=BIN+Vector3(0,.68,0)
var clock_press:Node3D
var last_status:=""
var gear_message:=""
var elapsed_view:=0.0

func initialize(owner,env:Environment,sun:DirectionalLight3D,seed_:int,wallet:=Callable(),debit:=Callable())->void:
 lab=owner
 operations.setup(seed_,wallet,debit)
 environment=env;solar=sun
 sky=GuardSky.new();lab.space.add_child(sky);sky.setup(bool(lab.game.low_quality),false)
 weather=GuardWeather.new();lab.space.add_child(weather);weather.setup(operations.watch,not bool(lab.game.low_quality),true)
 rain_voice=_weather_voice("rain",true);thunder_voice=_weather_voice("thunder",false)
 _setup_art()
 _setup_cast()
 _panel()
 _exposure()

func _asset(id:String)->PackedScene:
 var path:=ART+id+".glb"
 return load(path) if ResourceLoader.exists(path) else null

func _mount(id:String,parent:Node3D,at:=Vector3.ZERO,turn:=0.)->Node3D:
 var a:=_asset(id)
 if a==null:return null
 var n:=a.instantiate() as Node3D
 parent.add_child(n);n.position=at;n.rotation.y=turn
 return n

func _setup_art()->void:
 var upgrade:=_mount("digger-site-upgrade",lab.space)
 if upgrade:
  # Only authored coarse collision nodes are non-rendered.
  for collider:Node in upgrade.find_children("C_*","MeshInstance3D",true,false):
   lab._collision_model(collider,false,true)
   if String(collider.name).begins_with("C_proxy_"):collider.hide()
 var check:=_mount("check-in-terminal",lab.space,CLOCK,CHECK_YAW)
 if check:
  clock_press=check
  clock_key=check.find_child("CheckInButton",true,false) as Node3D
  var marker:=check.find_child("CheckInTarget",true,false) as Node3D
  if marker:check_target=marker.global_position
  var face:=check.find_child("ShiftClock_body",true,false) as MeshInstance3D
  if face:
   for i in face.mesh.get_surface_count():
    var material:=face.get_active_material(i) as StandardMaterial3D
    if not material:continue
    if material.resource_name=="white retro":
     var removed:=material.duplicate() as StandardMaterial3D
     removed.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;removed.albedo_color=Color.TRANSPARENT
     removed.emission_enabled=false;face.set_surface_override_material(i,removed)
    elif material.resource_name=="amber retro":
     clock_led=material.duplicate() as StandardMaterial3D
     clock_led.emission_enabled=true;clock_led.emission=Color("#b98021")
     face.set_surface_override_material(i,clock_led)
  local_clock=Label3D.new();local_clock.name="LocalShiftDisplay"
  local_clock.font_size=42;local_clock.outline_size=0;local_clock.pixel_size=.00049
  local_clock.modulate=Color("#b5e3a9");local_clock.text=Watch.clock(operations.watch)
  check.add_child(local_clock);local_clock.position=Vector3(.007,.144,.091)
 desk_radar=_mount("digger-radar",lab.space,RADAR,DOOR_YAW)
 hand_radar=_mount("digger-radar",lab.cam,Vector3(-.30,-.31,-.67),.11)
 if hand_radar:
  hand_radar.rotation.x=-.19;hand_radar.hide()
  var screen:=hand_radar.find_child("RadarScreen",true,false) as Node3D
  if screen:
   radar_text=Label3D.new();radar_text.font_size=28;radar_text.line_spacing=0;radar_text.pixel_size=.00051
   radar_text.modulate=Color("#b0e9ab");radar_text.outline_size=0
   radar_text.shaded=false;screen.add_child(radar_text);radar_text.position.z=.006
 var shell:=_mount("digger-ore-bin",lab.space,BIN,PI)
 if shell:
  ore_bin=shell;lab._collision_model(ore_bin)
  var anchor:=shell.find_child("OrePileAnchor",true,false) as Node3D
  if anchor:ore_pile=_mount("digger-ore-pile",anchor)
  else:ore_pile=_mount("digger-ore-pile",ore_bin,Vector3(0,.29,0))
 if ore_pile:ore_pile.hide()
 # Single, non-overlapping sale animation; retain the exact authored mesh.
 sale_lump=_mount("digger-ore-pile",lab.space)
 if sale_lump:sale_lump.hide()
 loose_ore=_mount("digger-ore-pile",lab.carry_mount,Vector3(0.,-.64,.07))
 if loose_ore:loose_ore.scale=Vector3.ONE*.25;loose_ore.hide()
 var stash:=_mount("digger-diesel-stash",lab.space,STASH)
 var fuel_marker:=stash.find_child("DieselCanShelf",true,false) as Node3D if stash else null
 var base_at:Vector3=fuel_marker.global_position if fuel_marker else STASH+Vector3.UP*.14
 if stash:lab._collision_model(stash)
 for i in Supply.QUARRY_CAP.diesel:
  var c:=_mount("digger-fuel-can",lab.space,base_at+Vector3((i-1)*.27,0.,.025),.08*(i-1))
  if c:cans.append(c)
 can_mount=_mount("digger-fuel-can",lab.cam,Vector3(.32,-.47,-.63),-.15)
 if can_mount:can_mount.hide()
 var food:=load("res://assets/jobs/guard/supply/can.glb") as PackedScene
 feed_bowl=(load("res://assets/jobs/guard/zhuchka-bed-bowl.glb") as PackedScene).instantiate()
 lab.space.add_child(feed_bowl);feed_bowl.position=DOG_AT+Vector3(-.12,-.036,.15)
 feed_portion=(load("res://assets/jobs/guard/supply/portion.glb") as PackedScene).instantiate()
 lab.space.add_child(feed_portion);feed_portion.position=feed_bowl.position+Vector3(.34,.024,-.15);feed_portion.hide()
 for i in Supply.QUARRY_CAP.food:
  var c:=food.instantiate() as Node3D
  lab.space.add_child(c);c.position=Vector3(3.21+float(i)*.089,.175,.99)
  food_cans.append(c)
 var fuel:=_asset("digger-fuel-can")
 delivery=Props.new();delivery.setup_quarry(lab.space,COURIER,PHONE,fuel,func():return false)
 for voice:AudioStreamPlayer3D in delivery.speakers:voice.bus=&"SFX"
 lab._collision_model(delivery.door,true)
 machine=Machine.new();machine.name="MiniExcavator";lab.space.add_child(machine)
 machine.configure(lab,_asset("digger-excavator"))
 for p:Vector3 in [Vector3(-2.01,2.38,-.16),Vector3(2.05,2.36,-.16),Vector3(5.38,1.89,-2.14),Vector3(-4.84,2.20,-6.8),Vector3(2.91,1.82,-.78)]:
  var fixture:=OmniLight3D.new()
  fixture.position=p;fixture.omni_range=7.0;fixture.light_color=Color("#ffe1a3");fixture.shadow_enabled=false
  lab.space.add_child(fixture);open_lamps.append(fixture)
 _sync_store()

func _setup_cast()->void:
 thief_yard=Node3D.new();thief_yard.name="WorkingYard";lab.space.add_child(thief_yard)
 var dog_holder:=Node3D.new();lab.space.add_child(dog_holder)
 dog=Dog.new();dog.name="Zhuchka";dog.position=DOG_AT;dog.rotation.y=-.7;dog_holder.add_child(dog)
 var path:="res://assets/jobs/guard/zhuchka-rigged-low.glb" if lab.game.low_quality else "res://assets/jobs/guard/zhuchka-rigged.glb"
 var dog_model:Node3D=(load(path) as PackedScene).instantiate()
 dog.add_child(dog_model)
 var sk:=dog_model.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
 if dog.configure(sk,bool(lab.game.low_quality)):
  dog.set_pose(&"lying")
  # The body GLBs are not the complete release dog: anatomical head and
  # eyes are attached to the live head bone by this separate scene.
  var face:=DogFace.new();dog.add_child(face)
  face.setup(sk,dog_model,bool(lab.game.low_quality),null,PHONE+Vector3.UP*.45)
  dog.visual_face=face
 var routes:Dictionary[StringName,Vector3]={&"bed":DOG_AT,
  &"sniff":Vector3(3.43,DOG_AT.y,.55),&"watch":Vector3(3.69,DOG_AT.y,1.20)}
 dog.configure_routes(routes,true)
 dog_link=DogLink.new();add_child(dog_link)
 var marks:Dictionary[StringName,Vector3]={&"player":DOG_AT+Vector3(-1.,1.,0),&"window":STASH+Vector3.UP}
 dog_link.setup(operations.watch,dog,marks,routes)
 dog_audio=AudioStreamPlayer3D.new();dog_audio.bus=&"SFX";dog_audio.unit_size=3.;dog_audio.volume_db=-6.;dog.add_child(dog_audio)
 dog_link.performance_cue.connect(_dog_room_voice)
 cast=Cast.new();cast.external_payload=true
 cast.dog_route.assign([Vector3(3.13,.05,.52),Vector3(3.84,.05,1.06),Vector3(4.38,.05,1.26)])
 thief=cast.make_thief(thief_yard)
 thief_fuel=_mount("digger-fuel-can",thief_yard)
 if thief_fuel:thief_fuel.hide()

func _weather_voice(id:String,loop_:bool)->AudioStreamPlayer:
 var voice:=AudioStreamPlayer.new();voice.bus=&"SFX";voice.volume_db=-65.
 var recording:=load("res://assets/audio/jobs/guard/watch_"+id+".ogg") as AudioStreamOggVorbis
 var copy:=recording.duplicate() as AudioStreamOggVorbis
 copy.loop=loop_;voice.stream=copy;add_child(voice)
 return voice

func _exposure()->void:
 var t:=float(operations.watch.seconds)
 weather.observe(t)
 # Rain motion needs a per-render-frame update only while drops are visible.
 # The exposure clock remains authoritative and wakes it at the same sample.
 var animate_drops:=is_instance_valid(weather.drops) and bool(weather.drops.visible)
 if weather.is_processing()!=animate_drops:weather.set_process(animate_drops)
 var toward:Vector3=sky.update_sky(t)
 solar.look_at_from_position(toward,Vector3.ZERO,Vector3.UP)
 var rain:float=weather.rain
 var formation:=lerpf(0. if posmod(int(operations.watch.seed),4)==0 else 1.,
  3. if weather.plan.kind=="storm" else 2.,smoothstep(.015,.42,rain))
 sky.apply_cloud_cover(rain,weather.flash,formation,float(posmod(int(operations.watch.seed),101)))
 var transmission:float=sky.direct_transmittance(formation,rain)
 var cloud_shade:=1.-transmission
 var transition:=1.-smoothstep(-7.3,1.1,float(sky.solar_elevation))
 solar.light_color=sky.surface_light.lerp(Color("#9eb0c4"),cloud_shade*.36)
 var sun_ground:=smoothstep(-.833,24.,float(sky.solar_elevation))
 var moon_ground:float=sky.lunar_fraction*maxf(0.,sin(deg_to_rad(sky.lunar_elevation)))
 solar.light_energy=(.93*sun_ground+.031*moon_ground)*transmission
 environment.background_color=Color("#7e7670").lerp(Color("#09131f"),transition)
 var fill:=Color("#b3c9b0").lerp(Color("#a8b8ce"),cloud_shade*.82)
 environment.ambient_light_color=fill.lerp(Color("#768ca8"),transition)
 environment.ambient_light_energy=lerpf(lerpf(.67,.54,cloud_shade),.023,transition)
 environment.fog_enabled=true;environment.fog_sky_affect=0.
 environment.fog_density=.00065+rain*.0038+cloud_shade*.00065
 environment.fog_light_color=environment.ambient_light_color*lerpf(.66,.015,transition)
 for loc:OmniLight3D in open_lamps:loc.light_energy=smoothstep(.15,.80,transition)*.93

func _weather_audio(dt:float)->void:
 var rain:float=weather.rain
 if rain>.01 and not rain_voice.playing:rain_voice.play(fposmod(float(operations.watch.seconds),rain_voice.stream.get_length()))
 var target:=-8.+linear_to_db(maxf(.01,rain))-(9. if lab._inside() else 0.) if rain>.01 else -65.
 rain_voice.volume_db=move_toward(rain_voice.volume_db,target,dt*38.)
 if rain<=.01 and rain_voice.volume_db< -62. and rain_voice.playing:rain_voice.stop()
 if weather.strike>=0 and weather.strike!=thunder_played and weather.rumble>0.:
  thunder_played=weather.strike;thunder_voice.volume_db=-10.5 if lab._inside() else -4.5;thunder_voice.play()

func _physical_bag()->bool:
 return is_instance_valid(delivery.bag) and lab.cam.global_position.distance_to(delivery.bag.global_position)<2.06

func _present_delivery()->void:
 var order:Dictionary=operations.watch.get("delivery",{})
 var phase:=String(order.get("phase","idle"))
 var pct:=0. if phase in ["idle","transit"] else clampf(inverse_lerp(float(order.phase_at),float(order.until),float(operations.watch.seconds)),0.,1.)
 delivery.show_delivery("idle" if phase=="transit" else phase,order.get("packed",{}) if phase=="open" else {},pct)

func _sync_store()->void:
 if last_fuel_count!=int(operations.stock.diesel):
  last_fuel_count=operations.stock.diesel
  for i in cans.size():cans[i].visible=i<last_fuel_count
 if last_food_count!=int(operations.stock.food):
  last_food_count=operations.stock.food
  for i in food_cans.size():food_cans[i].visible=i<last_food_count
 if can_mount and not pouring:can_mount.visible=operations.carried_can

func step(dt:float,axis:Vector2)->void:
 machine.update_motion(dt,axis)
 if not operations.active():
  if is_instance_valid(dog_link):dog_link.observe(operations.watch,false,true,dt)
  return
 var w:=operations.watch
 var cues:=operations.advance(dt,_physical_bag())
 if w.finished:
  # No automatic results overlay or camera teleport: a seated operator
  # must dismount normally and walk back to the same physical time clock.
  var was_mounted:bool=machine.engaged
  machine.stop();machine.engaged=was_mounted;_close_rain()
  if local_clock:local_clock.text=Watch.clock(w)
  if clock_led:clock_led.emission=Color("#d68f34");clock_led.albedo_color=Color("#ae7a44")
  lab.axis=Vector2.ZERO;lab.drill_held=false;lab.dig_button.hide()
  thief.hide();if_hide(thief_fuel);delivery.show_delivery("idle")
  if not mode.is_empty():close_panel()
  _refresh_buttons()
  lab._set_notice("Время вышло. Вернитесь к табельному терминалу.")
  return
 for cue in cues:
  match cue:
   "knock":lab._set_notice("Курьер стучит в створку у склада топлива.")
   "missed":
    if mode=="claim":close_panel()
    lab._set_notice("Курьер ушёл. Оплата не вернулась.")
   "loss":lab._set_notice("Вор унёс канистру на 5 л.")
 _present_delivery()
 _raid(dt)
 _sync_store()
 shade_tick-=dt;elapsed_view+=dt
 if shade_tick<=0.:
  shade_tick=.09;_exposure()
 _weather_audio(dt)
 if radar_until>0. and float(w.seconds)>=radar_until:
  radar_until=-1.;if_hide(hand_radar)
 if elapsed_view>.20:
  elapsed_view=0.;_refresh_buttons()
  if local_clock:local_clock.text=Watch.clock(w)
  if not mode.is_empty():_fill_panel()

func _close_rain()->void:
 rain_voice.stop();thunder_voice.stop()

func if_hide(node:Node3D)->void:
 if node:node.hide()

func _raid(dt:float)->void:
 var w:=operations.watch
 var stage:=String(w.stage)
 var hot:=stage in ["approach","carry","flee","escaped"]
 var original:=thief.position
 var end:=Vector3(13.4,.04,.74)
 var entry:=Vector3(13.7,.04,-1.56)
 var grab:=STASH+Vector3(.10,.02,-.58)
 if int(w.index)!=thief_prior_index:
  thief_prior_index=int(w.index);operations.raid_unit_taken=false
 var visible:bool=hot and (int(operations.stock.diesel)>0 or operations.raid_unit_taken or cast.dog_mode!=0)
 thief.visible=visible
 if not visible:
  cast.tick("quiet","",0.,dt,thief,thief_yard);if_hide(thief_fuel)
  dog_link.observe(w,false,true,dt);return
 var p:=clampf(float(w.progress),0.,1.)
 var phase:=Watch.pickup_phase(w)
 var contact:=bool(phase.get("has_contact",false))
 var line:=stage
 match stage:
  "approach":thief.position=entry.lerp(grab,p)
  "carry":
   if phase.get("is_lifting",false):
    thief.position=grab;line="pickup"
   else:thief.position=grab.lerp(end,float(phase.get("carry_progress",0.)))
  "flee":
   if cast.prior_thief_stage!="flee":flee_at=original
   thief.position=flee_at.lerp(end,p)
  "escaped":thief.position=end.lerp(end+Vector3(1.8,0.,.13),p)
 var delta:Vector3=thief.position-original
 if delta.length_squared()>.00001:
  thief.rotation.y=lerp_angle(thief.rotation.y,atan2(-delta.x,-delta.z),minf(1.,dt*12.))
 if stage=="approach" and p<.04:thief.rotation.y=atan2(entry.x-grab.x,entry.z-grab.z)
 if line=="pickup":thief.rotation.y=lerp_angle(thief.rotation.y,PI,minf(1.,dt*16.))
 if stage in ["approach","carry"] and Supply.dog_mode(float(operations.stock.satiety))=="auto":
  _send_dog(true)
 if operations.dog_tick(dog.global_position.distance_to(thief.global_position)):
  flee_at=thief.position;lab._set_notice("Жучка догнала вора. Дизель на месте.")
  line="flee"
 var pursuing:bool=operations.dog_sent and Watch.active(w)
 cast.tick(line,String(w.last),p,dt,thief,thief_yard,float(phase.get("pickup_elapsed",-1.)),contact,
  thief.position.distance_to(grab) if line=="approach" else -1.,true,false,false,pursuing)
 if thief_fuel:
  thief_fuel.visible=contact or (stage=="escaped" and operations.raid_unit_taken)
  if thief_fuel.visible:
   thief_fuel.global_position=cast.hand_grip_world()+Vector3(0.,-.26,.0)
   thief_fuel.global_rotation=Vector3(0.,thief.rotation.y,-.06)
  if contact and not cans.is_empty() and operations.stock.diesel>0:
   var index:=mini(cans.size(),int(operations.stock.diesel))-1
   cans[index].hide()
  elif last_fuel_count>0:
   for i in cans.size():cans[i].visible=i<last_fuel_count
 if not pursuing and cast.dog_mode==0:dog_link.observe(w,false,true,dt)

func _dog_room_voice(cue:StringName,_strength:float)->void:
 if cue==&"lick" and feed_portion.visible and not dog_link.behavior.feeding_pending:
  # Leave food in the bowl throughout the approach, including a return
  # from a pursuit. Remove only once the arriving dog actually eats.
  if is_instance_valid(feed_timer):feed_timer.kill()
  feed_timer=create_tween()
  feed_timer.tween_interval(3.2);feed_timer.tween_callback(feed_portion.hide)
  lab._set_notice("Жучка поела.")
 if cue in [&"sniff",&"lick"] and not dog_audio.playing:
  dog_audio.stream=DOG_FOLEY;dog_audio.play()

func _send_dog(automatic:=false)->void:
 var mood:=operations.request_dog(automatic)
 if mood in ["auto","command","slow"]:
  if not dog_audio.playing:
   dog_audio.stream=DOG_BARKS[posmod(int(operations.watch.index),DOG_BARKS.size())]
   dog_audio.play()
  if mood=="slow":lab._set_notice("Голодная Жучка медлит…")
  elif not automatic:lab._set_notice("Жучка бежит к складу.")
 elif mood=="refuse" and not automatic:lab._set_notice("Жучка голодна. Она не выйдет.")

func _panel()->void:
 probe=lab._btn("Скан",Rect2(643,470,113,58),scan)
 dog_button=lab._btn("Жучка",Rect2(643,404,113,56),_send_dog)
 engine_button=lab._btn("Зажигание",Rect2(643,338,113,56),_ignition)
 probe.hide();dog_button.hide();engine_button.hide()
 panel=PanelContainer.new();panel.name="QuarryPaperwork"
 panel.position=Vector2(17,114);panel.custom_minimum_size.x=406.;panel.mouse_filter=Control.MOUSE_FILTER_STOP
 var style:=StyleBoxFlat.new();style.bg_color=Color("#16241dec");style.border_color=Color("#b19d64")
 style.set_border_width_all(1);style.set_corner_radius_all(7)
 style.content_margin_left=15;style.content_margin_right=15;style.content_margin_top=12;style.content_margin_bottom=12
 panel.add_theme_stylebox_override("panel",style);lab.add_child(panel)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",10);panel.add_child(column)
 title=_paper_label(21);column.add_child(title)
 paragraph=_paper_label(16);paragraph.custom_minimum_size.x=371.;paragraph.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(paragraph)
 items_ui=VBoxContainer.new();items_ui.add_theme_constant_override("separation",5);column.add_child(items_ui)
 for id:String in Supply.QUARRY_UNITS:
  var row:=HBoxContainer.new();items_ui.add_child(row)
  var name_:=_paper_label(16);name_.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(name_)
  var minus:=_paper_button("−",50.,_bump.bind(id,-1));row.add_child(minus)
  var value:=_paper_label(17);value.custom_minimum_size.x=34.;value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;row.add_child(value)
  var plus:=_paper_button("+",50.,_bump.bind(id,1));row.add_child(plus)
  lines[id]=[name_,value,minus,plus]
 express_button=_paper_button("Обычная · 90–180 с",375.,func():express=not express;_fill_panel());column.add_child(express_button)
 prices=_paper_label(16);column.add_child(prices)
 var row:=HBoxContainer.new();row.add_theme_constant_override("separation",9);column.add_child(row)
 back_=_paper_button("Назад",111.,panel_back);row.add_child(back_)
 confirm=_paper_button("",255.,_submit);row.add_child(confirm)
 panel.hide()

func _paper_label(px:int)->Label:
 var l:=Label.new();l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",Color("#eee9c9"));l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return l

func _paper_button(caption:String,width:float,on_press:Callable)->Button:
 var b:=Button.new();b.text=caption;b.custom_minimum_size=Vector2(width,47);b.pressed.connect(on_press)
 b.add_theme_font_size_override("font_size",17);return b

func _open(next:String)->void:
 mode=next;statement="";express=false;lab.axis=Vector2.ZERO;lab.mov_id=-1;lab.look_id=-1
 lab.action.hide();lab.dig_button.hide();counts=Supply.make_counts(operations.stock)
 panel.show();_fill_panel();_refresh_buttons()
 lab.joystick.hide();lab.hint.hide()
 _fit_panel.call_deferred()
 if next=="lease":_focus_lens(55.)
 if next=="order":delivery.depot_phone(true)

func close_panel()->void:
 if mode=="receipt":
  lab.back();return
 if mode=="order":delivery.depot_phone(false)
 if mode=="lease":_focus_lens(65.)
 mode="";panel.hide();lab.joystick.show();lab.hint.show();lab._refresh();_refresh_buttons()

func fit(frame:Rect2)->void:
 safe_frame=frame
 if is_instance_valid(panel) and panel.visible:_fit_panel.call_deferred()

func _fit_panel()->void:
 if not is_instance_valid(panel) or not panel.visible:return
 var needed:=panel.get_combined_minimum_size()
 var s:=minf(1.,maxf(.62,(safe_frame.size.x-32.)/maxf(1.,needed.x)))
 panel.scale=Vector2.ONE*s;panel.size=needed
 var upper:=safe_frame.position.y+13.
 var lower:=maxf(upper,safe_frame.end.y-needed.y*s-15.)
 var desired:=278. if mode=="lease" else 115.
 panel.position=Vector2(clampf(17.,safe_frame.position.x+16.,maxf(safe_frame.position.x+16.,safe_frame.end.x-needed.x*s-16.)),clampf(desired,upper,lower))

func _focus_lens(fov:float)->void:
 if is_instance_valid(lens_tween):lens_tween.kill()
 lens_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 lens_tween.tween_property(lab.cam,"fov",fov,.25)

func _bump(id:String,inc:int)->void:
 if mode not in ["order","claim"]:return
 var asked:Dictionary=operations.watch.get("delivery",{}).get("asked",{})
 var cap:=Supply.limit(operations.stock,id) if mode=="order" else int(asked.get(id,0))
 counts[id]=clampi(int(counts[id])+inc,0,cap);statement="";_fill_panel()

func _fill_panel()->void:
 if mode.is_empty():return
 var buying:=mode=="order";var claim:=mode=="claim"
 items_ui.visible=buying or claim;express_button.visible=buying
 prices.visible=mode!="receipt";back_.visible=mode!="receipt"
 confirm.disabled=false
 var money:=int(operations.balance.call())
 match mode:
  "lease":
   title.text="Табельный терминал · наряд"
   paragraph.text="Аренда участка: $%d. Смена %d минут. Расходы могут оказаться выше выручки."%[Shift.RENT,ceili(Watch.DURATION/60.)]
   prices.text=("%s $%d"%["Учебный кошелёк:" if operations.practice else "В кошельке:",money]) if statement.is_empty() else statement
   confirm.text="Оплатить и начать"
   confirm.disabled=money<Shift.RENT
  "order","claim":
   title.text="Телефон · доставка" if buying else "Недостача в сумке"
   paragraph.text=("Канистра дизеля 5 л или корм для Жучки." if buying else "Укажите только то, чего действительно нет.") if statement.is_empty() else statement
   var order:Dictionary=operations.watch.get("delivery",{})
   for id:String in Supply.QUARRY_UNITS:
    var row:Array=lines[id]
    var cap:=Supply.limit(operations.stock,id) if buying else int(order.get("asked",{}).get(id,0))
    row[0].text=Supply.order_title(id)+(" · $%d"%Supply.unit_price(operations.stock,id) if buying else " · заказано %d"%cap)
    row[1].text=str(counts[id]);row[2].disabled=int(counts[id])<=0;row[3].disabled=int(counts[id])>=cap
   var quote:=Supply.quote(operations.stock,counts,express) if buying else -1
   express_button.text="Экспресс · 15 с" if express else "Обычная · 90–180 с"
   prices.visible=buying
   prices.text="Итого $%d · кошелёк $%d"%[quote,money] if quote>=0 else "Доставка от $%d · кошелёк $%d"%[Supply.DELIVERY_FEE,money]
   confirm.text="Заказать" if buying else "Подать претензию"
   confirm.disabled=not order.is_empty() or quote<0 or money<quote+int(operations.stock.debt) if buying else Supply.is_empty(counts)
  "bag":
   title.text="Курьер · сверка"
   paragraph.text="Пересчитайте канистру и корм в сумке. Принято будет фактическое количество."
   prices.visible=false;back_.text="Претензия"
   confirm.text="Принять заказ"
   confirm.disabled=not _physical_bag() or operations.watch.get("delivery",{}).get("phase")!="open"
  "receipt":
   title.text="Смена закрыта"
   paragraph.text="Сдано породы: %.1f кг · выручка $%d\nАренда $%d · расходы сверх аренды $%d\nЧистый итог: %s$%d\nУнесено канистр: %d · не сдано: %.1f кг"%[
    operations.sold_ore*.1,operations.sales,Shift.RENT,operations.expenses-Shift.RENT+int(operations.stock.debt),
    "−" if operations.net()<0 else "+",absi(operations.net()),operations.stolen,operations.carried_ore*.1]
   confirm.text="Покинуть карьер"
 if mode!="bag":back_.text="Назад"

func panel_back()->void:
 if mode=="bag":_open("claim")
 elif mode=="claim" and _physical_bag():_open("bag")
 else:close_panel()

func _submit()->void:
 match mode:
  "lease":
   if not lab._looking_at(check_target,.29,2.1):statement="Подойдите к табельному терминалу.";_fill_panel();return
   if not operations.begin():statement="Не хватает денег или смена уже началась.";_fill_panel();return
   close_panel()
   if clock_led:clock_led.emission=Color("#6ee68c");clock_led.albedo_color=Color("#6aca80")
   if clock_key:
    var key_at:=clock_key.position.z
    var click:=create_tween()
    click.tween_property(clock_key,"position:z",key_at-.006,.07)
    click.tween_property(clock_key,"position:z",key_at,.12)
   lab._set_notice("Аренда $%d оплачена. У вас ровно %d минут."%[Shift.RENT,ceili(Watch.DURATION/60.)])
  "order":
   var delay:=operations.order(counts,express)
   if delay<0:statement="Проверьте кошелёк, полку или текущий заказ.";_fill_panel();return
   close_panel();lab._set_notice("Заказ оплачен. Курьер постучит через %d с."%delay if express else "Заказ оплачен. Курьер в пути.")
  "bag":
   if operations.accept_delivery():
    close_panel();_present_delivery();_sync_store();lab._set_notice("Принято количество из сумки.")
  "claim":
   if not _physical_bag():return
   var result:=operations.report_shortage(counts)
   if result in ["correct","false"]:
    close_panel();_present_delivery();_sync_store()
    lab._set_notice("Поставщик восполнил заказ; скидка 20%." if result=="correct" else "Ложная претензия: штраф $%d."%Supply.FALSE_FINE)
   else:statement="Укажите все недостающие позиции и их количество.";_fill_panel()
  "receipt":lab.back()

func _refresh_buttons()->void:
 var loose:bool=operations.active() and mode.is_empty() and not lab.terminal_open
 dog_button.visible=loose and (Watch.active(operations.watch) or float(operations.watch.dogs)>0.)
 dog_button.disabled=operations.watch.dogs>0. or operations.dog_sent or operations.dog_due>=0.
 dog_button.text=("Жучка · %d с"%ceili(float(operations.watch.dogs))) if operations.watch.dogs>0. else "Жучка"
 probe.visible=loose and pickup_ore and not machine.engaged and not operations.carried_can
 engine_button.visible=loose and machine.engaged
 engine_button.text="Заглушить" if machine.running else "Зажигание"
 engine_button.disabled=machine.arm_busy

func short_status()->String:
 if operations.checkout_pending():return "Время вышло · чек-аут у терминала"
 if not operations.active():return "Смена закрыта" if operations.watch.finished else "Смена не начата · табельный терминал"
 var left:=ceili(Watch.DURATION-float(operations.watch.seconds))
 return "%02d:%02d · %.1f м³ из 100 · руда %.1f кг  ·  $%d"%[
  left/60,left%60,lab.terrain.volume(),operations.carried_ore*.1,int(operations.balance.call())]

func aim_kind()->String:
 if machine.engaged:return "dismount"
 if not operations.active():
  if not clock_press or not lab._looking_at(check_target,.29,2.1):return ""
  if operations.checkout_pending():return "checkout"
  return "checkin" if operations.state.phase=="waiting" else ""
 if clock_press and lab._looking_at(check_target,.24,1.9):return "check_status"
 if desk_radar and not pickup_ore and lab._looking_at(desk_radar.global_position+Vector3.UP*.15,.22):return "radar"
 if ore_bin and lab._looking_at(bin_target,.62,2.1):return "sell"
 if lab._looking_at(PHONE+Vector3.UP*.09,.29,1.95):return "phone"
 if machine.actor:
  if operations.carried_can and lab._looking_at(machine.inlet.global_position,.26,1.9):return "refill"
  if not operations.carried_can and lab._looking_at(machine.seat.global_position-Vector3.UP*.42,.36,1.85):return "mount"
 if lab._looking_at(STASH+Vector3.UP*.32,.75,2.15):return "fuel_take"
 # The physical bowl, not the momentary location of the roaming dog,
 # is the authoritative feeding target. Looking at the bed is a generous
 # interaction hotspot; the portion is placed in the actual bowl.
 if lab._looking_at(feed_portion.global_position,.34,2.1) or lab._looking_at(DOG_AT+Vector3.UP*.25,.57,2.1):return "feed"
 var d:=String(operations.watch.get("delivery",{}).get("phase",""))
 if d=="open" and _physical_bag() and lab._looking_at(delivery.bag.global_position+Vector3.UP*.10,.53,2.30):return "receive"
 if d=="knock" and lab._looking_at(delivery.door.to_global(Vector3(.43,1.05,.03)),.63,2.1):return "knock"
 return ""

func caption(kind:String)->String:
 return String({"checkin":"Начать смену","checkout":"Чек-аут","check_status":"Наряд оплачен","radar":"Взять радар","sell":"Сдать руду",
  "phone":"Заказать доставку","refill":"Залить 5 л","mount":"Сесть в кабину","dismount":"Слезть","fuel_take":"Взять канистру",
  "feed":"Кормить Жучку","receive":"Осмотреть сумку","knock":"Открыть курьеру"}.get(kind,""))

func interact(kind:String)->void:
 if kind=="checkin":_open("lease");return
 if kind=="checkout":
  if clock_press and lab._looking_at(check_target,.29,2.1) and operations.checkout():
   if clock_led:clock_led.emission=Color("#6ee68c");clock_led.albedo_color=Color("#6aca80")
   _open("receipt")
  return
 if kind=="dismount":_dismount_machine();return
 if not operations.active():return
 match kind:
  "check_status":lab._set_notice("Смена уже идёт. Повторно платить не нужно.")
  "radar":pickup_ore=true;desk_radar.hide();lab._set_notice("Направьте радар на выработку и нажмите «Скан».")
  "sell":_sell()
  "phone":_open("order")
  "mount":_mount_machine()
  "refill":_refill()
  "fuel_take":
   if operations.take_can():lab.carry_mount.hide();lab._set_notice("Канистра взята. Поднесите к горловине копалки.");_sync_store()
   else:lab._set_notice("Нет свободной канистры.")
  "feed":
   if operations.feed():
    feed_portion.show()
    if is_instance_valid(feed_timer):feed_timer.kill()
    dog_link.feeding(feed_portion.global_position)
    _sync_store();lab._set_notice("Жучка идёт к миске.")
   else:lab._set_notice("Жучка сыта или банки закончились.")
  "knock":
   if Supply.open_door(operations.watch):_present_delivery();lab._set_notice("Курьер открывает сумку, посмотрите внутрь.")
  "receive":_open("bag")
 _refresh_buttons()

func scan()->void:
 if not operations.active() or not pickup_ore or not mode.is_empty():return
 var forward:Vector3=-lab.cam.global_basis.z
 var detected:Dictionary=lab.terrain.radar_scan(lab.cam.global_position-Vector3.UP*.74,forward)
 var words:="НЕТ ОТКЛИКА"
 if not detected.is_empty():
  words="%s %s\n≈%d м • ↓%d м"%[["←","↑","→"][int(detected.sector)+1],"▰".repeat(int(detected.bars)),int(detected.range),int(detected.depth)]
 if radar_text:radar_text.text=words
 if hand_radar:hand_radar.show()
 radar_until=float(operations.watch.seconds)+3.6
 lab._set_notice(words.replace("\n","  "))

func pop_ore(result:Dictionary)->void:
 operations.collect(result)
 if int(result.get("ore",0))<=0:return
 if loose_ore and not machine.engaged:
  loose_ore.show()
  var t:=create_tween();t.tween_interval(.37);t.tween_callback(loose_ore.hide)

func _sell()->void:
 if dropping_ore:return
 if operations.carried_ore<=0 or not ore_bin:
  lab._set_notice("Нет добытой руды, которую можно сдать.");return
 var lump:=sale_lump
 if not lump:return
 dropping_ore=true
 lump.rotation=Vector3.ZERO;lump.show()
 lump.global_position=lab.cam.to_global(Vector3(.26,-.37,-.42))
 lump.scale=Vector3.ONE*.37
 var goal:Vector3=ore_pile.global_position if is_instance_valid(ore_pile) else bin_target
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.tween_property(lump,"global_position",goal+Vector3.UP*.39,.27)
 t.tween_property(lump,"global_position",goal+Vector3.UP*.02,.20)
 t.parallel().tween_property(lump,"rotation:z",-.27,.20)
 t.tween_callback(_confirm_sale.bind(lump))

func _confirm_sale(lump:Node3D)->void:
 lump.hide();dropping_ore=false
 var pay:=operations.sell()
 if pay<=0:return
 lab._set_notice("Приёмка: +$%d за руду."%pay)
 if ore_pile:
  if not ore_pile.visible:ore_pile.scale=Vector3.ONE*.15
  ore_pile.show()
  var t:=create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
  t.tween_property(ore_pile,"scale",Vector3.ONE*clampf(.23+operations.sold_ore*.014,.23,1.0),.35)

func _mount_machine()->void:
 if not machine.actor or machine.engaged or lab.striking:return
 machine.engaged=true
 lab.carry_mount.hide();if_hide(hand_radar)
 lab.cam.reparent(machine.seat,false)
 lab.cam.position=Vector3(-.175,.105,.034)
 lab.yaw=.12;lab.pitch=-.34;lab.axis=Vector2.ZERO;lab._camera()
 lab._set_notice("Стик — гусеницы и поворот. Включите зажигание.")

func _dismount_machine()->void:
 if machine.arm_busy or not machine.engaged:return
 var ws:PhysicsDirectSpaceState3D=machine.actor.get_world_3d().direct_space_state
 var valid:=false
 var spot:=Vector3.ZERO
 for off:Vector3 in [Vector3(.95,.40,.20),Vector3(-.95,.40,.20),Vector3(0.,.4,1.22)]:
  var to:Vector3=machine.actor.to_global(off)
  var hit:=ws.intersect_ray(PhysicsRayQueryParameters3D.create(to,to+Vector3.DOWN*1.1,1))
  if hit.is_empty() or Vector3(hit.normal).y<.62:continue
  var probe_shape:=PhysicsShapeQueryParameters3D.new();var cap:=CapsuleShape3D.new()
  cap.radius=.24;cap.height=1.56;probe_shape.shape=cap
  probe_shape.transform.origin=hit.position+Vector3.UP*.83;probe_shape.collision_mask=1
  if not ws.intersect_shape(probe_shape,1).is_empty():continue
  spot=hit.position+Vector3.UP*.04;valid=true;break
 if not valid:lab._set_notice("Нет безопасной опоры рядом с гусеницей.");return
 machine.running=false;machine.engaged=false
 lab.body.global_position=spot;lab.body.velocity=Vector3.ZERO
 lab.cam.reparent(lab.body,false);lab.cam.position=Vector3.UP*lab.EYE
 lab.yaw=machine.course;lab.pitch=-.06;lab.axis=Vector2.ZERO;lab._camera()
 if lab.has_hand_tool():lab.carry_mount.show()

func _ignition()->void:
 if not operations.active() or not machine.engaged or machine.arm_busy:return
 if not machine.running and operations.tank<Machine.DIG_L:
  lab._set_notice("Бак пуст. Дизель заказывается в бытовке.");return
 machine.running=not machine.running

func _refill()->void:
 if pouring or not can_mount or not operations.carried_can:return
 if operations.tank>Shift.TANK_CAP-Shift.CAN_SIZE+.000001:
  lab._set_notice("В баке нет места для полной канистры.");return
 pouring=true;lab.axis=Vector2.ZERO
 can_mount.reparent(lab.space,true)
 var goal:Vector3=machine.inlet.global_position+Vector3(.08,.27,.12)
 var tween:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 tween.tween_property(can_mount,"global_position",goal,.48)
 tween.parallel().tween_property(can_mount,"rotation:z",-.98,.48)
 tween.tween_interval(.77)
 tween.tween_callback(func():
  if operations.refill():lab._set_notice("В баке +5 л дизеля.")
  can_mount.reparent(lab.cam,false);can_mount.position=Vector3(.32,-.47,-.63);can_mount.rotation=Vector3(0.,-.15,0.)
  pouring=false;_sync_store()
  if lab.has_hand_tool():lab.carry_mount.show())
