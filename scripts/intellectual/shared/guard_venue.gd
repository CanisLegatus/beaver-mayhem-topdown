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
var held_id:=""
var original:Dictionary={}
var hidden:Array[Node3D]=[]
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
var command_bar:HBoxContainer
var book_reader:Control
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
func targets()->Dictionary:
 return cabinet.targets() if is_instance_valid(cabinet) else {}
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
 if has_carry():return false
 if not Store.move(data,id,"inventory",""):return false
 held_id=id;cabinet.refresh()
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(id)
 t._set_notice("Взято: "+String(Registry.row(r.game).title),t.AQUA)
 if Registry.row(r.game).placement=="held":return open_carried()
 t._set_notice("Подойдите к рабочему столу, чтобы разложить игру.",t.AQUA)
 return true
func return_to_cabinet()->bool:
 if not has_carry():return false
 var r:=_record(held_id)
 if not Store.move(data,held_id,"guard","cabinet:"+r.game):return false
 held_id=""
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select("")
 if is_instance_valid(cabinet):cabinet.refresh()
 return true
func open_carried()->bool:
 if not has_carry() or t.checkin_waiting() or t.night.finished or t._guard_asleep() or t.guard_overlay_open() or t.salt.aimed:return false
 var r:=_record(held_id)
 var row:=Registry.row(r.game)
 var is_held:bool=row.placement=="held"
 if not is_held and not t.is_at_table():return false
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
  for mesh in t.board_space.get_children():
   if mesh is Node3D and mesh.visible:
    hidden.append(mesh);mesh.hide()
  var aim:Vector3=anchor.position
  focus_fov=51.
  var height:=maxf(.60,size.y*.60/tan(deg_to_rad(focus_fov*.5)))
  var eye:=aim+Vector3(0,height,.23)
  focus_pose=Transform3D(Basis.looking_at(aim-eye,Vector3.UP),eye)
  t.camera.fov=focus_fov;t.camera.transform=focus_pose
  t.head_look.wanted=focus_pose
 glance_pose=pos_before;glancing=false
 if r.game=="domino" and r.get("state")==null and not r.has("initial_options"):r.initial_options={"zhuchka":true}
 host=Host.new();host.setup(data,held_id,anchor,t.camera,size)
 if t.durak_wallet.size()==2:host.wallet=[t.durak_wallet[0],func(delta:int)->bool:
  if not bool(t.durak_wallet[1].call(delta)):return false
  t.Payroll.note_wallet(t.night,"cards_cash",delta)
  return true]
 host.notice.connect(func(message):t._set_notice(message,t.AQUA))
 host.ready_for_play.connect(func():if is_instance_valid(host.surface):t.cozy.mark_room(host.surface))
 host.commands_requested.connect(_commands)
 add_child(host)
 _button("К смене",Rect2(10,8,105,38),func():t.close_guard_overlay())
 _button("Учебник",Rect2(120,8,105,38),_open_book)
 _button("Убрать в шкаф",Rect2(230,8,145,38),func():
  if is_instance_valid(host) and not host.busy():
   t.close_guard_overlay();return_to_cabinet())
 _button("Новая задача",Rect2(380,8,135,38),_variants)
 command_bar=HBoxContainer.new();t.guard_overlay.add_child(command_bar)
 command_bar.position=Vector2(12,t.S.y-48);command_bar.size=Vector2(t.S.x-24,42)
 return true
func _button(label:String,rect:Rect2,callback:Callable)->Button:
 return t._guard_overlay_button(label,rect,callback)
func _commands(actions:Array)->void:
 if not is_instance_valid(command_bar):return
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions.slice(0,6):
  var b=Button.new();b.text=str(a.get("label",a.get("title",a.get("type","Действие"))));command_bar.add_child(b)
  b.pressed.connect(func():if is_instance_valid(host):host.action_requested(a))
func _variants()->void:
 if not is_instance_valid(host) or host.busy():return
 var actions:Array=host.descriptor.get("variants",[])
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for a in actions:
  var b=Button.new();b.text=str(a.get("title",a.get("label",a.id)));command_bar.add_child(b)
  b.pressed.connect(func():
   if not is_instance_valid(host):return
   if host.record.game=="domino":_domino_stakes(str(a.id))
   else:host.begin(str(a.id)))
func _domino_stakes(variant:String)->void:
 for n in command_bar.get_children():command_bar.remove_child(n);n.queue_free()
 for amount in [0,2,5,10,20]:
  var b=Button.new();b.text="Без ставки" if amount==0 else "$%d"%amount;command_bar.add_child(b)
  b.pressed.connect(func():if is_instance_valid(host):host.begin(variant,{"zhuchka":true},amount))
func _open_book()->void:
 if not is_instance_valid(host) or host.busy() or is_instance_valid(book_reader):return
 var item:=Catalog.item_for_intellectual(String(host.record.get("game","")))
 if item.is_empty():return
 var progress:Dictionary={}
 if is_instance_valid(t.card_book_board):
  t.card_book_board.intellectual_book_take(item)
  progress=t.card_book_board.book_reading()
 var script=load("res://scripts/books/portable_reader.gd")
 if script==null:return
 book_reader=script.new()
 book_reader.setup(item,Catalog.ITEMS[item].title,Catalog.pages(item),0,progress,Catalog.ITEMS[item])
 host.set_focus(false)
 book_reader.closed.connect(func(_page):
  if is_instance_valid(book_reader):book_reader.queue_free();book_reader=null
  if is_instance_valid(host):host.set_focus(not glancing))
 book_reader.progress_changed.connect(func(value):
  if is_instance_valid(t.card_book_board):t.card_book_board.book_write_reading(value))
 book_reader.exercise_requested.connect(_exercise)
 t.guard_overlay.add_child(book_reader)
 book_reader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
func _exercise(ex:Dictionary)->void:
 var game:=str(ex.get("game",""))
 if Registry.row(game).is_empty() or not ex.get("options",{}) is Dictionary:return
 var key:="exercise:"+game+":"+str(int(ex.get("seed",0)))+":"+str(ex.get("variant",""))
 var r:=Store.at(data,"guard",key)
 if r.is_empty():
  r=Store.create(data,"guard",key,game,int(ex.get("seed",0)))
  if r.is_empty():return
  r.initial_variant=str(ex.get("variant",""));r.initial_options=ex.get("options",{}).duplicate(true)
 # Practice is another persistent instance; never overwrite a real party.
 t.close_guard_overlay()
 held_id=String(r.id)
 Store.move(data,held_id,"inventory","")
 if is_instance_valid(t.card_book_board):t.card_book_board.intellectual_select(held_id)
 open_carried()
func input(e:InputEvent)->void:
 if not is_instance_valid(host) or t._guard_asleep():return
 var id:=-2;var at:=Vector2.ZERO;var press:=false;var drag:=false
 if e is InputEventScreenTouch:
  id=e.index;at=e.position;press=e.pressed
  if e.canceled:pointer=-2;return
 elif e is InputEventScreenDrag:id=e.index;at=e.position;drag=true
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION:id=-1;at=e.position;press=e.pressed
 elif e is InputEventMouseMotion and pointer==-1:id=-1;at=e.position;drag=true
 else:return
 var p:Vector2=at/t.table_hit.size*Vector2(t.viewport.size)
 if press:
  if pointer!=-2:return
  pointer=id;start=at;last=at;started=Time.get_ticks_msec()
  board_hit=not glancing and host.pointer_press(p)
 elif pointer==id and drag:
  var d:=at-last
  if board_hit:host.pointer_drag(p,d/t.table_hit.size*Vector2(t.viewport.size))
  elif anchor.get_parent()!=t.camera and (glancing or start.distance_to(at)>14.):
   if not glancing:
    glancing=true;host.set_focus(false);t.camera.transform=glance_pose;t.camera.fov=fov_before;t.head_look._angles(t.camera.basis)
   t.head_look.yaw=wrapf(t.head_look.yaw-d.x*t.head_look.look_sensitivity(),-PI,PI)
   t.head_look.pitch=clampf(t.head_look.pitch-d.y*t.head_look.look_sensitivity(),-1.30,1.10)
   glance_pose.basis=Basis(Vector3.UP,t.head_look.yaw)*Basis(Vector3.RIGHT,t.head_look.pitch)
   t.camera.transform=glance_pose;t.head_look.wanted=glance_pose
  last=at
 elif pointer==id:
  if board_hit:host.pointer_release(p,Time.get_ticks_msec()-started)
  elif glancing and -t.camera.global_basis.z.dot((anchor.global_position-t.camera.global_position).normalized())>.88:
   glancing=false;host.set_focus(true);t.camera.transform=focus_pose;t.camera.fov=focus_fov;t.head_look.wanted=focus_pose
  pointer=-2;board_hit=false
func close()->void:
 if is_instance_valid(book_reader):book_reader.queue_free();book_reader=null
 if is_instance_valid(host):host.suspend();host.queue_free()
 host=null
 if is_instance_valid(anchor):anchor.queue_free()
 anchor=null
 for n in hidden:
  if is_instance_valid(n):n.show()
 hidden.clear()
 t.camera.transform=glance_pose if glancing else pos_before;t.camera.fov=fov_before
 t.head_look.wanted=t.camera.transform;t.head_look.looking=look_before or glancing;t.head_look._angles(t.camera.basis)
 if walking_before and is_instance_valid(t.head_look.walk):t.head_look.walk.resume()
 glancing=false;pointer=-2;command_bar=null
