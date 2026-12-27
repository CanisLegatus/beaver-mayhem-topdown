extends Control
signal exited
signal computer_opened
signal save_requested
signal jigota_requested
signal chess_requested
signal go_requested
signal twenty_one_requested
signal billiards_requested
signal kitchen_requested
signal book_requested(from_shelf:bool)
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const Layout=preload("res://scripts/home/state.gd")
const Motion=preload("res://scripts/combat/player_motion.gd")
const CutawayRoom=preload("res://scripts/home/cutaway_room.gd")
const SIZE=31
# Stable editor coordinates; use world-scale motion, body and camera in play.
const Proportions=preload("res://scripts/visual/actor_proportions.gd")
const WORLD_PER_UNIT=2.0
const FLOOR_DEFAULTS:=["pine","wood","walnut","white_oak","stone","workshop"]
const BODY_RADIUS=15.0/WORLD_PER_UNIT
const WALL_WIDTH=6.0
const EXTERIOR_WIDTH=9.0
const LEAF_RADIUS=1.6
const DOOR_REACH=25.0
const SWING_SPEED=12.0
const ORIGIN=Vector2(134,58)
const TAN=Color("#f5d399")
const TEAL=Color("#6dd5bd")
const DARK=Color("#17171a")
const Residences=preload("res://scripts/home/residence_atlas.gd")
var residence_theme:Dictionary={}
var game
var state
var avatar:=Vector2.ZERO
var direction:=Vector2.DOWN
var editing:=false
var suspended:=false
const CELLAR_HATCH=Vector2i(6,11)
var _cellar_hatch_key:=0
var _cellar_hatch_cell:=CELLAR_HATCH
func cellar_hatch_cell()->Vector2i:
 var key:=hash(state.placed)
 if key!=_cellar_hatch_key:
  _cellar_hatch_key=key
  var accessible:=Layout.accessible(state.placed)
  _cellar_hatch_cell=CELLAR_HATCH
  if not accessible.has(_cellar_hatch_cell):
   var best:=INF
   for pos:Vector2i in accessible:
    if Layout.room_index(pos)!=4:continue
    if pos.distance_squared_to(CELLAR_HATCH)<best:best=pos.distance_squared_to(CELLAR_HATCH);_cellar_hatch_cell=pos
 return _cellar_hatch_cell
var cellar:Control
var previous_hud_visible:=false
func _near_cellar()->bool:
 return not suspended and not editing and avatar.distance_to(cell_center(cellar_hatch_cell()))<36.
func _open_cellar()->void:
 if not _near_cellar() or is_instance_valid(cellar):return
 var prototype:GDScript=load("res://scripts/basement/sump.gd")
 if prototype==null:return
 previous_hud_visible=game.view.hud.visible
 set_suspended(true)
 game.view.hud.hide()
 cellar=prototype.new();cellar.setup(game.sound.muted,game.world_seed,false,game)
 var active=cellar
 active.descent_started.connect(func():
  active.run_seed=state.reserve_basement_run(game.world_seed)
 )
 cellar.rewarded.connect(_basement_reward)
 add_child(cellar);cellar.closed.connect(_close_cellar)
func _basement_reward():
 if not state.basement_claimed:
  state.basement_claimed=true;game.money+=250;game.update_hud()
func _close_cellar()->void:
 if not is_instance_valid(cellar):return
 var old:=cellar;cellar=null
 old.hide();old.queue_free()
 game.view.hud.visible=previous_hud_visible
 set_suspended(false);_note("Снова дома.")

var hover:=Vector2i(-1,-1)
var selection:=""
var floor_selection:=""
var moving:=-1
var rotation_turn:=0
var cursor:=Vector2.ZERO
var walking_to:=Vector2.INF
var touch_id:=-1
var touch_start:=Vector2.ZERO
var touch_motion:=Vector2.ZERO
var assets:Dictionary={}
var player_sprite:Texture2D
var ambient:GradientTexture2D
var architecture:Node2D
var combat_layer:Node2D
var cutaway:TextureRect
var plan_cells:Array[Vector2i]=[]
var catalog_button:Button
var editor_button:Button
var furnish_button:Button
var interaction_button:Button
var picker:OptionButton
var rotate_button:Button
var stash_button:Button
var save_button:Button
var jigota_button:Button
var go_button:Button
var go_item:Dictionary={}
var go_seats:Array[Vector2i]=[]
var chess_button:Button
var chess_item:Dictionary={}
var chess_seats:Array[Vector2i]=[]
var twenty_one_button:Button
var twenty_one_item:Dictionary={}
var twenty_one_seats:Array[Vector2i]=[]
var billiards_button:Button
var billiards_item:Dictionary={}
var billiards_seats:Array[Vector2i]=[]
var kitchen_button:Button
var kitchen_surfaces:Array[Dictionary]=[]
var kitchen_seats:Array[Vector2i]=[]
var book_button:Button
var shelf_items:Array[Dictionary]=[]
var shelf_seats:Array[Vector2i]=[]
var return_aura:=0.0
var return_won:=false
var jigota_eject:=Vector2.ZERO
var jigota_eject_left:=0.0
var jigota_stagger:=0.0
var jigota_impact_left:=0.0
var jigota_impact_at:=Vector2.ZERO
var jigota_impact_dir:=Vector2.LEFT
var jigota_debris:Array[Vector2]=[]
var preview_key:Array=[]
var preview_valid:=false
var status:Label
var status_time:=0.0
var t:=0.0
var motion:=Motion.new()
var last_clear:=Vector2.ZERO
var camera_at:=Vector2.ZERO
var room_view:=Transform2D.IDENTITY
var walls:Array[Rect2]=[]
var obstacles:Array[Rect2]=[]
var doors:Array[Dictionary]=[]
var door_button:Button
var classic_frames:Array[Texture2D]=[]
var actual_speed:=0.0
var footstep_distance:=0.0


func setup(owner,house_state)->void:
 game=owner
 state=house_state
 residence_theme=Residences.property(str(game.get("residence_id")))
 avatar=cell_center(Layout.ENTRY)
 last_clear=avatar
 camera_at=avatar
 if is_instance_valid(game.player):motion.restore(game.player.locomotion.snapshot())

func _ready()->void:
 if is_instance_valid(game.player):motion=game.player.locomotion
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 var backdrop:=ColorRect.new()
 backdrop.color=Color("#151c1a");backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);backdrop.show_behind_parent=true
 add_child(backdrop)
 var grad:=Gradient.new()
 grad.offsets=PackedFloat32Array([0.0,0.60,1.0])
 grad.colors=PackedColorArray([Color(1.0,0.72,0.40,0.23),Color(1.0,0.62,0.32,0.09),Color(1.0,0.35,0.08,0.0)])
 ambient=GradientTexture2D.new();ambient.gradient=grad
 ambient.width=128;ambient.height=128
 ambient.fill=GradientTexture2D.FILL_RADIAL
 ambient.fill_from=Vector2(.5,.46);ambient.fill_to=Vector2(.5,0)
 architecture=Node2D.new()
 architecture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 architecture.show_behind_parent=true
 add_child(architecture)
 architecture.draw.connect(_draw_architecture.bind(architecture))
 cutaway=CutawayRoom.new()
 add_child(cutaway)
 cutaway.setup(self,game.low_quality)
 combat_layer=Node2D.new()
 add_child(combat_layer)
 for y in range(13):
  for x in range(21):
   var c:=Vector2i(x,y)
   if Layout.is_walkable(c):plan_cells.append(c)
 _build_solids()
 if game.player_look_id==game.CLASSIC_LOOK:
  for i in range(3):classic_frames.append(_texture("res://assets/player_%d.png"%i))
  player_sprite=classic_frames[0]
 else:player_sprite=_texture("res://assets/family/sprites/%02d.png"%game.player_look_id)
 if not player_sprite:player_sprite=_texture("res://assets/player_0.png")
 _place_view(0.0)
 catalog_button=_button("Мебель",Vector2(18,473),Vector2(125,44),_request_computer)
 interaction_button=_button("Выйти",Vector2(826,473),Vector2(116,43),_request_exit)
 editor_button=_button("Готово",Vector2(826,473),Vector2(116,43),leave_editor)
 rotate_button=_button("Повернуть",Vector2(620,473),Vector2(115,44),_rotate_item)
 stash_button=_button("Убрать",Vector2(740,473),Vector2(81,44),_stash_item)
 picker=OptionButton.new()
 add_child(picker)
 picker.position=Vector2(152,473);picker.size=Vector2(295,44)
 MenuStyle.action(picker)
 picker.get_popup().add_theme_constant_override("v_separation",24)
 picker.item_selected.connect(_picked)
 furnish_button=_button("Обустроить",Vector2(658,16),Vector2(140,44),enter_editor)
 save_button=_button("Сохранить",Vector2(808,16),Vector2(134,44),func():save_requested.emit())
 door_button=_button("Открыть дверь",Vector2(659,473),Vector2(161,43),_use_door)
 chess_button=_button("Сесть за шахматы",Vector2(636,473),Vector2(184,43),_request_chess)
 chess_button.hide()
 go_button=_button("Сесть за го",Vector2(636,473),Vector2(184,43),_request_go)
 go_button.hide()
 twenty_one_button=_button("Сесть за «21»",Vector2(636,473),Vector2(184,43),_request_twenty_one)
 twenty_one_button.hide()
 billiards_button=_button("Играть в бильярд",Vector2(636,473),Vector2(184,43),_request_billiards)
 billiards_button.hide()
 kitchen_button=_button("Готовить",Vector2(470,473),Vector2(160,43),_request_kitchen)
 kitchen_button.focus_mode=Control.FOCUS_NONE
 kitchen_button.hide()
 book_button=_button("Взять книгу",Vector2(151,473),Vector2(160,44),_request_book)
 book_button.focus_mode=Control.FOCUS_NONE
 book_button.hide()
 jigota_button=_button("Войти в Джиготную",Vector2(636,473),Vector2(184,43),_request_jigota)
 status=Label.new()
 add_child(status)
 status.position=Vector2(152,518);status.size=Vector2(650,20)
 status.add_theme_color_override("font_color",TAN)
 status.mouse_filter=Control.MOUSE_FILTER_IGNORE
 _buttons()

func _button(caption:String,p:Vector2,s:Vector2,call:Callable)->Button:
 var b:=Button.new()
 b.text=caption;b.position=p;b.size=Vector2(s.x,maxf(s.y,44.))
 MenuStyle.action(b)
 b.pressed.connect(call);add_child(b);return b

func restore_standing(standing:Vector2,facing:Vector2)->void:
 clear_controls()
 if standing.is_finite() and _can_step(standing):avatar=standing
 if facing.is_finite() and not facing.is_zero_approx():direction=facing.normalized()
 last_clear=avatar;camera_at=avatar
 _place_view(0.)
 _buttons()
 queue_redraw()

func clear_controls()->void:
 walking_to=Vector2.INF;touch_id=-1;touch_motion=Vector2.ZERO
 motion.velocity=Vector2.ZERO;actual_speed=0.0

func set_suspended(value:bool)->void:
 suspended=value
 if value:_clear_room_flight()
 if is_instance_valid(cutaway):cutaway.sync(self,ORIGIN,SIZE)
 clear_controls()
 mouse_filter=Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
 for child in get_children():
  if child is BaseButton:child.disabled=value
 _buttons()

func _clear_room_flight()->void:
 if is_instance_valid(game.indoor_encounter):game.indoor_encounter.discard_flight()
 game.controls.reset()

func suspend_input(value:bool)->void:
 set_suspended(value)

func show_status(message:String)->void:
 _note(message)

func cell_center(cell:Vector2i)->Vector2:
 return ORIGIN+Vector2(cell)*SIZE+Vector2.ONE*SIZE*.5

func _cell(p:Vector2)->Vector2i:
 return Vector2i(((p-ORIGIN)/SIZE).floor())

func _texture(path:String)->Texture2D:
 if path.is_empty():return null
 if not assets.has(path):assets[path]=load(path) as Texture2D if ResourceLoader.exists(path) else null
 return assets[path]

func _foot(id:String,rot:int)->Vector2i:
 var row:Dictionary=Catalog.ITEMS.get(id,{})
 var s:Vector2i=row.get("size",Vector2i.ONE)
 return Vector2i(s.y,s.x) if rot%2 else s

func _foot_at(item:Dictionary)->Rect2i:
 return Rect2i(item.cell,_foot(item.id,item.get("rot",0)))

func _occupied(cell:Vector2i,ignore:int=-1)->int:
 for i in state.placed.size():
  if i!=ignore and _foot_at(state.placed[i]).has_point(cell):return i
 return -1

func _build_solids()->void:
 for c in plan_cells:
  for d:Vector2i in Layout.SIDES:
   var n:Vector2i=c+d
   if Layout.connects(c,n):continue
   var outside:=not Layout.is_walkable(n)
   if not outside and d in [Vector2i.LEFT,Vector2i.UP]:continue
   var line:=_edge(c,d)
   var half:=(EXTERIOR_WIDTH if outside else WALL_WIDTH)*.5
   var p:=Vector2(minf(line[0].x,line[1].x),minf(line[0].y,line[1].y))
   walls.append(Rect2(p,(line[1]-line[0]).abs()).grow(half))
 for i in [3,4,5,6,9,10]:
  var pair:Array=Layout.CONNECTIONS[i]
  var normal:=Vector2(pair[1]-pair[0])
  var limits:=_edge(pair[0],pair[1]-pair[0])
  var pivot:=limits[0]
  var closed:=limits[1]-limits[0]
  # Paired leaves at the porch hinge on the two outside jambs.
  if i==10:
   pivot=limits[1]
   closed=-closed
  doors.append({"pivot":pivot,"closed":closed,"normal":normal,
   "mid":pivot+closed*.5,"angle":0.0,"goal":0.0,"held":0.0})
 _furniture_solids()

func chess_interaction_point()->Vector2:
 return cell_center(chess_seats[0]) if not chess_seats.is_empty() else Vector2.INF

func chess_room_title()->String:
 if chess_item.is_empty():return "ДОМ БОБРА"
 var index:=Layout.room_index(chess_item.cell)
 return str(Layout.ROOM_NAMES[index]).to_upper() if index>=0 else "ДОМ БОБРА"

func _chess_near()->bool:
 if suspended or editing or chess_item.is_empty():return false
 if Layout.zone(_cell(avatar))!=Layout.zone(chess_item.cell):return false
 for c:Vector2i in chess_seats:
  if avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_chess()->void:
 if _chess_near():
  clear_controls()
  chess_requested.emit()

func go_interaction_point()->Vector2:
 return cell_center(go_seats[0]) if not go_seats.is_empty() else Vector2.INF

func go_room_title()->String:
 if go_item.is_empty():return "ДОМ БОБРА"
 var index:=Layout.room_index(go_item.cell)
 return str(Layout.ROOM_NAMES[index]).to_upper() if index>=0 else "ДОМ БОБРА"

func _go_near()->bool:
 if suspended or editing or go_item.is_empty():return false
 if Layout.zone(_cell(avatar))!=Layout.zone(go_item.cell):return false
 for c:Vector2i in go_seats:
  if avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_go()->void:
 if _go_near():
  clear_controls()
  go_requested.emit()

func twenty_one_interaction_point()->Vector2:
 return cell_center(twenty_one_seats[0]) if not twenty_one_seats.is_empty() else Vector2.INF

func twenty_one_room_title()->String:
 if twenty_one_item.is_empty():return "ДОМ БОБРА"
 var index:=Layout.room_index(twenty_one_item.cell)
 return str(Layout.ROOM_NAMES[index]).to_upper() if index>=0 else "ДОМ БОБРА"

func _twenty_one_near()->bool:
 if suspended or editing or twenty_one_item.is_empty():return false
 if Layout.zone(_cell(avatar))!=Layout.zone(twenty_one_item.cell):return false
 for c:Vector2i in twenty_one_seats:
  if avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_twenty_one()->void:
 if _twenty_one_near():
  clear_controls()
  twenty_one_requested.emit()

func billiards_interaction_point()->Vector2:
 return cell_center(billiards_seats[0]) if not billiards_seats.is_empty() else Vector2.INF

func _billiards_near()->bool:
 if suspended or editing or billiards_item.is_empty():return false
 if Layout.zone(_cell(avatar))!=Layout.zone(billiards_item.cell):return false
 for c:Vector2i in billiards_seats:
  if avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_billiards()->void:
 if not _billiards_near():return
 clear_controls()
 billiards_requested.emit()

func kitchen_interaction_point()->Vector2:
 return cell_center(kitchen_seats[0]) if not kitchen_seats.is_empty() else Vector2.INF

func _kitchen_near()->bool:
 if suspended or editing or kitchen_seats.is_empty():return false
 if Layout.room_index(_cell(avatar))!=0:return false
 for c:Vector2i in kitchen_seats:
  if avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_kitchen()->void:
 if not _kitchen_near():return
 clear_controls()
 kitchen_requested.emit()

func bookshelf_interaction_point()->Vector2:
 return cell_center(shelf_seats[0]) if not shelf_seats.is_empty() else Vector2.INF

func _bookshelf_near()->bool:
 if suspended or editing:return false
 for c:Vector2i in shelf_seats:
  if Layout.zone(c)==Layout.zone(_cell(avatar)) and avatar.distance_squared_to(cell_center(c))<=21.0*21.0:return true
 return false

func _request_book()->void:
 if suspended or editing:return
 var at_shelf:=_bookshelf_near()
 if not at_shelf and game.inventory.book_marks.is_empty():return
 clear_controls()
 book_requested.emit(at_shelf)

func _furniture_solids()->void:
 if is_instance_valid(cutaway):cutaway.furniture_changed()
 obstacles.clear()
 chess_item={}
 chess_seats.clear()
 go_item={}
 go_seats.clear()
 twenty_one_item={}
 twenty_one_seats.clear()
 billiards_item={}
 billiards_seats.clear()
 kitchen_surfaces.clear()
 kitchen_seats.clear()
 shelf_items.clear()
 shelf_seats.clear()
 for item in state.placed:
  var bounds:=_foot_at(item)
  obstacles.append(Rect2(ORIGIN+Vector2(bounds.position)*SIZE,Vector2(bounds.size)*SIZE))
  if item.id=="chess_table":chess_item=item
  if item.id=="go_table":go_item=item
  if item.id=="twenty_one_table":twenty_one_item=item
  if item.id=="billiards_table":billiards_item=item
  if item.id=="bookshelf":shelf_items.append(item)
  if item.id in ["stove","counter","sink"] and Layout.room_index(item.cell)==0:kitchen_surfaces.append(item)
 if not chess_item.is_empty() or not go_item.is_empty() or not twenty_one_item.is_empty() or not billiards_item.is_empty() or not kitchen_surfaces.is_empty() or not shelf_items.is_empty():
  var reachable:=Layout.accessible(state.placed)
  if not chess_item.is_empty():chess_seats=Layout.seating_cells(chess_item,reachable)
  if not go_item.is_empty():go_seats=Layout.seating_cells(go_item,reachable)
  if not twenty_one_item.is_empty():twenty_one_seats=Layout.seating_cells(twenty_one_item,reachable)
  if not billiards_item.is_empty():billiards_seats=Layout.seating_cells(billiards_item,reachable)
  for surface in kitchen_surfaces:
   for seat:Vector2i in Layout.seating_cells(surface,reachable):
    if seat not in kitchen_seats:kitchen_seats.append(seat)
  for shelf in shelf_items:
   for seat:Vector2i in Layout.seating_cells(shelf,reachable):
    if seat not in shelf_seats:shelf_seats.append(seat)

func _near_door(p:Vector2, reach:float=DOOR_REACH)->Dictionary:
 var best:Dictionary={}
 for door in doors:
  var nearest:=Geometry2D.get_closest_point_to_segment(p,door.pivot,door.pivot+door.closed)
  var dist:=p.distance_to(nearest)
  if dist<reach:
   reach=dist;best=door
 return best

func _open_door(door:Dictionary,p:Vector2)->void:
 var normal:Vector2=door.normal
 var away:=normal if (p-door.mid).dot(normal)<=0.0 else -normal
 door.goal=signf((door.closed as Vector2).cross(away))*PI*.5
 door.held=.65
 game.sound.play_sfx("door")

func _use_door()->void:
 if suspended or editing:return
 var door:=_near_door(avatar)
 if not door.is_empty() and absf(door.goal)<.01:
  _open_door(door,avatar)

func _advance_doors(dt:float,axis:Vector2)->void:
 for door in doors:
  var plane:=Geometry2D.get_closest_point_to_segment(avatar,door.pivot,door.pivot+door.closed)
  var normal:Vector2=door.normal
  var signed:float=(avatar-door.mid).dot(normal)
  var approach:=axis.dot(normal)*signed<-.08
  if absf(door.goal)<.01 and avatar.distance_to(plane)<=DOOR_REACH and approach:
   _open_door(door,avatar)
  if avatar.distance_to(door.mid)<SIZE*1.65:door.held=.65
  else:door.held=maxf(0,door.held-dt)
  if door.held==0.0:door.goal=0.0
  var angle:=move_toward(door.angle,door.goal,dt*SWING_SPEED)
  if not is_equal_approx(angle,door.angle):
   var tip:Vector2=door.pivot+(door.closed as Vector2).rotated(angle)
   # A moving leaf may never sweep through the capsule. If this happens,
   # keep it stopped until the way is clear instead of pushing the player.
   if Geometry2D.get_closest_point_to_segment(avatar,door.pivot,tip).distance_to(avatar)>=BODY_RADIUS+LEAF_RADIUS:
    door.angle=angle

func _circle_hits(p:Vector2,rect:Rect2)->bool:
 if not rect.grow(BODY_RADIUS).has_point(p):return false
 var nearest:=p.clamp(rect.position,rect.end)
 return p.distance_squared_to(nearest)<BODY_RADIUS*BODY_RADIUS

func _can_step(new_pos:Vector2)->bool:
 if not Layout.is_walkable(_cell(new_pos)):return false
 for rect in walls:
  if _circle_hits(new_pos,rect):return false
 for rect in obstacles:
  if _circle_hits(new_pos,rect):return false
 for door in doors:
  if new_pos.distance_squared_to(door.pivot)>(SIZE+BODY_RADIUS)*(SIZE+BODY_RADIUS):continue
  var leaf:Vector2=door.pivot+(door.closed as Vector2).rotated(door.angle)
  if new_pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(new_pos,door.pivot,leaf))<pow(BODY_RADIUS+LEAF_RADIUS,2):return false
 return true

func _projectile_clear(at:Vector2)->bool:
 if not Layout.is_walkable(_cell(at)):return false
 for rect:Rect2 in walls:
  if rect.has_point(at):return false
 for rect:Rect2 in obstacles:
  if rect.has_point(at):return false
 for door:Dictionary in doors:
  var pivot:Vector2=door.pivot
  if at.distance_squared_to(pivot)>pow(SIZE+LEAF_RADIUS,2):continue
  var tip:=pivot+Vector2(door.closed).rotated(float(door.angle))
  if at.distance_to(Geometry2D.get_closest_point_to_segment(at,pivot,tip))<=LEAF_RADIUS:return false
 return true

func _recover_avatar()->void:
 if _can_step(avatar):return
 if _can_step(last_clear):
  avatar=last_clear
 else:
  var nearest:=cell_center(Layout.ENTRY)
  var best:=INF
  for c in plan_cells:
   var p:=cell_center(c)
   var distance:=p.distance_squared_to(avatar)
   if distance<best and _can_step(p):
    nearest=p;best=distance
  avatar=nearest
 motion.velocity=Vector2.ZERO

func _move_avatar(delta:Vector2)->void:
 _recover_avatar()
 var pieces:=maxi(1,ceili(delta.length()/2.0))
 var part:=delta/float(pieces)
 for i in range(pieces):
  var target:=avatar+part
  if _can_step(target):
   avatar=target
   continue
  # Slide along a solid axis without ever accepting an intersecting center.
  if _can_step(avatar+Vector2(part.x,0)):avatar.x+=part.x
  else:motion.velocity.x=0.0
  if _can_step(avatar+Vector2(0,part.y)):avatar.y+=part.y
  else:motion.velocity.y=0.0
 last_clear=avatar

func avatar_on_screen()->Vector2:
 return room_view*avatar

func _place_view(dt:float)->void:
 if editing:
  room_view=Transform2D.IDENTITY
 else:
  var zoom:float=game.indoor_camera_scale(self,WORLD_PER_UNIT)
  camera_at=camera_at.lerp(avatar,1.0-exp(-8.0*dt)) if dt>0.0 else avatar
  var bounds:=Rect2(ORIGIN-Vector2(45,28),Vector2(21*SIZE+90,13*SIZE+76))
  var half:=(size*.5/zoom).min(bounds.size*.5)
  var center:=camera_at.clamp(bounds.position+half,bounds.end-half)
  var kick:=Vector2.ZERO
  if jigota_impact_left>0.0:
   var fade:=jigota_impact_left/.49
   kick=(jigota_impact_dir*sin(jigota_impact_left*143.0)*12.0+jigota_impact_dir.orthogonal()*cos(jigota_impact_left*107.0)*6.0)*fade*fade
  room_view=Transform2D(0.0,Vector2.ONE*zoom,0.0,size*.5-center*zoom+kick)
 if is_instance_valid(architecture):architecture.transform=room_view
 if is_instance_valid(combat_layer):combat_layer.transform=room_view
 if is_instance_valid(cutaway):cutaway.sync(self,ORIGIN,SIZE)

func _computer_near()->bool:
 for e in state.placed:
  if e.id=="computer":
   var region:=_foot_at(e)
   var p:=ORIGIN+(Vector2(region.position)+Vector2(region.size)*0.5)*SIZE
   return p.distance_to(avatar)<=67 and Layout.room_index(_cell(avatar))==Layout.room_index(e.cell)
 return false

func _jigota_near()->bool:
 return not suspended and not editing and jigota_eject_left<=0.0 and jigota_stagger<=0.0 and Layout.room_index(_cell(avatar))==5 and avatar.distance_squared_to(cell_center(Layout.JIGOTA_GATE))<=50.0*50.0

func _request_jigota()->void:
 if not _jigota_near():return
 clear_controls()
 jigota_requested.emit()

func return_from_jigota(won:bool,exhausted:=false)->void:
 clear_controls()
 jigota_eject=Vector2.ZERO;jigota_eject_left=0.0;jigota_stagger=0.0;jigota_impact_left=0.0
 jigota_debris.clear()
 avatar=cell_center(Layout.JIGOTA_GATE)-Vector2(13,0)
 _recover_avatar();last_clear=avatar
 motion.velocity=Vector2.ZERO
 direction=Vector2.LEFT
 return_won=won
 return_aura=1.5 if won else 0.65
 if exhausted and not won:
  # Prefer straight out of the doorway; choose a legal visible rebound
  # angle if furniture is hugging the threshold in an edited house.
  var flight:=Vector2.LEFT
  var best:=-INF
  for angle:float in [0.0,-.55,.55,-1.05,1.05]:
   var ray:=Vector2.LEFT.rotated(angle)
   var reach:=0.0
   while reach<150.0 and _can_step(avatar+ray*(reach+2.0)):reach+=2.0
   if reach<12.0:continue
   var score:=42.0-absf(reach-54.0)*.20-absf(angle)*24.0+(15.0 if reach<150.0 else 0.0)
   if score>best:best=score;flight=ray
  jigota_eject=flight*470.0;jigota_eject_left=.33
  _note("Джиготная выплюнула тебя обратно.")
 else:
  _note("Джиготность восстановлена" if won else "Дверь снова закрылась.")

func _jigota_impulse(dt:float)->bool:
 if jigota_eject_left<=0.0:
  if jigota_stagger<=0.0:return false
  jigota_stagger=maxf(0.0,jigota_stagger-dt)
  _jigota_input_reset()
  return true
 var step:=minf(dt,jigota_eject_left)
 jigota_eject_left=maxf(0.0,jigota_eject_left-step)
 var shift:=jigota_eject*step
 var samples:=maxi(1,ceili(shift.length()/2.0))
 var move:=shift/float(samples)
 direction=jigota_eject.normalized()
 for i in range(samples):
  if not _can_step(avatar+move):
   _jigota_land(direction,true)
   break
  avatar+=move
 last_clear=avatar
 if jigota_eject_left<=0.0 and jigota_eject!=Vector2.ZERO:_jigota_land(direction,false)
 _jigota_input_reset()
 return true

func _jigota_input_reset()->void:
 motion.velocity=Vector2.ZERO;walking_to=Vector2.INF;actual_speed=0.0

func _jigota_land(heading:Vector2,solid_hit:bool)->void:
 jigota_eject=Vector2.ZERO;jigota_eject_left=0.0;jigota_stagger=.26 if solid_hit else .12
 jigota_impact_at=avatar+heading*(BODY_RADIUS if solid_hit else 0.0)
 jigota_impact_dir=heading;jigota_impact_left=.49 if solid_hit else .25
 jigota_debris.clear()
 for i in range(24 if solid_hit else 9):
  var spread:=lerpf(-1.28,1.28,float(i%13)/12.0)
  jigota_debris.append(-heading.rotated(spread)*float(46+(i*37)%140))
 if not game.sound.play_sfx("home_impact"):game.sound.play_sfx("hit")
 if OS.has_feature("mobile") and not game.sound.muted:Input.vibrate_handheld(160 if solid_hit else 65,.82 if solid_hit else .32)

func field_action_text()->String:
 if suspended or editing or jigota_eject_left>0.0 or jigota_stagger>0.0:return ""
 if _near_cellar():return "Лифт в архив"
 if _jigota_near():return "Войти в Джиготную"
 if _chess_near():return "Сесть за шахматы"
 if _go_near():return "Сесть за го"
 if _twenty_one_near():return "Сесть за «21»"
 if _billiards_near():return "Играть в бильярд"
 if _kitchen_near():return "Готовить"
 if _bookshelf_near():return "Книжная полка"
 if _computer_near():return "Мебель и покрытия"
 if _cell(avatar).distance_to(Layout.ENTRY)<=1.05:return "Выйти на улицу"
 var door:=_near_door(avatar)
 if not door.is_empty() and absf(door.goal)<.01:return "Открыть дверь"
 return ""

func interact()->void:
 if suspended or jigota_eject_left>0.0 or jigota_stagger>0.0:return
 if _near_cellar():
  _open_cellar()
 elif _jigota_near():
  _request_jigota()
 elif _chess_near():_request_chess()
 elif _go_near():_request_go()
 elif _twenty_one_near():_request_twenty_one()
 elif _billiards_near():_request_billiards()
 elif _kitchen_near():_request_kitchen()
 elif _bookshelf_near():_request_book()
 elif _computer_near() or editing:_request_computer()
 elif _cell(avatar).distance_to(Layout.ENTRY)<=1.05:
  exited.emit()
 elif not _near_door(avatar).is_empty():_use_door()
 else:_note("Подойди к компьютеру или двери.")

func _request_computer()->void:
 if not suspended and (_computer_near() or editing):
  clear_controls()
  computer_opened.emit()

func _request_exit()->void:
 if suspended or editing:return
 if _cell(avatar).distance_to(Layout.ENTRY)<=1.05:exited.emit()
 else:_note("Выход через прихожую и крыльцо.")

func enter_editor()->void:
 editing=true;clear_controls();_clear_room_flight()
 _clear_selection()
 _place_view(0.0)
 _buttons()
 queue_redraw()

func leave_editor()->void:
 editing=false;clear_controls()
 _clear_selection()
 _place_view(0.0)
 _buttons()
 queue_redraw()

func _clear_selection()->void:
 selection="";floor_selection="";moving=-1;rotation_turn=0

func select_item(id:String)->void:
 if id in Catalog.ITEMS and int(state.stock.get(id,0))>0:
  if not editing:enter_editor()
  _clear_selection();selection=id
  _buttons();queue_redraw()

func select_floor(id:String)->void:
 if id in Catalog.FLOORS and int(state.stock.get(id,0))>0:
  if not editing:enter_editor()
  _clear_selection();floor_selection=id
  _buttons();queue_redraw()

func _picked(index:int)->void:
 var id:String=picker.get_item_metadata(index)
 if id in Catalog.FLOORS:select_floor(id)
 elif id in Catalog.ITEMS:select_item(id)

func _buttons()->void:
 preview_key=[]
 if not is_instance_valid(picker):return
 editor_button.visible=editing
 furnish_button.visible=not editing and not suspended
 interaction_button.visible=not editing
 rotate_button.visible=editing and not selection.is_empty()
 stash_button.visible=editing and moving>=0 and selection!="computer"
 picker.visible=editing
 picker.clear()
 picker.add_item("Вещи в запасе")
 picker.set_item_metadata(0,"")
 var chosen:=0
 for id in state.stock:
  var entry:Dictionary=Catalog.ITEMS.get(id,Catalog.FLOORS.get(id,{}))
  if not entry.is_empty():
   picker.add_item("%s × %d"%[entry.title,state.stock[id]])
   var index:=picker.item_count-1
   picker.set_item_metadata(index,id)
   if id==selection or id==floor_selection:chosen=index
 picker.select(chosen)

func _rotate_item()->void:
 if editing:
  rotation_turn=posmod(rotation_turn+1,4)
  queue_redraw()

func _stash_item()->void:
 if moving>=0 and selection!="computer":
  state.add_stock(selection)
  state.placed.remove_at(moving)
  _furniture_solids()
  _clear_selection();_buttons();queue_redraw()
  _note("Предмет возвращён в запас.")

func _note(message:String)->void:
 if not is_instance_valid(status):return
 status.text=message;status_time=2.8

func _placement_valid(c:Vector2i)->bool:
 if selection.is_empty() or not Layout.fits(state.placed,selection,c,rotation_turn,moving,_cell(avatar)):return false
 var proposed:=Layout.footprint(selection,c,rotation_turn)
 if _circle_hits(avatar,Rect2(ORIGIN+Vector2(proposed.position)*SIZE,Vector2(proposed.size)*SIZE)):return false
 var preview:Array=state.placed.duplicate()
 if moving>=0:preview.remove_at(moving)
 preview.append({"id":selection,"cell":c,"rot":rotation_turn})
 return Layout.unobstructed(preview,_cell(avatar))

func _tap(cell:Vector2i)->void:
 if not editing:return
 if not floor_selection.is_empty():
  var room:=Layout.room_index(cell)
  if room>=0 and state.take_stock(floor_selection):
   var old:String=state.floors.get(room,"")
   if not old.is_empty():state.add_stock(old)
   state.floors[room]=floor_selection
   if is_instance_valid(cutaway):cutaway.floors_changed()
   architecture.queue_redraw()
   _clear_selection();_buttons();_note("Покрытие уложено.")
 elif not selection.is_empty():
  if not _placement_valid(cell):
   _note("Не помещается или перекрывает проход.")
   return
  var data={"id":selection,"cell":cell,"rot":rotation_turn}
  if moving>=0:state.placed[moving]=data
  elif state.take_stock(selection):state.placed.append(data)
  else:return
  _furniture_solids()
  _clear_selection();_buttons();_note("Предмет установлен.")
 else:
  var i:=_occupied(cell)
  if i>=0:
   moving=i;selection=state.placed[i].id;rotation_turn=state.placed[i].get("rot",0)
   _buttons();_note("Выбери новую клетку.")
 queue_redraw()

func _gui_input(event:InputEvent)->void:
 if suspended:return
 # Android sends a native touch and a synthetic mouse event for one finger.
 # The editor handles the native gesture only, otherwise one tap can place
 # and immediately pick up the same object.
 if event is InputEventMouse and event.device==InputEvent.DEVICE_ID_EMULATION:return
 if event is InputEventMouseMotion:
  hover=_cell(event.position)
 elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
  hover=_cell(event.position)
  if editing:_tap(hover)
  else:_guide_to(event.position)
  accept_event()
 elif event is InputEventScreenTouch:
  if event.pressed and touch_id<0:
   touch_id=event.index;touch_start=event.position;cursor=event.position
   hover=_cell(cursor)
  elif event.index==touch_id:
   if editing and not event.canceled:
    hover=_cell(event.position);_tap(hover)
   elif touch_start.distance_to(event.position)<11 and not event.canceled:
    _guide_to(event.position)
   touch_motion=Vector2.ZERO;touch_id=-1
  accept_event()
 elif event is InputEventScreenDrag and event.index==touch_id:
  cursor=event.position;hover=_cell(cursor)
  if not editing:touch_motion=((cursor-touch_start)/36.0).limit_length()
  accept_event()

func handle_back()->bool:
 if is_instance_valid(cellar):_close_cellar();return true
 if suspended:return false
 if editing and (not selection.is_empty() or not floor_selection.is_empty()):
  _clear_selection();_buttons();queue_redraw()
 elif editing:leave_editor()
 else:_request_exit()
 return true

func _unhandled_key_input(event:InputEvent)->void:
 if suspended or not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode==KEY_E:
  get_viewport().set_input_as_handled();interact()
 elif event.keycode==KEY_R and editing:
  _rotate_item();get_viewport().set_input_as_handled()
 elif event.keycode==KEY_ESCAPE:
  get_viewport().set_input_as_handled()
  if editing and (not selection.is_empty() or not floor_selection.is_empty()):_clear_selection();_buttons()
  elif editing:leave_editor()
  else:_request_exit()

func _guide_to(screen:Vector2)->void:
 var target:=room_view.affine_inverse()*screen
 var door:=_near_door(target,8.0)
 if not door.is_empty() and _near_door(avatar)==door and absf(door.goal)<.01:
  _open_door(door,avatar)
 else:walking_to=target if Layout.is_walkable(_cell(target)) else Vector2.INF

func _physics_process(dt:float)->void:
 if suspended or editing:return
 if _jigota_impulse(dt):return
 var axis:Vector2=(game.move_input()+touch_motion).limit_length()
 if axis.length_squared()>.01:walking_to=Vector2.INF
 elif walking_to.is_finite():
  axis=avatar.direction_to(walking_to)
  if avatar.distance_to(walking_to)<5:walking_to=Vector2.INF;axis=Vector2.ZERO
 _recover_avatar()
 _advance_doors(dt,axis)
 var speed:float=game.player_walk_speed()
 var start:=avatar
 var velocity:=Vector2.ZERO
 if not game.player.dead and game.inventory.reviving<=0.0:
  if game.jigota_charge.exhausted() and motion.dodge_left>0:motion.stop_dodge()
  velocity=motion.advance(axis,speed,dt)+game.player.impacts.velocity
 else:motion.velocity=Vector2.ZERO
 _move_avatar(velocity*dt/WORLD_PER_UNIT)
 if is_instance_valid(game.player.kit_avatar):
  game.player.kit_avatar.track_motion((avatar-start)*WORLD_PER_UNIT,dt)
 var distance:=avatar.distance_to(start)
 actual_speed=distance*WORLD_PER_UNIT/maxf(dt,.001)
 if distance>.08:
  direction=start.direction_to(avatar)
  footstep_distance+=distance*WORLD_PER_UNIT
  if footstep_distance>=55.0:
   footstep_distance=fmod(footstep_distance,55.0)
   var cell:=_cell(avatar)
   var zone:=Layout.room_index(cell)
   var mat:String="slate" if Layout.ENTRANCE_HALL.has_point(cell) else "wood"
   if zone>=0:mat=state.floors.get(zone,FLOOR_DEFAULTS[zone])
   game.sound.indoor_step(mat)

func _process(dt:float)->void:
 t+=dt
 return_aura=maxf(0.0,return_aura-dt)
 jigota_impact_left=maxf(0.0,jigota_impact_left-dt)
 if not suspended:_place_view(dt)
 if is_instance_valid(jigota_button):
  jigota_button.visible=_jigota_near()
  var door:=_near_door(avatar)
  chess_button.visible=not jigota_button.visible and _chess_near()
  go_button.visible=not chess_button.visible and not jigota_button.visible and _go_near()
  twenty_one_button.visible=not go_button.visible and not jigota_button.visible and not chess_button.visible and _twenty_one_near()
  billiards_button.visible=not twenty_one_button.visible and not go_button.visible and not chess_button.visible and not jigota_button.visible and _billiards_near()
  kitchen_button.visible=_kitchen_near()
  var at_shelf:=_bookshelf_near()
  var carrying_book:bool=not game.inventory.book_marks.is_empty()
  book_button.visible=not suspended and not editing and (carrying_book or at_shelf)
  book_button.text="Книжная полка" if at_shelf else "Книги с собой"
  door_button.visible=not billiards_button.visible and not go_button.visible and not twenty_one_button.visible and not chess_button.visible and not jigota_button.visible and not suspended and not editing and not door.is_empty() and absf(door.goal)<.01
  if not suspended:catalog_button.disabled=not editing and not _computer_near()
  if game.uses_indoor_hud():
   for b:Button in [jigota_button,chess_button,go_button,twenty_one_button,billiards_button,kitchen_button,door_button,catalog_button,interaction_button]:b.hide()
   # Inventory reading stays available anywhere. Shelf interaction itself
   # lives on the same approach button as the other stations.
   book_button.visible=carrying_book and not at_shelf
   furnish_button.position=Vector2(658,62)
   save_button.position=Vector2(808,62)
   book_button.position=Vector2(782,108)
  elif not suspended:
   furnish_button.position=Vector2(658,16)
   save_button.position=Vector2(808,16);book_button.position=Vector2(151,473)
   catalog_button.visible=editing
   interaction_button.visible=not editing
 if status_time>0:
  status_time-=dt
  if status_time<=0:status.text=""
 queue_redraw()

func _floor_art(id:String)->Texture2D:
 var entry:Dictionary=Catalog.FLOORS.get(id,{})
 return _texture(entry.get("art","res://assets/floor_wood.png" if id=="wood" else ""))

func _draw_item(id:String,cell:Vector2i,rot:int,tint:Color)->void:
 var entry:Dictionary=Catalog.ITEMS.get(id,{})
 var footprint:=Vector2(_foot(id,rot))*SIZE
 var p:=ORIGIN+Vector2(cell)*SIZE
 var local:=Rect2(Vector2.ZERO,footprint)
 var art:=_texture(entry.get("art","res://assets/"+id+".png"))
 if art:
  draw_set_transform_matrix(room_view*Transform2D(float(rot)*PI*.5,p+footprint*.5))
  var ext:=footprint if rot%2==0 else Vector2(footprint.y,footprint.x)
  var ratio:=minf((ext.x-2)/art.get_width(),(ext.y-2)/art.get_height())
  var dim:=art.get_size()*ratio
  draw_texture_rect(art,Rect2(-dim*.5,dim),false,tint)
  draw_set_transform_matrix(room_view)
 else:
  var color:=Color("#776049") if id!="computer" else Color("#609e90")
  draw_rect(Rect2(p+Vector2.ONE*3,local.size-Vector2.ONE*6),color*tint)
  if id=="computer":
   draw_rect(Rect2(p+Vector2(7,5),Vector2(maxf(15,footprint.x-14),18)),Color("#15282d")*tint)
   draw_line(p+Vector2(11,14),p+Vector2(22,14),TEAL*tint,2)

 if id in Catalog.GAME_TABLES:_draw_tabletop(id,p+footprint*.5,rot,tint)

func _draw_tabletop(id:String,center:Vector2,rot:int,tint:Color)->void:
 draw_set_transform_matrix(room_view*Transform2D(float(rot)*PI*.5,center))
 if id=="chess_table":
  draw_rect(Rect2(-11,-11,22,22),Color("#34221e")*tint)
  for rank in range(8):
   for file in range(8):
    var ink:=Color("#e7cb8f") if (file+rank)%2==0 else Color("#5b3e31")
    draw_rect(Rect2(Vector2(-8,-8)+Vector2(file,rank)*2.0,Vector2(2,2)),ink*tint)
 elif id=="go_table":
  draw_rect(Rect2(-10,-10,20,20),Color("#d1a26d")*tint)
  for i in range(-4,5):
   draw_line(Vector2(i*2,-8),Vector2(i*2,8),Color("#60452f")*tint,.65)
   draw_line(Vector2(-8,i*2),Vector2(8,i*2),Color("#60452f")*tint,.65)
  draw_circle(Vector2(-4,2),1.65,Color("#222422")*tint)
  draw_circle(Vector2(2,4),1.65,Color("#faffed")*tint)
 elif id=="domino_table":
  draw_rect(Rect2(-12,-9,24,18),Color("#234234")*tint)
  for i in range(3):
   var at:=Vector2(i*6-8,i*2-5)
   draw_rect(Rect2(at,Vector2(4,8)),Color("#e6d3b1")*tint)
   draw_circle(at+Vector2(2,2),.6,Color("#252523")*tint)
   draw_circle(at+Vector2(2,6),.6,Color("#252523")*tint)
 elif id=="twenty_one_table":
  draw_rect(Rect2(-12,-9,24,18),Color("#593034")*tint)
  for i in range(3):
   var at:=Vector2(i*5-8,-4+i)
   draw_rect(Rect2(at,Vector2(6,9)),Color("#dad1b3")*tint)
   draw_rect(Rect2(at+Vector2(1.5,1.5),Vector2(3,6)),Color("#a56861")*tint)
 draw_set_transform_matrix(room_view)

func _tile(c:Vector2i)->Rect2:
 return Rect2(ORIGIN+Vector2(c)*SIZE,Vector2.ONE*SIZE)

func _edge(a:Vector2i,n:Vector2i)->PackedVector2Array:
 var center:=cell_center(a)+Vector2(n)*SIZE*.5
 var side:=Vector2(n).orthogonal()*SIZE*.5
 return PackedVector2Array([center-side,center+side])

func _material(canvas:Node2D, patch:Rect2i, id:String, modulation:Color)->void:
 var box:=Rect2(ORIGIN+Vector2(patch.position)*SIZE,Vector2(patch.size)*SIZE)
 var floor_art:=_floor_art(id)
 if floor_art:
  # Tile the material in slabs, never in the placement cells. A thin
  # overlap prevents a raster seam at fractional safe-area scaling.
  var unit:=SIZE*4
  var texel:=floor_art.get_size()
  for y in range(0,int(box.size.y),unit):
   for x in range(0,int(box.size.x),unit):
    var at:=Vector2(x,y)
    var ext:=Vector2(minf(unit,box.size.x-x),minf(unit,box.size.y-y))
    var bleed:=Vector2(minf(0.7,box.size.x-x-ext.x),minf(0.7,box.size.y-y-ext.y))
    canvas.draw_texture_rect_region(floor_art,Rect2(box.position+at,ext+bleed),Rect2(Vector2.ZERO,texel*ext/unit),modulation)
 else:
  var entry:Dictionary=Catalog.FLOORS.get(id,{})
  canvas.draw_rect(box,entry.get("color",Color("#62422e"))*modulation)

func _draw_architecture(canvas:Node2D)->void:
 if state==null:return
 var ground:=_texture("res://assets/ground_beaver.png")
 var ground_plate:=Rect2(87,58,810,406)
 if ground:
  canvas.draw_texture_rect(ground,ground_plate,false,Color(.31,.38,.31))
 canvas.draw_rect(ground_plate,Color(.12,.22,.21,.25),false,1)
 for c in plan_cells:
  var shadow:=_tile(c).grow(6)
  shadow.position+=Vector2(5,7)
  canvas.draw_rect(shadow,Color("#151611"))
 for zone in Layout.ROOMS.size():
  var id:String=state.floors.get(zone,FLOOR_DEFAULTS[zone])
  for patch in Layout.ROOMS[zone]:_material(canvas,patch,id,Color(.94,.88,.80))
 var floors:Array=residence_theme.get("floor",FLOOR_DEFAULTS)
 _material(canvas,Layout.ENTRANCE_HALL,str(floors[6]) if floors.size()>6 else "slate",Color(.84,.83,.76))
 _material(canvas,Layout.PORCH,str(floors[7]) if floors.size()>7 else "wood",Color(.74,.75,.70))
 # Exterior silhouettes are intentionally asymmetric. Window light and the
 # porch do the work of identifying the building, not a row of HUD boxes.
 for c in plan_cells:
  for d in Layout.SIDES:
   var n:Vector2i=c+d
   if Layout.connects(c,n):continue
   if Layout.is_walkable(n) and (d==Vector2i.LEFT or d==Vector2i.UP):continue
   var edge:=_edge(c,d)
   var outside:=not Layout.is_walkable(n)
   if c in [Vector2i(10,12),Vector2i(11,12)] and d==Vector2i.DOWN:continue
   canvas.draw_line(edge[0]+Vector2(2,3),edge[1]+Vector2(2,3),Color("#261811"),11 if outside else 8)
   canvas.draw_line(edge[0],edge[1],Color(str(residence_theme.get("wall","523721"))),9 if outside else 6)
   canvas.draw_line(edge[0]-Vector2(0,2),edge[1]-Vector2(0,2),Color(str(residence_theme.get("ink","896543"))),2.6 if outside else 1.8,true)
 for pair in Layout.WINDOWS:
  var c:Vector2i=pair[0]
  var n:Vector2i=pair[1]
  var edge:=_edge(c,n)
  var m:Vector2=(edge[0]+edge[1])*.5
  var trim:=Vector2(n).orthogonal()*10.5
  var inward:=-Vector2(n)
  canvas.draw_colored_polygon(PackedVector2Array([m-trim,m+trim,m+trim*1.65+inward*45,m-trim*1.65+inward*45]),Color(.63,.80,.69,.15))
  canvas.draw_line(m-trim,m+trim,Color("#292a23"),7,true)
  canvas.draw_line(m-trim,m+trim,Color("#c1d9a8"),3.5,true)
  canvas.draw_line(m-inward*2,m+inward*2,Color("#6b826b"),2,true)
 for pair in Layout.CONNECTIONS:
  var c:Vector2i=pair[0]
  var n:Vector2i=pair[1]
  var edge:=_edge(c,n-c)
  var side:Vector2=(edge[1]-edge[0]).normalized()
  canvas.draw_line(edge[0]+side*3,edge[1]-side*3,Color("#9a7550"),2,true)
 # The sealed threshold sits in the outside workshop wall, not in its walk area.
 var gate_pos:=cell_center(Layout.JIGOTA_GATE)+Vector2(SIZE*.5,0)
 var gate_rect:=Rect2(gate_pos-Vector2(7,15),Vector2(17,30))
 canvas.draw_rect(gate_rect,Color("#241522"))
 canvas.draw_rect(gate_rect,Color("#9a7062"),false,3)
 for i in range(3):canvas.draw_line(gate_pos+Vector2(-6,i*8-8),gate_pos+Vector2(6,i*8-8),Color("#573c4b"),1.5)
 canvas.draw_circle(gate_pos+Vector2(-1,4),2.5,Color("#cba667"))
 var stoop:=Rect2(ORIGIN+Vector2(10.0,12.76)*SIZE,Vector2(2*SIZE,.36*SIZE))
 canvas.draw_rect(stoop,Color("#775838"))
 canvas.draw_line(stoop.position+Vector2(0,6),stoop.position+Vector2(stoop.size.x,6),Color("#473018"),2)

func _draw()->void:
 if state==null:return
 var font:=get_theme_default_font()
 draw_set_transform_matrix(room_view)
 if editing:
  for c in plan_cells:
   if Layout.room_index(c)>=0:draw_rect(_tile(c),Color(.96,.85,.66,.20),false,1)
 if editing:
  for i in Layout.ROOM_NAMES.size():
   var p:=ORIGIN+Vector2(Layout.LABEL_CELLS[i])*SIZE+Vector2(8,19)
   draw_string_outline(font,p,Layout.ROOM_NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,Color("#262017"))
   draw_string(font,p,Layout.ROOM_NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,TAN)
  var hallway:=ORIGIN+Vector2(9,10)*SIZE+Vector2(10,18)
  draw_string(font,hallway,"Прихожая",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#d2cfb6"))
 for i in state.placed.size():
  var e:Dictionary=state.placed[i]
  _draw_item(e.id,e.cell,e.get("rot",0),Color(1,1,1,.34) if i==moving else Color.WHITE)
 if _chess_near() or _go_near():
  var bounds:=_foot_at(chess_item if _chess_near() else go_item)
  var center:=ORIGIN+(Vector2(bounds.position)+Vector2(bounds.size)*.5)*SIZE
  draw_arc(center,21.0,0.0,TAU,32,Color(TAN,.66),1.25,true)
 if _twenty_one_near():
  var bounds:=_foot_at(twenty_one_item)
  var center:=ORIGIN+(Vector2(bounds.position)+Vector2(bounds.size)*.5)*SIZE
  draw_arc(center,21.0,0.0,TAU,32,Color(TAN,.66),1.25,true)
 if editing and Layout.room_index(hover)>=0:
  if not floor_selection.is_empty():
   for rr in Layout.ROOMS[Layout.room_index(hover)]:
    draw_rect(Rect2(ORIGIN+Vector2(rr.position)*SIZE,Vector2(rr.size)*SIZE),Color(.3,1,.66,.25))
  elif not selection.is_empty():
   var key:=[hover,selection,moving,rotation_turn]
   if key!=preview_key:
    preview_key=key;preview_valid=_placement_valid(hover)
   var valid:=preview_valid
   var shade:=Color(.25,1,.63,.36) if valid else Color(1,.24,.18,.52)
   draw_rect(Rect2(ORIGIN+Vector2(hover)*SIZE,Vector2(_foot(selection,rotation_turn))*SIZE),shade)
   _draw_item(selection,hover,rotation_turn,Color(1,1,1,.67) if valid else Color(1,.46,.39,.62))
  else:
   draw_rect(Rect2(ORIGIN+Vector2(hover)*SIZE,Vector2.ONE*SIZE),TEAL,false,2)
 for door in doors:
  var pivot:Vector2=door.pivot
  var leaf:=pivot+(door.closed as Vector2).rotated(door.angle)
  draw_line(pivot+Vector2(1.5,2),leaf+Vector2(1.5,2),Color("#201810"),5.0,true)
  draw_line(pivot,leaf,Color("#9c6d3b"),3.2,true)
  draw_line(pivot-Vector2(0,1.3),leaf-Vector2(0,1.3),Color("#d0a878"),1.0,true)
  draw_circle(pivot,2.1,Color("#d5aa64"))
  draw_circle(leaf.lerp(pivot,.18),1.4,Color("#edc883"))
 var collapse:float=get_meta("death_pose",0.)
 var tint:=Color.WHITE.lerp(Color("#a78a81"),collapse)
 var pose_angle:=collapse*1.23
 if jigota_eject_left>0.0 or jigota_stagger>0.0:pose_angle-=.30+sin(jigota_stagger*22.0)*.20
 var kit_avatar:Node2D=game.player.kit_avatar
 var pose:=room_view*Transform2D(pose_angle,avatar)
 if is_instance_valid(kit_avatar) and kit_avatar.paint_directional(self,pose,WORLD_PER_UNIT,tint):
  draw_set_transform_matrix(room_view)
 elif player_sprite:
  var stride:=actual_speed>10.0
  var frame:=player_sprite
  if classic_frames.size()==3 and stride:frame=classic_frames[1+int(t*9)%2]
  var bob:=sin(t*15.0)*.05 if stride else sin(t*3.0)*.018
  var painted:=Proportions.painted_rect(frame,Proportions.BASE/WORLD_PER_UNIT)
  var pivot:=avatar
  var angle:float=(game.player.aim if game.firing() or game.player.fire_anim>0.0 else direction).angle()-PI*.5
  if stride and classic_frames.is_empty():
   pivot+=direction.orthogonal()*sin(t*18.0)*1.5/WORLD_PER_UNIT
   angle+=sin(t*18.0)*.035
  draw_set_transform_matrix(room_view*Transform2D(angle+pose_angle,Vector2(1.0+bob,1.0-bob),0.0,pivot))
  game.equipment.paint(self,painted,frame,game.player.aim.angle()-angle-PI*.5,t*(15. if stride else 3.),tint,1+int(t*9)%2 if stride else 0,game.player_look_id==game.CLASSIC_LOOK and not game.player.outfit_texture)
  draw_set_transform_matrix(room_view)
 else:draw_circle(avatar,BODY_RADIUS,TAN)
 var g:=cell_center(Layout.JIGOTA_GATE)+Vector2(16,0)
 if ambient:
  var amount:=.21+.08*sin(t*2.7)
  draw_texture_rect(ambient,Rect2(g-Vector2(43,43),Vector2(86,86)),false,Color(.73,.38,.96,amount))
 if _jigota_near():draw_string_outline(font,g+Vector2(-124,-16),"ДЖИГОТНАЯ",HORIZONTAL_ALIGNMENT_LEFT,-1,12,4,Color("#241324"))
 if _jigota_near():draw_string(font,g+Vector2(-124,-16),"ДЖИГОТНАЯ",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#f8ccef"))
 if return_aura>0.0:
  var ratio:=clampf(return_aura/(1.5 if return_won else .65),0.0,1.0)
  var hue:=Color("#ffe2a0") if return_won else Color("#bc6b9c")
  for i in range(3):
   var radius:=18+float(i)*12+(1.0-ratio)*36
   draw_arc(avatar,radius,0,TAU,48,Color(hue,ratio*.67),2.7,true)
  if ambient:draw_texture_rect(ambient,Rect2(avatar-Vector2.ONE*92,Vector2.ONE*184),false,Color(hue,ratio*.9))
 if jigota_impact_left>0.0:
  var clock:=.49-jigota_impact_left
  var opacity:=clampf(jigota_impact_left/.49,0.0,1.0)
  var direction_angle:=(-jigota_impact_dir).angle()
  draw_arc(jigota_impact_at,8.0+clock*108.0,direction_angle-1.10,direction_angle+1.10,24,Color(1.0,.73,.47,opacity*.85),2.3,true)
  for i in range(jigota_debris.size()):
   var velocity:=jigota_debris[i]
   var at:=jigota_impact_at+velocity*clock+Vector2(0,90)*clock*clock
   draw_line(at,at-velocity*.022,Color(.92,.66,.42,opacity*.74),1.0+float(i%3)*.65,true)
   if i%4==0:draw_circle(at,3.8+clock*5.0,Color(.62,.47,.42,opacity*.29))
 draw_set_transform_matrix(Transform2D.IDENTITY)
 if not game.uses_indoor_hud():
  draw_rect(Rect2(8,9,303,51),Color("#151c1adc"))
  draw_string(font,Vector2(18,30),"ДОМ БОБРА  /  "+("РЕДАКТОР" if editing else "FAMILY LIFE"),HORIZONTAL_ALIGNMENT_LEFT,-1,22,TAN)
  draw_string(font,Vector2(18,53),"Мир на паузе",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
  if not editing:
   draw_rect(Rect2(581,25,165,38),Color("#151c1adc"))
   var f:float=game.jigota_charge.fraction()
   draw_string(font,Vector2(590,45),"Джиготность %d%%"%ceili(f*100),HORIZONTAL_ALIGNMENT_LEFT,-1,12,TAN)
   draw_rect(Rect2(591,53,145,5),Color("#332839"))
   draw_rect(Rect2(591,53,145*f,5),Color("#d5a5ed"))
  if not editing:
   var help:="WASD / веди пальцем · E для действия"
   draw_string(font,Vector2(160,501),help,HORIZONTAL_ALIGNMENT_LEFT,-1,14,TAN)
   if touch_id>=0 and touch_motion.length_squared()>.01:
    draw_circle(touch_start,29,Color(0,0,0,.32))
    draw_arc(touch_start,29,0,TAU,32,Color(TAN,.65),2,true)
    draw_circle(touch_start+touch_motion*24,9,Color(TAN,.8))
 if editing and selection.is_empty() and floor_selection.is_empty():
  draw_string(font,Vector2(467,500),"Предмет → клетка",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TAN)
 elif editing:
  draw_string(font,Vector2(467,500),"Выбери место",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
