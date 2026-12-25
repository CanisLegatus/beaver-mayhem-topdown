extends Control
const Octants=preload("res://scripts/visual/octant_art.gd")
signal exited
signal service_requested
signal occupant_requested(id:String)
const Proportions=preload("res://scripts/visual/actor_proportions.gd")

const Layout=preload("res://scripts/interiors/layout.gd")
const GuardRoom=preload("res://scripts/interiors/guard_room.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const TILE=46.0
const Motion=preload("res://scripts/combat/player_motion.gd")
const WORLD_PER_UNIT=2.0
const BODY=15.0/WORLD_PER_UNIT
const LEAF_RADIUS:=1.6
const DOOR_REACH:=25.0
const SWING_SPEED:=12.0
const EXIT_RANGE=69.0
const INK=Color("#f7e8d0")
const DECOR={
 "fridge":"fridge_cream","bookcase":"bookshelf","shelf":"bookshelf","sofa":"sofa_green",
 "desk":"table","bunk":"bed","locker":"wardrobe","console":"computer","altar":"sideboard",
 "barrel":"crate","plant":"plant","crate":"crate","counter":"counter"
}
const NAMES={"bed":"Кровать","wardrobe":"Шкаф","stove":"Плита","sink":"Мойка","fridge":"Холодильник",
 "table":"Стол","chair":"Стул","sofa":"Диван","bookcase":"Книжный шкаф","counter":"Прилавок","shelf":"Стеллаж",
 "crate":"Ящик","barrel":"Бочка","workbench":"Верстак","locker":"Шкафчик","desk":"Письменный стол","plant":"Растение",
 "bunk":"Койка","console":"Терминал","altar":"Алтарь",
 "guard_desk":"Стол охраны","guard_chair":"Стул охраны","guard_lockers":"Шкафчики смены",
 "guard_kettle":"Чайник","guard_sorting_bin":"Контейнер для тары","guard_extinguisher":"Огнетушитель"}
const ROOMS={"living":"ГОСТИНАЯ","bedroom":"СПАЛЬНЯ","kitchen":"КУХНЯ","hall":"ПРИХОЖАЯ","storage":"КЛАДОВАЯ",
 "storefront":"ТОРГОВЫЙ ЗАЛ","dining":"ОБЩИЙ ЗАЛ","workshop":"МАСТЕРСКАЯ","command":"УПРАВЛЕНИЕ",
 "police_desk":"ДЕЖУРНАЯ ЧАСТЬ","armory":"ОРУЖЕЙНАЯ","jail":"КАМЕРЫ","dispatch":"ДИСПЕТЧЕРСКАЯ",
 "hospital_reception":"РЕГИСТРАТУРА","ward":"ПАЛАТА","treatment":"ПРОЦЕДУРНАЯ","pharmacy":"АПТЕКА",
 "civil_registry":"ПРИЁМНАЯ","council":"ЗАЛ ПЛАНЁРОК","records":"АРХИВ","office":"КАБИНЕТ",
 "guard_office":"БУДКА ОХРАНЫ","guard_vestibule":"ТАМБУР"}
const CUES={"hq":"Открыть терминал","shop":"Прилавок","tavern":"Стойка","workshop":"Мастерская",
 "police":"Говорить с дежурным","hospital":"Обратиться в регистратуру","civil_admin":"Управлять сектором"}
const LEGACY_SERVICE_ROOMS={"hq":"meeting","shop":"sales","tavern":"tavern","workshop":"workshop"}
const SERVICE_ACTIONS={"police":"police_desk","hospital":"hospital_reception","civil_admin":"civil_registry"}
const CIVIC_OBJECTS={
 "police_counter":"Стойка дежурного", "case_map":"Карта сектора", "arms_rack":"Стойка оружия",
 "holding_bench":"Лавка в камере", "cell_bars":"Решётка камеры", "dispatch_console":"Диспетчерский пульт",
 "reception_desk":"Регистратура", "sickbed":"Больничная койка", "med_cabinet":"Медицинский шкаф",
 "registry_desk":"Приёмная администрации", "form_stack":"Бланки", "file_cabinet":"Картотека"
}
var game
var cash_chest:=Vector2.INF
var cash_taken:=false
var service_action:=""
var portal:Dictionary
var plan:Dictionary
var avatar:=Vector2.ZERO
var facing:=Vector2.DOWN
var solids:= {}
var door_leaves:Array[Dictionary]=[]
var guard_door_opened_at:=-10000
var door_occupants:Array[Vector2]=[] # External follower positions in room coordinates.
var cached_textures:= {}
var architecture:Node2D
var ambient:GradientTexture2D
var people: Array[Dictionary]=[]
var person_slots:Dictionary={}
var injured:Dictionary={}
func assault(id:String)->void:
 if injured.get(id,0.0)>clock:return
 injured[id]=clock+9.0
 if is_instance_valid(speech):speech.hide()
 game.report_indoor_crime("attack_police" if portal.kind=="police" and id.begins_with("duty-") else "assault",id)
 layer.queue_redraw()

var layer:Node2D
var label:Label
var status:Label
var exit_button:Button
var use_button:Button
var service_button:Button
var move_pad:Panel
var thumb:Panel
var move_id:=-1
var touch_move:=Vector2.ZERO
var walk_goal:=Vector2.INF
var walk_route:=PackedVector2Array()
var motion:=Motion.new()
var camera_at:=Vector2.ZERO
var frame_scale:=1.0
var frame_origin:=Vector2.ZERO
var refresh_time:=0.0
var step_distance:=0.0
var clock:=0.0
var moving:=false
var closed_already:=false
var sprite:Texture2D
var player_frames:Array[Texture2D]=[]
var accent:=Color("#e4b575")

func setup(owner,site:Dictionary)->void:
 game=owner
 portal=site.duplicate()
 service_action=str(SERVICE_ACTIONS.get(portal.kind,""))
 plan=Layout.generate(game.world_seed,str(portal.id),str(portal.kind))
 for p:Dictionary in plan.props:
  if p.get("solid",true):
   for occupied:Vector2i in p.get("cells",[p.cell]):solids[occupied]=true
 door_leaves.clear()
 for gap:Dictionary in plan.internal_doors:
  var midpoint:=_centre(gap.cell)
  var normal:=Vector2(gap.normal)
  var side:=normal.orthogonal()*float(gap.hinge)
  var pivot:=midpoint+side*(TILE*.5-1.6)
  door_leaves.append({"mid":midpoint,"pivot":pivot,"closed":-side*(TILE-3.2),
   "normal":normal,"angle":0.0,"goal":0.0,"held":0.0})
 avatar=_centre(plan.entry+Vector2i.UP)
 if game.house_access.residential(portal) and game.house_access.cash_value(game.world_seed,str(portal.id))>0:
  cash_taken=game.house_access.claimed.has(str(portal.id))
  var best:=-1.0
  for room:Dictionary in plan.rooms:
   if room.kind not in ["storage","bedroom","living"]:continue
   var bounds:Rect2i=room.rect
   for y in range(bounds.position.y,bounds.end.y):
    for x in range(bounds.position.x,bounds.end.x):
     var cell:=Vector2i(x,y)
     if not _free(cell) or cell in plan.anchors or cell in plan.doors:continue
     var neighbors:=0
     for d:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
      if _free(cell+d):neighbors+=1
     if neighbors<2:continue
     var at:=_centre(cell)
     var score:=avatar.distance_squared_to(at)+(40000.0 if room.kind=="storage" else 0.0)
     if score>best:cash_chest=at;best=score
 camera_at=avatar
 if is_instance_valid(game.player):motion.restore(game.player.locomotion.snapshot())
 accent={"beaver":Color("#e8bf7d"),"redneck":Color("#e29565"),"spacex":Color("#6fced8"),
  "outcast":Color("#c1a06f"),"neutral":Color("#c5cfac")}.get(str(portal.get("faction","neutral")),accent)

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 architecture=Node2D.new();architecture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 add_child(architecture);architecture.draw.connect(_draw_layout)
 layer=Node2D.new();layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 add_child(layer);layer.draw.connect(_draw_actors)
 var light:=Gradient.new()
 light.offsets=PackedFloat32Array([0.0,.62,1.0])
 light.colors=PackedColorArray([Color(1.0,.77,.50,.23),Color(1.0,.76,.53,.10),Color(1.0,.76,.53,0)])
 ambient=GradientTexture2D.new();ambient.gradient=light;ambient.width=64;ambient.height=64
 ambient.fill=GradientTexture2D.FILL_RADIAL;ambient.fill_from=Vector2(.5,.5);ambient.fill_to=Vector2(.5,0)
 var bar:=Panel.new();bar.position=Vector2(20,14);bar.size=Vector2(920,51);bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
 bar.add_theme_stylebox_override("panel",_style(Color("#152021"),Color("#3a5550")));add_child(bar)
 label=_label(bar,str(portal.label),Vector2(18,3),23,INK);label.size=Vector2(552,45);label.clip_text=true
 status=_label(bar,"",Vector2(565,8),16,accent);status.size=Vector2(334,34);status.clip_text=true
 status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 if _shared_hud():
  # The field HUD already carries the room label; retain only changing
  # occupant, shop-hours and service feedback, clear of the field HUD.
  bar.position.x=306.0;bar.size.x=346.0
  label.hide();status.position.x=2.0
 exit_button=_button("Выйти на улицу",Vector2(731,474),Vector2(205,51),request_exit)
 use_button=_button("Осмотреть",Vector2(481,474),Vector2(237,51),_interact)
 use_button.hide()
 service_button=_button(CUES.get(portal.kind,""),Vector2(233,474),Vector2(235,51),_service)
 service_button.visible=CUES.has(portal.kind) and (service_action.is_empty() or at_service())
 if OS.has_feature("mobile") or "--family-touch-qa" in OS.get_cmdline_user_args():
  move_pad=Panel.new();move_pad.position=Vector2(18,411);move_pad.size=Vector2(115,115)
  move_pad.add_theme_stylebox_override("panel",_style(Color("#263531da"),accent));add_child(move_pad)
  thumb=Panel.new();thumb.size=Vector2(44,44);thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
  thumb.add_theme_stylebox_override("panel",_style(Color("#36564e"),accent));move_pad.add_child(thumb)
  move_pad.gui_input.connect(_pad)
  _set_stick(Vector2.ZERO)
 if _shared_hud():
  exit_button.hide();use_button.hide();service_button.hide()
  if is_instance_valid(move_pad):move_pad.hide()
 if game.player_look_id!=game.CLASSIC_LOOK:sprite=_asset("assets/family/sprites/%02d.png"%game.player_look_id)
 else:
  for i in 3:player_frames.append(_asset("assets/player_%d.png"%i))
 if sprite==null:sprite=_asset("assets/player_0.png")
 if is_instance_valid(game.player):motion=game.player.locomotion
 _place()
 resized.connect(_place)
 _refresh_people()

func _style(bg:Color,edge:Color)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=edge;s.set_border_width_all(1);s.set_corner_radius_all(10)
 return s

func _label(parent:Control,text:String,p:Vector2,fs:int,tint:Color)->Label:
 var l:=Label.new();l.text=text;l.position=p;l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_color_override("font_color",tint);l.add_theme_font_size_override("font_size",fs)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(l);return l

func _button(text:String,p:Vector2,s:Vector2,callback:Callable)->Button:
 var b:=Button.new();b.text=text;b.position=p;b.size=s;b.focus_mode=Control.FOCUS_NONE
 b.add_theme_font_size_override("font_size",18);b.add_theme_color_override("font_color",INK)
 b.add_theme_stylebox_override("normal",_style(Color("#243431"),Color("#57766a")))
 b.add_theme_stylebox_override("hover",_style(Color("#354e47"),accent))
 b.add_theme_stylebox_override("pressed",_style(Color("#475548"),accent))
 b.pressed.connect(callback);add_child(b);return b

func _draw()->void:
 draw_rect(Rect2(Vector2.ZERO,size),Color("#101a1a"))

func _place(dt:=0.0)->void:
 if not is_instance_valid(layer):return
 frame_scale=game.indoor_camera_scale(self,WORLD_PER_UNIT)
 camera_at=camera_at.lerp(avatar,1.0-exp(-8.0*dt)) if dt>0.0 else avatar
 var bounds:=Rect2(Vector2(-18,-14),Vector2(plan.width,plan.height)*TILE+Vector2(36,28))
 var half:=(size*.5/frame_scale).min(bounds.size*.5)
 var center:=camera_at.clamp(bounds.position+half,bounds.end-half)
 frame_origin=size*.5-center*frame_scale
 var camera_transform:=Transform2D(0.0,Vector2.ONE*frame_scale,0.0,frame_origin)
 architecture.transform=camera_transform
 layer.transform=camera_transform

func _asset(path:String)->Texture2D:
 var normalized:=path if path.begins_with("res://") else "res://"+path
 if not cached_textures.has(normalized):cached_textures[normalized]=load(normalized) if ResourceLoader.exists(normalized) else null
 return cached_textures[normalized] as Texture2D

func _centre(cell:Vector2i)->Vector2:return (Vector2(cell)+Vector2.ONE*.5)*TILE
func _cell(at:Vector2)->Vector2i:return Vector2i((at/TILE).floor())
func _floor(c:Vector2i)->String:
 if c.x<0 or c.x>=int(plan.width) or c.y<0 or c.y>=int(plan.height):return ""
 return str(plan.floors[c.y*int(plan.width)+c.x])

func _free(c:Vector2i)->bool:return not _floor(c).is_empty() and not solids.has(c)

func _clear(test:Vector2)->bool:
 for offset:Vector2 in [Vector2(-BODY,-BODY),Vector2(BODY,-BODY),Vector2(-BODY,BODY),Vector2(BODY,BODY)]:
  if not _free(_cell(test+offset)):return false
 for door:Dictionary in door_leaves:
  var pivot:Vector2=door.pivot
  if test.distance_squared_to(pivot)>pow(TILE+BODY,2):continue
  var tip:=pivot+Vector2(door.closed).rotated(float(door.angle))
  if test.distance_to(Geometry2D.get_closest_point_to_segment(test,pivot,tip))<BODY+LEAF_RADIUS:return false
 return true

func _projectile_clear(at:Vector2)->bool:
 if not _free(_cell(at)):return false
 for door:Dictionary in door_leaves:
  var pivot:Vector2=door.pivot
  if at.distance_squared_to(pivot)>pow(TILE+LEAF_RADIUS,2):continue
  var tip:=pivot+Vector2(door.closed).rotated(float(door.angle))
  if at.distance_to(Geometry2D.get_closest_point_to_segment(at,pivot,tip))<=LEAF_RADIUS:return false
 return true

func _near_door(p:Vector2)->Dictionary:
 var nearest:Dictionary={}
 var distance:=DOOR_REACH
 for door:Dictionary in door_leaves:
  if absf(float(door.goal))>.01:continue
  var pivot:Vector2=door.pivot
  var approach:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,pivot,pivot+Vector2(door.closed)))
  if approach<distance:
   distance=approach
   nearest=door
 return nearest

func _open_door(door:Dictionary,p:Vector2)->void:
 var normal:Vector2=door.normal
 var away:=normal if (p-Vector2(door.mid)).dot(normal)<=0.0 else -normal
 door.goal=signf(Vector2(door.closed).cross(away))*PI*.5
 door.held=.65
 game.sound.play_sfx("door")
 if portal.get("kind")==GuardRoom.KIND:guard_door_opened_at=Time.get_ticks_msec()

func consume_recent_guard_door()->bool:
 if Time.get_ticks_msec()-guard_door_opened_at>6000:return false
 guard_door_opened_at=-10000
 return true

func _advance_doors(dt:float,axis:Vector2)->void:
 for door:Dictionary in door_leaves:
  var pivot:Vector2=door.pivot
  var closed:Vector2=door.closed
  var normal:Vector2=door.normal
  var signed:float=(avatar-Vector2(door.mid)).dot(normal)
  var plane:=Geometry2D.get_closest_point_to_segment(avatar,pivot,pivot+closed)
  if absf(float(door.goal))<.01 and avatar.distance_to(plane)<=DOOR_REACH and axis.dot(normal)*signed<-.08:
   _open_door(door,avatar)
  var busy:=avatar.distance_to(door.mid)<TILE*1.65
  if not busy:
   for occupant:Vector2 in door_occupants:
    if occupant.distance_to(door.mid)<TILE*1.65:busy=true;break
  if busy:door.held=.65
  else:door.held=maxf(0.0,float(door.held)-dt)
  if door.held==0.0:door.goal=0.0
  var current_angle:float=door.angle
  var next_angle:=move_toward(current_angle,float(door.goal),dt*SWING_SPEED)
  # Sample the small swept arc, not just its end. Never push a doorway
  # occupant through a wall (a delayed leaf is preferable to a collision).
  var samples:=maxi(1,ceili(absf(next_angle-current_angle)/.12))
  for step in range(1,samples+1):
   var angle:=lerpf(current_angle,next_angle,float(step)/float(samples))
   var tip:=pivot+closed.rotated(angle)
   if not _leaf_clear(pivot,tip):break
   door.angle=angle

func _leaf_clear(pivot:Vector2,tip:Vector2)->bool:
 if avatar.distance_to(Geometry2D.get_closest_point_to_segment(avatar,pivot,tip))<BODY+LEAF_RADIUS:return false
 for occupant:Vector2 in door_occupants:
  if occupant.distance_to(Geometry2D.get_closest_point_to_segment(occupant,pivot,tip))<BODY+LEAF_RADIUS:return false
 return true

func _route(from:Vector2i,to:Vector2i)->PackedVector2Array:
 var path:=PackedVector2Array()
 if not _free(from) or not _free(to):return path
 var found:Dictionary={from:from}
 var queue:Array[Vector2i]=[from];var head:=0
 while head<queue.size() and not found.has(to):
  var current:=queue[head];head+=1
  for d:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
   var next:=current+d
   if _free(next) and not found.has(next):found[next]=current;queue.append(next)
 if not found.has(to):return path
 var here:=to
 while here!=from:
  path.insert(0,_centre(here));here=found[here]
 return path

# The police workflow may place the escorted player here only when there
# is clear floor and a path to the ordinary exit with operable doors.
func place_in_holding()->bool:
 if portal.get("kind")!="police":return false
 for section:Dictionary in plan.rooms:
  if section.kind!="jail":continue
  for y in range(section.rect.position.y,section.rect.end.y):
   for x in range(section.rect.position.x,section.rect.end.x):
    var cell:=Vector2i(x,y)
    var point:=_centre(cell)
    if not _clear(point) or _route(cell,plan.entry+Vector2i.UP).is_empty():continue
    avatar=point
    clear_controls()
    _place()
    return true
 return false

func _set_stick(value:Vector2)->void:
 touch_move=value
 if is_instance_valid(thumb):thumb.position=(move_pad.size-thumb.size)*.5+touch_move*32.0

func _pad(event:InputEvent)->void:
 if event is InputEventScreenTouch:
  if event.pressed and move_id<0:move_id=event.index
  elif not event.pressed and move_id==event.index:
   move_id=-1;_set_stick(Vector2.ZERO)
 if (event is InputEventScreenTouch or event is InputEventScreenDrag) and event.index==move_id:
  _set_stick(((event.position-move_pad.size*.5)/39.0).limit_length(1.0))
 move_pad.accept_event()

func clear_controls()->void:
 move_id=-1;_set_stick(Vector2.ZERO);walk_route.clear();walk_goal=Vector2.INF
 motion.velocity=Vector2.ZERO

func _gui_input(event:InputEvent)->void:
 if closed_already:return
 if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
  var target:=_cell((event.position-frame_origin)/frame_scale)
  if _free(target):walk_route=_route(_cell(avatar),target);walk_goal=_centre(target)
  accept_event()

func _physics_process(dt:float)->void:
 if closed_already:return
 var axis:=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
  float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
 if _shared_hud():axis=game.move_input()
 elif move_id>=0:axis=touch_move
 if axis.length_squared()>.02:
  walk_route.clear();walk_goal=Vector2.INF
 elif not walk_route.is_empty():
  while not walk_route.is_empty() and avatar.distance_to(walk_route[0])<4:walk_route.remove_at(0)
  if not walk_route.is_empty():axis=avatar.direction_to(walk_route[0])
 elif walk_goal.is_finite() and avatar.distance_to(walk_goal)>5:axis=avatar.direction_to(walk_goal)
 _advance_doors(dt,axis)
 var before:=avatar
 var velocity:=Vector2.ZERO
 if not game.player.dead and game.inventory.reviving<=0.0:
  if game.jigota_charge.exhausted() and motion.dodge_left>0:motion.stop_dodge()
  velocity=motion.advance(axis.limit_length(),game.player_walk_speed(),dt)+game.player.impacts.velocity
 else:motion.velocity=Vector2.ZERO
 var displacement:=velocity*dt/WORLD_PER_UNIT
 if _clear(avatar+displacement):
  avatar+=displacement
 else:
  if _clear(avatar+Vector2(displacement.x,0)):avatar.x+=displacement.x
  else:motion.velocity.x=0
  if _clear(avatar+Vector2(0,displacement.y)):avatar.y+=displacement.y
  else:motion.velocity.y=0
 var moved:=(avatar-before)*WORLD_PER_UNIT
 if is_instance_valid(game.player.kit_avatar):game.player.kit_avatar.track_motion(moved,dt)
 var travelled:=moved.length()
 moving=travelled/maxf(dt,.001)>10.0
 if travelled>.04:
  facing=before.direction_to(avatar)
  step_distance+=travelled
  if step_distance>=55.0:
   step_distance=fmod(step_distance,55.0);game.sound.indoor_step(_floor(_cell(avatar)))
 _place(dt)
 if is_instance_valid(speech) and speech.visible and (clock>=speech.get_meta("until") or person_nearby().get("resident","")!=speaking_to):speech.hide()
 refresh_time+=dt
 if refresh_time>=.35:refresh_time=0.0;_refresh_people()
 var close:=_nearest()
 var own_hud:=not _shared_hud()
 use_button.visible=own_hud and not close.is_empty()
 if not close.is_empty():use_button.text=str(close.title)
 if not own_hud:service_button.hide();exit_button.hide()
 elif not service_action.is_empty():service_button.visible=at_service()
 exit_button.disabled=not at_exit()
 clock+=dt;layer.queue_redraw()

func at_exit()->bool:return avatar.distance_to(_centre(plan.entry))<=EXIT_RANGE

func request_exit(force:=false)->void:
 if closed_already or (not force and not at_exit()):return
 closed_already=true
 clear_controls()
 exited.emit()

func _shared_hud()->bool:
 return game.has_method("uses_indoor_hud") and bool(game.uses_indoor_hud())

func _context()->Dictionary:
 var door:=_near_door(avatar)
 if not door.is_empty():return {"door":door,"title":"Открыть дверь"}
 if at_exit():return {"exit":true,"title":"Выйти на улицу"}
 if at_service() or _at_legacy_service():return {"service":true,"title":str(CUES.get(portal.kind,""))}
 return _nearest()

func field_action_text()->String:
 if closed_already:return ""
 return str(_context().get("title",""))

func interact()->void:
 var context:=_context()
 if context.has("exit"):request_exit()
 elif context.has("service"):_service()
 elif not context.is_empty():_interact()

func _at_legacy_service()->bool:
 var kind:String=LEGACY_SERVICE_ROOMS.get(portal.kind,"")
 if kind.is_empty():return false
 var now:=_cell(avatar)
 for room:Dictionary in plan.rooms:
  if room.kind==kind and Rect2i(room.rect).has_point(now) and _free(now):return true
 return false

func at_service()->bool:
 if service_action.is_empty():return false
 var now:=_cell(avatar)
 for room:Dictionary in plan.rooms:
  if room.kind==plan.service_room and Rect2i(room.rect).has_point(now) and _free(now):return true
 return false

func _service()->void:
 if service_action.is_empty() or at_service():service_requested.emit()

func show_note(message:String)->void:
 status.text=message;status.set_meta("until",clock+4.0)

func _interact()->void:
 var nearby:=_nearest()
 if nearby.is_empty():return
 if nearby.has("door"):
  _open_door(nearby.door,avatar)
 elif nearby.has("guard_desk"):
  _open_guard_desk()
 elif nearby.has("cash_chest"):
  var amount:int=game.house_access.take(game,portal)
  cash_taken=true
  architecture.queue_redraw()
  show_note("Наличные · +$%d"%amount if amount>0 else "Пустой сундук")
 elif nearby.has("resident"):
  occupant_requested.emit(str(nearby.resident))
 else:show_note(str(nearby.title))

func _near_guard_desk()->bool:
 if portal.get("kind")!=GuardRoom.KIND or not plan.has("guard_seat"):return false
 var spot:=_centre(plan.guard_seat)
 return avatar.distance_squared_to(spot)<=pow(TILE*.70,2.) and _clear(avatar) and _clear(avatar.lerp(spot,.5))

func _open_guard_desk()->void:
 if closed_already or game.mode!="building" or not _near_guard_desk():return
 var board=game.get("work_board")
 if not is_instance_valid(board) or not board.has_method("open_inside_guard"):
  show_note("Стол готов, но журнал смен пока недоступен.")
  return
 # Keep avatar/camera and the leaves exactly here. The board controls overlay
 # and returning to this same live room, just like other interior activities.
 clear_controls()
 board.open_inside_guard(portal)

func _refresh_people()->void:
 var now:Array[Dictionary]=game.building_occupants(portal)
 var anchors:Array=plan.get("anchors",[])
 var occupied:Dictionary={}
 var slots:Dictionary={}
 for row:Dictionary in now:
  if anchors.is_empty():break
  var id:=str(row.id)
  var p:=int(person_slots.get(id,posmod(id.hash(),anchors.size())))
  for _n in anchors.size():
   if not occupied.has(p):break
   p=(p+1)%anchors.size()
  if occupied.has(p):break
  slots[id]=p;occupied[p]=true
 person_slots=slots;people=now
 if clock>=float(status.get_meta("until",0.0)):
  if str(portal.kind) in ["shop","tavern","workshop"]:
   status.text=game.level.model.civilians.post_status(str(portal.id),game.strategy.state)
  elif portal.kind==GuardRoom.KIND:status.text="Смена на полигоне · подойди к столу"
  else:status.text="Внутри · %d"%people.size() if not people.is_empty() else "Никого нет"

var speaking_to:=""
var speech:Panel
var reply:Label
var turn:=0
func speak(person:Dictionary)->void:
 if not is_instance_valid(speech):
  speech=Panel.new();speech.position=Vector2(257,88);speech.size=Vector2(445,102);speech.mouse_filter=Control.MOUSE_FILTER_IGNORE
  speech.add_theme_stylebox_override("panel",_style(Color("#152021"),accent));add_child(speech)
  reply=_label(speech,"",Vector2(13,7),17,INK);reply.size=Vector2(420,92);reply.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 if speaking_to!=str(person.id):turn=0
 speaking_to=str(person.id)
 var lines:Array={
  "civil_admin":["Управление сектором у стойки. Там же задания и снабжение.","Здесь всегда кто-то есть. Забавно, что обычно это я."],
  "police":["Экипажи выезжают прямо отсюда. Проезд перед воротами не занимайте.","Розыск можно снять. А репутацию придётся заслужить."],
  "hospital":["Приём круглосуточный. И по праздникам, к сожалению.","Отдохните и проверьте, остались ли аптечки."],
  "hq":["Приказы оформляют в администрации. Здесь у нас только связь.","У нас всё спокойно. Пока радио молчит."],
 }.get(portal.kind,["Проходи, только дверь закрой. Со двора дует.","К вечеру все возвращаются. Даже сосед, который обещал съехать.","Если увидишь автобус, махни мне. Опять опаздываю."])
 reply.text=str(person.get("name","Житель"))+" · "+str(lines[turn%lines.size()])
 turn+=1
 speech.show()
 speech.set_meta("until",clock+6.0)

func _person_distance(id:String)->float:
 if not person_slots.has(id) or injured.get(id,0.0)>clock:return INF
 var at:=_centre(plan.anchors[person_slots[id]])
 var length:=avatar.distance_to(at)
 return length if length<65.0 and _clear(avatar.lerp(at,.5)) else INF

func can_talk_to(id:String)->bool:
 return not closed_already and is_finite(_person_distance(id))

func person_nearby()->Dictionary:
 var result:Dictionary={};var d:=65.0
 for row:Dictionary in people:
  var id:=str(row.id)
  var length:=_person_distance(id)
  if length>=d:continue
  d=length;result={"title":"Говорить · "+str(row.get("name","Житель")).left(14),"resident":id}
 return result

func _nearest()->Dictionary:
 var door:=_near_door(avatar)
 if not door.is_empty():return {"door":door,"title":"Открыть дверь"}
 if _near_guard_desk():return {"guard_desk":true,"title":GuardRoom.TITLE}
 if cash_chest.is_finite() and avatar.distance_squared_to(cash_chest)<=38.0*38.0 and _clear(avatar.lerp(cash_chest,.5)):
  return {"cash_chest":true,"title":"Пустой сундук" if cash_taken else "Открыть сундук"}
 var result:=person_nearby()
 if not result.is_empty():return result
 var d:=58.0
 for p:Dictionary in plan.props:
  for occupied:Vector2i in p.get("cells",[p.cell]):
   var length:=avatar.distance_to(_centre(occupied))
   if length<d:
    d=length;result={"title":CIVIC_OBJECTS.get(str(p.kind),NAMES.get(str(p.kind),"Предмет"))}
 return result

func _floor_art(kind:String)->Texture2D:
 if kind in ["concrete","brick"]:return _asset("assets/floor_stone.png" if kind=="brick" else "assets/floor_workshop.png")
 return _asset(Catalog.FLOORS.get(kind,{}).get("art","res://assets/floor_wood.png"))

func _draw_layout()->void:
 var canvas:=architecture
 var backdrop:=Rect2(Vector2(-20,-12),Vector2(plan.width,plan.height)*TILE+Vector2(40,24))
 canvas.draw_rect(backdrop.grow(11),Color("#0c1415"))
 canvas.draw_rect(backdrop,Color("#202e2c"))
 canvas.draw_rect(backdrop,Color("#394943"),false,1)
 canvas.draw_set_transform(Vector2.ZERO)
 for y:int in range(int(plan.height)):
  for x:int in range(int(plan.width)):
   var c:=Vector2i(x,y);var material:=_floor(c)
   if material.is_empty():continue
   var rect:=Rect2(Vector2(c)*TILE,Vector2.ONE*(TILE+.4))
   var tile:=_floor_art(material)
   var shade:=.90+float(posmod(x*19+y*41,11))*.012
   canvas.draw_rect(rect,Color("#745b42"))
   if tile!=null:
    canvas.draw_texture_rect(tile,rect,false,Color(shade,shade,shade))
    var wash:=Color("#99775c") if material not in ["concrete","stone","workshop","brick"] else Color("#768078")
    wash.a=.29
    canvas.draw_rect(rect,wash)
   for pair:Array in [[Vector2i.UP,Vector2(0,0),Vector2(TILE,0)],[Vector2i.DOWN,Vector2(0,TILE),Vector2(TILE,TILE)],
    [Vector2i.LEFT,Vector2(0,0),Vector2(0,TILE)],[Vector2i.RIGHT,Vector2(TILE,0),Vector2(TILE,TILE)]]:
    if _floor(c+Vector2i(pair[0])).is_empty():
     var a:=rect.position+Vector2(pair[1]);var b:=rect.position+Vector2(pair[2])
     canvas.draw_line(a,b,Color("#15201e"),8.0)
     canvas.draw_line(a,b,accent.darkened(.44),2.0)
 for room:Dictionary in plan.get("rooms",[]):
  var rect:Rect2i=room.rect
  var loc:=Vector2(rect.position+Vector2i(1,0))*TILE+Vector2(0,13)
  var glow:=minf(float(mini(rect.size.x,rect.size.y))*TILE*.72,110)
  var center:=Vector2(rect.get_center())*TILE+Vector2(TILE,TILE)*.5
  if glow>12 and _free(_cell(center)):canvas.draw_texture_rect(ambient,Rect2(center-Vector2.ONE*glow*.5,Vector2.ONE*glow),false)
  if _free(_cell(loc)):
   var text_name:=String(ROOMS.get(str(room.kind),""))
   if not text_name.is_empty():canvas.draw_string(ThemeDB.fallback_font,loc,text_name,HORIZONTAL_ALIGNMENT_LEFT,180,11,Color("#f3ddacaa"))
 var threshold:=_centre(plan.entry)
 canvas.draw_rect(Rect2(threshold-Vector2(19,12),Vector2(38,25)),accent.darkened(.48))
 canvas.draw_line(threshold+Vector2(-15,8),threshold+Vector2(15,8),accent,2.0)
 if plan.archetype==GuardRoom.KIND:GuardRoom.floor_marks(canvas,plan,TILE,ambient)
 for item:Dictionary in plan.props:
  if plan.archetype==GuardRoom.KIND and GuardRoom.furniture(canvas,item,TILE):continue
  _draw_item(canvas,item)
 if cash_chest.is_finite():
  var chest:=_asset("assets/home/tool_chest.svg")
  if chest!=null:
   _shadow(canvas,cash_chest,13.0)
   var tint:=Color("#887e72") if cash_taken else Color("#ffde97")
   canvas.draw_texture_rect(chest,Rect2(cash_chest-Vector2(18,15),Vector2(36,30)),false,tint)
 canvas.draw_set_transform(Vector2.ZERO)

func _draw_actors()->void:
 var canvas:=layer
 canvas.draw_set_transform(Vector2.ZERO)
 for door:Dictionary in door_leaves:
  var pivot:Vector2=door.pivot
  var tip:=pivot+Vector2(door.closed).rotated(float(door.angle))
  canvas.draw_line(pivot+Vector2(1.5,2),tip+Vector2(1.5,2),Color("#201810"),5.0,true)
  canvas.draw_line(pivot,tip,Color("#9c6d3b"),3.2,true)
  canvas.draw_line(pivot-Vector2(0,1.3),tip-Vector2(0,1.3),Color("#d0a878"),1.0,true)
  canvas.draw_circle(pivot,2.1,Color("#d5aa64"))
  canvas.draw_circle(pivot.lerp(tip,.18),1.4,Color("#f8cdef"))
 for row:Dictionary in people:
  var id:=str(row.id)
  if not person_slots.has(id):continue
  var at:=_centre(plan.anchors[person_slots[id]])
  var faction:=str(row.get("faction",portal.get("faction","beaver")))
  var file:String={"spacex":"civilian_spacex","redneck":"civilian_redneck","neutral":"district_hamlet/stepan","outcast":"district_outcast/resident"}.get(faction,"civilian_beaver")
  var view_direction:=Octants.HeroTurn.octant(avatar-at,posmod(id.hash(),8))
  var portrait:=Octants.texture(file,view_direction,0)
  _shadow(canvas,at,13.0)
  if portrait!=null:
   var side:=Vector2.ONE*Octants.CELL*Proportions.CIVILIAN/(WORLD_PER_UNIT*Octants.CONTENT)
   var paint:=Rect2(-side*.5,side)
   canvas.draw_set_transform(at,0.,Vector2(-1. if view_direction>4 else 1.,1.))
   if injured.get(id,0.0)>clock:
    canvas.draw_set_transform(at,PI*.48)
    canvas.draw_texture_rect(portrait,paint,false,Color("#ffaca2"))
   else:canvas.draw_texture_rect(portrait,paint,false)
   canvas.draw_set_transform(Vector2.ZERO)
 _shadow(canvas,avatar,14.0)
 var collapse:float=get_meta("death_pose",0.)
 var tint:=Color.WHITE.lerp(Color("#a78a81"),collapse)
 var kit_avatar:Node2D=game.player.kit_avatar
 if is_instance_valid(kit_avatar) and kit_avatar.paint_directional(canvas,Transform2D(collapse*1.23,avatar),WORLD_PER_UNIT,tint):
  canvas.draw_set_transform(Vector2.ZERO)
  return
 var current:=sprite
 if player_frames.size()==3 and moving:current=player_frames[1+int(clock*9)%2]
 if current!=null:
  var paint:=Proportions.painted_rect(current,Proportions.BASE/WORLD_PER_UNIT)
  var bob:=sin(clock*15)*.05 if moving else sin(clock*3)*.018
  var angle:float=(game.player.aim if game.firing() or game.player.fire_anim>0.0 else facing).angle()-PI*.5
  var at:=avatar
  if moving and player_frames.is_empty():
   at+=facing.orthogonal()*sin(clock*18)*1.5/WORLD_PER_UNIT
   angle+=sin(clock*18)*.035
  canvas.draw_set_transform(at,angle+collapse*1.23,Vector2(1.0+bob,1.0-bob))
  game.equipment.paint(canvas,paint,current,game.player.aim.angle()-angle-PI*.5,clock*(15. if moving else 3.),tint,1+int(clock*9)%2 if moving else 0,game.player_look_id==game.CLASSIC_LOOK and not game.player.outfit_texture)
 canvas.draw_set_transform(Vector2.ZERO)

func _shadow(canvas:Node2D,at:Vector2,radius:float)->void:
 canvas.draw_circle(at+Vector2(4,8),radius,Color("#0b100f58"))

func _draw_item(canvas:Node2D,item:Dictionary)->void:
 var kind:=str(item.kind)
 if CIVIC_OBJECTS.has(kind):_draw_civic_item(canvas,item,kind);return
 var cells:Array=item.get("cells",[item.cell])
 var at:=_centre(item.cell)
 var wall_axis:=Vector2i.ZERO
 if cells.size()>1:
  at=(_centre(cells[0])+_centre(cells[1]))*.5
  wall_axis=Vector2i(cells[1])-Vector2i(cells[0])
 var catalog_id:=String(DECOR.get(kind,kind))
 var src:=String(Catalog.item(catalog_id).get("art",""))
 if src.is_empty():src="res://assets/"+kind+".png"
 var picture:=_asset(src)
 _shadow(canvas,at,15.0)
 var max_minor:=38.0 if kind not in ["chair","plant","crate","barrel"] else 30.0
 var max_major:=78.0 if cells.size()>1 else 40.0
 if picture!=null:
  var tex:=picture.get_size()
  var portrait:=tex.y>=tex.x
  var cap:=Vector2(max_minor,max_major) if portrait else Vector2(max_major,max_minor)
  var dim:=tex*minf(cap.x/tex.x,cap.y/tex.y)
  var turn:=0.0
  if cells.size()>1 and (wall_axis.x!=0)==portrait:turn=PI*.5
  canvas.draw_set_transform(at,turn)
  canvas.draw_texture_rect(picture,Rect2(-dim*.5,dim),false)
  canvas.draw_set_transform(Vector2.ZERO)
 else:
  var by_axis:=Vector2(max_minor,max_major) if wall_axis.x==0 else Vector2(max_major,max_minor)
  var box:=Rect2(at-by_axis*.5,by_axis)
  canvas.draw_rect(box,Color("#513a28"))
  canvas.draw_rect(box.grow(-3),Color("#a27d4f"))
  canvas.draw_line(box.position+Vector2(5,12),box.position+Vector2(box.size.x-5,12),accent.darkened(.32),2.0)

func _draw_civic_item(canvas:Node2D,item:Dictionary,kind:String)->void:
 var cells:Array=item.get("cells",[item.cell])
 var at:=_centre(item.cell)
 var long_axis:=Vector2.RIGHT
 var length:=34.0
 if cells.size()>1:
  long_axis=_centre(cells[0]).direction_to(_centre(cells[1]))
  at=(_centre(cells[0])+_centre(cells[1]))*.5
  length=75.0
 var box:=Rect2(-length*.5,-16.0,length,32.0)
 _shadow(canvas,at,15.)
 canvas.draw_set_transform(at,long_axis.angle())
 var ink:=Color("#89a3a1")
 var trim:=Color("#c1b893")
 canvas.draw_rect(box.grow(1.),Color("#273331"))
 canvas.draw_rect(box.grow(-1.5),Color("#58615b"))
 match kind:
  "sickbed":
   canvas.draw_rect(box.grow(-3.),Color("#b8c5b7"))
   canvas.draw_rect(Rect2(box.position+Vector2(length-19,4),Vector2(13,24)),Color("#f1e8cc"))
   canvas.draw_rect(Rect2(box.position+Vector2(4,4),Vector2(length-25,24)),Color("#688e8c"))
   canvas.draw_line(box.position+Vector2(9,8),box.position+Vector2(length-23,8),Color("#8eaaa0"),2.)
  "arms_rack","cell_bars":
   for i in 5:
    var x:=box.position.x+5.+i*(length-10.)/4.
    canvas.draw_line(Vector2(x,-12),Vector2(x,12),Color("#a8a99a"),2.6)
   canvas.draw_line(Vector2(box.position.x+1,7),Vector2(box.end.x-1,7),Color("#544534"),3.)
  "police_counter","registry_desk","reception_desk","dispatch_console":
   canvas.draw_rect(box.grow(-3.),Color("#886646") if kind=="registry_desk" else Color("#76867b"))
   canvas.draw_rect(Rect2(box.position+Vector2(7,5),Vector2(14,12)),Color("#263840"))
   canvas.draw_rect(Rect2(box.position+Vector2(9,7),Vector2(10,8)),ink)
   canvas.draw_rect(Rect2(box.end-Vector2(18,19),Vector2(12,11)),trim)
   canvas.draw_line(Vector2(box.position.x+3,11),Vector2(box.end.x-3,11),Color("#415555"),2.)
  "med_cabinet":
   canvas.draw_rect(box.grow(-3.),trim)
   canvas.draw_rect(Rect2(-8,-2,16,4),Color("#509079"))
   canvas.draw_rect(Rect2(-2,-8,4,16),Color("#509079"))
  "form_stack","case_map":
   canvas.draw_rect(box.grow(-3.),Color("#d0bd9b"))
   for i in 5:canvas.draw_line(Vector2(-11,9-4*i),Vector2(10,9-4*i),ink.darkened(.36),1.0)
  _:
   canvas.draw_rect(box.grow(-3.),Color("#92734e"))
   canvas.draw_line(Vector2(box.position.x+5,-6),Vector2(box.end.x-6,-6),trim,1.8)
   canvas.draw_line(Vector2(box.position.x+5,7),Vector2(box.end.x-6,7),trim,1.8)
 canvas.draw_set_transform(Vector2.ZERO)
