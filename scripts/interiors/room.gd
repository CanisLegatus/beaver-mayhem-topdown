extends Control
signal exited
signal service_requested
signal occupant_requested(id:String)
const Proportions=preload("res://scripts/visual/actor_proportions.gd")

const Layout=preload("res://scripts/interiors/layout.gd")
const Catalog=preload("res://scripts/home/catalog.gd")
const TILE=46.0
const BODY=7.5 # Hero radius 15 in the world; interiors use a 2:1 presentation.
const SPEED=180.0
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
 "bunk":"Койка","console":"Терминал","altar":"Алтарь"}
const ROOMS={"living":"ГОСТИНАЯ","bedroom":"СПАЛЬНЯ","kitchen":"КУХНЯ","hall":"ПРИХОЖАЯ","storage":"КЛАДОВАЯ",
 "storefront":"ТОРГОВЫЙ ЗАЛ","dining":"ОБЩИЙ ЗАЛ","workshop":"МАСТЕРСКАЯ","command":"УПРАВЛЕНИЕ"}
const CUES={"hq":"Открыть терминал","shop":"Прилавок","tavern":"Стойка","workshop":"Мастерская"}
var game
var portal:Dictionary
var plan:Dictionary
var avatar:=Vector2.ZERO
var facing:=Vector2.DOWN
var solids:= {}
var cached_textures:= {}
var architecture:Node2D
var ambient:GradientTexture2D
var people: Array[Dictionary]=[]
var person_slots:Dictionary={}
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
 plan=Layout.generate(game.world_seed,str(portal.id),str(portal.kind))
 for p:Dictionary in plan.props:
  if p.get("solid",true):
   for occupied:Vector2i in p.get("cells",[p.cell]):solids[occupied]=true
 avatar=_centre(plan.entry+Vector2i.UP)
 accent={"beaver":Color("#e8bf7d"),"redneck":Color("#e29565"),"spacex":Color("#6fced8"),
  "outcast":Color("#c1a06f"),"neutral":Color("#c5cfac")}.get(str(portal.get("faction","neutral")),accent)

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 clip_contents=true
 architecture=Node2D.new();architecture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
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
 exit_button=_button("Выйти на улицу",Vector2(731,474),Vector2(205,51),request_exit)
 use_button=_button("Осмотреть",Vector2(481,474),Vector2(237,51),_interact)
 use_button.hide()
 service_button=_button(CUES.get(portal.kind,""),Vector2(233,474),Vector2(235,51),func():service_requested.emit())
 service_button.visible=CUES.has(portal.kind)
 if OS.has_feature("mobile") or "--family-touch-qa" in OS.get_cmdline_user_args():
  move_pad=Panel.new();move_pad.position=Vector2(18,411);move_pad.size=Vector2(115,115)
  move_pad.add_theme_stylebox_override("panel",_style(Color("#263531da"),accent));add_child(move_pad)
  thumb=Panel.new();thumb.size=Vector2(44,44);thumb.mouse_filter=Control.MOUSE_FILTER_IGNORE
  thumb.add_theme_stylebox_override("panel",_style(Color("#36564e"),accent));move_pad.add_child(thumb)
  move_pad.gui_input.connect(_pad)
  _set_stick(Vector2.ZERO)
 if game.player_look_id!=game.CLASSIC_LOOK:sprite=_asset("assets/family/sprites/%02d.png"%game.player_look_id)
 else:
  for i in 3:player_frames.append(_asset("assets/player_%d.png"%i))
 if sprite==null:sprite=_asset("assets/player_0.png")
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

func _place()->void:
 if not is_instance_valid(layer):return
 var available:=Vector2(size.x-110,size.y-131)
 var extent:=Vector2(plan.width,plan.height)*TILE
 frame_scale=clampf(minf(available.x/extent.x,available.y/extent.y),.2,1.22)
 frame_origin=Vector2(size.x*.5,66+available.y*.5)-extent*frame_scale*.5
 architecture.queue_redraw()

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
 if move_id>=0:axis=touch_move
 if axis.length_squared()>.02:
  walk_route.clear();walk_goal=Vector2.INF
 elif not walk_route.is_empty():
  while not walk_route.is_empty() and avatar.distance_to(walk_route[0])<4:walk_route.remove_at(0)
  if not walk_route.is_empty():axis=avatar.direction_to(walk_route[0])
 elif walk_goal.is_finite() and avatar.distance_to(walk_goal)>5:axis=avatar.direction_to(walk_goal)
 moving=false
 if axis.length_squared()>.02:
  facing=axis.normalized()
  var move:=axis.limit_length(1.0)*SPEED*dt
  var x:=Vector2(avatar.x+move.x,avatar.y)
  var y:=Vector2(avatar.x,avatar.y+move.y)
  var before:=avatar
  if _clear(x):avatar.x=x.x
  y.x=avatar.x
  if _clear(y):avatar.y=y.y
  var travelled:=avatar.distance_to(before)
  moving=travelled>.02;step_distance+=travelled
  if step_distance>39:
   step_distance=fmod(step_distance,39.0);game.sound.play_sfx("step_wood")
 refresh_time+=dt
 if refresh_time>=.35:refresh_time=0.0;_refresh_people()
 var close:=_nearest()
 use_button.visible=not close.is_empty()
 if not close.is_empty():use_button.text=str(close.title)
 exit_button.disabled=not at_exit()
 clock+=dt;layer.queue_redraw()

func at_exit()->bool:return avatar.distance_to(_centre(plan.entry))<=EXIT_RANGE

func request_exit(force:=false)->void:
 if closed_already or (not force and not at_exit()):return
 closed_already=true
 clear_controls()
 exited.emit()

func interact()->void:
 var nearby:=_nearest()
 if not nearby.is_empty():_interact()
 elif at_exit():request_exit()
 elif service_button.visible:service_requested.emit()

func show_note(message:String)->void:
 status.text=message;status.set_meta("until",clock+4.0)

func _interact()->void:
 var nearby:=_nearest()
 if nearby.is_empty():return
 if nearby.has("resident"):
  occupant_requested.emit(str(nearby.resident))
 else:show_note(str(nearby.title))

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
  status.text="Внутри · %d"%people.size() if not people.is_empty() else "Никого нет"

func _nearest()->Dictionary:
 var result:Dictionary={};var d:=58.0
 for row:Dictionary in people:
  var id:=str(row.id)
  if not person_slots.has(id):continue
  var length:=avatar.distance_to(_centre(plan.anchors[person_slots[id]]))
  if length<d:
   d=length;result={"title":"Говорить · "+str(row.get("name","Житель")).left(20),"resident":id}
 for p:Dictionary in plan.props:
  for occupied:Vector2i in p.get("cells",[p.cell]):
   var length:=avatar.distance_to(_centre(occupied))
   if length<d:
    d=length;result={"title":NAMES.get(str(p.kind),"Предмет")}
 return result

func _floor_art(kind:String)->Texture2D:
 if kind in ["concrete","brick"]:return _asset("assets/floor_stone.png" if kind=="brick" else "assets/floor_workshop.png")
 return _asset(Catalog.FLOORS.get(kind,{}).get("art","res://assets/floor_wood.png"))

func _draw_layout()->void:
 var canvas:=architecture
 canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("#101a1a"))
 var backdrop:=Rect2(frame_origin-Vector2(20,12),Vector2(plan.width,plan.height)*TILE*frame_scale+Vector2(40,24))
 canvas.draw_rect(backdrop.grow(11),Color("#0c1415"))
 canvas.draw_rect(backdrop,Color("#202e2c"))
 canvas.draw_rect(backdrop,Color("#394943"),false,1)
 canvas.draw_set_transform(frame_origin,0,Vector2.ONE*frame_scale)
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
 for item:Dictionary in plan.props:
  _draw_item(canvas,item)
 canvas.draw_set_transform(Vector2.ZERO)

func _draw_actors()->void:
 var canvas:=layer
 canvas.draw_set_transform(frame_origin,0,Vector2.ONE*frame_scale)
 for row:Dictionary in people:
  var id:=str(row.id)
  if not person_slots.has(id):continue
  var at:=_centre(plan.anchors[person_slots[id]])
  var faction:=str(row.get("faction",portal.get("faction","beaver")))
  var file:String={"spacex":"civilian_spacex","redneck":"civilian_redneck","neutral":"civilian_worker","outcast":"civilian_worker"}.get(faction,"civilian_beaver")
  var portrait:=_asset("assets/"+file+".png")
  _shadow(canvas,at,13.0)
  if portrait!=null:
   var paint:=Proportions.painted_rect(portrait,Proportions.CIVILIAN*.5)
   paint.position+=at;canvas.draw_texture_rect(portrait,paint,false)
 _shadow(canvas,avatar,14.0)
 var current:=sprite
 if moving and not player_frames.is_empty():current=player_frames[posmod(int(clock*12),player_frames.size())]
 if current!=null:
  var paint:=Proportions.painted_rect(current,Proportions.BASE*.5)
  if facing.x<0:paint.position.x=-paint.position.x;paint.size.x=-paint.size.x
  paint.position+=avatar
  canvas.draw_texture_rect(current,paint,false)
 canvas.draw_set_transform(Vector2.ZERO)

func _shadow(canvas:Node2D,at:Vector2,radius:float)->void:
 canvas.draw_circle(at+Vector2(4,8),radius,Color("#0b100f58"))

func _draw_item(canvas:Node2D,item:Dictionary)->void:
 var kind:=str(item.kind)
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
  canvas.draw_set_transform(frame_origin+at*frame_scale,turn,Vector2.ONE*frame_scale)
  canvas.draw_texture_rect(picture,Rect2(-dim*.5,dim),false)
  canvas.draw_set_transform(frame_origin,0,Vector2.ONE*frame_scale)
 else:
  var by_axis:=Vector2(max_minor,max_major) if wall_axis.x==0 else Vector2(max_major,max_minor)
  var box:=Rect2(at-by_axis*.5,by_axis)
  canvas.draw_rect(box,Color("#513a28"))
  canvas.draw_rect(box.grow(-3),Color("#a27d4f"))
  canvas.draw_line(box.position+Vector2(5,12),box.position+Vector2(box.size.x-5,12),accent.darkened(.32),2.0)
