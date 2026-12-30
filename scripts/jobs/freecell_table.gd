extends Control
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
signal durak_requested
signal guard_power_changed(available:bool)
const CheckIn=preload("res://scripts/jobs/shift_check_in.gd")
const Payroll=preload("res://scripts/jobs/guard_shift_ledger.gd")
const CHECKIN_ART=preload("res://assets/jobs/mining/check-in-terminal.glb")
const CHECKIN_ORIGIN:=Vector3(-1.60,1.16,-4.29)
const CHECKIN_TARGET:=CHECKIN_ORIGIN+Vector3(0.,.125,.11)
var checkin_terminal:Node3D
var checkin_clock:Label3D
const GuardSupply=preload("res://scripts/jobs/guard_supply.gd")
const GuardRadial=preload("res://scripts/jobs/guard_radial_hud.gd")
const GuardRadio=preload("res://scripts/jobs/guard_radio_wave.gd")
const GuardRaccoons=preload("res://scripts/jobs/guard_raccoons.gd")
const GuardChatter=preload("res://scripts/jobs/guard_radio_chatter.gd")
const GuardRadioActors=preload("res://scripts/jobs/guard_radio_actors.gd")
const GuardSupplyFlow=preload("res://scripts/jobs/guard_supply_flow.gd")
const GuardAttention=preload("res://scripts/jobs/guard_attention.gd")
const GuardGrid=preload("res://scripts/jobs/guard_power_grid.gd")
const GuardBreakerBank=preload("res://scripts/jobs/guard_breaker_bank.gd")
const GuardDiagnostic=preload("res://scripts/jobs/guard_diagnostic_panel.gd")
## FreeCell on the guard's actual felt table. Input is projected into the
## same viewport as the 3D cards; there is no second flat card layout.
const Rules=preload("res://scripts/jobs/freecell.gd")
const GuardNight=preload("res://scripts/jobs/guard_night.gd")
const GuardYard=preload("res://scripts/jobs/guard_yard.gd")
const GuardTea=preload("res://scripts/jobs/guard_tea.gd")
const GuardCoffeeBar=preload("res://scripts/jobs/guard_coffee_bar.gd")
const GuardCozy=preload("res://scripts/jobs/guard_cozy_set.gd")
const GuardWeather=preload("res://scripts/jobs/guard_weather.gd")
const GuardSky=preload("res://scripts/jobs/guard_sky.gd")
const GuardDurak=preload("res://scripts/minigames/guard_durak_panel.gd")
const GuardCard=preload("res://assets/jobs/guard/keeper-card.glb")
const CardStore=preload("res://scripts/cards/shared/store.gd")
const CARD_LIBRARY_AT:=Vector3(1.89,1.72,-1.035)
const CARD_LIBRARY_TARGET:=Vector3(1.89,1.88,-1.135)
const GuardDurakTray=preload("res://scripts/jobs/guard_durak_tray.gd")
const ZhuchkaLink=preload("res://scripts/jobs/zhuchka_guard_link.gd")
const BOARD_SCALE:=.117
const BOARD_ORIGIN:=Vector3(0,.705,-3.84)
const SOUND_PATH="res://scripts/jobs/guard_sound.gd"
const S=Vector2(960,540)
const TABLE=Rect2(0,51,960,431)
const SURFACE:=.83
const CARD_W:=1.00
const CARD_D:=1.42
const CARD_RANK_SCALE:=.0042
const CARD_INK_LAYER:=2
const TABLE_FILL_ENERGY:=.48
const GAP:=1.29
# Physical night-only mat is 1.10m wide. Preserve original card size and depth.
const GUARD_GAP:=1.17
const GUARD_CLOCK_AT:=Vector3(-.69,.84759,-4.19)
const GUARD_CLOCK_SCALE:=1.65
const GOLD=Color("#efc27f")
const PAPER=Color("#f2e7ca")
const AQUA=Color("#abd4ba")
var viewport:SubViewport
var camera:Camera3D
var flashlight:SpotLight3D
var flashlight_model:Node3D
var flashlight_button:Button
var flashlight_charge:Label
var flashlight_on:=false
var table_hit:TextureRect
var frame_plate:ColorRect
var space:Node3D
var cards:Node3D
var state:Dictionary
var dispatch:Callable
var positions:Array=[]
var card_nodes:Dictionary={}
var slots:Dictionary={}
var card_mats:Dictionary={}
var card_font:FontFile
var keeper_card_stock:Mesh
var selected:=Vector2i(-1,-1)
var hint_to:=-1
var notice:Label
var radio_caption:Label
var status:Label
var undo_button:Button
var stack_button:Button
var anchors:Array=[]
var down:Dictionary={}
var busy:=false
var low_quality:=false
var night:Dictionary={}
var yard
var weather:Node3D
var view_in_motion:=false
var sound
var ambient:WorldEnvironment
var sunlight:DirectionalLight3D
var alarm_face:Label3D
var alarm_label=""
var shift_countdown:Label
var view_button:Button
var dogs_button:Button
var clock_button:Button
var book_button:Button
var back_button:Button
var reset_button:Button
var new_button:Button
var hint_button:Button
var morning_left:=-1.0
var receipt_sent:=false
var guard_receipt_panel:Panel
var guard_receipt_note:Label
var guard_overlay:Panel
var guard_overlay_kind:=""
var card_games:Dictionary=CardStore.fresh()
var card_game_host:Control
var card_book_board:Node
var intellectual_venue:Node
var card_library:Node3D
var card_spatial_surface:Node3D
# The solo board stays on the desk when its interactive host is dismissed.
var card_parked_solo_surface:Node3D
var card_spatial_book:Node3D
var card_spatial_leaf:Node3D
var card_spatial_mat_nodes:Array[MeshInstance3D]=[]
var card_spatial_mat_restore:Dictionary={}
var card_spatial_physical_extent:=Vector2.ZERO
var card_spatial_book_down_ms:=0
var card_spatial_hidden:Array[Node3D]=[]
var card_spatial_kind:=""
var card_spatial_restore:Dictionary={}
var card_spatial_press:Dictionary={}
var card_spatial_page:=""
var card_spatial_lens:=56.0
var card_spatial_table_pose:=Transform3D.IDENTITY
var card_spatial_read_pose:=Transform3D.IDENTITY
var card_spatial_offset:=0.0
var card_spatial_focused:=true
var card_spatial_departed:=false
var card_spatial_home:=Transform3D.IDENTITY
var card_spatial_glance:=Transform3D.IDENTITY
var card_spatial_free_lens:=56.0
var card_spatial_pointer:=-2
var card_spatial_dragged:=false
var card_spatial_last:=Vector2.ZERO
var card_spatial_anchor:=Vector2.ZERO
var card_spatial_resume_delay:=0.0
var deal_animation_left:=0.0
var deal_card_order:=-1
var checkout_ring_repeat:=0.0
var checkout_speech_started:=false
var camera_tween:Tween
var table_transform:Transform3D
var window_transform:Transform3D
var quiet_paint:=0.0
var shed_light:OmniLight3D
var card_fill:OmniLight3D
var board_space:Node3D
var booth_roof:Node3D
var booth:Node3D
var supply_stock:Dictionary={}
var supply:GuardSupplyFlow
var radio_cast:GuardRadioActors
var raccoons:GuardRaccoons
var tea
var sky
var tea_button:Button
var durak_wallet:Array[Callable]=[]
var durak_panel:Control
var durak_tray:Node3D
var durak_transform:Transform3D
var durak_move_ticket:=0
var drink_button:Button
var coffee_bar:Control
var coffee_prompt:Label
var coffee_lock:Button
var coffee_exit:Button
var coffee_view:=false
var coffee_discard_view:=false
var coffee_previous_hint:=""
var cozy
var dog_view:=false
var dog_seat_foley_pending:=false
var dog_transform:Transform3D
var dog_button:Button
var durak_button:Button
var lamp_button:Button
var zhuchka_pet_button:Button
var zhuchka_link:Node
var lab_durak_diagnostics:=false
var title_label:Label
var lamp_on:=false
var desk_lamp_on:=false
var power_grid:GuardGrid
var breaker_bank:GuardBreakerBank
var power_available:=true
var attention:GuardAttention
var diagnostic:GuardDiagnostic
var diagnostic_view:=false
var diagnostic_button:Button
var diagnostic_picks:Array[Button]=[]
var diagnostic_confirm:Button
var eyelids:ColorRect
var lid_material:ShaderMaterial
var sleep_notice:Label
var local_darkness:=0.35
var salt
var head_look
const SaltPlay=preload("res://scripts/jobs/guard_salt.gd")

func board_world(at:Vector3)->Vector3:
 return at if night.is_empty() else BOARD_ORIGIN+BOARD_SCALE*at

func board_view_size()->float:
 return 6.05 if night.is_empty() else 6.05*BOARD_SCALE

func setup(s:Dictionary,callback:Callable,low:bool)->void:
 state=s;dispatch=callback;low_quality=low;night=s.get("night",{})
 size=S
 if not night.is_empty():
  attention=GuardAttention.new();attention.setup(night)
  power_grid=GuardGrid.new();power_grid.setup(night,attention.state)
 _build_scene()
 _build_controls()
 if not night.is_empty():
  intellectual_venue=preload("res://scripts/intellectual/shared/guard_venue.gd").new();add_child(intellectual_venue)
  var intellectual_data:Dictionary=card_book_board.intellectual_store() if is_instance_valid(card_book_board) else preload("res://scripts/intellectual/shared/store.gd").fresh()
  intellectual_venue.setup(self,intellectual_data)
 if night.has(Payroll.KEY):
  for id in 52:_ensure_card(id).hide() # Real assets exist before the first active deal.
 if not night.is_empty():
  durak_requested.connect(_open_durak)
  zhuchka_link=ZhuchkaLink.new()
  add_child(zhuchka_link)
  var marks:Dictionary[StringName,Vector3]={
   &"player":GuardDurakTray.PLAYER_EYE,&"cards":GuardDurakTray.world_slot(Vector3(-.015,.02,0.)),
   &"paw":GuardDurakTray.world_slot(Vector3(-.113,.019,0.)),
   &"paw_axis":Basis(Vector3.UP,GuardDurakTray.YAW)*Vector3.BACK,
   &"lamp":Vector3(.66,1.058,-4.10),&"kettle":GuardTea.KETTLE,
   &"window":Vector3(0,1.5,-4.4),&"door":Vector3(.40,1.28,-.94)}
  var bed:Vector3=cozy.dog.global_position if cozy.dog.is_inside_tree() else cozy.dog.position
  # Separate work desk, game stand and dog bed; the short route is
  # entirely on the open left side, away from the door and the chair.
  var routes:Dictionary[StringName,Vector3]={&"bed":bed,&"table":GuardDurakTray.DOG_SEAT,
   &"sniff":Vector3(2.20,bed.y,-1.90),&"watch":Vector3(2.20,bed.y,-3.05)}
  cozy.dog.configure_routes(routes)
  cozy.dog.card_facing=PI
  zhuchka_link.setup(night,cozy.dog,marks,routes)
  if cozy.dog.has_signal(&"cue_contact"):
   cozy.dog.connect(&"cue_contact",_durak_paw_contact)
 _redraw_cards(false)
 if not night.is_empty():_restore_parked_solo()
 if night.is_empty():
  _set_notice("Тап по карте, затем по месту назначения. Один палец — два касания.",AQUA)
 else:
  if ResourceLoader.exists(SOUND_PATH):
   var layer:Variant=load(SOUND_PATH)
   if layer is Script and layer.can_instantiate():
    sound=layer.new();add_child(sound);sound.setup(self)
    tea.enable_audio(func():return not night.finished and sound._available(),func():return night.outside,func():return sound.one_shot.playing)
  tea.heating_started.connect(_guard_heat_started)
  tea.sipped.connect(attention.sip)
  tea.coffee_sipped.connect(attention.coffee_sip)
  tea.coffee_view_requested.connect(_coffee_look)
  if durak_wallet.size()==2:
   tea.wallet_balance=durak_wallet[0];tea.wallet_spend=durak_wallet[1]
  set_guard_power_available(attention.state.power)
  salt=SaltPlay.new();add_child(salt);salt.setup(self)
  if not supply_stock.is_empty():
   supply=GuardSupplyFlow.new();add_child(supply);supply.setup(self,supply_stock,night)
   if is_instance_valid(sound):supply.props.outside_audio_bus=sound.bed_bus
   var cast_script=preload("res://scripts/jobs/guard_chase_cast.gd")
   yard.cast.dog_route.assign(cast_script.BOOTH_DOG_ROUTE)
   yard.cast.booth_exit=supply.props.set_dog_door
   tea.connect_supplies(supply_stock,night)
   tea.supplies_changed.connect(supply.sync)
   tea.refill_started.connect(supply.start_refill)
   GuardRadio.attach(night)
   if night.has(Payroll.KEY):GuardChatter.attach(night)
   if not night.radio.is_empty():
    radio_cast=GuardRadioActors.new();radio_cast.setup(yard)
   if night.has(Payroll.KEY):
    raccoons=GuardRaccoons.new();raccoons.setup(self)
  for room_node:Node in [board_space,tea,diagnostic]:cozy.mark_room(room_node)
  preload("res://scripts/jobs/guard_room_isolation.gd").split(booth_roof,true)
  if is_instance_valid(supply) and is_instance_valid(supply.props):
   for name:String in ["jug","cabinet","cabinet_door","tea_box","coffee_box","drawer","phone","radio","feeding","can_show","door"]:
    cozy.mark_room(supply.props.get(name))
  head_look=preload("res://scripts/jobs/guard_free_look.gd").new();add_child(head_look);head_look.setup(self)
  _setup_flashlight()
  # The wall provides player collision. Tiny panel hardware is not a walking
  # obstacle and must not add dense bevel/label trimeshes to the aisle.
  breaker_bank=GuardBreakerBank.new();booth.add_child(breaker_bank);breaker_bank.setup(self,power_grid)
  _sync_breaker_bank(true)
  if is_instance_valid(head_look.walk):head_look.walk._mesh_collision(durak_tray.get_node("CardStand"))
  _set_view(night.get("outside",false),false)
  if night.has(Payroll.KEY):night.front_guard=false
  if checkin_waiting():
   _mount_checkin()
   yard.observe(night,0.)
   weather.observe(night.seconds)
   _refresh_environment()
   if is_instance_valid(head_look.walk):head_look.walk.arrive_for_shift()
   _set_notice("Пройдите в сторожку и отметьтесь на терминале.",GOLD)
  elif night.has("checkin"):_mount_checkin()
  if tea.coffee.active() and not night.finished:_switch_guard_view("coffee",false)
  if night.has(Payroll.KEY):_prepare_guard_receipt()
  _refresh_watch()
  if night.finished:_begin_morning()

func checkin_waiting()->bool:
 return not night.is_empty() and night.get("checkin",{}).get("phase","")=="waiting"

func _checkin_required()->bool:
 if not checkin_waiting():return false
 _set_notice("Начните смену на терминале!",GOLD)
 return true

func _mount_checkin()->void:
 checkin_terminal=CHECKIN_ART.instantiate() as Node3D
 checkin_terminal.name="GuardCheckInTerminal"
 checkin_terminal.position=CHECKIN_ORIGIN;checkin_terminal.rotation.y=0.
 space.add_child(checkin_terminal)
 if night.has(Payroll.KEY):
  # Match the quarry's existing dynamic display on this exact authored GLB.
  var face:=checkin_terminal.find_child("ShiftClock_body",true,false) as MeshInstance3D
  if face:
   for i in face.mesh.get_surface_count():
    var material:=face.get_active_material(i) as StandardMaterial3D
    if material and material.resource_name=="white retro":
     var removed:=material.duplicate() as StandardMaterial3D
     removed.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;removed.albedo_color=Color.TRANSPARENT
     removed.emission_enabled=false;face.set_surface_override_material(i,removed)
  checkin_clock=Label3D.new();checkin_clock.name="LocalShiftDisplay"
  checkin_clock.font_size=42;checkin_clock.outline_size=0;checkin_clock.pixel_size=.00049
  checkin_clock.modulate=Color("#b5e3a9");checkin_clock.text=GuardNight.clock(night)
  checkin_terminal.add_child(checkin_clock);checkin_clock.position=Vector3(.007,.144,.091)
 if is_instance_valid(head_look.walk):head_look.walk._mesh_collision(checkin_terminal)

func check_in()->bool:
 if not checkin_waiting() or not is_instance_valid(head_look) or not is_instance_valid(head_look.walk):return false
 var walker=head_look.walk
 if not walker.active or walker.outdoor or walker.horizontal(walker.body.position,CHECKIN_TARGET)>1.16:return false
 if head_look.tool!="checkin":return false
 if not CheckIn.begin(night.checkin,func():return 0,func(_delta):return false):return false
 if is_instance_valid(checkin_terminal):_guard_interaction_audio("terminal",checkin_terminal.global_position+Vector3.UP*.15,-9.)
 _set_notice("Смена началась · до 09:00 — %d минут."%int(GuardNight.duration(night)/60.),AQUA)
 _refresh_watch()
 return true

func guard_overlay_open()->bool:return is_instance_valid(guard_overlay)

func close_guard_overlay()->bool:
 if not is_instance_valid(guard_overlay):return false
 if is_instance_valid(intellectual_venue) and (is_instance_valid(intellectual_venue.host) or is_instance_valid(intellectual_venue.book_reader) or intellectual_venue.book_only):intellectual_venue.close()
 if is_instance_valid(card_game_host):
  var parked_view:Dictionary={}
  if card_spatial_kind=="solo" and card_game_host.session!=null and card_games.slots.has("guard:solo"):
   parked_view=card_game_host.session.observe(int(card_game_host.session.data.human_seat));parked_view.seat=card_game_host.session.data.human_seat
  card_game_host.suspend(not parked_view.is_empty());card_game_host=null
  _release_cards_spatial(not parked_view.is_empty())
  if not parked_view.is_empty():_park_solo(parked_view)
 var was_receipt:=guard_overlay_kind=="receipt"
 if was_receipt and guard_overlay==guard_receipt_panel:guard_overlay.hide()
 else:remove_child(guard_overlay);guard_overlay.queue_free()
 guard_overlay=null;guard_overlay_kind=""
 if was_receipt:_set_notice("Расчёт получен. Выход через калитку.",AQUA)
 _refresh_watch()
 return true

func _make_guard_overlay(kind:String,at:Rect2,tint:Color)->void:
 guard_overlay=Panel.new();guard_overlay.name="Guard"+kind.capitalize()
 guard_overlay.mouse_filter=MOUSE_FILTER_STOP
 var style:=StyleBoxFlat.new();style.bg_color=Color("#17241e")
 style.border_color=tint;style.set_border_width_all(1);style.set_corner_radius_all(16)
 style.shadow_color=Color(0,0,0,.4);style.shadow_size=14;style.shadow_offset=Vector2(0,3)
 guard_overlay.add_theme_stylebox_override("panel",style)
 add_child(guard_overlay);guard_overlay.position=at.position;guard_overlay.size=at.size
 guard_overlay_kind=kind

func _guard_overlay_label(words:String,rect:Rect2,px:int,tint:Color)->Label:
 var title:=_label(words,rect,px,tint)
 title.reparent(guard_overlay,false)
 return title

func _guard_overlay_button(words:String,rect:Rect2,callback:Callable)->Button:
 var b:=_button(words,rect,callback)
 b.reparent(guard_overlay,false)
 return b

func checkout_waiting()->bool:
 return night.get("finished",false) and night.get(Payroll.KEY,{}).get("checkout","")=="awaiting"

func guard_terminal_reached()->bool:
 if not is_instance_valid(head_look) or not is_instance_valid(head_look.walk):return false
 var walker=head_look.walk
 return walker.active and not walker.outdoor and walker.horizontal(walker.body.position,CHECKIN_TARGET)<=1.16 and head_look.tool=="checkin"

func check_out()->bool:
 if not checkout_waiting() or not guard_terminal_reached():return false
 if dispatch.is_valid():dispatch.call("checkout")
 if checkout_waiting():return false
 if is_instance_valid(checkin_terminal):_guard_interaction_audio("terminal",checkin_terminal.global_position+Vector3.UP*.15,-9.)
 _set_notice("Отметка принята. Дождитесь звонка на рабочий телефон.",AQUA)
 _refresh_watch()
 return true

func shift_phone_ringing()->bool:
 return night.get(Payroll.KEY,{}).get("checkout","")=="ringing"

func answer_shift_phone()->bool:
 if not shift_phone_ringing() or not is_instance_valid(head_look) or head_look.tool!="phone" or not is_instance_valid(supply) or not is_instance_valid(supply.props):return false
 if camera.global_position.distance_to(supply.props.phone.global_position)>2.0:return false
 var ledger:Dictionary=night[Payroll.KEY]
 ledger.checkout="answered";ledger.delay=.37
 checkout_speech_started=false
 if is_instance_valid(sound) and sound.has_method("checkout_ring_stop"):sound.checkout_ring_stop()
 supply.props.animate_action("phone_answer")
 _set_notice("Начальство на линии…",AQUA)
 _refresh_watch()
 return true

func can_leave_shift()->bool:
 return night.get(Payroll.KEY,{}).get("checkout","")=="receipt" and not guard_overlay_open()

func leave_shift()->bool:
 if not can_leave_shift() or not is_instance_valid(head_look) or not is_instance_valid(head_look.walk):return false
 if not head_look.walk.has_crossed_exit():return false
 if not dispatch.is_valid():return false
 dispatch.call("exit_shift")
 return true

func _prepare_guard_receipt()->void:
 if is_instance_valid(guard_receipt_panel):return
 _make_guard_overlay("receipt",Rect2(210,38,540,464),GOLD)
 guard_receipt_panel=guard_overlay
 _guard_overlay_label("РАСЧЁТ ЗА СМЕНУ",Rect2(24,12,492,36),26,GOLD)
 guard_receipt_note=_guard_overlay_label(Payroll.receipt(night),Rect2(24,54,492,340),17,PAPER)
 guard_receipt_note.vertical_alignment=VERTICAL_ALIGNMENT_TOP
 guard_receipt_note.add_theme_constant_override("line_spacing",1)
 _guard_overlay_button("Закрыть ведомость",Rect2(247,402,269,48),close_guard_overlay)
 guard_receipt_panel.hide();guard_overlay=null;guard_overlay_kind=""

func _show_guard_receipt()->void:
 if guard_overlay_open():close_guard_overlay()
 _prepare_guard_receipt()
 guard_overlay=guard_receipt_panel;guard_overlay_kind="receipt"
 var words:=Payroll.receipt(night)
 if guard_receipt_note.text!=words:guard_receipt_note.text=words
 move_child(guard_overlay,get_child_count()-1)
 guard_overlay.show()
 _set_notice("Утренний расчёт получен.",AQUA)
 _refresh_watch()

func _after_guard_shift(dt:float)->void:
 var ledger:Dictionary=night[Payroll.KEY]
 if ledger.checkout=="dialing":
  ledger.delay=maxf(0.,float(ledger.delay)-dt)
  if ledger.delay>0.:return
  ledger.checkout="ringing"
  checkout_ring_repeat=0.
  _set_notice("Звонит рабочий телефон.",GOLD)
  _refresh_watch()
 if ledger.checkout=="ringing":
  checkout_ring_repeat-=dt
  if checkout_ring_repeat<=0.:
   checkout_ring_repeat=5.
   if is_instance_valid(sound) and sound.has_method("checkout_ring"):sound.checkout_ring()
  return
 if ledger.checkout=="answered":
  ledger.delay=maxf(0.,float(ledger.delay)-dt)
  if ledger.delay>0.:return
  if not checkout_speech_started:
   checkout_speech_started=true
   ledger.delay=maxf(.45,float(sound.checkout_answer())) if is_instance_valid(sound) and sound.has_method("checkout_answer") else .45
   return
  ledger.checkout="receipt"
  if is_instance_valid(supply.props):supply.props.animate_action("phone_hangup")
  _show_guard_receipt()

func _mat(c:String,roughness:=.88)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(c);m.roughness=roughness
 return m

func _box(parent:Node3D,pos:Vector3,dims:Vector3,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new()
 var mesh:=BoxMesh.new();mesh.size=dims;n.mesh=mesh
 n.position=pos;n.material_override=mat;parent.add_child(n)
 return n

func fit_full_frame(frame:Rect2)->void:
 if not frame.has_area() or not is_instance_valid(table_hit):return
 # Guard keeps its safe fixed HUD targets over the full native 3D image.
 # Home solitaire still has its original tighter board composition.
 var picture:=frame if not night.is_empty() else Rect2(Vector2(frame.position.x,TABLE.position.y),Vector2(frame.size.x,TABLE.size.y))
 if table_hit.get_rect().is_equal_approx(picture) and frame_plate.get_rect().is_equal_approx(frame):return
 frame_plate.position=frame.position;frame_plate.size=frame.size
 table_hit.position=picture.position;table_hit.size=picture.size
 if is_instance_valid(eyelids):eyelids.position=frame.position;eyelids.size=frame.size
 if is_instance_valid(salt):salt.position=picture.position;salt.size=picture.size;salt.queue_redraw()
 if is_instance_valid(supply):supply.fit(frame)
 down.clear()

func _text(parent:Node3D,at:Vector3,word:String,tint:Color,pixel:=.0039)->Label3D:
 var l:=Label3D.new()
 l.text=word;l.modulate=tint;l.font_size=75;l.outline_size=0;l.pixel_size=pixel
 l.shaded=not night.is_empty()
 l.position=at;l.rotation_degrees.x=-90.0
 l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 parent.add_child(l);return l

func _build_scene()->void:
 frame_plate=ColorRect.new();frame_plate.size=S;frame_plate.color=Color("#101813");frame_plate.mouse_filter=MOUSE_FILTER_IGNORE;add_child(frame_plate)
 viewport=SubViewport.new()
 viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
 viewport.msaa_3d=Viewport.MSAA_DISABLED if low_quality else Viewport.MSAA_2X
 add_child(viewport)
 table_hit=TextureRect.new();table_hit.position=Vector2.ZERO if not night.is_empty() else TABLE.position;table_hit.size=S if not night.is_empty() else TABLE.size
 table_hit.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 if not night.is_empty():table_hit.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 table_hit.texture=viewport.get_texture();table_hit.mouse_filter=MOUSE_FILTER_STOP
 add_child(table_hit);table_hit.gui_input.connect(_table_input)
 SceneResolution.watch(table_hit,viewport,false,Viewport.MSAA_2X if low_quality else -1)
 space=Node3D.new();viewport.add_child(space)
 board_space=Node3D.new();space.add_child(board_space)
 if not night.is_empty():
  board_space.position=BOARD_ORIGIN;board_space.scale=Vector3.ONE*BOARD_SCALE
 var atmosphere:=WorldEnvironment.new()
 atmosphere.environment=Environment.new()
 atmosphere.environment.background_mode=Environment.BG_COLOR
 atmosphere.environment.background_color=Color("#14221d")
 atmosphere.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 atmosphere.environment.ambient_light_color=Color("#cfdbbf")
 atmosphere.environment.ambient_light_energy=.55
 space.add_child(atmosphere);ambient=atmosphere
 camera=Camera3D.new();space.add_child(camera)
 var eye:=board_world(Vector3(0,10.8,6.1))
 camera.transform=Transform3D(Basis.looking_at(board_world(Vector3(0,.70,.18))-eye,Vector3.UP),eye)
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=board_view_size();camera.current=true
 table_transform=camera.transform
 # A small lean over the deal trims foreshortening. Keep the same perspective
 # lens and the same continuous eye rig for the window and Zhuchka.
 if not night.is_empty():
  var seated:=Vector3(0,1.447,-3.420)
  var felt_focus:=Vector3(0,.808,-3.808)
  table_transform=Transform3D(Basis.looking_at(felt_focus-seated,Vector3.UP),seated)
  camera.transform=table_transform
 var eye_window:=Vector3(0,1.438,-3.573)
 window_transform=Transform3D(Basis.looking_at(Vector3(0,.78,-11.2)-eye_window,Vector3.UP),eye_window)
 var eye_dog:=Vector3(.93,1.14,-1.87)
 var bed_focus:=GuardCozy.BED_AT+Vector3(.19,.27,-.11)
 dog_transform=Transform3D(Basis.looking_at(bed_focus-eye_dog,Vector3.UP),eye_dog)
 var table_eye:=GuardDurakTray.PLAYER_EYE
 durak_transform=Transform3D(Basis.looking_at((GuardDurakTray.SURFACE+Vector3(0.,.04,.08))-table_eye,Vector3.UP),table_eye)
 var wood:=_mat("#4d3526")
 if ResourceLoader.exists("res://assets/jobs/guard/pine.png"):
  wood.albedo_color=Color("#b99c79")
  wood.albedo_texture=load("res://assets/jobs/guard/pine.png")
  wood.uv1_triplanar=true;wood.uv1_scale=Vector3(.46,1.,.46)
  wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 var rail:=_mat("#261d17")
 var felt:=_mat("#245747")
 var tile_mat:=_mat("#35443d")
 var plaster:=_mat("#4e6256")
 var brass:=_mat("#8c6437",.38)
 var window:=_mat("#b2ccac")
 window.emission_enabled=true;window.emission=Color("#3a6a55");window.emission_energy_multiplier=.45
 if night.is_empty():
  _box(space,Vector3(0,-.08,0),Vector3(15,.16,10),tile_mat)
  _box(space,Vector3(0,1.3,-4.4),Vector3(15,2.7,.26),plaster)
  _box(space,Vector3(-6.9,1.2,0),Vector3(.32,2.5,8.5),plaster)
  _box(space,Vector3(6.9,1.2,0),Vector3(.32,2.5,8.5),plaster)
  for side in [-1,1]:
   _box(space,Vector3(4.5*side,1.77,-4.23),Vector3(2.6,.96,.06),window)
   _box(space,Vector3(4.5*side,1.77,-4.18),Vector3(.10,.99,.10),rail)
   _box(space,Vector3(4.5*side,1.77,-4.16),Vector3(2.65,.08,.10),rail)
  var craft=preload("res://scripts/visual/interior_craft.gd")
  # This is the older, larger day shift room, not Zhuchka's compact night cabin.
  # Keep the entire footprint of the interactive solitaire layout open.
  craft.mount(space,"archive",Vector3(0,1.10,-4.05),Vector3(1.7,1.45,1.3))
  craft.mount(space,"keepers_cabinet",Vector3(0,0,-3.96),Vector3(2.84,1.23,1.23))
  for wing in [-1,1]:
   craft.mount(space,"club_bench",Vector3(wing*4.44,0,-3.92),Vector3(1.34,.88,.94))
  craft.mount(space,"watch_radio",Vector3(-5.96,1.024,-1.59),Vector3.ONE*1.63)
  craft.mount(space,"dining_table",Vector3(0,-.006,.15),Vector3(6.94,.96,6.49))
  craft.mount(space,"keepers_cabinet",Vector3(-6.05,0,-1.7),Vector3(.88,1.16,2.39))
  craft.mount(space,"keepers_cabinet",Vector3(6.05,0,-1.21),Vector3(.96,1.17,2.28))
  craft.mount(space,"reading_lamp",Vector3(6.05,1.04,-1.21),Vector3(1.63,.65,1.56))
 else:
  booth=preload("res://assets/jobs/guard/keeper-shell-r11.glb").instantiate() as Node3D
  space.add_child(booth)
  cozy=GuardCozy.new();space.add_child(cozy);cozy.setup(booth,low_quality)
  # One common physical card pool, shared by every desk/side-table session.
  # Warm before the shift and reuse; no second 104-card pool for dog games.
  card_spatial_surface=load("res://scripts/cards/spatial/surface_3d.gd").new()
  card_spatial_surface.name="GuardPhysicalCards";space.add_child(card_spatial_surface)
  card_spatial_surface.warm(104);cozy.mark_room(card_spatial_surface);card_spatial_surface.hide()
  var library_asset:PackedScene=preload("res://assets/cards/book_covers/card_library.glb")
  card_library=library_asset.instantiate() as Node3D
  card_library.name="GuardCardLibrary";card_library.position=CARD_LIBRARY_AT;card_library.rotation.y=PI
  space.add_child(card_library);cozy.mark_room(card_library)
  booth_roof=preload("res://assets/jobs/guard/keeper-roof-r11.glb").instantiate()
  space.add_child(booth_roof);booth_roof.show()
  yard=GuardYard.new();space.add_child(yard);yard.setup(not low_quality)
  weather=GuardWeather.new();yard.add_child(weather);weather.setup(night,not low_quality)
  tea=GuardTea.new();space.add_child(tea);tea.setup();tea.drink_camera=camera
  diagnostic=GuardDiagnostic.new();space.add_child(diagnostic);diagnostic.setup()
  sky=GuardSky.new();space.add_child(sky);sky.setup(low_quality)
 if night.is_empty():
  _box(board_space,Vector3(0,.80,.15),Vector3(10.67,.045,5.78),felt)
  for z in [-2.74,3.03]:_box(board_space,Vector3(0,.841,z),Vector3(10.88,.085,.10),brass)
  for x in [-5.3,5.3]:_box(board_space,Vector3(x,.842,.15),Vector3(.10,.09,5.82),brass)
 var key:=DirectionalLight3D.new();space.add_child(key)
 key.rotation_degrees=Vector3(-64,-22,0);key.light_color=Color("#ffdea2");key.light_energy=.78
 key.shadow_enabled=not low_quality;sunlight=key
 var lamp:=OmniLight3D.new();lamp.position=Vector3(5.97,1.42,-1.24) if night.is_empty() else Vector3(.66,1.058,-4.10)
 lamp.light_color=Color("#ffbc79");lamp.light_energy=.82;lamp.omni_range=7.9 if night.is_empty() else 1.65
 space.add_child(lamp);shed_light=lamp
 if not night.is_empty():
  lamp.omni_range=1.35;lamp.light_color=Color("#ffb76d");lamp.light_cull_mask=GuardCozy.INTERIOR_LIGHT_LAYER|CARD_INK_LAYER
  # Use a private copy of the bundled font to avoid changing other UI.
  card_font=ThemeDB.fallback_font.duplicate() as FontFile
  if card_font:
   card_font.generate_mipmaps=true
   card_font.multichannel_signed_distance_field=true
  # Soft warm bounce for the right side of the deal. Isolate the fill to the
  # felt slots and card stock so the rest of the little cabin stays dark.
  card_fill=OmniLight3D.new();card_fill.position=Vector3(.32,1.245,-3.81)
  card_fill.light_color=Color("#ffe6b7");card_fill.omni_range=.94
  card_fill.omni_attenuation=1.0;card_fill.light_cull_mask=CARD_INK_LAYER
  card_fill.light_energy=0.
  space.add_child(card_fill)
 var off:=_mat("#143d31")
 card_mats={"card":_mat("#fff1cc"),"selected":_mat("#ffd37c"),"slot":off,"valid":_mat("#45916e")}
 for n in range(16):
  var col:=n if n<8 else n-8
  var x:=(col-3.5)*(GAP if night.is_empty() else GUARD_GAP)
  var z:=-2.00 if n>=8 else -.43
  var pos:=Vector3(x,SURFACE,z)
  anchors.append(pos)
  slots[n]=_box(board_space,pos,Vector3(CARD_W+.07,.018,CARD_D+.07),off)
  var mark:String=str(n+1) if n<8 else "·" if n<12 else Rules.SHAPES[n-12]
  var stamp:=_text(board_space,pos+Vector3(0,.014,0),mark,Color("#87a996"),.0050)
  slots[n].set_meta("stamp",stamp)
  if is_instance_valid(card_fill):
   slots[n].layers|=CARD_INK_LAYER;stamp.layers|=CARD_INK_LAYER
 cards=Node3D.new();board_space.add_child(cards)
 if not night.is_empty():
  var blank:Node3D=GuardCard.instantiate()
  var stock:=blank.find_child("playing_card",true,false) as MeshInstance3D
  if stock:keeper_card_stock=stock.mesh
  blank.free()
  durak_tray=GuardDurakTray.new()
  space.add_child(durak_tray)
  durak_tray.setup(keeper_card_stock)
 if not night.is_empty():
  var alarm:=Node3D.new()
  alarm.name="DeskClock";alarm.position=(GUARD_CLOCK_AT-BOARD_ORIGIN)/BOARD_SCALE
  # The source mesh lowest point is -.2465. Its .19305m effective scale
  # places the foot directly against the wooden surface, not inside it.
  alarm.scale=Vector3.ONE*GUARD_CLOCK_SCALE
  alarm.rotation_degrees.y=5.0
  board_space.add_child(alarm)
  var clock_mesh:=preload("res://assets/jobs/guard/keeper-clock.glb").instantiate() as Node3D
  alarm.add_child(clock_mesh)
  alarm_face=_text(alarm,Vector3(0,.142,.294),"20:00",Color("#cdfb99"),.00310)
  alarm_face.rotation_degrees.x=-22.0
  alarm_face.shaded=false
  alarm_face.outline_size=3
  alarm_face.outline_modulate=Color("#101813")

func _label(words:String,rect:Rect2,size_px:int,tint:Color)->Label:
 var l:=Label.new();l.clip_text=true;l.text=words
 l.add_theme_font_size_override("font_size",size_px);l.add_theme_color_override("font_color",tint)
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(l);l.position=rect.position;l.size=rect.size;return l

func _button(words:String,rect:Rect2,callback:Callable,on_press:=false)->Button:
 var b:=Button.new();b.text=words;b.position=rect.position;b.size=rect.size
 if on_press:b.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
 b.add_theme_font_size_override("font_size",16);b.add_theme_color_override("font_color",PAPER)
 for st in ["normal","hover","pressed","disabled"]:
  var box:=StyleBoxFlat.new();box.bg_color=Color("#263b2c") if st=="normal" else Color("#345840") if st in ["hover","pressed"] else Color("#202b21")
  box.border_color=Color("#56704f");box.set_border_width_all(1);box.set_corner_radius_all(7)
  b.add_theme_stylebox_override(st,box)
 b.pressed.connect(callback)
 b.gui_input.connect(func(event):
  if event is InputEventScreenTouch and not Input.emulate_mouse_from_touch and event.pressed==on_press and not event.canceled and not b.disabled:
   b.accept_event();callback.call())
 add_child(b);return b

func _command(action:String)->void:
 if action not in ["back","manual"] and _checkin_required():return
 if _guard_asleep() and action!="morning":return
 if not night.is_empty() and night.get("finished",false) and action!="morning":return
 if is_instance_valid(tea) and action in ["back","manual","restart","new"]:tea.save_serving()
 if dispatch.is_valid():dispatch.call(action)

func _build_controls()->void:
 title_label=_label("СОЛИТЕР",Rect2(16,3,155,42),27,GOLD)
 if night.is_empty():_label("БУДКА ОХРАНЫ",Rect2(170,5,170,39),15,AQUA)
 else:shift_countdown=_label("",Rect2(167,5,161,39),15,AQUA)
 status=_label("",Rect2(350,4,375,42) if night.is_empty() else Rect2(320,4,214,42),16,PAPER)
 book_button=_button("Правила" if night.is_empty() else "Книги",Rect2(728,2,101,48),func():
  if night.is_empty():_command("manual")
  else:open_card_games("library"))
 back_button=_button("К смене",Rect2(836,2,108,48),func():_command("back"))
 if night.has(Payroll.KEY):back_button.hide() # R9 ends at the physical gate only.
 if not night.is_empty():
  view_button=_button("Во двор",Rect2(536,2,94,48),func():_set_view(not night.outside))
  dog_button=_button("К Жучке",Rect2(633,2,90,48),func():set_dog_view(not dog_view))
  view_button.tooltip_text="Посмотреть в окно и проверить двор"
  dog_button.tooltip_text="Повернуться налево к Жучке"
 notice=_label("",Rect2(17,448,927,31),17,Color.WHITE)
 if not night.is_empty():
  radio_caption=_label("",Rect2(16,87,650,40),15,Color("#d4e5be"))
  radio_caption.name="ThrashersCaption"
  radio_caption.clip_text=false
  radio_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
  radio_caption.add_theme_color_override("font_shadow_color",Color(0,0,0,.95))
  radio_caption.add_theme_constant_override("shadow_offset_y",2)
  radio_caption.hide()
 if night.is_empty():
  undo_button=_button("Отменить ход",Rect2(16,488,143,48),_undo)
  hint_button=_button("Подсказка",Rect2(165,488,117,48),_hint)
  stack_button=_button("Взять ещё карту",Rect2(288,488,157,48),_extend)
  reset_button=_button("Повторить раздачу",Rect2(603,488,168,48),func():_command("restart"))
  new_button=_button("Новая раздача",Rect2(777,488,167,48),func():_command("new"))
 else:
  undo_button=_button("Отменить ход",Rect2(16,488,135,48),_undo)
  stack_button=_button("Ещё карту",Rect2(258,488,104,48),_extend)
  clock_button=_button("Часы",Rect2(366,488,91,48),_alarm)
  tea_button=_button("Чайник",Rect2(461,488,116,48),_tea_action)
  tea_button.add_theme_font_size_override("font_size",14)
  drink_button=_button("Чай",Rect2(581,488,54,48),_pick_drink)
  drink_button.add_theme_font_size_override("font_size",14)
  drink_button.tooltip_text="Выбрать чай или кофе. Сначала допей чашку."
  coffee_bar=GuardCoffeeBar.new();coffee_bar.brew=tea.coffee
  coffee_bar.position=Vector2(24,505);coffee_bar.size=Vector2(484,18)
  add_child(coffee_bar);coffee_bar.hide()
  coffee_prompt=_label("",Rect2(24,488,542,48),16,PAPER)
  coffee_prompt.hide()
  coffee_lock=_button("Зафиксировать",Rect2(535,488,200,48),_coffee_capture,true)
  coffee_lock.hide()
  coffee_exit=_button("Прервать",Rect2(745,488,199,48),_coffee_exit)
  coffee_exit.hide()
  reset_button=_button("Та же раздача",Rect2(594,488,140,48),_confirm_same_guard_deal)
  new_button=_button("Новый расклад",Rect2(790,488,154,48),_new_deal)
  dogs_button=_button("Позвать Жучку",Rect2(16,488,229,48),func():_intercept("dogs"))
  durak_button=_button("Играть в дурака",Rect2(16,488,300,48),_ask_durak)
  lamp_button=_button("Выключить лампу",Rect2(323,488,300,48),_lamp_action)
  zhuchka_pet_button=_button("Погладить",Rect2(630,488,314,48),_pet_zhuchka)
  diagnostic_button=_button("Щиток →",Rect2(720,394,224,47),_diagnostic_action)
  for i in 3:
   var b:=_button(["I   левая","II   средняя","III   правая"][i],Rect2(16+155*i,488,148,48),func():_diagnostic_select(i))
   b.toggle_mode=true;diagnostic_picks.append(b);b.hide()
  diagnostic_confirm=_button("Подтвердить",Rect2(492,488,187,48),_diagnostic_enter)
  diagnostic_confirm.hide()
  eyelids=ColorRect.new();eyelids.size=S;eyelids.color=Color(0,0,0,0)
  # Curved lids converge on the optical centre instead of dimming the entire screen.
  var lid_shader:=Shader.new()
  lid_shader.code="""shader_type canvas_item;
uniform float closure : hint_range(0.0, 1.0) = 0.0;
void fragment() {
 float x = abs(UV.x - .5) * 2.0;
 float aperture = (1.0 - closure) * (.57 - .07*x*x);
 float d = abs(UV.y - .51);
 float lid = smoothstep(aperture-.025, aperture+.025, d);
 COLOR = vec4(0.0, 0.0, 0.0, closure <= .001 ? 0.0 : (closure >= .995 ? 1.0 : lid));
}"""
  lid_material=ShaderMaterial.new();lid_material.shader=lid_shader;eyelids.material=lid_material
  eyelids.z_index=50;eyelids.mouse_filter=Control.MOUSE_FILTER_IGNORE
  add_child(eyelids)
  sleep_notice=_label("Ты задремал…",Rect2(0,236,960,60),20,Color("#8d9496"))
  sleep_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  sleep_notice.z_index=51;sleep_notice.hide()

func _ensure_card(card:int)->MeshInstance3D:
 var n:MeshInstance3D=card_nodes.get(card)
 if is_instance_valid(n):return n
 if keeper_card_stock:
  n=MeshInstance3D.new();n.mesh=keeper_card_stock
  n.material_override=card_mats.card
  cards.add_child(n)
 else:
  n=_box(cards,Vector3.ZERO,Vector3(CARD_W,.024,CARD_D),card_mats.card)
 var tint:=Color("#951f26") if Rules.red(card) else Color("#171f1c")
 var rank_label:=_text(n,Vector3(-.20,.016,-.53),Rules.face(card),tint,.00335)
 rank_label.name="RankPlate";n.set_meta("rank_plate",rank_label)
 var suit_label:=_text(n,Vector3(.08,.016,.25),Rules.SHAPES[Rules.suit(card)],tint,.0087)
 if is_instance_valid(card_fill):
  n.layers|=CARD_INK_LAYER
  rank_label.layers|=CARD_INK_LAYER;suit_label.layers|=CARD_INK_LAYER
  if card_font:rank_label.font=card_font;suit_label.font=card_font
  rank_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT;rank_label.position.x=-.415
  rank_label.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  suit_label.texture_filter=rank_label.texture_filter
 card_nodes[card]=n
 return n

func _add_card(card:int,location:int,row:int,pos:Vector3,animate:bool,gap:=-1.0)->void:
 var n:=_ensure_card(card)
 var was_visible:=n.visible and n.has_meta("dealt")
 if deal_card_order>=0:
  var order:=deal_card_order
  deal_card_order+=1
  n.position=Vector3(3.43,SURFACE+.045+float(51-order)*.001,-2.14)
  var motion:=create_tween()
  motion.tween_interval(float(order)*.012)
  motion.tween_property(n,"position",pos,.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 elif not was_visible or not animate:n.position=pos
 elif n.position.distance_to(pos)>.04:create_tween().tween_property(n,"position",pos,.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 n.set_meta("dealt",true);n.show()
 n.material_override=card_mats.selected if location==selected.x and row>=selected.y else card_mats.card
 var rank_label:Label3D=n.get_meta("rank_plate")
 # A long cascade exposes a thinner strip. Leave a margin above the
 # next raised card, sizing the whole rank+symbol to that exposed strip.
 var rank_scale:=.00335 if night.is_empty() else CARD_RANK_SCALE
 if gap>0.0:
  var strip:=gap-.034
  rank_label.pixel_size=minf(rank_scale,strip/(116.0 if night.is_empty() else 92.0))
  rank_label.position.z=-CARD_D*.5+.010+strip*.5
 else:
  rank_label.pixel_size=rank_scale
  rank_label.position.z=-.53 if night.is_empty() else -.49
 positions.append({"location":location,"row":row,"pos":pos})

func _redraw_cards(animate:bool)->void:
 positions.clear()
 for id in range(16):
  var slot:MeshInstance3D=slots[id]
  var valid:=selected.x>=0 and Rules.error(state,selected.x,selected.y,id).is_empty()
  var show_slot:bool=state.get("dealt",true) and (id!=11 or Rules.free_cells(state)==4) and not solo_parked() and card_spatial_kind!="solo"
  slot.visible=show_slot
  var stamp:Label3D=slot.get_meta("stamp")
  stamp.visible=show_slot
  slot.material_override=card_mats.selected if hint_to==id else card_mats.valid if valid and not night.has(Payroll.KEY) else card_mats.slot
 var active:Dictionary={}
 for i in range(8):
  var stack:Array=state.cols[i]
  var gap:=minf(.32,2.66/maxf(1,stack.size()-1))
  for j in range(stack.size()):
   active[stack[j]]=true
   _add_card(stack[j],i,j,anchors[i]+Vector3(0,.023+j*.010,j*gap),animate,gap if j<stack.size()-1 else -1.0)
 for i in range(4):
  if state.free[i]>=0:
   active[state.free[i]]=true
   _add_card(state.free[i],i+8,0,anchors[i+8]+Vector3(0,.025,0),animate)
  if state.home[i]>0:
   var top:=i*13+int(state.home[i])-1
   active[top]=true
   _add_card(top,i+12,0,anchors[i+12]+Vector3(0,.025,0),animate)
 for card in card_nodes:
  if not active.has(card):card_nodes[card].hide()
 status.text="В домах %d / 52   ·   Ходов %d"%[Rules.count_home(state),state.moves]
 undo_button.disabled=state.undo.is_empty()
 stack_button.disabled=selected.x<0 or selected.x>=8 or selected.y<=0 or Rules.selection(state,selected.x,selected.y-1).is_empty()

func _set_notice(text:String,tint:Color=PAPER)->void:
 notice.text=text;notice.add_theme_color_override("font_color",tint)

func _pick(screen_at:Vector2)->Vector2i:
 var uv:=screen_at/table_hit.size*Vector2(viewport.size)
 var origin:=camera.project_ray_origin(uv)
 var ray:=camera.project_ray_normal(uv)
 if not night.is_empty():origin=(origin-BOARD_ORIGIN)/BOARD_SCALE
 var row:=Vector2i(-1,-1)
 var top:float=-INF
 # Use the lifted surface of each actual card. Flattening the hit ray to the
 # felt made rank strips near the front of a deep cascade hit the next card.
 for tile:Dictionary in positions:
  var center:Vector3=tile.pos
  var surface:=center.y+.012
  if surface<top:continue
  var hit:=origin+ray*((surface-origin.y)/ray.y)
  if absf(center.x-hit.x)>CARD_W*.515 or absf(center.z-hit.z)>CARD_D*.5+.002:continue
  top=surface;row=Vector2i(tile.location,tile.row)
 if row.x>=0:return row
 var resting:=origin+ray*((SURFACE-origin.y)/ray.y)
 for i in range(16):
  var at:Vector3=anchors[i]
  if absf(at.x-resting.x)<CARD_W*.58 and absf(at.z-resting.z)<CARD_D*.51:return Vector2i(i,-1)
 return row

func _table_input(event:InputEvent)->void:
 if is_instance_valid(intellectual_venue) and (is_instance_valid(intellectual_venue.host) or is_instance_valid(intellectual_venue.book_reader)):
  intellectual_venue.input(event);table_hit.accept_event();return
 if is_instance_valid(card_game_host):
  _cards_spatial_input(event);table_hit.accept_event();return
 if is_instance_valid(head_look) and head_look.input(event):table_hit.accept_event();return
 if checkin_waiting():
  if event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed:_checkin_required()
  table_hit.accept_event();return
 if is_instance_valid(supply) and supply.open_now():table_hit.accept_event();return
 if _guard_asleep() or coffee_view or coffee_discard_view:table_hit.accept_event();return
 # Props and the electrical panel use explicit contextual controls.
 # Picking cards on the tabletop remains an intentional local exception.
 if diagnostic_view:table_hit.accept_event();return
 if salt!=null and salt.take_input(event):return
 var id:int=-2
 var pressed:bool=false
 var at:Vector2
 if event is InputEventScreenTouch:
  id=event.index;pressed=event.pressed;at=event.position
  if event.canceled:down.erase(id);table_hit.accept_event();return
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;pressed=event.pressed;at=event.position
 else:return
 if view_in_motion:table_hit.accept_event();return
 if pressed:down[id]=at
 elif down.has(id):
  var start:Vector2=down[id]
  down.erase(id)
  var delta:=at-start
  # All world-object inspection is dispatched by the contextual HUD.
  if not night.is_empty() and not is_at_table():
   table_hit.accept_event();return
  if delta.length()>21.0:
   var from:=_pick(start)
   if not Rules.selection(state,from.x,from.y).is_empty():selected=from
  _activate(_pick(at))
 table_hit.accept_event()

func _activate(pos:Vector2i)->void:
 if _checkin_required():return
 if solo_parked() or busy or state.done or deal_animation_left>0. or guard_overlay_open() or (not night.is_empty() and (not is_at_table() or night.finished)):return
 if pos.x<0:
  selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(false);return
 if selected.x>=0 and selected.x!=pos.x:
  var result:=Rules.move(state,selected.x,selected.y,pos.x)
  if result.ok:
   if is_instance_valid(sound):sound.card_contact()
   selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(true)
   _set_notice("Ход принят.",AQUA)
   if state.done:
    if night.is_empty():
     busy=true;_set_notice("Все четыре масти на месте. Смена закрыта!",GOLD);_command("win")
    else:
     if night.has(Payroll.KEY):
      var reward:=Payroll.book_deal(night,int(state.get("level",0)))
      _set_notice("Пасьянс собран · +$%d к зарплате. Доступен новый расклад."%reward,GOLD)
     else:_set_notice("Пасьянс собран. 100% сохранены — можно раздать ещё.",GOLD)
     _refresh_watch()
   return
  _set_notice(result.reason,Color("#ffcba1"))
  return
 var row:int=pos.y
 if row<0 and pos.x>=8 and pos.x<12:row=0
 if Rules.selection(state,pos.x,row).is_empty():
  _set_notice("Не лежит свободная карта или цепочка другого цвета.",Color("#ffcba1"));return
 selected=Vector2i(pos.x,row);hint_to=-1;_redraw_cards(false)
 var count:=Rules.selection(state,selected.x,selected.y).size()
 var first:int=Rules.selection(state,selected.x,selected.y)[0]
 _set_notice(("Выбрано: %s · карт %d." if night.has(Payroll.KEY) else "Выбрано: %s · карт %d. Зелёные места принимают ход.")%[Rules.face(first),count],AQUA)

func _extend()->void:
 if selected.x<0 or selected.y<=0:return
 _activate(Vector2i(selected.x,selected.y-1))

func _undo()->void:
 if _checkin_required():return
 if solo_parked() or busy or deal_animation_left>0. or guard_overlay_open() or (not night.is_empty() and (state.done or night.finished)):return
 if Rules.undo(state):
  selected=Vector2i(-1,-1);hint_to=-1;_redraw_cards(true);_set_notice("Предыдущий ход отменён.",AQUA)

func _hint()->void:
 if night.has(Payroll.KEY) or _checkin_required():return
 if busy or (not night.is_empty() and (state.done or night.finished)):return
 var move:=Rules.hint(state)
 if move.is_empty():
  _set_notice("Нет доступного хода. Отмени ход или повтори раздачу.",GOLD);return
 selected=Vector2i(move[0],move[1]);hint_to=move[2];_redraw_cards(false)
 _set_notice("Подсвечен допустимый ход. Чтобы открыть карты, освобождай целые столбцы.",AQUA)


func is_at_table()->bool:
 if is_instance_valid(head_look) and is_instance_valid(head_look.get("walk")) and head_look.walk.active:return false
 return night.is_empty() or (not night.outside and not dog_view and not diagnostic_view and not coffee_view and not coffee_discard_view and (not is_instance_valid(supply) or not supply.open_now()))

func _set_view(outside:bool,animate:=true)->void:
 _switch_guard_view("yard" if outside else "desk",animate)

func set_dog_view(enabled:bool,animate:=true)->void:
 _switch_guard_view("dog" if enabled else "desk",animate)

func _switch_guard_view(view:String,animate:bool)->void:
 _close_durak()
 if night.is_empty() or (_guard_asleep() and animate) or (night.finished and animate):return
 if view!="supply" and is_instance_valid(head_look) and head_look.retract_peek(_switch_guard_view.bind(view,animate)):return
 if salt!=null:salt.leave()
 if is_instance_valid(head_look):head_look.reset_for_view(view)
 if view!="supply" and is_instance_valid(supply):supply.moved_to_other_view()
 if coffee_view and view!="coffee" and tea.coffee.active():
  tea.coffee.spoil("Заваривание прервано. Кофе испорчен.")
  tea.save_serving()
 if coffee_discard_view and view!="discard" and tea.coffee.disposing():return
 coffee_view=view=="coffee";coffee_discard_view=view=="discard"
 var outside:=view=="yard" or coffee_discard_view
 if diagnostic_view and view!="diagnostic":
  diagnostic.set_open(false);diagnostic.set_lamps(0)
  attention.sequence.clear();attention.reading=false
 diagnostic_view=view=="diagnostic"
 night.outside=outside;dog_view=view=="dog"
 if dog_view and is_instance_valid(zhuchka_link):
  if _has_live_deal():
   selected=Vector2i(-1,-1);hint_to=-1;down.clear()
   if is_instance_valid(sound):sound.outside(false)
   _redraw_cards(false)
   _open_durak()
   return
  zhuchka_link.player_near()
 selected=Vector2i(-1,-1);hint_to=-1;down.clear()
 var goal:=window_transform if outside else dog_transform if dog_view else guard_warm_diagnostic_view() if diagnostic_view else table_transform
 if coffee_view:goal=tea.coffee.camera_pose(GuardTea.CUP)
 if view=="supply" and is_instance_valid(supply):goal=supply.pose()
 if is_instance_valid(camera_tween):camera_tween.kill()
 booth_roof.show()
 table_hit.modulate.a=1.0
 _set_guard_lens(view)
 var goal_fov:=71.0 if dog_view else 41.0 if coffee_view else supply.lens() if view=="supply" else 56.0
 view_in_motion=animate
 if animate:
  if view=="supply" and supply.view_key() in ["door","peek","delivery_approach"]:
   if camera.position.z < -2.35:
    _guard_walk_to(goal,goal_fov,_refresh_watch)
   else:
    camera_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
    camera_tween.tween_property(camera,"transform",goal,.58)
    camera_tween.parallel().tween_property(camera,"fov",goal_fov,.58)
    camera_tween.tween_callback(func():
     view_in_motion=false
     _refresh_watch())
   if is_instance_valid(sound):sound.outside(false)
   _apply_booth_light();_redraw_cards(false)
   _refresh_watch();return
  # No cut, screen fade, roof toggle or change of projection. Maintain a
  # tiny lean and rotate the head about an eye that remains inside the booth.
  camera_tween=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
  camera_tween.tween_property(camera,"transform",goal,.58)
  if not is_equal_approx(camera.fov,goal_fov):camera_tween.parallel().tween_property(camera,"fov",goal_fov,.58)
  camera_tween.tween_callback(func():
    view_in_motion=false
    _refresh_watch())
 else:
  camera.transform=goal;camera.fov=goal_fov
 if is_instance_valid(sound):sound.outside(outside)
 _apply_booth_light()
 _redraw_cards(false)
 if not is_instance_valid(head_look):
  _set_notice("У окна." if outside else "Коснись Жучки, чтобы погладить. Или предложи сыграть." if dog_view else "Диагностика отключившегося контура." if diagnostic_view else "Справа Жучка. Прямо окно во двор.",AQUA)
 _refresh_watch()

# Walking focus only for the rear service door. Stay within the room and
# arc around the actual chair before aligning to the center of the doorway.
func _guard_walk_to(goal:Transform3D,lens:float,done:Callable)->void:
 var start:Transform3D=camera.transform
 var initial_lens:float=camera.fov
 var heading_out:bool=start.origin.z<goal.origin.z
 var turn_first:=.22 if heading_out else .28
 var seat_side:=Vector3(-.88,1.53,-3.16)
 var aisle:=Vector3(-.62,1.56,-1.92)
 var first:=seat_side if heading_out else aisle
 var second:=aisle if heading_out else seat_side
 if is_instance_valid(camera_tween):camera_tween.kill()
 view_in_motion=true
 camera_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 camera_tween.tween_method(func(t:float):
  var u:=1.-t
  var eye:=u*u*u*start.origin+3.*u*u*t*first+3.*u*t*t*second+t*t*t*goal.origin
  eye.y+=.019*sin(TAU*2.*t)*sin(PI*t)
  camera.transform=Transform3D(start.basis.slerp(goal.basis,smoothstep(0.,turn_first+.50,t)),eye)
  camera.fov=lerpf(initial_lens,lens,smoothstep(0.,1.,t))
 ,0.,1.,1.24)
 camera_tween.tween_callback(func():
  view_in_motion=false
  done.call())

func _set_guard_lens(view:String)->void:
 # All three views are the same live camera and miniature physical booth.
 camera.projection=Camera3D.PROJECTION_PERSPECTIVE
 # Desk-to-window never changes field of view. Other lenses are eased.
 camera.near=.025
 camera.size=board_view_size()

func _has_live_deal()->bool:
 return is_instance_valid(durak_panel) and durak_panel.has_live_deal() and not night.finished

func _ask_durak()->void:
 if _checkin_required():return
 if dog_view and not night.finished and not _guard_asleep():durak_requested.emit()

func _pet_zhuchka()->void:
 if (not dog_view and not (is_instance_valid(head_look) and head_look.looking and head_look.tool=="dog")) or night.finished or _guard_asleep() or not is_instance_valid(zhuchka_link):return
 if zhuchka_link.pet():_set_notice("Ты погладил Жучку.",AQUA)

func guard_door_opened()->void:
 if is_instance_valid(zhuchka_link):zhuchka_link.door_opened()

func _lamp_action()->void:
 # Retain the old physical wall switch as furnishing, but prevent it from
 # bypassing the required outdoor breaker operation.
 if night.is_empty() or night.finished or _guard_asleep():return
 _set_notice("Освещение — щиток с рубильниками справа снаружи.",GOLD)

func toggle_guard_breaker(key:String)->bool:
 if not is_instance_valid(breaker_bank) or not breaker_bank.valid_key(key):return false
 if not power_available:
  _set_notice("Нет питания. Сначала ремонт щитка в сторожке.",GOLD)
  return false
 if not breaker_bank.toggle(key):return false
 _guard_interaction_audio("breaker",breaker_bank.target_point(key),-8.,true)
 _sync_breaker_bank()
 _set_notice("Рубильник переключён · %d Вт / %d Вт."%[roundi(_guard_load_watts()),roundi(GuardGrid.CAPACITY_W)],AQUA)
 _refresh_watch()
 return true

func _guard_load_watts()->float:
 if power_grid==null or not power_available:return 0.
 return GuardGrid.load_watts(is_instance_valid(tea) and tea.heating,power_grid.mask())

func _sync_breaker_bank(immediate:=false)->void:
 if power_grid==null:return
 lamp_on=power_available and power_grid.is_on(GuardGrid.CEILING)
 desk_lamp_on=power_available and power_grid.is_on(GuardGrid.DESK)
 if is_instance_valid(yard):yard.set_breakers(power_grid.mask())
 if is_instance_valid(breaker_bank):breaker_bank.sync(immediate)
 _apply_booth_light()

func _apply_booth_light()->void:
 var powered:bool=yard.power_available
 var enabled:bool=desk_lamp_on and powered
 var room_enabled:bool=lamp_on and powered
 var door_enabled:bool=powered and power_grid!=null and power_grid.is_on(6)
 shed_light.visible=enabled
 shed_light.light_energy=lerpf(.65,1.15,local_darkness) if enabled else 0.0
 card_fill.visible=enabled
 card_fill.light_energy=TABLE_FILL_ENERGY if enabled else 0.0
 cozy.set_lamp(enabled,local_darkness,powered,room_enabled,door_enabled)
 tea.coffee.light(enabled and coffee_view)
 if is_instance_valid(supply):
  supply.lighting(powered,local_darkness,true)
  if is_instance_valid(supply.props) and is_instance_valid(supply.props.court_light):
   var light:Light3D=supply.props.court_light
   if light.light_cull_mask!=1:light.light_cull_mask=1
   if light.visible!=door_enabled:light.visible=door_enabled
   var energy:=1.09 if door_enabled else 0.
   if not is_equal_approx(light.light_energy,energy):light.light_energy=energy
 if is_instance_valid(alarm_face):alarm_face.visible=powered

func _tea_action()->void:
 if _checkin_required():return
 if not is_instance_valid(tea) or night.finished or (not is_at_table() and not (is_instance_valid(head_look) and head_look.looking)) or _guard_asleep():return
 var missing:String=tea.waiting_supply()
 if not missing.is_empty():
  _set_notice(missing,GOLD);return
 if supply_stock.is_empty() and tea.chosen=="coffee" and tea.amount<=.05 and tea.heat>=tea.POUR_HEAT and tea.cups_left>0 and not tea.coffee.spoiled() and not tea.coffee_affordable():
  _set_notice("На дрип-пакет нужно $%d. Чай по-прежнему бесплатный."%tea.coffee.PRICE,GOLD)
  return
 var was_heating:bool=tea.heating
 if tea.amount>.05 and is_instance_valid(salt) and salt.aimed:salt.leave()
 tea.act()
 if was_heating and not tea.heating:_guard_interaction_audio("kettle_switch",tea.to_global(GuardTea.KETTLE),-10.)
 tea.save_serving();_refresh_watch()

func _pick_drink()->void:
 if _checkin_required():return
 if not is_instance_valid(tea) or night.finished or (not is_at_table() and not (is_instance_valid(head_look) and head_look.looking)) or _guard_asleep():return
 if tea.toggle_drink():
  tea.save_serving()
  _set_notice("Кофе восстановит бодрость. Нужен дрип из шкафчика." if tea.chosen=="coffee" else "Для каждой чашки нужен чайный пакетик.",AQUA)
  _refresh_watch()

func _coffee_look(view:String)->void:
 if is_instance_valid(head_look) and is_instance_valid(head_look.get("walk")) and head_look.walk.active:head_look.walk.suspend()
 if view=="yard":coffee_discard_view=false
 _switch_guard_view(view,true)
 if view=="discard":_set_notice("Выливаешь испорченный кофе в окно.",GOLD)
 elif view=="coffee":
  coffee_previous_hint=""
  _set_notice("Три пролива. Нужен хотя бы один точный и ни одного промаха.",AQUA)

func _coffee_capture()->void:
 if not coffee_view or _guard_asleep() or night.finished:return
 if tea.coffee.latch():
  tea.save_serving();_coffee_controls()

func _coffee_exit()->void:
 if not coffee_view or _guard_asleep() or night.finished:return
 if tea.coffee.spoiled():
  if tea.coffee.discard():
   tea.save_serving();_coffee_look("discard")
 else:
  if is_instance_valid(head_look):head_look.restore_from_focus()
  else:_switch_guard_view("desk",true)

func _coffee_controls()->void:
 if not is_instance_valid(coffee_bar):return
 var active:bool=coffee_view and not _guard_asleep() and not night.finished
 coffee_exit.visible=active
 coffee_prompt.visible=active and not tea.coffee.showing_qte()
 coffee_lock.visible=active and tea.coffee.showing_qte()
 coffee_bar.frame()
 if not active:coffee_bar.hide();return
 var brew=tea.coffee
 coffee_exit.text="Вылить в окно" if brew.spoiled() else "‹ Обзор" if brew.phase=="ready" else "Прервать"
 coffee_lock.disabled=not brew.playable()
 var next:=mini(brew.finished_pours+1,brew.ROUNDS)
 if brew.showing_qte():
  coffee_lock.text="Точно!" if brew.locked==2 else "Сойдёт" if brew.locked==1 else "Стоп · %d/%d"%[next,brew.ROUNDS]
  # Clock time continues. Only show extraction instructions over an empty notice.
  var hint:="Пролив %d из %d · золотой центр — точно, серый — сойдёт."%[next,brew.ROUNDS]
  if hint!=coffee_previous_hint:
   coffee_previous_hint=hint
   if not _audible_watch_warning():_set_notice("Центр — точно. Серый — сойдёт.",PAPER)
 elif brew.phase=="drain":
  if notice.text=="Центр — точно. Серый — сойдёт.":_set_notice("",AQUA)
  coffee_prompt.text="Пролив %d/%d · вода просачивается через фильтр…"%[next,brew.ROUNDS]
 elif brew.phase=="setup":
  coffee_prompt.text="Раскрываешь пакет и ставишь его на кружку…"
 elif brew.spoiled():
  coffee_prompt.text=brew.ending_reason
  if notice.text=="Центр — точно. Серый — сойдёт.":_set_notice("",AQUA)
 elif brew.phase=="ready":
  coffee_prompt.text="Кофе готов. Допей кружку, чтобы вернуть 100% бодрости."
  if notice.text=="Центр — точно. Серый — сойдёт.":_set_notice("",AQUA)

func can_deal_guard()->bool:
 return night.has(Payroll.KEY) and not night.finished and not checkin_waiting() and not _guard_asleep() and not view_in_motion and is_at_table() and not guard_overlay_open() and (card_games.slots.has("guard:solo") or not state.get("dealt",true) or state.done)

func _choose_guard_deal(level:int)->bool:
 if not can_deal_guard() or level not in [0,1,2]:return false
 var ledger:Dictionary=night[Payroll.KEY]
 var number:=int(ledger.deal)+1
 var next:=Rules.certified_deal(state.variant,level,number)
 # Replay every generated deal with the actual rules before exposing it.
 var replay:Dictionary=next.state.duplicate(true)
 for mv:Array in next.solution:
  if not Rules.move(replay,mv[0],mv[1],mv[2],false).ok:
   push_error("Generated guard deal is not certified.")
   return false
 if not replay.done or not Rules.valid(next.state):return false
 ledger.deal=number
 state.merge(next.state,true)
 selected=Vector2i(-1,-1);hint_to=-1
 deal_card_order=0;deal_animation_left=.94
 _redraw_cards(true)
 deal_card_order=-1
 _set_notice(["Обычный расклад · 4 свободные ячейки.","Сложный расклад · 3 свободные ячейки.","Экспертный расклад · стопки только по масти."][level],GOLD)
 _refresh_watch()
 return true

func can_repeat_guard_deal()->bool:
 return night.has(Payroll.KEY) and not night.finished and not checkin_waiting() and not _guard_asleep() and not view_in_motion and is_at_table() and not guard_overlay_open() and state.get("deal_kind","")==Rules.SHUFFLED_DEAL_KIND and state.get("dealt",true) and not state.done and int(state.moves)>0

func _confirm_same_guard_deal()->void:
 if not night.has(Payroll.KEY):_command("restart");return
 if not can_repeat_guard_deal():return
 _make_guard_overlay("repeat",Rect2(267,161,426,228),GOLD)
 _guard_overlay_label("ПОВТОРИТЬ ЭТОТ РАСКЛАД?",Rect2(20,12,386,46),22,GOLD)
 _guard_overlay_label("Те же карты, без выплаты. Время смены не вернётся.",Rect2(20,65,386,60),17,PAPER)
 _guard_overlay_button("Заново",Rect2(20,152,186,48),_repeat_guard_deal)
 _guard_overlay_button("Продолжить",Rect2(216,152,190,48),close_guard_overlay)
 _refresh_watch()

func _repeat_guard_deal()->void:
 if guard_overlay_kind!="repeat":return
 close_guard_overlay()
 if not can_repeat_guard_deal():return
 var same:=Rules.same_guard_deal(state,int(night[Payroll.KEY].deal))
 if same.is_empty():return
 state.merge(same,true)
 selected=Vector2i(-1,-1);hint_to=-1
 deal_card_order=0;deal_animation_left=.94
 _redraw_cards(true)
 deal_card_order=-1
 _set_notice("Тот же расклад. Часы и заработок не изменились.",GOLD)
 _refresh_watch()

func _pick_guard_deal(level:int)->void:
 if guard_overlay_kind!="deal":return
 close_guard_overlay()
 _choose_guard_deal(level)

func _new_deal()->void:
 if night.has(Payroll.KEY) and card_games.slots.has("guard:solo"):
  open_card_games("solo");return
 if night.has(Payroll.KEY):
  if _checkin_required():return
  if not can_deal_guard():
   if state.get("dealt",true) and not state.done and not night.finished:_set_notice("Сначала соберите текущий расклад.",GOLD)
   return
  _make_guard_overlay("deal",Rect2(267,117,426,308),GOLD)
  _guard_overlay_label("НОВЫЙ РАСКЛАД",Rect2(20,12,386,42),24,GOLD)
  var labels:=["Обычный · FreeCell (4 ячейки)","Сложный · FreeCell (3 ячейки)","Эксперт · по одной масти"]
  for i in labels.size():
   _guard_overlay_button("%s   +$%d"%[labels[i],Payroll.PRIZES[i]],Rect2(20,60+62*i,386,54),_pick_guard_deal.bind(i))
  _guard_overlay_button("Другие пасьянсы",Rect2(20,246,216,44),func():close_guard_overlay();open_card_games("solo"))
  _guard_overlay_button("Отмена",Rect2(247,246,159,44),close_guard_overlay)
  _refresh_watch()
  return
 var solved:bool=state.done
 _command("new")
 if solved and not state.done:
  selected=Vector2i(-1,-1);hint_to=-1
  _redraw_cards(false)
  _set_notice("Новая раскладка. За смену уже засчитано 100%.",GOLD)
  _refresh_watch()

func _alarm()->void:
 if night.is_empty():return
 _set_notice("Будильник %s · %d/52 карт: $%d · штраф $%d · итог $%d."%[GuardNight.clock(night),GuardNight.earned_cards(state),GuardNight.gross(state),GuardNight.penalty(state),GuardNight.pay(state)],GOLD)

func _zhuchka_available()->bool:
 return is_instance_valid(cozy) and is_instance_valid(cozy.dog) and cozy.dog.has_method("_leg") and cozy.dog.get("skeleton")!=null

func _guard_dog_in_motion()->bool:
 return _zhuchka_available() and cozy.dog.has_meta("yard_driver")

func _guard_dog_block_reason()->String:
 if night.is_empty() or night.finished or _guard_asleep():return "Смена недоступна."
 if not _zhuchka_available():return "Жучки нет рядом."
 if is_instance_valid(raccoons) and raccoons.busy():return "Жучка отбивается от енотов."
 if night.dogs>0.0:return "Жучка отдыхает · %d с."%ceili(night.dogs)
 if _guard_dog_in_motion():return "Жучка ещё во дворе."
 if GuardNight.active(night) and int(night.get("dog_wait_visit",-1))==int(night.index):return "Жучка уже выходит…"
 if GuardRadio.active(night) and float(night.radio.dog_due)>0.0:return "Жучка уже выходит…"
 return ""

func _guard_dog_action_ready()->bool:
 return _guard_dog_block_reason().is_empty()

func _intercept(action:String)->void:
 if _checkin_required():return
 if _guard_asleep():return
 if action=="dogs":
  var reason:=_guard_dog_block_reason()
  if not reason.is_empty():
   _set_notice(reason,GOLD);return
  if is_instance_valid(sound) and sound.has_method("call_zhuchka"):sound.call_zhuchka(float(supply_stock.get("satiety",100.)))
  if not supply_stock.is_empty():
   var appetite:=GuardSupply.dog_mode(supply_stock.satiety)
   if appetite=="refuse":_set_notice("Жучка слишком голодна. Она не выйдет.",GOLD);return
   if GuardRadio.dog_eligible(night):
    _wave_dogs();return
   if not GuardNight.active(night):
    _search_with_zhuchka(appetite=="slow");return
   if appetite=="slow":
    night.dog_wait_visit=night.index;night.dog_wait_at=float(night.seconds)+GuardSupply.SLOW_RESPONSE
    _set_notice("Жучка неохотно поднимается…",GOLD);return
   _send_zhuchka(false,false)
   return
 if night.is_empty() or not GuardNight.intercept(night,action):return
 if is_instance_valid(sound):sound.cue(action)
 _set_notice("Жучка спугнула вора." if action=="dogs" else "Предупредительный сигнал: вор отступает.",AQUA)
 _refresh_watch()

func _search_with_zhuchka(slow:bool)->void:
 # A blind check spends exactly the same cooldown and effort as a dispatch,
 # but does not touch raid state or preempt a visit that starts afterwards.
 var satiety:=float(supply_stock.satiety)
 night.dogs=GuardSupply.dog_cooldown(satiety)
 night.dog_search_until=minf(float(night.seconds)+8.0,GuardNight.duration(night))
 night.dog_search_slow=slow
 supply_stock.satiety=maxf(0.,satiety-GuardSupply.CHASE_COST)
 _set_notice("Жучка вышла проверить двор.",AQUA)
 _refresh_watch()

func _send_zhuchka(automatic:bool,miss:bool)->void:
 var appetite:=float(supply_stock.satiety)
 if not GuardNight.intercept(night,"dogs",true,GuardSupply.dog_cooldown(appetite),miss):return
 night.dog_wait_visit=-1
 night.dog_slow=appetite<50.
 supply_stock.satiety=maxf(0.,appetite-GuardSupply.CHASE_COST)
 if is_instance_valid(sound):sound.cue("dogs")
 if not _guard_asleep():_set_notice("Вор убежал с мешком: Жучка не успела." if miss else "Жучка сама погналась за вором." if automatic else "Жучка спугнула вора.",GOLD if miss else AQUA)
 _refresh_watch()

func _wave_dogs()->void:
 if not GuardRadio.dog_eligible(night):return
 var appetite:=GuardSupply.dog_mode(supply_stock.satiety)
 if appetite=="refuse":_set_notice("Жучка голодна и не выйдет.",GOLD);return
 if appetite=="slow":
  if night.radio.dog_due<=0.:night.radio.dog_due=float(night.seconds)+GuardSupply.SLOW_RESPONSE
  _set_notice("Жучка медленно поднимается…",GOLD);return
 var scared:=GuardRadio.send_dog(night,supply_stock,true)
 if scared>0:_wave_dog_cue(scared)

func _wave_dog_cue(count:int)->void:
 if is_instance_valid(sound):sound.cue("dogs")
 if not _guard_asleep():_set_notice("Жучка сдержала налётчиков: %d."%count,AQUA)

func _radio_events()->void:
 var cues:=GuardRadio.step(night)
 if "radio" in cues:
  if is_instance_valid(supply.props):supply.props.play_radio_warning(int(night.seed),float(night.radio.begin))
  if not _guard_asleep():_set_notice("Thrashers Radio · "+GuardChatter.warning_text(night),GOLD)
 var ambient_radio:=GuardChatter.sample(night)
 if is_instance_valid(radio_caption):
  var near_radio:=is_instance_valid(supply.props.radio) and camera.global_position.distance_to(supply.props.radio.global_position)<9.
  radio_caption.visible=not ambient_radio.is_empty() and not _guard_asleep() and near_radio and not night.finished
  if radio_caption.visible:radio_caption.text="Thrashers Radio · "+str(ambient_radio.text)
 if ambient_radio.get("start",false) and is_instance_valid(supply.props) and not _guard_asleep():
  # Existing approved archival recording is intentionally generic mumble;
  # fictional Russian captions are not literal translations.
  supply.props.play_radio_warning(int(night.seed),float(ambient_radio.at))
 var scared:=GuardRadio.dog_step(night,supply_stock) if _zhuchka_available() and not _guard_dog_in_motion() else 0
 if scared>0:_wave_dog_cue(scared)
 if "loss" in cues and not _guard_asleep():_set_notice("Налётчики унесли мешок · −⅙ заработка." if night.has(Payroll.KEY) else "Налётчики унесли мешок · −$%d."%GuardNight.PENALTY,GOLD)

func _dog_supply()->void:
 if supply_stock.is_empty() or not _zhuchka_available() or _guard_dog_in_motion() or not GuardNight.active(night) or night.dogs>0.:return
 if GuardSupply.dog_mode(supply_stock.satiety)=="auto":_send_zhuchka(true,false);return
 if int(night.get("dog_wait_visit",-1))!=int(night.index) or float(night.get("dog_wait_at",INF))>night.seconds:return
 var miss:=GuardSupply.slow_miss(night)
 if miss and not bool(GuardNight.pickup_phase(night).get("has_contact",false)):return
 _send_zhuchka(true,miss)

func _audible_watch_warning()->bool:
 # No omniscient "thief" indicator while a real quiet visitor slips by or
 # thunder ate the approach cue. Zhuchka can still visibly prick her ears.
 return not _guard_asleep() and not diagnostic_view and night.stage=="approach" and night.seconds>=night.started+.65 and GuardWeather.step_heard(night,weather.rain,weather.rumble,sound.has_open_aperture() if is_instance_valid(sound) else false)

func _refresh_watch()->void:
 if night.is_empty() or not is_instance_valid(view_button):return
 _sync_parked_solo()
 # The radial HUD owns its controls. Do not transiently show legacy buttons
 # then hide them again in the same frame (visibility/layout/redraw signals).
 var modern:=is_instance_valid(head_look)
 var at_table:=is_at_table()
 var wave:=GuardRadio.active(night)
 var available:bool=(GuardRadio.dog_eligible(night) if wave else GuardNight.active(night)) and night.outside and not night.finished
 if salt!=null:salt.refresh()
 var cooldown:=ceili(night.dogs)
 var caption_view:="К столу" if night.outside else "Во двор"
 if view_button.text!=caption_view:view_button.text=caption_view
 if not modern:dogs_button.visible=night.outside
 var zhuchka_present:=_zhuchka_available()
 var diet:=GuardSupply.dog_mode(supply_stock.get("satiety",100.)) if not supply_stock.is_empty() else ""
 var hungry_wait:bool=(night.radio.dog_due>0. and not night.radio.dog_used) if wave else int(night.get("dog_wait_visit",-1))==int(night.index) and GuardNight.active(night)
 if not modern:dogs_button.disabled=not available or cooldown>0 or not zhuchka_present or hungry_wait or diet=="refuse"
 var caption_dogs:="Жучка недоступна" if not zhuchka_present else ("Жучка · %d с"%cooldown if cooldown>0 else "Позвать Жучку")
 if diet=="refuse":caption_dogs="Жучка голодна"
 elif hungry_wait:caption_dogs="Жучка выходит…"
 if dogs_button.text!=caption_dogs:dogs_button.text=caption_dogs
 var caption_dog:="К столу" if dog_view else "К Жучке"
 if dog_button.text!=caption_dog:dog_button.text=caption_dog
 var heading:="КОФЕ" if coffee_view or coffee_discard_view else "ЖУЧКА" if dog_view else "ДВОР" if night.outside else "ЩИТОК" if diagnostic_view else "СОЛИТЕР"
 if is_instance_valid(supply) and supply.open_now():
  heading="У ДВЕРИ" if supply.mode in ["door","peek","delivery_approach"] else "ДОСТАВКА" if supply.mode in ["bag","claim"] else "ТЕЛЕФОН" if supply.mode=="phone" else "ЗАПАСЫ"
 if modern:
  var walk=head_look.walk
  if is_instance_valid(walk) and walk.active:heading="ДВОР" if walk.outdoor else "СТОРОЖКА"
  elif head_look.looking or salt.aimed:heading="СТОРОЖКА"
 if is_instance_valid(intellectual_venue):
  if is_instance_valid(intellectual_venue.book_reader):heading="УЧЕБНИК"
  elif is_instance_valid(intellectual_venue.host):heading="ИГРА"
 if title_label.text!=heading:title_label.text=heading
 view_button.disabled=night.finished or coffee_discard_view
 if not modern:
  dogs_button.visible=night.outside and not coffee_discard_view
  lamp_button.visible=dog_view
  durak_button.visible=dog_view and (not is_instance_valid(durak_panel) or not durak_panel.visible)
  zhuchka_pet_button.visible=dog_view and (not is_instance_valid(durak_panel) or not durak_panel.visible)
 lamp_button.disabled=night.finished
 zhuchka_pet_button.disabled=night.finished or (is_instance_valid(zhuchka_link) and zhuchka_link.behavior.alert)
 var play_caption:="Продолжить партию" if _has_live_deal() else "Играть в дурака"
 if durak_button.text!=play_caption:durak_button.text=play_caption
 durak_button.disabled=night.finished
 dog_button.disabled=night.finished
 var lamp_caption:="Освещение со щита"
 if lamp_button.text!=lamp_caption:lamp_button.text=lamp_caption
 var card_controls:bool=not solo_parked() and not guard_overlay_open() and at_table and (not night.has(Payroll.KEY) or state.get("dealt",true))
 if modern:card_controls=card_controls and not head_look.looking and not salt.aimed
 undo_button.visible=card_controls;stack_button.visible=card_controls
 if not modern:
  reset_button.visible=at_table;new_button.visible=at_table
  tea_button.visible=at_table;drink_button.visible=at_table
 drink_button.disabled=night.finished or not tea.can_choose()
 var drink_status:String=tea.drink_caption()
 if drink_button.text!=drink_status:drink_button.text=drink_status
 tea_button.disabled=night.finished or tea.busy() or (not power_available and tea.amount<=.05 and tea.heat<tea.POUR_HEAT)
 var tea_status:String=tea.caption()
 if tea_button.text!=tea_status:tea_button.text=tea_status
 undo_button.disabled=state.undo.is_empty() or state.done or night.finished
 stack_button.disabled=selected.x<0 or selected.x>=8 or selected.y<=0 or state.done or night.finished or Rules.selection(state,selected.x,selected.y-1).is_empty()
 reset_button.disabled=not can_repeat_guard_deal() if night.has(Payroll.KEY) else state.done or night.finished;new_button.disabled=not can_deal_guard() if night.has(Payroll.KEY) else night.finished
 view_button.disabled=night.finished or coffee_discard_view;book_button.disabled=night.finished or coffee_view or coffee_discard_view;back_button.disabled=night.finished or coffee_view or coffee_discard_view
 dog_button.disabled=night.finished or coffee_discard_view
 _coffee_controls()
 if not modern:clock_button.visible=at_table
 _refresh_diagnostic()
 var clock:=GuardNight.clock(night)
 if is_instance_valid(checkin_clock) and checkin_clock.text!=clock:checkin_clock.text=clock
 if is_instance_valid(durak_panel) and durak_panel.visible:
  durak_panel.set_shift_context(clock,_audible_watch_warning())
 if alarm_label!=clock:
  alarm_label=clock;alarm_face.text=clock
 var left:=maxi(0,ceili(GuardNight.duration(night)-night.seconds))
 var count:="До 09:00 · %02d:%02d"%[left/60,left%60]
 if checkin_waiting():count="До отметки · %02d:00"%int(GuardNight.duration(night)/60.)
 if shift_countdown.text!=count:shift_countdown.text=count
 var caption:="%s  ·  %d%%  ·  %d/%d  ·  $%d"%[clock,GuardNight.percent(state),GuardNight.LOT-night.lost,GuardNight.LOT,GuardNight.pay(state)]
 if modern:
  if status.tooltip_text!=caption:status.tooltip_text=caption
  caption="%d/%d  ·  $%d"%[GuardNight.LOT-night.lost,GuardNight.LOT,GuardNight.pay(state)]
 if status.text!=caption:status.text=caption
 if clock_button.text!=clock:clock_button.text=clock
 if clock_button.tooltip_text!=clock:clock_button.tooltip_text=clock
 if is_instance_valid(supply):supply.refresh()
 if is_instance_valid(head_look):head_look.refresh()
 _refresh_flashlight_button()
 if checkin_waiting():
  status.text="Не начата"
  for b:Button in [undo_button,stack_button,reset_button,new_button,tea_button,drink_button,durak_button,dogs_button]:b.disabled=true

func prepare_durak_panel()->void:
 if is_instance_valid(durak_panel):return
 # Keep the watch controls, its event message and outside access visible.
 var host:=Control.new()
 # Leave Zhuchka and her corner of the booth in frame while we play.
 host.position=Vector2(511,51);host.size=Vector2(433,396)
 host.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(host)
 durak_panel=GuardDurak.new()
 durak_panel.lab_diagnostics=lab_durak_diagnostics
 host.add_child(durak_panel)
 if durak_wallet.size()==2:
  durak_panel.bind_wallet(night,durak_wallet[0],func(delta:int)->bool:
   if not bool(durak_wallet[1].call(delta)):return false
   Payroll.note_wallet(night,"durak",delta)
   return true)
 durak_panel.suspicious_paw.connect(func():
  if is_instance_valid(cozy.dog) and cozy.dog.has_method("look_at_target"):
   cozy.dog.call("look_at_target",zhuchka_link.gaze_marks[&"cards"]))
 zhuchka_link.bind_durak(durak_panel)
 durak_panel.closed.connect(_refresh_watch)
 durak_panel.closed.connect(_durak_view_closed)
 durak_panel.round_started.connect(_durak_sync_round)
 durak_panel.action_committed.connect(_durak_sync_action)

func open_durak_from_stand()->void:
 if _checkin_required() or night.finished or _guard_asleep():return
 if is_instance_valid(raccoons) and raccoons.busy():
  _set_notice("Жучка занята енотами.",GOLD);return
 # Opening the card activity is the explicit seat action. Release the
 # standing inspection bookmark; looking around now remains in this chair.
 dog_seat_foley_pending=not dog_view
 if is_instance_valid(head_look.walk):
  var walker=head_look.walk
  walker.active=false;walker.suspended=false
  var eye:=GuardDurakTray.PLAYER_EYE
  walker._reset_motion(Vector3(eye.x,0.,eye.z));walker._set_outdoor(false)
 head_look.reset_for_view("dog")
 if is_instance_valid(supply):supply.moved_to_other_view()
 night.outside=false;dog_view=true
 # An idle yard check can be recalled, without rewriting the raid/cooldown.
 night.dog_search_until=-1.
 _open_durak()

func _open_durak()->void:
 if _checkin_required():return
 if is_instance_valid(raccoons) and raccoons.busy():
  _set_notice("Жучка занята енотами.",GOLD);return
 if night.is_empty() or night.finished or night.outside or not dog_view or _guard_asleep():return
 prepare_durak_panel()
 _shift_durak_camera(durak_transform)
 zhuchka_link.enter_durak()
 durak_panel.open_game()
 _refresh_watch()
 _durak_sync_round()
 durak_panel.set_shift_context(GuardNight.clock(night),_audible_watch_warning())

func _shift_durak_camera(goal:Transform3D)->void:
 var chair_sound:=dog_seat_foley_pending
 dog_seat_foley_pending=false
 var chair_point:=Vector3(goal.origin.x,.74,goal.origin.z)
 if chair_sound:_guard_interaction_audio("cloth",chair_point,-18.)
 if is_instance_valid(camera_tween):camera_tween.kill()
 _set_guard_lens("dog")
 var goal_fov:=58.0 if goal==durak_transform else 60.0
 booth_roof.show()
 table_hit.modulate.a=1.0
 view_in_motion=true
 camera_tween=create_tween()
 camera_tween.tween_property(camera,"transform",goal,.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 camera_tween.parallel().tween_property(camera,"fov",goal_fov,.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 camera_tween.tween_callback(func():
    if chair_sound:_guard_interaction_audio("chair_sit",chair_point,-9.)
    view_in_motion=false
    _refresh_watch())

func _durak_view_closed()->void:
 durak_move_ticket+=1
 durak_tray.release_paw(true)
 # Closing the hand must not move the eyes or player to another chair.
 # The saved hand remains available for an explicit resume.
 if dog_view and not night.finished and is_instance_valid(head_look):
  head_look.looking=true;head_look.wanted=camera.transform;head_look._angles(camera.basis)
  _refresh_watch()

func _durak_sync_round()->void:
 durak_tray.sync_table(durak_panel.rules.table)

func _durak_sync_action(by_dog:bool,action:StringName,slot:int,_advantage:bool,_result:StringName,_waiting:bool)->void:
 var pairs:Array=durak_panel.rules.table
 var index:=1 if action==&"defend" else 0
 var card:int=pairs[slot][index] if action in [&"attack",&"defend"] and slot>=0 and slot<pairs.size() else -1
 var wait_for_paw:bool=by_dog and card>=0 and cozy.dog.has_signal(&"cue_contact")
 if card>=0 and not wait_for_paw and is_instance_valid(sound):sound.card_contact()
 if wait_for_paw:durak_panel.hold_presented_move()
 durak_tray.sync_table(pairs,1 if by_dog else 0,action,card,wait_for_paw)
 if wait_for_paw:
  durak_move_ticket+=1
  var ticket:=durak_move_ticket
  await get_tree().create_timer(3.2,false).timeout
  # The first move may be committed while Zhuchka is walking over. Do not
  # release the visible card before her planted approach and the paw gesture.
  if ticket==durak_move_ticket and is_instance_valid(cozy.dog):
   if cozy.dog.travel_active() or float(cozy.dog.get("_pose_time"))<.75:
    await get_tree().create_timer(2.5,false).timeout
  if ticket==durak_move_ticket:_durak_paw_contact(&"card_paw")

func _durak_paw_contact(cue:StringName)->void:
 if cue!=&"card_paw" or durak_tray.pending_paw_card<0:return
 durak_move_ticket+=1
 if is_instance_valid(sound):sound.card_contact()
 durak_tray.release_paw()
 durak_panel.release_presented_move()

func _close_durak()->void:
 if is_instance_valid(durak_panel):durak_panel.close_game()

func _guard_asleep()->bool:
 return attention!=null and attention.sleeping() and not night.finished

func guard_warm_diagnostic_view()->Transform3D:
 return diagnostic.look_pose() if is_instance_valid(diagnostic) else table_transform

func _guard_heat_started()->void:
 if power_grid!=null:power_grid.note_heat()
 if is_instance_valid(tea) and tea.is_inside_tree():_guard_interaction_audio("kettle_switch",tea.to_global(GuardTea.KETTLE),-10.)

func _advance_guard_power(dt:float)->void:
 if power_grid==null or not power_available:return
 if power_grid.advance(dt,_guard_load_watts()):
  set_guard_power_available(false)
  _set_notice("Сеть перегружена. Щиток на левой стене.",GOLD)
  _refresh_watch()

func set_guard_power_available(enabled:bool)->void:
 var changed:=power_available!=enabled
 power_available=enabled
 if attention!=null:attention.state.power=enabled
 if power_grid!=null and changed:power_grid.power_changed(enabled)
 if not is_instance_valid(tea):return
 tea.power_available=enabled
 if not enabled:tea.heating=false
 if is_instance_valid(yard) and yard.has_method("set_power_available"):yard.set_power_available(enabled)
 _sync_breaker_bank()
 guard_power_changed.emit(enabled)

func _guard_interaction_audio(cue:String,global_at:Vector3,volume:float,exterior:=false)->void:
 if is_instance_valid(supply) and is_instance_valid(supply.props) and supply.props.has_method("play_interaction"):
  supply.props.play_interaction(cue,supply.props.to_local(global_at),volume,exterior)

func _diagnostic_action()->void:
 if _guard_asleep() or night.finished or power_available or view_in_motion:return
 if not diagnostic_view:
  _switch_guard_view("diagnostic",true)
  return
 if not diagnostic.open:
  diagnostic.set_open(true)
  _guard_interaction_audio("repair_open",diagnostic.global_position,-8.)
  attention.retry=false;attention.retry_step=0
  attention.begin()
  _refresh_diagnostic()

func _diagnostic_select(index:int)->void:
 if _guard_asleep() or not diagnostic_view or attention.reading or power_available:return
 attention.pick^=1<<index
 _guard_interaction_audio("button",diagnostic.global_position,-12.)
 _refresh_diagnostic()

func _diagnostic_enter()->void:
 if _guard_asleep() or not diagnostic_view or power_available:return
 _guard_interaction_audio("button",diagnostic.global_position,-12.)
 var outcome:=attention.submit()
 if outcome==2:
  # Main feeder is repaired, individual lighting breakers stay down.
  set_guard_power_available(true)
  diagnostic.set_lamps(0);diagnostic.set_open(false)
  _guard_interaction_audio("repair_close",diagnostic.global_position,-8.)
  # A walking inspection suspended the physical controller. Return through
  # its normal focus exit, restoring the saved foot position and heading.
  # The legacy seated view has no suspended walker and stays seated.
  if is_instance_valid(head_look) and is_instance_valid(head_look.walk) and head_look.walk.suspended:
   head_look.walk.resume()
  else:
   _switch_guard_view("desk",true)
  _set_notice("Питание восстановлено. Включите свет рубильниками снаружи.",AQUA)
 _refresh_diagnostic()

func _refresh_diagnostic()->void:
 if not is_instance_valid(diagnostic_button):return
 var available:bool=not power_available and not _guard_asleep() and not night.finished
 diagnostic_button.visible=available and (not diagnostic_view or not diagnostic.open) and (diagnostic_view or not is_instance_valid(head_look))
 var caption:="Начать ремонт" if diagnostic_view else "Щиток →"
 if diagnostic_button.text!=caption:diagnostic_button.text=caption
 if diagnostic_view:
  diagnostic.set_lamps(attention.lamps() if diagnostic.open and available else 0)
  if diagnostic.open and available:
   if attention.reading:
    var pulse:=clampi(floori((attention.elapsed-attention.INTRO)/(attention.PULSE+attention.GAP))+1,0,5)
    _set_notice(("Ошибка на импульсе %d/5. Новая последовательность"%attention.retry_step if attention.retry else "Запомни пять импульсов")+" · %d / 5"%pulse,GOLD)
   else:_set_notice("Верно %d/5 · импульс %d: выбери все лампы, затем подтверди."%[attention.step,attention.step+1],AQUA)
 for i in diagnostic_picks.size():
  var b:=diagnostic_picks[i]
  b.visible=available and diagnostic_view and diagnostic.open
  b.disabled=attention.reading
  var selected_now:bool=(attention.pick & (1<<i))!=0
  if b.button_pressed!=selected_now:b.set_pressed_no_signal(selected_now)
 diagnostic_confirm.visible=available and diagnostic_view and diagnostic.open
 diagnostic_confirm.disabled=attention.reading or attention.pick==0

func _guard_attention_visuals(was_asleep:bool,dt:float)->void:
 var asleep:=_guard_asleep()
 if asleep and not was_asleep:
  if guard_overlay_kind=="cards":close_guard_overlay()
  _close_durak()
  if is_instance_valid(supply) and supply.open_now():supply.moved_to_other_view()
  if coffee_view and tea.coffee.active():tea.coffee.spoil("Ты задремал. Кофе испорчен.")
  if salt!=null:salt.leave()
  down.clear()
  var focused:=get_viewport().gui_get_focus_owner()
  if focused!=null and is_ancestor_of(focused):focused.release_focus()
 if not asleep and diagnostic_view:attention.update(dt);_refresh_diagnostic()
 var lid:=attention.veil()
 eyelids.color.a=lid
 if lid_material!=null:lid_material.set_shader_parameter("closure",lid)
 if attention.take_yawn():
  if is_instance_valid(sound) and sound.has_method("yawn"):sound.yawn()
  _set_notice("Ты зеваешь… нужно выпить чаю.",GOLD)
 eyelids.mouse_filter=Control.MOUSE_FILTER_STOP if asleep else Control.MOUSE_FILTER_IGNORE
 sleep_notice.visible=asleep and eyelids.color.a>.72
 if was_asleep and not asleep:
  _set_notice("Ты вздрогнул и проснулся.",GOLD)
  _refresh_watch()

func _begin_morning()->void:
 tea.cancel_sip()
 var ledger:Dictionary=night.get(Payroll.KEY,{})
 if not ledger.is_empty():
  if is_instance_valid(eyelids):
   eyelids.color.a=0.0;eyelids.mouse_filter=Control.MOUSE_FILTER_IGNORE;sleep_notice.hide()
   if lid_material!=null:lid_material.set_shader_parameter("closure",0.0)
  _close_durak()
  if coffee_view and tea.coffee.active():tea.coffee.spoil("Смена окончена.");tea.save_serving()
  if guard_overlay_kind in ["deal","repeat","cards","intellectual","intellectual_book"]:close_guard_overlay()
  if not night.get("delivery",{}).is_empty():
   night.delivery={}
   if is_instance_valid(supply):supply._present_delivery()
  if is_instance_valid(head_look.walk) and head_look.walk.suspended:head_look.walk.resume()
  elif coffee_view or coffee_discard_view or diagnostic_view:_switch_guard_view("desk",false)
  if ledger.checkout=="active":
   ledger.checkout="awaiting"
  match String(ledger.checkout):
   "awaiting":_set_notice("09:00 · Смена окончена. Отметьтесь на терминале.",GOLD)
   "dialing":_set_notice("Отметка принята. Дождитесь звонка.",AQUA)
   "ringing":_set_notice("Звонит рабочий телефон.",GOLD)
   "receipt":_show_guard_receipt()
  _refresh_watch()
  return
 if night.has("checkin"):CheckIn.finish(night.checkin)
 if is_instance_valid(eyelids):
  eyelids.color.a=0.0;eyelids.mouse_filter=Control.MOUSE_FILTER_IGNORE;sleep_notice.hide()
  if lid_material!=null:lid_material.set_shader_parameter("closure",0.0)
 if morning_left>=0.0 or receipt_sent:return
 _close_durak()
 if coffee_view and tea.coffee.active():tea.coffee.spoil("Смена окончена.")
 morning_left=1.10
 _set_notice("09:00 · Смена окончена. Собрано %d/52, за потерянный мешок −$%d."%[GuardNight.earned_cards(state),GuardNight.PENALTY],GOLD)
 _refresh_watch()

# Opt-in microsecond instrumentation for the actual shift loop. Disabled in
# gameplay by default; the regression profiler enables it on the live table.
var guard_profile_enabled:=false
var guard_profile_parts:Dictionary={}
var guard_profile_mark:=0
func guard_profile_reset()->void:
 guard_profile_parts.clear();guard_profile_mark=0;guard_profile_enabled=true
func _profile_slice(label:String)->void:
 var now:=Time.get_ticks_usec()
 if not guard_profile_parts.has(label):guard_profile_parts[label]=[]
 guard_profile_parts[label].append(now-guard_profile_mark)
 guard_profile_mark=now

func _process(dt:float)->void:
 if is_instance_valid(card_game_host):_cards_spatial_step(dt)
 if night.is_empty() or receipt_sent or not is_visible_in_tree():return
 _flashlight_tick(dt)
 if guard_profile_enabled:guard_profile_mark=Time.get_ticks_usec()
 deal_animation_left=maxf(0.,deal_animation_left-dt)
 if checkin_waiting():
  if is_instance_valid(zhuchka_link):zhuchka_link.observe(night,false,lamp_on,dt)
  if is_instance_valid(head_look):head_look.step(dt)
  return
 var had_morning:bool=night.finished
 var was_asleep:=_guard_asleep()
 var adapted:=attention.advance(dt) if not had_morning else dt
 # Sleeping still costs awareness, not real minutes of the active contract.
 var tick_time:=dt if night.has(Payroll.KEY) else adapted
 if not had_morning:
  _advance_guard_power(tick_time)
  var was_heating:bool=tea.heating
  if _guard_asleep():tea.cancel_sip()
  tea.advance(dt)
  if was_heating and not tea.heating and power_available:_guard_interaction_audio("kettle_switch",tea.to_global(GuardTea.KETTLE),-10.)
  if coffee_view:_coffee_controls()
  _guard_attention_visuals(was_asleep,dt)
 if guard_profile_enabled:_profile_slice("attention_power_tea")
 var cues:=GuardNight.tick(night,tick_time)
 if guard_profile_enabled:_profile_slice("watch_clock")
 if is_instance_valid(supply):
  # Evaluate the dispatch against the opening-frame satiety. In particular
  # an exact 90% is not eroded below the inclusive threshold before dispatch.
  if is_instance_valid(raccoons):raccoons.advance(dt)
  if guard_profile_enabled:_profile_slice("raccoons")
  _radio_events()
  if not GuardRadio.active(night):_dog_supply()
  if not had_morning:GuardSupply.hunger(supply_stock,tick_time)
  supply.advance(dt,_guard_asleep())
 if guard_profile_enabled:_profile_slice("delivery_radio")
 if is_instance_valid(weather):weather.observe(night.seconds)
 if guard_profile_enabled:_profile_slice("weather")
 if is_instance_valid(zhuchka_link):zhuchka_link.observe(night,tea.heating,lamp_on and power_available,dt)
 if guard_profile_enabled:_profile_slice("dog")
 for event in cues:
  if is_instance_valid(sound) and (event=="morning" or (not was_asleep and not _guard_asleep())):sound.cue(event)
  match event:
   "loss":_set_notice("Мешок унесли · −⅙ заработка." if night.has(Payroll.KEY) else "Мешок унесли · −$%d."%GuardNight.PENALTY,Color("#ffcba1"))
   "morning":_begin_morning()
 if is_instance_valid(yard):
  yard.observe(night,dt)
  if is_instance_valid(radio_cast):radio_cast.sync(night,dt)
  if guard_profile_enabled:_profile_slice("yard")
  quiet_paint-=dt
  if quiet_paint<=0.0:
   quiet_paint=.09
   _refresh_environment()
   if guard_profile_enabled:_profile_slice("sky_lighting")
   _refresh_watch()
   if guard_profile_enabled:_profile_slice("watch_hud")
 if is_instance_valid(head_look):head_look.step(dt)
 if guard_profile_enabled:_profile_slice("first_person_hud")
 if not had_morning:tea.update_sip_pose()
 if not cues.is_empty():_refresh_watch()
 if night.finished and night.has(Payroll.KEY):
  if had_morning:_after_guard_shift(dt)
 elif night.finished:
  if morning_left<0.0:_begin_morning()
  if had_morning:morning_left-=dt
  if morning_left<=0.0:
   receipt_sent=true;_command("morning")


func _refresh_environment()->void:
 var transition:float=yard.darkness(night.seconds)
 var toward:Vector3=sky.update_sky(night.seconds,GuardNight.duration(night),int(night.get("clock_profile",0)))
 sunlight.look_at_from_position(toward,Vector3.ZERO,Vector3.UP)
 var rain:float=weather.rain
 var outage:bool=not yard.power_available
 var base_cloud:float=0. if posmod(int(night.seed),4)==0 else 1.
 var target_cloud:float=3. if weather.plan.kind=="storm" else 2.
 var blend_cloud:float=smoothstep(.015,.42,rain)
 var cloud_class:float=lerpf(base_cloud,target_cloud,blend_cloud)
 sky.apply_cloud_cover(rain,weather.flash,cloud_class,float(posmod(int(night.seed),101)))
 _apply_sky_exposure(transition,rain,cloud_class,outage)
 local_darkness=maxf(transition,rain*.38);_apply_booth_light()

# Use the same cloud formation for sky opacity, the direct beam and diffuse ground
# illumination. Diffuse fill remains while the optically thick deck occludes the sun.
func _apply_sky_exposure(transition:float,rain:float,formation:float,_outage:bool)->void:
 var transmittance:float=sky.direct_transmittance(formation,rain)
 var cloud_shade:=1.-transmittance
 sunlight.light_color=sky.surface_light.lerp(Color("#9eb0c4"),cloud_shade*.36)
 var sun_ground:float=smoothstep(-.833,24.,sky.solar_elevation)
 var moon_ground:float=sky.lunar_fraction*maxf(0.,sin(deg_to_rad(sky.lunar_elevation)))
 sunlight.light_energy=(.93*sun_ground+.031*moon_ground)*transmittance
 ambient.environment.background_color=Color("#7e7670").lerp(Color("#09131f"),transition)
 var sky_fill:=Color("#b3c9b0").lerp(Color("#a8b8ce"),cloud_shade*.82)
 ambient.environment.ambient_light_color=sky_fill.lerp(Color("#768ca8"),transition)
 ambient.environment.ambient_light_energy=lerpf(lerpf(.67,.54,cloud_shade),.008,transition)
 ambient.environment.fog_enabled=true
 ambient.environment.fog_sky_affect=0.
 ambient.environment.fog_density=.00065+rain*.0038+cloud_shade*.00065
 ambient.environment.fog_light_color=ambient.environment.ambient_light_color*lerpf(.66,.015,transition)

func _setup_flashlight()->void:
 if not is_instance_valid(supply):return
 flashlight=SpotLight3D.new();flashlight.name="GuardHandFlashlight"
 flashlight.position=Vector3(.195,-.160,-.450)
 flashlight.light_color=Color("#fff4d8");flashlight.light_energy=2.4
 flashlight.spot_range=18.;flashlight.spot_angle=24.;flashlight.spot_attenuation=1.1
 flashlight.shadow_enabled=true
 camera.add_child(flashlight);flashlight.hide()
 var path:="res://assets/jobs/guard/flashlight-r29.glb"
 if ResourceLoader.exists(path):
  flashlight_model=(load(path) as PackedScene).instantiate()
  camera.add_child(flashlight_model);flashlight_model.position=Vector3(.195,-.165,-.35);flashlight_model.rotation.x=-.055;flashlight_model.hide()
 flashlight_button=_button("Фонарь",GuardRadial.FLASHLIGHT,toggle_flashlight)
 flashlight_button.name="GuardFlashlight"
 flashlight_charge=GuardRadial.flashlight_circle(flashlight_button)
 _refresh_flashlight_button()

func _refresh_flashlight_button()->void:
 if not is_instance_valid(flashlight_button):return
 var active:bool=not night.finished and not checkin_waiting() and not _guard_asleep()
 var cards_focused:bool=is_instance_valid(head_look) and head_look.flashlight_card_focus()
 # Keep the light and charge state intact when the card button disappears.
 # Stock and diagnostic interactions retain the chip, but the diagnostic
 # start button has an adjacent lower-left safe slot.
 flashlight_button.visible=active and not guard_overlay_open() and not coffee_view and not coffee_discard_view and not cards_focused
 var area:=GuardRadial.FLASHLIGHT_DIAGNOSTIC if diagnostic_view else GuardRadial.FLASHLIGHT
 if flashlight_button.position!=area.position:flashlight_button.position=area.position
 flashlight_button.disabled=not active or view_in_motion or float(supply_stock.get("battery_seconds",60.))<=0.
 var percent:=ceili(clampf(float(supply_stock.get("battery_seconds",0.)),0.,60.)*100./60.)
 var charge:="%d%%"%percent
 if flashlight_charge.text!=charge:flashlight_charge.text=charge
 var label:="%s · %s"%["Свет ВКЛ" if flashlight_on else "Фонарь",charge]
 if flashlight_button.tooltip_text!=label:flashlight_button.tooltip_text=label
 GuardRadial.flashlight_state(flashlight_button,flashlight_on)

func _set_flashlight_visual(enabled:bool)->void:
 if is_instance_valid(flashlight):flashlight.visible=enabled
 if is_instance_valid(flashlight_model):flashlight_model.visible=enabled
 if is_instance_valid(supply) and is_instance_valid(supply.props) and is_instance_valid(supply.props.flashlight_shelf):
  supply.props.flashlight_shelf.visible=not enabled

func toggle_flashlight()->void:
 if flashlight_on:
  supply.props.play_interaction("button",camera.global_position,-10.)
  release_flashlight();return
 if not is_instance_valid(flashlight) or checkin_waiting() or night.finished or _guard_asleep() or view_in_motion or float(supply_stock.get("battery_seconds",60.))<=0.:return
 if is_instance_valid(salt) and (salt.aimed or salt.blend>0. or salt.lower_left>0.):
  salt.leave()
  salt.blend=0.;salt.lower_left=0.;salt.animator.play("rest")
  # Release the previous visible hand item immediately for exclusivity.
  salt.model.hide()
 flashlight_on=true;_set_flashlight_visual(true)
 supply.props.play_interaction("button",camera.global_position,-10.)
 # head_look.refresh() already refreshes the flashlight HUD; avoid
 # refreshing it twice (including UI state/style checks) on every toggle.
 if is_instance_valid(head_look):head_look.refresh()
 else:_refresh_flashlight_button()

func release_flashlight()->void:
 if not flashlight_on:return
 flashlight_on=false;_set_flashlight_visual(false)
 # Charge lives in the authoritative supply_stock dictionary already shared
 # with supply.stock. Toggling does not change any physical stock count or
 # jug level; no redundant shelf rebuild/supply snapshot is needed here.
 _refresh_flashlight_button()

func _flashlight_tick(dt:float)->void:
 if not flashlight_on:return
 if night.finished or _guard_asleep() or (is_instance_valid(salt) and salt.aimed):
  release_flashlight();return
 var alive:=GuardSupply.draw_flashlight(supply_stock,dt)
 if not alive:release_flashlight()
 _refresh_flashlight_button()

# Shared card host attaches only on demand; the physical booth clock, radios,
# thieves, weather and all actors keep processing beneath the modal.
# Bound by the actual game-owned WorkBoard; no singleton or secondary wallet.
func bind_book_inventory(board:Node)->void:
 card_book_board=board

func open_card_games(kind:String)->void:
 if kind not in ["solo","multi","library"] or night.is_empty() or night.finished or _guard_asleep() or guard_overlay_open() or view_in_motion or salt.aimed:return
 if kind!="library" and _checkin_required():return
 if kind=="solo" and not is_at_table():return
 if kind=="solo" and _desk_occupied_by_intellectual():return
 if kind=="multi":
  if is_instance_valid(raccoons) and raccoons.busy():
   _set_notice("Жучка занята енотами.",GOLD);return
  if is_instance_valid(durak_panel) and durak_panel.visible:return
  dog_seat_foley_pending=not dog_view
  if is_instance_valid(head_look.walk):
   var walker=head_look.walk
   walker.active=false;walker.suspended=false
   var eye:=GuardDurakTray.PLAYER_EYE
   walker._reset_motion(Vector3(eye.x,0.,eye.z));walker._set_outdoor(false)
  head_look.reset_for_view("dog")
  if is_instance_valid(supply):supply.moved_to_other_view()
  night.outside=false;dog_view=true
  night.dog_search_until=-1.
  if is_instance_valid(zhuchka_link):zhuchka_link.enter_durak()
 var scene:Script=load("res://scripts/cards/shared/host.gd")
 _make_guard_overlay("cards",Rect2(0,0,S.x,S.y),GOLD)
 guard_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 guard_overlay.mouse_filter=MOUSE_FILTER_IGNORE
 card_game_host=scene.new() as Control
 var funds:Array=[]
 if durak_wallet.size()==2:
  funds=[durak_wallet[0],func(delta:int)->bool:
   if not bool(durak_wallet[1].call(delta)):return false
   Payroll.note_wallet(night,"cards_cash",delta)
   return true]
 card_game_host.setup(card_games,"guard",kind,funds,false,kind=="multi")
 card_game_host.keep_spatial_on_close=kind=="solo"
 if is_instance_valid(card_book_board):card_game_host.set_book_take(Callable(card_book_board,"book_take"),Callable(card_book_board,"book_owned"),Callable(card_book_board,"book_reading"),Callable(card_book_board,"book_write_reading"))
 var extents:=_mount_cards_spatial(kind)
 card_game_host.attach_spatial(card_spatial_surface,card_spatial_book,camera,extents[0],extents[1])
 guard_overlay.add_child(card_game_host);card_game_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 # Mount already frames the initial catalog or resumed deck. Only animate
 # later page changes; otherwise a second tween blocks the first HUD tap.
 card_spatial_page=String(card_game_host.get("_page"))
 card_game_host.closed.connect(close_guard_overlay)
 card_game_host.legacy_durak_requested.connect(func():close_guard_overlay();open_durak_from_stand())
 card_game_host.solo_win.connect(func(_game:String,_variant:String,_mode:String,_id:int):
  if night.has(Payroll.KEY) and not night.finished:Payroll.note_wallet(night,"extra_cards",1))
 _refresh_watch()

# Shared world presentation: the original desk felt and the real side-board
# stay in the native booth SubViewport. Neither uses a second camera or a
# green 2D board. Host supplies the rule observations, not the guard world.
func solo_parked()->bool:return is_instance_valid(card_parked_solo_surface)

func solo_interactive()->bool:
 return card_spatial_kind=="solo" and is_instance_valid(card_game_host) and card_game_host.get("_page")=="game"

func _desk_occupied_by_intellectual()->bool:
 return is_instance_valid(intellectual_venue) and (is_instance_valid(intellectual_venue.parked_host) or (is_instance_valid(intellectual_venue.anchor) and intellectual_venue.anchor.get_parent()==space))

func _sync_parked_solo()->void:
 if not solo_parked():return
 # A carried intellectual game can temporarily cover this work surface;
 # don't draw two boards on top of each other. The solo record stays intact.
 if not card_games.slots.has("guard:solo"):
  card_parked_solo_surface.clear();card_parked_solo_surface.hide()
  if card_parked_solo_surface!=card_spatial_surface:card_parked_solo_surface.queue_free()
  card_parked_solo_surface=null
  if card_spatial_kind!="solo":cards.show();_redraw_cards(false)
  return
 var show_parked:=not _desk_occupied_by_intellectual()
 if card_parked_solo_surface.visible!=show_parked:card_parked_solo_surface.visible=show_parked
 if cards.visible:cards.hide()
 for slot in slots.values():
  if slot.visible:slot.hide()
  if slot.get_meta("stamp").visible:slot.get_meta("stamp").hide()

func _park_solo(view:Dictionary)->void:
 if not is_instance_valid(card_spatial_surface):return
 card_parked_solo_surface=card_spatial_surface
 card_parked_solo_surface.position=Vector3(0,.8035,-3.865)
 card_parked_solo_surface.rotation.y=0.
 # A live game already has the exact physical nodes, including its tweens.
 # Loading a saved shift/closing a book can instead reconstruct the view.
 if card_parked_solo_surface.get("_view").is_empty():
  card_parked_solo_surface.setup(Vector2(1.056,.600),camera)
  card_parked_solo_surface.show_view(view,false)
 _sync_parked_solo()

func _restore_parked_solo()->void:
 var saved:Dictionary=card_games.slots.get("guard:solo",{})
 if saved.is_empty():return
 var session=preload("res://scripts/cards/shared/session.gd").new()
 if not session.restore(saved.get("session")):return
 var observation:Dictionary=session.observe(int(session.data.human_seat));observation.seat=session.data.human_seat
 _park_solo(observation)

func _resume_parked_solo_from_chair()->void:
 if solo_parked() and not _desk_occupied_by_intellectual():open_card_games("solo")

func _mount_cards_spatial(kind:String)->Array[Vector2]:
 if kind=="solo" and solo_parked():
  if is_instance_valid(card_spatial_surface) and card_spatial_surface!=card_parked_solo_surface:card_spatial_surface.queue_free()
  card_spatial_surface=card_parked_solo_surface;card_parked_solo_surface=null
 elif solo_parked() and card_spatial_surface==card_parked_solo_surface:
  # Allocate a second bounded pool only when the two tables are both occupied.
  card_spatial_surface=load("res://scripts/cards/spatial/surface_3d.gd").new()
  card_spatial_surface.name="GuardPhysicalCardsAlternate";space.add_child(card_spatial_surface)
  card_spatial_surface.warm(104);cozy.mark_room(card_spatial_surface)
 card_spatial_kind=kind
 card_spatial_page=""
 card_spatial_focused=true;card_spatial_departed=false;card_spatial_pointer=-2;card_spatial_resume_delay=0.
 card_spatial_restore={"pose":camera.transform,"fov":camera.fov,"h_offset":camera.h_offset,"wanted":head_look.wanted,"looking":head_look.looking,"peeking":head_look.peeking}
 var held:bool=kind=="library" and (dog_view or (is_instance_valid(head_look.walk) and head_look.walk.active))
 var was_walking:bool=is_instance_valid(head_look.walk) and head_look.walk.active
 if held and was_walking:head_look.walk.suspend()
 card_spatial_restore.held=held and was_walking
 if held:head_look.looking=false;head_look.peeking=false
 card_spatial_surface.clear();card_spatial_surface.hide()
 card_spatial_book=Node3D.new();card_spatial_book.name="GuardPhysicalBook"
 camera.add_child(card_spatial_book)
 card_spatial_book.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0.,-.015,-.44))
 var extent:=Vector2(1.056,.600)
 var book_extent:=Vector2(.53,.36)
 var center:=Vector3(0,.8035,-3.865)
 var angle:=0.
 if kind=="multi":
  # The authored furnishing side table top is y=.406, x[1.33,1.97], z[-2.56,-1.94].
  # The removable tray bottom is local y=-.031; seating it on timber gives
  # base y=.437 and highest rim .4455. Cards rest just above actual cloth.
  center=Vector3(1.65,.443,-2.25)
  angle=-PI*.5
  extent=Vector2(.525,.496)
  # Reuse the authored bevelled wood and wool tray mesh for a larger leaf
  # laid over this side table. During ordinary Durak the leaf is absent.
  var tray_top:=durak_tray.get_node_or_null("CardStand") as MeshInstance3D
  if tray_top:
   var leaf:=tray_top.duplicate() as MeshInstance3D
   leaf.name="GuardCardTableLeaf"
   leaf.position=Vector3(1.65,.437,-2.25)
   leaf.rotation.y=PI
   # Authored outer bounds .310×.380 metres. The new leaf is .5704×.589;
   # no green felt or rim hangs over the actual .64×.62 tabletop.
   leaf.scale=Vector3(1.84,1.,1.55)
   space.add_child(leaf);cozy.mark_room(leaf)
   card_spatial_leaf=leaf
   card_spatial_mat_nodes.append(leaf)
   if tray_top.visible:card_spatial_hidden.append(tray_top);tray_top.hide()
  for old in durak_tray.card_pool:
   if old.visible:card_spatial_hidden.append(old);old.hide()
  # Entering was an explicit chair action. Preserve that chair on exit.
  card_spatial_restore.pose=durak_transform
  card_spatial_restore.fov=58.
  card_spatial_restore.wanted=durak_transform
  card_spatial_restore.looking=true
 elif not held:
  _fit_shared_desk_mat()
  # Untouched legacy layout is only temporarily hidden, never reset.
  if cards.visible:card_spatial_hidden.append(cards);cards.hide()
  for slot in slots.values():
   if slot.visible:card_spatial_hidden.append(slot);slot.hide()
   var stamp:Node3D=slot.get_meta("stamp")
   if stamp.visible:card_spatial_hidden.append(stamp);stamp.hide()
 card_spatial_surface.position=center
 card_spatial_surface.rotation.y=angle
 card_spatial_physical_extent=extent
 if not held:
  card_spatial_home=durak_transform if kind=="multi" else table_transform
  card_spatial_glance=card_spatial_home
  card_spatial_free_lens=58.0 if kind=="multi" else 56.0
  # The same chair supports two eye poses: natural world gaze and a short
  # forward lean above the felt. A slight tilt preserves the physical
  # orientation and shallow depth of the cards. The player's body stays put.
  var lean:=Vector3(0.,.60 if kind=="multi" else .75,.035).rotated(Vector3.UP,angle)
  var eye:=center+lean
  var goal:=Transform3D(Basis.looking_at(center-eye,Vector3.UP),eye)
  card_spatial_offset=0.
  card_spatial_table_pose=goal
  card_spatial_read_pose=card_spatial_home
  _set_guard_lens("dog" if kind=="multi" else "desk")
  var lens:=51.0
  card_spatial_lens=lens
  if is_instance_valid(camera_tween):camera_tween.kill()
  view_in_motion=true
  head_look.looking=false
  head_look.peeking=false
  camera_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
  camera_tween.tween_property(camera,"transform",goal,.34)
  camera_tween.parallel().tween_property(camera,"fov",lens,.34)
  camera_tween.parallel().tween_property(camera,"h_offset",0.,.34)
  camera_tween.tween_callback(func():
   view_in_motion=false;head_look.wanted=camera.transform;head_look._angles(camera.basis)
   _refresh_watch())
 return [extent,book_extent]

# The two authored wool meshes originally extend 6mm over the desk's
# nearest bevel. Scale both about their shared world centre, then move them
# 35mm inward. The old solitaire uses its unchanged original transforms on
# close; no destructive GLB changes and no additional green plane.
func _fit_shared_desk_mat()->void:
 var pivot:=Vector3(0.,0.,-3.830)
 var squish:=Basis.from_scale(Vector3(1.,1.,.91))
 var transform_mat:=Transform3D(squish,pivot-squish*pivot+Vector3(0.,0.,-.035))
 for node in cozy.find_children("*","MeshInstance3D",true,false):
  var mesh:=node as MeshInstance3D
  var bound:AABB=mesh.global_transform*mesh.get_aabb()
  # Mesh names can be sanitized by GLTF import; identify the original
  # cloth and rolled wool edging by their measured, unique world footprint.
  if bound.size.x<1.05 or bound.size.x>1.15 or bound.size.y>.014 or bound.size.z<.66 or bound.size.z>.71:continue
  if bound.get_center().distance_to(Vector3(0.,.801,-3.830))>.025:continue
  card_spatial_mat_restore[mesh]=mesh.global_transform
  mesh.global_transform=transform_mat*mesh.global_transform
  card_spatial_mat_nodes.append(mesh)

func _release_cards_spatial(park_solo:=false)->void:
 if card_spatial_kind.is_empty():return
 var was_solo:=card_spatial_kind=="solo"
 if card_spatial_kind=="multi" and is_instance_valid(zhuchka_link):zhuchka_link.behavior.event(&"durak_exit")
 for old:Node3D in card_spatial_hidden:
  if is_instance_valid(old):old.show()
 card_spatial_hidden.clear()
 for mesh in card_spatial_mat_restore:
  if is_instance_valid(mesh):mesh.global_transform=card_spatial_mat_restore[mesh]
 card_spatial_mat_restore.clear();card_spatial_mat_nodes.clear();card_spatial_physical_extent=Vector2.ZERO
 if not park_solo and is_instance_valid(card_spatial_surface):card_spatial_surface.clear();card_spatial_surface.hide()
 for n:Node3D in [card_spatial_book,card_spatial_leaf]:
  if is_instance_valid(n):n.hide();n.queue_free()
 card_spatial_book=null;card_spatial_leaf=null
 card_spatial_press.clear();card_spatial_pointer=-2;card_spatial_dragged=false
 if is_instance_valid(camera_tween):camera_tween.kill()
 view_in_motion=false
 camera.transform=card_spatial_restore.pose if card_spatial_focused else card_spatial_glance
 camera.fov=float(card_spatial_restore.fov) if card_spatial_focused else card_spatial_free_lens
 camera.h_offset=float(card_spatial_restore.h_offset)
 head_look.wanted=card_spatial_restore.wanted if card_spatial_focused else card_spatial_glance
 head_look.looking=bool(card_spatial_restore.looking) or not card_spatial_focused
 head_look.peeking=bool(card_spatial_restore.peeking) and card_spatial_focused
 head_look._angles(camera.basis)
 if bool(card_spatial_restore.held) and is_instance_valid(head_look.walk):
  var walker=head_look.walk
  walker.suspended=false;walker.active=true
  head_look.wanted=camera.transform
 card_spatial_kind="";card_spatial_page="";card_spatial_restore.clear()
 if was_solo and not park_solo:
  cards.show();_redraw_cards(false)
 _sync_parked_solo()

# Smooth head movement, with a different threshold to enter and leave. A
# return is allowed only after the player really looked away, so small card
# swipes cannot accidentally steal the camera or snap back on release.
func _cards_spatial_step(dt:float)->void:
 var page:=String(card_game_host.get("_page"))
 if not view_in_motion and card_spatial_page!=page:
  card_spatial_page=page
  if page=="book" and is_instance_valid(card_spatial_book):cozy.mark_room(card_spatial_book)
  card_spatial_focused=true;card_spatial_departed=false
  card_game_host.set_spatial_look(true)
  if not bool(card_spatial_restore.get("held",false)) and card_spatial_kind!="" and not (card_spatial_kind=="library" and dog_view):
   var lens:=card_spatial_lens
   if page=="book":lens=card_spatial_free_lens
   var goal:=card_spatial_read_pose if page=="book" else card_spatial_table_pose
   if camera_tween:camera_tween.kill()
   view_in_motion=true
   camera_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
   camera_tween.tween_property(camera,"transform",goal,.27)
   camera_tween.parallel().tween_property(camera,"fov",lens,.27)
   camera_tween.parallel().tween_property(camera,"h_offset",0.,.27)
   camera_tween.tween_callback(func():
    view_in_motion=false
    head_look.wanted=camera.transform;head_look._angles(camera.basis))
 if page=="book" and is_instance_valid(card_spatial_book):
  var held_book=card_game_host.get("_physical_book")
  if is_instance_valid(held_book):
   # Inspect the complete rotated cover before bringing the open spread
   # closer to read the type. Same book; no geometry scaling or clipping.
   var book_target:=Vector3(0.,0.,-.50) if held_book.is_inspecting() else Vector3(0.,-.015,-.44)
   if card_spatial_book.position.distance_to(book_target)>.0001:
    card_spatial_book.position=card_spatial_book.position.lerp(book_target,1.-exp(-dt*15.))
 if page!="game" or view_in_motion or _guard_asleep():return
 card_spatial_resume_delay=maxf(0.,card_spatial_resume_delay-dt)
 if not card_spatial_focused:
  var target:=card_spatial_glance
  camera.transform= camera.transform.interpolate_with(target,1.-exp(-dt*13.))
  camera.fov=lerpf(camera.fov,card_spatial_free_lens,1.-exp(-dt*12.))
  camera.h_offset=lerpf(camera.h_offset,0.,1.-exp(-dt*12.))
  var facing:=target.basis.z.dot(card_spatial_home.basis.z)
  if facing<cos(deg_to_rad(38.)):card_spatial_departed=true
  if card_spatial_departed and facing>cos(deg_to_rad(26.)) and card_spatial_pointer==-2 and card_spatial_resume_delay<=0.:
   card_spatial_focused=true
   card_spatial_departed=false
   view_in_motion=true
   camera_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
   camera_tween.tween_property(camera,"transform",card_spatial_table_pose,.30)
   camera_tween.parallel().tween_property(camera,"fov",card_spatial_lens,.30)
   camera_tween.tween_callback(func():
    view_in_motion=false
    if is_instance_valid(card_game_host):card_game_host.set_spatial_look(true)
    head_look.wanted=camera.transform;head_look._angles(camera.basis))
 elif card_spatial_pointer==-2 and not camera.transform.is_equal_approx(card_spatial_table_pose):
  camera.transform=camera.transform.interpolate_with(card_spatial_table_pose,1.-exp(-dt*13.))

func _cards_spatial_drag(delta:Vector2)->void:
 if card_spatial_focused:
  card_spatial_focused=false;card_spatial_departed=false
  card_game_host.set_spatial_look(false)
  card_spatial_glance=card_spatial_home
  head_look._angles(card_spatial_glance.basis)
 # Reuse the legacy seated sensitivity and clamp, not another controller.
 var gain:float=head_look.look_sensitivity()
 head_look.yaw=wrapf(head_look.yaw-delta.x*gain,-PI,PI)
 head_look.pitch=clampf(head_look.pitch-delta.y*gain,-1.30,1.10)
 card_spatial_glance.basis=Basis(Vector3.UP,head_look.yaw)*Basis(Vector3.RIGHT,head_look.pitch)
 head_look.wanted=card_spatial_glance
 card_spatial_resume_delay=.08

func _cards_spatial_input(event:InputEvent)->void:
 if view_in_motion or _guard_asleep():return
 var id:=-2
 var at:=Vector2.ZERO
 var press:=false
 var drag:=false
 if event is InputEventScreenTouch:
  id=event.index;at=event.position;press=event.pressed
  if event.canceled:
   if id==card_spatial_pointer:
    if card_spatial_page=="book" and card_game_host.has_method("spatial_book_cancel"):card_game_host.spatial_book_cancel()
    card_spatial_pointer=-2;card_spatial_dragged=false
   return
 elif event is InputEventScreenDrag:
  id=event.index;at=event.position;drag=true
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION:
  id=-1;at=event.position;press=event.pressed
 elif event is InputEventMouseMotion and card_spatial_pointer==-1:
  id=-1;at=event.position;drag=true
 else:return
 if press:
  if card_spatial_pointer!=-2:return
  card_spatial_pointer=id;card_spatial_anchor=at;card_spatial_last=at;card_spatial_dragged=false
  if card_spatial_page=="book":
   card_spatial_book_down_ms=Time.get_ticks_msec()
   card_game_host.spatial_book_press(at/table_hit.size*Vector2(viewport.size))
  return
 if card_spatial_pointer!=id:return
 if drag:
  if card_spatial_page not in ["game","book"]:return
  if card_spatial_dragged or at.distance_to(card_spatial_anchor)>=14.:
   var delta:=at-(card_spatial_last if card_spatial_dragged else card_spatial_anchor)
   card_spatial_dragged=true
   if card_spatial_page=="book":
    if card_game_host.has_method("spatial_book_drag"):card_game_host.spatial_book_drag(delta)
   else:_cards_spatial_drag(delta)
  card_spatial_last=at
  return
 var traveled:=at.distance_to(card_spatial_anchor)
 if card_spatial_page=="game" and not card_spatial_dragged and traveled>=14.:
  _cards_spatial_drag(at-card_spatial_anchor);card_spatial_dragged=true
 if card_spatial_page=="book":
  # Classify once in the reader, based on the physical hit at gesture start.
  # Long tap, normal tap, orbit and page swipe are mutually exclusive.
  card_game_host.spatial_book_release(at-card_spatial_anchor,Time.get_ticks_msec()-card_spatial_book_down_ms,at/table_hit.size*Vector2(viewport.size))
 elif not card_spatial_dragged and traveled<14. and card_spatial_focused:
  # Same TextureRect-to-live-viewport projection as original FreeCell.
  card_game_host.spatial_click(at/table_hit.size*Vector2(viewport.size))
 card_spatial_pointer=-2;card_spatial_dragged=false
 # A short look gesture never crossed the departure cone: resume when it
 # ends, without demanding an extra swipe from someone trying to play cards.
 if not card_spatial_focused and not card_spatial_departed:
  card_spatial_departed=true
