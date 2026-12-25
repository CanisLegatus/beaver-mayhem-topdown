extends Control
const MenuStyle=preload("res://scripts/systems/service_menu_style.gd")
signal selected(marker:float)
signal dismissed
const VELOCITY:=.64
const MAX_TIME:=7.0
const PANEL_W:=594.0
const BAR:=Rect2(34.0,119.0,526.0,38.0)
const PALETTE:=[Color("#242a2e"),Color("#82939a"),Color("#d4a84e"),Color("#57d5a5")]
var target:=.5
var marker:=0.0
var elapsed:=0.0
var site_label:="Дом"
var result:Dictionary={}
var choose:Button
var back:Button
var title:Label
var status:Label
var timer_label:Label
var plate:Control
var submitted:=false
var ready_at_usec:=0

func _ready()->void:
 name="HouseAccessQTE"
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 mouse_filter=Control.MOUSE_FILTER_STOP
 var shade:=ColorRect.new()
 shade.color=Color("#081310bf")
 shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 plate=Control.new()
 plate.name="Plate";plate.mouse_filter=Control.MOUSE_FILTER_IGNORE;plate.size=Vector2(PANEL_W,346)
 add_child(plate);plate.draw.connect(_draw_plate)
 MenuStyle.label(plate,"ВХОД ЗАПЕРТ",Rect2(34,15,400,25),16,MenuStyle.TEAL,true)
 timer_label=MenuStyle.label(plate,"7 с",Rect2(464,15,96,25),16,MenuStyle.AMBER,true)
 timer_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
 title=MenuStyle.label(plate,"Взлом · "+site_label,Rect2(34,40,526,40),29,MenuStyle.PAPER,true)
 status=MenuStyle.label(plate,"Останови метку в зелёной зоне",Rect2(34,83,526,27),18,MenuStyle.MUTED)
 var legends:=[["Зелёный","Открыто, без тревоги",PALETTE[3]],
  ["Золотой","Открыто; тревога 50%",PALETTE[2]],
  ["Серый","Открыто; тревога 100%",PALETTE[1]],
  ["Тёмный","Промах; тревога 50%",PALETTE[0].lightened(.28)]]
 for i in legends.size():
  var row:Array=legends[i]
  var x:=34.+(i%2)*265.;var y:=175.+int(i/2)*45.
  MenuStyle.line(plate,Rect2(x,y+5,9,30),row[2])
  MenuStyle.label(plate,row[0],Rect2(x+16,y,245,21),16,MenuStyle.PAPER,true)
  MenuStyle.label(plate,row[1],Rect2(x+16,y+21,245,21),16,MenuStyle.MUTED)
 choose=_button("Остановить метку",Rect2(34,281,337,52),true)

 choose.name="StopMarker"
 choose.button_down.connect(commit)
 back=_button("Отмена",Rect2(385,281,175,52),false)
 back.pressed.connect(func():dismissed.emit())
 resized.connect(_place);_place()
 # A finger opening the overlay cannot also commit the attempt.
 ready_at_usec=Time.get_ticks_usec()+120000

func _button(value:String,rect:Rect2,primary:bool)->Button:
 var b:=Button.new();b.text=value;b.position=rect.position;b.size=rect.size
 b.focus_mode=Control.FOCUS_NONE;MenuStyle.action(b,primary)
 plate.add_child(b)
 return b

func _place()->void:
 if not is_instance_valid(plate):return
 var area:=Rect2(Vector2.ZERO,size)
 if OS.has_feature("android"):
  var device:=Rect2(DisplayServer.get_display_safe_area())
  var local:=get_global_transform_with_canvas().affine_inverse()*get_viewport().get_screen_transform().affine_inverse()*device
  var safe:=area.intersection(local)
  if safe.has_area():area=safe
 var fit:=maxf(.1,minf(1.0,minf((area.size.x-28.0)/PANEL_W,(area.size.y-16.)/plate.size.y)))
 plate.scale=Vector2.ONE*fit
 plate.position=area.get_center()-plate.size*fit*.5

func _draw_plate()->void:
 var box:=StyleBoxFlat.new();box.bg_color=MenuStyle.INK;box.border_color=MenuStyle.EDGE
 box.set_border_width_all(1);box.set_corner_radius_all(13)
 plate.draw_style_box(box,Rect2(Vector2.ZERO,plate.size))
 plate.draw_rect(BAR.grow(4),Color("#080e0f"))
 plate.draw_rect(BAR,PALETTE[0])
 # Band widths are exactly the verdict thresholds, not approximate art.
 for i in [1,2,3]:
  var half:float=[0.0,.285,.115,.042][i]*BAR.size.x
  plate.draw_rect(Rect2(BAR.position+Vector2(target*BAR.size.x-half,0),Vector2(half*2.0,BAR.size.y)),PALETTE[i])
 for i in range(1,20):
  var x:=BAR.position.x+i*BAR.size.x/20.0
  plate.draw_line(Vector2(x,BAR.end.y-5),Vector2(x,BAR.end.y),Color("#14221f6b"),1.0)
 var p:=BAR.position+Vector2(marker*BAR.size.x,0)
 plate.draw_line(p-Vector2(0,6),p+Vector2(0,BAR.size.y+6),Color("#081311"),7)
 plate.draw_line(p-Vector2(0,6),p+Vector2(0,BAR.size.y+6),Color("#f7f0db"),3)

func _process(dt:float)->void:
 if submitted:return
 elapsed+=dt
 if elapsed>=MAX_TIME:
  submitted=true;dismissed.emit();return
 marker=pingpong(elapsed*VELOCITY,1.0)
 var seconds:="%d с"%ceili(MAX_TIME-elapsed)
 if timer_label.text!=seconds:timer_label.text=seconds
 plate.queue_redraw()

func commit()->void:
 if submitted or Time.get_ticks_usec()<ready_at_usec:return
 submitted=true
 choose.disabled=true
 back.disabled=true
 selected.emit(marker)

func set_outcome(outcome:Dictionary,level:int)->void:
 result=outcome.duplicate()
 timer_label.hide()
 title.text="Мощный взлом" if outcome.band=="precise" else "Дверь открыта" if outcome.success else "Замок не поддался"
 status.text="Тревога · розыск %d"%level if outcome.alarm and level>0 else "Тревога" if outcome.alarm else "Без тревоги"
 status.add_theme_color_override("font_color",Color("#ff8b6f") if outcome.alarm else Color("#76ddbc"))
 plate.queue_redraw()
