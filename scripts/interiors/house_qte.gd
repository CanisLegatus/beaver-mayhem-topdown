extends Control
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
 plate.name="Plate";plate.mouse_filter=Control.MOUSE_FILTER_IGNORE;plate.size=Vector2(PANEL_W,290)
 add_child(plate);plate.draw.connect(_draw_plate)
 var eyebrow:=_word("ЖИЛОЙ ДОМ  /  ВХОД ЗАПЕРТ",Vector2(34,22),13,Color("#76ddbc"));plate.add_child(eyebrow)
 title=_word(site_label+" · Взлом",Vector2(34,42),30,Color("#f2e7c9"));plate.add_child(title)
 status=_word("Останови метку в зелёной зоне",Vector2(34,85),18,Color("#b2c2b9"));plate.add_child(status)
 var legend:=_word("Зелёный: тихо  ·  Золото: ½  ·  Серый: тревога  ·  Чёрный: промах",Vector2(34,170),15,Color("#d8dac9"));plate.add_child(legend)
 choose=_button("ОСТАНОВИТЬ  /  ПРОБЕЛ",Rect2(34,217,337,52),true)
 choose.name="StopMarker"
 choose.button_down.connect(commit)
 back=_button("Отмена",Rect2(385,217,175,52),false)
 back.pressed.connect(func():dismissed.emit())
 resized.connect(_place);_place()
 # A finger opening the overlay cannot also commit the attempt.
 ready_at_usec=Time.get_ticks_usec()+120000

func _word(value:String,at:Vector2,fs:int,tint:Color)->Label:
 var l:=Label.new();l.text=value;l.position=at;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_color_override("font_color",tint);l.add_theme_font_size_override("font_size",fs)
 return l

func _button(value:String,rect:Rect2,primary:bool)->Button:
 var b:=Button.new();b.text=value;b.position=rect.position;b.size=rect.size
 b.focus_mode=Control.FOCUS_NONE;b.add_theme_font_size_override("font_size",17)
 for tag:String in ["normal","hover","pressed"]:
  var s:=StyleBoxFlat.new();s.bg_color=Color("#31564c") if primary else Color("#1b2725")
  if tag=="hover":s.bg_color=s.bg_color.lightened(.14)
  if tag=="pressed":s.bg_color=s.bg_color.darkened(.2)
  s.border_color=Color("#70c8ae") if primary else Color("#566b64")
  s.set_border_width_all(1);s.set_corner_radius_all(7);b.add_theme_stylebox_override(tag,s)
 plate.add_child(b)
 return b

func _place()->void:
 if not is_instance_valid(plate):return
 var fit:=minf(1.0,(size.x-28.0)/PANEL_W)
 plate.scale=Vector2.ONE*fit
 plate.position=(size-plate.size*fit)*.5

func _draw_plate()->void:
 var box:=StyleBoxFlat.new();box.bg_color=Color("#14221f");box.border_color=Color("#4f766b")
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
 plate.queue_redraw()

func commit()->void:
 if submitted or Time.get_ticks_usec()<ready_at_usec:return
 submitted=true
 choose.disabled=true
 back.disabled=true
 selected.emit(marker)

func set_outcome(outcome:Dictionary,level:int)->void:
 result=outcome.duplicate()
 title.text="Мощный взлом" if outcome.band=="precise" else "Дверь открыта" if outcome.success else "Замок не поддался"
 status.text="Тревога · розыск %d"%level if outcome.alarm and level>0 else "Тревога" if outcome.alarm else "Без тревоги"
 status.add_theme_color_override("font_color",Color("#ff8b6f") if outcome.alarm else Color("#76ddbc"))
 plate.queue_redraw()
