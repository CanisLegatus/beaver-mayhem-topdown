extends Control
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const FullFrame=preload("res://scripts/systems/full_frame.gd")
signal closed
signal intellectual_changed(instance_id:String)
const IntellectualVenue=preload("res://scripts/intellectual/shared/portable_venue.gd")
const IntellectualStore=preload("res://scripts/intellectual/shared/store.gd")
const IntellectualRegistry=preload("res://scripts/intellectual/shared/registry.gd")
const IntellectualBookCatalog=preload("res://scripts/books/catalog.gd")

const Stage = preload("res://scripts/kitchen/stage.gd")
const Sim = preload("res://scripts/kitchen/simulation.gd")
const Guide = preload("res://scripts/kitchen/recipes.gd")
const FONT = preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK := Color("#fff1cc")
const WATER_RATE_ML := 210.0
const SINK_RANGE := 2.35
const TOUCH_TARGET := 56.0
const INGREDIENTS := {
 "milk":"Молоко","egg":"Яйца","flour":"Мука","sugar":"Сахар","salt":"Соль","oil":"Растительное масло",
 "butter":"Сливочное масло","water":"Вода","chicken":"Курица","potato":"Картофель","carrot":"Морковь",
 "onion":"Лук","noodles":"Вермишель","vermicelli":"Вермишель","pepper":"Чёрный перец","bay":"Лавровый лист","greens":"Зелень",
}
const NAMES := {
 "scales":"Весы","bowl":"Миска","small_bowl":"Малая миска","large_bowl":"Большая миска","pan":"Сковорода","pot":"Кастрюля","pot_lid":"Крышка","lid":"Крышка","counter":"Столешница","burner_pan":"Конфорка","burner_pot":"Конфорка",
 "sink":"Раковина","faucet":"Кран","burner":"Конфорка","fridge":"Холодильник","cabinet":"Шкаф","drawer":"Ящик",
 "rack":"Сушилка","recipe":"Книга рецептов","table":"Обеденный стол","knife":"Нож","board":"Разделочная доска",
 "whisk":"Венчик","ladle":"Половник","spatula":"Лопатка","plate":"Тарелка","soup_bowl":"Суповая тарелка",
 "cup":"Мерный стакан","sponge":"Губка","soap":"Средство для мытья","spoon":"Ложка","teaspoon":"Чайная ложка","fork":"Вилка",
}
const FLUIDS := ["milk","oil","water"]
const STORAGE := ["fridge","cabinet","drawer","cabinet_0","cabinet_3","cabinet_4"]
const PACKAGED := ["milk","flour","sugar","salt","oil","water","noodles","pepper"]
const VESSEL_POSITIONS := ["scales","sink","burner","burner_pan","burner_pot","knob_pan","knob_pot","table","rack","counter"]
var game
var sim
var stage
var sub: SubViewport
var scene: TextureRect
var title_label: Label
var readout: Label
var hint: Label
var tools_row: HFlowContainer
var exact_row: HBoxContainer
var amount: SpinBox
var tilt: HSlider
var cross: Label
var book: PanelContainer
var page_body: RichTextLabel
var focus_id := ""
var holding := ""
var flow_target := ""
var flow_budget := 0.0
var flow_total := 0.0
var flow_dose := 0
var faucet_dose := 0
var dose_values:Dictionary={}
var dose_key:=""
var dose_label:Label
var dose_updating:=false
var dose_buttons:Array[Button]=[]
var touch_target:=TOUCH_TARGET
var pouring := false
var faucet_fill := ""
var faucet_remaining := 0.0
var faucet_delivered := 0.0
var touch_controls := OS.has_feature("mobile")
var gesture_time:=0.0
var work_id:=""
var work_index:=-1
var work_travel:=Vector2.ZERO
var work_local:=Vector2.ZERO
var gesture_span:=.36
var gesture_target:=""
var gesture_type:=""
var scale_id := ""
var on_hob: Dictionary = {}
var on_pot := false
var burners:Dictionary={"burner_pan":0.0,"burner_pot":0.0}
var washed_props:Dictionary={}
var passive_receiver:=""
var passive_dose:=0
var return_pose:Transform3D
var return_frozen:=false
var return_hob:=""
var return_scale:=false
var return_lid:=false
var current_aim:=Vector2.ZERO
var stream_on := false
var focus_time := 0.0
var recipe_index := 0
var stick := Vector2.ZERO
var move_index := -1
var move_thumb: Panel
var move_pad: Panel
var look_delta := Vector2.ZERO
var last_touch := Vector2.ZERO
var look_index := -1
var moved_touch := false
var tap_focus := Vector2.INF
var precise := false
var primary_action := Callable()
var primary_rank := -100
var view_entry := Vector2.ZERO
var splash: ColorRect
var closed_already := false
var inactive := false
var age := 0.0
var opened: Dictionary = {}
var grabbed_layer := 0
var grabbed_mask := 0
var held_yaw := 0.0
var held_distance := 0.82
var target_miss_time := 0.0
var cursor_candidate:=""
var cursor_age:=0.0
var hover_enabled := true
var desktop_cursor_active := false
var last_aim_cursor:=Vector2.ZERO
var safe_ui:Control
var panel_rect: PanelContainer
var object_card: PanelContainer
var toast_seconds:=0.0
var more_panel: PanelContainer
var more_list: VBoxContainer
var recover_button:Button
var thrown_tools:Dictionary={}
var audio: Dictionary = {}

# Companion to the existing kitchen, not a second room. All instances live
# in the canonical inventory store; this scene owns only a presentation.
var intellectual
var _int_inventory
var _int_pending_setup:Dictionary={}
var _int_selected:=""
var _int_restore:Array=[]
var _int_restore_running:=false
var _int_restore_deadline:=0
var _int_commands:Array=[]
var _int_command_page:=0
var _int_viewing:=false
var _int_camera_home:=Transform3D.IDENTITY
var _int_camera_tween:Tween
var _int_touch:=-1
var _int_mouse:=false
var _int_press_time:=0
var _int_last:=Vector2.ZERO
var _int_recipe_parked:=false
var _int_stake:=0
var _int_help_open:=false
var _int_setup_open:=false
var _int_setup_variant:=""
var _int_setup_players:=2
var _int_setup_difficulty:=2
const INT_RECIPE_HOME:=Vector3(1.82,.88,.51)
const INT_RECIPE_SPOTS=[Vector3(3.23,1.067,-1.34),Vector3(2.62,1.067,-.55),Vector3(3.25,1.067,-.97),Vector3(-.72,1.007,-2.16),Vector3(-1.48,1.007,-2.14)]

func setup_intellectual(data:Dictionary,venue_id:String,account:Array=[],owner_inventory=null)->bool:
 if not data.get("instances") is Dictionary or venue_id.is_empty():return false
 if not is_instance_valid(stage):
  _int_pending_setup={"data":data,"venue":venue_id,"account":account,"owner":owner_inventory}
  return true
 if is_instance_valid(intellectual):
  intellectual.close();intellectual.queue_free();intellectual=null
 _int_inventory=owner_inventory
 intellectual=IntellectualVenue.new();add_child(intellectual)
 if not intellectual.bind_kitchen(self,data,venue_id,account):
  intellectual.queue_free();intellectual=null;return false
 intellectual.changed.connect(func(id:String):intellectual_changed.emit(id))
 intellectual.notice.connect(_say)
 intellectual.ready_for_play.connect(_int_ready)
 intellectual.focus_changed.connect(_int_focus_changed)
 intellectual.commands_requested.connect(func(actions:Array):
  _int_commands=actions.duplicate(true);_int_command_page=0;_actions())
 intellectual.book_requested.connect(func(id:String):open_intellectual_book(id))
 intellectual.exercise_requested.connect(_int_exercise)
 _int_restore.clear()
 for record:Dictionary in IntellectualStore.placed(data,venue_id):
  if intellectual.surfaces.has(record.anchor):_int_restore.append(String(record.anchor))
 _int_restore_next.call_deferred()
 _actions()
 return true

func select_intellectual_item(instance_id:String)->bool:
 if not is_instance_valid(intellectual):return false
 if instance_id.is_empty():_int_selected="";_actions();return true
 var record:Dictionary=intellectual.store.instances.get(instance_id,{})
 if record.get("location")!="inventory":return false
 if not holding.is_empty():_say("Сначала поставьте кухонную утварь.");return false
 _int_selected=instance_id
 _say("Выбрано: "+String(IntellectualRegistry.row(record.game).get("title","Игра"))+". Подойдите к свободному столу.")
 _actions();return true

func open_intellectual_book(item_id:String)->bool:
 if not is_instance_valid(intellectual) or _int_inventory==null or not holding.is_empty() or book.visible:return false
 if not intellectual.open_book(item_id,_int_inventory):_say("Книга недоступна в инвентаре.");return false
 _int_commands=[];_actions();return true

func _int_exercise(exercise:Dictionary)->void:
 # Practical lessons own a different canonical instance. Never reset a live
 # game, escrow, or another physical object's coordinates to open a book task.
 if not is_instance_valid(intellectual) or _int_inventory==null or not holding.is_empty():return
 var game_id:=String(exercise.get("game",""))
 var row:=IntellectualRegistry.row(game_id)
 if row.is_empty() or not _int_inventory.owns_book(String(row.book_id)):return
 var variant:=String(exercise.get("variant",""))
 var descriptor:=IntellectualRegistry.descriptor(game_id)
 if not descriptor.get("variants",[]).any(func(v):return String(v.id)==variant):return
 var opt:Variant=exercise.get("options",{})
 if not opt is Dictionary or not IntellectualStore.valid_state(opt):return
 var seed_:int=int(exercise.get("seed",0))
 var identity:=JSON.stringify([game_id,variant,seed_,opt], "", true).sha256_text()
 var target:Dictionary={}
 for rec:Dictionary in intellectual.store.instances.values():
  if rec.get("exercise_key","")==identity:
   target=rec;break
 if target.is_empty():
  target=IntellectualStore.create(intellectual.store,"inventory","exercise:"+identity,game_id,seed_)
  if target.is_empty():_say("Нет места для новой учебной задачи.");return
  target.exercise_key=identity;target.practice=true
  target.initial_variant=variant;target.initial_options=opt.duplicate(true)
  IntellectualStore.move(intellectual.store,target.id,"inventory","")
  intellectual_changed.emit(target.id)
 if target.location!="inventory" and target.location!=intellectual.location:
  _say("Задача оставлена в другой комнате.");return
 intellectual.close_book()
 if is_instance_valid(intellectual.host):
  if not intellectual.current_spot.is_empty():intellectual.park()
  else:intellectual.close()
 _int_commands=[];_int_unlean()
 if target.location=="inventory":
  _int_selected=String(target.id)
  _say("Учебная задача выбрана. Подойдите к свободному столу. Если занят — освободите стол.")
 else:
  _int_selected=""
  _say("Учебная задача уже на столе. Подойдите к ней, чтобы продолжить.")
 _actions()

func _int_restore_next()->void:
 if not is_instance_valid(intellectual) or _int_restore_running:return
 while not _int_restore.is_empty():
  var spot:String=_int_restore.pop_front()
  _int_restore_running=true;_int_restore_deadline=Time.get_ticks_msec()+6000
  if intellectual.mount_placed(spot,false):return
  _int_restore_running=false
 _actions()

func _int_ready(_id:String)->void:
 # Shared physical surfaces model the tray thickness below local zero.
 # Align the actual bottom of the placed mesh to the real kitchen support.
 var a:Node3D=intellectual.anchor
 if is_instance_valid(a) and not intellectual.current_spot.is_empty() and not a.has_meta("kitchen_contact"):
  var bottom:=INF
  for mesh_node in a.find_children("*","MeshInstance3D",true,false):
   var mesh:=mesh_node as MeshInstance3D
   if mesh.mesh!=null and mesh.is_visible_in_tree():
    var bounds:AABB=mesh.global_transform*mesh.get_aabb()
    bottom=minf(bottom,bounds.position.y)
  if is_finite(bottom):
   var clearance:float=stage.support_height("table")+.001-bottom
   if absf(clearance)<.1:a.global_position.y+=clearance
   a.set_meta("kitchen_contact",true)
 if _int_viewing and not intellectual.glancing:_int_reframe_table()
 if _int_restore_running:
  _int_restore_running=false
  _int_restore_next.call_deferred()
 _actions()

func _int_captures()->bool:
 return is_instance_valid(intellectual) and (is_instance_valid(intellectual.reading_node) or (is_instance_valid(intellectual.host) and not intellectual.glancing))

func _int_near_table()->bool:
 if not is_instance_valid(stage) or not is_instance_valid(stage.player):return false
 var table:Node3D=stage.anchors.get("table")
 if not is_instance_valid(table):return false
 var d:Vector3=stage.player.global_position-table.global_position
 return Vector2(d.x,d.z).length()<=1.35

func _int_view_table()->void:
 if _int_viewing or not is_instance_valid(intellectual.anchor) or intellectual.current_spot.is_empty() or not _int_near_table():return
 # Only lean the existing camera. Never relocate the player body or modify
 # its collision, yaw/pitch or FOV to play a placed object.
 var cam:Camera3D=stage.camera;_int_camera_home=cam.transform;_int_viewing=true
 var target:Vector3=intellectual.anchor.global_position
 var spec:Dictionary=IntellectualRegistry.row(intellectual.store.instances[intellectual.current_id].game)
 var extent:Array=spec.get("extent",[.55,.55])
 var aspect=maxf(1.,float(sub.size.x)/maxf(1.,float(sub.size.y)))
 var height=clampf(maxf(float(extent[1]),float(extent[0])/aspect)*.88+.20,.49,1.15)
 var pose:=Transform3D(Basis.IDENTITY,target+Vector3(0,height,.46)).looking_at(target,Vector3.UP)
 if not _int_reframe_table():_int_camera_pose(pose)

func _int_camera_pose(pose:Transform3D)->void:
 if is_instance_valid(_int_camera_tween):_int_camera_tween.kill()
 _int_camera_tween=create_tween()
 _int_camera_tween.tween_property(stage.camera,"global_transform",pose,.27).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _int_reframe_table()->bool:
 if not _int_viewing or not is_instance_valid(intellectual) or intellectual.glancing or intellectual.current_spot.is_empty() or is_instance_valid(intellectual.reading_node):return false
 if not is_instance_valid(intellectual.host) or not is_instance_valid(intellectual.host.surface):return false
 var boxes:Array[AABB]=[]
 for node in intellectual.host.surface.find_children("*","VisualInstance3D",true,false):
  if node is VisualInstance3D and node.is_visible_in_tree() and node.has_method("get_aabb"):
   var raw:AABB=node.get_aabb()
   if raw.size.length_squared()>.000001:boxes.append(node.global_transform*raw)
 if boxes.is_empty():return false
 var bound:=boxes[0]
 for box:AABB in boxes:bound=bound.merge(box)
 var center:=bound.get_center()
 var direction:=Vector3(0,1,.28).normalized()
 var basis:=Basis.looking_at(-direction,Vector3.UP)
 var cam:Camera3D=stage.camera
 var tangent:=tan(deg_to_rad(cam.fov*.5))
 var aspect:=float(sub.size.x)/maxf(1.,float(sub.size.y))
 var tan_x:=tangent*aspect if cam.keep_aspect==Camera3D.KEEP_HEIGHT else tangent
 var tan_y:=tangent if cam.keep_aspect==Camera3D.KEEP_HEIGHT else tangent/aspect
 var distance:=.25
 for i in 8:
  var p:=basis.inverse()*(bound.get_endpoint(i)-center)
  distance=maxf(distance,p.z+maxf(absf(p.x)/(tan_x*.94),absf(p.y)/(tan_y*.80))+.035)
 _int_camera_pose(Transform3D(basis,center+direction*distance))
 return true

func _int_unlean()->void:
 if not _int_viewing:return
 if is_instance_valid(_int_camera_tween):_int_camera_tween.kill()
 if is_instance_valid(stage) and is_instance_valid(stage.camera):stage.camera.transform=_int_camera_home
 _int_viewing=false

func _int_focus_changed(value:bool)->void:
 if not value:_int_help_open=false;_int_setup_open=false
 _int_cancel_pointer();_set_stick(Vector2.ZERO);look_delta=Vector2.ZERO
 if value:_int_view_table()
 elif not is_instance_valid(intellectual) or not is_instance_valid(intellectual.reading_node):_int_unlean()
 _actions()

func _int_leave()->void:
 _int_help_open=false;_int_setup_open=false
 if not is_instance_valid(intellectual):return
 if is_instance_valid(intellectual.reading_node):intellectual.close_book()
 elif is_instance_valid(intellectual.host):
  if not intellectual.current_spot.is_empty():intellectual.park()
  else:intellectual.close()
 _int_commands=[];_int_unlean();_actions()

func _int_try_place()->void:
 if not _int_near_table() or not is_instance_valid(intellectual) or _int_restore_running or not holding.is_empty():return
 for spot in ["dining_table","dining_table_left","dining_table_right","dining_table_front"]:
  if intellectual._surface_ok(spot,_int_selected) and IntellectualStore.at(intellectual.store,intellectual.location,spot).is_empty():
   if intellectual.place_from_inventory(_int_selected,spot,true):_int_selected="";_actions();return
 _say("Стол занят. Уберите посуду и ингредиенты; книгу рецептов можно отложить на сервант.")

func _int_play_spot(spot:String)->void:
 if not _int_near_table() or not holding.is_empty() or _int_restore_running:return
 if not intellectual.mount_placed(spot,true):_say("Подойдите к столу и освободите место.")

func _int_take_spot(spot:String)->void:
 if not _int_near_table() or _int_restore_running or not holding.is_empty():return
 if not intellectual.take(spot):_say("Дождитесь окончания текущего расчёта.")

func _int_held()->void:
 if not is_instance_valid(intellectual) or _int_restore_running or not holding.is_empty():return
 if intellectual.mount_held(_int_selected):_int_selected="";_actions()

func _int_table_actions()->void:
 if not is_instance_valid(intellectual) or _int_restore_running or not holding.is_empty():return
 if not _int_selected.is_empty():
  var record:Dictionary=intellectual.store.instances.get(_int_selected,{})
  if record.get("location")=="inventory":
   var row:Dictionary=IntellectualRegistry.row(record.game)
   if row.get("placement")=="held":_action("Взять · "+String(row.title),_int_held,40)
   elif focus_id=="table" and _int_near_table():_action("Поставить · "+String(row.title),_int_try_place,40)
 if focus_id=="table" and _int_near_table():
  for r:Dictionary in IntellectualStore.placed(intellectual.store,intellectual.location):
   if not intellectual.surfaces.has(r.anchor):continue
   var spot:=String(r.anchor);var title:=String(IntellectualRegistry.row(r.game).title)
   _action("Играть · "+title,_int_play_spot.bind(spot),50)
   _button(more_list,"Забрать · "+title,_int_take_spot.bind(spot))

func _int_help_capable(host:Node)->bool:
 if not is_instance_valid(host) or host.provider==null:return false
 # An assisted move must not participate in an unsettled wager.
 if int(host.record.get("escrow",0))>0 and not bool(host.record.get("settled",true)):return false
 var state:Variant=host.record.get("state")
 return state is Dictionary and String(state.get("status","playing"))=="playing" and (host.provider.has_method("suggest") or host.provider.has_method("solution"))

func _int_help_reply(host:Node,result:Dictionary,solution:bool)->void:
 if not _int_captures() or not is_instance_valid(host) or intellectual.host!=host or is_instance_valid(intellectual.reading_node):return
 _actions()
 var msg:=""
 if solution:
  if String(result.get("status",""))=="solved":
   msg="Найден путь: %d ходов"%result.get("path",[]).size()
   msg+=" · минимум доказан" if bool(result.get("optimal",false)) else " · минимум не подтверждён"
  else:msg="Решение за отведённый поиск не подтверждено."
 else:msg=String(result.get("label",result.get("message",result.get("explanation","Подтверждён следующий ход"))))
 _say(msg)

func _int_help_invoke(host:Node,method:String)->void:
 if not _int_captures() or intellectual.host!=host or not _int_help_capable(host) or not host.has_method(method):return
 if not bool(host.call(method)):
  _say("Действие пока недоступно. Дождитесь расчёта или запросите помощь заново.");return
 _actions()
 if method=="request_hint" or method=="request_solution":_say("Вычисляю…")
 elif method=="toggle_solution_playback":_say("Автопоказ решения" if bool(host.get("_solution_auto")) else "Автопоказ приостановлен")

func _int_help_menu(host:Node)->void:
 if not host.has_meta("kitchen_help_connected"):
  host.set_meta("kitchen_help_connected",true)
  if host.has_signal("hint_ready"):host.hint_ready.connect(func(result:Dictionary):_int_help_reply(host,result,false))
  if host.has_signal("solution_ready"):host.solution_ready.connect(func(result:Dictionary):_int_help_reply(host,result,true))
 if not _int_help_open:
  _button(more_list,"Помощь",func():_int_help_open=true;_actions();more_panel.show();_position_more())
  return
 _button(more_list,"Назад",func():_int_help_open=false;_actions();more_panel.show();_position_more())
 if host.provider.has_method("suggest") and host.has_method("request_hint"):
  _button(more_list,"Подсказка",_int_help_invoke.bind(host,"request_hint"))
  if host.get("_current_hint") is Dictionary and int(host.get("_hint_revision"))==int(host.record.revision):
   _button(more_list,"Применить подсказку",_int_help_invoke.bind(host,"apply_hint"))
 if host.provider.has_method("solution") and host.has_method("request_solution"):
  if host.has_method("has_solution") and host.has_solution():
   _button(more_list,"Следующий ход решения",_int_help_invoke.bind(host,"next_solution_step"))
   _button(more_list,"Пауза автопоказа" if bool(host.get("_solution_auto")) else "Показать решение",_int_help_invoke.bind(host,"toggle_solution_playback"))
  else:_button(more_list,"Найти решение",_int_help_invoke.bind(host,"request_solution"))

func _int_setup_capable(host:Node)->bool:
 if not is_instance_valid(host) or host.record.get("practice",false):return false
 var state:Variant=host.record.get("state")
 return state is Dictionary and String(host.record.game) in ["domino","shogi","dai_shogi","xiangqi"] and (int(host.record.get("escrow",0))==0 or bool(host.record.get("settled",true)))

func _int_setup_show()->void:
 _actions();more_panel.show();_position_more()

func _int_open_setup(host:Node)->void:
 if not _int_setup_capable(host):return
 _int_setup_open=true;_int_setup_variant="";_int_help_open=false;_int_stake=0
 _int_setup_players=clampi(int(host.record.state.get("n",2)),2,4)
 _int_setup_difficulty=clampi(int(host.record.state.get("difficulty",2)),1,3 if host.record.game=="domino" else 4)
 _int_setup_show()

func _int_setup_menu(host:Node)->void:
 if not _int_setup_open:
  _button(more_list,"Новая партия…",_int_open_setup.bind(host));return
 _button(more_list,"Назад",func():
  if _int_setup_variant.is_empty():_int_setup_open=false
  else:_int_setup_variant=""
  _int_setup_show())
 var domino:bool=host.record.game=="domino"
 if _int_setup_variant.is_empty():
  for row:Dictionary in host.descriptor.get("variants",[]):
   _button(more_list,String(row.get("title","")),func():
    _int_setup_variant=String(row.id)
    if domino and _int_setup_variant in ["kozel","sea_kozel","osel"] and _int_setup_players==3:_int_setup_players=4
    _int_setup_show())
  return
 if domino:
  _button(more_list,"Участников · "+str(_int_setup_players),func():
   var counts:=[2,4] if _int_setup_variant in ["kozel","sea_kozel","osel"] else [2,3,4]
   _int_setup_players=counts[(counts.find(_int_setup_players)+1)%counts.size()];_int_setup_show())
 var levels:=["Новичок","Обычный","Сильный","Эксперт"]
 _button(more_list,"Сложность · "+levels[_int_setup_difficulty-1],func():
  _int_setup_difficulty=_int_setup_difficulty%(3 if domino else 4)+1;_int_setup_show())
 if domino:
  _button(more_list,"Ставка · $"+str(_int_stake),func():
   var stakes=[0,5,10,25,50]
   _int_stake=stakes[(stakes.find(_int_stake)+1)%stakes.size()];_int_setup_show())
 _button(more_list,"Начать новую партию",func():
  var options:={"difficulty":_int_setup_difficulty}
  if domino:options.players=_int_setup_players
  if host.begin(_int_setup_variant,options,_int_stake if domino else 0):
   _int_setup_open=false;_int_setup_variant="";_actions()
  else:_say("Начать партию нельзя: проверьте средства или дождитесь расчёта."))
 if String(host.record.state.get("status","playing"))=="playing":
  var label:=_label(more_list,"Начало заменит прежнюю партию.",12)
  label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func _int_play_actions()->void:
 exact_row.hide()
 panel_rect.visible=not is_instance_valid(intellectual.reading_node)
 panel_rect.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 cross.hide()
 if is_instance_valid(move_pad):move_pad.hide()
 hint.text=""
 if is_instance_valid(object_card):object_card.hide()
 if is_instance_valid(intellectual.reading_node):
  # Physical book handles pages/gestures. No overlay navigation.
  readout.text="";return
 if not is_instance_valid(intellectual.host):return
 var host=intellectual.host
 var title:=String(IntellectualRegistry.row(intellectual.store.instances[intellectual.current_id].game).get("title","Игра"))
 readout.text=title
 _action("Встать" if not intellectual.current_spot.is_empty() else "Убрать",_int_leave,80)
 if not intellectual.current_spot.is_empty():_action("Забрать",_int_take_spot.bind(intellectual.current_spot),10)
 if _int_inventory!=null and _int_inventory.has_method("owns_book"):
  var book_item:=String(IntellectualRegistry.row(intellectual.store.instances[intellectual.current_id].game).get("book_id",""))
  if _int_inventory.owns_book(book_item):_action("Книга",open_intellectual_book.bind(book_item),10)
 if _int_setup_capable(host):
  _int_setup_menu(host)
  if _int_setup_open:_pack_touch_actions();return
 else:_int_setup_open=false
 if _int_help_capable(host):
  _int_help_menu(host)
  if _int_help_open:_pack_touch_actions();return
 else:_int_help_open=false
 if not _int_commands.is_empty():
  var begin:=_int_command_page*5
  for a:Dictionary in _int_commands.slice(begin,begin+5):
   if not a.has("parameter") and not a.has("min"):_button(more_list,String(a.get("label","Ход")),host.action_requested.bind(a.duplicate(true)))
  if _int_commands.size()>5:_button(more_list,"Следующие",func():_int_command_page=(_int_command_page+1)%ceili(_int_commands.size()/5.);_actions())
 var rec:Dictionary=intellectual.store.instances.get(intellectual.current_id,{})
 var state:Variant=rec.get("state")
 if rec.game not in ["domino","shogi","dai_shogi","xiangqi"] and not rec.get("practice",false) and state is Dictionary and (state.get("status")!="playing" or int(rec.get("moves",0))==0) and (int(rec.get("escrow",0))==0 or bool(rec.get("settled",true))):
  for row:Dictionary in host.descriptor.get("variants",[]):
   if row.id!=rec.get("variant","") or state.get("status")!="playing":
    _button(more_list,"Новая · "+String(row.get("title","")),func():
     if not host.begin(String(row.id),{},0):_say("Начать партию нельзя: дождитесь расчёта."))
 _pack_touch_actions()

func _int_point_blocked(point:Vector3,radius:float)->bool:
 if not is_instance_valid(intellectual):return false
 for r:Dictionary in IntellectualStore.placed(intellectual.store,intellectual.location):
  var spec:Dictionary=intellectual.surfaces.get(r.anchor,{})
  var row:Dictionary=IntellectualRegistry.row(r.game)
  if spec.is_empty() or row.is_empty() or not is_instance_valid(spec.support):continue
  var local:Vector3=(spec.support.global_transform*spec.pose).affine_inverse()*point
  var dim:Array=row.extent
  if absf(local.y)<.38 and absf(local.x)<float(dim[0])*.5+radius and absf(local.z)<float(dim[1])*.5+radius:return true
 return false

func _int_recipe_reachable()->bool:
 if not is_instance_valid(stage) or not is_instance_valid(stage.player) or not is_instance_valid(stage.anchors.get("recipe")):return false
 var d:Vector3=stage.player.global_position-stage.anchors.recipe.global_position
 return Vector2(d.x,d.z).length()<=1.35
func _int_move_recipe()->void:
 if not is_instance_valid(intellectual) or not _int_recipe_reachable() or not holding.is_empty():return
 var recipe:Node3D=stage.anchors.recipe
 var choices:Array=[INT_RECIPE_HOME] if _int_recipe_parked else INT_RECIPE_SPOTS
 for candidate:Vector3 in choices:
  if _int_point_blocked(candidate,.19):continue
  var vacant:=true
  for prop:Node3D in stage.props.values():
   if not is_instance_valid(prop) or not prop.is_visible_in_tree():continue
   var q:Vector3=prop.global_position-candidate
   var radius=maxf(.10,float(prop.get_meta("carry_radius",.13)))
   if absf(q.y)<.32 and Vector2(q.x,q.z).length()<radius+.20:vacant=false;break
  if vacant:
   recipe.global_position=candidate;_int_recipe_parked=candidate!=INT_RECIPE_HOME
   _say("Книга рецептов перемещена.");_actions();return
 _say("На серванте нет свободного места для книги рецептов." if not _int_recipe_parked else "Стол занят.")

func _int_cancel_pointer()->void:
 _int_touch=-1;_int_mouse=false
 if is_instance_valid(intellectual) and "_pointer" in intellectual:intellectual._pointer=false

func _int_gui(event:InputEvent)->bool:
 if not _int_captures():return false
 if is_instance_valid(_int_camera_tween) and _int_camera_tween.is_running():return true
 if event is InputEventScreenTouch:
  var px:Vector2=get_global_transform_with_canvas()*event.position
  if event.pressed and _int_touch<0 and event.index!=move_index:
   _int_touch=event.index;_int_press_time=Time.get_ticks_msec();_int_last=px
   if not intellectual.pointer_press(px):_int_touch=-1
  elif not event.pressed and event.index==_int_touch:
   _int_touch=-1
   if event.canceled:_int_cancel_pointer()
   else:intellectual.pointer_release(px,Time.get_ticks_msec()-_int_press_time)
  return true
 if event is InputEventScreenDrag and event.index==_int_touch:
  var px:Vector2=get_global_transform_with_canvas()*event.position
  intellectual.pointer_drag(px,px-_int_last);_int_last=px;return true
 if event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and not touch_controls:
  var px:Vector2=get_global_transform_with_canvas()*event.position
  if event.pressed:
   _int_mouse=true;_int_press_time=Time.get_ticks_msec();_int_last=px
   if not intellectual.pointer_press(px):_int_mouse=false
  elif _int_mouse:
   _int_mouse=false;intellectual.pointer_release(px,Time.get_ticks_msec()-_int_press_time)
  return true
 if event is InputEventMouseMotion and event.device!=-1 and _int_mouse:
  var px:Vector2=get_global_transform_with_canvas()*event.position
  intellectual.pointer_drag(px,px-_int_last);_int_last=px;return true
 return false

func setup(owner, entry: Vector2, existing = null) -> void:
 game=owner
 view_entry=entry
 sim=existing if existing != null else Sim.new()

func _ready() -> void:
 mouse_filter=Control.MOUSE_FILTER_PASS
 set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
 if sim==null:sim=Sim.new()
 if OS.has_feature("android"):
  var pixels_per_unit:=get_viewport().get_screen_transform().get_scale().abs().y
  var required_pixels:=48.0*float(DisplayServer.screen_get_dpi())/160.0
  touch_target=clampf(required_pixels/maxf(pixels_per_unit,.1),TOUCH_TARGET,84.0)
 sub=SubViewport.new()
 sub.own_world_3d=true
 sub.audio_listener_enable_3d=true
 sub.msaa_3d=Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X
 sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 add_child(sub)
 scene=SceneResolution.texture_surface(self,sub)
 scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 stage=Stage.new()
 sub.add_child(stage)
 on_hob={"pan":"burner_pan","pot":"burner_pot"}
 _restore_room()
 _mount_foley()
 var before:=get_children()
 _make_hud()
 safe_ui=FullFrame.mount_ui(self,get_children().filter(func(node):return node not in before and node is Control and not node is CenterContainer and not (node.anchor_left==.5 and node.anchor_right==.5 and node.mouse_filter==Control.MOUSE_FILTER_IGNORE)),false)
 _fit_viewport.call_deferred()
 splash=ColorRect.new()
 splash.color=Color("#180f10")
 splash.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(splash)
 splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 create_tween().tween_property(splash,"modulate:a",0.0,0.65)
 if not touch_controls:_say("WASD: идти · ПКМ: оглянуться · Клик / E: действие · Q: вернуть предмет")
 _actions()
 if not _int_pending_setup.is_empty():
  var pending:=_int_pending_setup;_int_pending_setup={}
  setup_intellectual(pending.data,pending.venue,pending.account,pending.owner)

func _make_hud() -> void:
 var header := HBoxContainer.new()
 add_child(header)
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_left=19;header.offset_right=-19;header.offset_top=12 if touch_controls else 17
 title_label=_label(header,"К У Х Н Я",24)
 title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 title_label.add_theme_color_override("font_outline_color",Color("352620"))
 title_label.add_theme_constant_override("outline_size",4)
 recover_button=_button(header,"Поднять утварь",_recover_thrown)
 recover_button.hide()
 _button(header,"Рецепты",_toggle_book)
 _button(header,"В дом",cancel)
 var center:=CenterContainer.new()
 add_child(center)
 center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 cross=_label(center,"+",17)
 cross.modulate=Color(1.0,1.0,1.0,0.7)
 cross.add_theme_color_override("font_outline_color",Color("212323"))
 cross.add_theme_constant_override("outline_size",4)
 var panel:=PanelContainer.new()
 panel_rect=panel
 add_child(panel)
 panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 panel.offset_left=145 if touch_controls else 18;panel.offset_right=-18;panel.offset_bottom=-15
 panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
 panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new() if touch_controls else _paper(true))
 var layout:=VBoxContainer.new()
 layout.add_theme_constant_override("separation",4)
 panel.add_child(layout)
 if touch_controls:
  layout.mouse_filter=Control.MOUSE_FILTER_IGNORE
  # Context card follows the reticle, independent of the action buttons.
  object_card=PanelContainer.new()
  add_child(object_card)
  object_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
  object_card.offset_left=-171;object_card.offset_right=171
  object_card.offset_top=34;object_card.offset_bottom=34
  object_card.grow_vertical=Control.GROW_DIRECTION_END
  object_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var card_style:=_paper(true)
  card_style.bg_color=Color("#241b17d9")
  card_style.content_margin_left=8;card_style.content_margin_right=8
  card_style.content_margin_top=4;card_style.content_margin_bottom=4
  object_card.add_theme_stylebox_override("panel",card_style)
  readout=_label(object_card,"",14)
  readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  readout.max_lines_visible=3
  object_card.hide()
  hint=_label(layout,"",13)
  hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
  hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  hint.add_theme_color_override("font_outline_color",Color("#211b17"))
  hint.add_theme_constant_override("outline_size",5)
  hint.hide()
 else:
  readout=_label(layout,"",17);hint=_label(layout,"",14)
  hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 hint.add_theme_color_override("font_color",Color("#dec2ab"))
 tools_row=HFlowContainer.new()
 if touch_controls:tools_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
 tools_row.alignment=FlowContainer.ALIGNMENT_END if touch_controls else FlowContainer.ALIGNMENT_BEGIN
 tools_row.add_theme_constant_override("h_separation",8 if touch_controls else 5)
 tools_row.add_theme_constant_override("v_separation",7 if touch_controls else 4)
 layout.add_child(tools_row)
 exact_row=HBoxContainer.new();layout.add_child(exact_row)
 dose_label=_label(exact_row,"Порция",14)
 amount=SpinBox.new();amount.min_value=0.1;amount.max_value=2000;amount.step=0.1;amount.value=50.0
 amount.custom_minimum_size=Vector2(101 if touch_controls else 96,touch_target if touch_controls else 30)
 exact_row.add_child(amount)
 amount.value_changed.connect(func(value:float):
  if not dose_updating and not dose_key.is_empty():dose_values[dose_key]=value)
 amount.get_line_edit().text_submitted.connect(func(_value:String):
  amount.apply()
  amount.get_line_edit().release_focus()
  if OS.has_feature("mobile"):DisplayServer.virtual_keyboard_hide())
 if touch_controls:
  dose_buttons.append(_button(exact_row,"−",func():_nudge_dose(-1.0)))
  dose_buttons.append(_button(exact_row,"+",func():_nudge_dose(1.0)))
 _label(exact_row,"Наклон",14)
 tilt=HSlider.new();tilt.min_value=-1;tilt.max_value=1;tilt.step=0.01;tilt.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 tilt.custom_minimum_size=Vector2(94,touch_target if touch_controls else 30);exact_row.add_child(tilt)
 _button(exact_row,"↻",func():held_yaw=wrapf(held_yaw+PI*0.25,-PI,PI))
 var distance:=HSlider.new()
 distance.min_value=0.56;distance.max_value=1.18;distance.step=0.01;distance.value=held_distance
 distance.custom_minimum_size=Vector2(92 if touch_controls else 62,touch_target if touch_controls else 30);distance.tooltip_text="Дальность удержания"
 _label(exact_row,"↔",18)
 exact_row.add_child(distance)
 distance.value_changed.connect(func(value:float):held_distance=value)
 if touch_controls:
  move_pad=Panel.new()
  add_child(move_pad)
  move_pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
  move_pad.offset_left=19;move_pad.offset_right=125
  move_pad.offset_top=-121;move_pad.offset_bottom=-15
  move_pad.add_theme_stylebox_override("panel",_paper(true))
  move_pad.self_modulate.a=0.68
  move_pad.gui_input.connect(_pad_input)
  move_thumb=Panel.new();move_pad.add_child(move_thumb)
  move_thumb.size=Vector2(38,38);move_thumb.position=Vector2(34,34)
  move_thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
  move_thumb.add_theme_stylebox_override("panel",_paper(false))
 more_panel=PanelContainer.new()
 more_panel.custom_minimum_size.x=238
 more_panel.add_theme_stylebox_override("panel",_paper(true))
 add_child(more_panel)
 more_list=VBoxContainer.new()
 more_list.add_theme_constant_override("separation",7)
 more_panel.add_child(more_list)
 more_panel.hide()
 panel_rect.resized.connect(_position_more)
 more_panel.resized.connect(_position_more)
 book=PanelContainer.new()
 add_child(book)
 book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 book.offset_top=73;book.offset_bottom=-102;book.offset_left=60;book.offset_right=-60
 book.add_theme_stylebox_override("panel",_paper(false))
 var pages:=VBoxContainer.new();book.add_child(pages)
 var tabs:=HBoxContainer.new();pages.add_child(tabs)
 _button(tabs,Guide.TITLES[0],func():_page(0))
 _button(tabs,Guide.TITLES[1],func():_page(1))
 _button(tabs,"Закрыть",_toggle_book)
 page_body=RichTextLabel.new()
 page_body.bbcode_enabled=true;page_body.selection_enabled=false
 page_body.add_theme_font_size_override("normal_font_size",18);page_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
 pages.add_child(page_body)
 _page(0)
 book.hide()

func _fit_viewport()->void:
 var parent:=get_parent_control()
 if parent==null:return
 var full:=get_viewport_rect()
 var local:=parent.get_global_transform_with_canvas().affine_inverse()*full
 if not position.is_equal_approx(local.position):position=local.position
 if not size.is_equal_approx(local.size):size=local.size
 FullFrame.fit_ui(self,safe_ui,false)

func _dose_context()->void:
 var key:=""
 var unit:="мл"
 var preset:=50.0
 if holding in INGREDIENTS and holding!="egg":
  key=holding
  unit="мл" if holding in FLUIDS else "г"
  preset=float({"milk":300,"flour":100,"sugar":10,"salt":1,"oil":15,"chicken":400,"potato":300,"carrot":100,"onion":100,"noodles":70,"pepper":1,"greens":10,"bay":1}.get(key,50))
 elif holding=="ladle":
  key="ladle";preset=75
 elif _pourable(holding):
  key="sink:"+holding if _at_sink(focus_id) else "transfer:"+holding
  if _at_sink(focus_id):preset=1500 if holding=="pot" else 240
 if key!=dose_key:
  dose_key=key
  dose_updating=true
  amount.value=float(dose_values.get(key,preset))
  dose_updating=false
 dose_label.text="Порция, "+unit
 amount.visible=not key.is_empty()
 dose_label.visible=amount.visible
 for button:Button in dose_buttons:button.visible=amount.visible

func _nudge_dose(direction:float)->void:
 var step:=1.0 if dose_key in ["salt","pepper","oil","bay"] else 5.0 if dose_key=="sugar" or dose_key=="ladle" else 10.0 if not dose_key.begins_with("sink:") else 50.0
 amount.value=clampf(amount.value+direction*step,amount.min_value,amount.max_value)

func _pad_input(event:InputEvent) -> void:
 if event is InputEventScreenTouch:
  if event.pressed and move_index<0 and event.index!=look_index:move_index=event.index
  elif not event.pressed and move_index==event.index:
   move_index=-1
   _set_stick(Vector2.ZERO)
 if (event is InputEventScreenDrag or event is InputEventScreenTouch) and move_index==event.index:
  _set_stick(((event.position-move_pad.size*0.5)/42.0).limit_length(1.0))
 move_pad.accept_event()

func _set_stick(axis:Vector2) -> void:
 stick=axis
 if move_thumb!=null:move_thumb.position=(move_pad.size-move_thumb.size)*0.5+axis*37.0

func _paper(dark:bool) -> StyleBoxFlat:
 var s:=StyleBoxFlat.new()
 s.bg_color=Color(0.10,0.055,0.06,0.94) if dark else Color("#402321")
 s.border_color=Color("#9a5d42");s.set_border_width_all(1);s.set_corner_radius_all(10)
 s.content_margin_left=12;s.content_margin_right=12;s.content_margin_top=7;s.content_margin_bottom=7
 return s

func _label(parent:Node, value:String, px:int) -> Label:
 var l:=Label.new();l.text=value;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_color",INK);parent.add_child(l);return l

func _button(parent:Node, value:String, fn:Callable) -> Button:
 var b:=Button.new();b.text=value;b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=36
 if touch_controls:b.custom_minimum_size=Vector2(touch_target,touch_target)
 b.add_theme_font_override("font",FONT);b.add_theme_font_size_override("font_size",16 if touch_controls else 14)
 b.add_theme_stylebox_override("normal",_paper(false));b.add_theme_color_override("font_color",INK)
 parent.add_child(b)
 if fn.is_valid():b.pressed.connect(fn)
 return b

func _page(index:int) -> void:
 recipe_index=index
 page_body.text=Guide.PAGES[index]
 page_body.scroll_to_line(0)

func _toggle_book() -> void:
 if _int_captures():_say("Сначала уберите игру или книгу.");return
 book.visible=not book.visible
 panel_rect.visible=not book.visible
 if is_instance_valid(object_card):object_card.visible=not book.visible and _has_inspected_object()
 if move_pad!=null:move_pad.visible=not book.visible
 cross.visible=not book.visible
 _play_cue("porcelain",-17.0)
 reset_controls(false)

func _name(id:String) -> String:
 return str(NAMES.get(id,INGREDIENTS.get(id,id)))

func _data_id(id:String) -> String:
 return "vermicelli" if id=="noodles" else ("cup" if id=="measuring_cup" else id)

func _say(message:String) -> void:
 if hint==null:return
 hint.text=message
 if touch_controls:
  toast_seconds=2.8
  hint.visible=not message.is_empty()

func _vessel(id:String) -> bool:
 return sim.vessels.has(_data_id(id)) and id not in ["knife","whisk","spatula","spoon","fork","teaspoon"]

func _pourable(id:String)->bool:
 return _vessel(id) and id not in ["knife","whisk","spatula","spoon","fork","teaspoon","board"]

func _body(id:String) -> RigidBody3D:
 return stage.get_prop(id) if stage.has_method("get_prop") else null

func _slot(id:String)->String:
 if id in ["pan","knob_pan","burner_pan"]:return "burner_pan"
 if id in ["pot","knob_pot","burner_pot"]:return "burner_pot"
 if id=="burner":
  var near_x:float=stage.position_of("burner_pan").x
  return "burner_pan" if holding=="pan" or (holding!="pot" and stage.camera.global_position.x<=near_x) else "burner_pot"
 return ""

func _landing(id:String)->String:
 if id.begins_with("burner") or id.begins_with("knob"):return _slot(id) if holding in ["pot","pan"] else ""
 return id

func _grab(id:String) -> void:
 var obj:=_body(id)
 if obj==null:
  _say("Этот предмет закреплён.")
  return
 if not holding.is_empty():return
 holding=id
 return_pose=obj.global_transform
 thrown_tools.erase(id)
 return_frozen=obj.freeze
 return_hob=str(on_hob.get(id,""))
 return_scale=scale_id==_data_id(id)
 return_lid=id=="lid" and on_pot
 held_yaw=wrapf(obj.global_rotation.y-stage.camera.global_rotation.y,-PI,PI)
 obj.linear_velocity=Vector3.ZERO;obj.angular_velocity=Vector3.ZERO
 obj.set_meta("prior_speed",0.0)
 _play_cue(_material_cue(id),-19.0)
 if scale_id==_data_id(id):scale_id=""
 if on_hob.erase(id):sim.flame(id,0.0)
 if id=="lid" and on_pot:sim.cover("pot",false);on_pot=false
 grabbed_layer=obj.collision_layer;grabbed_mask=obj.collision_mask
 obj.freeze_mode=RigidBody3D.FREEZE_MODE_KINEMATIC
 obj.freeze=true;obj.collision_layer=0;obj.collision_mask=0
 _say("В руках: "+_name(id))
 _actions()

func _drop(target:String, throw:=false) -> void:
 var obj:=_body(holding)
 if obj==null:return
 var anchor:=_landing(target)
 var snap:=false
 var yaw_angle:float=stage.camera.global_rotation.y+held_yaw
 if not anchor.is_empty() and (target in VESSEL_POSITIONS or (holding=="lid" and target=="pot")):
  var point:Vector3=stage.placement_point(anchor,current_aim,obj,yaw_angle)
  if not point.is_finite():
   _say("Нет места. Наведи на свободную поверхность.")
   return
  if _int_point_blocked(point,maxf(.06,float(obj.get_meta("carry_radius",.13)))):_say("Здесь разложена игра. Выберите свободное место.");return
  obj.global_position=point
  obj.global_rotation=Vector3(0,yaw_angle,0)
  snap=anchor in ["scales","sink","burner_pan","burner_pot","pot"]
 elif not throw:
  obj.global_transform=return_pose
  snap=return_frozen
  if not return_hob.is_empty():
   on_hob[holding]=return_hob
   sim.flame(holding,float(burners.get(return_hob,0.0)))
  if return_scale:scale_id=_data_id(holding)
  if return_lid:sim.cover("pot",true);on_pot=true
 if anchor=="scales" and _pourable(holding):scale_id=_data_id(holding)
 if anchor in ["burner_pan","burner_pot"]:
  on_hob[holding]=anchor
  sim.flame(holding,float(burners[anchor]))
 if holding=="lid" and target=="pot":
  sim.cover("pot",true);on_pot=true
 obj.collision_layer=grabbed_layer;obj.collision_mask=grabbed_mask
 obj.freeze=snap
 if throw:
  obj.linear_velocity=-stage.camera.global_basis.z*2.7+Vector3.UP*.60
  thrown_tools[holding]={"pose":return_pose,"frozen":return_frozen}
 holding="";flow_target="";tilt.value=0.0
 _stop_fill()
 work_id="";work_index=-1
 stage.mark_placement(Vector3.INF)
 _say("Брошено." if throw else "Поставлено." if not anchor.is_empty() else "На прежнем месте.")
 _actions()

func _retrieve_candidate()->String:
 for id:String in thrown_tools:
  var obj:=_body(id)
  if obj!=null and (obj.global_position.y<.37 or obj.global_position.length()>7.0):return id
 return ""

func _recover_thrown()->void:
 var id:=_retrieve_candidate()
 if id.is_empty() or not holding.is_empty():return
 var obj:=_body(id)
 # The same interrupted item, not a new full container; all contents
 # remain in the model. Picking up normally is still possible.
 var saved:Dictionary=thrown_tools[id]
 _grab(id)
 return_pose=saved.pose
 return_frozen=saved.frozen
 _say("С пола в руки: "+_name(id)+". Поставь на поверхность или верни на место.")

func _choose(id:String) -> void:
 if focus_id==id:return
 focus_id=id
 stage.focus(id)
 cross.modulate=Color("ffdf9a") if not id.is_empty() else Color(1.0,1.0,1.0,0.65)
 # The flow pauses on loss of aim but keeps the amount already delivered.
 # Explicit cancel, returning to the same target or starting a new dose are distinct.
 if not _at_sink(id):_stop_fill()
 _actions()

func _action(label:String, action:Callable, priority:=10) -> void:
 _button(tools_row,label,action)
 if priority>primary_rank:
  primary_rank=priority
  primary_action=action

func _world_tap(point:Vector2, assisted:bool)->void:
 var id:=_aim(point,assisted)
 if id.is_empty():return
 current_aim=point*Vector2(sub.size)/size
 if assisted and touch_controls:tap_focus=point
 _choose(id)
 _activate_primary()

func _begin_work(id:String)->void:
 work_id="" if work_id==id else id
 work_travel=Vector2.ZERO
 work_local=Vector2.ZERO
 _say("Свайпай: резать поперёк доски." if holding=="knife" else "Веди венчик кругами в миске." if holding=="whisk" else "Рабочий жест выключен.")
 if work_id.is_empty():_say("Осмотр кухни.")
 _actions()

func _tool_swipe(delta:Vector2)->void:
 if work_id.is_empty():return
 work_local=(work_local+delta*.001).limit_length(.13)
 work_travel+=delta.abs()
 if holding=="knife" and work_travel.x>38.0:
  work_travel=Vector2.ZERO
  _prepare(work_id,"chop")
 elif holding=="whisk" and work_travel.length()>44.0:
  work_travel=Vector2.ZERO
  sim.stir(work_id,.17)
  _play_cue("porcelain",-15.0)

func _actions() -> void:
 if tools_row==null:return
 more_panel.hide()
 for group:Container in [tools_row,more_list]:
  for old:Node in group.get_children():
   group.remove_child(old);old.queue_free()
 primary_rank=-100
 primary_action=Callable()
 if _int_captures():_int_play_actions();return
 panel_rect.visible=not book.visible
 panel_rect.add_theme_stylebox_override("panel",StyleBoxEmpty.new() if touch_controls else _paper(true))
 cross.visible=not book.visible
 if is_instance_valid(move_pad):move_pad.visible=not book.visible
 var id:=focus_id
 var dest:=_data_id(id)
 var src:=_data_id(holding)
 exact_row.visible=not holding.is_empty() and precise
 if not holding.is_empty():
  _button(more_list,"Скрыть точную настройку" if precise else "Точная настройка: порция и наклон",func():precise=not precise;_actions())
 _dose_context()
 if not holding.is_empty():
  var can_place:bool=(id in VESSEL_POSITIONS and not _landing(id).is_empty()) or (holding=="lid" and id=="pot")
  if can_place:_action("Поставить",func():_drop(id),30 if not _at_sink(id) else 5)
  if holding in PACKAGED and not opened.has(holding):
   _action("Открыть",func():opened[holding]=true;_play_cue("porcelain",-21.0);_say("Упаковка открыта.");_actions())
  elif _vessel(id) and id!=holding:
   if holding=="knife":
    _action("Нарезать",func():_prepare(dest,"chop"))
    _action("Очистить",func():_prepare(dest,"peel"))
    _action("Осмотреться" if work_id==dest else "Резать свайпом",func():_begin_work(dest))
   elif holding=="egg":_action("Разбить яйцо",func():_play_cue("egg_crack");_add(dest,"egg",50.0))
   elif INGREDIENTS.has(holding):
    if holding in FLUIDS or holding in ["flour","salt","sugar","noodles","pepper"]:
     _action("Остановить подачу" if dest==flow_target else "Лить / сыпать",func():_toggle_flow(dest))
    else:_action("Добавить порцию",func():_add(dest,src,amount.value))
   elif holding in ["whisk","spoon","fork","teaspoon"]:
    _action("Перемешать",func():sim.stir(dest,0.22);_gesture(dest,"stir");_play_cue("porcelain",-13.0))
    if holding=="whisk":_action("Осмотреться" if work_id==dest else "Вести венчик",func():_begin_work(dest))
   elif holding=="ladle":
    _action("Зачерпнуть",func():_transfer(dest,"ladle"))
    _action("Вылить",func():_transfer("ladle",dest))
    if id=="pot":_action("Вынуть курицу",func():_lift_chicken())
   elif holding=="spatula" and id=="pan":
    _action("Перевернуть",func():_flip())
    _action("На тарелку",func():_transfer("pan","plate"))
   elif holding=="sponge":
    _action("Помыть",func():_wash(dest))
   elif _pourable(holding):
    _action("Перелить / переложить",func():_transfer(src,dest))
  if _pourable(holding) and _at_sink(id):
   _action("Остановить набор" if not faucet_fill.is_empty() else "Набрать воды",func():_fill(src))
   _action("Слить",func():_drain_sink(src))
   _action("Промыть",func():_wash_under_tap(src))
  elif _at_sink(id) and (holding in INGREDIENTS or sim.vessels.has(src)):
   _action("Промыть под краном",func():_wash_under_tap(src))
  if not can_place:_button(more_list,"Вернуть на место",func():_drop(""))
  else:_button(more_list,"Вернуть на место",func():_drop(""))
 else:
  if _body(id)!=null:_action("Взять",func():_grab(id))
  if id in STORAGE:_action("Открыть / закрыть",func():stage.toggle_storage(id);_play_cue("metal",-19.0))
  if id in ["scales",scale_id] and not scale_id.is_empty():_action("Тара",func():sim.tare(scale_id))
  var slot:=str(on_hob.get(id,_slot(id) if not _vessel(id) else ""))
  if not slot.is_empty():
   if id.begins_with("knob") or id.begins_with("burner"):
    var burning:=float(burners.get(slot,0.0))>0.0
    _action("Выключить конфорку" if burning else "Зажечь конфорку",func():_heat(slot,-1.0 if burning else .5);_actions(),40)
   _action("Пламя −",func():_heat(slot,-0.25));_action("Пламя +",func():_heat(slot,0.25))
  if id=="recipe":
   _action("Читать",_toggle_book)
   if is_instance_valid(intellectual) and _int_recipe_reachable():_action("Вернуть рецепт на стол" if _int_recipe_parked else "Убрать рецепт на сервант",_int_move_recipe,5)
  if _vessel(id):
   if id=="board" and sim.mass("board")>0.0:
    _action("С доски в суп",func():_transfer_all("board","pot"))
    _action("С доски на сковороду",func():_transfer_all("board","pan"))
   if id=="pan" and sim.vessels.pan.pancakes.is_empty() and sim.mass("pan")>0.0:
    _action("Зажарку в суп",func():_transfer_all("pan","pot"))
   if id=="pot":_action("Снять пену",func():sim.skim("pot",0.5))
   if id in ["plate","soup_bowl"]:_action("Попробовать",func():_taste(dest))
 if _at_sink(id):_action("Закрыть кран" if stream_on else "Открыть кран",_tap_water)
 if not holding.is_empty():
  # A separate, deliberately secondary action. Mis-aiming at a vessel is
  # not a reason to litter the floor.
  var toss:=_button(more_list,"Бросить",func():_drop("",true))
  toss.pressed.connect(more_panel.hide)
 _int_table_actions()
 _pack_touch_actions()
 _refresh()

func _pack_touch_actions()->void:
 var buttons:=tools_row.get_children()
 var primary_count:=3 if touch_controls else 4
 if touch_controls and buttons.size()+int(more_list.get_child_count()>0)>primary_count:
  for i in range(primary_count-1,buttons.size()):
   var button:=buttons[i] as Button
   if button.text.ends_with("кран"):continue
   button.reparent(more_list,false)
   button.pressed.connect(more_panel.hide)
 if more_list.get_child_count()>0:
  var more_button:=_button(tools_row,"Ещё · %d"%more_list.get_child_count(),func():
   more_panel.visible=not more_panel.visible
   _position_more.call_deferred())
  more_button.tooltip_text="Дополнительные действия: точная порция, наклон, вернуть или бросить предмет."

func _position_more()->void:
 if not is_instance_valid(more_panel) or not more_panel.visible:return
 var width:=safe_ui.size.x if is_instance_valid(safe_ui) else size.x
 more_panel.position=Vector2(width-more_panel.size.x-18,maxf(78.0,panel_rect.position.y-more_panel.size.y-8))

func _flip() -> void:
 if sim.flip("pan"):_gesture("pan","flip");_play_cue("metal",-13.0);_say("Перевёрнут! Теперь жарится вторая сторона.")
 else:_say("Низ ещё не схватился. Блин пока не переворачивается.")

func _prepare(id:String, action:String) -> void:
 if action=="wash" and not stream_on:
  _say("Сначала открой кран.")
  return
 var changed:=false
 for ingredient:String in sim.contents(id):
  changed=sim.prepare(id,ingredient,action) or changed
 if changed and action in ["chop","peel"]:_gesture(id,"chop");_play_cue("chop")
 _say("Готово." if changed else "В этой ёмкости нечего обработать.")

func _add(id:String, ingredient:String, grams:float) -> void:
 var inserted:float=sim.add(id,ingredient,grams,-999.0,0,bool(washed_props.get(ingredient,false)))
 if inserted>0 and Sim.INGREDIENTS[ingredient].kind=="solid":washed_props.erase(ingredient)
 _say("%s: %.1f г → %s"%[_name(ingredient),inserted,_name(id)] if inserted>0.0 else "Не помещается.")

func _transfer(src:String, dst:String) -> void:
 var moved:float=sim.transfer(src,dst,amount.value)
 if moved>0.0:
  _play_cue("pour")
  if holding=="ladle":_gesture(focus_id,"scoop" if dst=="ladle" else "serve")
 _say("%s → %s · %.1f мл"%[_name(src),_name(dst),moved] if moved>0.0 else "Перелить или переложить нечего.")

func _transfer_all(src:String, dst:String) -> void:
 var moved:float=sim.transfer(src,dst,sim.volume(src))
 _say("%s → %s · %.1f мл"%[_name(src),_name(dst),moved] if moved>0.0 else "Переложить нечего.")
 _actions()

func _lift_chicken() -> void:
 var parts:Array=sim.vessels.pot.parts
 for index in range(parts.size()):
  if parts[index].ingredient!="chicken":continue
  if sim.transfer_piece("pot","board",index):
   _say("Курица на доске. Теперь можно нарезать.")
   return
 _say("Курицу не удалось подцепить.")

func _toggle_flow(id:String) -> void:
 if flow_target==id:
  flow_target=""
  if not precise:tilt.value=0.0
  _say("Подача остановлена.")
 else:
  flow_target=id
  if not precise:tilt.value=.72
  flow_budget=amount.value
  flow_total=flow_budget
  flow_dose=sim.new_dose()
  _say("Постепенно наклони тару над "+_name(id)+"." if precise else "Наливаю отмеренную порцию.")
 _actions()

func _heat(slot:String,change:float) -> void:
 if not burners.has(slot):return
 var power:=clampf(float(burners[slot])+change,0.0,1.0)
 burners[slot]=power
 stage.set_appliance(slot,power,on_hob.values().has(slot))
 for id:String in on_hob:
  if on_hob[id]==slot:sim.flame(id,power)
 _say("Конфорка %s: %d%%"%["1" if slot=="burner_pan" else "2",roundi(power*100.0)])

func _wash_under_tap(id:String)->void:
 if not stream_on:
  _say("Открой кран, чтобы промыть.")
  return
 if id!=_data_id(holding) or stage.camera.global_position.distance_to(stage.position_of("faucet_lip"))>SINK_RANGE:return
 washed_props[id]=true
 if sim.vessels.has(id):
  for ingredient:String in sim.contents(id):sim.prepare(id,ingredient,"wash")
  sim.wash(id,1.0)
 _say("Промыто: "+_name(id))
 _gesture(focus_id,"wash")

func _at_sink(id:String)->bool:
 return id in ["sink","faucet"]

func _tap_water() -> void:
 stream_on=not stream_on
 if not stream_on:_stop_fill()
 stage.set_faucet(stream_on)
 _actions()

func _stop_fill() -> void:
 faucet_fill=""
 faucet_remaining=0.0

func _fill(id:String) -> void:
 if not faucet_fill.is_empty():
  _stop_fill()
  _say("Набор остановлен.")
  _actions()
  return
 if not _at_sink(focus_id) or not sim.vessels.has(id) or _data_id(holding)!=id or _body(holding)==null:return
 if stage.camera.global_position.distance_to(stage.position_of("faucet_lip"))>SINK_RANGE:
  _say("Подойди ближе к крану.");return
 if not stream_on:
  stream_on=true
  stage.set_faucet(true)
 flow_target=""
 faucet_fill=id
 faucet_remaining=amount.value
 faucet_delivered=0.0
 faucet_dose=sim.new_dose()
 _say("Посуда под струёй. Набираем %.0f мл."%faucet_remaining)
 _actions()

func _faucet_tick(delta:float) -> void:
 if book.visible:return
 var exit_point:=Vector3.INF
 if not faucet_fill.is_empty():
  var obj:=_body(holding)
  if not stream_on or obj==null or book.visible or _data_id(holding)!=faucet_fill or not _at_sink(focus_id) or stage.camera.global_position.distance_to(stage.position_of("faucet_lip"))>SINK_RANGE:
   _stop_fill()
   _actions()
  elif obj.global_position.distance_to(stage.faucet_hold(obj))<.075:
   exit_point=obj.global_position+Vector3.UP*minf(stage.half_height(obj)*.50,.065)
   var requested:=minf(WATER_RATE_ML*delta,faucet_remaining)
   if requested>.0001:
    var accepted:float=sim.fill_water(faucet_fill,requested,faucet_dose)
    faucet_remaining-=accepted
    faucet_delivered+=accepted
    var full:=accepted+.0001<requested
    if full or faucet_remaining<=.005:
     var served:=faucet_delivered
     _stop_fill()
     _say(("Посуда полная. " if full else "")+"Набрано %.0f мл."%served)
     _actions()
 if stream_on and gesture_time>0.0 and gesture_type=="wash" and not holding.is_empty():
  var cleaned:=_body(holding)
  if cleaned!=null and cleaned.global_position.distance_to(stage.faucet_hold(cleaned))<.17:
   var lip:Vector3=stage.position_of("faucet_lip")
   exit_point=Vector3(lip.x,cleaned.global_position.y+stage.half_height(cleaned)*.7,lip.z)
 if stream_on and not book.visible and faucet_fill.is_empty() and not exit_point.is_finite():
  var lip:Vector3=stage.position_of("faucet_lip")
  var receiver:=""
  var highest:=0.0
  for candidate:String in ["bowl","small_bowl","large_bowl","soup_bowl","cup","pan","pot"]:
   if candidate==holding:continue
   var obj:=_body(candidate)
   var top:float=obj.global_position.y+stage.half_height(obj)*.65
   var delta_xz:=Vector2(obj.global_position.x-lip.x,obj.global_position.z-lip.z)
   var r:Vector2=obj.get_meta("vessel_size",Vector2(.065,.065))
   if delta_xz.length()<=r.x*.83 and top<lip.y and top>highest and top>1.015:
    receiver=candidate;highest=top
  if receiver!=passive_receiver:
   passive_receiver=receiver
   passive_dose=sim.new_dose()
  if not receiver.is_empty():
   exit_point=Vector3(lip.x,highest,lip.z)
   var accepted:float=sim.fill_water(receiver,delta*WATER_RATE_ML,passive_dose)
   if accepted+0.001<delta*WATER_RATE_ML:exit_point=Vector3.INF
 stage.set_faucet(stream_on,exit_point)

func _pour_tick(delta:float) -> void:
 var obj:=_body(holding) if not holding.is_empty() else null
 var lean:=absf(obj.global_rotation.z)/1.35 if obj!=null else 0.0
 if book.visible or flow_target.is_empty() or obj==null or _data_id(focus_id)!=flow_target or absf(tilt.value)<=.22 or lean<=.22:
  stage.set_pour()
  pouring=false
  return
 var rate:=3.5 if holding in ["salt","pepper"] else 120.0
 var kind:=_data_id(holding)
 var density:=Sim.density(kind) if holding in FLUIDS else 1.0
 var requested:=minf(rate*delta*minf(lean,absf(tilt.value)),flow_budget)
 var target:Vector3=stage.position_of(flow_target)
 if not target.is_finite() or stage.camera.global_position.distance_squared_to(target)>9.0:
  stage.set_pour();pouring=false
  return
 # Deliver only after the actual source is in position. Aim directs the
 # carried container, but clearing the reticle never teleports liquid.
 var receiver:=_body(flow_target)
 var reach:float=receiver.get_meta("vessel_size",Vector2(.154,.05)).x if receiver!=null else .16
 var sideways:Vector3=obj.global_basis.x
 var source_lip:Vector3=obj.global_position+sideways*.09*signf(tilt.value)
 var drop_distance:=Vector2(source_lip.x-target.x,source_lip.z-target.z).length()
 if drop_distance>reach*.91 or source_lip.y<=target.y:
  stage.set_pour();pouring=false
  return
 var accepted:float=sim.add(flow_target,kind,requested*density,-999.0,flow_dose)/density
 flow_budget-=accepted
 if accepted>.0001:
  var target_obj:=_body(flow_target)
  var height:float=stage.half_height(target_obj)*.65 if target_obj!=null else .035
  stage.set_pour(obj,target+Vector3.UP*height,holding,minf(lean,absf(tilt.value)),signf(tilt.value))
  if not pouring:
   if audio.has("pour"):audio["pour"].global_position=target
   _play_cue("pour")
  pouring=true
 if accepted+.0001<requested or flow_budget<=.005:
  var unit:="мл" if holding in FLUIDS else "г"
  var suffix:=" · %.1f / %.1f %s"%[flow_total-flow_budget,flow_total,unit]
  var no_space:bool=sim.volume(flow_target)>=float(sim.vessels[flow_target].capacity)-.5
  var message:="Порция готова."
  if accepted+.0001<requested:message="Нет места." if no_space else "Слишком много отдельных кусочков в посуде."
  _say(message+suffix)
  flow_target=""
  if not precise:tilt.value=0.0
  _actions()
  pouring=false
  if accepted<=.0001:stage.set_pour()

func _drain_sink(id:String)->void:
 _stop_fill()
 var drained:float=sim.drain(id,amount.value)
 _say("Слито %.0f мл."%drained if drained>.01 else "Нечего сливать.")
 _actions()

func _wash(id:String) -> void:
 if not stream_on:
  _say("Сначала открой кран.")
  return
 var prop:=_body(id)
 var spout:Vector3=stage.position_of("faucet_lip")
 if prop==null or Vector2(prop.global_position.x-spout.x,prop.global_position.z-spout.z).length()>.26:
  _say("Сначала поставь посуду в раковину.")
  return
 sim.wash(id,1.0)
 _gesture(id,"scrub")
 _say("Промыта "+_name(id))

func _taste(id:String) -> void:
 if sim.mass(id)<=0.01:
  _say("На тарелке пусто.")
  return
 var result:Dictionary=sim.quality(id)
 sim.eat(id)
 _say(str(result.get("text","")))
 _actions()

func _has_inspected_object()->bool:
 # Blank gaze and ordinary empty work surfaces are not inspectable objects.
 return not focus_id.is_empty() and focus_id not in ["counter","table","floor"]

func _refresh() -> void:
 if _int_captures():return
 var info:=""
 if _vessel(focus_id):
  var key:=_data_id(focus_id)
  var row:Dictionary=sim.vessels[key]
  info="   ·   %d г / %d мл   ·   %.0f °C"%[roundi(sim.mass(key)),roundi(sim.volume(key)),float(row.get("temp",22.0))]
 if focus_id in ["scales",scale_id] and not scale_id.is_empty():info+="   ·   весы %+.1f г"%sim.scale_grams(scale_id)
 var slot:=str(on_hob.get(focus_id,_slot(focus_id) if not _vessel(focus_id) else ""))
 if not slot.is_empty():info+="   ·   огонь %d%%"%roundi(float(burners[slot])*100.0)
 if not holding.is_empty() and _pourable(holding) and _at_sink(focus_id):info+="   ·   "+("кран открыт" if stream_on else "кран закрыт")
 if focus_id=="pan" and not sim.vessels.pan.pancakes.is_empty():
  var cake:Dictionary=sim.vessels.pan.pancakes[0]
  info+="   ·   стороны %d%% / %d%%"%[clampi(roundi(cake.cook[0]*100./.64),0,100),clampi(roundi(cake.cook[1]*100./.64),0,100)]
  if float(cake.burn[0])>.12 or float(cake.burn[1])>.12:info+="   ·   ПОДГОРАЕТ"
 elif focus_id=="pot":
  if sim.vessels.pot.boiling>.12:info+="   ·   кипит"
  if sim.vessels.pot.foam>.12:info+="   ·   пена"
 if focus_id=="faucet":info="   ·   "+("Открыт" if stream_on else "Закрыт")
 var held:=""
 if not holding.is_empty():
  held="   /   В руках: "+_name(holding)
  if _at_sink(focus_id) and _vessel(holding):
   held+=" · %.0f мл"%sim.volume(_data_id(holding))
   if not faucet_fill.is_empty():held+=" (набор %.0f / %.0f)"%[faucet_delivered,faucet_delivered+faucet_remaining]
 if recover_button!=null:
  var item:=_retrieve_candidate()
  recover_button.visible=not item.is_empty() and holding.is_empty() and not book.visible
  recover_button.text="Поднять · "+_name(item)
 if not flow_target.is_empty():
  var unit:="мл" if holding in FLUIDS else "г"
  var status:="Пауза: снова наведи на " if _data_id(focus_id)!=flow_target else ("Льётся → " if pouring else "Наклони → ")
  held+="   ·   "+status+_name(flow_target)+" %.1f / %.1f %s"%[flow_total-flow_budget,flow_total,unit]
 if touch_controls:
  object_card.visible=not book.visible and _has_inspected_object()
  readout.text=(_name(focus_id) if not focus_id.is_empty() else "")+info+held
 else:readout.text=(_name(focus_id) if not focus_id.is_empty() else "Осмотр кухни")+info+held

func _gesture(target:String, action:String)->void:
 gesture_target=target;gesture_type=action
 gesture_span=.68 if action=="wash" else .42 if action in ["stir","scoop","serve"] else .29
 gesture_time=gesture_span

func _process(delta:float) -> void:
 if touch_controls and toast_seconds>0.0:
  toast_seconds=maxf(0.0,toast_seconds-delta)
  if toast_seconds==0.0 and is_instance_valid(hint):hint.hide()
 _fit_viewport()
 if inactive or closed_already:return
 age+=delta
 if _int_restore_running and Time.get_ticks_msec()>_int_restore_deadline:
  _int_restore_running=false;_int_restore_next.call_deferred()
 gesture_time=maxf(0.0,gesture_time-delta)
 if not book.visible:
  if not holding.is_empty():
   var obj:=_body(holding)
   if obj!=null and stage.camera!=null:
    var cam:Camera3D=stage.camera
    var dest:Vector3=stage.safe_hold(held_distance,obj)
    if not faucet_fill.is_empty():dest=stage.faucet_hold(obj)
    elif not flow_target.is_empty() and _data_id(focus_id)==flow_target:
     var lip:Vector3=stage.position_of(flow_target)
     if lip.is_finite() and cam.global_position.distance_squared_to(lip)<9.0:
      var yaw:=cam.global_rotation.y+held_yaw
      var sideways:=Vector3(cos(yaw),0.0,-sin(yaw))
      dest=lip-sideways*(.10*signf(tilt.value))+Vector3.UP*(stage.half_height(obj)+0.16)
    var rotation:=Vector3(0.0,cam.global_rotation.y+held_yaw,-tilt.value*1.35 if faucet_fill.is_empty() else 0.0)
    if not work_id.is_empty():
     var work_point:Vector3=stage.position_of(work_id)
     if work_point.is_finite():dest=work_point+Vector3(work_local.x,.14,work_local.y)
    if gesture_time>0.0 and str(focus_id)==gesture_target:
     var target:Vector3=stage.position_of(gesture_target)
     var phase:=1.0-gesture_time/gesture_span
     var pulse:=sin(phase*PI)
     if target.is_finite():
      var touch:=target+Vector3.UP*.13
      if gesture_type=="wash":touch=stage.faucet_hold(obj)+Vector3(sin(phase*TAU)*.05,0,0)
      elif gesture_type=="chop":touch+=Vector3.UP*absf(sin(phase*TAU))*.068
      elif gesture_type=="stir":touch+=Vector3(cos(phase*TAU)*.057,0,sin(phase*TAU)*.057)
      elif gesture_type=="scoop":touch+=Vector3(sin(phase*TAU)*.09,-pulse*.085,0)
      elif gesture_type=="serve":touch+=Vector3(0,.15,0);rotation.z+=pulse*1.14
      else:rotation.z+=pulse*.78
      dest=dest.lerp(touch,pulse)
    obj.global_position=obj.global_position.lerp(dest,1.0-exp(-delta*19.0))
    obj.global_rotation=Vector3(lerp_angle(obj.global_rotation.x,rotation.x,1.0-exp(-delta*22.0)),lerp_angle(obj.global_rotation.y,rotation.y,1.0-exp(-delta*22.0)),lerp_angle(obj.global_rotation.z,rotation.z,1.0-exp(-delta*22.0)))
   var marker:=Vector3.INF
   var anchor:=_landing(focus_id)
   if (focus_id in VESSEL_POSITIONS and not anchor.is_empty()) or (holding=="lid" and focus_id=="pot"):
    marker=stage.placement_point(anchor,current_aim,obj,stage.camera.global_rotation.y+held_yaw) if obj!=null else Vector3.INF
    if marker.is_finite():marker.y-=stage.half_height(obj)
   stage.mark_placement(marker)
   if holding=="pan" and absf(tilt.value)>0.05:sim.spread("pan",Vector2(tilt.value,0),delta)
 _pour_tick(delta)
 _faucet_tick(delta)
 if not book.visible:sim.tick(delta*8.0)
 focus_time+=delta
 if focus_time>0.15:
  _refresh()
  for id:String in on_hob.keys():
   var station:Vector3=stage.position_of(on_hob[id])
   var body:=_body(id)
   if station.is_finite() and (body==null or body.global_position.distance_squared_to(station)>0.42*0.42):
    on_hob.erase(id)
    sim.flame(id,0.0)
  for slot:String in burners:
   stage.set_appliance(slot,float(burners[slot]),on_hob.values().has(slot))
  stage.set_appliance("steam",float(sim.vessels.pot.steam))
  stage.set_appliance("smoke",maxf(float(sim.vessels.pan.smoke),float(sim.vessels.pot.smoke)))
  _update_foley()
  if stage.has_method("set_food"):
   for id:String in ["bowl","small_bowl","large_bowl","pan","pot","plate","cup","ladle","soup_bowl","board"]:
    stage.set_food(id,sim.vessels[id])
  focus_time=0.0

func _physics_process(delta:float) -> void:
 if inactive or book==null or book.visible or stage==null or closed_already:return
 if _int_captures():
  if stick.length_squared()>.08:_int_leave()
  else:return
 var direction:=stick
 if not work_id.is_empty():
  var target:Vector3=stage.position_of(work_id)
  if direction.length_squared()>.08 or target.distance_squared_to(stage.camera.global_position)>10.0:
   work_id="";work_index=-1;_actions()
 direction+=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
 stage.move_camera(direction.limit_length(1.0),look_delta,delta)
 look_delta=Vector2.ZERO
 if not hover_enabled or more_panel.visible or not work_id.is_empty():return
 var cursor_mode:=desktop_cursor_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not touch_controls
 cross.visible=not cursor_mode
 var point:=last_aim_cursor if cursor_mode else (tap_focus if tap_focus.is_finite() else size*0.5)
 if direction.length_squared()>.01:tap_focus=Vector2.INF
 if cursor_mode and panel_rect.get_rect().has_point(point):return
 # A small centre reticle allowance helps finger aiming; never select through the first physical obstacle.
 current_aim=point*Vector2(sub.size)/size
 var id:=_aim(point,not cursor_mode)
 if cursor_mode:
  if id!=cursor_candidate:
   cursor_candidate=id;cursor_age=0.0
  else:cursor_age+=delta
  if id!=focus_id and cursor_age<.145:return
 if id.is_empty() or (cursor_mode and id=="counter" and not focus_id.is_empty()):
  target_miss_time+=delta
  if target_miss_time>=(.42 if cursor_mode else .13):_choose(id)
 else:
  target_miss_time=0.0
  _choose(id)

func _aim(point:Vector2, assisted:=false) -> String:
 if sub==null or size.x<=0 or size.y<=0 or sub.size.x<2 or not Rect2(Vector2.ZERO,size).has_point(point):return ""
 return str(stage.aim(point*Vector2(sub.size)/size,assisted))

func _gui_input(event:InputEvent) -> void:
 if inactive or book.visible or closed_already:return
 if _int_gui(event):accept_event();return
 if event is InputEventMouseMotion and event.device!=-1:
  desktop_cursor_active=true
  last_aim_cursor=event.position
  if not work_id.is_empty():
   if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):_tool_swipe(event.relative)
  elif Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):look_delta+=event.relative
 elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and not touch_controls:
  if not work_id.is_empty():return
  _world_tap(event.position,true)
  accept_event()
 elif event is InputEventScreenTouch:
  desktop_cursor_active=false
  if not work_id.is_empty():
   if event.pressed and work_index<0 and event.index!=move_index:work_index=event.index
   elif not event.pressed and work_index==event.index:work_index=-1
   return
  if event.pressed and look_index<0 and event.index!=move_index:
   look_index=event.index;last_touch=event.position;moved_touch=false
  elif not event.pressed and event.index==look_index:
   look_index=-1
   if not moved_touch and not event.canceled:_world_tap(event.position,true)
   accept_event()
 elif event is InputEventScreenDrag and event.index==work_index:
  _tool_swipe(event.relative)
 elif event is InputEventScreenDrag and event.index==look_index:
  if event.position.distance_to(last_touch)>9.0:
   moved_touch=true;tap_focus=Vector2.INF
  if moved_touch:look_delta+=event.relative

func _input(event:InputEvent) -> void:
 if event is InputEventScreenTouch and not event.pressed and event.index==_int_touch:_int_cancel_after_release.call_deferred(event.index)
 if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _int_mouse:_int_cancel_mouse_after_release.call_deferred()
 # Release is global; a thumb can lift over another control after dragging.
 if event is InputEventScreenTouch and not event.pressed:
  if event.index==move_index:
   move_index=-1
   _set_stick(Vector2.ZERO)
  if event.index==look_index:_finish_world_touch.call_deferred(event.index,last_touch)
  if event.index==work_index:work_index=-1
 # Keep cursor coordinates fresh over the HUD without treating a widget as world input.
 if event is InputEventMouseMotion and event.device!=-1 and not inactive and not closed_already:
  last_aim_cursor=get_global_transform_with_canvas().affine_inverse()*event.position

func _int_cancel_after_release(index:int)->void:
 if _int_touch==index:_int_cancel_pointer()
func _int_cancel_mouse_after_release()->void:
 if _int_mouse:_int_cancel_pointer()
func _finish_world_touch(finger:int,origin:Vector2)->void:
 # A release over another HUD widget must cancel rather than interact behind it.
 if finger==look_index and origin==last_touch:look_index=-1

func _activate_primary()->void:
 if primary_action.is_valid():primary_action.call()

func _unhandled_key_input(event:InputEvent) -> void:
 if inactive or book.visible or more_panel.visible or closed_already:return
 if _int_captures():
  if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:_int_leave();get_viewport().set_input_as_handled()
  return
 if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_E:
  _activate_primary()
 elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_Q and not holding.is_empty():
  _drop("")

func _mount_foley() -> void:
 var effects:Dictionary={"faucet":"faucet","boil":"pot","sizzle":"pan","smoke":"pan",
  "chop":"board","egg_crack":"bowl","porcelain":"table","metal":"burner","pour":"scales"}
 for id:String in effects:
  var path:="res://assets/kitchen/audio/%s.ogg"%id
  if not ResourceLoader.exists(path):continue
  var stream:AudioStream=load(path)
  if stream is AudioStreamOggVorbis:stream.loop=id in ["faucet","boil","sizzle","smoke"]
  var cue:=AudioStreamPlayer3D.new()
  cue.stream=stream;cue.unit_size=2.0;cue.max_distance=7.0;cue.max_polyphony=2
  cue.bus=&"SFX" if AudioServer.get_bus_index(&"SFX")>=0 else &"Master"
  stage.add_child(cue)
  var spot:Vector3=stage.position_of(effects[id])
  if spot.is_finite():cue.global_position=spot
  audio[id]=cue
 stage.prop_impact.connect(_impact_sound)

func _material_cue(id:String) -> String:
 return "metal" if id in ["pot","pan","lid","knife","spoon","fork","ladle","whisk","teaspoon"] else "porcelain"

func _impact_sound(id:String, speed:float, spot:Vector3) -> void:
 if INGREDIENTS.has(id) or id in ["sponge","soap"]:return
 var effect:=_material_cue(id)
 if audio.has(effect):
  var player:AudioStreamPlayer3D=audio[effect]
  player.global_position=spot
 _play_cue(effect,clampf(-18.0+speed*3.0,-17.0,-6.0))

func _sound_allowed() -> bool:
 return not inactive and not closed_already and (game==null or not game.sound.muted)

func _play_cue(id:String, db:float=-8.0) -> void:
 if not audio.has(id) or not _sound_allowed():return
 var cue:AudioStreamPlayer3D=audio[id]
 cue.volume_db=db;cue.pitch_scale=randf_range(0.94,1.06);cue.play()

func _update_loop(id:String, strength:float, prop:String) -> void:
 if not audio.has(id):return
 var cue:AudioStreamPlayer3D=audio[id]
 var spot:Vector3=stage.position_of(prop)
 if spot.is_finite():cue.global_position=spot
 if strength<0.065 or not _sound_allowed():
  if cue.playing:cue.stop()
  return
 cue.volume_db=-9.0+linear_to_db(clampf(strength,0.065,1.0))
 if not cue.playing:cue.play()

func _update_foley() -> void:
 _update_loop("faucet",1.0 if stream_on else 0.0,"faucet")
 _update_loop("boil",float(sim.vessels.pot.boiling),"pot")
 _update_loop("sizzle",float(sim.vessels.pan.sizzle),"pan")
 _update_loop("smoke",float(sim.vessels.pan.smoke),"pan")

func reset_controls(reset_dose:=true) -> void:
 _set_stick(Vector2.ZERO)
 look_delta=Vector2.ZERO;look_index=-1;move_index=-1;work_id="";work_index=-1
 if reset_dose:
  flow_target=""
  _stop_fill()
 moved_touch=false;gesture_time=0.0;pouring=false
 if is_instance_valid(stage):
  stage.set_pour()
  stage.set_faucet(stream_on)
 _actions()

func set_focused(value:bool) -> void:
 inactive=not value
 if inactive and _int_captures():_int_leave()
 reset_controls()
 if inactive:
  for cue:AudioStreamPlayer3D in audio.values():cue.stop()

func cancel() -> void:
 if _int_captures():_int_leave();return
 if more_panel.visible:
  more_panel.hide();return
 if book.visible:
  _toggle_book();return
 if closed_already:return
 closed_already=true
 if is_instance_valid(intellectual):intellectual.close()
 _int_unlean()
 for cue:AudioStreamPlayer3D in audio.values():cue.stop()
 reset_controls()
 if not holding.is_empty():_drop("")
 sim.room_snapshot=_snapshot_room()
 closed.emit()

func _snapshot_room()->Dictionary:
 var placements:Dictionary={}
 for id:String in stage.props:
  var prop:=_body(id)
  if prop!=null:placements[id]={"pose":prop.global_transform,"frozen":prop.freeze}
 return {"placements":placements,"burners":burners.duplicate(),"on_hob":on_hob.duplicate(),"lid":on_pot,"scale":scale_id,
  "opened":opened.duplicate(),"doors":stage.opened.duplicate(),"washed":washed_props.duplicate(),"doses":dose_values.duplicate(),"tap":stream_on,"thrown":thrown_tools.duplicate(true),"recipe_pose":stage.anchors.recipe.global_position if is_instance_valid(stage.anchors.get("recipe")) else INT_RECIPE_HOME}

func _restore_room()->void:
 var data:Dictionary=sim.room_snapshot
 if data.is_empty():return
 var saved_recipe:Variant=data.get("recipe_pose",INT_RECIPE_HOME)
 if saved_recipe is Vector3 and (saved_recipe==INT_RECIPE_HOME or saved_recipe in INT_RECIPE_SPOTS) and is_instance_valid(stage.anchors.get("recipe")):
  stage.anchors.recipe.global_position=saved_recipe;_int_recipe_parked=saved_recipe!=INT_RECIPE_HOME
 for id:String in data.get("placements",{}):
  var obj:=_body(id)
  if obj==null:continue
  var saved:Variant=data.placements[id]
  if not saved is Dictionary or not saved.get("pose") is Transform3D:continue
  var pose:Transform3D=saved.pose
  if pose.is_finite() and pose.origin.length()<12.0:
   if bool(saved.get("frozen",false)) and obj.has_meta("legacy_stock_position") and pose.origin.distance_to(obj.get_meta("legacy_stock_position"))<.001:
    pose.origin=obj.get_meta("stock_position")
   obj.global_transform=pose
   obj.freeze=bool(saved.get("frozen",false))
 opened=data.get("opened",{}).duplicate()
 washed_props=data.get("washed",{}).duplicate()
 dose_values=data.get("doses",{}).duplicate()
 thrown_tools=data.get("thrown",{}).duplicate(true)
 scale_id=str(data.get("scale",""))
 if not scale_id.is_empty() and _body(scale_id)!=null:
  var weighed:=_body(scale_id)
  if weighed.freeze:
   var y_range:Vector2=stage._rendered_y_range(weighed)
   if is_finite(y_range.x):weighed.global_position.y=stage.support_height("scales")-y_range.x
 burners=data.get("burners",burners).duplicate()
 on_hob=data.get("on_hob",on_hob).duplicate()
 on_pot=bool(data.get("lid",false))
 stream_on=bool(data.get("tap",false))
 for id:String in burners:stage.set_appliance(id,float(burners[id]),on_hob.values().has(id))
 for id:String in on_hob:sim.flame(id,float(burners.get(on_hob[id],0.0)))
 for id:String in data.get("doors",{}):
  if data.doors[id]:stage.toggle_storage(id)

