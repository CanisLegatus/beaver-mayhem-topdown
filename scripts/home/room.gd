extends Control
signal exited
signal computer_opened
signal save_requested
signal jigota_requested
const Catalog=preload("res://scripts/home/catalog.gd")
const Layout=preload("res://scripts/home/state.gd")
const SIZE=31
const ORIGIN=Vector2(134,58)
const TAN=Color("#f5d399")
const TEAL=Color("#6dd5bd")
const DARK=Color("#17171a")
var game
var state
var avatar:=Vector2.ZERO
var direction:=Vector2.DOWN
var editing:=false
var suspended:=false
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
var plan_cells:Array[Vector2i]=[]
var catalog_button:Button
var editor_button:Button
var interaction_button:Button
var picker:OptionButton
var rotate_button:Button
var stash_button:Button
var save_button:Button
var jigota_button:Button
var return_aura:=0.0
var return_won:=false
var preview_key:Array=[]
var preview_valid:=false
var status:Label
var status_time:=0.0
var t:=0.0

func setup(owner,house_state)->void:
 game=owner
 state=house_state
 avatar=cell_center(Layout.ENTRY)+Vector2(0,-12)

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var grad:=Gradient.new()
 grad.offsets=PackedFloat32Array([0.0,0.60,1.0])
 grad.colors=PackedColorArray([Color(1.0,0.72,0.40,0.23),Color(1.0,0.62,0.32,0.09),Color(1.0,0.35,0.08,0.0)])
 ambient=GradientTexture2D.new();ambient.gradient=grad
 ambient.width=128;ambient.height=128
 ambient.fill=GradientTexture2D.FILL_RADIAL
 ambient.fill_from=Vector2(.5,.46);ambient.fill_to=Vector2(.5,0)
 architecture=Node2D.new()
 architecture.show_behind_parent=true
 add_child(architecture)
 architecture.draw.connect(_draw_architecture.bind(architecture))
 for y in range(13):
  for x in range(21):
   var c:=Vector2i(x,y)
   if Layout.is_walkable(c):plan_cells.append(c)
 player_sprite=_texture("res://assets/family/sprites/%02d.png"%game.player_look_id)
 if not player_sprite:player_sprite=_texture("res://assets/player_0.png")
 catalog_button=_button("Компьютер",Vector2(18,473),Vector2(125,43),interact)
 interaction_button=_button("Выйти",Vector2(826,473),Vector2(116,43),_request_exit)
 editor_button=_button("Готово",Vector2(826,473),Vector2(116,43),leave_editor)
 rotate_button=_button("Повернуть",Vector2(660,473),Vector2(105,43),_rotate_item)
 stash_button=_button("Убрать",Vector2(770,473),Vector2(51,43),_stash_item)
 picker=OptionButton.new()
 add_child(picker)
 picker.position=Vector2(152,473);picker.size=Vector2(295,43)
 picker.item_selected.connect(_picked)
 save_button=_button("Сохранить",Vector2(808,16),Vector2(134,35),func():save_requested.emit())
 jigota_button=_button("Войти в Джиготную",Vector2(636,473),Vector2(184,43),_request_jigota)
 status=Label.new()
 add_child(status)
 status.position=Vector2(152,518);status.size=Vector2(650,20)
 status.add_theme_color_override("font_color",TAN)
 status.mouse_filter=Control.MOUSE_FILTER_IGNORE
 _buttons()

func _button(caption:String,p:Vector2,s:Vector2,call:Callable)->Button:
 var b:=Button.new()
 b.text=caption;b.position=p;b.size=s
 b.pressed.connect(call);add_child(b);return b

func clear_controls()->void:
 walking_to=Vector2.INF;touch_id=-1;touch_motion=Vector2.ZERO

func set_suspended(value:bool)->void:
 suspended=value
 clear_controls()
 mouse_filter=Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
 for child in get_children():
  if child is BaseButton:child.disabled=value
 _buttons()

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

func _passable(cell:Vector2i)->bool:
 if not Layout.is_walkable(cell):return false
 return _occupied(cell)<0

func _crosses_wall(a:Vector2i,b:Vector2i)->bool:
 if a==b:return false
 if not Layout.is_walkable(a) or not Layout.is_walkable(b):return true
 if Layout.zone(a)==Layout.zone(b):return false
 if Layout.connects(a,b):return false
 # The body samples its corners when slipping through a doorway.
 # A diagonal probe must have an open cardinal route around that corner.
 var delta:Vector2i=(b-a).abs()
 if delta==Vector2i.ONE:
  for mid in [Vector2i(a.x,b.y),Vector2i(b.x,a.y)]:
   if Layout.connects(a,mid) and Layout.connects(mid,b):return false
 return true

func _can_step(new_pos:Vector2)->bool:
 var from:=_cell(avatar)
 for side in [Vector2(7,7),Vector2(-7,7),Vector2(7,-7),Vector2(-7,-7)]:
  var cell:=_cell(new_pos+side)
  if not _passable(cell) or _crosses_wall(from,cell):return false
 return true

func _computer_near()->bool:
 for e in state.placed:
  if e.id=="computer":
   var region:=_foot_at(e)
   var p:=ORIGIN+(Vector2(region.position)+Vector2(region.size)*0.5)*SIZE
   return p.distance_to(avatar)<=67 and Layout.room_index(_cell(avatar))==Layout.room_index(e.cell)
 return false

func _jigota_near()->bool:
 return not suspended and not editing and Layout.room_index(_cell(avatar))==5 and avatar.distance_squared_to(cell_center(Layout.JIGOTA_GATE))<=50.0*50.0

func _request_jigota()->void:
 if not _jigota_near():return
 clear_controls()
 jigota_requested.emit()

func return_from_jigota(won:bool)->void:
 avatar=cell_center(Layout.JIGOTA_GATE)-Vector2(13,0)
 direction=Vector2.LEFT
 return_won=won
 return_aura=1.5 if won else 0.65
 _note("Джиготность восстановлена" if won else "Дверь снова закрылась.")

func interact()->void:
 if suspended:return
 if _jigota_near():
  _request_jigota()
 elif _computer_near() or editing:
  clear_controls()
  computer_opened.emit()
 elif _cell(avatar).distance_to(Layout.ENTRY)<=1.05:
  exited.emit()
 else:_note("Подойди к компьютеру в кабинете.")

func _request_exit()->void:
 if suspended or editing:return
 if _cell(avatar).distance_to(Layout.ENTRY)<=1.05:exited.emit()
 else:_note("Выход через прихожую и крыльцо.")

func enter_editor()->void:
 editing=true;clear_controls()
 _clear_selection()
 _buttons()
 queue_redraw()

func leave_editor()->void:
 editing=false;clear_controls()
 _clear_selection()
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
  _clear_selection();_buttons();queue_redraw()
  _note("Предмет возвращён в запас.")

func _note(message:String)->void:
 if not is_instance_valid(status):return
 status.text=message;status_time=2.8

func _placement_valid(c:Vector2i)->bool:
 if selection.is_empty() or not Layout.fits(state.placed,selection,c,rotation_turn,moving,_cell(avatar)):return false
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
  if editing:_tap(hover);accept_event()
 elif event is InputEventScreenTouch:
  if event.pressed and touch_id<0:
   touch_id=event.index;touch_start=event.position;cursor=event.position
   hover=_cell(cursor)
  elif event.index==touch_id:
   if editing and not event.canceled:
    hover=_cell(event.position);_tap(hover)
   elif touch_start.distance_to(event.position)<11 and not event.canceled:
    walking_to=event.position
   touch_motion=Vector2.ZERO;touch_id=-1
  accept_event()
 elif event is InputEventScreenDrag and event.index==touch_id:
  cursor=event.position;hover=_cell(cursor)
  if not editing:touch_motion=((cursor-touch_start)/36.0).limit_length()
  accept_event()

func handle_back()->bool:
 if suspended:return false
 if editing and (not selection.is_empty() or not floor_selection.is_empty()):
  _clear_selection();_buttons();queue_redraw()
 elif editing:leave_editor()
 else:_request_exit()
 return true

func _unhandled_key_input(event:InputEvent)->void:
 if suspended or not event is InputEventKey or not event.pressed or event.echo:return
 if event.keycode==KEY_E:
  interact();get_viewport().set_input_as_handled()
 elif event.keycode==KEY_R and editing:
  _rotate_item();get_viewport().set_input_as_handled()
 elif event.keycode==KEY_ESCAPE:
  if editing and (not selection.is_empty() or not floor_selection.is_empty()):_clear_selection();_buttons()
  elif editing:leave_editor()
  else:_request_exit()
  get_viewport().set_input_as_handled()

func _process(dt:float)->void:
 t+=dt
 return_aura=maxf(0.0,return_aura-dt)
 if is_instance_valid(jigota_button):jigota_button.visible=_jigota_near()
 if not suspended and not editing:
  var axis:=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
  axis=(axis+touch_motion).limit_length()
  if axis.length_squared()>.01:walking_to=Vector2.INF
  elif walking_to.is_finite():
   axis=avatar.direction_to(walking_to)
   if avatar.distance_to(walking_to)<5:walking_to=Vector2.INF;axis=Vector2.ZERO
  if axis.length_squared()>.01:
   direction=axis
   var delta:=axis*minf(dt,.04)*132
   var target:=avatar+Vector2(delta.x,0)
   if _can_step(target):avatar=target
   target=avatar+Vector2(0,delta.y)
   if _can_step(target):avatar=target
  catalog_button.disabled=not _computer_near()
 elif not suspended:catalog_button.disabled=false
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
  draw_set_transform(p+footprint*.5,float(rot)*PI*.5)
  var ext:=footprint if rot%2==0 else Vector2(footprint.y,footprint.x)
  var ratio:=minf((ext.x-2)/art.get_width(),(ext.y-2)/art.get_height())
  var dim:=art.get_size()*ratio
  draw_texture_rect(art,Rect2(-dim*.5,dim),false,tint)
  draw_set_transform(Vector2.ZERO)
 else:
  var color:=Color("#776049") if id!="computer" else Color("#609e90")
  draw_rect(Rect2(p+Vector2.ONE*3,local.size-Vector2.ONE*6),color*tint)
  if id=="computer":
   draw_rect(Rect2(p+Vector2(7,5),Vector2(maxf(15,footprint.x-14),18)),Color("#15282d")*tint)
   draw_line(p+Vector2(11,14),p+Vector2(22,14),TEAL*tint,2)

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
 canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("#151c1a"))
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
  var id:String=state.floors.get(zone,["pine","wood","walnut","white_oak","stone","workshop"][zone])
  for patch in Layout.ROOMS[zone]:_material(canvas,patch,id,Color(.94,.88,.80))
 _material(canvas,Layout.ENTRANCE_HALL,"slate",Color(.84,.83,.76))
 _material(canvas,Layout.PORCH,"wood",Color(.74,.75,.70))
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
   canvas.draw_line(edge[0],edge[1],Color("#523721"),9 if outside else 6)
   canvas.draw_line(edge[0]-Vector2(0,2),edge[1]-Vector2(0,2),Color("#896543"),2.6 if outside else 1.8,true)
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
  var k:=Layout.zone(c)
  var l:=Layout.zone(n)
  # Framed door leaf, not a blocker. Wide kitchen/hall openings stay leafless.
  if k==3 or l==2 or l==4 or l==5:
   var pivot:Vector2=edge[0]+side*3
   var leaf:=pivot+Vector2(n-c)*18
   canvas.draw_line(pivot,leaf,Color("#302617"),5,true)
   canvas.draw_line(pivot,leaf,Color("#b28f60"),2,true)
   canvas.draw_circle(pivot,2.1,Color("#d5aa64"))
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
 draw_string(font,Vector2(18,30),"ДОМ БОБРА  /  "+("РЕДАКТОР" if editing else "FAMILY LIFE"),HORIZONTAL_ALIGNMENT_LEFT,-1,22,TAN)
 draw_string(font,Vector2(18,53),"Мир на паузе",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
 if editing:
  for c in plan_cells:
   if Layout.room_index(c)>=0:draw_rect(_tile(c),Color(.96,.85,.66,.20),false,1)
 for i in Layout.ROOM_NAMES.size():
  var p:=ORIGIN+Vector2(Layout.LABEL_CELLS[i])*SIZE+Vector2(8,19)
  draw_string_outline(font,p,Layout.ROOM_NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,Color("#262017"))
  draw_string(font,p,Layout.ROOM_NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,TAN)
 var hallway:=ORIGIN+Vector2(9,10)*SIZE+Vector2(10,18)
 draw_string(font,hallway,"Прихожая",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#d2cfb6"))
 for i in state.placed.size():
  var e:Dictionary=state.placed[i]
  _draw_item(e.id,e.cell,e.get("rot",0),Color(1,1,1,.34) if i==moving else Color.WHITE)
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
 if player_sprite:
  var extent:=Vector2.ONE*56
  draw_set_transform(avatar,direction.angle()-PI*.5)
  draw_texture_rect(player_sprite,Rect2(-extent*.5,extent),false)
  draw_set_transform(Vector2.ZERO)
 else:draw_circle(avatar,8,TAN)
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
 if not editing:
  var f:float=game.jigota_charge.fraction()
  draw_string(font,Vector2(590,45),"Джиготность %d%%"%ceili(f*100),HORIZONTAL_ALIGNMENT_LEFT,-1,12,TAN)
  draw_rect(Rect2(591,53,145,5),Color("#332839"))
  draw_rect(Rect2(591,53,145*f,5),Color("#d5a5ed"))
 if not editing:
  var help:="WASD или веди пальцем · E у компьютера"
  draw_string(font,Vector2(160,501),help,HORIZONTAL_ALIGNMENT_LEFT,-1,14,TAN)
  if touch_id>=0 and touch_motion.length_squared()>.01:
   draw_circle(touch_start,29,Color(0,0,0,.32))
   draw_arc(touch_start,29,0,TAU,32,Color(TAN,.65),2,true)
   draw_circle(touch_start+touch_motion*24,9,Color(TAN,.8))
 elif selection.is_empty() and floor_selection.is_empty():
  draw_string(font,Vector2(467,500),"Предмет → клетка",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TAN)
 else:
  draw_string(font,Vector2(467,500),"Выбери место",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
