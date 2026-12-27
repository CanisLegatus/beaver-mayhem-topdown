extends Control
signal closed
signal sail_requested(data:Dictionary)
signal shore_exit_requested(port_id:String)
const MaterialFit=preload("res://scripts/jobs/port_hub/skin.gd")
const CityLink=preload("res://scripts/jobs/port_hub/city_link.gd")
const Books=preload("res://scripts/books/catalog.gd")
const NAV_BOOK_PRICE:=24
const Touch=preload("res://scripts/systems/first_person_touch.gd")
const WALK_SPEED:=2.40
const Economy=preload("res://scripts/jobs/port_hub/economy.gd")
const Apartment=preload("res://assets/jobs/port_hub/terminal-floor.glb")
const PublicConcourse=preload("res://assets/jobs/port_hub/terminal-concourse.glb")
const Waterfront=preload("res://scripts/jobs/port_hub/waterfront.gd")
const LobbyFitout=preload("res://assets/jobs/port_hub/lobby-fitout.glb")
const SeaResident=preload("res://scripts/jobs/port_hub/tidefolk.gd")
const TideRooms={
 0:preload("res://assets/jobs/port_hub/tide-records.glb"),
 1:preload("res://assets/jobs/port_hub/tide-records.glb"),
 2:preload("res://assets/jobs/port_hub/tide-hatchery.glb"),
 4:preload("res://assets/jobs/port_hub/tide-commons.glb"),
 5:preload("res://assets/jobs/port_hub/tide-guard.glb")
}
const MarketFitout=preload("res://assets/jobs/port_hub/market-dressing.glb")
const VaultFitout=preload("res://assets/jobs/port_hub/vault-fitout.glb")
const Leaf=preload("res://assets/jobs/port_hub/terminal-door.glb")
const Cab=preload("res://assets/jobs/port_hub/elevator.glb")
const WallCap=preload("res://assets/jobs/port_hub/wall-cap.glb")
const Horizon=preload("res://scripts/jobs/port_hub/horizon_fill.gd")
const DockWater=preload("res://scripts/jobs/port_hub/shore_water.gd")
const MODULES={"market":preload("res://assets/jobs/port_hub/market.glb"),"counter":preload("res://assets/jobs/port_hub/counter.glb"),"office":preload("res://assets/jobs/port_hub/office.glb"),"waiting":preload("res://assets/jobs/port_hub/waiting.glb"),"warehouse":preload("res://assets/jobs/port_hub/warehouse.glb"),"cult":preload("res://assets/jobs/port_hub/cult.glb")}
const LEVELS=["Цоколь · Приливный архив","1 · Рыбный рынок и причал","2 · Верфь и снабжение","3 · Пассажирский терминал","4 · Грузовая служба","5 · Капитаны и контракты","6 · Лоцманская и метеослужба","7 · Администрация","8 · Диспетчерская"]
const ROOMS=[
 ["Чертёжная донных мер","Хранилище раковин","Выводок в рассоле","Капелла Устья","Палата приливного совета","Смотрители Врат"],
 ["Рыбный рынок","Касса аукциона","Коптильный склад","Ведомость причалов","Холодный склад","Контора рыбацкой артели"],
 ["Магазин снастей","Верфь","Мастерская механиков","Выдача топлива","Морской склад","Кабинет мастера"],
 ["Кассы","Зал ожидания","Багаж","Пассажирская служба","Смотровая гавани","Комната экипажей"],
 ["Терминал рефрижераторов","Таможня","Склад деклараций","Кабинет диспетчера","Транзитный склад","Охрана терминала"],
 ["Рыболовные контракты","Капитанская","Архив рейсов","Комната судовладельцев","Распределение экипажей","Бюро квот"],
 ["Служба лоцманов","Картографическая","Вахта погоды","Связь","Хранилище навигационных знаков","Читальный зал"],
 ["Администрация","Кабинет начальника порта","Архив порта","Совет гавани","Служба охраны труда","Служба судового реестра"],
 ["Диспетчерская","Служба контроля движения","Радиорубка","Наблюдатели","Комната аварийных экипажей","Вахта"]
]
const SPECIAL={6:"market",13:"shipyard",12:"gear",15:"fuel",24:"cargo",30:"contract"}
const HEIGHT:=3.84
const CORRIDOR:=2.46
const CAB_Z:=12.24
const LEAF_SWINGS:=1.52
const STAFF_NAMES=["Марта Скобина","Илья Озеров","Нина Волнорез","Яков Причальный","Леся Мелованная","Егор Бакен","Саша Вахтенный","Кира Буксир","Аким Лотов"]
const FOLK_NAMES=["Тая Створова","Павел Волнорез","Мария Плотва","Антон Канат","Дарья Мачта","Иван Киль","Арина Шуруп","Олег Стальной","Алла Докова"]
var game:Node
var vp:SubViewport
var surface:TextureRect
var world:Node3D
var body:CharacterBody3D
var eye:Camera3D
var pier:Node3D
var stage:Node3D
var terminal_facade:Node3D
var lift:Node3D
var inner_leaf:Node3D
var door_rows:Array[Dictionary]=[]
var actor_rows:Array[Dictionary]=[]
var economy=Economy.new()
var world_env:WorldEnvironment
var optical_sky:Node3D
var dock_water:MeshInstance3D
var weather_provider:Callable
var sunlight:DirectionalLight3D
var foot:AudioStreamPlayer3D
var foley:AudioStreamPlayer3D
var bed:AudioStreamPlayer
var floor_no:=1
var arriving:=1
var moving:=false
var cab_open:=true
var age:=0.
var walk_cycle:=0.
var yaw:=0.
var pitch:=0.
var touch:=Touch.new()
var view_previous:=Vector3.ZERO
var view_current:=Vector3.ZERO
var eye_bob:=0.
var view_target_bob:=0.
var input_paused:=false
var cross:Label
var full_frame:=Rect2(Vector2.ZERO,Vector2(960,540))
var hud:Label
var status:Label
var action:Button
var pane:PanelContainer
var contextual:Dictionary={}
var voyage:Node
var launched:=false
var berth_pots:Array=[]
var berth_clock:=0.
var session_state:Dictionary={}
var foot_count:=0
var cabin_light:OmniLight3D
var current_sound_key:=""
var light_is_outside:=false
var paused_nav:=false
var collision_total:=0
var room_open_states:Dictionary={}
var campaign_owner:Node
var local_book_marks:Dictionary={}
var marine_reader:Control
var city_bridge
const CAMPAIGN_KEY:=&"north_harbor_preview_session"

func bind_campaign(owner:Node,world_state,zone_id:String)->bool:
 # Only scene-session state; serialization is an explicit host decision.
 # Old campaign saves have no naval fields and are not rewritten by a visit.
 if not is_instance_valid(owner) or not (owner.get("money") is float or owner.get("money") is int):return false
 var state:Variant=owner.get_meta(CAMPAIGN_KEY,{})
 if not state is Dictionary or not state.has("economy"):
  state={"economy":economy,"pots":[],"doors":{},"sea_clock":0.}
  owner.set_meta(CAMPAIGN_KEY,state)
 economy=state.economy;berth_pots=state.pots;room_open_states=state.doors
 session_state=state;berth_clock=float(state.get("sea_clock",0.))
 campaign_owner=owner
 _pull_wallet()
 city_bridge=CityLink.new()
 if city_bridge.bind(world_state,zone_id):
  economy.route_id=zone_id;economy.city_reader=city_bridge.stock;economy.city_settler=city_bridge.settle
  return true
 return false

func _pull_wallet()->void:
 if is_instance_valid(campaign_owner):economy.wallet=maxi(0,int(campaign_owner.get("money")))

func _navigation_inventory():
 if is_instance_valid(campaign_owner):return campaign_owner.get("inventory")
 return null

func _owns_navigation()->bool:
 var bag=_navigation_inventory()
 return bag.owns_book(Books.NAVIGATION) if bag!=null else local_book_marks.has(Books.NAVIGATION)

func _buy_navigation()->bool:
 _pull_wallet()
 if _owns_navigation() or economy.wallet<NAV_BOOK_PRICE:return false
 var bag=_navigation_inventory()
 if bag!=null:
  if not bag.take_book(Books.NAVIGATION):return false
 else:local_book_marks[Books.NAVIGATION]=0
 economy.wallet-=NAV_BOOK_PRICE
 if is_instance_valid(campaign_owner):campaign_owner.set("money",campaign_owner.get("money")-NAV_BOOK_PRICE)
 economy.report="Учебник приобретён. Он остаётся в инвентаре."
 return true

func _remember_navigation(page:int)->void:
 var bag=_navigation_inventory()
 if bag!=null:bag.mark_book(Books.NAVIGATION,page)
 else:local_book_marks[Books.NAVIGATION]=page

func _read_navigation()->bool:
 if not _owns_navigation() or is_instance_valid(marine_reader):return false
 var pages:=Books.pages(Books.NAVIGATION)
 if pages.is_empty():return false
 var bag=_navigation_inventory()
 var page:int=bag.book_page(Books.NAVIGATION) if bag!=null else int(local_book_marks.get(Books.NAVIGATION,0))
 _close_pane()
 touch.reset()
 paused_nav=true
 marine_reader=load("res://scripts/books/reader.gd").new()
 marine_reader.setup(Books.ITEMS[Books.NAVIGATION].title,pages,page,Books.NAVIGATION)
 marine_reader.changed.connect(_remember_navigation)
 marine_reader.closed.connect(_close_navigation,CONNECT_DEFERRED)
 add_child(marine_reader)
 return true

func _close_navigation(page:int)->void:
 _remember_navigation(page)
 if is_instance_valid(marine_reader):
  remove_child(marine_reader);marine_reader.queue_free();marine_reader=null
 paused_nav=false
 _trade("gear")

func _trade_call(cb:Callable,kind:String)->void:
 _pull_wallet()
 var previous:int=economy.wallet
 cb.call()
 if is_instance_valid(campaign_owner) and economy.wallet!=previous:
  campaign_owner.set("money",campaign_owner.get("money")+economy.wallet-previous)
 _trade(kind)

func begin(owner:Node,_host:Control,_job:="port_hub")->void:
 game=owner
 set_physics_process(false)
 size=Vector2(960,540);mouse_filter=Control.MOUSE_FILTER_IGNORE
 vp=SubViewport.new();vp.own_world_3d=true;vp.audio_listener_enable_3d=true;vp.size=Vector2i(size);vp.msaa_3d=Viewport.MSAA_2X;vp.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE;add_child(vp)
 surface=TextureRect.new();surface.texture=vp.get_texture();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;surface.size=size;add_child(surface);surface.gui_input.connect(_gesture)
 touch.install(self)
 var resolution="res://scripts/systems/scene_resolution.gd"
 if ResourceLoader.exists(resolution):load(resolution).watch(surface,vp,false,Viewport.MSAA_2X)
 world=Node3D.new();vp.add_child(world)
 world_env=WorldEnvironment.new();world_env.environment=Environment.new();world_env.environment.background_mode=Environment.BG_COLOR;world_env.environment.background_color=Color("#334d5b");world_env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world_env.environment.ambient_light_color=Color("#cfd0c8");world_env.environment.ambient_light_energy=.55;world.add_child(world_env)
 pier=Waterfront.mount_quay(world,Vector3.UP*HEIGHT)
 terminal_facade=Waterfront.mount_terminal(pier)
 terminal_facade.hide();Waterfront.mount_workboat(pier)
 _collision(pier)
 _solid(pier,Vector3(0,-.18,-16.5),Vector3(5.7,.32,12.5))
 _solid(pier,Vector3(0,1.1,-23),Vector3(5.7,2.1,.10))
 for x in [-2.80,2.80]:_solid(pier,Vector3(x,.81,-17.28),Vector3(.10,1.62,13.55))
 sunlight=DirectionalLight3D.new();sunlight.rotation_degrees=Vector3(-32.,35.,0.);sunlight.light_color=Color("#dbedf8");sunlight.light_energy=0.0;world.add_child(sunlight)
 var sky_path:="res://scripts/atmosphere/renderer.gd"
 if ResourceLoader.exists(sky_path):
  optical_sky=load(sky_path).new()
  world.add_child(optical_sky);optical_sky.position.y=HEIGHT
  optical_sky.setup(false);optical_sky.update_reference(.97,12.0);optical_sky.apply_atmosphere(.08,0.,.55,12.)
  optical_sky.refresh_clouds_now()
  var continuation:=Horizon.new();world.add_child(continuation);continuation.position.y=HEIGHT;continuation.build()
  sunlight.look_at_from_position(optical_sky.solar_vector,Vector3.ZERO,Vector3.UP)
  sunlight.light_color=optical_sky.surface_light
  sunlight.light_energy=.0
 _pier_water()
 lift=Cab.instantiate();world.add_child(lift);lift.position=Vector3(0,HEIGHT,CAB_Z)
 _collision(lift)
 _solid(lift,Vector3(0,-.10,0),Vector3(3.63,.19,3.62))
 _solid(lift,Vector3(0,1.46,1.81),Vector3(3.65,2.9,.15))
 for x in [-1.82,1.82]:_solid(lift,Vector3(x,1.46,0),Vector3(.14,2.9,3.65))
 inner_leaf=_leaf(lift,Vector3(-.88,0,-1.85),0.)
 inner_leaf.position.x=-1.87
 var right:=_leaf(lift,Vector3(.88,0,-1.85),PI)
 right.name="RightLeaf";right.position.x=1.87
 cabin_light=_lamp(lift,Vector3(0,2.6,.25),Color("#fff0bb"),1.15,5.)
 body=CharacterBody3D.new();body.floor_snap_length=.25;world.add_child(body);body.position=Vector3(0,HEIGHT+.02,-9.6)
 var shape:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.24;cap.height=1.55;shape.shape=cap;shape.position.y=.79;body.add_child(shape)
 eye=Camera3D.new();world.add_child(eye);eye.near=.04;eye.far=170.;eye.fov=65.;eye.current=true
 foot=AudioStreamPlayer3D.new();body.add_child(foot);foot.volume_db=-14.
 foley=AudioStreamPlayer3D.new();lift.add_child(foley);foley.volume_db=-9.
 bed=AudioStreamPlayer.new();add_child(bed);bed.volume_db=-20.
 _build_floor(1)
 hud=_label("",Vector2(17,11),19);status=_label("",Vector2(17,42),15)
 _button("Уйти",Rect2(851,9,92,42),back)
 action=_button("",Rect2(669,470,269,51),_interact);action.hide()
 cross=_label("·",Vector2(476,258),18);cross.modulate.a=.78
 # The surface entry opens onto the terminal's public concourse; the
 # physical nav start is unchanged or reused when the vessel returns.
 if is_instance_valid(campaign_owner):yaw=PI
 view_previous=body.position;view_current=body.position
 _camera_pose(body.position)
 set_physics_process(true)
 set_process(true)

func _pier_water()->void:
 dock_water=DockWater.new();pier.add_child(dock_water);dock_water.position=Vector3(0,-.96,0)
 dock_water.setup(optical_sky.solar_vector if is_instance_valid(optical_sky) else Vector3(.3,.4,.7),Color("#8da7aa"))

func _collision(root:Node3D)->void:
 var meshes:=root.find_children("*","MeshInstance3D",true,false)
 for item:MeshInstance3D in meshes:
  # Glass fixtures and trim are detailed visual mesh only; preserve the real
  # bearing walls, furniture silhouette, deck and named leaf collisions.
  var name_lower:=String(item.name).to_lower()
  if not (name_lower.begins_with("col") or "foundation" in name_lower):continue
  item.create_trimesh_collision();collision_total+=1

func _solid(parent:Node3D,p:Vector3,s:Vector3)->StaticBody3D:
 var b:=StaticBody3D.new();parent.add_child(b);b.position=p
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=s;c.shape=shape;b.add_child(c);collision_total+=1
 return b

func _leaf(parent:Node3D,p:Vector3,angle:float)->Node3D:
 var joint:=Node3D.new();parent.add_child(joint);joint.position=p;joint.rotation.y=angle
 joint.add_child(Leaf.instantiate())
 _solid(joint,Vector3(.442,1.105,0),Vector3(.88,2.20,.12))
 return joint

func _lamp(parent:Node3D,p:Vector3,c:Color,power:float,r:float)->OmniLight3D:
 var l:=OmniLight3D.new();parent.add_child(l);l.position=p;l.light_color=c;l.light_energy=power;l.omni_range=r;return l

func _build_floor(idx:int)->void:
 var palette:=Color("#80aeb0") if idx==0 else Color("#ffdfae") if idx in [1,5,7] else Color("#cbdbee")
 world_env.environment.ambient_light_color=palette
 world_env.environment.ambient_light_energy=.57 if idx==0 else .44
 if is_instance_valid(stage):stage.free()
 stage=(PublicConcourse if idx==1 else Apartment).instantiate();world.add_child(stage);stage.position.y=float(idx)*HEIGHT
 if idx!=1:stage.add_child(LobbyFitout.instantiate())
 collision_total=0;door_rows.clear();actor_rows.clear()
 _collision(stage)
 _solid(stage,Vector3(0,-.15,0),Vector3(17.9,.30,20.8))
 _solid(stage,Vector3(0,3.54,0),Vector3(17.9,.20,20.8))
 if idx==1:
  # Extra walkable bays share the tested original floor/pier/elevator plane;
  # the two central rooms sit in the wings rather than swallowing the hall.
  for side in [-1.,1.]:
   _solid(stage,Vector3(side*11.87,-.15,0),Vector3(5.86,.30,6.3))
   for z in [-6.775,6.775]:_solid(stage,Vector3(side*8.9,1.65,z),Vector3(.22,3.3,7.25))
   for z in [-3.15,3.15]:_solid(stage,Vector3(side*11.83,1.65,z),Vector3(5.86,3.3,.22))
   for z in [-2.08,2.08]:_solid(stage,Vector3(side*8.9,1.65,z),Vector3(.25,3.3,2.14))
   _solid(stage,Vector3(side*14.69,1.65,0),Vector3(.22,3.3,6.3))
   for x in [3.39,5.63,7.60]:_solid(stage,Vector3(side*x,.40,2.60),Vector3(1.86,.8,.54))
  _solid(stage,Vector3(-5.47,.50,-1.69),Vector3(3.13,1.05,1.02))
  _solid(stage,Vector3(5.52,.52,-.65),Vector3(3.08,1.04,1.82))
  _lamp(stage,Vector3(-5.45,3.04,-.58),Color("#ffe3be"),1.25,8.2)
  _lamp(stage,Vector3(5.53,3.03,-.35),Color("#ceeae8"),1.08,8.2)
  _lamp(stage,Vector3(-10.74,2.9,.05),Color("#ffddaf"),.87,5.45)
  _lamp(stage,Vector3(10.73,2.9,.05),Color("#bcdbe6"),.93,5.40)
  for sx in [-1.,1.]:
   var bx:float=float(sx)*5.64
   var rows:=["РАСПИСАНИЕ  /  ПРИЁМ СУДОВ","01   СЕВЕР–12  ·  РЫБОЛОВНЫЙ ПРИЧАЛ","02   ВЕРФЬ  ·  СНАСТИ И ТОПЛИВО","08   ДИСПЕТЧЕРСКАЯ  ·  ЛИФТ"] if sx>0. else ["АУКЦИОН  /  РЫБНЫЙ РЫНОК","ЗАПАД   ·   РЕЕСТР ПРИЁМА УЛОВА","КАССА   ·   ВХОД ЧЕРЕЗ ХОЛЛ","РАЗДЕЛКА   ·   СКЛАД И ЛЁД"]
   for q in rows.size():
    _world_label(stage,rows[q],Vector3(bx,2.52-.40*q,-2.707),0.,.0046 if q==0 else .0042)
  for xx in [-6.84,-4.05]:_solid(stage,Vector3(xx,.40,-.77),Vector3(.09,.80,.66))
  for xx in [-7.93,7.93]:_solid(stage,Vector3(xx,.25,.982),Vector3(.47,.50,.47))
  _world_label(stage,"01   ·   Р Ы Б Н Ы Й   Р Ы Н О К",Vector3(0,2.66,-3.326),0.,.0054)
  _world_label(stage,"01   ·   Р Ы Б Н Ы Й   Р Ы Н О К",Vector3(0,2.66,-3.623),PI,.0054)
  _world_label(stage,"ВЫХОД  ·  ПРИЧАЛ",Vector3(0,2.67,-10.07),0.,.0067)
 else:
  for x0 in [-1.89,1.89]:
   for z0 in [-3.0,3.0]:_solid(stage,Vector3(x0,.49,z0),Vector3(.65,.94,1.93))
  for x in [-8.9,8.9]:_solid(stage,Vector3(x,1.65,0),Vector3(.22,3.3,20.8))
 for x in [-8.9,8.9]:
  for z in [-3.15,3.15]:_solid(stage,Vector3(x*.649,1.65,z),Vector3(6.39,3.3,.22))
 for z in [-10.40,10.40]:
  for x in [-5.62,5.62]:_solid(stage,Vector3(x,1.65,z),Vector3(6.52,3.3,.23))
 # Stair-less upper floors keep the pier-side exterior closed.
 if idx!=1:
  var cap:=WallCap.instantiate() as Node3D;stage.add_child(cap);cap.position=Vector3(0,0,-10.4)
  _solid(stage,Vector3(0,1.2,-10.46),Vector3(4.85,2.40,.24))
 for x in [-2.15,2.15]:_solid(stage,Vector3(x,1.28,10.43),Vector3(.62,2.55,.23))
 var wall_parts:=[[ -8.56,3.68],[-4.085,1.83],[4.085,1.83],[8.56,3.68]] if idx==1 else [[-8.56,3.68],[-3.0,4.0],[3.0,4.0],[8.56,3.68]]
 for x0 in [-CORRIDOR,CORRIDOR]:
  for pair in wall_parts:
   _solid(stage,Vector3(x0,1.65,pair[0]),Vector3(.25,3.3,pair[1]))
 for i in 6:
  var left:=i<3
  var cross_wing:=idx==1 and i%3==1
  var x:float=(-1. if left else 1.)*(8.9 if cross_wing else CORRIDOR)
  var z:float=[-6.,0.,6.][i%3]
  var room_key:=idx*6+i
  var group:String=ROOMS[idx][i]
  var purpose:String=SPECIAL.get(room_key,"")
  var kind:="office"
  if idx==0:kind="cult" if i==3 else "tide"
  elif purpose=="market":kind="market"
  elif purpose=="cargo" or "клад" in group or "Багаж" in group:kind="warehouse"
  elif idx==3 and i%2==1:kind="waiting"
  elif not purpose.is_empty():kind="counter"
  var room:Node3D=(TideRooms[i] if kind=="tide" else MODULES[kind]).instantiate();stage.add_child(room);room.position=Vector3(signf(x)*(12.03 if cross_wing else 5.75),0,z)
  room.rotation.y=-PI/2. if left else PI/2.
  if kind=="waiting":
   for x0 in [-1.30,-.57,.16,.89]:
    for z0 in [-1.16,1.12]:_solid(room,Vector3(x0,.44,z0),Vector3(.58,.88,.62))
  if kind=="warehouse":
   for p in [Vector3(-.88,.27,-1.22),Vector3(.58,.27,1.21)]:_solid(room,p,Vector3(2.,.57,.66))
  if kind=="market":
   room.add_child(MarketFitout.instantiate())
   for j in [-1,1]:_solid(room,Vector3(j*1.88,.55,-.11),Vector3(1.10,1.10,1.39))
   _world_label(room,"УТРЕННИЙ УЛОВ  /  БИРЖА",Vector3(0,2.88,2.43),PI,.005)
   _world_label(room,"ТРЕСКА",Vector3(-1.88,1.12,-.83),PI,.0033)
   _world_label(room,"ПИКША",Vector3(1.88,1.12,-.83),PI,.0033)
   _actor(Vector3(signf(x)*4.66,0,z-1.42),12,false,false)
   _actor(Vector3(signf(x)*4.95,0,z+1.23),13,false,false)
  if kind in ["cult","tide"]:
   room.add_child(VaultFitout.instantiate())
   if kind=="tide":
    if i in [0,1,2,5]:
     for x0 in [-1.30,1.30]:_solid(room,Vector3(x0,.40,.39),Vector3(1.09,.80,.85))
    else:_solid(room,Vector3(0,.40,.66),Vector3(2.12,.80,1.52))
   for p in [Vector3(-1.32,1.30,1.56),Vector3(1.32,1.31,1.56)]:
    _lamp(room,p,Color("#48d0a6"),.93,2.4)
   _lamp(room,Vector3(0,1.52,-2.16),Color("#c59b67"),.96,2.52)
   for z0 in [-2.24,2.24]:
    for x0 in [-1.4,1.4]:_solid(room,Vector3(x0,.40,z0),Vector3(.75,.80,.75))
   for x0 in [-.82,.82]:
    for z0 in [-1.42,1.42]:_solid(room,Vector3(x0,.24,z0),Vector3(.75,.480,.42))
  _solid(room,Vector3(0,.39,.27),Vector3(2.42,.78,.85)) if kind in ["market","counter","office"] else _solid(room,Vector3(0,.35,.38),Vector3(1.34,.70,1.35)) if kind=="cult" else null
  _solid(room,Vector3(.28,.92,2.35),Vector3(2.96,1.84,.39))
  var angle:=PI*.50
  var joint:=_leaf(stage,Vector3(x,0,z+.91),angle)
  var twin:=_leaf(stage,Vector3(x,0,z-.91),angle+PI)
  var open:=bool(room_open_states.get(room_key,false))
  if open:joint.rotation.y=angle+(1. if left else -1.)*LEAF_SWINGS;twin.rotation.y=angle+PI+(-1. if left else 1.)*LEAF_SWINGS
  door_rows.append({"index":room_key,"i":i,"name":group,"purpose":purpose,"door":joint,"twin":twin,"open":open,"busy":false,"left":left,"x":x,"z":z})
  _world_label(stage,group,Vector3(x+(.19 if left else -.19),2.52,z),PI*.5 if left else -PI*.5,.00415 if idx==1 else .005)
  _lamp(stage,Vector3(signf(x)*(11.6 if cross_wing else 5.25),2.55,z),Color("#58a887") if idx==0 else Color("#ffdeab"),1.03 if idx==0 else 1.35,5.5)
  if i%2==0 or idx==0:_actor(Vector3(signf(x)*(13.55 if cross_wing else 7.08),0,z+.65),i,idx==0,false)
 for zz in [-7.3,-2.5,2.5,7.3]:_lamp(stage,Vector3(0,2.95,zz),Color("#63cb9e") if idx==0 else palette,.58 if idx==0 else 1.05,5.8)
 _actor(Vector3(-.56,0,-6.8),6,idx==0,true)
 _actor(Vector3(.56,0,6.8),7,idx==0,true)
 _world_label(stage,LEVELS[idx],Vector3(0,2.54,9.97),PI,.008)
 MaterialFit.wrap(stage,idx==0,false)
 if idx!=1:_world_label(stage,"ДОСТУП ЧЕРЕЗ ЛИФТ",Vector3(0,2.47,-9.98),0.,.008)

func _world_label(parent:Node3D,caption:String,p:Vector3,angle:float,scale_value:float)->void:
 var l:=Label3D.new();parent.add_child(l);l.position=p;l.rotation.y=angle;l.text=caption;l.pixel_size=scale_value;l.font_size=36;l.outline_size=7;l.modulate=Color("#f5ddaa")

func _actor(p:Vector3,i:int,cult:bool,walks:bool)->void:
 var script_path:="res://scripts/jobs/fashion/model.gd"
 if not ResourceLoader.exists(script_path):return
 var a:Node3D=SeaResident.new() if cult else load(script_path).new();stage.add_child(a);a.position=p
 var theme:=posmod(i,3) if cult else posmod(i+floor_no,3)
 a.equip([theme,theme,theme,i%3,0])
 var name_list:=FOLK_NAMES if walks else STAFF_NAMES
 var idx:=floor_no
 var persona:=String(name_list[posmod(idx+(i%6)*3,name_list.size())])
 if cult:persona=["Тах-Рилл","Маар Счётчик","Гвэ Нижней Воды","Уль-Таха","Ногг Тихого Совета","Сэ Лоцман Врат","Соляной дозорный","Писец ходов"][i%8]
 var job:String="Оптовый покупатель" if i>=12 else ROOMS[idx][i] if i<6 else "Капитан рыбацкого катера" if i==6 and idx==5 else "Пассажир" if i==7 else "Сменный портовый служащий"
 var line:=String([
 "«На наших мерных пластинах город находится глубже, чем показывает ваша карта.»",
 "«У каждой семьи своя раковина. Не перепутай, какая открывается на приливе.»",
 "«Эти двое ещё без имён. Просолятся и сами назовутся.»",
 "«Молиться шумно здесь нельзя. Камень помнит каждый голос.»",
 "«Совет спросил, откуда тянет дымом. Полагаю, сверху опять грузят уголь.»",
 "«Через ворота нельзя до смены воды. Два поста уже снесло.»",
 "«Я иду в Палату. Если увидишь белую раковину, не переворачивай.»",
 "«По нашим ходам можно обойти порт с тыла. Но там до вечера сухо не будет.»"][i%8])
 if not cult:
  line=["«Я на пересменку. Если ищете причал, спускайтесь на первый.»","«В открытой воде хуже, чем здесь. Выход проверьте по сводке лоцманов.»","«Рыба идёт в город каждый день. Как склад заполняется, цены падают.»","«Капитаны регистрируют промысел на пятом. Сроки меняются по контракту.»"][posmod(i+idx,4)]
 if i>=12:a.rotation.y=1.15 if p.z<0. else -1.15
 actor_rows.append({"actor":a,"p":p,"i":i,"walks":walks,"cult":cult,"persona":persona,"job":job,"line":line})

func _label(t:String,p:Vector2,sz:int)->Label:
 var l:=Label.new();add_child(l);l.text=t;l.position=p;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_outline_color",Color("#152329"));l.add_theme_constant_override("outline_size",7)
 return l

func _button(t:String,r:Rect2,cb:Callable)->Button:
 var b:=Button.new();add_child(b);b.text=t;b.position=r.position;b.size=r.size;b.pressed.connect(cb);return b

func fit_full_frame(rect:Rect2)->void:
 if not is_instance_valid(surface) or full_frame.is_equal_approx(rect):return
 full_frame=rect;touch.reset()
 surface.position=rect.position;surface.size=rect.size
 if is_instance_valid(cross):cross.position=rect.get_center()-cross.size*.5
 if not ResourceLoader.exists("res://scripts/systems/scene_resolution.gd"):vp.size=Vector2i(rect.size)
 if is_instance_valid(voyage):voyage.fit_full_frame(rect)

func _gesture(e:InputEvent)->void:
 if paused_nav or moving or input_paused or is_instance_valid(pane):return
 if touch.event(e,surface.size,surface.position,true,_look):accept_event()

func _input(e:InputEvent)->void:
 # Clear captured touches even when a release lands outside the view.
 if e is InputEventScreenTouch and (not e.pressed or e.canceled):touch.release(e.index)

func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  touch.reset();input_paused=true
 elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_WM_WINDOW_FOCUS_IN]:
  input_paused=false

func _look(delta:Vector2)->void:
 yaw=wrapf(yaw-delta.x*.005,-PI,PI);pitch=clampf(pitch-delta.y*.0048,-1.16,1.16)
 if is_instance_valid(eye):eye.rotation=Vector3(pitch,yaw,0.)

func _camera_pose(at:Vector3)->void:
 eye.position=at+Vector3.UP*(1.60+eye_bob)
 eye.rotation=Vector3(pitch,yaw,0.)

func _process(dt:float)->void:
 if paused_nav or not is_instance_valid(body):return
 eye_bob=lerpf(eye_bob,view_target_bob,1.-exp(-dt*18.))
 _camera_pose(body.position if moving else Touch.eye_between(view_previous,view_current))

func _unhandled_key_input(e:InputEvent)->void:
 if is_instance_valid(marine_reader):return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.physical_keycode==KEY_E:_interact()
  if e.physical_keycode==KEY_ESCAPE:
   if is_instance_valid(pane):_close_pane()
   elif not is_instance_valid(voyage):back()

func _physics_process(dt:float)->void:
 if paused_nav or not is_instance_valid(body):return
 age+=dt;economy.tick(dt)
 var before:=body.position
 view_previous=before
 if not moving:
  var direction:=Vector2.ZERO if input_paused or is_instance_valid(pane) else Touch.direction(touch.axis)
  var move:=Basis(Vector3.UP,yaw)*Vector3(direction.x,0,direction.y)
  body.velocity.x=move.x*WALK_SPEED;body.velocity.z=move.z*WALK_SPEED
  body.velocity.y=-.3 if body.is_on_floor() else body.velocity.y-9.81*dt
  body.move_and_slide()
  if body.position.y<float(floor_no)*HEIGHT-1.6:
   body.position=Vector3(0,float(floor_no)*HEIGHT+.03,8.8);body.velocity=Vector3.ZERO
   view_previous=body.position
  var traveled:=Vector2(body.position.x-before.x,body.position.z-before.z).length()
  if body.is_on_floor() and traveled>.001:
   walk_cycle+=traveled
   if walk_cycle>=.56:walk_cycle-=.56;_footstep()
   view_target_bob=.009*sin(walk_cycle/.56*TAU)
  else:view_target_bob=0.
 else:view_target_bob=0.
 view_current=body.position
 # Context selection uses the physical eye, not the previous display sample.
 _camera_pose(body.position)
 for row in actor_rows:
  var a:Node3D=row.actor
  if row.walks:
   var offset:=float(row.i)*5.41+floor_no*3.1
   var u:=fposmod((age+offset)/(32.5+float(row.i%2)*2.1),1.)
   var leftward:=u<.50
   var leg:=u*2. if leftward else (u-.50)*2.
   var q:=smoothstep(.07,.88,leg)
   var z_new:=lerpf(-7.3,7.3,q if leftward else 1.-q)
   var delta_z:=absf(z_new-a.position.z)
   a.position.z=z_new
   a.rotation.y=lerp_angle(a.rotation.y,0. if leftward else PI,1.-exp(-dt*7.))
   if delta_z>.002:a.style_walk(age,age*.63)
   else:a.pose(age+float(row.i))
  elif row.cult:
   var shift:=fposmod(age+float(row.i)*4.3,28.)
   var origin_pos:Vector3=row.p
   var delta:=.38*smoothstep(6.,9.,shift)*(1.-smoothstep(20.,23.,shift))
   var target:=origin_pos+Vector3(0,0,delta if int(row.i)%2==0 else -delta)
   var speed_step:=a.position.distance_to(target)
   a.position=a.position.lerp(target,1.-exp(-dt*7.))
   a.rotation.y=lerp_angle(a.rotation.y,(-PI/2. if origin_pos.x>0. else PI/2.)+sin(shift*.36)*.59,1.-exp(-dt*2.7))
   if speed_step>.021:a.style_walk(age,age*.51)
   else:a.pose(age+float(row.i))
  else:a.pose(age+float(row.i))
 _ambient()
 if fmod(age,.18)<dt:_observe_weather()
 _context()

func _play(player:Node,path:String)->void:
 if DisplayServer.get_name()=="headless":return
 if ResourceLoader.exists(path):
  player.stream=load(path);player.play()

func _footstep()->void:
 var base_path:="step_wood_" if body.position.z< -10.6 else "step_tile_"
 _play(foot,"res://assets/audio/street/"+base_path+["a","b","c","d","e","f"][foot_count%6]+".ogg")
 foot_count+=1

func set_weather_provider(provider:Callable)->void:
 # Shared host supplies normalized atmosphere. A reachable shore and ship
 # should consume the same clock, cloud formation and wind state.
 weather_provider=provider

func _observe_weather()->void:
 if not weather_provider.is_valid() or not is_instance_valid(optical_sky):return
 var w:Variant=weather_provider.call()
 if not w is Dictionary:return
 var sunny:Vector3=optical_sky.update_reference(clampf(float(w.get("day",.97)),0.,1.),float(w.get("time",age)))
 var cloud:=clampf(float(w.get("cloud",0.)),0.,1.)
 optical_sky.apply_atmosphere(cloud,float(w.get("lightning",0.)),float(w.get("formation",.55)),float(w.get("seed",12.)))
 sunlight.look_at_from_position(sunny,Vector3.ZERO,Vector3.UP)
 sunlight.light_color=optical_sky.surface_light
 dock_water.weather(float(w.get("sea",.20)),float(w.get("fog",.0065)),sunny)

func _ambient()->void:
 var outdoors:=floor_no==1 and body.position.z< -10.5
 terminal_facade.visible=outdoors and not moving
 if outdoors!=light_is_outside:
  light_is_outside=outdoors
  sunlight.light_energy=.78 if outdoors else .0
 var path:="res://assets/jobs/port_hub/harbor.ogg" if outdoors else "res://assets/audio/district/square.ogg"
 if floor_no==0:path=""
 if current_sound_key!=path:bed.stop();current_sound_key=path
 if not bed.playing and not path.is_empty():_play(bed,path)

func _aim_score(p:Vector3,max_dist:=2.04)->float:
 var d:=p-eye.position
 if d.length()>max_dist:return -1.
 return d.normalized().dot(-eye.global_basis.z)
func _context()->void:
 contextual.clear()
 if not is_instance_valid(pane) and not moving:
  var pos:=body.position
  var y:=float(floor_no)*HEIGHT
  var best:=.68
  if pos.z>10.76 and absf(pos.x)<1.70:
   contextual={"key":"lift","text":"Выбрать этаж"}
  elif pos.z>8.5 and pos.z<10.77 and absf(pos.x)<1.7 and _aim_score(Vector3(0,y+1.6,10.70),2.6)>best:
   contextual={"key":"lift_enter","text":"Войти в лифт"}
  elif floor_no==1 and pos.z< -20.1 and pos.z>=-22.97:
   contextual={"key":"sail","text":"Подняться на борт"}
  else:
   for row in door_rows:
    var x:float=row.x
    var score:=_aim_score(Vector3(x,y+1.63,row.z))
    if score>best:
     best=score;contextual={"key":"door","row":row,"text":("Закрыть: " if row.open else "Открыть: ")+row.name}
    if row.open and not String(row.purpose).is_empty() and pos.x*signf(x)>2.70:
     score=_aim_score(Vector3(signf(x)*5.50,y+1.28,row.z),3.7)
     if score>best:best=score;contextual={"key":"trade","text":row.name,"purpose":row.purpose}
   if contextual.is_empty():
    for actor_row in actor_rows:
     var actor:Node3D=actor_row.actor
     var a_score:=_aim_score(actor.global_position+Vector3.UP*.94,1.96)
     if a_score>best:
      best=a_score;contextual={"key":"person","text":"Поговорить: "+actor_row.persona,"person":actor_row}
   if floor_no==0 and absf(pos.x)>3.2 and absf(pos.z)<2.0 and contextual.is_empty():contextual={"key":"cult","text":"Слушать архивариуса"}
 action.visible=not contextual.is_empty()
 if action.visible and action.text!=contextual.text:action.text=contextual.text
 var title:String=LEVELS[floor_no]+("  ·  ЛИФТ" if moving else "")
 if hud.text!=title:hud.text=title
 var summary:="$%d    ·    Топливо %.0f л    ·    Корпус %d%%    ·    Трюм %.1f кг"%[economy.wallet,economy.fuel,roundi(economy.hull),float(economy.hold.fish)+float(economy.hold.crab)]
 if status.text!=summary:status.text=summary

func _interact()->void:
 if is_instance_valid(pane) or moving or contextual.is_empty():return
 match contextual.key:
  "door":toggle_room(contextual.row)
  "lift":_show_lift()
  "lift_enter":
   if not cab_open:_slide_lift(true)
  "sail":_start_voyage()
  "trade":_trade(contextual.purpose)
  "person":
   var who:Dictionary=contextual.person
   var person_ui:=_show_pane(who.persona+" · "+who.job)
   _add_hint(person_ui,who.line)
  "cult":
   var col:=_show_pane("Архивариус прилива")
   _add_hint(col,"«Мы не спим внизу, капитан. Мы ждём, когда у города сменится берег.»")

func toggle_room(row:Dictionary)->bool:
 if row.busy:return false
 var x:float=row.x
 if row.open and absf(body.position.x-x)<.91 and absf(body.position.z-float(row.z))<1.17:return false
 row.open=not row.open;row.busy=true;room_open_states[row.index]=row.open
 var direction:=1. if row.left else -1.
 var angle:=PI*.50
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.tween_property(row.door,"rotation:y",angle+direction*LEAF_SWINGS*float(row.open),.42)
 t.parallel().tween_property(row.twin,"rotation:y",angle+PI-direction*LEAF_SWINGS*float(row.open),.42)
 t.tween_callback(func():row.busy=false)
 foley.global_position=Vector3(x,float(floor_no)*HEIGHT+1.1,row.z)
 _play(foley,"res://assets/audio/sfx/door.ogg")
 return true

func _slide_lift(open:bool)->Tween:
 cab_open=open
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.tween_property(inner_leaf,"position:x",-1.87 if open else -.88,.42)
 t.parallel().tween_property(lift.get_node("RightLeaf"),"position:x",1.87 if open else .88,.42)
 foley.global_position=lift.global_position+Vector3(0,1.1,-1.7)
 _play(foley,"res://assets/jobs/port_hub/elevator-door.ogg")
 return t

func travel(target:int)->bool:
 if moving or target<0 or target>=LEVELS.size() or target==floor_no or body.position.z<10.91 or body.position.z>13.65 or absf(body.position.x)>1.55:return false
 moving=true;arriving=target;touch.reset()
 await _slide_lift(false).finished
 if not is_inside_tree():return false
 var delta:=float(target-floor_no)*HEIGHT;var start:=lift.position.y;var feet:=body.position.y
 # Remove the source floor only after the actual doors are closed.
 stage.hide();pier.visible=false
 var t:=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.tween_method(func(h:float):lift.position.y=start+h;body.position.y=feet+h,0.,delta,.85+.4*absf(float(target-floor_no)))
 await t.finished
 if not is_inside_tree():return false
 floor_no=target;_build_floor(target);pier.visible=floor_no==1
 await _slide_lift(true).finished
 moving=false
 return true

func _show_pane(title:String)->VBoxContainer:
 _close_pane();touch.reset()
 pane=PanelContainer.new();add_child(pane);pane.position=Vector2(285,68);pane.custom_minimum_size=Vector2(390,300)
 var margin:=MarginContainer.new();pane.add_child(margin)
 for side in ["top","right","bottom","left"]:margin.add_theme_constant_override("margin_"+side,13)
 var col:=VBoxContainer.new();margin.add_child(col);col.add_theme_constant_override("separation",7)
 var head:=Label.new();col.add_child(head);head.text=title;head.add_theme_font_size_override("font_size",21)
 var exit:=Button.new();col.add_child(exit);exit.text="Назад";exit.pressed.connect(_close_pane);return col

func _close_pane()->void:
 if is_instance_valid(pane):pane.queue_free();pane=null

func _add_hint(col:VBoxContainer,s:String)->void:
 var l:=Label.new();col.add_child(l);l.text=s;l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.custom_minimum_size.x=344.

func _option(col:VBoxContainer,caption:String,cb:Callable)->void:
 var b:=Button.new();col.add_child(b);b.text=caption;b.custom_minimum_size.y=31.;b.pressed.connect(cb)

func _show_lift()->void:
 var col:=_show_pane("Этажи терминала")
 for i in LEVELS.size():_option(col,LEVELS[i],func():_close_pane();travel(i))

func _trade(kind:String)->void:
 _pull_wallet()
 var col:=_show_pane({"market":"Рыбный рынок","shipyard":"Верфь","gear":"Морское оборудование","fuel":"Выдача топлива","cargo":"Грузовой терминал","contract":"Рыболовные контракты"}[kind])
 _add_hint(col,economy.report)
 match kind:
  "market":
   for id in Economy.SPECIES:
    var q:int=economy.quote(id);var qty:=float(economy.hold[id])
    _option(col,"%s · %.1f кг · $%d/кг"%[Economy.SPECIES[id][1],qty,q],func():_trade_call(economy.sell.bind(id,qty),kind))
  "shipyard":
   for id in Economy.SHIPS:_option(col,"%s · $%d"%[Economy.SHIPS[id][2],Economy.SHIPS[id][0]],func():_trade_call(economy.buy_ship.bind(id),kind))
   _option(col,"Починить корпус · $%d"%ceili((100.-economy.hull)*2.8),func():_trade_call(economy.repair,kind))
   _option(col,"Дополнительный бак +35 л",func():_trade_call(economy.tank_upgrade,kind))
  "gear":
   if _owns_navigation():_option(col,"Читать · Основы мореплавания",_read_navigation)
   else:_option(col,"Купить · Основы мореплавания · $%d"%NAV_BOOK_PRICE,func():
    if not _buy_navigation():economy.report="Недостаточно денег или учебник уже приобретён."
    _trade("gear"))
   for id in Economy.GEAR:_option(col,"%s · есть %d · $%d"%[Economy.GEAR[id][1],economy.gear[id],Economy.GEAR[id][0]],func():_trade_call(economy.buy_equipment.bind(id),kind))
  "fuel":
   _option(col,"Выдать до 20 л · $2,40/л",func():_trade_call(economy.refuel.bind(20.),kind))
   _option(col,"Полный бак · %.0f л"%economy.capacity(),func():_trade_call(economy.refuel.bind(economy.capacity()),kind))
  "cargo":
   _add_hint(col,"Городские запасы %.0f%% · %s"%[economy.city_stock,"рейс открыт" if economy.cargo.is_empty() else "рейс в пути"])
   for id in Economy.SPECIES:_option(col,"%s · отгрузить %.0f кг"%[Economy.SPECIES[id][1],economy.inventory[id]],func():_trade_call(economy.ship_cargo.bind(id,float(economy.inventory[id])),kind))
  "contract":
   if economy.contract.is_empty():
    for id in Economy.SPECIES:_option(col,"Взять заказ: "+Economy.SPECIES[id][1],func():_trade_call(economy.order_contract.bind(id),kind))
   else:_option(col,"Сдать %.0f кг · $%d"%[economy.contract.kg,economy.contract.reward],func():_trade_call(economy.complete_contract,kind))

func _start_voyage()->void:
 if is_instance_valid(voyage):return
 var p:="res://scripts/jobs/maritime/lab.gd"
 if not ResourceLoader.exists(p) and get_signal_connection_list("sail_requested").is_empty():
  var col:=_show_pane("Причал");_add_hint(col,"Навигационная сборка судна ещё не подключена.");return
 var data:Dictionary=economy.depart()
 if data.is_empty():
  var col:=_show_pane("Причал");_add_hint(col,economy.departure_block());return
 data.remaining_pots=berth_pots.duplicate(true)
 data.sea_clock=berth_clock
 data.prices={"cod":economy.quote("fish"),"haddock":economy.quote("fish"),"crab":economy.quote("crab")}
 if is_instance_valid(campaign_owner):
  data.campaign_berth=Vector2(103200.,-1360.)
  data.campaign_terminal=Vector2(103200.,-900.)
 if not get_signal_connection_list("sail_requested").is_empty():sail_requested.emit(data);return
 voyage=load(p).new();add_child(voyage)
 voyage.set_voyage(data);voyage.voyage_returned.connect(_receive);voyage.closed.connect(_unmount_voyage)
 paused_nav=true;touch.reset();bed.stop()
 voyage.begin(game,self,"maritime")
 voyage.fit_full_frame(full_frame)

func _receive(result:Dictionary)->void:
 if economy.return_voyage(result):
  berth_pots.clear()
  berth_pots.append_array(result.get("remaining_pots",[]).duplicate(true))
  berth_clock=maxf(berth_clock,float(result.get("sea_clock",0.)))
  if not session_state.is_empty():session_state.sea_clock=berth_clock

func _unmount_voyage()->void:
 if is_instance_valid(voyage):voyage.queue_free()
 voyage=null;paused_nav=false;touch.reset()
 if economy.last_return!=economy.voyage_id:economy.abort_voyage()

func stop_audio()->void:
 for a in [foot,foley,bed]:
  if is_instance_valid(a):a.stop();a.stream=null

func back()->void:
 if is_instance_valid(marine_reader):marine_reader.close_reader();return
 if moving:return
 stop_audio()
 closed.emit()
 queue_free()
