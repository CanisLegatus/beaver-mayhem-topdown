extends Node
## A seated head rig and a small set of contextual actions, using the existing
## live booth rather than switching scenes or restarting the activities.
const Props=preload("res://scripts/jobs/guard_supply_props.gd")
const Tea=preload("res://scripts/jobs/guard_tea.gd")
const DEAD_ZONE:=8.0
const SENSITIVITY:=0.0065
const STANDING_LOOK:=0.005
# The guard's body stays rooted at the existing interior viewpoint. At the
# side extremes only the camera/head extends through the open door, past the
# outside edge of its 0.744 m leaf. No exterior locomotion is introduced.
const PEEK_YAW_LIMIT:=1.52
const PEEK_HEAD_EXTENT:=.83
const PEEK_SIDE_EXTENT:=.095
var t
var reticle:Label
var primary:Button
var secondary:Button
var back:Button
var tool:=""
var looking:=false
var peeking:=false
var peek_yaw:=0.0
var peek_pitch:=0.0
var retracting_peek:=false
var wanted:=Transform3D.IDENTITY
var history:=Transform3D.IDENTITY
var has_history:=false
var yaw:=0.0
var pitch:=0.0
var pointer:=-2
var anchor:=Vector2.ZERO
var last:=Vector2.ZERO
var moved:=false
var mouse_button:=MOUSE_BUTTON_NONE
var queued_aim:=false
var walk

func setup(table)->void:
 t=table
 primary=t._button("",Rect2(374,488,212,48),_activate)
 primary.name="GuardContext"
 secondary=t._button("",Rect2(590,488,164,48),_alternate)
 secondary.name="GuardContextSecondary"
 back=t._button("‹  Обзор",Rect2(655,2,70,48),_leave_focus)
 back.name="GuardReturnLook"
 reticle=t._label("·",Rect2(0,0,20,20),22,Color("#eee9cb"))
 reticle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 t.dogs_button.position=Vector2(502,2)
 t.dogs_button.size=Vector2(147,48)
 t.dogs_button.add_theme_font_size_override("font_size",13)
 t.salt.toggle.position=Vector2(402,2)
 t.salt.toggle.size=Vector2(94,48)
 # The built-in raw-touch callback closes over the original action, so
 # provide a distinct compact button with the same mouse/touch path.
 var stock_toggle:Button=t.salt.toggle
 stock_toggle.hide()
 t.salt.toggle=t._button("Ружьё",stock_toggle.get_rect(),_draw_virtual_prop)
 t.salt.toggle.name="GuardVirtualShotgun"
 stock_toggle.queue_free()
 t.status.position.x=293
 t.status.size.x=106
 t.status.add_theme_font_size_override("font_size",13)
 if is_instance_valid(t.supply) and is_instance_valid(t.supply.props):
  walk=preload("res://scripts/jobs/guard_walk.gd").new();add_child(walk);walk.setup(t,self)
 t.shift_countdown.size.x=111
 t.shift_countdown.add_theme_font_size_override("font_size",13)
 refresh()

func _angles(basis:Basis)->void:
 var forward:Vector3=-basis.z
 yaw=atan2(-forward.x,-forward.z)
 pitch=asin(clampf(forward.y,-1.,1.))

func _target()->void:
 wanted.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)

func look_sensitivity()->float:
 return STANDING_LOOK if is_instance_valid(walk) and walk.active else SENSITIVITY

func _on_drag(delta:Vector2)->void:
 if not looking and not peeking:_start_look()
 if peeking:
  peek_yaw=clampf(peek_yaw-delta.x*SENSITIVITY,-PEEK_YAW_LIMIT,PEEK_YAW_LIMIT)
  peek_pitch=clampf(peek_pitch-delta.y*SENSITIVITY,-.55,.46)
  var base:Transform3D=t.supply.pose()
  var lean:=smoothstep(.08,.78,absf(peek_yaw))
  # Extend forward before moving laterally. The head crosses the clear
  # aperture (not either jamb) and then bends towards the viewing direction.
  var side:=sin(peek_yaw)*PEEK_SIDE_EXTENT*smoothstep(.35,1.,lean)
  var eye:=base.origin+Vector3(side,-.075*lean,PEEK_HEAD_EXTENT*lean)
  wanted=Transform3D(Basis(Vector3.UP,peek_yaw)*base.basis*Basis(Vector3.RIGHT,peek_pitch),eye)
 else:
  var gain:=look_sensitivity()
  yaw=wrapf(yaw-delta.x*gain,-PI,PI)
  pitch=clampf(pitch-delta.y*gain,-1.30,1.10)
  _target()

func retract_peek(after:Callable)->bool:
 if retracting_peek:return true
 if not peeking or not is_instance_valid(t.supply) or t.supply.mode!="peek":return false
 var base:Transform3D=t.supply.pose()
 if t.camera.position.z<=base.origin.z+.012:return false
 retracting_peek=true
 t.view_in_motion=true
 pointer=-2
 wanted=base
 # Keep the door open and the torso fixed until the eye has retreated.
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.camera_tween=t.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
 t.camera_tween.tween_property(t.camera,"transform",base,.46)
 t.camera_tween.tween_callback(func():
  retracting_peek=false
  peek_yaw=0.;peek_pitch=0.
  t.view_in_motion=false
  after.call()
 )
 t._refresh_watch()
 return true

func _start_look()->void:
 var pose:Transform3D=t.camera.transform
 t._switch_guard_view("desk",false)
 # _switch_guard_view runs a synchronous refresh; put the real current eye
 # back before draw so the head movement starts with no discontinuity.
 t.camera.transform=pose
 t.camera.fov=56.
 looking=true;peeking=false
 wanted=pose
 wanted.origin=t.table_transform.origin
 _angles(pose.basis)
 refresh()

func reset_for_view(view:String)->void:
 if view=="supply" and is_instance_valid(t.supply) and t.supply.mode=="peek":
  peeking=true
  peek_yaw=0.;peek_pitch=0.
  wanted=t.supply.pose()
 else:peeking=false
 looking=false
 queued_aim=false

func input(e:InputEvent)->bool:
 var standing:bool=is_instance_valid(walk) and walk.active
 if standing and walk.input(e):return true
 if standing and walk.input_paused:return false
 if t._guard_asleep() or t.night.finished or t.view_in_motion or t.coffee_view or t.coffee_discard_view or t.diagnostic_view:return false
 if t.salt.aimed or t.salt.blend>0.001:return false
 if is_instance_valid(t.supply) and t.supply.open_now() and not peeking:return false
 var id:=-2
 var at:=Vector2.ZERO
 var press:=false
 var drag:=false
 var cancelled:=false
 if e is InputEventScreenTouch:
  id=e.index;at=e.position;press=e.pressed;cancelled=e.canceled
 elif e is InputEventScreenDrag:
  id=e.index;at=e.position;drag=true
 elif e is InputEventMouseButton and e.device!=InputEvent.DEVICE_ID_EMULATION and (e.button_index==MOUSE_BUTTON_LEFT or (standing and e.button_index==MOUSE_BUTTON_RIGHT)):
  if pointer==-1 and e.button_index!=mouse_button:return false
  id=-1;at=e.position;press=e.pressed
  if press:mouse_button=e.button_index
 elif e is InputEventMouseMotion and pointer==-1:
  id=-1;at=e.position;drag=true
 else:return false
 if cancelled:
  if id==pointer:pointer=-2
  return true
 if press:
  if pointer!=-2:return true
  # The same gesture must still be able to move cards on the active deal.
  if not looking and not peeking and t.is_at_table() and t._pick(at).x>=0:return false
  pointer=id;anchor=at;last=at;moved=false
  return true
 if id!=pointer:return false
 if drag:
  if standing or moved or at.distance_to(anchor)>=DEAD_ZONE:
   if not moved:last=anchor
   moved=true;_on_drag(at-last)
  last=at
 else:
  if not moved and at.distance_to(anchor)>=DEAD_ZONE:
   _on_drag(at-anchor);moved=true
  if not moved and not looking and not peeking and t.is_at_table():
   t._activate(t._pick(at))
  # Quick observation does not add a window target to the interaction ray.
  if moved and not peeking and not (is_instance_valid(walk) and walk.active):
   var diff:=at-anchor
   if diff.y< -130. and absf(diff.x)<absf(diff.y)*.24 and absf(yaw)<.45:
    _remember();t._set_view(true)
  pointer=-2
 return true

func _remember()->void:
 if looking:
  history=t.camera.transform
 else:
  history=t.table_transform
 has_history=true

func _leave_focus()->void:
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if is_instance_valid(walk) and walk.suspended:
  walk.resume();return
 var pose:Transform3D=t.camera.transform
 var lens:float=t.camera.fov
 t._switch_guard_view("desk",false)
 t.camera.transform=pose;t.camera.fov=lens
 looking=true;peeking=false
 wanted=history if has_history else t.table_transform
 wanted.origin=t.table_transform.origin
 has_history=false
 _angles(wanted.basis)
 if pose.origin.z > -2.35 and pose.origin.distance_to(wanted.origin)>1.1:
  t._guard_walk_to(wanted,56.,t._refresh_watch)
 refresh()

func _draw_virtual_prop()->void:
 if t._checkin_required():return
 if is_instance_valid(walk) and walk.active:return
 if t.view_in_motion or t._guard_asleep() or t.night.finished or t.coffee_discard_view:return
 if retract_peek(_draw_virtual_prop):return
 if t.salt.aimed or t.night.outside:
  t.salt.switch_aim();return
 _remember()
 t._set_view(true)
 queued_aim=true

func restore_from_focus()->void:
 _leave_focus()

func step(dt:float)->void:
 if is_instance_valid(walk) and walk.active:
  walk.render(dt);refresh();return
 if not t.view_in_motion and queued_aim:
  queued_aim=false
  t.salt.switch_aim()
 if (looking or peeking) and not t.view_in_motion and not t._guard_asleep():
  var amount:=1.-exp(-dt*21.)
  t.camera.transform=t.camera.transform.interpolate_with(wanted,amount)
  if looking:t.camera.fov=lerpf(t.camera.fov,56.,amount)
 refresh()

func _targets()->Dictionary:
 var result:Dictionary={
  "desk":[t.board_world(Vector3(0.,.85,0.)),.24],
  "kettle":[Tea.KETTLE+Vector3.UP*.15,.095],
  "cup":[Tea.CUP+Vector3.UP*.05,.075],
  "dog":[t.cozy.dog.global_position+Vector3(0.,.29,-.10),.25],
  "lever":[t.cozy.off_marker.global_position,.067],
  "clock":[t.alarm_face.global_position,.065],
 }
 if t.checkin_waiting():result["checkin"]=[t.CHECKIN_TARGET,.137]
 if not t.power_available:result["diagnostic"]=[t.diagnostic.global_position,.125]
 if is_instance_valid(t.supply):
  result.merge({
   "door":[Props.DOOR_FACE,.29],
   "phone":[Props.PHONE_AT+Vector3.UP*.080,.117],
   "water":[Props.JUG_AT+Vector3.UP*.225,.135],
   "tea":[Props.CAB_AT+Vector3(.038,.27,.005),.175],
   "ammo":[Props.AMMO_AT+Vector3(0,.044,.138),.16],
   "food":[Props.FOOD_AT+Vector3(.07,.063,.065),.091],
   "radio":[Props.RADIO_FACE,.095],
  })
 return result

func _pick_prop()->String:
 var eye:Vector3=t.camera.global_position
 var aim:Vector3=-t.camera.global_basis.z
 var best:=""
 var best_score:=1.0
 var targets:=_targets()
 for key:String in targets:
  var row:Array=targets[key]
  var toward:Vector3=row[0]-eye
  if is_instance_valid(walk) and walk.active:
   if key=="door":
    if not walk.near_door():continue
   else:
    if walk.outdoor or walk.horizontal(row[0],walk.body.position)>1.16 or toward.length()>1.9:continue
    if key=="desk" and not walk.can_sit():continue
  var projected:=toward.dot(aim)
  if projected<=.05:continue
  var err:=toward.cross(aim).length()/float(row[1])
  if err<best_score:
   best=key;best_score=err
 return best

func _activate()->void:
 if tool=="checkin":
  t.check_in();return
 if t.checkin_waiting() and tool=="desk" and not (is_instance_valid(walk) and walk.active):
  t._checkin_required();return
 if t.checkin_waiting() and tool not in ["door","desk","lever","clock","dog","water","tea","ammo","food","radio"]:
  t._checkin_required();return
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if is_instance_valid(walk) and walk.active:
  match tool:
   "door":walk.toggle_door();return
   "desk":walk.sit();return
   "dog":t._pet_zhuchka();return
   "phone","water","tea","ammo","food","radio","diagnostic":walk.suspend()
 _remember()
 match tool:
  "desk":t._set_view(false)
  "dog":
   if t._checkin_required():return
   t.set_dog_view(true)
   if not is_instance_valid(t.durak_panel) or not t.durak_panel.visible:t._ask_durak()
  "lever":t._lamp_action()
  "clock":t._alarm()
  "diagnostic":t._diagnostic_action()
  "kettle","cup":
   t._tea_action()
  "door":t.supply.show_mode("peek")
  "":return
  _:t.supply.show_mode(tool)

func _alternate()->void:
 if t.checkin_waiting():
  if tool=="dog":t._pet_zhuchka()
  else:t._checkin_required()
  return
 if t.view_in_motion or t._guard_asleep() or t.night.finished:return
 if is_instance_valid(walk) and walk.active and tool=="door":
  if walk.outdoor:return
  walk.suspend()
  _remember()
  if t.night.get("delivery",{}).get("phase")=="knock":t.supply.show_mode("door")
  else:t.supply.show_mode("peek")
  return
 if is_instance_valid(walk) and walk.active and tool=="tea":walk.suspend()
 match tool:
  "dog":t._pet_zhuchka()
  "cup","kettle":t._pick_drink()
  "tea":
   _remember()
   t.supply.show_mode("coffee")
  "door":
   _remember()
   t.supply.show_mode("door")

func refresh()->void:
 if not is_instance_valid(primary):return
 var active:bool=not t._guard_asleep() and not t.night.finished
 var game_cards:bool=is_instance_valid(t.durak_panel) and t.durak_panel.visible
 var supply_focus:bool=is_instance_valid(t.supply) and t.supply.open_now()
 var blocked:bool=t.coffee_view or t.coffee_discard_view or t.diagnostic_view or supply_focus or game_cards
 t.view_button.hide();t.dog_button.hide();t.lamp_button.hide();t.durak_button.hide();t.zhuchka_pet_button.hide()
 t.tea_button.hide();t.drink_button.hide();t.clock_button.hide()
 t.book_button.visible=not looking and not blocked and t.is_at_table()
 if is_instance_valid(t.hint_button):t.hint_button.hide()
 if not t.diagnostic_view:t.diagnostic_button.hide()
 t.salt.toggle.visible=active and not t.coffee_discard_view
 t.salt.toggle.disabled=t.view_in_motion
 t.dogs_button.visible=active
 var can_look:bool=active and not blocked and not t.salt.aimed and t.salt.blend<=.001 and not t.view_in_motion
 var looking_now:bool=can_look and looking
 reticle.visible=looking_now
 reticle.position=t.table_hit.position+t.table_hit.size*.5-Vector2(10,11)
 tool=_pick_prop() if looking_now else ""
 if not looking and not blocked and can_look and t.dog_view:tool="dog"
 var captions:Dictionary={
  "checkin":"Начать смену",
  "desk":"Разложить пасьянс","dog":"Продолжить партию" if t._has_live_deal() else "Играть с Жучкой",
  "cup":t.tea.caption(),"kettle":t.tea.caption(),"clock":"Посмотреть на часы",
  "lever":"Выключить лампу" if t.lamp_on else "Включить лампу",
  "diagnostic":"Осмотреть щиток","door":"Выглянуть","phone":"Заказать","water":"Проверить воду",
  "tea":"Проверить чай","food":"Проверить корм","ammo":"Проверить патроны","radio":"Осмотреть рацию"
 }
 var second:Dictionary={"dog":"Погладить","tea":"Проверить кофе","kettle":"Выбрать напиток","cup":"Выбрать напиток"}
 if is_instance_valid(t.supply) and t.night.get("delivery",{}).get("phase")=="knock":
  second["door"]="Принять заказ"
 if is_instance_valid(walk) and walk.active:
  captions["desk"]="Сесть"
  captions["dog"]="Погладить"
  captions["door"]="Закрыть дверь" if t.supply.props.walk_door_open else "Открыть дверь"
  if not walk.outdoor:second["door"]="Принять заказ" if t.night.get("delivery",{}).get("phase")=="knock" else "Выглянуть"
  else:second.erase("door")
  second.erase("dog")
 if t.checkin_waiting():
  t.salt.toggle.hide();t.dogs_button.hide()
  second.clear()
  for k:String in ["phone","diagnostic","cup","kettle"]:
   captions[k]="Начните смену!"
  if not (is_instance_valid(walk) and walk.active):
   captions["desk"]="Начните смену!";captions["dog"]="Начните смену!"
 primary.visible=captions.has(tool)
 secondary.visible=second.has(tool)
 if primary.visible:
  var caption:String=captions[tool]
  if primary.text!=caption:primary.text=caption
 if secondary.visible and secondary.text!=second[tool]:secondary.text=second[tool]
 back.visible=active and not looking and not t.view_in_motion and not supply_focus and not t.coffee_view and not t.coffee_discard_view and not t.salt.aimed
 t.dogs_button.disabled=not t._guard_dog_action_ready()
 if looking:
  for b:Button in [t.undo_button,t.stack_button,t.reset_button,t.new_button]:b.hide()
  # The standing rig owns the heading, especially outdoors. Otherwise
  # we invalidate and rebuild "СТОРОЖКА" and "ДВОР" twice per frame.
  if not (is_instance_valid(walk) and walk.active) and t.title_label.text!="СТОРОЖКА":
   t.title_label.text="СТОРОЖКА"

 if is_instance_valid(walk):walk.refresh(blocked,can_look)
