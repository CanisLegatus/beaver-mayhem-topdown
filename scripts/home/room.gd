extends Control
signal exited
signal computer_opened
signal save_requested
const Catalog=preload("res://scripts/home/catalog.gd")
const Layout=preload("res://scripts/home/state.gd")
const SIZE=32
const ORIGIN=Vector2(128,58)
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
var catalog_button:Button
var editor_button:Button
var interaction_button:Button
var picker:OptionButton
var rotate_button:Button
var stash_button:Button
var save_button:Button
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
 var ia:=Layout.room_index(a)
 var ib:=Layout.room_index(b)
 if ia==ib:return false
 if ia>=0 and a not in Layout.DOORS:return true
 if ib>=0 and b not in Layout.DOORS:return true
 return false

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

func interact()->void:
 if suspended:return
 if _computer_near() or editing:
  clear_controls()
  computer_opened.emit()
 elif _cell(avatar).distance_to(Layout.ENTRY)<=1.05:
  exited.emit()
 else:_note("Подойди к компьютеру в кабинете.")

func _request_exit()->void:
 if suspended or editing:return
 if _cell(avatar).distance_to(Layout.ENTRY)<=1.05:exited.emit()
 else:_note("Дверь внизу, из центральной комнаты.")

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
 if selection.is_empty():return false
 var foot:=Rect2i(c,_foot(selection,rotation_turn))
 var room:=Layout.room_index(c)
 if room<0 or not Layout.ROOMS[room].encloses(foot):return false
 for y in range(c.y,foot.end.y):
  for x in range(c.x,foot.end.x):
   var cell:=Vector2i(x,y)
   if cell in Layout.DOORS or _occupied(cell,moving)>=0 or cell==_cell(avatar):return false
 # Avoid isolating the terminal, exit, or a room with furniture.
 var start:=Layout.ENTRY
 var visited:Dictionary={start:true}
 var frontier:Array[Vector2i]=[start]
 var heads:=0
 while heads<frontier.size():
  var a:=frontier[heads];heads+=1
  for delta in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
   var b:Vector2i=a+delta
   if visited.has(b) or not Layout.is_walkable(b) or _crosses_wall(a,b) or foot.has_point(b) or _occupied(b,moving)>=0:continue
   visited[b]=true;frontier.append(b)
 for door in Layout.DOORS:
  if not visited.has(door):return false
 if not visited.has(_cell(avatar)):return false
 var comp:=foot if selection=="computer" else Rect2i()
 if selection!="computer":
  for p in state.placed:
   if p.id=="computer":comp=_foot_at(p);break
 for y in range(comp.position.y-1,comp.end.y+1):
  for x in range(comp.position.x-1,comp.end.x+1):
   var b:=Vector2i(x,y)
   if visited.has(b) and not comp.has_point(b) and Layout.room_index(b)==Layout.room_index(comp.position):return true
 return false

func _tap(cell:Vector2i)->void:
 if not editing:return
 if not floor_selection.is_empty():
  var room:=Layout.room_index(cell)
  if room>=0 and state.take_stock(floor_selection):
   var old:String=state.floors.get(room,"")
   if not old.is_empty():state.add_stock(old)
   state.floors[room]=floor_selection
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

func _draw()->void:
 if state==null:return
 draw_rect(Rect2(Vector2.ZERO,size),DARK)
 for i in range(18,0,-1):
  draw_rect(Rect2(114-i,51-i,732+2*i,418+2*i),Color(0,0,0,.020))
 draw_rect(Rect2(119,56,720,407),Color("#100d0d"))
 draw_rect(Rect2(119,56,720,407),Color("#4f3c31"),false,1)
 var font:=get_theme_default_font()
 draw_string(font,Vector2(18,30),"ДОМ БОБРА  /  "+("РЕДАКТОР" if editing else "FAMILY LIFE"),HORIZONTAL_ALIGNMENT_LEFT,-1,22,TAN)
 draw_string(font,Vector2(18,53),"Мир на паузе",HORIZONTAL_ALIGNMENT_LEFT,-1,14,TEAL)
 for i in Layout.ROOMS.size():
  var r:Rect2i=Layout.ROOMS[i]
  var at:=ORIGIN+Vector2(r.position)*SIZE
  var box:=Rect2(at,Vector2(r.size)*SIZE)
  var id:String=state.floors.get(i,["wood","wood","wood","wood","stone","workshop"][i])
  var entry:Dictionary=Catalog.FLOORS.get(id,{})
  draw_rect(box,entry.get("color",Color("#62422e")))
  var floor_art:=_floor_art(id)
  if floor_art:
   var modulation:=Color(0.90-float(i%3)*.06,.86,.79,1) if id=="wood" else Color.WHITE
   # Draw repeated square sections instead of stretching the grain.
   var sz:=floor_art.get_size()
   var unit:=96.0
   for px in range(0,int(box.size.x),96):
    for py in range(0,int(box.size.y),96):
     var ext:=Vector2(minf(unit,box.size.x-px),minf(unit,box.size.y-py))
     draw_texture_rect_region(floor_art,Rect2(at+Vector2(px,py),ext),Rect2(Vector2.ZERO,sz*ext/unit),modulation)
  if ambient:draw_texture_rect(ambient,box,false)
  draw_rect(Rect2(at+Vector2(0,0),Vector2(box.size.x,26)),Color(0.08,0.06,0.06,.72))
  draw_string(font,at+Vector2(9,18),Layout.ROOM_NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,14,TAN)
 var corridor:=Rect2(ORIGIN+Vector2(1,6)*SIZE,Vector2(20,1)*SIZE)
 draw_rect(corridor,Color("#5f493e"))
 var corridor_art:=_texture("res://assets/floor_stone.png")
 if corridor_art:draw_texture_rect(corridor_art,corridor,false,Color(.76,.70,.64))
 draw_rect(Rect2(cell_center(Layout.ENTRY)-Vector2.ONE*16,Vector2.ONE*32),Color("#735234"))
 for cy in range(1,13):
  for cx in range(1,21):
   var c:=Vector2i(cx,cy)
   if not Layout.is_walkable(c):continue
   var p:=ORIGIN+Vector2(c)*SIZE
   if editing:
    draw_rect(Rect2(p,Vector2.ONE*SIZE),Color(.96,.85,.66,.23),false,1)
   for d in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
    var n:Vector2i=c+d
    if not Layout.is_walkable(n) or _crosses_wall(c,n):
     var p1:=p
     var p2:=p+Vector2(SIZE,0)
     if d==Vector2i.DOWN:p1.y+=SIZE;p2.y+=SIZE
     elif d==Vector2i.LEFT:p2=p+Vector2(0,SIZE)
     elif d==Vector2i.RIGHT:p1.x+=SIZE;p2=p+Vector2(SIZE,SIZE)
     draw_line(p1,p2,Color("#2a1815"),8)
     draw_line(p1,p2,Color("#936344"),3)
 for door in Layout.DOORS:
  var l:=cell_center(door)
  l.y+=16 if door.y!=7 else -16
  draw_line(l-Vector2(12,0),l+Vector2(12,0),Color("#d4a165"),3)
 for i in state.placed.size():
  var e:Dictionary=state.placed[i]
  _draw_item(e.id,e.cell,e.get("rot",0),Color(1,1,1,.34) if i==moving else Color.WHITE)
 if editing and Layout.room_index(hover)>=0:
  if not floor_selection.is_empty():
   var rr:Rect2i=Layout.ROOMS[Layout.room_index(hover)]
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
