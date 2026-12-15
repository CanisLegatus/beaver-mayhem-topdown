extends Control
## Station platform / destination selection. Coordinates stay in the route service.
signal destination_selected(index:int)
signal closed
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const CREAM:=Color("#f5dfb6")
const MINT:=Color("#a4ddd3")
var station_name:="Платформа"
var destinations:Array=[]
var leaving:=false
var is_bus:=false
var clock:=0.0
var _last_redraw:=0.0
var right_card:PanelContainer
var world_viewport:SubViewport
var route_buttons:Array[Button]=[]

func setup(station_name_:String,destinations_:Array,mode_:String="metro",surface_viewport:SubViewport=null)->void:
 station_name=station_name_
 destinations=destinations_.duplicate(true)
 is_bus=mode_.to_lower() in ["bus","автобус"]
 world_viewport=surface_viewport

func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 resized.connect(queue_redraw)
 if is_bus and is_instance_valid(world_viewport):
  world_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  var parent_panel:=get_parent()
  if parent_panel.get_child_count()>0 and parent_panel.get_child(0) is ColorRect:parent_panel.get_child(0).hide()
 var header:=PanelContainer.new();add_child(header)
 header.mouse_filter=Control.MOUSE_FILTER_STOP
 header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 header.offset_top=17;header.offset_left=18;header.offset_right=-18
 header.add_theme_stylebox_override("panel",_skin("142b2cea","52716c",15))
 var row:=HBoxContainer.new();header.add_child(row)
 var text_:=VBoxContainer.new();text_.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(text_)
 var hint:=_label("АВТОБУСНАЯ ОСТАНОВКА" if is_bus else "БОБРОВСКОЕ МЕТРО  /  СТАНЦИЯ",14,MINT);text_.add_child(hint)
 text_.add_child(_label(station_name,25))
 row.add_child(_button("На поверхность" if not is_bus else "Назад",_exit,160.0))
 right_card=PanelContainer.new();add_child(right_card)
 right_card.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
 right_card.offset_top=104;right_card.offset_bottom=-22;right_card.offset_left=-406 if is_bus else -328;right_card.offset_right=-18
 right_card.add_theme_stylebox_override("panel",_skin("112525ed","5a756c",14))
 var layout:=VBoxContainer.new();right_card.add_child(layout);layout.add_theme_constant_override("separation",10)
 layout.add_child(_label("Маршруты от этой остановки" if is_bus else "Куда едем?",22))
 layout.add_child(_label("Линия → направление → остановка" if is_bus else "Выбери станцию назначения",14,MINT))
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
 scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;layout.add_child(scroll)
 var list:=VBoxContainer.new();list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",8);scroll.add_child(list)
 if destinations.is_empty():list.add_child(_label("Рейсов сейчас нет",16))
 for index in destinations.size():
  if is_bus:
   _bus_option(list,index,destinations[index])
   continue
  var entry=destinations[index]
  var name_:=str(entry.get("name",entry.get("title",entry.get("id","Остановка"))) if entry is Dictionary else entry)
  var summary:=str(entry.get("summary","") if entry is Dictionary else "")
  if summary.is_empty() and entry is Dictionary and entry.has("seconds"):summary="%d с"%roundi(float(entry.seconds))
  var button:=_button(name_+("  ·  "+summary if not summary.is_empty() else ""),_choose.bind(index),0.)
  button.tooltip_text=name_;button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  list.add_child(button)

func _bus_option(list:VBoxContainer,index:int,entry:Variant)->void:
 var row:Dictionary=entry if entry is Dictionary else {"name":str(entry)}
 var line:=str(row.get("line","Автобус"))
 var direction:=str(row.get("direction",""))
 var stop_name:=str(row.get("name","Остановка"))
 var summary:=str(row.get("summary",""))
 var route_label:=line+(" → "+direction if not direction.is_empty() else "")
 var caption:=route_label+"
"+stop_name+(" · "+summary if not summary.is_empty() else "")
 var button:=_button("",_choose.bind(index),0.0)
 button.custom_minimum_size.y=66.
 button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 button.tooltip_text=caption
 button.accessibility_name=caption
 list.add_child(button);route_buttons.append(button)
 var text_:=VBoxContainer.new()
 text_.mouse_filter=Control.MOUSE_FILTER_IGNORE
 button.add_child(text_);text_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 text_.offset_left=12.;text_.offset_right=-10.;text_.offset_top=9.;text_.offset_bottom=-7.
 text_.add_theme_constant_override("separation",4)
 text_.add_child(_label(route_label,13,MINT))
 text_.add_child(_label(stop_name+(" · "+summary if not summary.is_empty() else ""),16))

func _skin(bg:String,edge:String,padding:int)->StyleBoxFlat:
 var box:=StyleBoxFlat.new();box.bg_color=Color(bg);box.border_color=Color(edge)
 box.set_border_width_all(1);box.set_corner_radius_all(10)
 box.content_margin_left=padding;box.content_margin_right=padding;box.content_margin_top=padding*.65;box.content_margin_bottom=padding*.65
 return box

func _label(words:String,px:int,color:=CREAM)->Label:
 var text_:=Label.new();text_.text=words;text_.mouse_filter=Control.MOUSE_FILTER_IGNORE
 text_.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 text_.add_theme_font_override("font",FONT);text_.add_theme_font_size_override("font_size",px);text_.add_theme_color_override("font_color",color)
 return text_

func _button(words:String,action:Callable,w:=0.0)->Button:
 var button:=Button.new();button.text=words;button.custom_minimum_size=Vector2(w,49)
 button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
 button.add_theme_font_override("font",FONT);button.add_theme_font_size_override("font_size",15)
 button.add_theme_color_override("font_color",CREAM)
 button.add_theme_stylebox_override("normal",_skin("233f3f","5a756c",11))
 button.add_theme_stylebox_override("hover",_skin("365958","89baab",11))
 button.add_theme_stylebox_override("pressed",_skin("143839","8bc4b2",11))
 button.pressed.connect(action)
 return button

func _draw()->void:
 if size.x<=0 or size.y<=0:return
 if is_bus and is_instance_valid(world_viewport):return
 var s:=size
 var w:=s.x;var h:=s.y
 draw_rect(Rect2(Vector2.ZERO,s),Color("#172c34"))
 if is_bus:_draw_bus_stop(w,h);return
 # A separate 2D perspective entrance, not an overlay on the old city frame.
 for y in 9:
  var tone:=Color("#526d68").lerp(Color("#253a3e"),float(y)*.075)
  for x in 14:
   var rect:=Rect2(Vector2(x*w*.074+(float(y%2)*w*.035),h*.12+y*h*.044),Vector2(w*.074-2,h*.044-2))
   draw_rect(rect,tone.lightened(float((x*13+y*7)%4)*.014))
 _poly([Vector2(0,h*.53),Vector2(w,h*.48),Vector2(w,h),Vector2(0,h)],Color("#394f50"))
 _poly([Vector2(0,h*.73),Vector2(w,h*.58),Vector2(w,h*.92),Vector2(0,h)],Color("#202d31"))
 for t in range(13):
  var x:=w*float(t)/12.0
  var y:=h*.752-x/w*h*.137
  draw_line(Vector2(x,y),Vector2(x+w*.004,y+h*.175-x/w*h*.015),Color("#434641"),maxf(2,w*.009))
 for i in [0.0,.102]:
  draw_line(Vector2(0,h*(.78+i)),Vector2(w,h*(.63+i)),Color("#9b9b84"),3.0,true)
  draw_line(Vector2(0,h*(.787+i)),Vector2(w,h*(.637+i)),Color("#585e57"),2.0,true)
 draw_line(Vector2(0,h*.725),Vector2(w,h*.58),Color("#baa35e"),7.0,true)
 for i in 12:
  var a:=w*i/11.0
  draw_line(Vector2(a,h*(.714-a/w*.144)),Vector2(a-w*.044,h*(.541-a/w*.041)),Color("#263a3c"),1.0,true)
 for index in 4:
  var x:=w*(.052+index*.17)
  var y:=h*(.683-index*.027)
  draw_rect(Rect2(x,h*.112,w*.035,y-h*.112),Color("#243b43"))
  draw_rect(Rect2(x+w*.034,h*.118,w*.014,y-h*.127),Color("#38595a"))
  draw_rect(Rect2(x-w*.011,y-h*.041,w*.067,h*.043),Color("#243943"))
  draw_rect(Rect2(x-w*.012,h*.198,w*.058,h*.014),Color("#8b9b83"))
  draw_rect(Rect2(x+w*.006,h*.198,w*.044,h*.005),Color("#dcdeac"))
 _poly([Vector2(w*.03,h*.328),Vector2(w*.18,h*.31),Vector2(w*.235,h*.418),Vector2(w*.076,h*.454)],Color("#233c3f"))
 for j in 8:
  var v:=float(j)/8.0
  draw_line(Vector2(w*(.03+.046*v),h*(.331+.123*v)),Vector2(w*(.178+.05*v),h*(.315+.105*v)),Color("#687b70"),2.5,true)
 draw_line(Vector2(w*.034,h*.302),Vector2(w*.076,h*.426),Color("#a39269"),3.0,true)
 draw_line(Vector2(w*.184,h*.282),Vector2(w*.23,h*.394),Color("#a39269"),3.0,true)
 _bench(Vector2(w*.265,h*.561),w,h)
 _bench(Vector2(w*.447,h*.529),w*.84,h*.84)
 var sign:=Rect2(w*.264,h*.265,w*.299,h*.075)
 draw_rect(sign,Color("#17333a"));draw_rect(sign,Color("#a8b998"),false,2.0)
 draw_string(FONT,sign.position+Vector2(10.0,sign.size.y*.66),station_name.to_upper().substr(0,29),HORIZONTAL_ALIGNMENT_CENTER,sign.size.x-20.0,clampi(int(w*.020),13,22),Color("#e9dfbc"))
 var wave:=sin(clock*1.95)*.16+.84
 draw_circle(Vector2(w*.09,h*.371),3.1,Color(.42,.93,.71,wave))
 draw_string(FONT,Vector2(w*.04,h*.915),"ПЛАТФОРМА 01   /   ПОСАДКА ПОСЛЕ ВЫБОРА СТАНЦИИ",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#b9cec2"))

func _poly(pts:Array[Vector2],fill:Color)->void:
 draw_colored_polygon(PackedVector2Array(pts),fill)

func _bench(at:Vector2,w:float,h:float)->void:
 draw_rect(Rect2(at+Vector2(w*.010,0),Vector2(w*.005,h*.039)),Color("#1c3035"))
 draw_rect(Rect2(at+Vector2(w*.086,0),Vector2(w*.005,h*.034)),Color("#1c3035"))
 for i in 3:draw_rect(Rect2(at+Vector2(0,-h*(.016+i*.012)),Vector2(w*.102,h*.008)),Color("#865d46"))
 draw_rect(Rect2(at+Vector2(-w*.007,-h*.010),Vector2(w*.113,h*.011)),Color("#ac8057"))

func _draw_bus_stop(w:float,h:float)->void:
 draw_rect(Rect2(0,0,w,h*.57),Color("#6f9fa9"))
 draw_rect(Rect2(0,h*.51,w,h*.49),Color("#5d7358"))
 draw_rect(Rect2(0,h*.75,w,h*.25),Color("#3d4744"))
 draw_line(Vector2(0,h*.865),Vector2(w,h*.865),Color("#bdaa77"),3.0,true)
 for i in 5:
  var x:=w*(.02+i*.14)
  draw_rect(Rect2(x,h*.31,w*.012,h*.29),Color("#66543e"))
  draw_circle(Vector2(x,h*.31),h*.09,Color("#3f6754"))
 draw_rect(Rect2(w*.11,h*.31,w*.32,h*.35),Color("#8bb2b2"))
 draw_rect(Rect2(w*.12,h*.315,w*.30,h*.32),Color("#6b8c81"))
 for offset in [.11,.43]:draw_rect(Rect2(w*offset,h*.27,w*.013,h*.49),Color("#344846"))
 draw_rect(Rect2(w*.094,h*.27,w*.36,h*.039),Color("#344846"))
 _bench(Vector2(w*.18,h*.66),w*2,h)
 draw_string(FONT,Vector2(w*.13,h*.395),station_name.to_upper().substr(0,30),HORIZONTAL_ALIGNMENT_LEFT,w*.28,17,CREAM)

func _process(dt:float)->void:
 clock+=dt
 if not is_bus and clock-_last_redraw>.06:
  _last_redraw=clock;queue_redraw()

func _choose(index:int)->void:
 if leaving or index<0 or index>=destinations.size():return
 leaving=true;destination_selected.emit(index)

func _exit()->void:
 if leaving:return
 leaving=true;closed.emit()

func cancel()->void:
 _exit()
