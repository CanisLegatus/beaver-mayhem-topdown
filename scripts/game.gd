extends Node2D
const Residences=preload("res://scripts/home/residence_atlas.gd")
var residence_id:=""
const Actor=preload("res://scripts/actor.gd")
const Balance=preload("res://scripts/balance.gd")
const Contact=preload("res://scripts/combat/contact.gd")
const CivilianVitals=preload("res://scripts/combat/civilian_vitals.gd")
const Projectile=preload("res://scripts/projectile.gd")
const Level=preload("res://scripts/world/world_runtime.gd")
const MetropolisStreetReveal=preload("res://scripts/world/metropolis_street_reveal.gd")
var metropolis_street_reveal:MetropolisStreetReveal
const Audio=preload("res://scripts/audio.gd")
const NPC=preload("res://scripts/systems/npc.gd")
const Interface=preload("res://scripts/systems/interface.gd")
const Atmosphere=preload("res://scripts/systems/atmosphere.gd")
const Finale=preload("res://scripts/systems/finale.gd")
const Trade=preload("res://scripts/systems/trade.gd")
const GraphicsSettings=preload("res://scripts/systems/graphics_settings.gd")
const WorldDisplay=preload("res://scripts/systems/world_display.gd")
const DeathPresentation=preload("res://scripts/systems/death_presentation.gd")
var death_presentation:DeathPresentation
const Portals=preload("res://scripts/interiors/portals.gd")
const DoorwayPursuit=preload("res://scripts/interiors/pursuit.gd")
var work_board=preload("res://scripts/jobs/board.gd").new()
var doorway_pursuit:=DoorwayPursuit.new()
var station_pursuit
var station_returns:Array=[]
var indoor_encounter:RefCounted
var indoor_encounter_art:Node2D
var indoor_room_shots:Node2D
var indoor_entrance:Dictionary={}

const TransitNetwork=preload("res://scripts/transit/network.gd")
var building_portals:=Portals.new()
var transit_network:=TransitNetwork.new()
var separated:Control
var separated_entry:=Vector2.ZERO
var separated_clock:=0.0
var separated_render_mode:=SubViewport.UPDATE_WHEN_VISIBLE
var separated_world_mode:=Node.PROCESS_MODE_INHERIT
var active_portal:Dictionary={}
var administration_open:=false
var administration_return_point:=Vector2.INF
var recovery_notice:=""
var transit_stop:Dictionary={}
var transit_choices:Array[Dictionary]=[]
var trip:Dictionary={}
# Arrival is a short reaction window for unprovoked wilderness AI, not damage immunity.
const FRONTIER_METRO_SETTLE:=1.15
var frontier_arrival_left:=0.0
var frontier_arrival_at:=Vector2.INF
var surface_bus:RefCounted
const PersonalCar=preload("res://scripts/transit/street_ride.gd")
var personal_car:PersonalCar
var street_traffic:Node2D
var external_action_age:=0.0
var external_action_position:=Vector2.INF
var external_building:Dictionary={}
var external_stop:Dictionary={}
var trade_from_building:=""

var graphics=GraphicsSettings.new()
var display:Node
var inventory=preload("res://scripts/systems/inventory.gd").new()
var immortal=false
var test_money=false
var sight_query=PhysicsRayQueryParameters2D.new()
var perf_timings
var low_quality=OS.has_feature("mobile")
var actor_view_frame=-1
var actor_view=Rect2()
var combatants=[]
var fields
var pursuit
var strategy
var equipment=preload("res://scripts/equipment/kit.gd").new()
var arc_shot:=false
var arc_aim:=Vector2.ZERO
var controls=preload("res://scripts/input_router.gd").new()
var assets=preload("res://scripts/systems/asset_bank.gd").new()
var mode="menu"
const FamilyLooks=preload("res://scripts/systems/family_looks.gd")
const CLASSIC_LOOK:=FamilyLooks.CLASSIC
const FAMILY_LOOK_COUNT:=FamilyLooks.COUNT
var player_look_id:int=CLASSIC_LOOK
var appearance_random:=RandomNumberGenerator.new()
var roulette:Control
var house_access=preload("res://scripts/interiors/house_access.gd").new()
var home_room:Control
var jigota_trial:Control
var go_room:Control
var chess_room:Control
var twenty_one_room:Control
var billiards_room:Control
var kitchen_room:Control
var kitchen_sim
var book_reader:Control
var book_library:Control
var book_library_return:="inventory"
var book_return:="playing"
var book_return_to_library:=false
var book_library_from_shelf:=false
var book_library_selected:=""
const ReadingCatalog=preload("res://scripts/books/catalog.gd")
const ActivityLoader=preload("res://scripts/systems/activity_loader.gd")
const LoadingOverlay=preload("res://scripts/systems/loading_overlay.gd")
const ExperimentLoader=preload("res://scripts/world/experiment_loader.gd")
var experiment_jobs=preload("res://scripts/world/background_jobs.gd").new()
var experiment_gate:ExperimentLoader
var experiment_screen:Control

var activity_veil:Control
var activity_return:="home"
var jigota_charge=preload("res://scripts/jigota/charge.gd").new()
var jigota_seed_rng:=RandomNumberGenerator.new()
var jigota_previous_maze:=""
var home_shop:Control
var home_state:RefCounted
var world_process_before_home:=Node.PROCESS_MODE_INHERIT
var render_before_home:=SubViewport.UPDATE_WHEN_VISIBLE
# The guard has its own fully opaque native 3D viewport. Keep the existing
# city scene and assets resident, but never render or step them behind the job.
var guard_outside_callbacks:Array=[]
var guard_world_owner:WeakRef
var guard_world_held:=false
var guard_world_ref:WeakRef
var guard_world_saved_process:=Node.PROCESS_MODE_INHERIT
var guard_world_saved_render:=SubViewport.UPDATE_WHEN_VISIBLE
var guard_world_saved_visible:=false
var guard_picture_saved_visible:=false
var pending_look_id:=0
var world_seed=1
var player
var level
var world:Node2D
var shots:Node2D
var camera:Camera2D
var drive_camera_scale:=1.0
const DRIVE_CAMERA_MIN_SCALE:=.49
# Absolute speed scale covers the fastest unlocked car, rather than a
# percentage of an individual engine. Slow parking/reverse stays close.
const DRIVE_CAMERA_SPEED_CEILING:=1145.0
var sound
var view
var atmosphere
var finale
var trump
var keeper
var merchant
var kills=0
var money=0
var damage_level=0
var rate_level=0
var rumor_known=false
var elapsed=0.0
var particles=[]
var coins=[]
var explosions=[]
var effects:Node2D
var aim_indicator:Node2D
var effects_drawn=false
var log_style:StyleBoxFlat
var puddle_style:StyleBoxFlat
var step_distance=0.0
var purchase_time=-10000
var restart_counter=0
var disposable_job_world:=false # Only isolated courier preview creates one.
var lab_front:=false # Test-only lobby before loading a world.
func _ready():
 load_builtin_dialogue()
 social_sources.setup(social_dialogue,{"metro.ticket.purchased":"event/e.metro_fare"})
 if not disposable_job_world and DisplayServer.get_name()!="headless":DisplayServer.window_set_title("Beaver Mayhem — Living World Intelligence")
 randomize()
 appearance_random.randomize()
 jigota_seed_rng.randomize()
 if not disposable_job_world and not preload("res://scripts/jobs/guard_lab_gate.gd").enabled():assets.warm()
 log_style=style(Color("9a633c"),4);puddle_style=style(Color(.14,.3,.32,.5),12)
 graphics.load_settings()
 display=WorldDisplay.new()
 add_child(display)
 display.setup(get_window(),graphics)
 sound=Audio.new()
 if disposable_job_world:sound.preferences_path=""
 display.viewport.add_child(sound)
 sound.attach_street(self)
 view=Interface.new();add_child(view);view.setup(self)
 get_viewport().size_changed.connect(update_camera_zoom)
 if disposable_job_world:show_screen("menu");return
 if preload("res://scripts/jobs/guard_lab_gate.gd").enabled():
  lab_front=true
  show_screen("menu")
  return
 _boot_campaign_routes()

func _boot_campaign_routes()->void:
 if lab_front:assets.warm()
 lab_front=false
 var seed_value=0
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--seed="):seed_value=int(arg.trim_prefix("--seed="))
 if fixed_world_requested():_boot_fixed_world()
 elif "--spacex-preview" in OS.get_cmdline_user_args():open_spacex_preview()
 elif "--beaver-preview" in OS.get_cmdline_user_args():open_frontier_preview("beaver")
 elif "--hamlet-preview" in OS.get_cmdline_user_args():open_frontier_preview("neutral")
 elif "--outcast-preview" in OS.get_cmdline_user_args():open_frontier_preview("outcast")
 elif "--district-preview" in OS.get_cmdline_user_args():open_district_preview()
 elif OS.has_feature("world_10x_experiment") or "--world10x-background-proof" in OS.get_cmdline_user_args():
  _boot_large_experiment(seed_value)
 elif "--world-10x-experiment" in OS.get_cmdline_user_args():
  start_level(seed_value,11)
  if mode=="playing":resume()
 elif "--large-district-test" in OS.get_cmdline_user_args():
  start_level(seed_value,10)
  if mode=="playing":resume()
 elif "--district-world-next" in OS.get_cmdline_user_args():
  start_level(seed_value,9)
  if mode=="playing":resume()
 elif "--district-world" in OS.get_cmdline_user_args():open_campaign_districts(seed_value)
 else:
  start_level(seed_value)
  show_screen("menu")
var experiment_ready:Dictionary={}
var experiment_seed:int
var experiment_version:=11
var experiment_frame_delay:=0

static func metropolis_requested()->bool:
 return "--north-coast-preview" in OS.get_cmdline_user_args() or OS.has_feature("world_30x_metropolis") or "--world-30x-metropolis" in OS.get_cmdline_user_args() or "--world-30x-metropolis-v1" in OS.get_cmdline_user_args() or "--world-30x-metropolis-v2" in OS.get_cmdline_user_args() or "--world-30x-metropolis-v3" in OS.get_cmdline_user_args() or "--inner-districts-v4" in OS.get_cmdline_user_args() or "--inner-districts-v5" in OS.get_cmdline_user_args() or "--inner-districts-v6" in OS.get_cmdline_user_args() or "--district-identity-v7" in OS.get_cmdline_user_args()

static func metropolis_expected_layout()->String:
 var overlay=preload("res://scripts/world/metropolis_overlay.gd")
 if "--world-30x-metropolis-v1" in OS.get_cmdline_user_args():return overlay.ID
 if "--world-30x-metropolis-v2" in OS.get_cmdline_user_args():return overlay.FRONTAGE_ID
 if "--world-30x-metropolis-v3" in OS.get_cmdline_user_args():return overlay.NEIGHBORHOOD_ID
 if "--district-identity-v7" in OS.get_cmdline_user_args():return overlay.DISTRICT_IDENTITY_ID
 if "--inner-districts-v6" in OS.get_cmdline_user_args():return overlay.INNER_REPLAN_ID
 if "--inner-districts-v5" in OS.get_cmdline_user_args():return overlay.INNER_THROUGH_STREETS_ID
 if "--inner-districts-v4" in OS.get_cmdline_user_args():return overlay.INNER_DISTRICTS_ID
 # The packaged Metropolis preset sets world_30x_metropolis; no preview flag required.
 return overlay.DISTRICT_IDENTITY_ID

static func fixed_world_requested()->bool:
 return metropolis_requested() or OS.has_feature("world_30x_experiment") or "--world-30x-experiment" in OS.get_cmdline_user_args() or "--world30-background-proof" in OS.get_cmdline_user_args()

func _boot_fixed_world()->void:
 mode="loading"
 experiment_version=12;experiment_seed=60
 experiment_gate=ExperimentLoader.new()
 # Threaded imported texture decoding completes under the existing
 # loading screen; the first world draw only takes resident resources.
 if metropolis_requested():
  assets.warm_metropolis_async()
  preload("res://scripts/visual/octant_art.gd").warm_surface_async()
 experiment_screen=begin_loading("Мегаполис · открываем атлас" if metropolis_requested() else "Мир ×30 · открываем атлас")
 experiment_jobs.submit("world",experiment_gate.prepare_fixed.bind(metropolis_requested(),metropolis_expected_layout()))

func _boot_large_experiment(seed_value:int)->void:
 mode="loading"
 experiment_seed=seed_value if seed_value!=0 else maxi(1,int(randi()&0x7fffffff))
 experiment_gate=ExperimentLoader.new()
 experiment_screen=begin_loading("Тестовый мир ×10 · строим карту")
 experiment_jobs.submit("world",experiment_gate.prepare.bind(experiment_seed))

func _advance_experiment_boot()->void:
 if experiment_gate!=null:
  if not experiment_jobs.ready("world"):return
  experiment_ready=experiment_jobs.take("world")
  experiment_gate=null
  if experiment_ready.is_empty():
   end_loading(experiment_screen);experiment_screen=null
   get_tree().quit()
   return
  if experiment_ready.has("error"):
   experiment_screen.set_detail("Ошибка карты ×30 · "+str(experiment_ready.error))
   push_error("WORLD30_LOAD_FAILED "+str(experiment_ready.error))
   experiment_screen=null # Keep failure overlay alive, do not retry/generate.
   set_process(false);set_process_input(false)
   experiment_ready={}
   if DisplayServer.get_name()=="headless":get_tree().quit(5)
   return
  experiment_screen.set_detail("Карта готова · запускаем игру")
  experiment_frame_delay=2
  return
 if experiment_frame_delay>0:
  experiment_frame_delay-=1
  return
 if not assets.poll_metropolis_textures():return
 if not preload("res://scripts/visual/octant_art.gd").poll_surface_warm():return
 var prepared:=experiment_ready
 experiment_ready={}
 start_level(experiment_seed,experiment_version,false,{},prepared)
 end_loading(experiment_screen);experiment_screen=null
 if not is_instance_valid(strategy):
  push_error("Новый мир не прошёл проверку загрузки.")
  get_tree().quit(1)
 elif "--world10x-background-proof" in OS.get_cmdline_user_args() or "--world30-background-proof" in OS.get_cmdline_user_args():resume()
 else:show_screen("menu")

func _exit_tree()->void:
 if experiment_gate!=null:experiment_gate.cancel()
 experiment_jobs.drain()
 experiment_gate=null
 experiment_ready={}
 experiment_screen=null
 if is_instance_valid(work_board) and not work_board.is_inside_tree():work_board.free()

func style(color:Color,radius:int)->StyleBoxFlat:
 var s=StyleBoxFlat.new();s.bg_color=color;s.set_corner_radius_all(radius);return s
func open_campaign_districts(seed_value=0):
 start_level(seed_value,8)
 if mode=="playing":resume()
func open_district_preview():
 start_level(42,6,true)
 if mode=="playing":resume()
func open_spacex_preview():
 start_level(42,6,"spacex")
 if mode=="playing":resume()
func open_frontier_preview(theme:String):
 start_level(42,6,theme)
 if mode=="playing":resume()
static func campaign_generation(args:PackedStringArray,world_edition:bool)->int:
 if metropolis_requested() or "--world-30x-metropolis" in args or "--world-30x-metropolis-v1" in args or OS.has_feature("world_30x_experiment") or "--world-30x-experiment" in args or "--world30-background-proof" in args:return 12
 if "--world-10x-experiment" in args or OS.has_feature("world_10x_experiment"):return 11
 if "--legacy-world" in args:return 1
 if "--large-district-test" in args:return 10
 if "--district-world-next" in args:return 9
 if "--district-world" in args:return 8
 # The existing exported World Edition enters the new campaign. Explicit
 # old saves and development-preview routes still choose their own version.
 return 10 if world_edition else 6
var social_dialogue=preload("res://scripts/social_dialogue/district_memory.gd").new()
var social_field=preload("res://scripts/social_dialogue/field_topics.gd").new()
var optional_social_quiz=preload("res://scripts/social_dialogue/optional_quiz.gd").new()
const SocialPlaces=preload("res://scripts/social_dialogue/placements.gd")
var social_cast
var social_personas:Dictionary={}
func load_builtin_dialogue()->void:
 var doc:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/corpus.json"))
 if not doc is Dictionary or not install_social_corpus(doc):
  push_error("Could not mount the offline dialogue catalog")
  return
 if not social_dialogue.install_stories(JSON.parse_string(FileAccess.get_file_as_string("res://assets/dialogue/district_stories.json"))):
  push_error("Invalid district stories; ordinary conversations remain available")
func install_social_corpus(data:Dictionary)->bool:
 if not optional_social_quiz.install(data.get("books",[])) or not social_dialogue.install(data):
  social_personas.clear();return false
 social_personas.clear()
 for speaker in data.get("speakers",[]):social_personas[speaker.id]=speaker
 return true
var social_sources=preload("res://scripts/social_dialogue/source_bridge.gd").new()
func social_metro_fare_paid()->void:
 social_sources.confirmed_game_event("metro.ticket.purchased")

func start_level(seed_value=0,generation=0,pilot=false,saved_home:Dictionary={},prepared:Dictionary={}):
 house_access.reset(self)
 if has_meta(&"metro_observed_service"):remove_meta(&"metro_observed_service")
 social_field.close();social_dialogue.restore({});social_sources.leave_reader();social_cast=null
 if administration_open or mode in ["building","station","transit"]:_close_separate(false)
 administration_open=false;administration_return_point=Vector2.INF;recovery_notice=""
 active_portal={};transit_stop={};trip={};external_action_age=0.0;external_action_position=Vector2.INF
 external_building={};external_stop={};street_traffic=null
 if generation==0: generation=campaign_generation(OS.get_cmdline_user_args(),OS.has_feature("district_world_preview"))
 if generation==12:
  seed_value=60
  if prepared.is_empty():
   prepared=ExperimentLoader.new().prepare_fixed(metropolis_requested(),metropolis_expected_layout())
   if not prepared.has("model"):
    mode="loading";begin_loading("Ошибка карты ×30 · "+str(prepared.get("error","нет атласа")));return
 if is_instance_valid(activity_veil):_cancel_activity_load(false)
 if is_instance_valid(book_library):_remove_book_library()
 if is_instance_valid(book_reader):_remove_book_reader()
 if is_instance_valid(jigota_trial):_return_from_jigota(false)
 if is_instance_valid(go_room):_return_from_go()
 if is_instance_valid(chess_room):_return_from_chess()
 if is_instance_valid(twenty_one_room):_return_from_twenty_one()
 if is_instance_valid(home_room):_close_home()
 mode="loading";controls.reset();equipment.restore({});arc_shot=false;arc_aim=Vector2.ZERO
 jigota_charge.refill()
 var state_script=load("res://scripts/home/state.gd")
 kitchen_sim=null
 var saved_kitchen:Variant=saved_home.get("kitchen",{})
 if saved_kitchen is Dictionary and not saved_kitchen.is_empty():
  kitchen_sim=preload("res://scripts/kitchen/simulation.gd").new()
  kitchen_sim.restore_save(saved_kitchen)
 home_state=state_script.new()
 var room_snapshot:Variant=saved_home.get("interior",{})
 residence_id=str(saved_home.get("residence_id",""))
 if generation!=12 or not prepared.has("model") or not Residences.available(prepared.model) or not Residences.SITES.has(residence_id):residence_id=""
 if room_snapshot is Dictionary and not room_snapshot.is_empty():home_state.restore(room_snapshot)
 elif not residence_id.is_empty():Residences.furnish(home_state,residence_id)
 var prior_plot:Variant=saved_home.get("site",{})
 inventory=preload("res://scripts/systems/inventory.gd").new();inventory.setup(self)
 if world:display.viewport.remove_child(world);world.queue_free()
 personal_car=null;drive_camera_scale=1.0
 pursuit=null;strategy=null
 combatants.clear()
 step_distance=0.0
 particles.clear();coins.clear();explosions.clear();kills=0;money=1000000 if test_money else 0;damage_level=0;rate_level=0;rumor_known=false;elapsed=0;purchase_time=-10000
 restart_counter+=1
 var old_seed=world_seed
 world_seed=seed_value if seed_value!=0 else int(randi()&0x7fffffff)
 if seed_value==0 and world_seed==old_seed:world_seed+=1
 world=Node2D.new();world.name="World";display.viewport.add_child(world)
 shots=Node2D.new();world.add_child(shots)
 fields=preload("res://scripts/combat/fields.gd").new();fields.setup(self);world.add_child(fields)
 proximity_frame=-1;actor_view_frame=-1;combat_cells.clear();shot_cells.clear()
 level=Level.new();world.add_child(level);level.setup(self,world_seed,generation,pilot,prior_plot if prior_plot is Dictionary else {},prepared)
 var pack=level.model.world_pack
 metropolis_street_reveal=MetropolisStreetReveal.new() if pack!=null and preload("res://scripts/world/metropolis_overlay.gd").has_frontage(pack.layout_id) else null
 var case_errors=[] if generation==12 else level.model.investigation.validate() # Canonical case connectivity is checked by offline bake.
 if not case_errors.is_empty():
  view.notice("World validation failed: "+str(case_errors));return
 pursuit=preload("res://scripts/combat/pursuit.gd").new();world.add_child(pursuit);pursuit.setup(self)
 var case_events=preload("res://scripts/investigation/events.gd").new();world.add_child(case_events);case_events.setup(self)
 level.register_population()
 player=Actor.new();player.setup(self,"player",level.model.district_preview.get("spawn",level.model.spawn));world.add_child(player);player.aim=Vector2.UP
 camera=Camera2D.new();camera.position_smoothing_enabled=true;camera.position_smoothing_speed=8;camera.limit_left=0;camera.limit_right=level.model.world_size();camera.limit_top=level.model.north_row()*800;camera.limit_bottom=level.model.world_size();player.add_child(camera);update_camera_zoom()
 atmosphere=Atmosphere.new();world.add_child(atmosphere);atmosphere.setup(self)
 trump=NPC.new();trump.setup(self,"trump",level.model.trump.position);world.add_child(trump)
 keeper=NPC.new();keeper.setup(self,"keeper",level.model.tavern.position);world.add_child(keeper);keeper.hide();merchant=keeper
 finale=Finale.new();world.add_child(finale);finale.set_process(false)
 strategy=preload("res://scripts/strategy/runtime.gd").new();world.add_child(strategy);strategy.setup(self)
 building_portals.setup(level.model)
 preload("res://scripts/jobs/guard_post.gd").install(self)
 if not work_board.is_inside_tree():add_child(work_board);work_board.setup(self)
 work_board.reset_state()
 work_board.prepare_worksites()
 transit_network=TransitNetwork.new()
 if generation==12:transit_network.restore_static(level.model,level.model.baked_transit)
 else:transit_network.setup(level.model)
 surface_bus=preload("res://scripts/transit/bus_service.gd").new()
 surface_bus.setup(self)
 var signs:=preload("res://scripts/transit/signs.gd").new();world.add_child(signs);signs.setup(self)
 var storefront:=preload("res://scripts/interiors/storefront_sign.gd").new()
 world.add_child(storefront);storefront.setup(self)
 var festival=preload("res://scripts/world/square_festival.gd").new()
 if festival.setup(self):world.add_child(festival)
 else:festival.free()
 var traffic_script:=load("res://scripts/transit/street_traffic.gd") as GDScript if ResourceLoader.exists("res://scripts/transit/street_traffic.gd") else null
 if traffic_script!=null and traffic_script.can_instantiate():
  street_traffic=traffic_script.new();world.add_child(street_traffic);street_traffic.setup(self)
 if not level.model.district_preview.is_empty():
  var welcome:String=level.model.district_preview.get("theme","redneck")
  strategy.state.reputation[welcome]=85 # Inspect the test site without a border fight.
  strategy.state.time=90.0
  if welcome=="outcast":
   # Explicitly preview the aftermath of a won frontier assault, not an
   # independent Outcast province in the generation of a real campaign.
   var state=strategy.state
   var pilot_zone=level.model.district_preview.zone
   state.change_owner(pilot_zone,"outcast",true)
   var preview_chunk=level.loaded.get(level.model.district_preview.cell)
   if preview_chunk:
    preview_chunk.queue_redraw()
    for b in preview_chunk.buildings:
     b.roof.queue_redraw()
     b.queue_redraw()
  if welcome in ["beaver","neutral","outcast"]:
   preload("res://scripts/world/district_frontier_preview.gd").settle(self)
 bind_keeper()
 effects=Node2D.new();effects.z_index=3900;world.add_child(effects);effects.draw.connect(draw_effects)
 effects_drawn=false
 aim_indicator=Node2D.new();effects.add_child(aim_indicator);aim_indicator.draw.connect(draw_aim_indicator)
 if is_metropolis_residence():
  personal_car=PersonalCar.new();world.add_child(personal_car);personal_car.setup(self,saved_home.get("owned_car",{}))
 sync_street_headlights()
 if SocialPlaces.supported(self):
  social_cast=preload("res://scripts/social_dialogue/street_cast.gd").new()
  world.add_child(social_cast);social_cast.setup(self)
 mode="playing";update_hud()

func sync_street_headlights()->void:
 if not is_instance_valid(world) or world.is_queued_for_deletion():return
 var existing:=world.get_node_or_null("StreetHeadlights")
 if low_quality and not graphics.street_headlights_low:
  if existing!=null:
   world.remove_child(existing)
   existing.queue_free()
  return
 if existing==null:
  var source:=load("res://scripts/transit/street_headlights.gd") as GDScript
  if source==null:return
  var renderer=source.new()
  world.add_child(renderer);renderer.setup(self)

func set_street_headlights_low(index:int)->Error:
 if index<0 or index>1:return ERR_INVALID_PARAMETER
 var previous:bool=graphics.street_headlights_low
 graphics.street_headlights_low=index==1
 var result=graphics.save_settings()
 if result!=OK:graphics.street_headlights_low=previous
 else:sync_street_headlights()
 return result

func camera_zoom()->float:
 var viewport_size=get_viewport_rect().size
 # Leave a margin inside the 800-unit neighboring chunks for streaming and camera smoothing.
 var longest_side=maxf(viewport_size.x,viewport_size.y)
 var current_zoom:float=GraphicsSettings.CAMERA_ZOOMS[0]
 return maxf(current_zoom,longest_side/1400.0)*GraphicsSettings.CAMERA_ZOOMS[graphics.camera_index]/current_zoom
# Indoor plans are authored on a smaller grid, but one world unit must
# cover the same screen distance as outdoors at every camera setting.
func indoor_camera_scale(surface:CanvasItem,world_per_unit:float)->float:
 return camera_zoom()*world_per_unit/maxf(.01,surface.get_global_transform_with_canvas().get_scale().x)

func player_walk_speed()->float:
 var speed:float=Balance.PLAYER_SPEED*(inventory.BOOST_MULTIPLIER if inventory.boost>0 else 1.0)
 if jigota_charge.exhausted():speed*=jigota_charge.SPENT_SPEED
 if is_instance_valid(player):
  if player.slow_time>0:speed*=.6
  if player.recoil>.5:speed*=.55
 return speed

func update_camera_zoom():
 if is_instance_valid(camera):
  camera.zoom=Vector2.ONE*camera_zoom()*drive_camera_scale
  camera.force_update_scroll()
 actor_view_frame=-1

# The zoom budget is independent of driving physics and of the indoor HUD.
func drive_camera_target()->float:
 if mode!="playing" or not driving_personal_car():return 1.0
 var speed_ratio:=clampf(absf(personal_car.speed)/DRIVE_CAMERA_SPEED_CEILING,0.,1.)
 return lerpf(1.0,DRIVE_CAMERA_MIN_SCALE,pow(smoothstep(.045,1.0,speed_ratio),.75))

func _step_drive_camera(dt:float)->void:
 if not is_instance_valid(camera) or mode!="playing":return
 var desired:=drive_camera_target()
 var rate:=3.4 if desired<drive_camera_scale else 4.5
 var next:=lerpf(drive_camera_scale,desired,1.-exp(-rate*dt))
 if absf(next-desired)<.001:next=desired
 # Let the asynchronous streamer publish the new view before widening it.
 # Keep the existing zoom during short streaming delays rather than exposing
 # unbuilt roadside geometry; a wider view is not required for normal walking.
 if next<drive_camera_scale and is_instance_valid(level):
  var half:=get_viewport_rect().size/(2.*camera_zoom()*next)
  var rect:=Rect2(camera.get_screen_center_position()-half,half*2.)
  if not level.camera_rect_ready(rect):return
 if absf(next-drive_camera_scale)<.00001:return
 drive_camera_scale=next
 update_camera_zoom()

# Preload only chunks that the moving camera can actually reveal, rather
# than making the entire world use a larger streaming radius.
func drive_camera_stream_rect()->Rect2:
 if mode!="playing":return Rect2()
 if not driving_personal_car() and drive_camera_scale>=.999:return Rect2()
 if not is_instance_valid(camera) or not is_instance_valid(player):return Rect2()
 var scale:=minf(drive_camera_scale,drive_camera_target())
 var half:=get_viewport_rect().size/(2.*camera_zoom()*scale)
 var center:=camera.get_screen_center_position()
 # A teleport/respawn must never stream a rectangle between distant cities.
 if center.distance_squared_to(player.position)>320.*320.:center=player.position
 var horizon_speed:=personal_car.top_speed()*1.25 if is_instance_valid(personal_car) else PersonalCar.HANDLING_REFERENCE_SPEED
 var future:Vector2=player.position+player.velocity.limit_length(horizon_speed)*.40
 return Rect2(center-half,half*2.).merge(Rect2(future-half,half*2.)).grow(90.)

func set_render_resolution(resolution:String)->Error:
 if resolution not in GraphicsSettings.RESOLUTIONS:return ERR_INVALID_PARAMETER
 graphics.resolution=resolution
 display.resize()
 return graphics.save_settings()

func set_camera_preset(index:int)->Error:
 if index<0 or index>=GraphicsSettings.CAMERA_ZOOMS.size():return ERR_INVALID_PARAMETER
 graphics.camera_index=index
 update_camera_zoom()
 return graphics.save_settings()

func physics_space()->PhysicsDirectSpaceState2D:
 return display.viewport.world_2d.direct_space_state
func view_world_half()->Vector2:
 return get_viewport_rect().size/(camera_zoom()*drive_camera_scale*2)
func allows_visible_ranged_attack(actor,target)->bool:
 if mode!="playing" or target!=player or player.dead or player.status.blind>0 or actor.status.blind>0:return false
 if actor.kind not in ["beaver","lumberjack","engineer","outcast_leader","elder","raskolnikov"]:return false
 var view=get_viewport_rect()
 var canvas=world.get_canvas_transform()
 var center=canvas*actor.global_position
 var radius=actor.hurt_radius*canvas.get_scale().abs()
 return view.intersects(Rect2(center-radius,radius*2))

func visible_actor(point:Vector2)->bool:
 var frame=Engine.get_physics_frames()
 if actor_view_frame!=frame:
  actor_view_frame=frame
  var half=view_world_half()+Vector2.ONE*180.0
  actor_view=Rect2(camera.get_screen_center_position()-half,half*2)
 return actor_view.has_point(point)

func create_enemy(kind:String,pos:Vector2):
 var enemy=Actor.new();enemy.setup(self,kind,pos);world.add_child(enemy);combatants.append(enemy)
 if is_instance_valid(pursuit):pursuit.track_near_miss_actor(enemy)
 return enemy
func _home_world_isolated()->bool:
 return is_instance_valid(home_room) and home_room.is_inside_tree() and is_instance_valid(world) and world.process_mode==Node.PROCESS_MODE_DISABLED

func simulating()->bool:return not is_instance_valid(preserved_panel) and not administration_open and not _home_world_isolated() and mode in ["playing","map","strategy"]
func is_metropolis_residence()->bool:
 return is_instance_valid(level) and Residences.available(level.model)

func driving_personal_car()->bool:
 return is_instance_valid(personal_car) and personal_car.driving

func move_input()->Vector2:
 if driving_personal_car():return Vector2.ZERO
 if mode!="playing" and not uses_shared_hud():return Vector2.ZERO
 var key=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
  float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
 return controls.movement if controls.left_id>=0 else key.limit_length()
func aim_input()->Vector2:
 if arc_aim.length_squared()>.01:return arc_aim
 if uses_indoor_hud():
  if controls.right_id>=0:return controls.aiming
  if controls.mouse_active:return _indoor_aim_at(controls.mouse_position)
  return player.aim
 if mode!="playing":return player.aim
 if controls.right_id>=0:return controls.aiming
 if controls.mouse_active:return world.get_canvas_transform().affine_inverse()*controls.mouse_position-player.global_position
 return player.aim
var debug_hitboxes=false
func request_dodge():
 var shared:=shared_3d_field_room()
 if is_instance_valid(shared):
  if shared.has_method("field_dodge"):shared.field_dodge()
  return
 if (mode!="playing" and not uses_indoor_hud()) or player.dead or inventory.reviving>0 or jigota_charge.exhausted():return
 if player.locomotion.dodge(move_input()):sound.play_sfx("dodge")

func firing(consume:=false)->bool:
 if not equipment.combat or not (mode=="playing" or uses_indoor_hud()):return false
 var arc_held:bool=is_instance_valid(view) and is_instance_valid(view.hud) and is_instance_valid(view.hud.arc) and view.hud.arc.classic_trigger(consume)
 var active:=bool(arc_shot or arc_held or controls.mouse_down or controls.mouse_press_pending)
 if consume:
  arc_shot=false
  controls.mouse_press_pending=false
 return active

func change_kit(slot:String)->void:
 _cancel_hud_gestures()
 controls.right_id=-1;controls.aiming=Vector2.ZERO;controls.mouse_down=false;controls.mouse_press_pending=false
 if slot=="mode":equipment.combat=not equipment.combat;equipment.revision+=1
 elif slot=="classic":equipment.select_classic()
 else:equipment.cycle(slot)
 if is_instance_valid(player):player._sync_kit();player.queue_redraw()
 if is_instance_valid(view) and is_instance_valid(view.hud) and is_instance_valid(view.hud.arc):view.hud.arc.update_layout()

func _notification(what):
 if mode=="house_access" and what in [NOTIFICATION_WM_GO_BACK_REQUEST,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
  house_access.cancel(self);return
 if is_instance_valid(view) and is_instance_valid(view.courier_sandbox):
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:view._close_courier_lab.call_deferred()
  return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and social_field!=null and social_field.opened():social_field.close();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and experiment_gate!=null:
  experiment_gate.cancel()
  if is_instance_valid(experiment_screen):experiment_screen.set_detail("Отменяем построение мира")
  return
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_WM_GO_BACK_REQUEST]:
  _cancel_hud_gestures()
  controls.reset()
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="sound_credits" and is_instance_valid(view):view.close_credits();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="notice" and is_instance_valid(view):view.close_notice();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode in ["inventory","strategy","journal","greet","trade","dialogue","paused"] and is_instance_valid(view):
  resume();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="map" and is_instance_valid(view):
  resume();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="jobs":
  if is_instance_valid(view.guard_lab):view.guard_lab.back.call_deferred()
  else:work_board.back.call_deferred()
  return
 if administration_open and what==NOTIFICATION_WM_GO_BACK_REQUEST:
  resume();return
 if mode in ["building","station","transit"]:
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:_cancel_separate_by_input()
  elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED] and is_instance_valid(separated):
   var focused:bool=what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]
   if separated.has_method("set_focused"):separated.set_focused(focused)
   elif not focused and separated.has_method("clear_controls"):separated.clear_controls()
  return
 if mode=="activity_loading":
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:_cancel_activity_load()
  return
 if mode=="book_library":
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:_close_book_library()
  return
 if mode=="reading":
  if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(book_reader):book_reader.close_reader()
  return
 if mode=="billiards":
  if is_instance_valid(billiards_room):
   if what==NOTIFICATION_WM_GO_BACK_REQUEST:billiards_room.cancel()
   elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:billiards_room.set_focused(false)
   elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:billiards_room.set_focused(true)
  return
 if mode=="kitchen":
  if is_instance_valid(kitchen_room):
   if what==NOTIFICATION_WM_GO_BACK_REQUEST:kitchen_room.cancel()
   elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:kitchen_room.set_focused(false)
   elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:kitchen_room.set_focused(true)
  return
 if mode=="go":
  if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(go_room):go_room.cancel()
  return
 if mode=="twenty_one" and is_instance_valid(twenty_one_room):
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:twenty_one_room.cancel()
  return
 if mode=="chess" and is_instance_valid(chess_room):
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:chess_room.cancel()
  elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:chess_room.set_focused(false)
  elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:chess_room.set_focused(true)
  return
 if mode=="jigota":
  if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(jigota_trial):jigota_trial.cancel()
  return
 if mode=="home":
  if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(home_room):home_room.clear_controls()
  if what==NOTIFICATION_WM_GO_BACK_REQUEST:home_back()
  return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and mode=="residence":
  close_residence_picker.call_deferred();return
 if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(view):
  if mode=="return_to_title":show_screen("paused");return
  if mode=="family_roulette":close_family_roulette()
  elif mode=="graphics":view.close_graphics()
  elif mode=="menu_audio":show_screen(view.front_audio_return)
  elif mode.begins_with("menu_"):show_screen("menu")
  elif mode=="job_test_options":show_screen("test_options")
  elif mode=="test_options" and view.test_return.begins_with("menu"):show_screen(view.test_return)
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_GO_BACK_REQUEST] and mode=="playing" and is_instance_valid(view):show_screen("paused")
func _cancel_hud_gestures()->void:
 arc_shot=false;arc_aim=Vector2.ZERO
 if is_instance_valid(view) and is_instance_valid(view.hud) and is_instance_valid(view.hud.arc):view.hud.arc.cancel()
 if is_instance_valid(view) and is_instance_valid(view.hud):view.hud.cancel_gestures()

func _input(event):
 if mode=="house_access":
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:house_access.cancel(self)
   elif event.keycode in [KEY_SPACE,KEY_ENTER] and is_instance_valid(house_access.panel):house_access.panel.commit()
   get_viewport().set_input_as_handled()
  return
 if social_field.opened():
  if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:social_field.close();get_viewport().set_input_as_handled()
  return
 if (event is InputEventScreenTouch or event is InputEventMouseButton) and social_field.block_game_pos(event.position):return
 if death_presentation_active():
  get_viewport().set_input_as_handled();return
 if experiment_gate!=null:
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   experiment_gate.cancel()
   if is_instance_valid(experiment_screen):experiment_screen.set_detail("Отменяем построение мира")
  get_viewport().set_input_as_handled()
  return
 controls.release(event)
 if not driving_personal_car() and is_instance_valid(view) and is_instance_valid(view.hud) and view.hud.is_visible_in_tree() and is_instance_valid(view.hud.arc) and (mode=="playing" or uses_shared_hud()):
  if view.hud.arc.route(event):get_viewport().set_input_as_handled();return
 if is_instance_valid(personal_car) and personal_car.consume(event):
  get_viewport().set_input_as_handled();return
 if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_G,KEY_E]:
  _cancel_hud_gestures()
 if event is InputEventScreenTouch:
  if is_instance_valid(view) and is_instance_valid(view.hud) and view.hud.guard_touch(event):
   get_viewport().set_input_as_handled();return

 if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and is_instance_valid(view) and is_instance_valid(view.hud) and view.hud.handle_context_mouse(event):
  get_viewport().set_input_as_handled();return
 if mode=="jobs":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   if is_instance_valid(view.guard_lab):view.guard_lab.back()
   else:work_board.back()
   get_viewport().set_input_as_handled()
  return
 if view and view.hud and view.hud.visible and event is InputEventScreenTouch and view.hud.handle_touch(event):
  get_viewport().set_input_as_handled();return
 if is_instance_valid(shared_3d_field_room()) and (event is InputEventScreenTouch or event is InputEventScreenDrag):
  if (event is InputEventScreenTouch and event.pressed and event.position.x<get_viewport_rect().size.x*.45 and not view.blocks_gameplay(event.position)) or (event is InputEventScreenDrag and event.index==controls.left_id):
   controls.feed(event)
   if event.index==controls.left_id:get_viewport().set_input_as_handled();return
 if uses_indoor_hud() and event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_SPACE:request_dodge()
  elif event.keycode==KEY_1:inventory.use("heal")
  elif event.keycode==KEY_2:inventory.use("speed")
 if uses_indoor_hud() and event.device!=InputEvent.DEVICE_ID_EMULATION:
  if event is InputEventMouseMotion:
   controls.feed(event)
  elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not view.blocks_gameplay(event.position):
   var room:=indoor_field_room()
   # Book carry/save buttons belong to the family room rather than FieldHUD.
   var on_room_button:=false
   for node in room.get_children():
    if node is BaseButton and node.is_visible_in_tree() and not node.disabled and node.get_global_rect().has_point(event.position):
     on_room_button=true;break
   if not on_room_button:
    controls.feed(event);get_viewport().set_input_as_handled();return
 if uses_indoor_hud() and (event is InputEventScreenTouch or event is InputEventScreenDrag):
  # The field HUD owns touches on its buttons; the same left thumb stick
  # handles walking in interiors; the right stick controls aim and fire.
  if (event is InputEventScreenTouch and event.pressed and not view.blocks_gameplay(event.position)) or (event is InputEventScreenDrag and event.index in [controls.left_id,controls.right_id]):
   controls.feed(event)
   if event.index in [controls.left_id,controls.right_id]:
    get_viewport().set_input_as_handled();return
 if mode in ["building","station","transit"]:
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_ESCAPE:
    _cancel_separate_by_input();get_viewport().set_input_as_handled()
   elif event.keycode==KEY_E and mode=="building" and is_instance_valid(separated) and separated.has_method("interact"):
    separated.interact();get_viewport().set_input_as_handled()
   elif event.keycode==KEY_G and mode=="building" and is_instance_valid(separated) and separated.has_method("person_nearby"):
    # The secondary pinned target remains available when E operates the
    # counter, door or public service. Never replace those stock priorities.
    var target:Dictionary=separated.person_nearby()
    if not target.is_empty() and separated.can_talk_to(target.resident):
     _building_conversation(target.resident);get_viewport().set_input_as_handled()
  return
 if mode=="activity_loading":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   _cancel_activity_load();get_viewport().set_input_as_handled()
  return
 if mode=="book_library":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   _close_book_library();get_viewport().set_input_as_handled()
  return
 if mode=="reading":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and is_instance_valid(book_reader):
   book_reader.close_reader();get_viewport().set_input_as_handled()
  return
 if mode=="billiards":
  if is_instance_valid(billiards_room) and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   billiards_room.cancel();get_viewport().set_input_as_handled()
  return
 if mode=="kitchen":
  if is_instance_valid(kitchen_room) and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   kitchen_room.cancel();get_viewport().set_input_as_handled()
  return
 if mode=="go":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and is_instance_valid(go_room):
   go_room.cancel()
   get_viewport().set_input_as_handled()
  return
 if mode=="twenty_one" and is_instance_valid(twenty_one_room):
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   twenty_one_room.cancel();get_viewport().set_input_as_handled()
  return
 if mode=="chess":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   chess_room.cancel()
   get_viewport().set_input_as_handled()
  return
 if mode=="jigota":
  if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
   jigota_trial.cancel()
   get_viewport().set_input_as_handled()
  return
 if mode=="home":
  if event is InputEventKey and event.pressed and not event.echo:
   if event.keycode==KEY_F9 and not residence_id.is_empty():
    get_viewport().set_input_as_handled();load_game();return
   if event.keycode==KEY_ESCAPE:
    home_back();get_viewport().set_input_as_handled()
   elif event.keycode==KEY_F5:
    save_home();get_viewport().set_input_as_handled()
  return
 if event is InputEventKey and event.pressed and not event.echo:
  if event.keycode==KEY_ESCAPE:
   if mode=="sound_credits":view.close_credits();get_viewport().set_input_as_handled();return
   if mode=="notice":view.close_notice();get_viewport().set_input_as_handled();return
   if mode=="return_to_title":show_screen("paused");get_viewport().set_input_as_handled();return
   if mode=="family_roulette":
    close_family_roulette()
    get_viewport().set_input_as_handled()
    return
   elif mode=="graphics":view.close_graphics()
   elif mode=="menu_audio":show_screen(view.front_audio_return)
   elif mode.begins_with("menu_"):show_screen("menu")
   elif mode=="job_test_options":show_screen("test_options")
   elif mode=="test_options" and view.test_return.begins_with("menu"):show_screen(view.test_return)
   elif mode=="playing":show_screen("paused")
   elif mode in ["paused","map","trade","greet","journal","dialogue","notice","strategy","inventory","test_options"]:resume()
  if event.keycode==KEY_R and mode in ["dead","victory"]:restart()
  if event.physical_keycode==KEY_SPACE or event.keycode==KEY_SPACE:request_dodge()
  if event.keycode==KEY_F3:debug_hitboxes=not debug_hitboxes
  if event.keycode==KEY_E and mode=="playing":interact()
  if event.keycode==KEY_G and mode=="playing":enter_building()
  if event.keycode==KEY_T and mode=="playing":open_transit()
  if event.keycode==KEY_1 and mode=="playing":inventory.use("heal")
  if event.keycode==KEY_2 and mode=="playing":inventory.use("speed")
  if event.keycode==KEY_I and mode=="playing":view.inventory_panel()
  if event.keycode==KEY_J and mode=="playing":view.journal()
  if event.keycode==KEY_F and mode=="playing":view.strategy_menu()
  if event.keycode==KEY_F5 and mode=="playing":save_game()
  if event.keycode==KEY_F9 and mode in ["playing","paused","menu"]:load_game()
  if event.keycode==KEY_M and mode in ["playing","map"]:view.toggle_map()
 # Route gameplay pointer events before GUI propagation can swallow them.
 # HUD presses remain owned by buttons; releases above always clear held input.
 if mode!="playing":return
 if event is InputEventScreenTouch and event.pressed and not event.canceled and view.hud.dodge_at(event.position):
  request_dodge()
  get_viewport().set_input_as_handled()
  return
 if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed and view.blocks_gameplay(event.position):return
 controls.feed(event)
func _advance_home_macro()->void:
 var state=strategy.state
 # A finite locality is the aggregate-strategy mode. INF instead means
 # unrestricted simulation. Move the query wholly out of the playable map
 # for this slice while retaining exact outdoor scene and rendering state.
 var locality:Vector2=state.local_simulation_center
 var radius:float=state.local_simulation_radius
 var zones:Dictionary=state.local_simulation_zones
 var outside:Vector2=state.security.player_position
 const OFF_MAP:=Vector2(-1000000.0,-1000000.0)
 state.local_simulation_center=OFF_MAP;state.local_simulation_radius=0.0;state.local_simulation_zones={}
 state.security.player_position=OFF_MAP
 # Only global queues here; never pump local movement or ambient traffic.
 var deadline:=Time.get_ticks_usec()+800
 state.logistics.pump_supply(state,true,deadline)
 state.advance(separated_clock,true)
 if Time.get_ticks_usec()<deadline:state.pump_reserve_routes(deadline)
 if Time.get_ticks_usec()<deadline:state.fleet.pump_reroutes(deadline)
 state.local_simulation_center=locality;state.local_simulation_radius=radius;state.local_simulation_zones=zones
 state.security.player_position=outside
 separated_clock=0.0

# Called synchronously by the public shift screen before building the 3D
# booth, so even warm-up does not compete with the city viewport.
func begin_guard_world_isolation(owner:Node)->void:
 if not is_instance_valid(owner) or mode!="jobs" or not is_instance_valid(display):return
 guard_world_owner=weakref(owner)
 if guard_world_held:return
 guard_world_held=true
 sound.guard_city_audio(true)
 # Do not keep polling the street badge or the festival's normally ALWAYS
 # presentation during an isolated shift. Signals and the actual job remain live.
 if is_instance_valid(work_board) and is_instance_valid(work_board.badge):work_board.badge.hide()
 for layer in [work_board,world.get_node_or_null("SquareFestival") if is_instance_valid(world) else null]:
  if is_instance_valid(layer) and layer.is_processing():
   guard_outside_callbacks.append(weakref(layer));layer.set_process(false)
 guard_world_saved_render=display.viewport.render_target_update_mode
 guard_picture_saved_visible=display.picture.visible
 guard_world_ref=weakref(world) if is_instance_valid(world) else null
 if is_instance_valid(world):
  guard_world_saved_process=world.process_mode
  guard_world_saved_visible=world.visible
  world.process_mode=Node.PROCESS_MODE_DISABLED
  world.hide()
 display.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 display.picture.hide()

func end_guard_world_isolation()->void:
 if not guard_world_held:return
 guard_world_held=false;guard_world_owner=null
 if is_instance_valid(sound):sound.guard_city_audio(false)
 for ref in guard_outside_callbacks:
  var layer=ref.get_ref()
  if is_instance_valid(layer):layer.set_process(true)
 guard_outside_callbacks.clear()
 var dormant=guard_world_ref.get_ref() if guard_world_ref!=null else null
 guard_world_ref=null
 if is_instance_valid(dormant) and dormant==world:
  world.process_mode=guard_world_saved_process
  world.visible=guard_world_saved_visible
 if is_instance_valid(display):
  display.viewport.render_target_update_mode=guard_world_saved_render
  display.picture.visible=guard_picture_saved_visible

func guard_world_isolated()->bool:
 if not guard_world_held:return false
 var owner=guard_world_owner.get_ref() if guard_world_owner!=null else null
 return mode=="jobs" and is_instance_valid(owner) and owner.is_inside_tree() and not owner.is_queued_for_deletion()

func _sync_guard_world_isolation()->bool:
 if not guard_world_held:return false
 if not guard_world_isolated():
  end_guard_world_isolation();return false
 # An ordinary screen/layout refresh cannot reactivate the city viewport.
 if is_instance_valid(world) and world.visible:world.hide()
 if is_instance_valid(display):
  if display.viewport.render_target_update_mode!=SubViewport.UPDATE_DISABLED:display.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  if display.picture.visible:display.picture.hide()
 return true

func _physics_process(dt):
 if _sync_guard_world_isolation():return
 if frontier_arrival_left>0.0:
  if mode!="playing" or player.dead or player.position.distance_squared_to(frontier_arrival_at)>128.0*128.0:frontier_arrival_left=0.0
  else:frontier_arrival_left=maxf(0.0,frontier_arrival_left-dt)
 if not station_returns.is_empty():
  preload("res://scripts/interiors/station_pursuit.gd").step_returns(station_returns,dt)
 if metropolis_street_reveal!=null:
  if mode=="playing" and is_instance_valid(player) and not player.dead and player.status.blind<=0.0:
   metropolis_street_reveal.step(physics_space(),player.position,level.nav_revision,dt)
  else:metropolis_street_reveal.suspend()
 if uses_indoor_hud():_advance_doorway_pursuit(dt)
 elif mode=="station" and station_pursuit!=null:
  if station_pursuit.departed():
   _end_doorway_pursuit()
  elif not indoor_entrance.is_empty():
   doorway_pursuit.advance(str(indoor_entrance.id),dt,_pursuit_candidate,_move_doorway_pursuer,Callable(station_pursuit,"admit"))
  if station_pursuit!=null:station_pursuit.step(dt)
 if indoor_entrance.is_empty() or (not uses_indoor_hud() and station_pursuit==null) or not is_instance_valid(strategy):return
 var s=strategy.state
 if not s.response_door.is_finite():return
 # Only run already physical responders serving this doorway, not the
 # dormant world. Other regional trips continue in the abstract simulation.
 var response_zone:String=s.key(Vector2i(s.response_door/800))
 for node in strategy.vehicle_nodes.values():
  if not is_instance_valid(node):continue
  var v:Dictionary=s.fleet.vehicles.get(node.vehicle_id,{})
  if not v.get("physical",false):continue
  var op:Dictionary=s.operations.get(v.get("task",""),{})
  if v.has("officers") or (op.get("purpose","")=="reinforce" and op.get("target","")==response_zone and s.territories[response_zone].get("reserve_alert",false)):node.drive(dt)

func _process(dt):
 if _sync_guard_world_isolation():return
 house_access.advance(self,dt)
 if death_presentation_active():
  _advance_impact_effects(dt);redraw_effects();return
 _step_drive_camera(dt)
 if is_instance_valid(experiment_screen):
  _advance_experiment_boot()
  return
 if not indoor_entrance.is_empty() and is_instance_valid(strategy) and (station_pursuit==null or not station_pursuit.visited_other):
  var s=strategy.state
  var door:Vector2=indoor_entrance.approach
  var t=s.territories.get(s.key(Vector2i(door/800)),{})
  if not t.is_empty() and s.civic_law.encounter(t.owner).kind=="combat":
   s.response_door=door
   if separated_clock+dt>=.5:strategy.call_to_door(self,door)
 var at_home:=_home_world_isolated()
 if is_instance_valid(world):
  var surface_ride:bool=is_instance_valid(separated) and ((mode=="transit" and separated.has_method("stop_surface")) or (mode=="station" and transit_stop.get("mode")=="bus"))
  world.visible=surface_ride or (not at_home and mode not in ["map","strategy","home","jigota","building","station","transit"])
  display.picture.visible=world.visible
 var active_simulation=simulating()
 if is_instance_valid(surface_bus) and (active_simulation or mode in ["station","transit","home","building"]):surface_bus.step(dt)
 if at_home and is_instance_valid(strategy):
  separated_clock+=dt
  if separated_clock>=.5:_advance_home_macro()
 elif mode=="playing":external_action_age-=dt
 elif (administration_open or mode in ["building","station","transit"]) and is_instance_valid(strategy):
  if strategy.held!="" and strategy.admin_capture_site(strategy.held):strategy.update_capture(dt)
  elapsed+=dt
  separated_clock+=dt
  if separated_clock>=.5:
   # Separate views do not run StrategyRuntime's background lanes.
   # Prime the same immutable-world job ahead of the scheduled stock
   # tick; a pending job is never joined here.
   if strategy.state.generation==12:
    strategy.state.logistics.pump_supply(strategy.state,true,Time.get_ticks_usec()+800)
   # The strategic world keeps time; the dormant physical scene must not aim
   # at the player standing behind a door or run thousands of invisible actors.
   strategy.state.advance(separated_clock,true)
   var deadline:=Time.get_ticks_usec()+800
   strategy.state.pump_reserve_routes(deadline)
   if Time.get_ticks_usec()<deadline:strategy.state.fleet.pump_reroutes(deadline)
   if Time.get_ticks_usec()<deadline:strategy.pump_residents(deadline)
   separated_clock=0.0
 if active_simulation:
  combatants=combatants.filter(func(a):return is_instance_valid(a) and not a.dead and not a.is_queued_for_deletion())
  inventory.advance(dt)
  elapsed+=dt
  for i in range(coins.size()-1,-1,-1):
   if player.position.distance_to(coins[i])<31:coins.remove_at(i);money+=8;sound.play_sfx("coin")
   elif player.position.distance_to(coins[i])>2700:coins.remove_at(i)
 if active_simulation or mode=="cutscene":_advance_impact_effects(dt)
 redraw_effects()

func _advance_impact_effects(dt:float)->void:
 for i in range(particles.size()-1,-1,-1):
  particles[i].life-=dt;particles[i].p+=particles[i].v*dt
  if particles[i].life<=0:particles.remove_at(i)
 for i in range(explosions.size()-1,-1,-1):
  explosions[i].age+=dt
  if explosions[i].age>.4:explosions.remove_at(i)

func redraw_effects():
 if not is_instance_valid(effects):return
 var active=not (particles.is_empty() and explosions.is_empty() and coins.is_empty())
 if active or effects_drawn:effects.queue_redraw()
 effects_drawn=active
 aim_indicator.visible=equipment.combat and mode=="playing" and not driving_personal_car()
 if aim_indicator.visible:
  var point=player.position+player.aim*100
  if point!=aim_indicator.position:aim_indicator.position=point
func launch(pos,dir,kind,friendly,allegiance="",source=null,report=true):
 if shots.get_child_count()>=100:return null
 if is_instance_valid(source) and not Contact.clear(self,source.position,pos):return null
 var p=Projectile.new();p.setup(self,pos,dir,kind,friendly)
 if allegiance!="":p.faction=allegiance
 if is_instance_valid(source):
  p.source_position=source.position
  if source is CollisionObject2D:p.source_rid=source.get_rid();p.source_actor=weakref(source)
  p.operation_id=source.operation_id
  p.source_home=source.operation_id.trim_prefix("patrol:") if source.operation_id.begins_with("patrol:") else ""
 shots.add_child(p)
 if report and is_instance_valid(strategy):
  strategy.state.streets.gunfire(p.source_position,p.faction)
  if is_instance_valid(strategy.local_crowd):strategy.local_crowd.hear_shot(p.source_position)
 if friendly and is_instance_valid(atmosphere):atmosphere.flash(pos,Color("ffcb83"),.07,.85)
 if not friendly and kind!="rocket":sound.play_sfx(kind,pos)
 return p
func footstep(distance:float):
 step_distance+=distance
 if step_distance<55:return
 step_distance=fmod(step_distance,55)
 var cell=Vector2i(player.position/800)
 var chunk=level.loaded.get(cell)
 if is_instance_valid(chunk):
  for building in chunk.buildings:
   if building.contains_floor(player.position):sound.play_sfx("step_wood");return
 var road=level.model.country.blocks_prop(player.position,level.model.country.nearby_segments(cell))
 sound.play_sfx("step_stone" if road else "step_grass")

func burst(pos,color,count):
 for i in range(mini(count,(140 if low_quality else 400)-particles.size())):particles.append({"p":pos,"v":Vector2.from_angle(randf()*TAU)*randf_range(25,130),"life":randf_range(.15,.6),"c":color})
func smoke(pos):
 if particles.size()<(140 if low_quality else 400):particles.append({"p":pos,"v":Vector2(randf_range(-12,12),-15),"life":.8,"c":Color(.6,.66,.67,.4),"smoke":true})
func explode(pos):
 burst(pos,Color("ffac54"),28);explosions.append({"p":pos,"age":0.0})
 atmosphere.flash(pos,Color("ffbe73"),.3,2.2)
func impact(pos):
 if explosions.size()<60:explosions.append({"p":pos,"age":0.0,"impact":true})
# Contacts call this only after a real hit passes simulation checks.
# Group burst damage against the same target into a single short incident.
func record_civic_offense(target:Node,zone:String,kind:String,faction:String="")->bool:
 if not is_instance_valid(strategy) or not bool(strategy.state.get("civic_enabled")) or not strategy.state.has_method("record_player_crime"):return false
 if mode=="station" and station_pursuit!=null and target.get_meta("policing",false):
  station_pursuit.report_hit(target)
  return true
 if mode in ["building","home"] and not indoor_entrance.is_empty() and target.get_meta("policing",false):
  var id:Variant=target.get("strategic_id")
  if id!=null and not str(id).is_empty():
   report_indoor_crime("attack_police",str(id))
   return true
 var key:="%s:%d:%d"%[kind,target.get_instance_id(),floori(float(strategy.state.time)/3.0)]
 strategy.state.record_player_crime(zone,kind,true,true,faction,key,player.position if is_instance_valid(player) else Vector2.INF)
 return true

func death_presentation_active()->bool:
 return is_instance_valid(death_presentation)

func finish_death_presentation(beat:DeathPresentation)->void:
 if beat!=death_presentation:return
 var previous:=beat.source_mode
 beat.restore_scene()
 death_presentation=null
 mode=previous
 if previous=="home":_close_home()
 elif previous in ["building","station","transit"]:_close_separate(false)
 mode="dead"
 if is_instance_valid(strategy):strategy.respawn()
 else:show_screen("dead")
 beat.queue_free()

func actor_died(actor):
 if actor==player:
  if death_presentation_active():return
  # The vehicle system only releases its controls/position here; the actor's
  # ordinary vitality and resurrection rules have already accepted death.
  if is_instance_valid(personal_car):personal_car.exit_for_death()
  recovery_notice=""
  if is_instance_valid(strategy) and strategy.state.has_method("clear_player_warrants"):strategy.state.clear_player_warrants()
  _cancel_hud_gestures()
  death_presentation=DeathPresentation.new()
  add_child(death_presentation)
  death_presentation.start(self,indoor_field_room())
  # Keep the canonical dead state throughout, without mounting the retry menu
  # over the body until the cinematic finishes (or there is no safe hospital).
  mode="dead"
 elif actor.strategic_id!="":
  strategy.died(actor);kills+=1
  if coins.size()<160:coins.append(actor.position)
 else:
  pursuit.killed(actor)
  kills+=1
  if coins.size()<160:coins.append(actor.position)
func line_clear(a:Vector2,b:Vector2,hit_from_inside=false)->bool:
 sight_query.from=a
 sight_query.to=b
 sight_query.collision_mask=1
 sight_query.hit_from_inside=hit_from_inside
 return physics_space().intersect_ray(sight_query).is_empty()
var combat_cells={}
var shot_cells={}
var proximity_frame=-1
const PROXIMITY_CELL=256.0

func rebuild_proximity():
 var frame=Engine.get_physics_frames()
 if proximity_frame==frame:return
 proximity_frame=frame
 combat_cells.clear();shot_cells.clear()
 for actor in combatants:
  if is_instance_valid(actor) and not actor.dead and not actor.is_queued_for_deletion():
   add_proximity(combat_cells,actor)
 for shot in shots.get_children():
  if not shot.spent:add_proximity(shot_cells,shot)

func add_proximity(cells,node):
 var cell=proximity_cell(node.position)
 if not cells.has(cell):cells[cell]=[]
 cells[cell].append(node)

func query_proximity(cells,area:Rect2)->Array:
 rebuild_proximity()
 return proximity_candidates(cells,area)

func proximity_cell(pos:Vector2)->Vector2i:
 return Vector2i((pos/PROXIMITY_CELL).floor())

func proximity_candidates(cells,area:Rect2)->Array:
 var first=proximity_cell(area.position)
 var last=proximity_cell(area.end)
 var result=[]
 for y in range(first.y,last.y+1):
  for x in range(first.x,last.x+1):
   var cell=Vector2i(x,y)
   if cells.has(cell):result.append_array(cells[cell])
 return result

func nearby_combatants(pos:Vector2,radius:float)->Array:
 return query_proximity(combat_cells,Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2.0))

func nearby_projectiles(pos:Vector2)->Array:
 return query_proximity(shot_cells,Rect2(pos-Vector2.ONE*224,Vector2.ONE*448))

func clear_fire_lane(shooter,from:Vector2,to:Vector2,victim)->bool:
 var area=Rect2(from,Vector2.ZERO).expand(to).grow(46)
 for actor in query_proximity(combat_cells,area):
  if not is_instance_valid(actor) or actor==shooter or actor==victim or actor.dead:continue
  var nearest=Geometry2D.get_closest_point_to_segment(actor.position,from,to)
  if nearest.distance_to(from)<4 or nearest.distance_to(to)<4:continue
  if actor.position.distance_to(nearest)<actor.hurt_radius:return false
 return true
func navigate_to(pos:Vector2,target:Vector2)->Vector2:
 var delta=target-pos
 if delta.length()<12:return Vector2.ZERO
 if level.planner.clear_body(level,pos,target) and not level.blocked(pos+delta.normalized()*40,18):return delta.normalized()
 return level.direction_to(pos,target)
func nearby_npc():
 if not is_instance_valid(player):return null
 var npcs=[trump,keeper]
 for chunk in level.loaded.values():npcs.append_array(chunk.npcs)
 if is_instance_valid(strategy) and is_instance_valid(strategy.local_crowd):
  for extra in strategy.local_crowd.people:npcs.append(extra.actor)
 var closest=null;var distance=93.0
 for npc in npcs:
  if not is_instance_valid(npc) or npc.is_queued_for_deletion() or not npc.visible:continue
  var d=player.position.distance_to(npc.position)
  if d<93.0 and _is_fair_vendor(npc) and line_clear(player.position,npc.position):return npc
  if d<distance and line_clear(player.position,npc.position):closest=npc;distance=d
 return social_cast.closest(closest,distance) if is_instance_valid(social_cast) else closest
func _is_fair_vendor(npc:Node2D)->bool:
 var city=level.model.civilians
 if city.market_post.is_empty() or player.position.distance_squared_to(city.market_post.point)>74.0*74.0:return false
 if npc.get("role")!="merchant" or npc.get("afraid"):return false
 var p:Dictionary=level.model.investigation.people.get(npc.case_id,{})
 if p.get("workplace","")!=city.market_post.id:return false
 return city.market_shift_for(p,strategy.state).get("venue","")=="stall" and city.available_here(p,strategy.state,npc.position)

func nearby_terminal()->String:
 if not is_instance_valid(strategy) or civic_administration_required():return ""
 for id in strategy.bases:
  if player.position.distance_to(strategy.bases[id].terminal_position())<80:return id
 return ""
func indoor_field_room()->Control:
 if mode=="building" and is_instance_valid(separated) and separated.has_method("field_action_text"):return separated
 if mode=="home" and is_instance_valid(home_room) and home_room.visible and not home_room.suspended and not home_room.editing:return home_room
 return null

func uses_indoor_hud()->bool:return is_instance_valid(indoor_field_room())
func shared_3d_field_room()->Control:
 var room:Control=null
 if mode=="station" and is_instance_valid(separated):room=separated
 if mode=="home" and is_instance_valid(home_room) and is_instance_valid(home_room.cellar):room=home_room.cellar
 if not is_instance_valid(room) or not room.visible or not room.has_method("field_action_text"):return null
 if room.has_method("field_hud_available") and not room.field_hud_available():return null
 return room
func uses_shared_hud()->bool:return uses_indoor_hud() or is_instance_valid(shared_3d_field_room())

const NORTH_HUB_SCRIPT="res://scripts/jobs/port_hub/lab.gd"
func nearby_north_harbor()->bool:
 if mode!="playing" or not is_instance_valid(player) or level==null or not level.model.north_coast_enabled:return false
 var door:=Vector2(103200.,-914.)
 return player.position.distance_squared_to(door)<94.*94. and ResourceLoader.exists(NORTH_HUB_SCRIPT) and line_clear(player.position,door)

func enter_north_harbor()->void:
 if not nearby_north_harbor():return
 var hub_script:=load(NORTH_HUB_SCRIPT) as GDScript
 if hub_script==null or not hub_script.can_instantiate():return
 transit_stop={"id":"north-harbor-authority","mode":"port","position":level.model.NorthCoast.port("north-harbor-authority").door}
 _open_separate("station")
 separated=hub_script.new()
 view.panel.add_child(separated)
 separated.bind_campaign(self,strategy.state,"zone-3-3")
 separated.closed.connect(_close_north_harbor,CONNECT_DEFERRED)
 separated.begin(self,view.panel,"port_hub")

func _close_north_harbor()->void:
 if mode!="station" or transit_stop.get("mode")!="port":return
 if is_instance_valid(player):
  player.position=Vector2(level.model.NorthCoast.port("north-harbor-authority").door)+Vector2(0,20.)
  level.stream_at(player.position,true)
  camera.reset_smoothing();camera.force_update_scroll()
 _close_separate()

func interact():
 var shared:=shared_3d_field_room()
 if is_instance_valid(shared):shared.interact();return
 var active_room:=indoor_field_room()
 if is_instance_valid(active_room):
  active_room.interact();return
 if mode!="playing":return
 if nearby_north_harbor():enter_north_harbor();return
 if can_enter_home():enter_home();return
 var terminal=nearby_terminal()
 if terminal!="":
  view.strategy_menu();view.strategy_view.computer(terminal);return
 var npc=nearby_npc()
 if npc==null:
  var door:=nearby_building()
  if not door.is_empty():enter_building();return
  var service=nearby_service()
  if not service.is_empty():view.notice(service.type.to_upper()+" · "+level.model.civilians.post_status(service.id,strategy.state))
  return
 talk_to(npc)

func talk_to(npc:Node2D)->bool:
 # Validate the selected identity, not whichever actor happens to be nearest.
 if mode!="playing" or player.dead or not is_instance_valid(npc) or npc.is_queued_for_deletion():return false
 if not npc.is_visible_in_tree() or not world.is_ancestor_of(npc) or npc.get("afraid"):return false
 if player.position.distance_squared_to(npc.position)>=93.0*93.0 or not line_clear(player.position,npc.position):return false
 _cancel_hud_gestures()
 controls.reset()
 if is_instance_valid(social_cast) and social_cast.owns(npc):return social_field.open_meeting(self,npc)
 if npc==trump:
  level.model.investigation.found=true;level.model.investigation.record("discovered","Trump was found at the residence.","Confirmed");finale.begin(self)
 else:
  merchant=npc;merchant.talking=true
  if npc.case_id!="" and level.model.investigation.people.has(npc.case_id):
   var person=level.model.investigation.people[npc.case_id]
   if person.get("missing",false):person.missing=false;strategy.state.contracts.contribute("find-"+person.id)
  if npc.role=="witness":
   mode="dialogue";view.conversation(npc);social_field.open(self,npc.case_id,"street");return true
  if npc.role!="merchant" or not level.model.investigation.people.has(npc.case_id):
   mode="greet";view.greet(npc);social_field.open_direct(self,npc.case_id);return true
  var person=level.model.investigation.people.get(npc.case_id,{})
  if not level.model.civilians.available_here(person,strategy.state,npc.position):
   npc.talking=false;merchant=null
   view.notice(level.model.civilians.post_status(person.get("workplace",""),strategy.state));return true
  var zone:String=strategy.state.key(Vector2i(npc.position/800))
  if strategy.state.civic_enabled and zone!="frontier" and not strategy.state.civic_services_allowed(zone):
   npc.talking=false;merchant=null;view.notice("Торговля недоступна: фракция отказала в услугах.");return true
  mode="trade";rumor_known=true
  view.shop("Ярмарка лесорубов · "+level.model.civilians.market_hours() if _is_fair_vendor(npc) else "Welcome, traveller.")
 return true
func _update_external_actions(force:=false)->void:
 if mode!="playing" or not is_instance_valid(player) or player.dead or inventory.reviving>0:
  external_building={};external_stop={};return
 if not force and external_action_age>0.0 and external_action_position.distance_squared_to(player.position)<24.0*24.0:return
 external_action_age=.12
 external_action_position=player.position
 external_building=building_portals.nearby(level,player.position)
 if level.model.generation>=9 and transit_network.has_method("near_entry"):
  external_stop=transit_network.near_entry(player.position)
 else:external_stop=transit_network.near_stop(player.position)
 if not external_stop.is_empty():
  var entrance:Vector2=external_stop.get("street_entrance",external_stop.position)
  if not line_clear(player.position,entrance):external_stop={}

func nearby_building()->Dictionary:
 _update_external_actions()
 return external_building

func nearby_transit()->Dictionary:
 _update_external_actions()
 if mode=="playing" and is_instance_valid(surface_bus):
  var near:Dictionary=surface_bus.door_stop()
  if not near.is_empty():return near
 return external_stop

func _pursuit_candidate(actor)->bool:
 if not is_instance_valid(actor) or actor==player or actor.dead or actor.hp<=0:return false
 if not Balance.ENEMIES.has(actor.kind):return false
 var state=strategy.state
 var faction:String=actor.faction
 if actor.get_meta("policing",false):return _door_jurisdiction(actor)
 if indoor_entrance.get("kind","")=="metro":return false
 var hostile:bool=state.hostile("player",faction) or state.security.hostile_faction(faction) or state.operations.get(actor.operation_id,{}).get("ambush",false)
 if not hostile:return false
 return state.security.permits_hit(faction,actor.position,actor.operation_id,player,strategy.battle.home_zone(actor))

func _door_jurisdiction(actor)->bool:
 if actor.has_meta("inside_station_return") or not actor.get_meta("policing",false) or str(actor.strategic_id).is_empty():return false
 var state=strategy.state
 var point:Vector2=indoor_entrance.get("approach",player.position)
 var territory:Dictionary=state.territories.get(state.key(Vector2i(point/800)),{})
 return str(territory.get("owner",""))==str(actor.faction) and state.civic_law.encounter(actor.faction).kind=="combat"

func _visible_before_entry(from:Vector2,to:Vector2)->bool:
 var point:Vector2=world.get_canvas_transform()*to
 return get_viewport_rect().has_point(point) and line_clear(from,to)

func _door_pursuit_segment(a:Vector2,b:Vector2,body:float)->bool:
 var slices:=maxi(1,ceili(a.distance_to(b)/8.0))
 for i in range(1,slices+1):
  if level.blocked(a.lerp(b,float(i)/slices),body):return false
 return true

func _door_pursuit_route(actor,to:Vector2)->PackedVector2Array:
 var body:float=actor.body_radius
 if _door_pursuit_segment(actor.position,to,body):return PackedVector2Array([to])
 var path:PackedVector2Array=level.planner.path(level,actor.position,to)
 if path.is_empty():return path
 var before:Vector2=actor.position
 for point in path:
  if not _door_pursuit_segment(before,point,body):return PackedVector2Array()
  before=point
 if not _door_pursuit_segment(before,to,body):return PackedVector2Array()
 if not before.is_equal_approx(to):path.append(to)
 return path

func _begin_doorway_pursuit(entrance:Dictionary)->void:
 if mode!="playing" or entrance.is_empty():return
 var path:="res://scripts/interiors/pursuit_room.gd"
 if not ResourceLoader.exists(path):return
 _end_doorway_pursuit()
 indoor_entrance=entrance.duplicate()
 var origin:Vector2=player.position
 var candidates:Array=nearby_combatants(origin,620.0).filter(_pursuit_candidate)
 candidates.sort_custom(func(a,b):return origin.distance_squared_to(a.position)<origin.distance_squared_to(b.position))
 # Limit only the new entrance-owned simulation; no new NPCs are spawned.
 doorway_pursuit.begin(entrance,origin,candidates.slice(0,6 if entrance.get("kind","")=="metro" else 22),_pursuit_candidate,_visible_before_entry,_door_pursuit_route,620.0,_door_jurisdiction)

func _move_doorway_pursuer(actor,target:Vector2,dt:float)->void:
 var speed:float=Balance.ENEMIES[actor.kind].speed*1.32
 var next:Vector2=actor.position.move_toward(target,dt*speed)
 if _door_pursuit_segment(actor.position,next,actor.body_radius):
  actor.aim=actor.position.direction_to(target)
  actor.position=next

func _indoor_pursuit_view(room:Control)->Transform2D:
 if mode=="home":return room.room_view
 return Transform2D(0.0,Vector2.ONE*float(room.frame_scale),0.0,room.frame_origin)

func _draw_indoor_pursuit()->void:
 if not is_instance_valid(indoor_encounter):return
 var room:=indoor_field_room()
 if is_instance_valid(room):indoor_encounter.draw(indoor_encounter_art,_indoor_pursuit_view(room))

func _advance_doorway_pursuit(dt:float)->void:
 var room:=indoor_field_room()
 if not is_instance_valid(room):return
 if not is_instance_valid(indoor_encounter):
  var bridge:=load("res://scripts/interiors/pursuit_room.gd") as GDScript
  if bridge==null or not bridge.can_instantiate():return
  indoor_encounter=bridge.new()
 if not is_instance_valid(indoor_encounter_art):
  indoor_encounter.mount(room,mode=="home",_indoor_was_hit,true)
  indoor_encounter_art=Node2D.new()
  room.add_child(indoor_encounter_art)
  indoor_encounter_art.draw.connect(_draw_indoor_pursuit)
  if mode=="home":indoor_room_shots=room.combat_layer
  else:
   indoor_room_shots=Node2D.new()
   room.layer.add_child(indoor_room_shots)
  indoor_encounter.attach_projectiles(indoor_room_shots,float(room.WORLD_PER_UNIT))
 if not indoor_entrance.is_empty():doorway_pursuit.advance(str(indoor_entrance.id),dt,_pursuit_candidate,_move_doorway_pursuer,Callable(indoor_encounter,"admit"))
 inventory.advance(dt)
 var trigger:=firing(true)
 # House knockback effects are a non-interactive recovery, as on other UI.
 if mode=="home" and (room.jigota_eject_left>0.0 or room.jigota_stagger>0.0):trigger=false
 player.tick_room_player(dt,aim_input(),trigger,Callable(indoor_encounter,"player_fire"))
 if room.get("door_occupants")!=null:room.door_occupants.assign(indoor_encounter.occupants())
 indoor_encounter.advance(dt)
 if is_instance_valid(indoor_encounter_art):indoor_encounter_art.queue_redraw()

func indoor_pursuers_active()->bool:
 return is_instance_valid(indoor_encounter) and not indoor_encounter.occupants().is_empty()

func _indoor_was_hit(attacker,amount:int)->void:
 if not is_instance_valid(indoor_field_room()) or player.dead:return
 Contact.apply(attacker,player,amount)

func report_indoor_crime(kind:String,victim:String)->void:
 if indoor_entrance.is_empty():return
 var s=strategy.state
 var door:Vector2=indoor_entrance.approach
 var zone:String=s.key(Vector2i(door/800))
 var key:="%s/%s/%s"%[indoor_entrance.id,victim,floori(s.time/6.)]
 var incident:Dictionary=s.record_player_crime(zone,kind,true,true,"",key,door)
 if not incident.is_empty():
  _cancel_hud_gestures()
  s.response_door=door
  s.Dispatch.step(s)
  if mode=="building":separated.show_note("Розыск %d · Вызвана полиция"%incident.level)

func _indoor_aim_at(screen_position:Vector2)->Vector2:
 var room:=indoor_field_room()
 if not is_instance_valid(room):return Vector2.ZERO
 var local:Vector2=room.get_global_transform_with_canvas().affine_inverse()*screen_position
 return _indoor_pursuit_view(room).affine_inverse()*local-Vector2(room.avatar)

func _try_indoor_shot(screen_position:Vector2)->bool:
 if not uses_indoor_hud() or not is_instance_valid(indoor_encounter):return false
 var direction:=_indoor_aim_at(screen_position)
 if direction.length_squared()<.001:return false
 player.aim=direction.normalized()
 return player.commit_player_fire(Callable(indoor_encounter,"player_fire"))

func _end_doorway_pursuit()->void:
 if station_pursuit!=null:
  station_returns.append_array(station_pursuit.take_return_paths())
  station_pursuit.clear()
  station_pursuit=null
 if is_instance_valid(strategy):strategy.state.response_door=Vector2.INF
 if not indoor_entrance.is_empty():
  doorway_pursuit.cancel(str(indoor_entrance.id))
 if is_instance_valid(indoor_encounter):indoor_encounter.clear()
 if is_instance_valid(indoor_encounter_art):indoor_encounter_art.queue_free()
 if is_instance_valid(indoor_room_shots):indoor_room_shots.queue_free()
 indoor_room_shots=null
 indoor_encounter=null
 indoor_encounter_art=null
 indoor_entrance={}

func _open_separate(next_mode:String)->void:
 separated_entry=player.position
 separated_clock=0.0
 separated_world_mode=world.process_mode
 separated_render_mode=display.viewport.render_target_update_mode
 strategy.sync()
 world.process_mode=Node.PROCESS_MODE_DISABLED
 display.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 show_screen(next_mode)
 world.hide();display.picture.hide()
 sound.play_sfx("door")

func _remove_separate_screen()->void:
 if is_instance_valid(separated):
  if separated.has_method("stop_surface"):separated.stop_surface()
  if separated.get_parent()!=null:separated.get_parent().remove_child(separated)
  separated.queue_free()
 separated=null

func _cancel_separate_by_input()->void:
 if mode=="station" and transit_stop.get("mode")=="port" and is_instance_valid(separated):
  if separated.has_method("back") and not is_instance_valid(separated.get("voyage")):separated.back()
  return
 if mode=="transit":
  if is_instance_valid(separated) and separated.has_method("leave"):separated.leave()
  return
 if mode=="station" and transit_stop.get("mode")=="metro" and is_instance_valid(separated):
  separated.cancel();return
 _close_separate()

func _close_separate(resume_world:=true)->void:
 # Back from an unpaid concourse returns to the same physical doorstep.
 if resume_world and trip.is_empty() and mode=="station" and transit_stop.get("mode")=="metro" and strategy.state.key(Vector2i(player.position/800.0))=="frontier":
  frontier_arrival_at=player.position
  frontier_arrival_left=FRONTIER_METRO_SETTLE
 _cancel_hud_gestures()
 _end_doorway_pursuit()
 _remove_separate_screen()
 administration_open=false;administration_return_point=Vector2.INF
 if is_instance_valid(activity_veil):
  _cancel_activity_load(false)
 if is_instance_valid(world):
  world.process_mode=separated_world_mode
  display.viewport.render_target_update_mode=separated_render_mode
  world.show();display.picture.show()
 if mode=="building" and not active_portal.is_empty() and resume_world:
  var resolved:=building_portals.resolve(level,str(active_portal.id),active_portal.approach)
  if not resolved.is_empty():player.position=resolved.approach
 active_portal={};trip={};transit_stop={};transit_choices.clear()
 external_action_age=0.0
 if resume_world:
  resume();sound.play_sfx("door")

func enter_building()->void:
 _cancel_hud_gestures()
 if mode!="playing" or can_enter_home():return
 _update_external_actions(true)
 if house_access.locked(self,external_building,true):
  house_access.start(self,external_building);return
 _enter_resolved_building(external_building,true)

func _enter_resolved_building(portal:Dictionary,can_be_followed:=false)->bool:
 if mode!="playing" or portal.is_empty():return false
 active_portal=portal.duplicate()
 if can_be_followed:_begin_doorway_pursuit(portal)
 _open_separate("building")
 if _mount_building_room():return true
 _close_separate()
 return false

func _mount_building_room()->bool:
 var room_script:=load("res://scripts/interiors/room.gd") as GDScript
 if room_script==null or not room_script.can_instantiate() or active_portal.is_empty():return false
 separated=room_script.new()
 separated.setup(self,active_portal)
 separated.exited.connect(_close_separate.bind(true),CONNECT_DEFERRED)
 separated.service_requested.connect(_building_service)
 separated.occupant_requested.connect(_building_conversation)
 view.panel.add_child(separated)
 return true

func civic_administration_required()->bool:
 if not is_instance_valid(level) or level.model==null:return false
 var sites=level.model.get("civic_sites")
 return sites is Dictionary and not sites.is_empty()

func can_issue_civic_orders()->bool:
 return not civic_administration_required() or (administration_open and active_portal.get("kind")=="civil_admin" and mode in ["map","strategy"])

func _open_administration_terminal()->void:
 if mode!="building" or active_portal.get("kind")!="civil_admin" or not is_instance_valid(separated):return
 if separated.has_method("at_service") and not separated.at_service():return
 administration_return_point=separated.avatar
 administration_open=true
 _remove_separate_screen()
 view.strategy_menu()
 view.strategy_view.computer(str(active_portal.province))

func _return_to_administration()->void:
 administration_open=false
 mode="building"
 view.map_open=false
 controls.reset()
 view.clear_panel()
 if not _mount_building_room():
  _close_separate();return
 if administration_return_point.is_finite() and separated._clear(administration_return_point):
  separated.avatar=administration_return_point
 administration_return_point=Vector2.INF

func building_occupants(portal:Dictionary)->Array[Dictionary]:
 var civilians=level.model.civilians
 var people:Array[Dictionary]=civilians.home_occupants(str(portal.id),strategy.state)
 var known:Dictionary={}
 for row:Dictionary in people:known[str(row.id)]=true
 var local:Variant=level.loaded.get(portal.cell,null)
 var story_npcs:Array=[trump,keeper]
 if is_instance_valid(local):story_npcs.append_array(local.npcs)
 if civilians.service_posts.has(str(portal.id)):
  var vendor_name:="vendor-"+str(portal.id)
  var vendor:Dictionary=level.model.investigation.people.get(vendor_name,{})
  var vendors:Array[String]=[vendor_name]
  if vendor.has("replacement_id"):vendors.append(str(vendor.replacement_id))
  for npc in story_npcs:
   if not is_instance_valid(npc) or npc.case_id.is_empty() or npc.case_id in vendors:continue
   vendors.append(npc.case_id)
  for id:String in vendors:
   var worker:Dictionary=level.model.investigation.people.get(id,{})
   if worker.get("workplace","")!=portal.id or not worker.get("alive",false) or known.has(id):continue
   if civilians.available(worker,strategy.state):
    people.append(worker.duplicate(true));known[id]=true
 for npc in story_npcs:
  if not is_instance_valid(npc) or not npc.visible or not Rect2(portal.rect).has_point(npc.position):continue
  if npc==trump:
   if not known.has("trump-unique"):
    people.append({"id":"trump-unique","name":"Трамп","faction":portal.faction});known["trump-unique"]=true
   continue
  var p:Dictionary=level.model.investigation.people.get(npc.case_id,{})
  if npc.role=="witness" and not p.is_empty() and not known.has(p.id):
   people.append(p.duplicate(true));known[p.id]=true
 if strategy.state.civic_enabled:
  var role:String={"police":"Дежурный","civil_admin":"Секретарь","hospital":"Врач","hq":"Связист"}.get(portal.kind,"")
  if role!="":
   people.push_front({"id":"duty-"+str(portal.id),"name":role,"faction":portal.faction,"duty":true})
  elif portal.kind=="house":
   var phase:float=fposmod(strategy.state.time+270.0,720.0)
   var count:=1+posmod(str(portal.id).hash(),3) if phase>=630 or phase<270 else int(posmod(str(portal.id).hash(),3)==0)
   for i in range(people.size(),count):
    var nick:String=["Иван","Татьяна","Виктор","Настя","Семён","Даша"][posmod(str(portal.id).hash()+i,6)]
    people.append({"id":"local-%s-%d"%[portal.id,i],"name":nick,"faction":portal.faction})
 var added:=SocialPlaces.at_site("interior",str(portal.id))
 if not added.is_empty():
  var extra:=SocialPlaces.row(self,added)
  if not extra.is_empty() and not known.has(extra.id):people.append(extra)
 return people.filter(func(row):return row.id=="trump-unique" or indoor_civilian_alive(str(row.id)))

func indoor_civilian_alive(id:String)->bool:
 if id.is_empty() or id=="trump-unique":return false
 var data=level.model.investigation
 return CivilianVitals.alive(data.people.get(id,data.room_vitals.get(id,{})))

func indoor_civilian_targetable(id:String)->bool:
 return SocialPlaces.by_id(id).is_empty() and indoor_civilian_alive(id)

func hit_indoor_civilian(id:String,amount:int,faction:String)->Dictionary:
 var rejected:={"accepted":false,"killed":false,"hp":0}
 # Plot-independent authored meetings are neither damage targets nor blockers.
 if not SocialPlaces.by_id(id).is_empty():return rejected
 if mode!="building" or not is_instance_valid(separated) or active_portal.is_empty() or not indoor_civilian_alive(id) or amount<=0:return rejected
 var found:Dictionary={}
 for row:Dictionary in separated.get("people"):
  if str(row.id)==id:found=row;break
 if found.is_empty():return rejected
 var data=level.model.investigation
 var persistent:bool=data.people.has(id)
 var record:Dictionary=data.people[id] if persistent else data.room_vitals.get(id,{"alive":true})
 var result:=CivilianVitals.hit(record,amount)
 if not persistent and result.accepted:data.room_vitals[id]=record
 if result.killed:
  if persistent:data.civilian_lost(id,record,strategy.state.time)
  if faction=="player":
   var duty_police:bool=active_portal.kind=="police" and bool(found.get("duty",false))
   report_indoor_crime("attack_police" if duty_police else "murder",id)
 return result

func _building_conversation(id:String)->void:
 if mode!="building" or not is_instance_valid(separated):return
 if id=="trump-unique":
  _close_separate()
  level.model.investigation.found=true;level.model.investigation.record("discovered","Trump was found at the residence.","Confirmed")
  finale.begin(self);return
 var person:Dictionary=level.model.investigation.people.get(id,{})
 for row:Dictionary in separated.people:
  if str(row.id)==id and (person.is_empty() or row.get("service","")!=""):
   separated.speak(row);social_field.offer(self,id,"interior");social_field.open(self,id,"interior")
   return
 if person.is_empty():return
 var chunk:Variant=level.loaded.get(active_portal.cell,null)
 if is_instance_valid(chunk):
  for npc in chunk.npcs:
   if not is_instance_valid(npc) or npc.case_id!=id or npc.role!="witness":continue
   merchant=npc;merchant.talking=true
   field_menu(func():mode="dialogue";view.conversation(npc);social_field.open(self,npc.case_id,"street"))
   return
 separated.speak(person);social_field.offer(self,id,"interior");social_field.open(self,id,"interior")

func _building_service()->void:
 if mode!="building" or not is_instance_valid(separated):return
 var kind:=str(active_portal.kind)
 if kind=="civil_admin":
  _open_administration_terminal();return
 if kind=="police":
  separated.show_note("Дежурная часть · здесь находится резерв сектора.");return
 if kind=="hospital":
  separated.show_note("Приёмное отделение · помощь доступна вне боя.");return
 if kind=="hq":
  if civic_administration_required():
   separated.show_note("Захваты, снабжение и задания доступны в администрации.");return
  var province:=str(active_portal.province)
  _close_separate()
  view.strategy_menu();view.strategy_view.computer(province);return
 var civilians=level.model.civilians
 var service_zone:=str(active_portal.province)
 if strategy.state.civic_enabled and service_zone!="frontier" and not strategy.state.civic_services_allowed(service_zone):
  separated.show_note("Торговля недоступна: фракция отказала в услугах.");return
 for p:Dictionary in building_occupants(active_portal):
  if p.get("workplace","")!=active_portal.id or p.get("service","")=="":continue
  # The same live shop actor, catalogue and wallet are used; legacy providers
  # keep their authored placement while their building gains a separate room.
  var chunk:Variant=level.loaded.get(active_portal.cell,null)
  var candidates:Array=[keeper]
  if is_instance_valid(chunk):candidates.append_array(chunk.npcs)
  for npc in candidates:
   if not is_instance_valid(npc) or npc.is_queued_for_deletion() or npc.case_id!=p.id or not npc.visible:continue
   if not civilians.available_here(p,strategy.state,npc.position,true):continue
   var workplace:=str(active_portal.id)
   _close_separate()
   trade_from_building=workplace
   merchant=npc;merchant.talking=true;mode="trade";rumor_known=true
   view.shop("Добро пожаловать!");return
 separated.show_note(civilians.post_status(str(active_portal.id),strategy.state))

func open_transit(expected:String="")->void:
 if mode!="playing":return
 _update_external_actions(true)
 var step:Dictionary=nearby_transit()
 if step.is_empty():return
 if expected.is_empty():expected=view.hud.transit_offer
 transit_stop=step.duplicate()
 transit_choices.clear()
 if transit_stop.mode=="bus":
  var run:Dictionary=surface_bus.at_stop(transit_stop.id)
  if run.is_empty() or expected!=surface_bus.visit(run):return
  trip={"mode":"bus","from":transit_stop,"service":run.id}
  _open_separate("transit")
  separated=preload("res://scripts/transit/bus_surface.gd").new()
  separated.board(self,run)
  separated.disembarked.connect(_public_exit)
 else:
  if expected!="metro:"+str(transit_stop.id):return
  var door:Vector2=transit_stop.get("street_entrance",transit_stop.position)
  var territory:Dictionary=strategy.state.territories.get(strategy.state.key(Vector2i(door/800)),{})
  if not territory.is_empty() and strategy.state.civic_law.encounter(territory.owner).kind=="combat":
   _begin_doorway_pursuit({"id":"metro:"+str(transit_stop.id),"kind":"metro","approach":door})
  _open_separate("station")
  separated=load("res://scripts/transit/metro_station.gd").new()
  separated.setup(self,transit_stop)
  separated.closed.connect(_close_separate.bind(true),CONNECT_DEFERRED)
  separated.metro_exited.connect(_public_exit)
 view.panel.add_child(separated)
 if mode=="station" and indoor_entrance.get("kind","")=="metro":ensure_station_pursuit()

func ensure_station_pursuit():
 if mode!="station" or transit_stop.get("mode")!="metro" or not is_instance_valid(separated):return null
 if station_pursuit==null:
  station_pursuit=preload("res://scripts/interiors/station_pursuit.gd").new()
  station_pursuit.mount(self,separated)
 return station_pursuit

func _public_exit(stop:Dictionary)->void:
 if mode not in ["station","transit"] or stop.is_empty():return
 trip={"exit":stop.get("street_entrance",stop.position),"mode":stop.mode}
 _transit_surface_exit()

func _transit_surface_exit()->void:
 if trip.is_empty():return
 var destination:Vector2=trip.exit
 var frontier_metro:bool=trip.get("mode")=="metro" and strategy.state.key(Vector2i(destination/800.0))=="frontier"
 _close_separate()
 player.position=destination
 level.stream_at(destination,true)
 if level.blocked(destination,19.0):
  var clear:=false
  for radius:float in [25.0,41.0,62.0,86.0]:
   for i in range(12):
    var at:=destination+Vector2.from_angle(TAU*float(i)/12.0)*radius
    if not level.blocked(at,19.0):destination=at;clear=true;break
   if clear:break
  if not clear:destination=separated_entry;player.position=destination;level.stream_at(destination,true)
 player.position=destination
 player.velocity=Vector2.ZERO
 player.impacts.velocity=Vector2.ZERO
 player.locomotion.stop_dodge()
 frontier_arrival_at=destination
 frontier_arrival_left=FRONTIER_METRO_SETTLE if frontier_metro and strategy.state.key(Vector2i(destination/800.0))=="frontier" else 0.0
 camera.reset_smoothing();camera.force_update_scroll()
 external_action_age=0.0

func frontier_arrival_settles(a:Node2D)->bool:
 return frontier_arrival_left>0.0 and mode=="playing" and player.position.distance_squared_to(frontier_arrival_at)<=128.0*128.0 and a.position.distance_squared_to(frontier_arrival_at)<=700.0*700.0 and a.last_attacker!="player"


func can_enter_home()->bool:
 if mode!="playing" or not is_instance_valid(player) or player.dead or inventory.reviving>0:return false
 if level.home_site.is_empty():return false
 var door:Vector2=level.home_site.door
 return player.position.distance_squared_to(door)<=72.0*72.0 and line_clear(player.position,door)

func enter_home(from_recovery:=false)->void:
 if (not from_recovery and not can_enter_home()) or is_instance_valid(home_room):return
 if not from_recovery:_begin_doorway_pursuit({"id":"player-home","approach":level.home_site.door})
 home_room=load("res://scripts/home/room.gd").new()
 home_room.setup(self,home_state)
 home_room.exited.connect(_close_home)
 home_room.computer_opened.connect(_open_home_computer)
 home_room.jigota_requested.connect(_open_jigota)
 home_room.chess_requested.connect(_open_chess)
 home_room.go_requested.connect(_open_go)
 home_room.twenty_one_requested.connect(_open_twenty_one)
 home_room.billiards_requested.connect(_open_billiards)
 home_room.kitchen_requested.connect(_open_kitchen)
 home_room.book_requested.connect(_open_book_library)
 if home_room.has_signal("save_requested"):home_room.connect("save_requested",save_home)
 strategy.sync()
 separated_clock=strategy.strategic_clock
 strategy.strategic_clock=0.0
 world_process_before_home=world.process_mode
 render_before_home=display.viewport.render_target_update_mode
 world.process_mode=Node.PROCESS_MODE_DISABLED
 display.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 controls.reset()
 show_screen("home")
 view.panel.add_child(home_room)

func begin_loading(detail:String)->Control:
 var layer:=CanvasLayer.new()
 layer.layer=100
 layer.process_mode=Node.PROCESS_MODE_ALWAYS
 layer.set_meta("temporary_preloader",true)
 add_child(layer)
 var screen:=LoadingOverlay.new()
 screen.setup(detail,player_look_id)
 layer.add_child(screen)
 return screen

func end_loading(screen:Control)->void:
 if not is_instance_valid(screen):return
 var layer:=screen.get_parent()
 if is_instance_valid(layer) and layer.has_meta("temporary_preloader"):layer.queue_free()

func _load_activity(path:String,detail:String,mount:Callable)->void:
 if is_instance_valid(activity_veil):return
 activity_return=mode
 if activity_return=="home" and is_instance_valid(home_room):home_room.set_suspended(true)
 controls.reset()
 mode="activity_loading"
 var screen:=begin_loading(detail)
 activity_veil=screen
 var source:=await ActivityLoader.load_script(self,path,_is_current_loader.bind(weakref(screen)))
 if not is_instance_valid(screen) or activity_veil!=screen or mode!="activity_loading":return
 if source==null:
  _cancel_activity_load()
  if mode=="home" and is_instance_valid(home_room):home_room._note("Не удалось открыть: "+detail)
  else:view.notice("Не удалось открыть: "+detail)
  return
 mount.call(source)
 await get_tree().process_frame
 await get_tree().process_frame
 if is_instance_valid(screen) and activity_veil==screen:
  activity_veil=null
  end_loading(screen)

func _is_current_loader(reference:WeakRef)->bool:
 var target:Variant=reference.get_ref()
 return target!=null and activity_veil==target

func _cancel_activity_load(return_to_screen:=true)->void:
 var screen:=activity_veil
 activity_veil=null
 end_loading(screen)
 if not return_to_screen:return
 if activity_return=="home" and is_instance_valid(home_room):
  mode="home"
  home_room.show()
  home_room.set_suspended(false)
 elif activity_return=="inventory":view.inventory_panel()
 else:resume()

func _open_chess()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or not home_room._chess_near():return
 _load_activity("res://scripts/chess/room.gd","Шахматная комната",_mount_chess)

func _mount_chess(script:GDScript)->void:
 mode="chess"
 chess_room=script.new()
 chess_room.setup(self,home_room.avatar_on_screen())
 chess_room.closed.connect(_return_from_chess,CONNECT_DEFERRED)
 view.panel.add_child(chess_room)

func _return_from_chess()->void:
 if not is_instance_valid(chess_room):return
 chess_room.get_parent().remove_child(chess_room)
 chess_room.queue_free();chess_room=null
 mode="home"
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func _open_go()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or not home_room._go_near():return
 _load_activity("res://scripts/go/room.gd","Комната го",_mount_go)

func _mount_go(script:GDScript)->void:
 mode="go"
 go_room=script.new()
 go_room.setup(self,home_room.avatar_on_screen())
 go_room.closed.connect(_return_from_go,CONNECT_DEFERRED)
 view.panel.add_child(go_room)

func _return_from_go()->void:
 if not is_instance_valid(go_room):return
 go_room.get_parent().remove_child(go_room)
 go_room.queue_free();go_room=null
 mode="home"
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func _open_twenty_one()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or not home_room._twenty_one_near():return
 _load_activity("res://scripts/twenty_one/room.gd","Карточный салон",_mount_twenty_one)

func _mount_twenty_one(script:GDScript)->void:
 mode="twenty_one"
 twenty_one_room=script.new()
 twenty_one_room.setup(self,home_room.avatar_on_screen())
 twenty_one_room.closed.connect(_return_from_twenty_one,CONNECT_DEFERRED)
 view.panel.add_child(twenty_one_room)

func _return_from_twenty_one()->void:
 if not is_instance_valid(twenty_one_room):return
 twenty_one_room.get_parent().remove_child(twenty_one_room)
 twenty_one_room.queue_free();twenty_one_room=null
 mode="home"
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func _open_billiards()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or not home_room._billiards_near():return
 _load_activity("res://scripts/billiards/room.gd","Бильярдная",_mount_billiards)

func _mount_billiards(script:GDScript)->void:
 home_room.hide()
 mode="billiards"
 billiards_room=script.new()
 billiards_room.setup(self,home_room.avatar_on_screen())
 billiards_room.closed.connect(_return_from_billiards,CONNECT_DEFERRED)
 view.panel.add_child(billiards_room)

func _return_from_billiards()->void:
 if not is_instance_valid(billiards_room):return
 billiards_room.get_parent().remove_child(billiards_room)
 billiards_room.queue_free();billiards_room=null
 mode="home"
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func _open_kitchen()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or not home_room._kitchen_near():return
 _load_activity("res://scripts/kitchen/room.gd","Кухня",_mount_kitchen)

func _mount_kitchen(script:GDScript)->void:
 home_room.hide()
 mode="kitchen"
 kitchen_room=script.new()
 kitchen_room.setup(self,home_room.avatar_on_screen(),kitchen_sim)
 kitchen_sim=kitchen_room.sim
 kitchen_room.closed.connect(_return_from_kitchen,CONNECT_DEFERRED)
 view.panel.add_child(kitchen_room)
 if kitchen_room.has_method("setup_intellectual"):
  var venue_id:="home:kitchen:"+residence_id if not residence_id.is_empty() else "home:kitchen:"+str(hash(level.home_site))
  var purse:Array=[func()->int:return money,func(delta:int)->bool:
   if money+delta<0:return false
   money+=delta;update_hud();return true]
  kitchen_room.setup_intellectual(inventory.intellectual_games,venue_id,purse,inventory)
  if not inventory.intellectual_selected.is_empty():kitchen_room.select_intellectual_item(inventory.intellectual_selected)

func _return_from_kitchen()->void:
 if not is_instance_valid(kitchen_room):return
 kitchen_room.get_parent().remove_child(kitchen_room)
 kitchen_room.queue_free();kitchen_room=null
 mode="home"
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func _open_book_library(at_shelf:bool=false,selected_book:String="")->void:
 if mode not in ["home","inventory"] or is_instance_valid(book_library):return
 if at_shelf and (mode!="home" or not is_instance_valid(home_room) or not home_room._bookshelf_near()):return
 if not at_shelf and inventory.book_marks.is_empty():return
 book_library_return=mode
 book_library_from_shelf=at_shelf
 book_library_selected=selected_book
 if mode=="home":
  home_room.set_suspended(true)
  home_room.hide()
 else:view.clear_panel()
 controls.reset()
 mode="book_library"
 book_library=load("res://scripts/books/library.gd").new()
 book_library.setup(inventory,at_shelf,selected_book)
 book_library.closed.connect(_close_book_library,CONNECT_DEFERRED)
 book_library.read_requested.connect(_read_from_library,CONNECT_DEFERRED)
 view.panel.add_child(book_library)

func _read_from_library(id:String)->void:
 if mode!="book_library":return
 _close_book_library()
 _open_book(id,true)

func _remove_book_library()->void:
 if is_instance_valid(book_library):
  book_library.get_parent().remove_child(book_library)
  book_library.queue_free()
 book_library=null

func _close_book_library()->void:
 if mode!="book_library":return
 _remove_book_library()
 if book_library_return=="home" and is_instance_valid(home_room):
  mode="home"
  home_room.show()
  home_room.set_suspended(false)
 else:view.inventory_panel()

func _open_book(id:String,from_library:bool=false)->void:
 if mode not in ["playing","inventory","home"] or not inventory.owns_book(id) or is_instance_valid(book_reader):return
 if not is_instance_valid(player) or player.dead or inventory.reviving>0:return
 if mode=="home" and (not is_instance_valid(home_room) or home_room.editing or home_room.suspended or is_instance_valid(home_shop)):return
 var pages:=ReadingCatalog.pages(id)
 if pages.is_empty():return
 book_return=mode
 book_return_to_library=from_library
 book_library_selected=id if from_library else ""
 _load_activity("res://scripts/books/portable_reader.gd","Книга",_mount_book.bind(id,pages))

func _mount_book(script:GDScript,id:String,pages:Array[String])->void:
 if book_return=="home":
  home_room.hide()
 else:view.clear_panel()
 mode="reading"
 book_reader=script.new()
 book_reader.process_mode=Node.PROCESS_MODE_ALWAYS
 book_reader.setup(id,ReadingCatalog.ITEMS[id].title,pages,inventory.book_page(id),work_board.book_reading())
 book_reader.effects_muted=sound.muted
 var source_book=id if id.begins_with("b.") else "b."+id
 if not ReadingCatalog.is_rich(id):social_sources.reader_shown(source_book,pages.size(),inventory.book_page(id))
 book_reader.progress_changed.connect(work_board.book_write_reading)
 book_reader.exercise_requested.connect(_intellectual_exercise)
 book_reader.changed.connect(func(page:int):
  inventory.mark_book(id,page)
  if not ReadingCatalog.is_rich(id) and is_instance_valid(book_reader) and book_reader._reading:social_sources.spread_committed(source_book,page))
 book_reader.closed.connect(_close_book.bind(id),CONNECT_DEFERRED)
 view.panel.add_child(book_reader)
 if not ReadingCatalog.is_rich(id) and optional_social_quiz.by_book.has(source_book):
  var quiz_ui=preload("res://scripts/social_dialogue/quiz_control.gd").new()
  quiz_ui.name="OptionalQuestions";book_reader.add_child(quiz_ui)
  var revealed_last:=func()->bool:return is_instance_valid(book_reader) and book_reader._reading and social_sources.can_confirm_finished(source_book)
  var confirm_read:=func()->void:
   if revealed_last.call():social_sources.confirm_finished(source_book)
  quiz_ui.setup(social_dialogue,optional_social_quiz,source_book,revealed_last,confirm_read)
  book_reader.revealed.connect(quiz_ui.refresh)
  book_reader.changed.connect(func(_page):quiz_ui.refresh())

func _remove_book_reader()->void:
 social_sources.leave_reader()
 if is_instance_valid(book_reader):
  book_reader.get_parent().remove_child(book_reader)
  book_reader.queue_free()
 book_reader=null

func _close_book(page:int,id:String)->void:
 if mode!="reading" or not is_instance_valid(book_reader):return
 inventory.mark_book(id,page)
 _remove_book_reader()
 var reopen:=book_return_to_library
 book_return_to_library=false
 if book_return=="home" and is_instance_valid(home_room):
  mode="home"
  home_room.show()
  home_room.set_suspended(false)
 elif book_return=="inventory":view.inventory_panel()
 else:resume()
 if reopen:_open_book_library(book_library_from_shelf,book_library_selected)

func _open_jigota()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop) or is_instance_valid(jigota_trial):return
 if not home_room._jigota_near():return
 _load_activity("res://scripts/jigota/trial.gd","Джиготная",_mount_jigota)

func _mount_jigota(script:GDScript)->void:
 mode="jigota"
 jigota_trial=script.new()
 jigota_trial.setup(self,jigota_seed_rng.randi(),home_room.avatar_on_screen())
 jigota_trial.finished.connect(_return_from_jigota,CONNECT_DEFERRED)
 view.panel.add_child(jigota_trial)

func _return_from_jigota(won:bool,exhausted:=false)->void:
 if not is_instance_valid(jigota_trial):return
 jigota_trial.get_parent().remove_child(jigota_trial)
 jigota_trial.queue_free();jigota_trial=null
 mode="home"
 if won:jigota_charge.refill()
 if is_instance_valid(home_room):
  home_room.set_suspended(false)
  home_room.return_from_jigota(won,exhausted)

func _open_home_computer()->void:
 if mode!="home" or not is_instance_valid(home_room) or is_instance_valid(home_shop):return
 home_room.set_suspended(true)
 home_room.hide()
 home_shop=load("res://scripts/home/shop.gd").new()
 home_shop.setup(self,home_state)
 home_shop.closed.connect(_close_home_computer)
 home_shop.edit_requested.connect(func():
  _close_home_computer()
  home_room.enter_editor())
 view.panel.add_child(home_shop)

func _close_home_computer()->void:
 if not is_instance_valid(home_shop):return
 home_shop.get_parent().remove_child(home_shop)
 home_shop.queue_free();home_shop=null
 if is_instance_valid(home_room):
  home_room.show()
  home_room.set_suspended(false)

func home_back()->void:
 if mode!="home":return
 if is_instance_valid(home_shop):_close_home_computer();return
 if is_instance_valid(home_room) and home_room.has_method("handle_back"):
  if home_room.handle_back():return
 _close_home()

func _close_home()->void:
 _end_doorway_pursuit()
 _return_from_billiards()
 _return_from_kitchen()
 _return_from_go()
 _return_from_twenty_one()
 _return_from_chess()
 _close_home_computer()
 if is_instance_valid(home_room):
  home_room.get_parent().remove_child(home_room)
  home_room.queue_free();home_room=null
  if is_instance_valid(strategy):strategy.strategic_clock+=separated_clock
  separated_clock=0.0
 if is_instance_valid(world):world.process_mode=world_process_before_home
 if is_instance_valid(display):display.viewport.render_target_update_mode=render_before_home
 resume()

func home_snapshot()->Dictionary:
 var data:Dictionary={"site":level.home_site.duplicate(true),"interior":home_state.snapshot()}
 if not residence_id.is_empty():
  data.residence_id=residence_id
  if mode=="home" and is_instance_valid(home_room):
   data.standing=home_room.avatar
   data.facing=home_room.direction
 if kitchen_sim!=null:data.kitchen=kitchen_sim.save_snapshot()
 if is_instance_valid(personal_car):
  var ride:=personal_car.snapshot()
  if not ride.is_empty():data.owned_car=ride
 return data

func restore_home_location(data:Dictionary)->void:
 if residence_id.is_empty() or not data.has("standing"):return
 enter_home()
 if is_instance_valid(home_room):
  home_room.restore_standing(data.standing,data.get("facing",Vector2.DOWN))

func save_home()->void:
 if disposable_job_world or mode!="home":return
 var result=preload("res://scripts/investigation/save_store.gd").new().save_game(self)
 if is_instance_valid(home_room) and home_room.has_method("show_status"):
  home_room.show_status("Дом и игра сохранены" if result==OK else "Не удалось сохранить: "+error_string(result))

func purchase(item):
 var now=Time.get_ticks_msec()
 if now-purchase_time<180:return
 purchase_time=now
 var message=Trade.buy(self,item);view.shop(message)
func compass(delta:Vector2)->String:
 if delta.length()<100:return "NEARBY"
 var horizontal="E" if delta.x>0 else "W"
 var vertical="S" if delta.y>0 else "N"
 if absf(delta.x)<absf(delta.y)*.4:return vertical
 if absf(delta.y)<absf(delta.x)*.4:return horizontal
 return vertical+horizontal
func draw_effects():
 var coin_texture=assets.get_texture("coin") if not coins.is_empty() else null
 for c in coins:
  if coin_texture and visible_actor(c):effects.draw_texture_rect(coin_texture,Rect2(c-Vector2(10,10),Vector2(20,20)),false)
 var smoke_texture=assets.get_texture("fx_smoke") if not particles.is_empty() else null
 for p in particles:
  if not visible_actor(p.p):continue
  if p.has("smoke"):
   var size=16+(1-p.life)*16
   if smoke_texture:effects.draw_texture_rect(smoke_texture,Rect2(p.p-Vector2.ONE*size/2,Vector2.ONE*size),false,Color(1,1,1,p.life*.6))
  else:effects.draw_line(p.p,p.p-p.v*.025,p.c,2)
 var impact_texture=assets.get_texture("fx_impact") if not explosions.is_empty() else null
 for explosion in explosions:
  if not visible_actor(explosion.p):continue
  var t=explosion.age/.4
  var size=(38 if explosion.has("impact") else 90)*(1+t*.4)
  if impact_texture:effects.draw_texture_rect(impact_texture,Rect2(explosion.p-Vector2.ONE*size/2,Vector2.ONE*size),false,Color(1,1,1,1-t))
  effects.draw_arc(explosion.p,8+t*62,0,TAU,32,Color(1,.78,.4,1-t),4*(1-t)+1)
func draw_aim_indicator():
 aim_indicator.draw_arc(Vector2.ZERO,7,0,TAU,16,Color(.8,.9,.7,.45),1)
func set_player_look(value:Variant)->void:
 player_look_id=value if FamilyLooks.valid_id(value) else CLASSIC_LOOK
 if is_instance_valid(player):player.apply_player_look(player_look_id)
 if is_instance_valid(view):view.hud.set_player_portrait(player_look_id)

func draw_player_look()->int:
 # Directional-art pilot: lock only NEW rolls. Existing saves/wheel library remain valid.
 return CLASSIC_LOOK

func open_new_game()->void:
 # New characters currently use a single fully supported directional look.
 if mode!="menu" or is_instance_valid(roulette) or not is_instance_valid(level):return
 pending_look_id=draw_player_look()
 if Residences.available(level.model):
  _show_residence_picker()
  return
 if elapsed>.01:
  var chosen_look:=pending_look_id
  start_level(world_seed,level.model.generation)
  pending_look_id=chosen_look
 set_player_look(pending_look_id)
 pending_look_id=0
 jigota_charge.refill()
 resume()

func _show_residence_picker()->void:
 var picker=preload("res://scripts/home/residence_picker.gd").new()
 picker.selected.connect(_confirm_residence)
 picker.cancelled.connect(close_residence_picker)
 show_screen("residence")
 view.panel.add_child(picker)

func open_family_roulette()->void:
 if mode!="menu" or is_instance_valid(roulette):return
 var screen_script=load("res://scripts/systems/family_roulette.gd")
 if not screen_script:return
 roulette=screen_script.new()
 # Ignore a stale pending outcome from a cancelled pre-pilot roll.
 pending_look_id=draw_player_look()
 roulette.winner_id=pending_look_id
 roulette.mute_sfx=sound.muted
 roulette.confirmed.connect(_confirm_family_look)
 roulette.cancelled.connect(close_family_roulette)
 show_screen("family_roulette")
 view.panel.add_child(roulette)

func _confirm_family_look(look_id:int)->void:
 if mode!="family_roulette" or not is_instance_valid(roulette) or look_id!=roulette.winner_id:return
 if Residences.available(level.model):
  pending_look_id=look_id
  _remove_family_roulette()
  _show_residence_picker()
  return
 set_player_look(look_id)
 jigota_charge.refill()
 pending_look_id=0
 _remove_family_roulette()
 resume()

func close_residence_picker()->void:
 if mode=="residence":show_screen("menu")

func _confirm_residence(id:String)->void:
 if mode!="residence":return
 var deed:=Residences.site(level.model,id)
 if deed.is_empty():return
 var look:=pending_look_id
 pending_look_id=0
 if elapsed>.01 or not residence_id.is_empty():
  start_level(world_seed,12,false,{"residence_id":id})
  if residence_id!=id or not is_instance_valid(player):return
 else:
  residence_id=id
  level.replace_home_location(deed)
  Residences.furnish(home_state,id)
 set_player_look(look)
 jigota_charge.refill()
 player.position=deed.door
 level.stream_at(deed.door,true)
 camera.reset_smoothing()
 camera.force_update_scroll()
 resume()
 enter_home()
 if is_instance_valid(home_room):
  home_room.restore_standing(home_room.cell_center(Residences.START),Vector2.DOWN)

func _remove_family_roulette()->void:
 if is_instance_valid(roulette):
  roulette.get_parent().remove_child(roulette)
  roulette.queue_free()
  roulette=null

func close_family_roulette()->void:
 if mode!="family_roulette":return
 _remove_family_roulette()
 show_screen("menu")

func show_screen(next_mode):
 if next_mode!="jobs":end_guard_world_isolation()
 _cancel_hud_gestures()
 mode=next_mode;controls.reset();view.screen(mode)
func restart():
 if death_presentation_active():return
 if mode=="dead" and is_instance_valid(strategy):strategy.respawn()
 elif mode=="victory":
  trump.visual.modulate.a=1;resume()
 else:start_level();view.panel.hide()
var preserved_panel:Control
var previous_room:=""
func field_menu(callback:Callable)->void:
 _cancel_hud_gestures()
 if not uses_shared_hud():
  callback.call();return
 previous_room=mode
 preserved_panel=view.panel
 preserved_panel.hide()
 preserved_panel.process_mode=Node.PROCESS_MODE_DISABLED
 view.panel=Control.new()
 view.panel.theme=preserved_panel.theme
 view.add_child(view.panel)
 controls.reset()
 mode="playing"
 callback.call()

func resume():
 if death_presentation_active():return
 end_guard_world_isolation()
 _cancel_hud_gestures()
 view._shell_claims_back=false
 if view._atlas_owns_back:view._restore_back_after_atlas.call_deferred()
 if view.is_dossier_open():view.dismiss_dossier()
 if mode=="map":view.close_live_atlas()
 if is_instance_valid(preserved_panel):
  view.panel.queue_free()
  view.panel=preserved_panel
  preserved_panel=null
  view.panel.process_mode=Node.PROCESS_MODE_INHERIT
  view.panel.show()
  if is_instance_valid(merchant):merchant.talking=false
  mode=previous_room;previous_room="";view.map_open=false;controls.reset()
  return
 if administration_open:
  _return_to_administration();return
 trade_from_building=""
 controls.reset();
 if is_instance_valid(merchant):merchant.talking=false
 mode="playing";view.map_open=false;view.panel.hide()
func update_hud():
 if is_instance_valid(view) and is_instance_valid(player):view.refresh_values()

func save_game():
 if disposable_job_world or view.test_courier or death_presentation_active():return
 if not level.model.district_preview.is_empty():
  view.notice("Test district: campaign saves are not changed.");return
 var result=preload("res://scripts/investigation/save_store.gd").new().save_game(self)
 if result==OK:view.toast("Игра сохранена")
 else:view.notice("Не удалось сохранить: "+error_string(result))
func load_campaign_districts():
 load_game(true)
func load_game(use_district_slot:bool=false):
 if disposable_job_world or view.test_courier or death_presentation_active():return
 var store=preload("res://scripts/investigation/save_store.gd").new()
 var generation:int=level.model.generation
 var slot:String=store.PATH
 if generation==12:slot=store.fixed_path_for(level.model)
 elif generation==11:slot=store.WORLD_10X_PATH
 elif generation==10:slot=store.DISTRICT_LARGE_TEST_PATH
 elif generation==9:slot=store.DISTRICT_PLAN_PATH
 elif use_district_slot or generation==8:slot=store.DISTRICT_STREETS_PATH
 elif generation==7:slot=store.DISTRICT_PATH
 var result=store.load_game(self,slot)
 if use_district_slot and generation<9 and result==ERR_FILE_NOT_FOUND:result=store.load_game(self,store.DISTRICT_PATH)
 if result==OK and mode=="home" and is_instance_valid(home_room):home_room.show_status("Игра загружена")
 elif result==OK:
  if mode=="menu" or mode=="paused":resume()
  view.toast("Сохранение загружено")
 else:view.notice("Не удалось загрузить: "+error_string(result))

func nearby_service():
 for chunk in level.loaded.values():
  for building in chunk.data.buildings:
   if building.type in ["tavern","shop","workshop"] and player.position.distance_to(level.model.civilians.door(building))<95:return building
 return {}

func bind_keeper():
 var chosen={};var distance=INF
 for p in level.model.investigation.people.values():
  if p.get("service","")!="tavern":continue
  var d=p.position.distance_to(level.model.tavern.position)
  if d<distance:distance=d;chosen=p
 if chosen.is_empty():return
 keeper.case_id=chosen.id;keeper.position=chosen.position;keeper.configure_person(chosen);keeper.visible=chosen.alive;merchant=keeper
 for chunk in level.loaded.values():
  for npc in chunk.npcs.duplicate():
   if is_instance_valid(npc) and npc.case_id==chosen.id:npc.queue_free();chunk.npcs.erase(npc)

func set_immortal(value:bool):
 immortal=value
 if value:
  inventory.reviving=0.0;player.hp=player.max_hp;player.dead=false;player.collision_layer=2;player.collision_mask=7
 update_hud()
func grant_test_money():
 test_money=true;money=1000000;update_hud()

func _intellectual_exercise(exercise:Dictionary)->void:
 var registry=preload("res://scripts/intellectual/shared/registry.gd")
 var store_api=preload("res://scripts/intellectual/shared/store.gd")
 var game_id:=String(exercise.get("game",""))
 var row:Dictionary=registry.row(game_id)
 if row.is_empty() or not exercise.get("options",{}) is Dictionary:return
 var data:Dictionary=inventory.intellectual_games
 var record:Dictionary={}
 var key:="exercise:"+game_id+":"+String(exercise.get("variant",""))+":"+str(int(exercise.get("seed",0)))+":"+str(hash(exercise.get("options",{})))
 for r:Dictionary in data.instances.values():
  if r.get("exercise_key","")==key:record=r;break
 if record.is_empty():
  record=store_api.create(data,"practice",key,game_id,int(exercise.get("seed",0)))
  if record.is_empty():return
  record.exercise_key=key;record.initial_variant=String(exercise.get("variant",""));record.initial_options=exercise.options.duplicate(true) if exercise.has("options") else {}
  store_api.move(data,record.id,"inventory","")
 if record.location!="inventory":
  view.toast("Упражнение уже размещено на игровой поверхности.");return
 inventory.intellectual_selected=String(record.id)
 view.toast("Упражнение выбрано: "+String(row.title)+". Разместите на рабочей поверхности.")
