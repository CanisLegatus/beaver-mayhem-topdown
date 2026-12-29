extends Node
## Thin adapter over the actual guard-booth viewport, walking rig and inventory.
## No secondary room, no global pause or clock reset.
const Store=preload("res://scripts/intellectual/shared/store.gd")
const Registry=preload("res://scripts/intellectual/shared/registry.gd")
const Host=preload("res://scripts/intellectual/shared/host.gd")
const Catalog=preload("res://scripts/books/catalog.gd")
var t
var data:Dictionary
var cabinet:Node3D
var host:Node
var anchor:Node3D
var parked_host:Node
var parked_anchor:Node3D
var held_id:=""
var pending_practice_id:=""
var _target_cache:Dictionary={}
var _targets_dirty:=true
var hidden:Array[Node3D]=[]
var _board_hidden:=false
var _board_was_visible:=true
var pos_before:Transform3D
var fov_before:=56.
var walking_before:=false
var look_before:=false
var focus_pose:Transform3D
var glance_pose:Transform3D
var focus_fov:=56.
var pointer:=-2
var last:=Vector2.ZERO
var start:=Vector2.ZERO
var started:=0
var board_hit:=false
var glancing:=false
var _glance_departed:=false
var _glance_started:=false
var _glance_yaw:=0.
var _glance_pitch:=0.
var command_bar:HBoxContainer
var _command_scroll:ScrollContainer
var _hint_button:Button
var _solution_button:Button
var _step_button:Button
var _auto_button:Button
var book_reader:Node3D
var book_anchor:Node3D
var book_only:=false
var book_gesture_origin:="outside"
var book_controls:Array[Control]=[]
func setup(table,store:Dictionary)->void:
 t=table;data=store
 Store.ensure_collection(data,"guard")
 if is_instance_valid(t.card_book_board):
  var selected:String=t.card_book_board.intellectual_selected()
  if data.instances.has(selected) and data.instances[selected].location=="inventory":held_id=selected
 var resource="res://scripts/intellectual/shared/cabinet.gd"
 if ResourceLoader.exists(resource):
  cabinet=load(resource).new()
  t.space.add_child(cabinet)
  cabinet.position=Vector3(2.60,.82,-3.75)
  cabinet.rotation.y=-PI*.5
  cabinet.setup(data,"guard")
  t.cozy.mark_room(cabinet)
 var on_desk:=Store.at(data,"guard","workbench")
 if not on_desk.is_empty():
  if has_carry() and held_id!=String(on_desk.id):pending_practice_id=held_id
  held_id=String(on_desk.id)
  _restore_parked.call_deferred()
func _restore_parked()->void:
 var r:=Store.at(data,"guard","workbench")
 if r.is_empty() or is_instance_valid(parked_host) or is_instance_valid(host):return
 var row:=Registry.row(r.game)
 var size:=Vector2(float(row.extent[0]),float(row.extent[1]))
 size*=minf(1.,minf(1.8/size.x,.78/size.y))
 parked_anchor=Node3D.new();parked_anchor.name="ParkedIntellectualBoard";t.space.add_child(parked_anchor);parked_anchor.position=Vector3(0,.808,-3.865)
 _hide_old_cards()
 parked_host=Host.new();parked_host.setup(data,String(r.id),parked_anchor,t.camera,size)
 parked_host.set_focus(false);add_child(parked_host)
 var saved_host:=parked_host
 saved_host.ready_for_play.connect(func():
  if is_instance_valid(saved_host) and is_instance_valid(saved_host.surface):
   t.cozy.mark_room(saved_host.surface)
   if host==saved_host:_reframe_table.call_deferred())
func _hide_old_cards()->void:
 if _board_hidden:return
 _board_was_visible=t.board_space.visible;_board_hidden=true
 t.board_space.hide()
func _restore_old_cards()->void:
 if not _board_hidden:return
 t.board_space.visible=_board_was_visible;_board_hidden=false
func _clear_parked()->void:
 if is_instance_valid(parked_host):parked_host.suspend();parked_host.queue_free()
 if is_instance_valid(parked_anchor):parked_anchor.queue_free()
 parked_host=null;parked_anchor=null
 _restore_old_cards()
func targets()->Dictionary:
 if not is_instance_valid(cabinet):return {}
 if not _targets_dirty:return _target_cache
 _target_cache={}
 var source:Dictionary=cabinet.targets()
 for key:String in source:
  if not cabinet.instance_for(key).is_empty() or can_return_at(key):_target_cache[key]=source[key]
 _targets_dirty=false
 return _target_cache
func can_return_at(key:String)->bool:
 if not has_carry() or not is_instance_valid(cabinet):return false
 return key=="int_slot_"+String(_record(held_id).game) and cabinet.instance_for(key).is_empty()
func _record(id:String)->Dictionary:return data.get("instances",{}).get(id,{})
func title_for(key:String)->String:
 if not is_instance_valid(cabinet):return ""
 var r:=_record(cabinet.instance_for(key))
 return String(Registry.row(String(r.get("game",""))).get("title",""))
func has_carry()->bool:return not held_id.is_empty() and not _record(held_id).is_empty()
func select_slot(key:String)->bool:
 if not is_instance_valid(cabinet):return false
 var id:String=cabinet.instance_for(key)
 var r:=_record(id)
 if r.is_empty():return false
 if has_carry() and _record(held_id).get("location","")!="inventory":return false
 if not Store.move(data,id,"inventory",""):return false
 held_id=id;cabinet.refresh();_targets_dirty=true
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(id)
 t._set_notice("Взято: "+String(Registry.row(r.game).title),t.AQUA)
 if Registry.row(r.game).placement=="held":return open_carried()
 t._set_notice("Подойдите к рабочему столу, чтобы разложить игру.",t.AQUA)
 return true
func return_to_cabinet()->bool:
 if not has_carry():return false
 var r:=_record(held_id)
 if not Store.move(data,held_id,"guard","cabinet:"+r.game):
  if not Store.move(data,held_id,"inventory",""):return false
 _clear_parked()
 held_id="";_targets_dirty=true
 if not pending_practice_id.is_empty() and _record(pending_practice_id).get("location","")=="inventory":held_id=pending_practice_id
 pending_practice_id=""
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(held_id)
 if is_instance_valid(cabinet):cabinet.refresh()
 return true
func open_carried()->bool:
 if not has_carry() or t.checkin_waiting() or t.night.finished or t._guard_asleep() or t.guard_overlay_open() or t.salt.aimed or t.view_in_motion:return false
 var r:=_record(held_id)
 var row:=Registry.row(r.game)
 var is_held:bool=row.placement=="held"
 if not is_held:
  if not t.is_at_table():return false
  if r.location!="guard" or r.anchor!="workbench":
   if not Store.move(data,held_id,"guard","workbench"):return false
 pos_before=t.camera.transform;fov_before=t.camera.fov;look_before=t.head_look.looking
 walking_before=is_instance_valid(t.head_look.walk) and t.head_look.walk.active
 if walking_before:t.head_look.walk.suspend()
 t.head_look.looking=false;t.head_look.peeking=false
 t._make_guard_overlay("intellectual",Rect2(Vector2.ZERO,t.S),t.GOLD)
 t.guard_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 t.guard_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 anchor=Node3D.new();anchor.name="IntellectualPhysicalAnchor"
 var size:=Vector2(float(row.extent[0]),float(row.extent[1]))
 if is_held:
  t.camera.add_child(anchor);anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.38))
  focus_pose=pos_before;focus_fov=fov_before
 else:
  t.space.add_child(anchor);anchor.position=Vector3(0,.808,-3.865)
  var scale_factor:=minf(1.,minf(1.8/size.x,.78/size.y));size*=scale_factor
  _hide_old_cards()
  var aim:Vector3=anchor.position
  focus_fov=51.
  var height:=maxf(.60,size.y*.60/tan(deg_to_rad(focus_fov*.5)))
  var eye:=aim+Vector3(0,height,.23)
  focus_pose=Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
  _camera_focus(focus_pose,focus_fov)
 glance_pose=pos_before;glancing=false;_glance_departed=false
 if r.game=="domino" and r.get("state")==null and not r.has("initial_options"):r.initial_options={"zhuchka":true}
 if is_instance_valid(parked_host) and parked_host.instance_id==held_id:
  anchor.queue_free();anchor=parked_anchor;host=parked_host;parked_host=null;parked_anchor=null;host.set_focus(true)
 else:
  host=Host.new();host.setup(data,held_id,anchor,t.camera,size)
 if t.durak_wallet.size()==2:host.wallet=[t.durak_wallet[0],func(delta:int)->bool:
  if not bool(t.durak_wallet[1].call(delta)):return false
  t.Payroll.note_wallet(t.night,"cards_cash",delta)
  return true]
 if not host.has_meta("guard_controls_connected"):
  host.set_meta("guard_controls_connected",true)
  host.notice.connect(func(message):t._set_notice(message,t.AQUA))
  host.ready_for_play.connect(func():
   if is_instance_valid(host) and is_instance_valid(host.surface):
    t.cozy.mark_room(host.surface);_reframe_table.call_deferred())
  host.commands_requested.connect(_commands)
  host.hint_ready.connect(func(_r):_update_solver_controls())
  host.solution_ready.connect(func(_r):_update_solver_controls())
  host.changed.connect(func(_id):_update_solver_controls())
 if not host.is_inside_tree():add_child(host)
 elif host._ready_session:host._settle()
 if is_instance_valid(host.surface):_reframe_table.call_deferred()
 _button("К смене",Rect2(10,8,105,38),func():t.close_guard_overlay())
 _button("Учебник",Rect2(120,8,105,38),_open_book)
 _button("Забрать",Rect2(230,8,145,38),take_current)
 _button("Новая задача",Rect2(380,8,135,38),_variants)
 _hint_button=_button("Подсказка",Rect2(520,8,115,38),func():if is_instance_valid(host):host.request_hint())
 _solution_button=_button("Решение",Rect2(640,8,115,38),func():if is_instance_valid(host):host.request_solution())
 _step_button=_button("Ход",Rect2(760,8,92,38),func():
  if is_instance_valid(host):
   if host.has_solution():host.next_solution_step()
   else:host.apply_hint())
 _auto_button=_button("Авто",Rect2(855,8,95,38),func():
  if is_instance_valid(host):host.toggle_solution_playback();_update_solver_controls())
 _update_solver_controls()
 _command_scroll=ScrollContainer.new();t.guard_overlay.add_child(_command_scroll)
 _command_scroll.position=Vector2(12,t.S.y-52);_command_scroll.size=Vector2(t.S.x-24,48)
 _command_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;_command_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 command_bar=HBoxContainer.new();_command_scroll.add_child(command_bar);command_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 if is_instance_valid(host):_commands(host.last_commands)
 return true
func take_current()->void:
 if not is_instance_valid(host) or host.busy() or not has_carry():return
 var id:=held_id
 t.close_guard_overlay()
 if not Store.move(data,id,"inventory",""):return
 _clear_parked()
 _targets_dirty=true
 if not pending_practice_id.is_empty() and _record(pending_practice_id).get("location","")=="inventory":
  held_id=pending_practice_id;pending_practice_id=""
 else:held_id=id
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(held_id)
 t._set_notice("Предмет в сумке. Его можно отнести в шкаф.",t.AQUA)
func _reframe_table()->void:
 if not is_instance_valid(host) or not is_instance_valid(host.surface) or not is_instance_valid(anchor) or anchor.get_parent()!=t.space or glancing:return
 var boxes:Array[AABB]=[]
 for node in host.surface.find_children("*","VisualInstance3D",true,false):
  if node is VisualInstance3D and node.is_visible_in_tree() and node.has_method("get_aabb"):
   var raw:AABB=node.get_aabb()
   if raw.size.length_squared()>.000001:boxes.append(node.global_transform*raw)
 if boxes.is_empty():return
 var bound:=boxes[0]
 for box:AABB in boxes:bound=bound.merge(box)
 var center:=bound.get_center()
 var direction:=Vector3(0,1,.28).normalized()
 var basis:=Basis.looking_at(-direction,Vector3.UP)
 var tan_half:=tan(deg_to_rad(focus_fov*.5))
 var aspect:=float(t.viewport.size.x)/maxf(1.,t.viewport.size.y)
 var distance:=.25
 for i in 8:
  var p:=basis.inverse()*(bound.get_endpoint(i)-center)
  distance=maxf(distance,p.z+maxf(absf(p.x)/(aspect*tan_half*.94),absf(p.y)/(tan_half*.82))+.035)
 focus_pose=Transform3D(basis,center+direction*distance)
 _camera_focus(focus_pose,focus_fov)
func _camera_focus(pose:Transform3D,lens:float)->void:
 if t.camera_tween:t.camera_tween.kill()
 t.view_in_motion=true
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",pose,.27)
 t.camera_tween.parallel().tween_property(t.camera,"fov",lens,.27)
 t.camera_tween.tween_callback(func():
  t.view_in_motion=false;t.head_look.wanted=pose;t.head_look._angles(t.camera.basis))
func _update_solver_controls()->void:
 if not is_instance_valid(host) or not is_instance_valid(_hint_button) or is_instance_valid(book_reader):return
 var provider_ok:bool=host.provider!=null and (int(host.record.get("escrow",0))==0 or bool(host.record.get("settled",true)))
 _hint_button.visible=provider_ok and host.provider.has_method("suggest")
 _solution_button.visible=provider_ok and host.provider.has_method("solution") and host.record.get("game","") not in ["mastermind","sprouts"]
 _step_button.visible=host.has_solution() or host.has_hint()
 _auto_button.visible=host.has_solution();_auto_button.text="Пауза" if host._solution_auto else "Авто"
func _button(label:String,rect:Rect2,callback:Callable)->Button:
 return t._guard_overlay_button(label,rect,callback)
func _commands(actions:Array)->void:
 if not is_instance_valid(command_bar):return
 if is_instance_valid(_command_scroll):_command_scroll.visible=not actions.is_empty()
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions:
  var b=Button.new();b.text=str(a.get("label",a.get("title",a.get("type","Действие"))));command_bar.add_child(b)
  b.pressed.connect(func():if is_instance_valid(host):host.action_requested(a))
func _variants()->void:
 if not is_instance_valid(host) or host.busy():return
 var actions:Array=host.descriptor.get("variants",[])
 if is_instance_valid(_command_scroll):_command_scroll.visible=not actions.is_empty()
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions:
  var b=Button.new();b.text=str(a.get("title",a.get("label",a.id)));command_bar.add_child(b)
  b.pressed.connect(func():
   if not is_instance_valid(host):return
   if host.record.game=="domino":_domino_players(str(a.id))
   elif host.record.game in ["shogi","dai_shogi","xiangqi"]:_strategy_difficulty(str(a.id))
   else:host.begin(str(a.id)))
func _clear_commands()->void:
 if not is_instance_valid(command_bar):return
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
func _choice(label:String,callback:Callable)->void:
 if is_instance_valid(_command_scroll):_command_scroll.show()
 var b:=Button.new();b.text=label;command_bar.add_child(b);b.pressed.connect(callback)
func _strategy_difficulty(variant:String)->void:
 _clear_commands()
 for level in [1,2,3,4]:
  _choice(["Новичок","Любитель","Сильный","Эксперт"][level-1],func():
   if is_instance_valid(host):host.begin(variant,{"difficulty":level}))
func _domino_players(variant:String)->void:
 _clear_commands()
 var counts:=[2,4] if variant in ["kozel","sea_kozel","osel"] else [2,3,4]
 for count in counts:
  _choice("%d игрока"%count,func():_domino_difficulty(variant,count))
func _domino_difficulty(variant:String,players:int)->void:
 _clear_commands()
 for difficulty in [1,2,3]:
  _choice(["Новичок","Обычный","Сильный"][difficulty-1],func():_domino_stakes(variant,players,difficulty))
func _domino_stakes(variant:String,players:int,difficulty:int)->void:
 _clear_commands()
 for amount in [0,2,5,10,20]:
  _choice("Без ставки" if amount==0 else "$%d"%amount,func():
   if is_instance_valid(host):host.begin(variant,{"zhuchka":true,"players":players,"difficulty":difficulty},amount))
func _open_book()->void:
 if not is_instance_valid(host) or host.busy() or is_instance_valid(book_reader):return
 if not _reader(String(host.record.get("game","")),false):t._set_notice("Учебник пока недоступен.",t.GOLD)
func open_slot_book(key:String)->bool:
 if not is_instance_valid(cabinet) or t.guard_overlay_open() or t._guard_asleep():return false
 var r:=_record(cabinet.instance_for(key))
 if r.is_empty():return false
 t._make_guard_overlay("intellectual_book",Rect2(Vector2.ZERO,t.S),t.GOLD)
 t.guard_overlay.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
 t.guard_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var ok:=_reader(String(r.game),true)
 if not ok and t.guard_overlay_open():t.close_guard_overlay()
 return ok
func _reader(game:String,standalone:bool)->bool:
 var item:=Catalog.item_for_intellectual(game)
 if item.is_empty():return false
 var progress:Dictionary={}
 if is_instance_valid(t.card_book_board):
  t.card_book_board.intellectual_book_take(item)
  progress=t.card_book_board.book_reading()
 var script=load("res://scripts/cards/spatial/book_3d.gd")
 if script==null:return false
 book_only=standalone
 book_anchor=Node3D.new();book_anchor.name="GuardIntellectualBookAnchor";t.camera.add_child(book_anchor)
 book_anchor.transform=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,0,-.70))
 book_reader=script.new();book_anchor.add_child(book_reader)
 if not book_reader.setup(Catalog.rich_id(item),progress,t.camera,Vector2(.58,.42)):
  _dismiss_book();return false
 if is_instance_valid(host):host.set_focus(false)
 if is_instance_valid(anchor) and anchor.get_parent()==t.camera:anchor.hide()
 book_reader.changed.connect(_save_book)
 book_reader.exercise_requested.connect(_exercise)
 book_reader.begin_inspection();t.cozy.mark_room(book_reader)
 book_controls.clear()
 for n in t.guard_overlay.get_children():
  if n is Control and n.visible:book_controls.append(n);n.hide()
 _save_book()
 return true
func _save_book()->void:
 if is_instance_valid(book_reader) and is_instance_valid(t.card_book_board):
  t.card_book_board.book_write_reading(book_reader.reading)
  t.card_book_board.intellectual_book_mark(Catalog.item_for_intellectual(String(book_reader.book_id)),int(book_reader.legacy_page()))
func _dismiss_book()->void:
 _save_book()
 if is_instance_valid(book_anchor):book_anchor.queue_free()
 book_anchor=null;book_reader=null;pointer=-2;book_gesture_origin="outside"
 if is_instance_valid(anchor):anchor.show()
 for n in book_controls:
  if is_instance_valid(n):n.show()
 book_controls.clear()
 _update_solver_controls()
 if book_only:
  book_only=false;t.close_guard_overlay()
 elif is_instance_valid(host):host.set_focus(not glancing)
func _process(_dt:float)->void:
 if not is_instance_valid(book_reader) or not is_instance_valid(book_anchor):return
 var pts:PackedVector3Array=book_reader.visual_fit_points()
 var aspect:=float(t.viewport.size.x)/maxf(1.,t.viewport.size.y)
 var tan_half:=tan(deg_to_rad(t.camera.fov*.5));var need:=.20
 for point in pts:
  var p:Vector3=t.camera.to_local(point)
  need=maxf(need,p.z-book_anchor.position.z+maxf(absf(p.x)/(aspect*tan_half*.94),absf(p.y)/(tan_half*.92)))
 book_anchor.position.z=-maxf(need,.25)
func _exercise(ex:Dictionary)->void:
 var game:=str(ex.get("game",""))
 if Registry.row(game).is_empty() or not ex.get("options",{}) is Dictionary:return
 var key:="exercise:"+game+":"+str(int(ex.get("seed",0)))+":"+str(ex.get("variant",""))+":"+str(hash(ex.get("options",{})))
 var r:Dictionary={}
 for candidate:Dictionary in data.instances.values():
  if candidate.get("exercise_key","")==key:r=candidate;break
 if r.is_empty():
  r=Store.create(data,"guard",key,game,int(ex.get("seed",0)))
  if r.is_empty():return
  r.exercise_key=key;r.initial_variant=str(ex.get("variant",""));r.initial_options=ex.get("options",{}).duplicate(true)
  Store.move(data,String(r.id),"inventory","")
 elif r.location!="inventory":
  t._set_notice("Это упражнение уже размещено на игровой поверхности.",t.AQUA);return
 var exercise_id:=String(r.id)
 # A printed laboratory opens a separate fixed-seed instance, not a reset
 # of the live game or an unexplained teleport from another location.
 t.close_guard_overlay()
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(exercise_id)
 if has_carry() and held_id!=exercise_id:
  pending_practice_id=exercise_id
  t._set_notice("Упражнение в сумке. Сначала уберите текущую игру.",t.AQUA);return
 held_id=exercise_id;_targets_dirty=true
 if not open_carried():t._set_notice("Упражнение выбрано. Освободите стол и начните смену.",t.AQUA)
func input(e:InputEvent)->void:
 if (not is_instance_valid(host) and not is_instance_valid(book_reader)) or t._guard_asleep() or t.view_in_motion:return
 var id:=-2;var at:=Vector2.ZERO;var press:=false;var drag:=false
 if e is InputEventScreenTouch:
  id=e.index;at=e.position;press=e.pressed
  if e.canceled:pointer=-2;return
 elif e is InputEventScreenDrag:id=e.index;at=e.position;drag=true
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:id=-1;at=e.position;press=e.pressed
 elif e is InputEventMouseMotion and pointer==-1:id=-1;at=e.position;drag=true
 else:return
 var p:Vector2=at/t.table_hit.size*Vector2(t.viewport.size)
 if is_instance_valid(book_reader):
  if book_reader.is_transitioning():return
  if press:
   if pointer!=-2:return
   pointer=id;start=at;last=at;started=Time.get_ticks_msec();book_gesture_origin=book_reader.book_hit(p)
  elif pointer==id and drag:
   if book_gesture_origin=="body" and book_reader.is_inspecting():book_reader.inspect_drag(at-last)
   last=at
  elif pointer==id:
   var delta:=at-start
   if book_reader.is_inspecting():book_reader.inspect_release()
   if book_gesture_origin in ["lower_edge","outside"] and delta.y>45. and delta.y>absf(delta.x)*1.25:
    if book_reader.is_inspecting():_dismiss_book()
    else:book_reader.close_to_inspection()
   elif book_gesture_origin!="outside" and not book_reader.is_inspecting() and absf(delta.x)>40. and absf(delta.x)>absf(delta.y):book_reader.swipe_book(delta)
   elif book_gesture_origin!="outside" and delta.length()<12.:book_reader.choose_screen(p)
   pointer=-2
  return
 if press:
  if pointer!=-2:return
  pointer=id;start=at;last=at;started=Time.get_ticks_msec();_glance_started=glancing
  var table_focus:bool=is_instance_valid(anchor) and anchor.get_parent()!=t.camera
  var glance_edge:bool=table_focus and (at.x<24. or at.x>float(t.table_hit.size.x)-24. or at.y>float(t.table_hit.size.y)-18.)
  board_hit=not glancing and not glance_edge and host.pointer_press(p)
 elif pointer==id and drag:
  var d:=at-last
  if board_hit:host.pointer_drag(p,d/t.table_hit.size*Vector2(t.viewport.size))
  elif anchor.get_parent()!=t.camera and (glancing or start.distance_to(at)>14.):
   if not glancing:
    glancing=true;_glance_departed=false;host.set_focus(false);t.camera.transform=glance_pose;t.camera.fov=fov_before;t.head_look._angles(t.camera.basis)
    _glance_yaw=t.head_look.yaw;_glance_pitch=t.head_look.pitch
   t.head_look.yaw=wrapf(t.head_look.yaw-d.x*t.head_look.look_sensitivity(),-PI,PI)
   t.head_look.pitch=clampf(t.head_look.pitch-d.y*t.head_look.look_sensitivity(),-1.30,1.10)
   glance_pose.basis=Basis(Vector3.UP,t.head_look.yaw)*Basis(Vector3.RIGHT,t.head_look.pitch)
   t.camera.transform=glance_pose;t.head_look.wanted=glance_pose
   if _gaze_delta()>deg_to_rad(20.):_glance_departed=true
  last=at
 elif pointer==id:
  if board_hit:host.pointer_release(p,Time.get_ticks_msec()-started)
  elif glancing and (_glance_departed or _glance_started) and _gaze_delta()<deg_to_rad(14.):
   glancing=false;_glance_departed=false;host.set_focus(true);_camera_focus(focus_pose,focus_fov)
  pointer=-2;board_hit=false
func _gaze_delta()->float:
 return maxf(absf(wrapf(float(t.head_look.yaw)-_glance_yaw,-PI,PI)),absf(float(t.head_look.pitch)-_glance_pitch))
func close()->void:
 if is_instance_valid(book_reader) and book_reader.is_inspecting():book_reader.inspect_release()
 pointer=-2;book_gesture_origin="outside"
 _save_book()
 if is_instance_valid(book_anchor):book_anchor.queue_free()
 book_anchor=null;book_reader=null;book_controls.clear()
 if book_only:book_only=false;return
 if not is_instance_valid(host):return
 if t.camera_tween:t.camera_tween.kill()
 t.view_in_motion=false
 if is_instance_valid(host) and is_instance_valid(anchor) and anchor.get_parent()==t.space:
  host.set_focus(false)
  parked_host=host;parked_anchor=anchor
 else:
  if is_instance_valid(host):host.suspend();host.queue_free()
  if is_instance_valid(anchor):anchor.queue_free()
  _restore_old_cards()
 host=null;anchor=null
 t.camera.transform=glance_pose if glancing else pos_before;t.camera.fov=fov_before
 t.head_look.wanted=t.camera.transform;t.head_look.looking=look_before or glancing;t.head_look._angles(t.camera.basis)
 if walking_before and is_instance_valid(t.head_look.walk):t.head_look.walk.resume()
 glancing=false;pointer=-2;command_bar=null;_command_scroll=null
