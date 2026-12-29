extends Control
## A small diegetic interaction shell: physical props remain in the viewport.
## Only the telephone order and item's numeric claim are conventional controls.
const Ledger=preload("res://scripts/jobs/guard_supply.gd")
const GREEN:=Color("#e2dfb6")
const PAPER:=Color("#eae2ca")
var table
var stock:Dictionary
var watch:Dictionary
var props
var mode:=""
var detail:=""
var lines:Dictionary={}
var counts:Dictionary={}
var quantity:Dictionary={}
var minus:Dictionary={}
var plus:Dictionary={}
var express:=false
var panel:Panel
var headline:Label
var status:Label
var price:Label
var speed:Button
var confirm:Button
var launcher:Button
var return_button:Button
var action:Button
var claim_button:Button
var rear:Button
var inspect_left:Button
var inspect_right:Button
var watch_courier:Button
var control_service:Button
var control_status:Label
var bag_look:=0
var quick:Dictionary={}
var last_order_phase:=""
var last_present:=false
var rear_view_culling:=true
var rear_shadow_culling:=true
var _interior_caster_modes:Dictionary={}
var _order_view_inputs:Array=[]
var feeder:=0.0
var safe_frame:=Rect2(0,0,960,540)

func setup(owner_table,store:Dictionary,state:Dictionary)->void:
 table=owner_table;stock=store;watch=state
 size=table.S
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 name="GuardSupply"
 var path:="res://scripts/jobs/guard_supply_props.gd"
 if ResourceLoader.exists(path):
  var art:Script=load(path)
  if art!=null and art.can_instantiate():
   props=art.new()
   props.setup(table.space,{"muted":func():return not is_instance_valid(table.sound) or not table.sound._available()})
   props.sync(stock)
   table.viewport.audio_listener_enable_3d=true
   for voice:AudioStreamPlayer3D in props.speakers:
    if AudioServer.get_bus_index(&"SFX")>=0:voice.bus=&"SFX"
 _controls()
 sync()
 _layout()

func _button(caption:String,where:Rect2,callback:Callable,id:String)->Button:
 var b:Button=table._button(caption,where,callback)
 b.reparent(self,false);b.name=id
 return b

func _label(words:String,where:Rect2,fontsize:int)->Label:
 var l:Label=table._label(words,where,fontsize,PAPER)
 l.reparent(self,false)
 return l

func _controls()->void:
 _order_view_inputs.clear()
 launcher=_button("Запасы",Rect2(16,54,102,46),func():show_mode("stocks"),"InspectStock")
 rear=_button("К двери",Rect2(836,54,108,46),func():show_mode("door"),"RearDoor")
 return_button=_button("К столу",Rect2(17,489,135,47),_back,"SupplyBack")
 action=_button("",Rect2(755,489,189,47),_action,"SupplyAction")
 claim_button=_button("Претензия",Rect2(557,489,189,47),func():show_mode("claim"),"SupplyClaim")
 inspect_left=_button("‹",Rect2(22,454,62,47),_rotate_bag.bind(-1),"LookBagLeft")
 inspect_right=_button("›",Rect2(877,454,62,47),_rotate_bag.bind(1),"LookBagRight")
 inspect_left.tooltip_text="Посмотреть левее"
 inspect_right.tooltip_text="Посмотреть правее"
 watch_courier=_button("Двор за сторожкой",Rect2(755,430,189,47),func():show_mode("delivery_approach"),"WatchCourierApproach")
 control_service=_button("Вызвать службу отлова",Rect2(478,381,250,47),_call_control,"RaccoonControl")
 control_service.hide()
 control_status=_label("",Rect2(478,333,278,45),15);control_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;control_status.hide()
 var near:=Vector2(17,107)
 for id:String in ["water","tea","coffee","food","ammo","battery","phone"]:
  quick[id]=_button("Телефон" if id=="phone" else Ledger.TITLES[id],Rect2(near,Vector2(132,47)),show_mode.bind(id),"Supply_"+id)
  near.y+=51
 panel=Panel.new();panel.name="TradeSlip"
 panel.position=Vector2(18,76);panel.size=Vector2(438,394)
 var box:=StyleBoxFlat.new();box.bg_color=Color("#182922ee");box.border_color=Color("#91a082")
 box.set_border_width_all(1);box.set_corner_radius_all(7)
 panel.add_theme_stylebox_override("panel",box);add_child(panel)
 headline=_label("",Rect2(14,8,409,32),21)
 headline.reparent(panel,false)
 for i:int in Ledger.UNITS.size():
  var id:String=Ledger.UNITS[i]
  var y:=45.+float(i)*38.
  var line:=_label(Ledger.TITLES[id],Rect2(13,y,236,37),16)
  line.reparent(panel,false);lines[id]=line
  var down:=_button("−",Rect2(246,y,47,37),_bump.bind(id,-1),"Minus_"+id)
  down.reparent(panel,false);minus[id]=down
  var n:=_label("0",Rect2(296,y,54,37),17)
  n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;n.reparent(panel,false);quantity[id]=n
  var up:=_button("+",Rect2(355,y,49,37),_bump.bind(id,1),"Plus_"+id)
  up.reparent(panel,false);plus[id]=up
 status=_label("",Rect2(14,279,410,40),14)
 status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.reparent(panel,false)
 speed=_button("Обычная · 90–180 с",Rect2(13,339,194,44),_toggle_speed,"DeliverySpeed")
 speed.reparent(panel,false)
 price=_label("",Rect2(14,315,409,24),17);price.reparent(panel,false)
 confirm=_button("Заказать",Rect2(215,339,208,44),_submit,"SupplySubmit")
 confirm.reparent(panel,false)

func fit(frame:Rect2)->void:
 safe_frame=frame
 if not is_instance_valid(launcher):return
 launcher.position.x=maxf(16.,frame.position.x+14.)
 rear.position.x=minf(836.,frame.end.x-124.)
 inspect_left.position.x=maxf(22.,frame.position.x+14.)
 inspect_right.position.x=minf(877.,frame.end.x-77.)
 watch_courier.position.x=minf(755.,frame.end.x-204.)

func sync()->void:
 if is_instance_valid(props):props.sync(stock)

func open_now()->bool:
 return not mode.is_empty()

func view_key()->String:
 if mode in ["desk","stocks"] or mode.is_empty():return "desk"
 if mode in ["bag","claim"]:return ["bag_left","bag","bag_right"][bag_look+1]
 return mode

func _rotate_bag(direction:int)->void:
 if mode!="bag" or watch.get("delivery",{}).get("phase")!="open" or table.view_in_motion:return
 bag_look=clampi(bag_look+direction,-1,1)
 table._switch_guard_view("supply",true)
 _layout()

func show_mode(next:String)->void:
 if next=="battery" and is_instance_valid(table.head_look):
  var walk=table.head_look.walk
  if not is_instance_valid(walk) or not (walk.active or walk.suspended) or walk.body.position.distance_squared_to(Vector3(props.BATTERY_AT.x,walk.body.position.y,props.BATTERY_AT.z))>1.16*1.16:return
 if next not in ["door","peek","water","tea","coffee","food","ammo","battery","radio","stocks"] and table._checkin_required():return
 if watch.finished or table._guard_asleep():return
 if next!="peek" and mode=="peek" and is_instance_valid(table.head_look) and table.head_look.retract_peek(show_mode.bind(next)):return
 if next=="door" and mode=="door":return
 if next=="phone":
  counts=Ledger.make_counts();express=false;detail=""
 if next=="claim":
  if watch.get("delivery",{}).get("phase")!="open":return
  counts=Ledger.make_counts();detail=""
 mode=next
 var walking_to_peek:bool=next in ["peek","delivery_approach"] and table.camera.position.z< -2.35
 if not walking_to_peek:_sync_peek()
 table._switch_guard_view("supply",true)
 # Do not pull the latch remotely from the chair. Start the door swing
 # on arrival in the rear aisle, before the peek camera is released.
 if walking_to_peek:
  get_tree().create_timer(.64).timeout.connect(func():
   if mode==next and not watch.finished and not table._guard_asleep():_sync_peek())
 if is_instance_valid(props) and next in ["water","tea","coffee","food","ammo","battery","phone"]:
  props.animate_action(next)
 _layout()

func _sync_peek()->void:
 if is_instance_valid(props):props.set_door_peek(mode in ["peek","delivery_approach"])

func _back()->void:
 if table.view_in_motion:return
 if mode=="claim":show_mode("bag")
 elif mode=="delivery_approach":show_mode("door")
 else:close()

func close(expired:=false)->void:
 if mode.is_empty():return
 if mode=="peek" and is_instance_valid(table.head_look) and table.head_look.retract_peek(close.bind(expired)):return
 var old:=mode
 mode=""
 _sync_peek()
 if is_instance_valid(props):props.animate_action("close")
 if not watch.finished and not table._guard_asleep():
  if is_instance_valid(table.head_look) and not expired:table.head_look._leave_focus()
  else:table._switch_guard_view("desk",not expired)
 _layout()

func moved_to_other_view()->void:
 if mode.is_empty():return
 if mode=="peek" and is_instance_valid(table.head_look) and table.head_look.retract_peek(moved_to_other_view):return
 mode=""
 _sync_peek()
 if is_instance_valid(props):props.animate_action("close")
 _layout()

func tap(uv:Vector2)->bool:
 if not is_instance_valid(props) or not props.has_method("hit") or table._guard_asleep():return false
 var key:String=props.hit(table.camera,uv)
 if key in ["water","tea","coffee","food","ammo","battery","phone","door"]:
  show_mode(key)
  return true
 return false

func pose()->Transform3D:
 var key:=view_key()
 if key=="desk" or not is_instance_valid(props):return table.table_transform
 return props.camera_pose(key)

func lens()->float:
 if not is_instance_valid(props) or view_key()=="desk":return 56.
 return props.camera_fov(view_key())

func lighting(powered:bool,darkness:float,local_circuit:=false)->void:
 if is_instance_valid(props):props.set_power(powered,darkness,local_circuit)

func start_refill()->void:
 show_mode("refill")
 play_prop("refill")

func play_prop(action_id:String)->void:
 if is_instance_valid(props):props.animate_action(action_id)

func _call_control()->void:
 if not is_instance_valid(table.raccoons):return
 var delay:int=table.raccoons.call_service()
 if delay>0:props.play_interaction("button",props.PHONE_AT,-8.)
 _layout()

func _toggle_speed()->void:
 express=not express;_layout()

func _bump(id:String,inc:int)->void:
 if mode not in ["phone","claim"]:return
 var cap:=Ledger.limit(stock,id) if mode=="phone" else int(watch.get("delivery",{}).get("asked",{}).get(id,0))
 counts[id]=clampi(int(counts[id])+inc,0,cap)
 detail="";_layout()

func _submit()->void:
 if table._checkin_required():return
 if watch.finished or table._guard_asleep() or table.durak_wallet.size()!=2:return
 var balance:Callable=table.durak_wallet[0]
 var change:Callable=table.durak_wallet[1]
 if mode=="phone":
  var delay:=Ledger.place(stock,watch,counts,express,balance,change)
  if delay<0:
   detail="Заказ не принят: проверь остаток, место и кошелёк."
   _layout();return
  close()
  table._set_notice("Заказ оплачен. Экспресс: 15 секунд." if express else "Заказ оплачен. Доставка: 90–180 секунд.",table.AQUA)
 elif mode=="claim":
  var ruling:=Ledger.claim(stock,watch,counts,balance,change)
  if ruling=="incomplete":
   detail="Укажи все недостающие позиции и их количество."
   _layout();return
  if ruling=="closed":return
  mode="door"
  _present_delivery()
  table._switch_guard_view("supply",true)
  table._set_notice("Поставщик восполнил заказ. Следующая покупка −20%." if ruling=="correct" else "Ложная претензия: штраф $%d. Принято фактическое количество."%Ledger.FALSE_FINE,table.GOLD)
  sync();_layout()

func _action()->void:
 if table._checkin_required():return
 if table.view_in_motion or watch.finished or table._guard_asleep():return
 if mode=="food":
  if feeder>0.0 or int(stock.food)<=0 or float(stock.satiety)>=100.0:return
  feeder=1.2
  show_mode("feed")
  play_prop("feed")
  action.disabled=true
 elif mode=="battery":
  if Ledger.replace_battery(stock):
   sync();props.play_interaction("button",props.BATTERY_AT,-10.)
   table._set_notice("Аккумулятор заменён · 100%.",table.AQUA)
   table._refresh_flashlight_button()
 elif mode in ["door","peek"]:
  if mode=="peek" and is_instance_valid(table.head_look) and table.head_look.retract_peek(_action):return
  var opened:=Ledger.open_door(watch)
  if opened or watch.get("delivery",{}).get("phase")=="open":
   mode="bag"
   _sync_peek()
   if opened:
    bag_look=0
    table.guard_door_opened()
   _present_delivery()
   table._switch_guard_view("supply",true)
  else:table._set_notice("Курьера у двери нет.",table.GOLD)
 elif mode in ["bag","claim"]:
  if Ledger.accept(stock,watch):
   mode="door"
   _present_delivery()
   table._switch_guard_view("supply",true)
   table._set_notice("Принято то, что было в сумке.",table.AQUA)
   sync()
 _layout()

func advance(physics_dt:float,asleep:bool)->void:
 if watch.finished:
  if not mode.is_empty():moved_to_other_view()
  return
 if feeder>0.:
  feeder=maxf(0.,feeder-physics_dt)
  if feeder<=0. and Ledger.feed(stock):
   sync()
   if is_instance_valid(props) and is_instance_valid(table.zhuchka_link) and is_instance_valid(props.get("feeding")):
    table.zhuchka_link.feeding(props.feeding.global_position)
   table._set_notice("Жучка поела.",table.AQUA)
 if mode=="refill" and table.tea.phase!="refill":close()
 var presence:=not asleep and mode in ["bag","claim"]
 var cues:=Ledger.step_delivery(watch,presence)
 var order:Dictionary=watch.get("delivery",{})
 var phase:=String(order.get("phase","idle"))
 for cue:String in cues:
  match cue:
   "knock":
    if not asleep:table._set_notice("Курьер у задней двери." if mode=="peek" else "Курьер стучит в заднюю дверь.",table.GOLD)
   "missed":
    if mode in ["bag","claim"]:close(true)
    if not asleep:table._set_notice("Курьер ушёл с заказом. Оплата не вернулась.",table.GOLD)
 _present_delivery()
 if phase!=last_order_phase or presence!=last_present:
  last_order_phase=phase;last_present=presence;_layout()

func _present_delivery()->void:
 if not is_instance_valid(props):return
 var order:Dictionary=watch.get("delivery",{})
 var phase:=String(order.get("phase","idle"))
 var progress:=0.0
 if phase!="idle" and phase!="transit":
  progress=clampf(inverse_lerp(float(order.phase_at),float(order.until),float(watch.seconds)),0.,1.)
 props.show_delivery(phase if phase!="transit" else "idle",order.get("packed",{}) if phase=="open" else {},progress)

func _sync_camera_visibility()->void:
 # Restore full geometry and shadow submission before a camera tween draws.
 var settled_rear:bool=not props.walk_present and not table.view_in_motion and mode in ["door","bag","claim","delivery_approach"]
 if is_instance_valid(table.yard):
  table.yard.visible=not (rear_view_culling and settled_rear)
 _sync_interior_casters(rear_shadow_culling and settled_rear)

func _sync_interior_casters(suppress:bool)->void:
 # Only enclosed booth dressing, never the booth shell, rear staging, lights
 # or visible props. Keep each mesh visible and preserve its original mode.
 if not suppress:
  if _interior_caster_modes.is_empty():return
  for mesh in _interior_caster_modes:
   if is_instance_valid(mesh):mesh.cast_shadow=_interior_caster_modes[mesh]
  _interior_caster_modes.clear()
  return
 if not _interior_caster_modes.is_empty() or not is_instance_valid(table.cozy):return
 for mesh:GeometryInstance3D in table.cozy.find_children("*","GeometryInstance3D",true,false):
  if mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:continue
  _interior_caster_modes[mesh]=mesh.cast_shadow
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _exit_tree()->void:
 _sync_interior_casters(false)

func refresh()->void:
 if not is_instance_valid(launcher):return
 _sync_camera_visibility()
 var visible_access:bool=table.is_at_table() or (table.dog_view and not (is_instance_valid(table.durak_panel) and table.durak_panel.visible))
 launcher.visible=not is_instance_valid(table.head_look) and visible_access and not watch.finished and not table._guard_asleep()
 rear.visible=not is_instance_valid(table.head_look) and visible_access and not watch.finished and not table._guard_asleep()
 if not mode.is_empty():_layout()

func _layout()->void:
 if not is_instance_valid(launcher):return
 _sync_camera_visibility()
 var usable:bool=not watch.finished and not table._guard_asleep()
 var order:Dictionary=watch.get("delivery",{})
 var active:bool=not mode.is_empty() and usable
 for k:String in quick:quick[k].visible=active and mode=="stocks"
 return_button.visible=active
 return_button.disabled=table.view_in_motion
 return_button.text="К сумке" if mode=="claim" else "К двери" if mode=="delivery_approach" else "‹ Обзор" if is_instance_valid(table.head_look) else "К столу"
 inspect_left.visible=active and mode=="bag" and bag_look>-1
 inspect_right.visible=active and mode=="bag" and bag_look<1
 watch_courier.visible=not is_instance_valid(table.head_look) and active and mode=="door" and order.get("phase") in ["transit","approach","leave"]
 action.visible=active and (mode in ["food","battery","bag","claim"] or (mode in ["door","peek"] and order.get("phase") in ["knock","open"]))
 action.text="Заменить АКБ" if mode=="battery" else "Покормить" if mode=="food" else "К сумке" if mode=="door" and order.get("phase")=="open" else "Принять заказ" if mode in ["door","peek"] else "Принять"
 if table.checkin_waiting():action.visible=false
 action.disabled=table.checkin_waiting() or table.view_in_motion or (mode=="battery" and int(stock.get("battery",0))<=0) or (mode=="food" and (stock.food<=0 or stock.satiety>=100. or feeder>0.)) or (mode in ["door","peek"] and order.get("phase") not in ["knock","open"]) or (mode in ["bag","claim"] and order.get("phase")!="open")
 claim_button.visible=active and mode=="bag" and order.get("phase")=="open"
 panel.visible=active and mode in ["phone","claim"]
 var rac=table.raccoons
 var event_live:bool=is_instance_valid(rac) and rac.active() and active and mode=="phone"
 control_service.visible=event_live;control_status.visible=event_live
 if event_live:
  var called:bool=rac.state.service_due>=0.
  control_service.disabled=called or table.view_in_motion
  control_service.text="Служба уже вызвана" if called else "P.E.S.T. · $2 / енот"
  var seconds:int=rac.service_remaining()
  control_status.text="Отлов на месте" if rac.state.phase=="service" else ("Прибытие через %d:%02d"%[seconds/60,seconds%60] if called else "Еноты на участке")
 if not panel.visible:return
 var complaint:=mode=="claim"
 var wallet:=int(table.durak_wallet[0].call()) if table.durak_wallet.size()==2 else 0
 # These are the exact inputs of the expensive row projection below. Read
 # scalar values, not the mutable order/stock dictionaries themselves. The
 # countdown above remains live and the camera/door still checks each refresh.
 var source:Dictionary=order.get("asked",{}) if complaint else stock
 var inputs:Array=[complaint,express,detail,wallet,stock.discount,stock.debt,order.is_empty(),stock.get("profile"),
  counts.get("water"),counts.get("tea"),counts.get("coffee"),counts.get("food"),counts.get("ammo"),counts.get("battery"),counts.size(),
  source.get("water" if complaint else "water_ml"),source.get("tea"),source.get("coffee"),source.get("food"),source.get("ammo"),source.get("battery")]
 if inputs==_order_view_inputs:return
 _order_view_inputs=inputs
 headline.text="Чего не хватает?" if complaint else "Телефон · заказ на смену"
 for id:String in Ledger.UNITS:
  var lim:=Ledger.limit(stock,id) if not complaint else int(order.get("asked",{}).get(id,0))
  quantity[id].text=str(counts.get(id,0))
  minus[id].disabled=int(counts.get(id,0))<=0
  plus[id].disabled=int(counts.get(id,0))>=lim or (not complaint and not order.is_empty())
  lines[id].text=Ledger.TITLES[id]+(" · заказано %d"%lim if complaint else " · $%d"%Ledger.PRICE[id])
 var quote:=Ledger.quote(stock,counts,express) if not complaint else -1
 speed.visible=not complaint
 speed.text="Экспресс · 15 с" if express else "Обычная · 90–180 с"
 price.text="Итого $%d · в кошельке $%d"%[quote,wallet] if quote>=0 else ""
 status.text=detail if not detail.is_empty() else ("Сверь содержимое сумки с заказом." if complaint else "Заказ уже в пути." if not order.is_empty() else "Доставка $%d%s%s"%[Ledger.DELIVERY_FEE," + $%d экспресс"%Ledger.EXPRESS_FEE if express else "", " · скидка 20%" if stock.discount else ""])
 confirm.text="Подать претензию" if complaint else "Заказать"
 confirm.disabled=Ledger.is_empty(counts) if complaint else not order.is_empty() or quote<0 or wallet<quote+stock.debt
